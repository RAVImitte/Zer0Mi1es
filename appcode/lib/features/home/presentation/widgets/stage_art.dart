import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../../../today/presentation/providers/ritual_providers.dart';
import '../../../today/presentation/widgets/sealed_card.dart';
import 'card_drawing.dart';

/// How a daily card looks at each stage, so it can be read across the room.
extension StageLook on CardStage {
  Color get fill => switch (this) {
    CardStage.loading => AppColors.stock,
    CardStage.yourTurn => AppColors.sun,
    CardStage.locked => AppColors.evening,
    CardStage.waiting => AppColors.morning,
    CardStage.ready => AppColors.peach,
    CardStage.done => AppColors.mint,
  };

  Color get ink => this == CardStage.locked ? Colors.white : AppColors.ink;
}

/// A picture on an 84 by 66 canvas, with whatever its stage adds on top.
class StagePicture extends StatelessWidget {
  const StagePicture({super.key, required this.stage, required this.children});

  static const size = Size(84, 66);

  final CardStage stage;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ...children,
          if (stage == CardStage.locked)
            const Positioned(
              left: 21,
              top: 8,
              width: 42,
              height: 49,
              child: _Restless(
                child: CustomPaint(painter: HeartLock()),
              ),
            ),
          if (stage == CardStage.done)
            const Positioned(
              right: 0,
              bottom: 0,
              width: 25,
              height: 25,
              child: CustomPaint(painter: _Tick()),
            ),
        ],
      ),
    ),
  );
}

/// The question: yours to answer, theirs under lock, or both told.
class QuestionArt extends StatelessWidget {
  const QuestionArt({super.key, required this.stage});

  final CardStage stage;

  @override
  Widget build(BuildContext context) {
    final picture = Positioned.fill(
      child: CustomPaint(painter: _Bubbles(stage)),
    );
    return StagePicture(
      stage: stage,
      children: [
        stage == CardStage.ready
            ? Positioned.fill(
                child: _Restless(
                  child: CustomPaint(painter: _Bubbles(stage)),
                ),
              )
            : picture,
      ],
    );
  }
}

class _Bubbles extends CardDrawing {
  const _Bubbles(this.stage);

  final CardStage stage;

  static Path _bubble(Rect at, {required bool left}) {
    final foot = left ? at.left + at.width * 0.2 : at.right - at.width * 0.2;
    final way = left ? -1 : 1;
    return Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(at, Radius.circular(at.height * 0.42)),
      ),
      Path()
        ..moveTo(foot, at.bottom - 6)
        ..lineTo(foot + way * 4, at.bottom + 10)
        ..lineTo(foot - way * 15, at.bottom - 3)
        ..close(),
    );
  }

  void _lines(Canvas canvas, Rect at, {double blur = 0}) {
    final line = Paint()
      ..color = blur > 0 ? AppColors.blush : AppColors.inkSoft
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    if (blur > 0) line.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    for (final (up, share) in const [(0.36, 0.52), (0.64, 0.34)]) {
      final y = at.top + at.height * up;
      canvas.drawLine(
        Offset(at.left + at.width * 0.22, y),
        Offset(at.left + at.width * (0.22 + share), y),
        line,
      );
    }
  }

  @override
  void draw(Canvas canvas) {
    const whole = Rect.fromLTWH(12, 5, 60, 46);
    const back = Rect.fromLTWH(3, 3, 48, 32);
    const front = Rect.fromLTWH(31, 22, 50, 33);
    switch (stage) {
      case CardStage.loading || CardStage.yourTurn:
        drawShape(canvas, _bubble(whole, left: true), Colors.white);
        canvas
          ..drawPath(
            Path()
              ..moveTo(34, 22)
              ..cubicTo(34, 10, 52, 11, 50, 22)
              ..cubicTo(49, 28, 42, 27, 42, 34),
            cardInk..strokeWidth = 5,
          )
          ..drawCircle(
            const Offset(42, 42.5),
            3,
            Paint()..color = AppColors.ink,
          );
      case CardStage.locked:
        const wide = Rect.fromLTWH(3, 6, 78, 46);
        drawShape(canvas, _bubble(wide, left: true), Colors.white);
        _lines(canvas, wide, blur: 1.6);
      case CardStage.waiting:
        // Theirs is still only a thought.
        canvas.drawPath(
          _bubble(front, left: false),
          Paint()..color = Colors.white.withValues(alpha: 0.6),
        );
        drawDashed(canvas, _bubble(front, left: false));
        for (final x in const [58.0, 67.0]) {
          canvas.drawCircle(
            Offset(x, 40),
            2.8,
            Paint()..color = AppColors.inkSoft,
          );
        }
        drawShape(canvas, _bubble(back, left: true), Colors.white);
        _lines(canvas, back);
      case CardStage.ready || CardStage.done:
        drawShape(canvas, _bubble(back, left: true), Colors.white);
        _lines(canvas, back);
        drawShape(canvas, _bubble(front, left: false), AppColors.blush);
        drawShape(canvas, heartPath(const Offset(56, 38), 8), AppColors.red);
    }
  }

  @override
  bool shouldRepaint(_Bubbles old) => old.stage != stage;
}

/// The photo: an empty frame, theirs under lock, or both prints.
class PhotoArt extends StatelessWidget {
  const PhotoArt({super.key, required this.stage, this.mine, this.theirs});

  final CardStage stage;
  final Widget? mine;
  final Widget? theirs;

  static const _view = CustomPaint(
    painter: _View(),
    child: SizedBox.expand(),
  );

  @override
  Widget build(BuildContext context) {
    const left = Rect.fromLTWH(6, 2, 44, 54);
    const right = Rect.fromLTWH(34, 9, 44, 54);
    const middle = Rect.fromLTWH(17, 2, 50, 61);
    return StagePicture(
      stage: stage,
      children: switch (stage) {
        CardStage.loading => [_print(middle, 0.06, _view)],
        CardStage.yourTurn => [
          _print(
            middle,
            0.06,
            const CustomPaint(
              painter: _EmptyFrame(plus: true),
              child: SizedBox.expand(),
            ),
          ),
        ],
        CardStage.locked => [
          _print(
            const Rect.fromLTWH(11, 1, 62, 64),
            -0.04,
            const CustomPaint(
              painter: _View(blur: 3),
              child: SizedBox.expand(),
            ),
          ),
        ],
        CardStage.waiting => [
          Positioned.fromRect(
            rect: right,
            child: Transform.rotate(
              angle: 0.08,
              child: const CustomPaint(painter: _EmptyFrame()),
            ),
          ),
          _print(left, -0.12, mine ?? _view),
        ],
        // Theirs stays wrapped here. Opening it is the nice part.
        CardStage.ready => [
          _print(left, -0.12, mine ?? _view),
          Positioned.fromRect(
            rect: right,
            child: const _Restless(child: CustomPaint(painter: _Gift())),
          ),
        ],
        CardStage.done => [
          _print(left, -0.12, mine ?? _view),
          _print(right, 0.08, theirs ?? _view),
        ],
      },
    );
  }

  Widget _print(Rect at, double turn, Widget photo) => Positioned.fromRect(
    rect: at,
    child: Transform.rotate(
      angle: turn,
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.ink, width: 2.5),
        ),
        child: ClipRect(child: SizedBox.expand(child: photo)),
      ),
    ),
  );
}

/// A little landscape, for when there is no real picture to show.
class _View extends CustomPainter {
  const _View({this.blur = 0});

  final double blur;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Paint soft(Color color) {
      final paint = Paint()..color = color;
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return paint;
    }

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = AppColors.afternoon)
      ..drawCircle(Offset(w * 0.74, h * 0.26), w * 0.15, soft(AppColors.sun))
      ..drawOval(
        Rect.fromLTWH(-w * 0.25, h * 0.62, w * 1.05, h * 0.9),
        soft(AppColors.mint),
      )
      ..drawOval(
        Rect.fromLTWH(w * 0.42, h * 0.72, w * 0.95, h * 0.8),
        soft(const Color(0xFF9FD8B4)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_View old) => old.blur != blur;
}

/// Room for a photo that is not there yet.
class _EmptyFrame extends CustomPainter {
  const _EmptyFrame({this.plus = false});

  final bool plus;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final frame = Path()
      ..addRRect(RRect.fromRectAndRadius(all, const Radius.circular(6)));
    if (plus) {
      final c = all.center;
      canvas
        ..drawRect(all, Paint()..color = AppColors.stockShade)
        ..drawLine(c.translate(-9, 0), c.translate(9, 0),
            cardInk..strokeWidth = 5)
        ..drawLine(c.translate(0, -9), c.translate(0, 9),
            cardInk..strokeWidth = 5);
      return;
    }
    canvas.drawPath(frame, Paint()..color = Colors.white.withValues(alpha: 0.6));
    drawDashed(canvas, frame);
  }

  @override
  bool shouldRepaint(_EmptyFrame old) => old.plus != plus;
}

/// A wrapped print with a ribbon.
class _Gift extends CustomPainter {
  const _Gift();

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final c = all.center;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(0.08)
      ..translate(-c.dx, -c.dy);
    final box = Path()
      ..addRRect(RRect.fromRectAndRadius(all, const Radius.circular(6)));
    canvas.drawPath(box, Paint()..color = AppColors.blush);
    final ribbon = Paint()
      ..color = Colors.white
      ..strokeWidth = 6;
    canvas
      ..drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), ribbon)
      ..drawLine(Offset(0, c.dy), Offset(size.width, c.dy), ribbon)
      ..drawPath(box, cardInk);
    drawShape(canvas, heartPath(c, 11), AppColors.red);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Gift old) => false;
}

/// The outfit: a bare hanger, yours alone, or the two of you dressed.
class OutfitArt extends StatelessWidget {
  const OutfitArt({
    super.key,
    required this.stage,
    required this.me,
    required this.mine,
    required this.partner,
    required this.theirs,
  });

  final CardStage stage;
  final Figure me;
  final Clothes mine;
  final Figure partner;

  /// Null until the partner has picked.
  final Clothes? theirs;

  @override
  Widget build(BuildContext context) {
    Widget worn(Rect at, Figure who, Clothes what) => Positioned.fromRect(
      rect: at,
      child: CustomPaint(
        painter: FigurePainter(
          figure: who.copyWith(held: HeldThing.nothing, extras: const {}),
          clothes: what,
          crop: const Rect.fromLTWH(70, 130, 140, 168),
        ),
      ),
    );
    const hanger = CustomPaint(painter: _Hanger());
    return StagePicture(
      stage: stage,
      children: switch (stage) {
        CardStage.waiting => [
          worn(const Rect.fromLTWH(14, 0, 56, 66), me, mine),
        ],
        CardStage.done => [
          worn(const Rect.fromLTWH(-2, 0, 46, 56), me, mine),
          worn(const Rect.fromLTWH(36, 0, 46, 56), partner, theirs ?? mine),
        ],
        _ when theirs != null => [
          worn(const Rect.fromLTWH(42, 4, 46, 56), partner, theirs!),
          const Positioned(
            left: 0,
            top: 5,
            width: 48,
            height: 52,
            child: hanger,
          ),
        ],
        _ => const [Positioned(
          left: 12,
          top: 0,
          width: 60,
          height: 65,
          child: hanger,
        )],
      },
    );
  }
}

/// A hanger with the outline of something to wear.
class _Hanger extends CustomPainter {
  const _Hanger();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60, size.height / 65);
    final top = Path()
      ..moveTo(21, 20)
      ..lineTo(5, 29)
      ..lineTo(11, 42)
      ..lineTo(16, 40)
      ..lineTo(16, 62)
      ..lineTo(44, 62)
      ..lineTo(44, 40)
      ..lineTo(49, 42)
      ..lineTo(55, 29)
      ..lineTo(39, 20)
      ..quadraticBezierTo(30, 29, 21, 20)
      ..close();
    canvas.drawPath(top, Paint()..color = Colors.white.withValues(alpha: 0.75));
    drawDashed(canvas, top);
    canvas.drawPath(
      Path()
        ..moveTo(20, 21)
        ..lineTo(30, 14)
        ..lineTo(40, 21)
        ..moveTo(30, 14)
        ..cubicTo(30, 9, 36, 10, 36, 6)
        ..cubicTo(36, 0, 26, 0, 26, 5),
      cardInk,
    );
  }

  @override
  bool shouldRepaint(_Hanger old) => false;
}

class _Tick extends CustomPainter {
  const _Tick();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas
      ..drawCircle(Offset(r, r), r - 1, Paint()..color = AppColors.leaf)
      ..drawCircle(Offset(r, r), r - 1, cardInk..strokeWidth = 2.5)
      ..drawPath(
        Path()
          ..moveTo(r * 0.58, r * 1.04)
          ..lineTo(r * 0.9, r * 1.36)
          ..lineTo(r * 1.44, r * 0.7),
        cardInk
          ..color = Colors.white
          ..strokeWidth = 3.4,
      );
  }

  @override
  bool shouldRepaint(_Tick old) => false;
}

/// Light behind a card that is ready to open.
class Rays extends CustomPainter {
  const Rays();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.38);
    final far = size.longestSide;
    const count = 10;
    final light = Paint()..color = AppColors.sun.withValues(alpha: 0.75);
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    for (var i = 0; i < count; i++) {
      final a = i * 2 * math.pi / count + 0.15;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a) * far, c.dy + math.sin(a) * far)
          ..lineTo(
            c.dx + math.cos(a + math.pi / count) * far,
            c.dy + math.sin(a + math.pi / count) * far,
          )
          ..close(),
        light,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(Rays old) => false;
}

/// The dashed edge of a card that still misses their half.
const unfinishedEdge = DashedCardPainter(color: AppColors.ink, radius: 17);

/// A short shake, then a long rest: there is something in here.
class _Restless extends StatefulWidget {
  const _Restless({required this.child});

  final Widget child;

  @override
  State<_Restless> createState() => _RestlessState();
}

class _RestlessState extends State<_Restless>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.idle && !AppMotion.reduced(context)) {
      if (!_time.isAnimating) _time.repeat();
    } else {
      _time.stop();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _time,
      builder: (context, child) {
        final t = _time.value / 0.17;
        return Transform.rotate(
          angle: t >= 1 ? 0 : math.sin(t * math.pi * 6) * 0.13 * (1 - t),
          child: child,
        );
      },
      child: widget.child,
    ),
  );
}
