import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../figure/presentation/figure_painter.dart';

/// What a line is made of. A stamp and a sheet of paper are also strokes, so
/// undo, saving and drawing together work the same for all of them.
enum Pen { marker, glow, rainbow, hearts, stamp, paper }

/// One line of the shared drawing. Points are fractions of the card, so the
/// same drawing fits every phone and every card size.
class Stroke {
  Stroke(
    this.color,
    this.points, {
    this.erase = false,
    this.width = 4,
    this.pen = Pen.marker,
    this.stamp,
  });

  final Color color;
  final List<Offset> points;
  final bool erase;

  /// Thickness on a card [designWidth] wide. For a stamp, its height.
  final double width;
  final Pen pen;

  /// The emoji to print.
  final String? stamp;

  static const designWidth = 340.0;

  /// A tenth of a pixel is plenty, and keeps the saved drawing small.
  static double _short(double v) => (v * 10000).roundToDouble() / 10000;

  Map<String, dynamic> toJson() => {
    'color': color.toARGB32(),
    'erase': erase,
    'width': width,
    if (pen != Pen.marker) 'pen': pen.name,
    'stamp': ?stamp,
    'points': [
      for (final p in points) [_short(p.dx), _short(p.dy)],
    ],
  };

  static Stroke? fromJson(Map<String, dynamic> json) {
    try {
      return Stroke(
        Color((json['color'] as num).toInt()),
        [
          for (final p in json['points'] as List? ?? const [])
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
        erase: json['erase'] == true,
        width: (json['width'] as num?)?.toDouble() ?? 4,
        pen: Pen.values.asNameMap()[json['pen']] ?? Pen.marker,
        stamp: json['stamp'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Whether [other] is this stroke after a trip through the server.
  bool same(Stroke other) =>
      color == other.color &&
      erase == other.erase &&
      pen == other.pen &&
      stamp == other.stamp &&
      points.length == other.points.length &&
      points.isNotEmpty &&
      (points.first - other.points.first).distance < 0.0003 &&
      (points.last - other.points.last).distance < 0.0003;
}

List<Stroke> strokesFrom(List<Map<String, dynamic>> raw) => [
  for (final item in raw) ?Stroke.fromJson(item),
];

/// How long a drawing is, counted in points. Used to play it back.
int inkIn(List<Stroke> strokes) =>
    strokes.fold(0, (sum, s) => sum + _weight(s));

/// Stamps and paper take a moment too, or they would all land at once.
int _weight(Stroke s) =>
    s.pen == Pen.stamp || s.pen == Pen.paper ? 12 : s.points.length;

class StrokesPainter extends CustomPainter {
  StrokesPainter(this.strokes, {this.revision = 0, this.ink});

  final List<Stroke> strokes;

  /// Bumped when a stroke grows in place.
  final int revision;

  /// Only this much of the drawing, in points. Null draws all of it.
  final int? ink;

  @override
  void paint(Canvas canvas, Size size) {
    var left = ink ?? 1 << 30;
    final shown = <(Stroke, int)>[];
    Color? paper;
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      if (left <= 0) break;
      if (stroke.pen == Pen.paper) {
        paper = stroke.color;
      } else {
        shown.add((stroke, math.min(left, stroke.points.length)));
      }
      left -= _weight(stroke);
    }
    final area = Offset.zero & size;
    if (paper != null) canvas.drawRect(area, Paint()..color = paper);
    // Erasing clears this layer, which reveals the paper underneath.
    canvas.saveLayer(area, Paint());
    for (final (stroke, count) in shown) {
      _paint(canvas, size, stroke, count);
    }
    canvas.restore();
  }

  void _paint(Canvas canvas, Size size, Stroke stroke, int count) {
    final scale = size.width / Stroke.designWidth;
    final wide = stroke.width * scale;
    final points = [
      for (final p in stroke.points.take(count))
        Offset(p.dx * size.width, p.dy * size.height),
    ];
    final line = Paint()
      ..strokeWidth = wide
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..color = stroke.color;
    if (stroke.erase) {
      _line(
        canvas,
        points,
        line
          ..blendMode = BlendMode.clear
          ..color = const Color(0xFF000000),
      );
      return;
    }
    switch (stroke.pen) {
      case Pen.marker || Pen.paper:
        _line(canvas, points, line);
      case Pen.glow:
        _line(
          canvas,
          points,
          Paint()
            ..strokeWidth = wide * 2.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke
            ..color = stroke.color.withValues(alpha: 0.75)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, wide),
        );
        _line(canvas, points, line..color = Colors.white);
      case Pen.rainbow:
        var along = 0.0;
        for (var i = 0; i < points.length; i++) {
          final from = points[math.max(0, i - 1)];
          along += (points[i] - from).distance;
          canvas.drawLine(
            from,
            points[i],
            line
              ..color = HSVColor.fromAHSV(
                1,
                (along / size.width * 420) % 360,
                0.55,
                1,
              ).toColor(),
          );
        }
      case Pen.hearts:
        _hearts(canvas, points, wide, stroke.color);
      case Pen.stamp:
        _stamp(canvas, points.first, stroke, scale);
    }
  }

  static void _line(Canvas canvas, List<Offset> points, Paint paint) {
    if (points.length == 1) {
      canvas.drawCircle(
        points.first,
        paint.strokeWidth / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }
    // Through the middle of each step, so quick curves stay round.
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final mid = (points[i] + points[i + 1]) / 2;
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, paint);
  }

  static void _hearts(
    Canvas canvas,
    List<Offset> points,
    double wide,
    Color color,
  ) {
    final r = wide * 0.75 + 3;
    final gap = r * 2.3;
    var due = 0.0;
    var turned = false;
    void one(Offset at) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turned ? 0.3 : -0.3)
        ..drawPath(heartPath(Offset.zero, r), Paint()..color = color)
        ..restore();
      turned = !turned;
    }

    one(points.first);
    for (var i = 1; i < points.length; i++) {
      final step = points[i] - points[i - 1];
      final length = step.distance;
      var at = gap - due;
      while (at <= length) {
        one(points[i - 1] + step * (at / length));
        at += gap;
      }
      due = length - (at - gap);
    }
  }

  static void _stamp(Canvas canvas, Offset at, Stroke stroke, double scale) {
    final words = TextPainter(
      text: TextSpan(
        text: stroke.stamp ?? '💖',
        style: TextStyle(fontSize: stroke.width * scale, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Never quite straight, the same way on both phones.
    final turn = ((stroke.points.first.dx * 977).floor() % 7 - 3) * 0.07;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn);
    words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
    canvas.restore();
    words.dispose();
  }

  @override
  bool shouldRepaint(StrokesPainter old) =>
      old.revision != revision ||
      old.ink != ink ||
      old.strokes != strokes ||
      old.strokes.length != strokes.length;
}

/// The finished page as a picture, sharp enough to print small.
Future<List<int>> pagePng(List<Stroke> strokes, {required Color card}) async {
  const size = Size(1020, 1020 / 0.66);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & size, Paint()..color = card);
  StrokesPainter(strokes).paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
