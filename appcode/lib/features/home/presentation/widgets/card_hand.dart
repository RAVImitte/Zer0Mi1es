import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_motion.dart';
import 'hold_menu.dart';

/// One card in the hand.
@immutable
class HandCard {
  const HandCard({
    required this.id,
    required this.label,
    required this.status,
    required this.art,
    this.fill = AppColors.stock,
    this.ink = AppColors.ink,
    this.wantsYou = false,
    this.fresh = false,
    this.choices = const [],
    this.hint,
  });

  final String id;
  final String label;
  final String status;
  final Widget art;
  final Color fill;
  final Color ink;

  /// Something here is waiting for you.
  final bool wantsYou;

  /// Something new arrived here.
  final bool fresh;

  /// What the card splits into. Empty when it simply opens.
  final List<SendOption> choices;

  /// Read aloud: what is inside.
  final String? hint;
}

/// Cards you slide sideways. Sliding only ever browses. Tapping opens a card.
/// Holding one that has choices, or pulling it up, splits it into them.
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

  static const cardWidth = 100.0;

  /// Room above the cards for the arc, the lift and the one that grows.
  static const headroom = 24.0;

  @override
  State<CardHand> createState() => _CardHandState();
}

class _CardHandState extends State<CardHand> {
  final _scroll = ScrollController();
  static const _step = 91.0;
  static const _side = 14.0;

  int _focus = 0;
  String? _pulling;
  double _pull = 0;
  bool _split = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_click);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// How far the row scrolls to bring the next card to the front.
  double get _stop {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return 0;
    return _scroll.position.maxScrollExtent / (widget.cards.length - 1);
  }

  void _click() {
    final stop = _stop;
    if (stop <= 0) return;
    final focus = (_scroll.offset / stop).round().clamp(
      0,
      widget.cards.length - 1,
    );
    if (focus == _focus) return;
    _focus = focus;
    HapticFeedback.selectionClick();
  }

  void _bring(int index) {
    final to = index * _stop;
    AppMotion.reduced(context)
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(
            to,
            duration: const Duration(milliseconds: 380),
            curve: AppMotion.curve,
          );
  }

  void _splitCard(HandCard card, BuildContext at) {
    final box = at.findRenderObject()! as RenderBox;
    widget.onSplit(card, box.localToGlobal(box.size.center(Offset.zero)).dx);
  }

  void _endPull(HandCard card) {
    final far = _pull < -34;
    final split = _split;
    setState(() {
      _pulling = null;
      _pull = 0;
      _split = false;
    });
    if (split) {
      widget.onRelease();
    } else if (far) {
      widget.onOpen(card);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: LayoutBuilder(
      builder: (context, box) {
        final count = widget.cards.length;
        final width = _side * 2 + _step * (count - 1) + CardHand.cardWidth;
        final spare = math.max(0.0, box.maxWidth - width) / 2;
        return AnimatedBuilder(
          animation: _scroll,
          builder: (context, _) {
            final offset = _scroll.hasClients ? _scroll.offset : 0.0;
            final travel = math.max(0.0, width - box.maxWidth);
            final focus = travel == 0 ? null : offset / (travel / (count - 1));
            double middle(int i) =>
                spare + _side + i * _step + CardHand.cardWidth / 2 - offset;
            double near(int i) =>
                focus == null ? 0 : (1 - (i - focus).abs()).clamp(0.0, 1.0);
            // The one in front is painted last.
            final order = List.generate(count, (i) => i)
              ..sort((a, b) => near(a).compareTo(near(b)));
            int? hidden(bool Function(double x) out) {
              for (var i = 0; i < count; i++) {
                if (widget.cards[i].wantsYou && out(middle(i))) return i;
              }
              return null;
            }

            final left = hidden((x) => x < 6);
            final right = hidden((x) => x > box.maxWidth - 6);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  physics: _OneAtATime(
                    count,
                    parent: const BouncingScrollPhysics(),
                  ),
                  child: SizedBox(
                    width: math.max(width, box.maxWidth),
                    height: widget.height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final i in order)
                          _place(
                            i,
                            spare + _side + i * _step,
                            near(i),
                            middle(i),
                            box.maxWidth,
                          ),
                      ],
                    ),
                  ),
                ),
                if (left != null) _tab(left, onLeft: true),
                if (right != null) _tab(right, onLeft: false),
              ],
            );
          },
        );
      },
    ),
  );

  Widget _place(int i, double x, double near, double middle, double width) {
    final card = widget.cards[i];
    final away = ((middle - width / 2) / (width / 2))
        .clamp(-1.3, 1.3)
        .toDouble();
    final pull = _pulling == card.id && !_split ? _pull.clamp(-44.0, 0.0) : 0.0;
    final top =
        CardHand.headroom -
        8 +
        8 * away * away -
        7 * near -
        (card.wantsYou ? 5 : 0) +
        pull;
    return Positioned(
      key: ValueKey(card.id),
      left: x,
      top: top,
      width: CardHand.cardWidth,
      height: widget.height - CardHand.headroom - 4,
      child: Transform.rotate(
        angle: away * 0.055,
        alignment: Alignment.bottomCenter,
        child: Transform.scale(
          scale: 1 + 0.06 * near,
          alignment: Alignment.bottomCenter,
          child: Builder(
            builder: (at) => Semantics(
              button: true,
              sortKey: OrdinalSortKey(i.toDouble()),
              label: '${card.label}, ${card.status}',
              hint: card.hint,
              excludeSemantics: true,
              onTap: () => card.choices.isEmpty
                  ? widget.onOpen(card)
                  : _splitCard(card, at),
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                gestures: _gestures(card, at),
                child: RepaintBoundary(child: HandCardFace(card: card)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Map<Type, GestureRecognizerFactory> _gestures(
    HandCard card,
    BuildContext at,
  ) {
    final splits = card.choices.isNotEmpty;
    return {
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            TapGestureRecognizer.new,
            (tap) =>
                tap.onTap = () =>
                    splits ? _splitCard(card, at) : widget.onOpen(card),
          ),
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            // Short enough to feel instant, long enough that a slide wins.
            () => LongPressGestureRecognizer(
              duration: const Duration(milliseconds: 190),
            ),
            (hold) => hold
              ..onLongPressStart = ((_) {
                if (splits) _splitCard(card, at);
              })
              ..onLongPressMoveUpdate = ((move) {
                if (splits) widget.onSlide(move.globalPosition);
              })
              ..onLongPressEnd = ((_) {
                splits ? widget.onRelease() : widget.onOpen(card);
              }),
          ),
      VerticalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<VerticalDragGestureRecognizer>(
            VerticalDragGestureRecognizer.new,
            (drag) => drag
              ..onStart = ((_) => setState(() {
                _pulling = card.id;
                _pull = 0;
                _split = false;
              }))
              ..onUpdate = ((move) {
                if (_split) return widget.onSlide(move.globalPosition);
                setState(() => _pull += move.delta.dy);
                if (splits && _pull < -14) {
                  setState(() => _split = true);
                  _splitCard(card, at);
                }
              })
              ..onEnd = ((_) => _endPull(card))
              ..onCancel = (() {
                if (_pulling != null) _endPull(card);
              }),
          ),
    };
  }

  /// A card you should see is out of sight. This slides you to it.
  Widget _tab(int index, {required bool onLeft}) {
    const round = Radius.circular(18);
    final card = widget.cards[index];
    return Positioned(
      left: onLeft ? 0 : null,
      right: onLeft ? null : 0,
      top: CardHand.headroom + 18,
      child: Semantics(
        button: true,
        label: 'Show ${card.label}, ${card.status}',
        excludeSemantics: true,
        onTap: () => _bring(index),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _bring(index),
          child: SizedBox(
            width: 48,
            height: 56,
            child: Align(
              alignment: onLeft ? Alignment.centerLeft : Alignment.centerRight,
              child: Container(
                width: 32,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.sun,
                  borderRadius: onLeft
                      ? const BorderRadius.horizontal(right: round)
                      : const BorderRadius.horizontal(left: round),
                  border: Border.all(color: AppColors.ink, width: 2.5),
                ),
                child: RotatedBox(
                  quarterTurns: onLeft ? 2 : 0,
                  child: Icon(AppIcons.chevron, size: 20, color: AppColors.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HandCardFace extends StatelessWidget {
  const HandCardFace({super.key, required this.card});

  final HandCard card;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ink = card.wantsYou ? AppColors.ink : card.ink;
    Widget line(String words, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(words, maxLines: 1, style: style?.copyWith(color: ink)),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
      decoration: BoxDecoration(
        color: card.wantsYou ? AppColors.sun : card.fill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.ink, width: 2.5),
        boxShadow: const [
          BoxShadow(color: AppColors.shadow, offset: Offset(0, 4)),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line(card.label, text.labelLarge),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: card.art,
                ),
              ),
              line(
                card.status,
                text.labelSmall?.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
          if (card.fresh)
            Positioned(
              top: 25,
              right: 5,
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
    );
  }
}

/// Always comes to rest with one card in front.
class _OneAtATime extends ScrollPhysics {
  const _OneAtATime(this.count, {super.parent});

  final int count;

  @override
  _OneAtATime applyTo(ScrollPhysics? ancestor) =>
      _OneAtATime(count, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange || position.maxScrollExtent <= 0) {
      return super.createBallisticSimulation(position, velocity);
    }
    final stop = position.maxScrollExtent / (count - 1);
    final to =
        ((position.pixels + velocity * 0.12) / stop).round().clamp(
          0,
          count - 1,
        ) *
        stop;
    final tolerance = toleranceFor(position);
    if ((to - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      to,
      velocity,
      tolerance: tolerance,
    );
  }
}
