import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';

import '../figure/domain/figure.dart';
import '../figure/presentation/figure_painter.dart';
import '../home/presentation/widgets/gesture_art.dart';
import 'widget_snapshot.dart';

/// Pictures for the widget. The partner is drawn once with every face, so a
/// new mood shows at once even when only the widget is running.
const _size = Size(294, 426);

Future<Directory> _folder() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/widget');

Future<List<int>> paintPng(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.ceil(), size.height.ceil());
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

String _look(Object figure, Clothes c) => jsonEncode([
  figure,
  c.top.toARGB32(),
  c.bottom.toARGB32(),
  c.topKind.name,
  c.bottomKind.name,
]);

/// Draws only what changed. Keeps the old pictures if drawing fails, which can
/// happen on phones that cannot draw without a screen.
Future<void> saveWidgetArt(WidgetSnapshot snapshot) async {
  final theirs = _look(snapshot.figure.toJson(), snapshot.clothes);
  final mine = _look([
    snapshot.myFigure.toJson(),
    snapshot.myMood,
    snapshot.iAmAsleep,
  ], snapshot.myClothes);
  final old = await HomeWidget.getWidgetData<String>('w_look') ?? '';
  final look = '$theirs|$mine';
  final folder = await _folder();
  final kept = folder.existsSync();
  if (old == look && kept) return;
  try {
    await folder.create(recursive: true);
    Future<void> write(String name, CustomPainter painter, Size size) async {
      final bytes = await paintPng(painter, size);
      // Swapped in whole, so the widget never reads half a picture.
      final part = File('${folder.path}/$name.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename('${folder.path}/$name.png');
    }

    if (!old.startsWith('$theirs|') || !kept) {
      for (final face in FaceMood.values) {
        await write(
          'partner_${face.name}',
          // Outside hands face outwards, as they do on Home.
          _Mirrored(
            FigurePainter(
              figure: snapshot.figure,
              clothes: snapshot.clothes,
              mood: face,
            ),
          ),
          _size,
        );
      }
    }
    await write(
      'me',
      FigurePainter(
        figure: snapshot.myFigure,
        clothes: snapshot.myClothes,
        mood: faceForMood(snapshot.myMood, asleep: snapshot.iAmAsleep),
      ),
      _size,
    );
    await write(
      'hug',
      GesturePainter(
        'Hug',
        snapshot.myFigure,
        snapshot.myClothes,
        snapshot.figure,
        snapshot.clothes,
      ),
      const Size.square(240),
    );
    await HomeWidget.saveWidgetData<String>('w_look', look);
    await HomeWidget.saveWidgetData<String>('w_art', folder.path);
  } catch (e) {
    debugPrint('widget pictures not drawn: $e');
  }
}

Future<void> deleteWidgetArt() async {
  await HomeWidget.saveWidgetData<String>('w_look', '');
  final folder = await _folder();
  if (folder.existsSync()) await folder.delete(recursive: true);
}

class _Mirrored extends CustomPainter {
  const _Mirrored(this.painter);

  final CustomPainter painter;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width, 0)
      ..scale(-1, 1);
    painter.paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Mirrored old) => true;
}
