import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/domain/looks.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/gesture_art.dart';
import 'package:zer0mi1es/features/home_widget/widget_art.dart';
import 'support/world.dart';

void main() {
  setUpAll(loadFonts);
  testWidgets('the hug shows both people as they are drawn', (tester) async {
    Widget hug(Figure me, Figure them, double size) => SizedBox.square(
      dimension: size,
      child: GestureArt(
        type: 'Hug',
        me: me,
        myClothes: Clothes.defaultFor(null, me.gender),
        partner: them,
        partnerClothes: Clothes.defaultFor(null, them.gender),
      ),
    );
    final w = looksFor(Gender.woman), m = looksFor(Gender.man);
    await show(
      tester,
      Scaffold(
        body: Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (var i = 0; i < 4; i++) hug(m[i], w[i], 160),
            hug(figureOf(null, 'bear'), figureOf(null, 'bunny'), 160),
            for (var i = 0; i < 4; i++) hug(m[i], w[i], 56),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Changing only her hair has to change the picture.
    GesturePainter painter(Figure them) => GesturePainter(
      'Hug',
      m.first,
      Clothes.defaultFor(null),
      them,
      Clothes.defaultFor(null),
    );
    final long = await tester.runAsync(
      () => paintPng(painter(w.first), const Size.square(150)),
    );
    final bob = await tester.runAsync(
      () => paintPng(
        painter(w.first.copyWith(hair: HairStyle.bob)),
        const Size.square(150),
      ),
    );
    expect(long, isNot(equals(bob)));
    await shoot(tester, 'hug_couples');
  });
}
