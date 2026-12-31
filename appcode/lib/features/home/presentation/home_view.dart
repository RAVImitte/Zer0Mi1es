import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
import '../../box/box_art.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../matches/match.dart';
import '../../pet/pet.dart';
import '../../together/touch_provider.dart';
import 'home_copy.dart';
import 'widgets/card_hand.dart';
import 'widgets/couple_stage.dart';
import 'widgets/gesture_art.dart';
import 'widgets/hold_menu.dart';
import 'widgets/mood_bubbles.dart';
import 'widgets/partner_tags.dart';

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
    this.online = false,
    this.festive,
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

  /// Has the app open right now.
  final bool online;

  /// Dressed up for a birthday or anniversary, only on Home and only that day.
  final Figure? festive;

  StagePerson get onStage => StagePerson(
    figure: festive ?? figure,
    clothes: clothes,
    mood: face,
    scene: scene,
  );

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
    this.matches = const [],
    this.newInBox = 0,
    this.undrawn = false,
    this.pet,
  });

  final String partnerName;

  /// Null while unpaired.
  final Seat? partner;
  final Seat me;
  final List<HandCard> cards;
  final String? band;
  final TouchState touch;
  final String? header;

  /// What the two of you have in common today.
  final List<Match> matches;

  /// Voice messages in the box that were never played.
  final int newInBox;

  /// You never drew yourself, so this is a stand-in.
  final bool undrawn;

  /// Null until they pick one.
  final Pet? pet;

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
    required this.onMood,
    required this.onSleep,
    this.onOpenHeader,
    this.onTapTheirNote,
    this.onTapMyNote,
    this.talk,
    this.overlay,
    this.onCloseOverlay,
  });

  final HomeData data;

  /// Sends a gesture. Completes with false when it could not be sent.
  final Future<bool> Function(String type) onSend;

  /// Opens a card or a message.
  final ValueChanged<String> onOpen;
  final VoidCallback onSettings;
  final VoidCallback onPair;
  final ValueChanged<bool> onHold;

  /// You picked how you feel.
  final ValueChanged<String> onMood;

  /// Good night, or good morning when you are asleep.
  final VoidCallback onSleep;
  final VoidCallback? onOpenHeader;
  final VoidCallback? onTapTheirNote;
  final VoidCallback? onTapMyNote;

  /// A talk request or its answer.
  final Widget? talk;

  /// Lies over everything, for cards that come up one at a time.
  final Widget? overlay;

  /// Set when what lies on top may simply be closed.
  final VoidCallback? onCloseOverlay;

  @override
  State<HomeView> createState() => HomeViewState();
}

/// Whose side is open: your moods, or your partner's labels.
enum _Look { nobody, me, partner }

class HomeViewState extends State<HomeView> with TickerProviderStateMixin {
  final _stage = GlobalKey<CoupleStageState>();
  final _choices = GlobalKey<HoldChoicesState>();
  final List<Future<void> Function()> _queue = [];
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  _Look _look = _Look.nobody;
  late final _looking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 260),
  );

  /// How far the moon, or the sun, is pulled down over your side.
  late final _pull = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  double _pulled = 0;

  /// Letting go now says good night.
  static const _enough = 0.62;

  /// The card that is split into its choices.
  HandCard? _open;
  static const _choicesInset = 10.0;
  double? _fromX;
  SendOption? _flying;
  Rect _flyFrom = Rect.zero;
  Offset _flyTo = Offset.zero;
  String? _caption;
  String? _captionLine;
  Timer? _captionTimer;
  bool _sending = false;
  bool _playing = false;
  int _nextMatch = 0;

  @override
  void dispose() {
    _captionTimer?.cancel();
    _flight.dispose();
    _looking.dispose();
    _pull.dispose();
    super.dispose();
  }

  void say(String words) => _say(words);

  // Looking ---------------------------------------------------------------

  bool get _asleep => widget.data.me.face == FaceMood.asleep;

  /// Your moods come out of your head, or go back in.
  void lookAtMe() => _lookAt(_Look.me);

  /// You step aside, and lines name what your partner feels and wears.
  void lookAtPartner() => _lookAt(_Look.partner);

  void _lookAt(_Look who) {
    if (!widget.data.paired) return;
    if (_look == who) return _lookAway();
    HapticFeedback.selectionClick();
    setState(() => _look = who);
    AppMotion.reduced(context) ? _looking.value = 1 : _looking.forward(from: 0);
  }

  void _lookAway() {
    if (_look == _Look.nobody) return;
    final leaving = _look;
    void gone() {
      if (mounted && _look == leaving && _looking.value == 0) {
        setState(() => _look = _Look.nobody);
      }
    }

    if (AppMotion.reduced(context)) {
      _looking.value = 0;
      gone();
    } else {
      _looking.reverse().whenComplete(gone);
    }
  }

  void _feel(String mood) {
    HapticFeedback.lightImpact();
    _lookAway();
    widget.onMood(mood);
  }

  void _sleep() {
    _lookAway();
    widget.onSleep();
  }

  /// Down is good night. Someone asleep may swipe either way to get up.
  void _pullBy(double dy) {
    _pulled += dy;
    final far = (_asleep ? _pulled.abs() : math.max(0.0, _pulled)) / 120;
    final before = _pull.value >= _enough;
    _pull.value = far.clamp(0.0, 1.0);
    if (!before && _pull.value >= _enough) HapticFeedback.mediumImpact();
  }

  void _pullEnd() {
    final done = _pull.value >= _enough;
    _pulled = 0;
    if (done) _sleep();
    AppMotion.reduced(context) ? _pull.value = 0 : _pull.reverse();
  }

  void _say(String words, {String? line}) {
    _captionTimer?.cancel();
    setState(() {
      _caption = words;
      _captionLine = line;
    });
    _captionTimer = Timer(
      Duration(milliseconds: line == null ? 3200 : 4600),
      () {
        if (mounted) setState(() => _caption = null);
      },
    );
  }

  // Sending ---------------------------------------------------------------

  void _split(HandCard card, double fromX) {
    if (_open?.id == card.id) return;
    _lookAway();
    HapticFeedback.lightImpact();
    final me = context.findRenderObject()! as RenderBox;
    setState(() {
      _open = card;
      _fromX = me.globalToLocal(Offset(fromX, 0)).dx - _choicesInset;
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
      _flyFrom = Rect.fromPoints(
        me.globalToLocal(from.topLeft),
        me.globalToLocal(from.bottomRight),
      );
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
    _lookAway();
    unawaited(_stage.currentState?.play(type, fromMe: true));
    _say(sentText(type, widget.data.partnerName));
  }

  /// Something from the partner arrives and plays out.
  Future<void> receive(AwayDrop drop) => _inTurn(() async {
    _lookAway();
    unawaited(HapticFeedback.mediumImpact());
    _say(receivedText(drop.type, widget.data.partnerName));
    await _stage.currentState?.play(drop.type, fromMe: false);
  });

  /// You two match. Good days get confetti, bad days get closeness.
  Future<void> celebrate(Match match) => _inTurn(() async {
    _lookAway();
    unawaited(
      match.gentle
          ? HapticFeedback.lightImpact()
          : HapticFeedback.heavyImpact(),
    );
    _say(match.title, line: match.line);
    await _stage.currentState?.play(
      match.gentle ? 'Comfort' : 'Match',
      fromMe: true,
    );
  });

  /// One thing at a time between the two of you.
  Future<void> _inTurn(Future<void> Function() act) async {
    _queue.add(act);
    if (_playing) return;
    _playing = true;
    while (_queue.isNotEmpty && mounted) {
      await _queue.removeAt(0)();
    }
    _playing = false;
  }

  // Layout ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final covered = widget.overlay != null;
    final open = _open;
    final inset = math.max(12.0, MediaQuery.paddingOf(context).bottom + 6);
    final short = MediaQuery.sizeOf(context).height < 660;
    final hand = short ? 104.0 : 124.0;
    final talk = widget.talk;
    return PopScope(
      canPop: open == null && !covered && _look == _Look.nobody,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (open != null) {
          _close();
        } else if (covered) {
          widget.onCloseOverlay?.call();
        } else {
          _lookAway();
        }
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
                left: _choicesInset,
                right: _choicesInset,
                bottom: inset + hand + 8,
                child: Column(
                  children: [
                    Text(
                      open.id == 'love'
                          ? 'Goes to ${widget.data.partnerName} right away. '
                                'A promise opens first.'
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
                      labels: _choiceLabels,
                      artFor: _art,
                      onPick: _pick,
                      fromX: _fromX,
                    ),
                  ],
                ),
              ),
            ],
            if (covered) ...[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onCloseOverlay,
                  child: const ColoredBox(color: Color(0xEB2B1230)),
                ),
              ),
              SafeArea(child: widget.overlay!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _flyingCard(SendOption option) => AnimatedBuilder(
    animation: _flight,
    child: ChoiceFace(
      option: option,
      art: _art(option),
      width: _flyFrom.width,
      labels: _choiceLabels,
    ),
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

  /// Every choice on Home, so their words are all drawn at one size.
  List<String> get _choiceLabels => [
    for (final card in widget.data.cards)
      for (final choice in card.choices) choice.label,
  ];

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
    return Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        child: Icon(switch (option.id) {
          'note' => AppIcons.edit,
          'voice' => AppIcons.mic,
          'draw' => AppIcons.brush,
          _ => AppIcons.call,
        }, color: AppColors.ink),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final header = widget.data.header;
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: AppColors.onTable);
    if (_look == _Look.me) return _asking(context, style);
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
            if (widget.data.paired) _boxButton(),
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

  /// Stands where the countdown was while your moods are out.
  Widget _asking(BuildContext context, TextStyle? style) => SizedBox(
    height: 50,
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 6),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How are you?', style: style),
                  Text(
                    '${widget.data.partnerName} sees this for 12 hours',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.onTableSoft,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TableIconButton(
            icon: AppIcons.close,
            label: 'Close moods',
            onPressed: _lookAway,
          ),
        ],
      ),
    ),
  );

  Widget _boxButton() {
    final fresh = widget.data.newInBox;
    return Semantics(
      button: true,
      label: [
        'Your box',
        if (fresh == 1) '1 new voice note',
        if (fresh > 1) '$fresh new voice notes',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => widget.onOpen('box'),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => widget.onOpen('box'),
        child: SizedBox.square(
          dimension: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const BoxArt(size: 32),
              if (fresh > 0)
                Positioned(
                  top: 7,
                  right: 6,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: AppColors.sun,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scene(BuildContext context) {
    final data = widget.data;
    final partner = data.partner;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return AnimatedBuilder(
      animation: Listenable.merge([_looking, _pull]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final out = Curves.easeOutCubic.transform(_looking.value);
          final moods = _look == _Look.me ? out : 0.0;
          final tags = _look == _Look.partner ? out : 0.0;
          final pull = _pull.value;
          final compact = box.maxHeight < 330;
          final written = partner?.noteText != null || data.me.noteText != null;
          // Notes give way before the people do. A mark by the name says there
          // is one to read.
          const foot = 78.0;
          final notes = !compact && box.maxHeight - 140 * scale - foot >= 148;
          final usual = compact
              ? 44.0 * scale
              : 52.0 * scale + (notes && written ? 62 * scale : 14);
          // The two of them make room for the moods instead of hiding behind.
          final top = lerpDouble(
            usual,
            MoodBubbles.heightFor(box.maxWidth, scale),
            moods,
          )!;
          final bottom = !data.paired
              ? 34.0
              : compact
              ? 24.0
              : foot;
          final place = StagePlace(
            box.biggest,
            top: top,
            bottom: bottom,
            me: data.me.onStage,
            partner: partner?.onStage,
          );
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
                  pet: compact ? null : data.pet,
                  top: top,
                  bottom: bottom,
                  aside: tags,
                  pull: pull,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Half(
                        seat: data.me,
                        compact: compact,
                        showNote: notes,
                        moodPrompt: data.paired && data.me.mood == null
                            ? 'Set your mood'
                            : null,
                        onDraw:
                            data.paired && data.undrawn && data.me.mood != null
                            ? () => widget.onOpen('figure')
                            : null,
                        hint: data.paired
                            ? 'Change your mood'
                            : 'Change how you’re drawn',
                        shown: 1 - math.max(math.max(moods, tags), pull * 1.6),
                        onTap: data.paired
                            ? lookAtMe
                            : () => widget.onOpen('figure'),
                        onTapNote: widget.onTapMyNote,
                        onPull: data.paired ? _pullBy : null,
                        onPullEnd: _pullEnd,
                        sleepLabel: _asleep
                            ? 'Say good morning'
                            : 'Say good night',
                        onSleep: data.paired ? _sleep : null,
                      ),
                    ),
                    Expanded(
                      child: partner == null
                          ? const SizedBox.shrink()
                          : _Half(
                              seat: partner,
                              compact: compact,
                              showNote: notes,
                              hint: 'See how ${data.partnerName} is',
                              shown: 1 - moods,
                              onTap: lookAtPartner,
                              onTapNote: widget.onTapTheirNote,
                            ),
                    ),
                  ],
                ),
                if (data.pet case final pet?
                    when data.paired && !compact && _look != _Look.partner)
                  Positioned(
                    left: box.maxWidth / 2 - 36,
                    bottom: bottom - kPetInFront,
                    width: 72,
                    height: 74,
                    child: Semantics(
                      button: true,
                      label:
                          '${pet.name}, ${pet.stageText}. '
                          '${petLine(pet, data.partnerName)}',
                      excludeSemantics: true,
                      onTap: () => widget.onOpen('pet'),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onOpen('pet'),
                      ),
                    ),
                  ),
                if (data.paired && !compact)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Keeps the button in the middle with or without a match.
                        if (data.matches.isNotEmpty && _look != _Look.me)
                          const SizedBox(width: 56),
                        Flexible(
                          child: _look == _Look.me
                              ? _SleepButton(asleep: _asleep, onTap: _sleep)
                              : _HoldHands(
                                  band: data.band,
                                  touch: data.touch,
                                  partnerName: data.partnerName,
                                  onHold: widget.onHold,
                                ),
                        ),
                        if (data.matches.isNotEmpty && _look != _Look.me) ...[
                          const SizedBox(width: 8),
                          _MatchSticker(
                            match: data.matches.first,
                            onTap: () => celebrate(
                              data.matches[_nextMatch++ % data.matches.length],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (_look == _Look.partner && partner != null)
                  Positioned.fill(
                    child: PartnerTags(
                      open: _looking.value,
                      place: place,
                      mood: partner.mood,
                      clothes: partner.clothes,
                      dressed: partner.dressed,
                    ),
                  ),
                if (_look == _Look.me)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: MoodBubbles.heightFor(box.maxWidth, scale),
                    child: MoodBubbles(
                      open: _looking.value,
                      figure: data.me.figure,
                      clothes: data.me.clothes,
                      selected: data.me.mood,
                      head: place.myHead,
                      onPick: _feel,
                    ),
                  ),
                if (pull > 0.05)
                  Positioned(
                    left: 6,
                    width: box.maxWidth / 2 - 12,
                    top: math.max(top, 74) * 0.62 * pull + 30,
                    child: _PullHint(
                      words: pull < _enough
                          ? (_asleep ? 'Good morning' : 'Good night')
                          : _asleep
                          ? 'Let go for good morning'
                          : 'Let go for good night',
                      ready: pull >= _enough,
                      shown: math.min(1, pull * 2),
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  top: compact ? 50 * scale : 68 * scale,
                  child: IgnorePointer(child: _captionPill(context)),
                ),
              ],
            ),
          );
        },
      ),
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
                  child: Column(
                    children: [
                      Text(
                        words,
                        textAlign: TextAlign.center,
                        style:
                            (_captionLine == null
                                    ? Theme.of(context).textTheme.labelLarge
                                    : Theme.of(context).textTheme.titleLarge)
                                ?.copyWith(color: Colors.white),
                      ),
                      if (_captionLine != null)
                        Text(
                          _captionLine!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: Colors.white),
                        ),
                    ],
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

/// One person's side: who, when, and their note. How they feel and what they
/// wear is drawn, not written. Tapping them says it in words.
class _Half extends StatelessWidget {
  const _Half({
    required this.seat,
    required this.compact,
    required this.showNote,
    required this.hint,
    required this.onTap,
    this.shown = 1,
    this.moodPrompt,
    this.onDraw,
    this.onTapNote,
    this.onPull,
    this.onPullEnd,
    this.sleepLabel,
    this.onSleep,
  });

  final Seat seat;
  final bool compact;
  final bool showNote;

  final String hint;
  final VoidCallback onTap;

  /// Shown in place of a mood that was never set.
  final String? moodPrompt;

  /// Asks someone who still has the stand-in look to draw themselves.
  final VoidCallback? onDraw;
  final VoidCallback? onTapNote;

  /// How much of the name, time and note can be seen, 0 to 1.
  final double shown;

  /// A swipe on this person: how far it moved, then that it ended.
  final ValueChanged<double>? onPull;
  final VoidCallback? onPullEnd;

  /// The same as the swipe, for anyone who cannot make one.
  final String? sleepLabel;
  final VoidCallback? onSleep;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = sceneInk(seat.scene);
    final when = [?seat.time, ?seat.offset].join(', ');
    final note = seat.noteText;
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (seat.online) ...[const _HereLight(), const SizedBox(width: 7)],
        Text(
          seat.name,
          maxLines: 1,
          style: text.titleLarge?.copyWith(color: ink),
        ),
        if (note != null && !showNote) ...[
          const SizedBox(width: 6),
          Icon(AppIcons.chat, size: 19, color: ink),
        ],
      ],
    );
    final prompt = moodPrompt == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.stock,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Text(moodPrompt!, style: text.labelMedium),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          button: true,
          label: [
            seat.name,
            if (seat.online) 'In the app now',
            ?seat.mood,
            if (when.isNotEmpty) when,
            if (seat.dressed) 'Wearing: ${seat.clothes.words}',
            if (note != null && !showNote) 'Note: $note',
          ].join('. '),
          hint: hint,
          customSemanticsActions: {
            if (onSleep != null && sleepLabel != null)
              CustomSemanticsAction(label: sleepLabel!): onSleep!,
          },
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onVerticalDragUpdate: onPull == null
                ? null
                : (drag) => onPull!(drag.delta.dy),
            onVerticalDragEnd: onPull == null ? null : (_) => onPullEnd?.call(),
            onVerticalDragCancel: onPull == null ? null : onPullEnd,
          ),
        ),
        IgnorePointer(
          ignoring: shown < 0.9,
          child: Opacity(
            opacity: shown.clamp(0.0, 1.0),
            child: ExcludeSemantics(
              excluding: shown < 0.9,
              child: Padding(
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
                                    if (prompt != null) ...[
                                      const SizedBox(width: 6),
                                      prompt,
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
                                        style: text.labelSmall?.copyWith(
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                  if (prompt != null) ...[
                                    const SizedBox(height: 4),
                                    fit(prompt),
                                  ],
                                ],
                              ),
                      ),
                    ),
                    if (onDraw != null && !compact && note == null)
                      Semantics(
                        button: true,
                        label: 'Draw yourself',
                        excludeSemantics: true,
                        onTap: onDraw,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onDraw,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 5, 12, 16),
                            child: fit(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.stock,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.control,
                                  ),
                                ),
                                child: Text(
                                  'Draw yourself',
                                  style: text.labelMedium,
                                ),
                              ),
                            ),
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
            ),
          ),
        ),
      ],
    );
  }
}

/// Where "Hold hands" was, while your moods are out. It also teaches the swipe.
class _SleepButton extends StatelessWidget {
  const _SleepButton({required this.asleep, required this.onTap});

  final bool asleep;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.stock,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    asleep ? AppIcons.wake : AppIcons.sleep,
                    size: 24,
                    color: AppColors.ink,
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asleep ? 'Say good morning' : 'Say good night',
                        style: text.labelMedium,
                      ),
                      Text(
                        asleep
                            ? 'or swipe up on yourself'
                            : 'or swipe down on yourself',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.inkSoft,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hangs under the moon you are pulling down.
class _PullHint extends StatelessWidget {
  const _PullHint({
    required this.words,
    required this.ready,
    required this.shown,
  });

  final String words;
  final bool ready;
  final double shown;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Opacity(
      opacity: shown,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: ready ? AppColors.sun : AppColors.stock,
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Text(words, style: Theme.of(context).textTheme.labelMedium),
          ),
        ),
      ),
    ),
  );
}

/// They have the app open right now.
class _HereLight extends StatelessWidget {
  const _HereLight();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 500),
    curve: Curves.elasticOut,
    builder: (context, grown, child) =>
        Transform.scale(scale: grown, child: child),
    child: Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: const Color(0xFF37D67A),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Color(0x9937D67A), blurRadius: 9, spreadRadius: 1),
        ],
      ),
    ),
  );
}

/// You match today. Tap to see it again.
class _MatchSticker extends StatelessWidget {
  const _MatchSticker({required this.match, required this.onTap});

  final Match match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: match.party ? match.title : 'You match today: ${match.title}',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Transform.rotate(
        angle: 0.12,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: match.gentle ? AppColors.morning : AppColors.sun,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2.5),
          ),
          child: const CustomPaint(painter: _TwoHearts()),
        ),
      ),
    ),
  );
}

class _TwoHearts extends CustomPainter {
  const _TwoHearts();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    for (final (at, color) in const [
      (Offset(0.36, 0.42), AppColors.red),
      (Offset(0.63, 0.55), AppColors.blush),
    ]) {
      final heart = heartPath(
        Offset(size.width * at.dx, size.height * at.dy),
        size.width * 0.19,
      );
      canvas
        ..drawPath(heart, Paint()..color = color)
        ..drawPath(heart, line);
    }
  }

  @override
  bool shouldRepaint(_TwoHearts old) => false;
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
