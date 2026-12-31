import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/theme/app_motion.dart';

/// Opens a page by spreading a pile of cards over it: every [FromPile] on the
/// page starts where the pile lies and slides to its own place. Going back
/// gathers them up again.
class PileRoute<T> extends PageRouteBuilder<T> {
  PileRoute({required Rect pile, required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 620),
        reverseTransitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, animation, _, child) {
          final page = FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(0, 0.22),
            ),
            child: child,
          );
          return AppMotion.reduced(context)
              ? page
              : _Pile(rect: pile, spread: animation, child: page);
        },
      );
}

class _Pile extends InheritedWidget {
  const _Pile({
    required this.rect,
    required this.spread,
    required super.child,
  });

  final Rect rect;
  final Animation<double> spread;

  @override
  bool updateShouldNotify(_Pile old) =>
      old.rect != rect || old.spread != spread;
}

/// One card that came out of the pile. Outside a [PileRoute] it just lies there.
class FromPile extends StatelessWidget {
  const FromPile({super.key, required this.index, required this.child});

  /// Its place in the pile, from the top.
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pile = context.dependOnInheritedWidgetOfExactType<_Pile>();
    return pile == null
        ? child
        : _Slide(
            pile: pile.rect,
            spread: pile.spread,
            index: index,
            child: child,
          );
  }
}

class _Slide extends SingleChildRenderObjectWidget {
  const _Slide({
    required this.pile,
    required this.spread,
    required this.index,
    required super.child,
  });

  final Rect pile;
  final Animation<double> spread;
  final int index;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSlide(pile, spread, index);

  @override
  void updateRenderObject(BuildContext context, _RenderSlide slide) => slide
    ..pile = pile
    ..index = index
    ..spread = spread;
}

/// Moves only what is painted. The layout is the finished page from the start,
/// so nothing jumps when the cards arrive.
class _RenderSlide extends RenderProxyBox {
  _RenderSlide(this.pile, this._spread, this.index);

  Rect pile;
  int index;
  Animation<double> _spread;

  set spread(Animation<double> value) {
    if (value == _spread) return;
    if (attached) {
      _spread.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _spread = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _spread.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _spread.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_spread.value >= 1 || size.isEmpty) {
      layer = null;
      return super.paint(context, offset);
    }
    // Each one leaves a moment after the card above it.
    final wait = math.min(index, 7) * 0.055;
    final t = Curves.easeOutCubic.transform(
      ((_spread.value - wait) / (1 - 0.385)).clamp(0.0, 1.0),
    );
    final here = localToGlobal(size.center(Offset.zero));
    final way = (pile.center - here) * (1 - t);
    final small = math.min(1.0, pile.width / size.width);
    final scale = small + (1 - small) * t;
    final lean = const [0.0, 0.05, -0.045][index % 3] * (1 - t);
    final middle = size.center(Offset.zero);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.identity()
        ..translateByDouble(middle.dx + way.dx, middle.dy + way.dy, 0, 1)
        ..rotateZ(lean)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-middle.dx, -middle.dy, 0, 1),
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
