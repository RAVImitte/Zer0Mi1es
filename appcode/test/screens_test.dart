import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/app/splash_screen.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/features/auth/presentation/auth_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/new_password_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/profile_setup_screen.dart';
import 'package:zer0mi1es/features/canvas/domain/stroke.dart';
import 'package:zer0mi1es/features/couple/presentation/couple_screen.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';
import 'package:zer0mi1es/features/deck/presentation/deck_screen.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/presentation/figure_screen.dart';
import 'package:zer0mi1es/features/home/presentation/home_sheets.dart';
import 'package:zer0mi1es/features/home/presentation/providers/couple_state.dart';
import 'package:zer0mi1es/features/promises/data/promise_repository.dart';
import 'package:zer0mi1es/features/promises/presentation/promises_screen.dart';
import 'package:zer0mi1es/features/settings/settings_screen.dart';
import 'package:zer0mi1es/features/today/presentation/today_screen.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/outfit_sheet.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/question_sheets.dart';
import 'package:zer0mi1es/features/us/us_screen.dart';
import 'package:zer0mi1es/features/visit/presentation/visit_screen.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/voice_screen.dart';

import 'support/world.dart';

final drawing = [
  Stroke(AppColors.sun, const [
    Offset(.2, .3), Offset(.35, .22), Offset(.5, .3), Offset(.65, .22), //
    Offset(.8, .3),
  ], width: 14),
  Stroke(AppColors.stock, const [
    Offset(.25, .6), Offset(.4, .72), Offset(.6, .72), Offset(.75, .6), //
  ], width: 9),
];

final days = [
  KeptDay(
    date: DateTime(2026, 10, 12),
    question: 'What did you want to be at seven?',
    myAnswer: 'A bus driver. The door button.',
    partnerAnswer: 'An astronaut, but only on weekends.',
    myGuess: 'A vet',
    myClothes: const Clothes(Color(0xFF2A3F5F), Color(0xFFC2AE84)),
    partnerClothes: const Clothes(Color(0xFFD9A8A8), Color(0xFF3C5680)),
  ),
  KeptDay(
    date: DateTime(2026, 10, 9),
    question: 'Which song is stuck in your head?',
    myAnswer: 'The one from the shop.',
    partnerAnswer: 'You know which one.',
  ),
];

final promises = [
  Promise(
      id: '1',
      text: 'One breakfast in bed',
      fromMe: false,
      createdAt: morning),
  Promise(
      id: '2',
      text: 'I’ll do the airport run at 4 am',
      fromMe: true,
      createdAt: morning),
  Promise(
      id: '3',
      text: 'A very long back rub',
      fromMe: true,
      createdAt: morning,
      usedAt: morning),
];

void main() {
  setUpAll(loadFonts);

  final screens = <String, (Widget, List<Override>)>{
    'splash': (const SplashScreen(), world()),
    'sign_in': (const AuthScreen(), world(paired: false)),
    'new_password': (const NewPasswordScreen(), world(paired: false)),
    'name': (const ProfileSetupScreen(), world(paired: false)),
    'pair': (const CoupleScreen(), world(paired: false)),
    'question': (const QuestionScreen(), world(back: drawing)),
    'photo': (const PhotoScreen(), world(back: drawing)),
    'question_turned': (
      const QuestionScreen(),
      world(today: answered, turned: {'question:q1'}, back: drawing)
    ),
    'voice': (const VoiceScreen(), world()),
    'us': (
      const UsScreen(),
      world(
          deck: days,
          promises: promises,
          visit: DateTime(2026, 11, 6),
          back: drawing)
    ),
    'deck': (const DeckScreen(), world(deck: days, back: drawing)),
    'deck_empty': (const DeckScreen(), world()),
    'promises': (const PromisesScreen(), world(promises: promises)),
    'promises_empty': (const PromisesScreen(), world()),
    'visit': (const VisitScreen(), world(visit: DateTime(2026, 11, 6))),
    'visit_empty': (const VisitScreen(), world()),
    'figure': (const FigureScreen(), world()),
    'settings': (const SettingsScreen(), world()),
  };

  for (final MapEntry(key: name, value: (screen, overrides))
      in screens.entries) {
    testWidgets('$name fits a phone', (tester) async {
      await show(tester, screen, overrides: overrides);
      expect(tester.takeException(), isNull);
      if (!name.startsWith('question_turned')) {
        expect(cutOff(tester), isEmpty);
      }
      await shoot(tester, name);
      if (name == 'figure') {
        for (final group in ['Face', 'Hats', 'Extras', 'Holding']) {
          await tester.tap(find.text(group));
          await tester.pumpAndSettle();
          expect(find.text('Save your figure').hitTestable(), findsOneWidget);
          await shoot(tester, 'figure_${group.toLowerCase()}');
        }
      }
    });
    testWidgets('$name fits a small phone with large text', (tester) async {
      await show(tester, screen,
          overrides: overrides, size: const Size(320, 640), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('drawing a day turns it face up', (tester) async {
    await show(tester, const DeckScreen(), overrides: world(deck: days));
    await tester.tap(find.text('Surprise us with a day'));
    await tester.pumpAndSettle();
    expect(find.text('Surprise us again'), findsOneWidget);
    await shoot(tester, 'deck_drawn');
  });

  testWidgets('both answered: the pair waits to be turned', (tester) async {
    await show(tester, const QuestionScreen(),
        overrides: world(today: answered));
    expect(find.text(answered.myAnswer!), findsNothing);
    await tester.tap(find.text('Turn them over'));
    await tester.pump(const Duration(seconds: 1));
  });

  for (final (name, open) in <(String, void Function(BuildContext))>[
    (
      'sheet_mood',
      (c) => showMySheet(c,
          figure: me,
          clothes: mineOn,
          partnerName: 'Mira',
          asleep: false,
          mood: 'Tired')
    ),
    (
      'sheet_partner',
      (c) => showPartnerSheet(c,
          name: 'Mira',
          figure: mira,
          clothes: theirsOn,
          dressed: true,
          face: FaceMood.happy,
          scene: PartnerScene.evening,
          mood: 'Happy',
          when: '6:11 pm, 8½ hours ahead',
          note: SeatNote('Call me later?', emoji: '💌', createdAt: morning))
    ),
    ('sheet_note', (c) => writeNote(c, 'Mira', onSend: (_) async => false)),
    ('sheet_talk', (c) => askToTalk(c, 'Mira')),
    ('sheet_outfit', showOutfitSheet),
  ]) {
    testWidgets('$name opens and fits', (tester) async {
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                  onPressed: () => open(context), child: const Text('open')),
            ),
          ),
        ),
        overrides: world(),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shoot(tester, name);
    });
  }

  Future<void> openSheet(
    WidgetTester tester,
    void Function(BuildContext) open, {
    Size size = const Size(360, 840),
    double keyboard = 0,
  }) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
              onPressed: () => open(context), child: const Text('open')),
        ),
      ),
      overrides: world(),
      size: size,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    if (keyboard > 0) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
      await tester.pumpAndSettle();
    }
  }

  /// How far the page itself can still scroll down.
  double leftToScroll(WidgetTester tester) => [
        0.0,
        for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable)))
          if (s.position.axis == Axis.vertical &&
              s.context.findAncestorWidgetOfExactType<TextField>() == null)
            s.position.maxScrollExtent,
      ].reduce((a, b) => a > b ? a : b);

  for (final size in const [Size(360, 840), Size(360, 780)]) {
    testWidgets('the whole outfit picker fits at $size', (tester) async {
      await openSheet(tester, showOutfitSheet, size: size);
      expect(leftToScroll(tester), 0);
      expect(cutOff(tester), isEmpty);
      expect(find.text('Wear this today').hitTestable(), findsOneWidget);
      await shoot(tester, 'sheet_outfit_${size.height.round()}');
      final saveAt = tester.getCenter(find.text('Wear this today'));
      await tester.drag(find.text('T-shirt'), const Offset(-900, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dress'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Wear this today')), saveAt,
          reason: 'nothing jumps when a dress hides the bottoms');
      await shoot(tester, 'sheet_dress');
    });
  }

  for (final (name, save, open) in <(String, String, void Function(BuildContext))>[
    (
      'answer',
      'Save your answer',
      (c) => showAnswerSheet(c, question, 'Mira')
    ),
    (
      'note',
      'Send note',
      (c) => writeNote(c, 'Mira', onSend: (_) async => true)
    ),
  ]) {
    testWidgets('$name: save stays above the keyboard', (tester) async {
      await openSheet(tester, open, keyboard: 320);
      expect(find.text(save).hitTestable(), findsOneWidget);
      expect(leftToScroll(tester), 0);
      await shoot(tester, 'typing_$name');
    });
    testWidgets('$name: save stays above the keyboard on a small phone',
        (tester) async {
      await openSheet(tester, open, size: const Size(320, 568), keyboard: 260);
      expect(tester.takeException(), isNull);
      expect(find.text(save).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('a note that fails to send keeps the words', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                writeNote(context, 'Mira', onSend: (_) async => false),
            child: const Text('open'),
          ),
        ),
      ),
      overrides: world(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Miss you');
    await tester.pump();
    await tester.ensureVisible(find.text('Send note'));
    await tester.tap(find.text('Send note'));
    await tester.pumpAndSettle();
    expect(find.text('Miss you'), findsOneWidget);
    expect(find.textContaining('Not sent.'), findsOneWidget);
  });
}
