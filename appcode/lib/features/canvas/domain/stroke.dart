import 'package:flutter/material.dart';

/// One line of the shared drawing. Points are fractions of the card, so the
/// same drawing fits every phone and every card size.
class Stroke {
  Stroke(this.color, this.points, {this.erase = false, this.width = 4});

  final Color color;
  final List<Offset> points;
  final bool erase;

  /// Thickness on a card [designWidth] wide.
  final double width;

  static const designWidth = 340.0;

  Map<String, dynamic> toJson() => {
        'color': color.toARGB32(),
        'erase': erase,
        'width': width,
        'points': [
          for (final p in points) [p.dx, p.dy],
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
      );
    } catch (_) {
      return null;
    }
  }
}

List<Stroke> strokesFrom(List<Map<String, dynamic>> raw) =>
    [for (final item in raw) ?Stroke.fromJson(item)];

class StrokesPainter extends CustomPainter {
  StrokesPainter(this.strokes, {this.revision = 0});

  final List<Stroke> strokes;

  /// Bumped when a stroke grows in place.
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    // Erasing clears this layer, which reveals the card colour underneath.
    canvas.saveLayer(Offset.zero & size, Paint());
    final scale = size.width / Stroke.designWidth;
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      Offset at(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
      final paint = Paint()
        ..strokeWidth = stroke.width * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..blendMode = stroke.erase ? BlendMode.clear : BlendMode.srcOver
        ..color = stroke.erase ? const Color(0xFF000000) : stroke.color;
      final first = at(stroke.points.first);
      if (stroke.points.length == 1) {
        canvas.drawCircle(
          first,
          stroke.width * scale / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(first.dx, first.dy);
      for (final p in stroke.points.skip(1)) {
        final next = at(p);
        path.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(StrokesPainter old) =>
      old.revision != revision ||
      old.strokes != strokes ||
      old.strokes.length != strokes.length;
}
