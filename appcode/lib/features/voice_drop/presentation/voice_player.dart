import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/play_card.dart';
import '../data/supabase_voice_repository.dart';
import '../domain/voice_drop.dart';
import 'providers/voice_providers.dart';
import 'voice_star.dart';

String voiceLength(int ms) =>
    '0:${(ms / 1000).ceil().toString().padLeft(2, '0')}';

String voiceLeft(VoiceDrop voice) {
  final left = voice.expiresAt.difference(DateTime.now()).inHours;
  return left < 1 ? 'Gone within the hour' : 'Gone in $left h';
}

/// "0:09. Mira, 6:11 pm. Gone in 8 h". A starred one goes nowhere.
String voiceFacts(VoiceDrop voice, [String? from]) => [
  voiceLength(voice.durationMs),
  ?from,
  if (!voice.starred) voiceLeft(voice),
].join('. ');

/// Plays one voice note wherever it is shown.
mixin VoicePlayer<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  VoiceDrop get voice;

  AudioPlayer? _player;
  final _listening = <StreamSubscription<Object?>>[];
  bool playing = false;
  bool loading = false;

  /// How much has been heard, 0 to 1.
  final heardSoFar = ValueNotifier<double>(0);

  @override
  void dispose() {
    for (final one in _listening) {
      one.cancel();
    }
    _player?.dispose();
    heardSoFar.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (playing) {
      await _player?.stop();
      heardSoFar.value = 0;
      if (mounted) setState(() => playing = false);
      return;
    }
    setState(() => loading = true);
    try {
      var player = _player;
      if (player == null) {
        player = _player = AudioPlayer();
        _listening
          ..add(
            player.playerStateStream.listen((state) {
              if (state.processingState == ProcessingState.completed &&
                  mounted) {
                heardSoFar.value = 0;
                setState(() => playing = false);
              }
            }),
          )
          ..add(
            player.positionStream.listen((at) {
              if (mounted && playing) {
                heardSoFar.value = (at.inMilliseconds / voice.durationMs).clamp(
                  0.0,
                  1.0,
                );
              }
            }),
          );
      }
      await player.setUrl(
        await ref.read(voiceRepositoryProvider).signedUrl(voice.storagePath),
      );
      if (!mounted) return;
      setState(() {
        loading = false;
        playing = true;
      });
      unawaited(ref.read(heardVoicesProvider.notifier).heard(voice.id));
      unawaited(player.play());
    } catch (e) {
      debugPrint('voice did not play: $e');
      if (!mounted) return;
      setState(() => loading = false);
      notify(context, 'That didn’t play. Check your connection and try again.');
    }
  }
}

/// One line in the box.
class VoiceRow extends ConsumerStatefulWidget {
  const VoiceRow({super.key, required this.voice, required this.from});

  final VoiceDrop voice;

  /// "Mira, 6:11 pm".
  final String from;

  @override
  ConsumerState<VoiceRow> createState() => _VoiceRowState();
}

class _VoiceRowState extends ConsumerState<VoiceRow> with VoicePlayer {
  @override
  VoiceDrop get voice => widget.voice;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heard =
        voice.onlyStarred || ref.watch(heardVoicesProvider).contains(voice.id);
    final length = voiceLength(voice.durationMs);
    final play = Semantics(
      button: true,
      label:
          '${playing ? 'Stop' : 'Play'} voice note, $length, ${widget.from}'
          '${heard ? '' : ', new'}',
      excludeSemantics: true,
      onTap: loading ? null : toggle,
      child: InkWell(
        onTap: loading ? null : toggle,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, voice.canStar ? 4 : 16, 12),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 28,
                child: loading
                    ? const CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.ink,
                      )
                    : Icon(playing ? AppIcons.stop : AppIcons.play, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 24,
                      child: VoiceWave(seed: voice.id, heard: heardSoFar),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      voiceFacts(voice, widget.from),
                      style: text.labelSmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return PlayCard(
      radius: AppRadii.control,
      color: heard ? AppColors.stock : AppColors.sun,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(child: play),
          if (voice.canStar) ...[
            VoiceStar(voice: voice),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// A voice note that came up on Home, played right there.
class VoiceCard extends ConsumerStatefulWidget {
  const VoiceCard({super.key, required this.voice});

  final VoiceDrop voice;

  @override
  ConsumerState<VoiceCard> createState() => _VoiceCardState();
}

class _VoiceCardState extends ConsumerState<VoiceCard> with VoicePlayer {
  @override
  VoiceDrop get voice => widget.voice;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            child: Semantics(
              container: true,
              button: true,
              label: playing ? 'Stop' : 'Play voice note',
              excludeSemantics: true,
              onTap: loading ? null : toggle,
              child: Material(
                color: AppColors.sun,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.ink, width: 3),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: loading ? null : toggle,
                  child: SizedBox.square(
                    dimension: 96,
                    child: Center(
                      child: loading
                          ? const SizedBox.square(
                              dimension: 34,
                              child: CircularProgressIndicator(
                                strokeWidth: 4,
                                color: AppColors.ink,
                              ),
                            )
                          : Icon(
                              playing ? AppIcons.stop : AppIcons.play,
                              size: 46,
                              color: AppColors.ink,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 44,
          width: double.infinity,
          child: VoiceWave(seed: voice.id, heard: heardSoFar),
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Text(
                voiceFacts(voice),
                style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
              ),
              if (voice.canStar) VoiceStar(voice: voice),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bars that fill as it plays. The shape is decoration, not the real sound.
class VoiceWave extends StatelessWidget {
  const VoiceWave({super.key, required this.seed, required this.heard});

  final String seed;
  final ValueNotifier<double> heard;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _WavePainter(seed.hashCode, heard),
    child: const SizedBox.expand(),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.seed, this.heard) : super(repaint: heard);

  final int seed;
  final ValueNotifier<double> heard;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final count = (size.width / 9).floor();
    for (var i = 0; i < count; i++) {
      final tall =
          size.height *
          (0.25 + 0.75 * random.nextDouble()) *
          (i.isOdd ? 1 : .7);
      final x = (i + 0.5) * size.width / count;
      canvas.drawLine(
        Offset(x, (size.height - tall) / 2 + 2),
        Offset(x, (size.height + tall) / 2 - 2),
        Paint()
          ..color = i / count < heard.value
              ? AppColors.red
              : AppColors.ink.withValues(alpha: 0.35)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4.5,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.seed != seed;
}
