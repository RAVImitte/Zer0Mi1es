import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../streaks/streak.dart';
import '../../../today/presentation/providers/ritual_providers.dart';
import 'hold_menu.dart';
import 'stage_art.dart';
import 'streak_bubble.dart';

/// One card in the hand.
@immutable
class HandCard {
  const HandCard({
    required this.id,
    required this.label,
    required this.status,
    required this.art,
    Color fill = AppColors.stock,
    Color ink = AppColors.ink,
    this.stage,
    this.fresh = false,
    this.streak,
    this.choices = const [],
    this.hint,
  }) : _fill = fill,
       _ink = ink;

  final String id;
  final String label;

  /// Two words at most: it is read on a card as wide as a thumb.
  final String status;
  final Widget art;
  final Color _fill;
  final Color _ink;

  /// How far today's shared thing is. It decides how the card looks.
  final CardStage? stage;

  Color get fill => stage?.fill ?? _fill;
  Color get ink => stage?.ink ?? _ink;

  /// Something new arrived here.
  final bool fresh;

  /// Days in a row you both did this.
  final Streak? streak;

  /// What the card splits into. Empty when it simply opens.
  final List<SendOption> choices;

  /// Read aloud: what is inside.
  final String? hint;
}

/// Cards held like a hand: fanned along a curve, each tucked a little under
/// the next, all of them in sight. The one under your finger grows, sliding
/// sideways moves along the fan, and flicking a card up plays it. A card with
/// choices splits as it comes up, and the same finger can pick one.
class CardHand extends StatefulWidget {
  const CardHand({
    super.key,
    required this.cards,
    required this.height,
    required this.onOpen,
    required this.onSplit,
    required this.onSlide,
    required this.onRelease,
  });

  final List<HandCard> cards;
  final double height;
  final ValueChanged<HandCard> onOpen;

  /// The card, and where its middle is on screen.
  final void Function(HandCard card, double fromX) onSplit;

  /// The finger that split a card is still down and moving.
  final ValueChanged<Offset> onSlide;
  final VoidCallback onRelease;

  @override
  State<CardHand> createState() => _CardHandState();
}

/// Where the finger is in what it is doing.
enum _Doing { nothing, waiting, browsing, pulling, choosing }

class _CardHandState extends State<CardHand> with TickerProviderStateMixin {
  /// Room for the outer cards to lean into.
  static const _side = 14.0;

  /// How far up a card goes before letting go plays it.
  static const _far = 40.0;

  late final _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 170),
  );
  late final _along = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
  );
  late final _lift = AnimationController.unbounded(vsync: this);
  late final _moves = Listenable.merge([_grow, _along, _lift]);

  double _from = 0;
  int _focus = 0;
  int? _pointer;
  _Doing _doing = _Doing.nothing;
  Offset _start = Offset.zero;
  bool _ready = false;
  Timer? _hold;
  Size _size = Size.zero;

  @override
  void dispose() {
    _hold?.cancel();
    _grow.dispose();
    _along.dispose();
    _lift.dispose();
    super.dispose();
  }

  double get _at => _from + (_focus - _from) * _along.value;

  int get _count => widget.cards.length;

  double get _tall => math.min(_size.height - 18, _room / _count * 1.95);

  /// On a wide screen the hand stays a hand, in the middle.
  double get _room =>
      math.min(_size.width - _side * 2, (_size.height - 18) * 0.66 * _count);
  double get _left => (_size.width - _room) / 2;

  /// How much of a card lies under the next one.
  double get _tuck => _room / _count * 0.24;

  /// What shows of each card.
  double get _slot => (_room - _tuck) / _count;

  /// The curve the cards are held along. The outer ones lean about 13 degrees.
  double get _radius => (_room - _slot) / 2 / 0.22;

  /// Where along the hand a finger is, following the lean of the cards.
  double _alongHand(Offset at) {
    final middle = _size.width / 2;
    final up = _size.height / 2 - at.dy.clamp(0.0, _size.height);
    return middle + math.atan2(at.dx - middle, _radius + up) * _radius;
  }

  int _under(Offset at) =>
      ((_alongHand(at) - _left) / _slot).floor().clamp(0, _count - 1);

  void _focusOn(int index, {bool jump = false}) {
    if (index == _focus && !jump) return;
    _from = jump ? index.toDouble() : _at;
    _focus = index;
    _along.value = 0;
    jump || AppMotion.reduced(context) ? _along.value = 1 : _along.forward();
  }

  void _rise() => AppMotion.reduced(context) ? _grow.value = 1 : _grow.forward();

  void _rest() {
    _hold?.cancel();
    _pointer = null;
    _ready = false;
    _doing = _Doing.nothing;
    if (AppMotion.reduced(context)) {
      _grow.value = 0;
      _lift.value = 0;
    } else {
      _grow.reverse();
      _lift.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
      );
    }
  }

  void _split() {
    _hold?.cancel();
    final card = widget.cards[_focus];
    _doing = _Doing.choosing;
    _lift.value = 0;
    _grow.reverse();
    widget.onSplit(card, _middle(_focus));
  }

  /// Where a resting card's middle is on screen.
  double _middle(int index) {
    final box = context.findRenderObject()! as RenderBox;
    return box
        .localToGlobal(Offset(_left + _slot * index + (_slot + _tuck) / 2, 0))
        .dx;
  }

  void _play(HandCard card) =>
      card.choices.isEmpty ? widget.onOpen(card) : _split();

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    // Beside the hand there is nothing to pick up.
    final along = _alongHand(event.localPosition);
    if (along < _left - _side || along > _left + _room + _side) return;
    _pointer = event.pointer;
    _doing = _Doing.waiting;
    _start = event.localPosition;
    _lift
      ..stop()
      ..value = 0;
    _focusOn(_under(event.localPosition), jump: _grow.value == 0);
    _rise();
    _hold?.cancel();
    if (widget.cards[_focus].choices.isNotEmpty) {
      // Short enough to feel instant, long enough that a slide wins.
      _hold = Timer(const Duration(milliseconds: 190), () {
        if (_doing == _Doing.waiting && mounted) _split();
      });
    }
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if (_doing == _Doing.choosing) return widget.onSlide(event.position);
    final by = event.localPosition - _start;
    final up = -by.dy;
    switch (_doing) {
      case _Doing.waiting:
        if (up > 10 && up > by.dx.abs()) {
          _pull(up);
        } else if (by.dx.abs() > 10) {
          _hold?.cancel();
          _doing = _Doing.browsing;
          _browse(event.localPosition);
        }
      case _Doing.browsing:
        // The way up is measured from the lowest point, so a slide that
        // drifts does not count as a pull.
        if (event.localPosition.dy > _start.dy) {
          _start = Offset(_start.dx, event.localPosition.dy);
        }
        if (up > 24 && -event.localDelta.dy > event.localDelta.dx.abs()) {
          _start = _start.translate(0, -10);
          _pull(up - 10);
        } else {
          _browse(event.localPosition);
        }
      case _Doing.pulling:
        _pull(up);
      case _Doing.nothing || _Doing.choosing:
        break;
    }
  }

  void _browse(Offset at) {
    final now = _under(at);
    if (now == _focus) return;
    HapticFeedback.selectionClick();
    _focusOn(now);
  }

  void _pull(double up) {
    _hold?.cancel();
    _doing = _Doing.pulling;
    if (up > 22 && widget.cards[_focus].choices.isNotEmpty) return _split();
    _lift.value = math.max(0, up);
    final ready = up > _far;
    if (ready != _ready) {
      if (ready) HapticFeedback.lightImpact();
      setState(() => _ready = ready);
    }
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final doing = _doing;
    final ready = _ready;
    final card = widget.cards[_focus];
    _rest();
    switch (doing) {
      case _Doing.choosing:
        widget.onRelease();
      case _Doing.waiting:
        _play(card);
        _doing = _Doing.nothing;
      case _Doing.pulling:
        if (ready) widget.onOpen(card);
      case _Doing.browsing || _Doing.nothing:
        break;
    }
    if (mounted) setState(() {});
  }

  void _cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _rest();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          child: AnimatedBuilder(
            animation: _moves,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: _fan(),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _fan() {
    final grow = Curves.easeOut.transform(_grow.value.clamp(0, 1));
    final at = _at;
    double near(int i) => (1 - (i - at).abs()).clamp(0.0, 1.0) * grow;
    // The grown card takes its space from the others, so the hand stays put.
    const extra = 1.1;
    final slot = (_room - _tuck) / (_count + extra * grow);
    final big = math.min(_size.height + 26, _tall * 1.5);
    final middle = _size.width / 2;
    final places = <int, (Rect, double)>{};
    var x = _left;
    for (var i = 0; i < _count; i++) {
      final up = near(i);
      final shows = slot * (1 + extra * up);
      // In front, it must not lie over the words on the next card.
      final wide = shows + (i == _count - 1 ? _tuck : _tuck * (1 - up));
      final high = _tall + (big - _tall) * up;
      final lean = (x + wide / 2 - middle) / _radius;
      final drop = _radius * (1 - math.cos(lean)) * (1 - up);
      final lift = i == _focus ? _lift.value : 0.0;
      places[i] = (
        Rect.fromLTWH(
          middle + _radius * math.sin(lean) - wide / 2,
          _size.height - high - 18 + 6 * up + drop - lift,
          wide,
          high,
        ),
        lean * (1 - up),
      );
      x += shows;
    }
    // Each card lies on the one before it. The one being pulled out comes to
    // the front halfway up, once it has cleared its neighbour.
    double front(int i) => near(i) > 0.5 ? _count + near(i) : i.toDouble();
    final order = List.generate(_count, (i) => i)
      ..sort((a, b) => front(a).compareTo(front(b)));
    return [
      for (final i in order)
        Positioned.fromRect(
          key: ValueKey(widget.cards[i].id),
          rect: places[i]!.$1,
          child: Transform.rotate(
            angle: places[i]!.$2,
            child: _card(i, i == _count - 1 ? 0 : _tuck * (1 - near(i))),
          ),
        ),
    ];
  }

  Widget _card(int i, double covered) {
    final card = widget.cards[i];
    return Semantics(
      button: true,
      sortKey: OrdinalSortKey(i.toDouble()),
      label: [
        card.label,
        card.status,
        if (card.streak case final streak?) streakWords(streak),
      ].join(', '),
      hint: card.hint,
      excludeSemantics: true,
      onTap: () {
        _focus = i;
        _play(card);
        _doing = _Doing.nothing;
      },
      child: RepaintBoundary(
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            HandCardFace(
              card: card,
              covered: covered,
              ready: _ready && i == _focus && _doing == _Doing.pulling,
            ),
            if (card.streak case final streak?)
              Positioned(
                top: -13,
                left: 0,
                right: covered,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: StreakBubble(streak: streak),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class HandCardFace extends StatelessWidget {
  const HandCardFace({
    super.key,
    required this.card,
    this.covered = 0,
    this.ready = false,
  });

  final HandCard card;

  /// How much of the right side lies under the next card. Nothing is drawn
  /// there, so no words are ever hidden.
  final double covered;

  /// Letting go now opens it.
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Pulled up far enough, every card gets the same red edge.
    final unfinished = card.stage == CardStage.waiting && !ready;
    Widget line(String words, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        words,
        maxLines: 1,
        style: style?.copyWith(color: card.ink),
      ),
    );
    final edge = ready ? 4.0 : 2.5;
    return AnimatedContainer(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.base,
      decoration: BoxDecoration(
        color: card.fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ready
              ? AppColors.red
              : unfinished
              ? card.fill
              : AppColors.ink,
          width: edge,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 5,
            offset: Offset(-2, 4),
          ),
        ],
      ),
      child: CustomPaint(
        painter: card.stage == CardStage.ready ? const Rays() : null,
        foregroundPainter: unfinished ? const _Unfinished() : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, 7, 3 + covered, 6),
          child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(1, 0, 1, 3),
                  child: card.art,
                ),
              ),
              line(card.label, text.labelMedium),
              line(
                card.status,
                text.labelSmall?.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
          if (card.fresh)
            Positioned(
              top: -2,
              right: 0,
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: AppColors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
        ),
      ),
    );
  }
}

/// Drawn over the plain edge, which the card's own padding sits inside.
class _Unfinished extends CustomPainter {
  const _Unfinished();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(-2.5, -2.5);
    unfinishedEdge.paint(canvas, Size(size.width + 5, size.height + 5));
  }

  @override
  bool shouldRepaint(_Unfinished old) => false;
}
