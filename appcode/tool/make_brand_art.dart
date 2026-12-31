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
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/core/widgets/logo.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/presentation/figure_painter.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/card_drawing.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/couple_stage.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/gesture_art.dart';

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

// Made-up people for the widget's pictures.
const _them = Figure(
  skin: 3,
  hair: HairStyle.curly,
  hairColor: 1,
  held: HeldThing.boba,
  glasses: true,
  headwear: Headwear.bow,
);
const _me = Figure(skin: 1, held: HeldThing.controller);
const _theirs = Clothes(
  Color(0xFFEFA3B8),
  Color(0xFF3C5680),
  topKind: TopKind.dress,
);
const _mine = Clothes(
  AppColors.sun,
  Color(0xFF3C5680),
  topKind: TopKind.hoodie,
);

/// What Android shows in its list of widgets. You left, your partner right.
class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    Widget words(String words, double size, Color ink) => Text(
      words,
      style: TextStyle(
        fontFamily: 'Roboto',
        fontWeight: FontWeight.w700,
        fontSize: size,
        height: 1.15,
        color: ink,
      ),
    );
    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.stock,
        borderRadius: BorderRadius.circular(20),
      ),
      child: words(text, 12, AppColors.ink),
    );
    Widget half(String name, String time, String mood, Color ink) => Expanded(
      child: Column(
        children: [
          const SizedBox(height: 7),
          words(name, 16, ink),
          words(time, 12, ink),
          const SizedBox(height: 3),
          pill(mood),
        ],
      ),
    );
    Widget card(String name) => Expanded(
      child: Container(
        width: 76,
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
        decoration: BoxDecoration(
          color: AppColors.stock,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Column(
          children: [
            Expanded(
              child: GestureArt(
                type: name,
                me: _me,
                myClothes: _mine,
                partner: _them,
                partnerClothes: _theirs,
              ),
            ),
            words(name, 12, AppColors.ink),
          ],
        ),
      ),
    );
    return Container(
      width: 328,
      height: 168,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.table,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CoupleStage(
                    me: StagePerson(
                      figure: _me,
                      clothes: _mine,
                      mood: FaceMood.happy,
                      scene: PartnerScene.afternoon,
                    ),
                    partner: StagePerson(
                      figure: _them,
                      clothes: _theirs,
                      mood: FaceMood.happy,
                      scene: PartnerScene.night,
                    ),
                    top: 64,
                    bottom: 12,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      half('You', '1:09 pm', 'Happy', AppColors.ink),
                      half('Mira', '2:39 am', 'Happy', Colors.white),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [card('Kiss'), const SizedBox(height: 8), card('Hug')],
          ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('widget preview', (tester) async {
    await tester.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'];
      final bold = File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      ).readAsBytesSync();
      await (FontLoader('Roboto')
            ..addFont(Future.value(ByteData.sublistView(bold))))
          .load();
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(key: key, child: const _Preview()),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final page =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await page.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '$_res/drawable-nodpi/widget_preview.png',
      ).writeAsBytes(png!.buffer.asUint8List());
    });
  });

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
      const them = _them, me = _me, theirs = _theirs, mine = _mine;
      await card('kiss', GesturePainter('Kiss', me, mine, them, theirs));
      await card('hug', GesturePainter('Hug', me, mine, them, theirs));
      await card('question', const _Asking());
      await card('photo', const _Snap());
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
      await person('partner_happy', them, theirs, FaceMood.happy);
      await person('partner_asleep', them, theirs, FaceMood.asleep);
      await person('me', me, mine, FaceMood.excited, flip: true);
      await draw(
        '$_debug/sample_hug.png',
        art,
        (c) => GesturePainter('Hug', me, mine, them, theirs).paint(c, art),
      );
    });
  });
}

/// The widget shows one picture per card, whatever the stage.
class _Asking extends CardDrawing {
  const _Asking();

  @override
  void draw(Canvas canvas) {
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(12, 5, 60, 46),
          const Radius.circular(19),
        ),
      );
    final tail = Path()
      ..moveTo(25, 46)
      ..lineTo(21, 62)
      ..lineTo(42, 49)
      ..close();
    drawShape(
      canvas,
      Path.combine(PathOperation.union, bubble, tail),
      AppColors.morning,
    );
    canvas
      ..drawPath(
        Path()
          ..moveTo(34, 22)
          ..cubicTo(34, 10, 52, 11, 50, 22)
          ..cubicTo(49, 28, 42, 27, 42, 34),
        cardInk..strokeWidth = 5,
      )
      ..drawCircle(const Offset(42, 42.5), 3, Paint()..color = AppColors.ink);
  }
}

class _Snap extends CardDrawing {
  const _Snap();

  @override
  void draw(Canvas canvas) {
    canvas
      ..translate(42, 33)
      ..rotate(0.08)
      ..translate(-42, -33);
    drawShape(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(15, 3, 54, 60),
          const Radius.circular(6),
        ),
      ),
      Colors.white,
    );
    const view = Rect.fromLTWH(21, 9, 42, 38);
    canvas
      ..save()
      ..clipRect(view)
      ..drawRect(view, Paint()..color = AppColors.afternoon)
      ..drawCircle(const Offset(52, 19), 6, Paint()..color = AppColors.sun)
      ..drawOval(
        const Rect.fromLTWH(10, 32, 44, 34),
        Paint()..color = AppColors.mint,
      )
      ..drawOval(
        const Rect.fromLTWH(38, 36, 40, 30),
        Paint()..color = const Color(0xFF9FD8B4),
      )
      ..restore()
      ..drawRect(view, cardInk..strokeWidth = 2.5);
  }
}
