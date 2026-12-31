import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/partner_scene.dart';
import '../../../core/widgets/app_offline_banner.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../connection/domain/love_drop_message.dart';
import '../../figure/domain/figure.dart';
import '../../together/touch_provider.dart';
import 'home_copy.dart';
import 'widgets/card_hand.dart';
import 'widgets/couple_stage.dart';
import 'widgets/gesture_art.dart';
import 'widgets/hold_menu.dart';

/// One person, as Home shows them.
@immutable
class Seat {
  const Seat({
    required this.name,
    required this.time,
    required this.figure,
    required this.clothes,
    required this.dressed,
    required this.face,
    required this.scene,
    this.mood,
    this.offset,
    this.note,
    this.noteEmoji,
  });

  final String name;
  final String? time;

  /// "8½ hours ahead".
  final String? offset;
  final String? mood;
  final FaceMood face;
  final Figure figure;
  final Clothes clothes;

  /// False until today's outfit is picked.
  final bool dressed;
  final PartnerScene scene;
  final String? note;
  final String? noteEmoji;

  StagePerson get onStage =>
      StagePerson(figure: figure, clothes: clothes, mood: face, scene: scene);

  String? get noteText => (note ?? '').isEmpty
      ? null
      : [if ((noteEmoji ?? '').isNotEmpty) noteEmoji!, note!].join(' ');
}

@immutable
class HomeData {
  const HomeData({
    required this.partnerName,
    required this.partner,
    required this.me,
    this.cards = const [],
    this.band,
    this.touch = const TouchState(),
    this.header,
  });

  final String partnerName;

  /// Null while unpaired.
  final Seat? partner;
  final Seat me;
  final List<HandCard> cards;
  final String? band;
  final TouchState touch;
  final String? header;

  bool get paired => partner != null;
}

class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    required this.data,
    required this.onSend,
    required this.onOpen,
    required this.onSettings,
    required this.onPair,
    required this.onHold,
    this.onOpenHeader,
    this.onTapTheirNote,
    this.onTapMyNote,
    this.talk,
    this.overlay,
  });

  final HomeData data;

  /// Sends a gesture. Completes with false when it could not be sent.
  final Future<bool> Function(String type) onSend;

  /// Opens a card, a message, or 'me' and 'partner'.
  final ValueChanged<String> onOpen;
  final VoidCallback onSettings;
  final VoidCallback onPair;
  final ValueChanged<bool> onHold;
  final VoidCallback? onOpenHeader;
  final VoidCallback? onTapTheirNote;
  final VoidCallback? onTapMyNote;

  /// A talk request or its answer.
  final Widget? talk;

  /// Covers everything, for things shown one at a time.
  final Widget? overlay;

  @override
  State<HomeView> createState() => HomeViewState();
}

class HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  final _stage = GlobalKey<CoupleStageState>();
  final _choices = GlobalKey<HoldChoicesState>();
  final List<AwayDrop> _queue = [];
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  /// The card that is split into its choices.
  HandCard? _open;
  double? _fromX;
  SendOption? _flying;
  Rect _flyFrom = Rect.zero;
  Offset _flyTo = Offset.zero;
  String? _caption;
  Timer? _captionTimer;
  bool _sending = false;
  bool _receiving = false;

  @override
  void dispose() {
    _captionTimer?.cancel();
    _flight.dispose();
    super.dispose();
  }

  void _say(String words) {
    _captionTimer?.cancel();
    setState(() => _caption = words);
    _captionTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _caption = null);
    });
  }

  // Sending ---------------------------------------------------------------

  void _split(HandCard card, double fromX) {
    if (_open?.id == card.id) return;
    HapticFeedback.lightImpact();
    setState(() {
      _open = card;
      _fromX = fromX;
    });
  }

  void _close() => setState(() => _open = null);

  void _pick(SendOption option, Rect from) {
    _close();
    option.now ? _send(option, from) : widget.onOpen(option.id);
  }

  Future<void> _send(SendOption option, Rect from) async {
    if (_sending) return;
    _sending = true;
    unawaited(HapticFeedback.mediumImpact());
    final sending = widget.onSend(option.id);
    await _fly(option, from);
    if (!mounted) return;
    unawaited(_stage.currentState?.play(option.id, fromMe: true));
    final sent = await sending;
    _sending = false;
    if (!mounted) return;
    if (sent) {
      _say(sentText(option.id, widget.data.partnerName));
    } else {
      // Nothing left the phone, so the card comes back.
      _stage.currentState?.stop();
      await _fly(option, from, back: true);
    }
  }

  /// The card travels between the hand and the two of you.
  Future<void> _fly(SendOption option, Rect from, {bool back = false}) async {
    final me = context.findRenderObject() as RenderBox?;
    final stage = _stage.currentContext?.findRenderObject() as RenderBox?;
    if (me == null ||
        stage == null ||
        from.isEmpty ||
        AppMotion.reduced(context)) {
      return;
    }
    setState(() {
      _flying = option;
      _flyFrom = me.globalToLocal(from.topLeft) & from.size;
      _flyTo = me.globalToLocal(
        stage.localToGlobal(
          stage.size.center(Offset(0, stage.size.height * 0.1)),
        ),
      );
    });
    await (back ? _flight.reverse(from: 1) : _flight.forward(from: 0));
    if (mounted) setState(() => _flying = null);
  }

  /// Plays something that was sent from another sheet, such as a note.
  void playMine(String type) {
    unawaited(_stage.currentState?.play(type, fromMe: true));
    _say(sentText(type, widget.data.partnerName));
  }

  /// Something from the partner arrives and plays out.
  Future<void> receive(AwayDrop drop) async {
    _queue.add(drop);
    if (_receiving) return;
    _receiving = true;
    while (_queue.isNotEmpty && mounted) {
      final next = _queue.removeAt(0);
      unawaited(HapticFeedback.mediumImpact());
      _say(receivedText(next.type, widget.data.partnerName));
      await _stage.currentState?.play(next.type, fromMe: false);
    }
    _receiving = false;
  }

  // Layout ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final covered = widget.overlay != null;
    final open = _open;
    final inset = math.max(12.0, MediaQuery.paddingOf(context).bottom + 6);
    final short = MediaQuery.sizeOf(context).height < 660;
    final hand = short ? 128.0 : 166.0;
    final talk = widget.talk;
    return PopScope(
      canPop: open == null && !covered,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && open != null) _close();
      },
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: covered || open != null,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _header(context),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: AppOfflineBanner(),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: _scene(context),
                      ),
                    ),
                    if (talk != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: talk,
                      ),
                    if (!widget.data.paired)
                      _pairing(context)
                    else ...[
                      const SizedBox(height: 4),
                      CardHand(
                        cards: widget.data.cards,
                        height: hand,
                        onOpen: (card) => widget.onOpen(card.id),
                        onSplit: _split,
                        onSlide: (at) => _choices.currentState?.slide(at),
                        onRelease: () => _choices.currentState?.release(),
                      ),
                    ],
                    SizedBox(height: inset),
                  ],
                ),
              ),
            ),
            if (_flying != null) _flyingCard(_flying!),
            if (open != null) ...[
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: 'Close',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    child: const ColoredBox(color: Color(0xC72B1230)),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: inset + hand - 14,
                child: Column(
                  children: [
                    Text(
                      open.id == 'love'
                          ? 'Pick one to send it to ${widget.data.partnerName} now'
                          : 'Pick one to start',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    HoldChoices(
                      key: _choices,
                      options: open.choices,
                      artFor: _art,
                      onPick: _pick,
                      fromX: _fromX,
                    ),
                  ],
                ),
              ),
            ],
            if (covered)
              ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(child: widget.overlay!),
              ),
          ],
        ),
      ),
    );
  }

  Widget _flyingCard(SendOption option) => AnimatedBuilder(
    animation: _flight,
    child: ChoiceFace(option: option, art: _art(option), width: _flyFrom.width),
    builder: (context, child) {
      final t = Curves.easeInOut.transform(_flight.value);
      final lift = math.sin(t * math.pi) * 30;
      final at = Offset.lerp(_flyFrom.center, _flyTo, t)!;
      return Positioned(
        left: at.dx - _flyFrom.width / 2,
        top: at.dy - lift - 61,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Opacity(
              opacity: (1 - (t - 0.8).clamp(0.0, 0.2) * 5),
              child: Transform.rotate(
                angle: 0.3 * t,
                child: Transform.scale(scale: 1 - 0.6 * t, child: child),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _art(SendOption option) {
    if (GestureArt.types.contains(option.label)) {
      final me = widget.data.me, partner = widget.data.partner ?? me;
      return GestureArt(
        type: option.label,
        me: me.figure,
        myClothes: me.clothes,
        partner: partner.figure,
        partnerClothes: partner.clothes,
      );
    }
    return FittedBox(
      child: Icon(switch (option.id) {
        'note' => AppIcons.edit,
        'voice' => AppIcons.mic,
        _ => AppIcons.call,
      }, color: AppColors.ink),
    );
  }

  Widget _header(BuildContext context) {
    final header = widget.data.header;
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: AppColors.onTable);
    return SizedBox(
      height: 50,
      child: Padding(
        padding: const EdgeInsets.only(left: 8, right: 6),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: header == null
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text('Zero Miles', style: style),
                      )
                    : TextButton(
                        onPressed: widget.onOpenHeader,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.onTable,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: style,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(header, maxLines: 1),
                        ),
                      ),
              ),
            ),
            TableIconButton(
              icon: AppIcons.settings,
              label: 'Settings',
              onPressed: widget.onSettings,
            ),
          ],
        ),
      ),
    );
  }

  Widget _scene(BuildContext context) {
    final data = widget.data;
    final partner = data.partner;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 330;
        final written = partner?.noteText != null || data.me.noteText != null;
        // Notes give way before the people do. A mark by the mood says there
        // is one to read.
        final foot = 84 + 30 * scale;
        final notes = !compact && box.maxHeight - 140 * scale - foot >= 148;
        final top = compact
            ? 44.0 * scale
            : 78.0 * scale + (notes && written ? 62 * scale : 16);
        final bottom = !data.paired
            ? 34.0
            : compact
            ? 24.0
            : foot;
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CoupleStage(
                key: _stage,
                partner: partner?.onStage,
                me: data.me.onStage,
                touch: data.touch,
                top: top,
                bottom: bottom,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: partner == null
                        ? const SizedBox.shrink()
                        : _Half(
                            seat: partner,
                            compact: compact,
                            showNote: notes,
                            wearing: partner.dressed
                                ? partner.clothes.pieces
                                : const ['No outfit yet'],
                            hint: 'See how ${data.partnerName} is',
                            onTap: () => widget.onOpen('partner'),
                            onTapNote: widget.onTapTheirNote,
                          ),
                  ),
                  Expanded(
                    child: _Half(
                      seat: data.me,
                      compact: compact,
                      showNote: notes,
                      moodPrompt: data.paired ? 'Set your mood' : null,
                      wearing: !data.paired
                          ? null
                          : data.me.dressed
                          ? data.me.clothes.pieces
                          : const ['Pick today’s outfit'],
                      hint: data.paired
                          ? 'Change your mood'
                          : 'Change how you’re drawn',
                      onTap: () => widget.onOpen(data.paired ? 'me' : 'figure'),
                      onTapNote: widget.onTapMyNote,
                    ),
                  ),
                ],
              ),
              if (data.paired && !compact)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Center(
                    child: _HoldHands(
                      band: data.band,
                      touch: data.touch,
                      partnerName: data.partnerName,
                      onHold: widget.onHold,
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                top: compact ? 50 * scale : 92 * scale,
                child: IgnorePointer(child: _captionPill(context)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _captionPill(BuildContext context) {
    final words = _caption;
    return Center(
      child: AnimatedSwitcher(
        duration: AppMotion.base,
        switchInCurve: AppMotion.reduced(context)
            ? Curves.linear
            : Curves.easeOutBack,
        transitionBuilder: (child, animation) => AppMotion.reduced(context)
            ? FadeTransition(opacity: animation, child: child)
            : ScaleTransition(scale: animation, child: child),
        child: words == null
            ? const SizedBox.shrink()
            : Semantics(
                key: ValueKey(words),
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Text(
                    words,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: Colors.white),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _pairing(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Someone’s missing', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Pair with a six-character code and they’ll stand next to you.',
              style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
            ),
            const SizedBox(height: 14),
            DeckButton(
              label: 'Pair with your partner',
              onPressed: widget.onPair,
            ),
          ],
        ),
      ),
    );
  }
}

/// One person's side: who, how, when, their note, and what they are wearing.
class _Half extends StatelessWidget {
  const _Half({
    required this.seat,
    required this.compact,
    required this.showNote,
    required this.wearing,
    required this.hint,
    required this.onTap,
    this.moodPrompt,
    this.onTapNote,
  });

  final Seat seat;
  final bool compact;
  final bool showNote;

  /// One line for each piece, so nothing is cut off.
  final List<String>? wearing;
  final String hint;
  final VoidCallback onTap;

  /// Shown in place of a mood that was never set.
  final String? moodPrompt;
  final VoidCallback? onTapNote;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = sceneInk(seat.scene);
    final mood = seat.mood ?? moodPrompt;
    final when = [?seat.time, ?seat.offset].join(', ');
    final note = seat.noteText;
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
    final name = Text(
      seat.name,
      maxLines: 1,
      style: text.titleLarge?.copyWith(color: ink),
    );
    final feeling = mood == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.stock,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(mood, style: text.labelMedium),
                if (note != null && !showNote) ...[
                  const SizedBox(width: 6),
                  Icon(AppIcons.chat, size: 17, color: AppColors.red),
                ],
              ],
            ),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          button: true,
          label: [
            seat.name,
            ?seat.mood,
            if (when.isNotEmpty) when,
            if (seat.dressed) 'Wearing: ${seat.clothes.words}',
            if (note != null && !showNote) 'Note: $note',
          ].join('. '),
          hint: hint,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
          child: Column(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: compact
                      ? fit(
                          Row(
                            children: [
                              name,
                              if (feeling != null) ...[
                                const SizedBox(width: 6),
                                feeling,
                              ],
                            ],
                          ),
                        )
                      : Column(
                          children: [
                            fit(name),
                            const SizedBox(height: 2),
                            if (when.isNotEmpty)
                              fit(
                                Text(
                                  when,
                                  style: text.labelSmall?.copyWith(color: ink),
                                ),
                              ),
                            const SizedBox(height: 4),
                            if (feeling != null) fit(feeling),
                          ],
                        ),
                ),
              ),
              if (note != null && showNote) ...[
                const SizedBox(height: 5),
                _Bubble(name: seat.name, text: note, onTap: onTapNote),
              ],
            ],
          ),
        ),
        if (wearing != null && !compact)
          Positioned(
            left: 6,
            right: 6,
            bottom: 62,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Column(
                  children: [
                    for (final piece in wearing!)
                      fit(
                        Text(
                          piece,
                          maxLines: 1,
                          style: text.labelSmall?.copyWith(
                            color: seat.scene == PartnerScene.night
                                ? Colors.white
                                : AppColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// What someone wrote, said from above their head.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.name, required this.text, this.onTap});

  final String name;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: '$name’s note: $text',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: const _BubblePainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 15),
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height - 8),
          const Radius.circular(16),
        ),
      );
    final tail = Path()
      ..moveTo(size.width / 2 - 8, size.height - 10)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width / 2 + 8, size.height - 10)
      ..close();
    canvas.drawPath(
      Path.combine(PathOperation.union, body, tail),
      Paint()..color = AppColors.stock,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => false;
}

/// Press to hold out a hand. When both press, the two of them hold hands and
/// both phones buzz.
class _HoldHands extends StatelessWidget {
  const _HoldHands({
    required this.band,
    required this.touch,
    required this.partnerName,
    required this.onHold,
  });

  final String? band;
  final TouchState touch;
  final String partnerName;
  final ValueChanged<bool> onHold;

  @override
  Widget build(BuildContext context) {
    final (label, active) = switch (touch) {
      TouchState(together: true) => ('Holding hands', true),
      TouchState(theirs: true) => ('$partnerName is reaching for you', true),
      TouchState(mine: true) => ('Reaching for $partnerName', false),
      _ => ('Hold hands', false),
    };
    final text = Theme.of(context).textTheme;
    final quiet = !touch.mine && !touch.theirs;
    return Semantics(
      liveRegion: touch.theirs,
      button: true,
      label: [label, if (quiet) ?band].join(', '),
      hint: 'Press and hold at the same time as $partnerName',
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onHold(true),
        onPointerUp: (_) => onHold(false),
        onPointerCancel: (_) => onHold(false),
        // Presses here must not open the person underneath.
        child: GestureDetector(
          onTap: () {},
          child: AnimatedContainer(
            duration: AppMotion.fast,
            constraints: const BoxConstraints(minHeight: 48, minWidth: 150),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            decoration: BoxDecoration(
              color: active ? AppColors.red : AppColors.stock,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: active ? Colors.white : AppColors.ink,
                  ),
                ),
                if (band != null && quiet)
                  Text(
                    band!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.inkSoft,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
