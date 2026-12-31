import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';

/// One thing you can send.
@immutable
class SendOption {
  const SendOption(this.id, this.label, {this.now = false, this.badge});

  final String id;
  final String label;

  /// Goes the moment it is picked. Others open first.
  final bool now;
  final String? badge;
}

/// The cards a hand card splits into. They fly out from where it was.
class HoldChoices extends StatefulWidget {
  const HoldChoices({
    super.key,
    required this.options,
    required this.artFor,
    required this.onPick,
    this.labels = const [],
    this.fromX,
  });

  final List<SendOption> options;
  final Widget Function(SendOption option) artFor;

  /// Words that share one size with these, such as the other card's choices.
  final List<String> labels;

  /// What was picked, and where its card is on screen.
  final void Function(SendOption option, Rect from) onPick;

  /// Where the card they came from is, measured from this row's left edge.
  final double? fromX;

  @override
  State<HoldChoices> createState() => HoldChoicesState();
}

class HoldChoicesState extends State<HoldChoices>
    with SingleTickerProviderStateMixin {
  late final _keys = [for (final _ in widget.options) GlobalKey()];
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  int? _over;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pop.isDismissed) {
      AppMotion.reduced(context) ? _pop.value = 1 : _pop.forward();
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  Rect? _rectOf(int i) {
    final box = _keys[i].currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    // Home is drawn larger on tablets, so the size has to be converted too.
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  void _pick(int i) =>
      widget.onPick(widget.options[i], _rectOf(i) ?? Rect.zero);

  /// Follows a finger that is still down.
  void slide(Offset global) {
    int? found;
    for (var i = 0; i < _keys.length; i++) {
      if (_rectOf(i)?.inflate(7).contains(global) ?? false) {
        found = i;
        break;
      }
    }
    if (found == _over) return;
    if (found != null) HapticFeedback.selectionClick();
    setState(() => _over = found);
  }

  /// Picks what the finger is on. Does nothing when it is on nothing.
  void release() {
    final over = _over;
    if (over != null) _pick(over);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.options.length;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = math.min(112.0, box.maxWidth / count);
        final start = (box.maxWidth - slot * count) / 2;
        final from = widget.fromX;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, option) in widget.options.indexed)
              Padding(
                padding: EdgeInsets.only(
                  bottom: 18 * math.sin((i + 0.5) / count * math.pi),
                ),
                // Measured outside the movement: a card flying past a finger
                // must never count as picked.
                child: KeyedSubtree(
                  key: _keys[i],
                  child: _dealt(
                    i,
                    from == null ? 0 : from - (start + slot * (i + 0.5)),
                    _choice(context, i, option, slot),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _dealt(int i, double dx, Widget child) {
    // The last one has to land by the time the others are done.
    final double late = i * math.min(0.09, 0.3 / widget.options.length);
    final move = CurvedAnimation(
      parent: _pop,
      curve: Interval(late, 0.7 + late, curve: Curves.easeOutBack),
    );
    return AnimatedBuilder(
      animation: move,
      child: child,
      builder: (context, child) {
        final t = move.value;
        return Transform.translate(
          offset: Offset(dx * (1 - t), 130 * (1 - t)),
          child: Transform.scale(
            scale: math.max(0, 0.5 + 0.5 * t),
            child: child,
          ),
        );
      },
    );
  }

  Widget _choice(BuildContext context, int i, SendOption option, double slot) {
    final over = _over == i;
    return Semantics(
      button: true,
      label: [option.label, ?option.badge].join(', '),
      excludeSemantics: true,
      onTap: () => _pick(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pick(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: AnimatedScale(
            scale: over ? 1.14 : 1,
            alignment: Alignment.bottomCenter,
            duration: AppMotion.fast,
            curve: Curves.easeOut,
            child: ChoiceFace(
              option: option,
              art: widget.artFor(option),
              width: slot - 8,
              labels: [
                for (final one in widget.options) one.label,
                ...widget.labels,
              ],
              picked: over,
            ),
          ),
        ),
      ),
    );
  }
}

class ChoiceFace extends StatelessWidget {
  const ChoiceFace({
    super.key,
    required this.option,
    required this.art,
    required this.width,
    this.labels = const [],
    this.picked = false,
  });

  final SendOption option;
  final Widget art;
  final double width;

  /// All these words fit at the size this one is drawn, so cards side by side
  /// look alike.
  final List<String> labels;
  final bool picked;

  static const _side = 4.0, _border = 3.0;

  TextStyle _label(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    final room = width - (_side + _border) * 2;
    var widest = 0.0;
    for (final word in labels) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest <= room
        ? style
        : style.copyWith(fontSize: style.fontSize! * room / widest * 0.98);
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      _card(context),
      // On the edge, so the card looks like its neighbours.
      if (option.badge != null)
        Positioned(
          top: -11,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.red,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(
              option.badge!,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: Colors.white),
            ),
          ),
        ),
    ],
  );

  Widget _card(BuildContext context) => AnimatedContainer(
    duration: AppMotion.fast,
    width: width,
    height: 122,
    padding: const EdgeInsets.fromLTRB(_side, 12, _side, 9),
    decoration: BoxDecoration(
      color: picked ? AppColors.sun : AppColors.stock,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.ink, width: _border),
    ),
    child: Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox.expand(child: art),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            option.label,
            maxLines: 1,
            style: _label(context),
          ),
        ),
      ],
    ),
  );
}
