import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zer0mi1es/core/supabase/supabase_providers.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/features/canvas/data/canvas_repository.dart';
import 'package:zer0mi1es/features/canvas/domain/ideas.dart';
import 'package:zer0mi1es/features/canvas/domain/stroke.dart';
import 'package:zer0mi1es/features/canvas/presentation/canvas_screen.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/matches/match.dart';
import 'package:zer0mi1es/features/stickers/sticker.dart';

import 'support/fake_client.dart';
import 'support/world.dart';

class FakeCanvas implements CanvasRepository {
  FakeCanvas(this.strokes);

  List<Map<String, dynamic>> strokes;
  Uint8List? kept;
  bool fails = false;

  @override
  Future<CanvasMural?> load(String coupleId) async =>
      CanvasMural(strokes: strokes, updatedAt: morning);

  @override
  Future<void> save(String id, List<Map<String, dynamic>> strokes) async {
    if (fails) throw Exception('offline');
    this.strokes = strokes;
  }

  @override
  Future<void> keepPage(String coupleId, Uint8List png) async {
    if (fails) throw Exception('offline');
    kept = png;
  }

  @override
  RealtimeChannel subscribe(
    String coupleId, {
    required void Function(CanvasMural mural) onRemote,
  }) => FakeChannel();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final page = [
  Stroke(AppColors.morning, const [Offset(.5, .5)], pen: Pen.paper),
  Stroke(AppColors.red, const [
    Offset(.15, .3), Offset(.3, .2), Offset(.5, .32), Offset(.7, .2), //
    Offset(.85, .3),
  ], width: 14),
  Stroke(AppColors.sky, const [
    Offset(.15, .48), Offset(.4, .4), Offset(.6, .5), Offset(.85, .42), //
  ], width: 9, pen: Pen.glow),
  Stroke(AppColors.stock, const [
    Offset(.15, .62), Offset(.4, .56), Offset(.6, .64), Offset(.85, .58), //
  ], width: 12, pen: Pen.rainbow),
  Stroke(AppColors.blush, const [
    Offset(.15, .75), Offset(.5, .7), Offset(.85, .76), //
  ], width: 9, pen: Pen.hearts),
  Stroke(AppColors.stock, const [Offset(.5, .88)],
      width: 70, pen: Pen.stamp, stamp: '🐻'),
];

void main() {
  setUpAll(loadFonts);

  group('matches', () {
    const olive = Color(0xFF6A704C), blue = Color(0xFF3C5680);
    const hoodie = Clothes(olive, blue, topKind: TopKind.hoodie);

    test('clothes match by colour and kind, not by both wearing a T-shirt', () {
      expect(outfitMatch(hoodie, hoodie)!.id, 'outfit:all');
      expect(outfitMatch(hoodie, const Clothes(olive, blue))!.id,
          'outfit:color');
      expect(
          outfitMatch(hoodie, const Clothes(blue, olive, topKind: TopKind.hoodie))!
              .id,
          'outfit:kind');
      expect(outfitMatch(const Clothes(olive, blue), const Clothes(blue, olive)),
          isNull);
      expect(outfitMatch(hoodie, null), isNull);
    });

    test('bad days are met gently, and nobody matches while asleep', () {
      expect(matchesFor(myMood: 'Sad', theirMood: 'Sad').single.gentle, isTrue);
      expect(matchesFor(myMood: 'Happy', theirMood: 'Happy').single.gentle,
          isFalse);
      expect(matchesFor(myMood: 'Happy', theirMood: 'Sad'), isEmpty);
      expect(matchesFor(myMood: 'Happy', theirMood: 'Happy', asleep: true),
          isEmpty);
      expect(matchesFor(), isEmpty);
    });
  });

  test('stickers count what you did together, and never go away', () {
    KeptDay day(int d, {String guess = ''}) => KeptDay(
          date: DateTime(2026, 10, d),
          question: 'q',
          myAnswer: 'a',
          partnerAnswer: 'Rain, again!',
          myGuess: guess,
          myPhoto: d == 1 ? 'x' : null,
          partnerPhoto: d == 1 ? 'y' : null,
        );
    Set<String> earned(List<KeptDay> days, {int used = 0}) => {
          for (final s in stickersFrom(days: days, promisesUsed: used))
            if (s.earned) s.id,
        };
    expect(earned(const []), isEmpty);
    // Seven days, with gaps.
    final some = [for (var i = 0; i < 7; i++) day(1 + i * 3)];
    expect(earned(some), {'answer1', 'photo1', 'answer7'});
    expect(earned([day(2, guess: 'rain again')], used: 1),
        {'answer1', 'guess1', 'promise1'});
  });

  test('every pen survives the trip through the server', () {
    for (final stroke in page) {
      final back = Stroke.fromJson(
          jsonDecode(jsonEncode(stroke.toJson())) as Map<String, dynamic>)!;
      expect(back.same(stroke), isTrue);
      expect(back.width, stroke.width);
    }
    // Saved by the version before pens existed.
    final old = Stroke.fromJson(const {
      'color': 0xFFFFFFFF,
      'erase': false,
      'width': 4,
      'points': [
        [0.123456789, 0.5],
      ],
    })!;
    expect(old.pen, Pen.marker);
    // Drawn by a newer version than this one.
    expect(Stroke.fromJson(const {'color': 1, 'pen': 'glitter', 'points': []})!
        .pen, Pen.marker);
  });

  test('both phones get the same idea, and a new one the next day', () {
    expect(ideaFor('2026-10-14'), ideaFor('2026-10-14'));
    expect(ideaFor('2026-10-14'), isNot(ideaFor('2026-10-15')));
  });

  group('drawing', () {
    late FakeClient client;
    late FakeCanvas repo;

    Future<void> open(WidgetTester tester, {Size size = phone}) async {
      client = FakeClient();
      repo = FakeCanvas([for (final s in page) s.toJson()]);
      await show(
        tester,
        const CanvasScreen(),
        overrides: [
          ...world(),
          supabaseClientProvider.overrideWithValue(client),
          canvasRepositoryProvider.overrideWithValue(repo),
        ],
        size: size,
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    Finder drawingArea() => find.bySemanticsLabel('Drawing area');

    testWidgets('a line is shared, saved and can be undone', (tester) async {
      await open(tester);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'canvas');
      await tester.tap(find.bySemanticsLabel('Hearts'));
      await tester.pump();
      await tester.dragFrom(tester.getCenter(drawingArea()), const Offset(60, 40));
      await tester.pump(const Duration(seconds: 1));
      expect(client.live.told.map((t) => t.$1), contains('move'));
      expect(client.live.told.last.$1, 'stroke');
      expect(client.live.told.last.$2['pen'], 'hearts');
      expect(repo.strokes.length, page.length + 1);
      await tester.tap(find.byTooltip('Undo your last line'));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.strokes.length, page.length);
    });

    testWidgets('stamps, paper and erasing work', (tester) async {
      await open(tester);
      await tester.tap(find.bySemanticsLabel('Stamps'));
      await tester.pump();
      await shoot(tester, 'canvas_stamps');
      await tester.tap(find.bySemanticsLabel('🐰 stamp'));
      await tester.pump();
      await tester.tapAt(tester.getCenter(drawingArea()));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.strokes.last['stamp'], '🐰');
      await tester.tap(find.bySemanticsLabel('Paper'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Pink paper'));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.strokes.last['pen'], 'paper');
      await shoot(tester, 'canvas_paper');
      await tester.tap(find.text('Erase'));
      await tester.pump();
      await tester.dragFrom(tester.getCenter(drawingArea()), const Offset(60, 40));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.strokes.last['erase'], true);
      expect(tester.takeException(), isNull);
    });

    testWidgets('you see the partner draw, and where they are', (tester) async {
      await open(tester);
      final line = Stroke(AppColors.leaf, const [
        Offset(.2, .3), Offset(.4, .4), Offset(.6, .35), //
      ], width: 9);
      client.live.heard['move']!(
          {...line.toJson(), 'first': true, 'user_id': 'mira'});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Mira is drawing with you'), findsOneWidget);
      await shoot(tester, 'canvas_partner');
      client.live.heard['stroke']!({...line.toJson(), 'user_id': 'mira'});
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Mira is drawing with you'), findsNothing);
      // Their phone saves theirs. This one only shows it.
      expect(repo.strokes.length, page.length);
    });

    testWidgets('it plays back from the start', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Watch it being drawn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byTooltip('Stop'), findsOneWidget);
      await shoot(tester, 'canvas_replay');
      await tester.pump(const Duration(seconds: 13));
      await tester.pump();
      expect(find.byTooltip('Stop'), findsNothing);
    });

    testWidgets('keeping a page saves a picture before it clears the page',
        (tester) async {
      await open(tester);
      Future<void> keep() async {
        await tester.tap(find.byTooltip('Keep, save or wipe'));
        await tester.pumpAndSettle();
        await shoot(tester, 'canvas_more');
        await tester.tap(find.text('Keep it and start a new one'));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      repo.fails = true;
      await keep();
      expect(repo.kept, isNull);
      expect(repo.strokes.length, page.length);
      expect(client.live.told.where((t) => t.$1 == 'clear'), isEmpty);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      repo.fails = false;
      await keep();
      expect(repo.kept!.sublist(1, 4), 'PNG'.codeUnits);
      expect(repo.strokes, isEmpty);
      expect(client.live.told.last.$1, 'clear');
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });

    for (final size in const [Size(320, 568), Size(900, 1440), Size(1440, 900)]) {
      testWidgets('fits at $size', (tester) async {
        await open(tester, size: size);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(drawingArea()).height, greaterThan(180));
        await shoot(tester, 'canvas_${size.width.round()}');
      });
    }
  });
}
