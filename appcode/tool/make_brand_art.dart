// Draws the app icon and the widget's fixed pictures from the app's own code.
//
//   flutter test --no-pub tool/make_brand_art.dart
//
// Run it after changing Logo, a figure or a card drawing.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/core/widgets/logo.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/presentation/figure_painter.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/gesture_art.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/home_cards.dart';

const _res = 'android/app/src/main/res';
const _debug = 'android/app/src/debug/res/drawable-nodpi';

Future<void> draw(
  String path,
  Size size,
  void Function(Canvas) paint, {
  bool solid = false,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  var bytes = png!.buffer.asUint8List();
  if (solid) bytes = await _withoutAlpha(image);
  await File(path).create(recursive: true);
  await File(path).writeAsBytes(bytes);
}

/// The App Store refuses icons that can be see-through, even when they are not.
Future<Uint8List> _withoutAlpha(ui.Image image) async {
  final raw = (await image.toByteData())!.buffer.asUint8List();
  final w = image.width, h = image.height;
  final rows = BytesBuilder();
  for (var y = 0; y < h; y++) {
    rows.addByte(0);
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      rows.add([raw[i], raw[i + 1], raw[i + 2]]);
    }
  }
  Uint8List u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
  int crc(List<int> data) {
    var c = 0xFFFFFFFF;
    for (final b in data) {
      c ^= b;
      for (var k = 0; k < 8; k++) {
        c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
      }
    }
    return c ^ 0xFFFFFFFF;
  }

  final out = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String name, List<int> data) {
    final body = [...ascii.encode(name), ...data];
    out
      ..add(u32(data.length))
      ..add(body)
      ..add(u32(crc(body)));
  }

  chunk('IHDR', [...u32(w), ...u32(h), 8, 2, 0, 0, 0]);
  chunk('IDAT', ZLibCodec(level: 9).encode(rows.takeBytes()));
  chunk('IEND', const []);
  return out.takeBytes();
}

void _icon(Canvas canvas, double size) {
  canvas.scale(size / 512);
  Logo.sky(canvas);
  Logo.heart(canvas);
}

void main() {
  testWidgets('brand art', (tester) async {
    await tester.runAsync(() async {
      await draw(
        'assets/brand/icon.png',
        const Size.square(1024),
        (c) => _icon(c, 1024),
        solid: true,
      );

      for (final (name, scale) in const [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        final old = 48 * scale;
        await draw('$_res/mipmap-$name/launcher_icon.png', Size.square(old), (
          c,
        ) {
          c.clipRRect(
            RRect.fromRectAndRadius(
              Offset.zero & Size.square(old),
              Radius.circular(old * 0.24),
            ),
          );
          _icon(c, old);
        });
        // Android shows the middle 72 of 108, in whatever shape it likes.
        final full = 108 * scale;
        void layer(Canvas c, void Function(Canvas) paint) {
          c
            ..scale(full / 768)
            ..translate(128, 128);
          paint(c);
        }

        await draw(
          '$_res/mipmap-$name/launcher_background.png',
          Size.square(full),
          (c) => layer(c, Logo.sky),
        );
        await draw(
          '$_res/mipmap-$name/launcher_foreground.png',
          Size.square(full),
          (c) => layer(c, Logo.heart),
        );
      }

      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final pattern = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png');
      for (final file in Directory(ios).listSync().whereType<File>()) {
        final match = pattern.firstMatch(file.path);
        if (match == null) continue;
        final size = double.parse(match[1]!) * int.parse(match[2]!);
        await draw(
          file.path,
          Size.square(size),
          (c) => _icon(c, size),
          solid: true,
        );
      }

      // The widget's own pictures.
      const art = Size.square(240);
      Future<void> card(String name, CustomPainter painter) => draw(
        '$_res/drawable-nodpi/widget_$name.png',
        art,
        (c) => painter.paint(c, art),
      );
      const them = Figure(
        skin: 3,
        hair: HairStyle.curly,
        hairColor: 1,
        held: HeldThing.boba,
        glasses: true,
        headwear: Headwear.bow,
      );
      const me = Figure(skin: 1, held: HeldThing.controller);
      const theirs = Clothes(
        Color(0xFFEFA3B8),
        Color(0xFF3C5680),
        topKind: TopKind.dress,
      );
      const mine = Clothes(
        AppColors.sun,
        Color(0xFF3C5680),
        topKind: TopKind.hoodie,
      );
      await card('kiss', GesturePainter('Kiss', me, mine, them, theirs));
      await card('hug', GesturePainter('Hug', me, mine, them, theirs));
      await card('question', const AskingArt());
      await card('photo', const SnapArt());
      await draw(
        '$_res/drawable-nodpi/widget_logo.png',
        const Size.square(340),
        (c) {
          c.translate(-86, -94);
          Logo.heart(c);
        },
      );

      // Made-up people for WidgetPreviewActivity. Not in release builds.
      const body = Size(294, 426);
      Future<void> person(
        String name,
        Figure who,
        Clothes on,
        FaceMood mood, {
        bool flip = false,
      }) => draw('$_debug/sample_$name.png', body, (c) {
        if (flip) {
          c
            ..translate(body.width, 0)
            ..scale(-1, 1);
        }
        FigurePainter(figure: who, clothes: on, mood: mood).paint(c, body);
      });
      await person('partner_happy', them, theirs, FaceMood.happy, flip: true);
      await person('partner_asleep', them, theirs, FaceMood.asleep, flip: true);
      await person('me', me, mine, FaceMood.excited);
      await draw(
        '$_debug/sample_hug.png',
        art,
        (c) => GesturePainter('Hug', me, mine, them, theirs).paint(c, art),
      );
    });
  });
}
