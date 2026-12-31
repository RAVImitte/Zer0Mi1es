import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../data/supabase_voice_repository.dart';
import '../domain/voice_drop.dart';
import 'providers/voice_providers.dart';

const _limit = Duration(seconds: 15);

String _clock(int ms) => '0:${(ms / 1000).ceil().toString().padLeft(2, '0')}';

/// Opens this app's page in the phone's settings.
Future<bool> openPhoneSettings() async {
  try {
    if (Platform.isIOS) return await launchUrl(Uri.parse('app-settings:'));
    return await FlutterLocalNotificationsPlugin()
            .openAppNotificationSettings() ??
        false;
  } catch (e) {
    debugPrint('settings did not open: $e');
    return false;
  }
}

class VoiceScreen extends ConsumerWidget {
  const VoiceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final voices = ref.watch(partnerVoicesProvider);
    return TablePage(
      title: 'Voice notes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VoiceRecorder(partner: partner),
          const SizedBox(height: 34),
          Text('From $partner',
              style: text.titleLarge?.copyWith(color: AppColors.onTable)),
          const SizedBox(height: 12),
          if (voices.hasError && !voices.hasValue)
            TableMessage.failed(
              title: 'Voice notes didn’t load',
              onRetry: () => ref.invalidate(partnerVoicesProvider),
            )
          else if (!voices.hasValue)
            const TableLoading(label: 'Loading voice notes')
          else if (voices.value!.isEmpty)
            Text(
              'Nothing right now. Voice notes last 24 hours.',
              style: text.bodyLarge?.copyWith(color: AppColors.onTableSoft),
            )
          else
            for (final voice in voices.value!) ...[
              _VoiceRow(key: ValueKey(voice.id), voice: voice),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _VoiceRow extends ConsumerStatefulWidget {
  const _VoiceRow({super.key, required this.voice});

  final VoiceDrop voice;

  @override
  ConsumerState<_VoiceRow> createState() => _VoiceRowState();
}

class _VoiceRowState extends ConsumerState<_VoiceRow> {
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _states;
  bool _playing = false;
  bool _loading = false;

  @override
  void dispose() {
    _states?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player?.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final player = _player ??= AudioPlayer();
      _states ??= player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed && mounted) {
          setState(() => _playing = false);
        }
      });
      await player.setUrl(await ref
          .read(voiceRepositoryProvider)
          .signedUrl(widget.voice.storagePath));
      if (!mounted) return;
      setState(() {
        _loading = false;
        _playing = true;
      });
      unawaited(ref.read(heardVoicesProvider.notifier).heard(widget.voice.id));
      unawaited(player.play());
    } catch (e) {
      debugPrint('voice did not play: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      notify(context, 'That didn’t play. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heard =
        ref.watch(heardVoicesProvider).contains(widget.voice.id);
    final left = widget.voice.expiresAt.difference(DateTime.now()).inHours;
    final length = _clock(widget.voice.durationMs);
    return Semantics(
      button: true,
      label: '${_playing ? 'Stop' : 'Play'} voice note, $length'
          '${heard ? '' : ', new'}',
      excludeSemantics: true,
      onTap: _loading ? null : _toggle,
      child: PlayCard(
        radius: AppRadii.control,
        color: heard ? AppColors.stock : AppColors.sun,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: _loading ? null : _toggle,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 28,
              child: _loading
                  ? const CircularProgressIndicator(
                      strokeWidth: 3, color: AppColors.ink)
                  : Icon(_playing ? AppIcons.stop : AppIcons.play, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(heard ? length : '$length, new',
                  style: text.labelLarge),
            ),
            Text(
              left < 1 ? 'Gone within the hour' : 'Gone in $left h',
              style: text.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

enum _Step { ready, recording, recorded, sending }

/// Hold to talk, or tap once to start and once to stop. The card's edge
/// drains as the fifteen seconds run out.
class VoiceRecorder extends ConsumerStatefulWidget {
  const VoiceRecorder({super.key, required this.partner});

  final String partner;

  @override
  ConsumerState<VoiceRecorder> createState() => _VoiceRecorderState();
}

class _VoiceRecorderState extends ConsumerState<VoiceRecorder> {
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _states;
  Timer? _ticker;
  final _watch = Stopwatch();
  _Step _step = _Step.ready;
  bool _denied = false;
  bool _starting = false;
  bool _playing = false;
  bool _pressed = false;
  bool _startedByThisPress = false;
  DateTime _pressedAt = DateTime.now();
  int _ms = 0;
  String? _path;

  @override
  void dispose() {
    _ticker?.cancel();
    _states?.cancel();
    _recorder?.dispose();
    _player?.dispose();
    _deleteFile();
    super.dispose();
  }

  void _deleteFile() {
    final path = _path;
    _path = null;
    if (path == null) return;
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
  }

  void _down() {
    _pressed = true;
    _pressedAt = DateTime.now();
    if (_step == _Step.ready && !_starting) {
      _startedByThisPress = true;
      _start();
    }
  }

  void _up() {
    if (!_pressed) return;
    _pressed = false;
    final quick =
        DateTime.now().difference(_pressedAt) < const Duration(milliseconds: 400);
    // A quick first tap keeps recording. Anything else stops it.
    if (_startedByThisPress && quick) {
      _startedByThisPress = false;
      return;
    }
    _startedByThisPress = false;
    if (_step == _Step.recording) _stop();
  }

  void _toggle() {
    if (_step == _Step.recording) {
      _stop();
    } else if (_step == _Step.ready && !_starting) {
      _start();
    }
  }

  Future<void> _start() async {
    _starting = true;
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission()) {
        if (mounted) setState(() => _denied = true);
        return;
      }
      final dir = await getTemporaryDirectory();
      _path =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      if (!mounted) return;
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc),
          path: _path!);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _watch
        ..reset()
        ..start();
      setState(() {
        _denied = false;
        _ms = 0;
        _step = _Step.recording;
      });
      _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (!mounted) return;
        setState(() => _ms = _watch.elapsedMilliseconds);
        if (_watch.elapsed >= _limit) _stop();
      });
      // The finger was already lifted while the microphone was starting.
      if (!_pressed && _startedByThisPress) _startedByThisPress = false;
    } catch (e) {
      debugPrint('recording did not start: $e');
      if (mounted) notify(context, 'Recording didn’t start. Try again.');
    } finally {
      _starting = false;
    }
  }

  Future<void> _stop() async {
    if (_step != _Step.recording) return;
    _ticker?.cancel();
    _watch.stop();
    final ms = _watch.elapsedMilliseconds.clamp(0, _limit.inMilliseconds);
    setState(() {
      _ms = ms;
      _step = _Step.recorded;
    });
    HapticFeedback.lightImpact();
    try {
      _path = await _recorder?.stop() ?? _path;
    } catch (e) {
      debugPrint('recording did not stop cleanly: $e');
    }
    if (ms < 600 && mounted) {
      _again();
      notify(context, 'Too short to keep. Hold a little longer.');
    }
  }

  void _again() {
    _player?.stop();
    _deleteFile();
    setState(() {
      _playing = false;
      _ms = 0;
      _step = _Step.ready;
    });
  }

  Future<void> _listen() async {
    final path = _path;
    if (path == null) return;
    if (_playing) {
      await _player?.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      final player = _player ??= AudioPlayer();
      _states ??= player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed && mounted) {
          setState(() => _playing = false);
        }
      });
      await player.setFilePath(path);
      if (!mounted) return;
      setState(() => _playing = true);
      unawaited(player.play());
    } catch (e) {
      debugPrint('preview did not play: $e');
      if (mounted) notify(context, 'That didn’t play. Record it again.');
    }
  }

  Future<void> _send() async {
    final id = ref.read(activeCoupleIdProvider).value;
    final path = _path;
    if (id == null || path == null) return;
    await _player?.stop();
    if (!mounted) return;
    setState(() {
      _playing = false;
      _step = _Step.sending;
    });
    try {
      await ref.read(voiceRepositoryProvider).send(
          coupleId: id, file: File(path), durationMs: _ms.clamp(1, 15000));
      if (!mounted) return;
      _again();
      notify(context, 'Voice note sent to ${widget.partner}.');
    } catch (e) {
      debugPrint('voice not sent: $e');
      if (!mounted) return;
      setState(() => _step = _Step.recorded);
      notify(context, 'Not sent. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (_denied) {
      return PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('The microphone is off', style: text.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Allow the microphone for Zero Miles in your phone’s settings, '
              'then come back.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 16),
            DeckButton(
              label: 'Open phone settings',
              onPressed: () async {
                final opened = await openPhoneSettings();
                if (!opened && context.mounted) {
                  notify(context, 'Open your phone’s settings to allow it.');
                }
              },
            ),
            const SizedBox(height: 10),
            DeckButton(
              label: 'Try again',
              kind: DeckButtonKind.onStock,
              onPressed: () => setState(() => _denied = false),
            ),
          ],
        ),
      );
    }
    final recording = _step == _Step.recording;
    final done = _step == _Step.recorded || _step == _Step.sending;
    final left = 1 - (_ms / _limit.inMilliseconds).clamp(0.0, 1.0);
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 230,
      decoration: BoxDecoration(
        color: recording ? AppColors.red : AppColors.stock,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: CustomPaint(
        foregroundPainter: recording ? _TimeLeftPainter(left) : null,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.mic,
                  size: 44, color: recording ? Colors.white : AppColors.red),
              const SizedBox(height: 12),
              Text(
                recording
                    ? '${(_limit.inSeconds - _ms / 1000).ceil()} seconds left'
                    : 'Hold to talk',
                style: text.headlineMedium?.copyWith(
                    color: recording ? Colors.white : AppColors.ink),
              ),
              const SizedBox(height: 4),
              Text(
                recording
                    ? 'Let go or tap to stop'
                    : 'Or tap to start. Up to 15 seconds.',
                style: text.labelMedium?.copyWith(
                    color: recording ? Colors.white : AppColors.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
    if (!done) {
      return Semantics(
        button: true,
        label: recording ? 'Stop recording' : 'Record a voice note',
        excludeSemantics: true,
        onTap: _toggle,
        child: Listener(
          onPointerDown: (_) => _down(),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: GestureDetector(
            // Holds the touch so the page does not scroll away mid-sentence.
            onVerticalDragUpdate: (_) {},
            onHorizontalDragUpdate: (_) {},
            child: card,
          ),
        ),
      );
    }
    final sending = _step == _Step.sending;
    return PlayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your voice note, ${_clock(_ms)}', style: text.titleLarge),
          const SizedBox(height: 6),
          Text('It’s gone 24 hours after you send it.',
              style: text.bodyMedium?.copyWith(color: AppColors.inkSoft)),
          const SizedBox(height: 18),
          DeckButton(
              label: 'Send to ${widget.partner}',
              busy: sending,
              onPressed: _send),
          const SizedBox(height: 10),
          DeckButton(
            label: _playing ? 'Stop' : 'Listen first',
            icon: _playing ? AppIcons.stop : AppIcons.play,
            kind: DeckButtonKind.onStock,
            onPressed: sending ? null : _listen,
          ),
          DeckLink(
            label: 'Record again',
            onStock: true,
            onPressed: sending ? null : _again,
          ),
        ],
      ),
    );
  }
}

/// The part of the card's edge that is still left.
class _TimeLeftPainter extends CustomPainter {
  const _TimeLeftPainter(this.left);

  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Path()
      ..addRRect(RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(8),
        const Radius.circular(AppRadii.card - 6),
      ));
    final metric = edge.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * left),
      Paint()
        ..color = AppColors.sun
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7,
    );
  }

  @override
  bool shouldRepaint(_TimeLeftPainter old) => old.left != left;
}
