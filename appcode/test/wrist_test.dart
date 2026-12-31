import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/presentation/figure_painter.dart';
import 'package:zer0mi1es/features/figure/domain/figure_pose.dart';

import 'support/world.dart';

/// Where the watch sits with the arms down.
const wrist = Rect.fromLTWH(62, 180, 28, 28);

Future<Uint8List> wristOf(Set<Extra> extras, HeldThing held) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..clipRect(Offset.zero & wrist.size)
    ..translate(-wrist.left, -wrist.top);
  FigureArt(
    figure: me.copyWith(extras: extras, held: held),
    clothes: mineOn,
  ).paint(canvas);
  final image = await recorder
      .endRecording()
      .toImage(wrist.width.toInt(), wrist.height.toInt());
  return (await image.toByteData())!.buffer.asUint8List();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('nothing held ever covers a watch or bracelet', (tester) async {
    await tester.runAsync(() async {
      final bare = await wristOf(const {}, HeldThing.nothing);
      for (final extra in const [Extra.watch, Extra.bracelet]) {
        final worn = await wristOf({extra}, HeldThing.nothing);
        expect(worn, isNot(bare), reason: '$extra is on this wrist');
        for (final thing in HeldThing.values) {
          expect(await wristOf({extra}, thing), worn,
              reason: '$thing over $extra');
        }
      }
    });
  });

  testWidgets('worn in every pose', (tester) async {
    FigureArt art(FigurePose pose, Extra extra, HeldThing held) => FigureArt(
          figure: me.copyWith(extras: {extra}, held: held),
          clothes: extra == Extra.watch ? mineOn : theirsOn,
          pose: pose,
        );
    await show(
      tester,
      Scaffold(
        body: Row(children: [
          for (final (pose, held) in const [
            (FigurePose(), HeldThing.laptop),
            (FigurePose(), HeldThing.guitar),
            (FigurePose(armsUp: 1), HeldThing.controller),
            (FigurePose(reach: 1), HeldThing.teddy),
            (FigurePose(wrap: 1), HeldThing.nothing),
          ])
            for (final extra in const [Extra.watch, Extra.bracelet])
              SizedBox(
                width: 130,
                height: 200,
                child: CustomPaint(painter: _One(art(pose, extra, held))),
              ),
        ]),
      ),
      size: const Size(1300, 220),
    );
    expect(tester.takeException(), isNull);
    await shoot(tester, 'wrist');
  });
}

class _One extends CustomPainter {
  const _One(this.art);

  final FigureArt art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 220)
      ..translate(-36, 0);
    art.paint(canvas);
  }

  @override
  bool shouldRepaint(_One old) => false;
}
