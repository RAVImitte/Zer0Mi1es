import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;
import 'package:zer0mi1es/core/theme/app_motion.dart';
import 'package:zer0mi1es/core/theme/app_theme.dart';
import 'package:zer0mi1es/core/time/clock_provider.dart';
import 'package:zer0mi1es/core/widgets/app_offline_banner.dart';
import 'package:zer0mi1es/features/auth/data/supabase_auth_repository.dart';
import 'package:zer0mi1es/features/canvas/domain/stroke.dart';
import 'package:zer0mi1es/features/canvas/presentation/card_back.dart';
import 'package:zer0mi1es/features/couple/data/supabase_couple_repository.dart';
import 'package:zer0mi1es/features/daily_question/domain/daily_question_state.dart';
import 'package:zer0mi1es/features/daily_question/presentation/providers/question_providers.dart';
import 'package:zer0mi1es/features/deck/data/deck_repository.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/people/data/people.dart';
import 'package:zer0mi1es/features/promises/data/promise_repository.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/visit/data/visit_repository.dart';
import 'package:zer0mi1es/features/voice_drop/domain/voice_drop.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/providers/voice_providers.dart';

/// Loads the shipped typeface and icons, so layout is tested as people see it.
Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppMotion.idle = false;
  final gabarito = FontLoader('Gabarito');
  for (final weight in ['Medium', 'Bold', 'Black']) {
    gabarito.addFont(rootBundle.load('assets/fonts/Gabarito-$weight.ttf'));
  }
  await gabarito.load();
  final icons = FontLoader('packages/phosphoricons_flutter/PhosphorRegular');
  icons.addFont(rootBundle
      .load('packages/phosphoricons_flutter/lib/fonts/Phosphor.ttf'));
  await icons.load();
}

final morning = DateTime(2026, 10, 14, 9, 41);

const mira = Figure(
  skin: 3,
  hair: HairStyle.curly,
  hairColor: 1,
  held: HeldThing.boba,
  glasses: true,
  headwear: Headwear.bow,
);
const me = Figure(
    skin: 1, hair: HairStyle.short, held: HeldThing.controller);
const mineOn = Clothes(Color(0xFF6A704C), Color(0xFF3C5680),
    topKind: TopKind.hoodie);
const theirsOn = Clothes(Color(0xFFEFA3B8), Color(0xFF3C5680),
    topKind: TopKind.dress);

final question = const DailyQuestionState(
  status: QuestionStatus.waitingForPartner,
  connectionId: 'q1',
  questionText: 'What’s a smell that takes you home?',
  partnerHasAnswered: true,
);

final answered = const DailyQuestionState(
  status: QuestionStatus.revealed,
  connectionId: 'q1',
  questionText: 'What’s a smell that takes you home?',
  myAnswer: 'Rain on the hot road outside my school.',
  partnerAnswer: 'My grandmother’s kitchen on a Sunday, when the onions '
      'were just starting to brown and the radio was on.',
  myGuess: 'Coffee',
  partnerHasAnswered: true,
);

/// A paired couple with a normal day's worth of things on the table.
List<Override> world({
  bool paired = true,
  Stream<AuthState>? authEvents,
  DateTime? now,
  DailyQuestionState? today,
  Set<String> turned = const {},
  List<KeptDay>? deck,
  List<Promise>? promises,
  DateTime? visit,
  List<Stroke> back = const [],
  Clothes? myClothes = mineOn,
  Clothes? partnerClothes = theirsOn,
}) =>
    [
      clockProvider.overrideWith((ref) => Stream.value(now ?? morning)),
      connectivityProvider
          .overrideWith((ref) => Stream.value([ConnectivityResult.wifi])),
      authStateProvider
          .overrideWith((ref) => authEvents ?? const Stream.empty()),
      currentUserIdProvider.overrideWithValue('me'),
      activeCoupleIdProvider
          .overrideWith((ref) => Stream.value(paired ? 'c1' : null)),
      partnerNameProvider.overrideWith((ref) => 'Mira Rao'),
      myRoleProvider.overrideWith((ref) => 'bear'),
      partnerRoleProvider.overrideWith((ref) => 'bunny'),
      peopleProvider.overrideWith((ref) => const People(
            me: Person(id: 'me', name: 'Sam', figure: me),
            partner: Person(id: 'mira', name: 'Mira Rao', figure: mira),
          )),
      cardBackProvider.overrideWith((ref) => back),
      dailyQuestionStateProvider
          .overrideWith((ref) => Stream.value(today ?? question)),
      turnedCardsProvider.overrideWith(() => FixedTurned(turned)),
      todayPhotosPairProvider.overrideWith(
          (ref) => const AsyncData(TodayPhotos(theyShared: true))),
      myClothesProvider.overrideWithValue(myClothes),
      partnerClothesProvider.overrideWithValue(partnerClothes),
      deckProvider.overrideWith((ref) => deck ?? const []),
      promisesProvider.overrideWith((ref) => promises ?? const []),
      visitDateProvider.overrideWith((ref) => visit),
      partnerVoicesProvider.overrideWith((ref) => Stream.value([
            VoiceDrop(
              id: 'v1',
              senderId: 'mira',
              storagePath: 'x',
              durationMs: 8400,
              expiresAt: DateTime.now().add(const Duration(hours: 9)),
            ),
          ])),
      heardVoicesProvider.overrideWith(FixedHeard.new),
    ];

class FixedTurned extends TurnedCards {
  FixedTurned(this.initial);
  final Set<String> initial;

  @override
  Set<String> build() => initial;
}

class FixedHeard extends HeardVoices {
  @override
  Set<String> build() => const {};
}

const phone = Size(360, 780);

Future<void> show(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],
  Size size = phone,
  double textScale = 1,
  bool reduceMotion = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2
    ..padding = const FakeViewPadding(top: 60, bottom: 48);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reduceMotion,
          ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Every text on screen that ends in "…" or was cut.
List<String> cutOff(WidgetTester tester) => [
      for (final paragraph
          in tester.renderObjectList<RenderParagraph>(find.byType(RichText)))
        if (paragraph.didExceedMaxLines) paragraph.text.toPlainText(),
    ];

const _shot = ValueKey('screen');

/// Saves what is on screen when ZM_SHOTS names a folder. Otherwise does nothing.
Future<void> shoot(WidgetTester tester, String name) async {
  final folder = Platform.environment['ZM_SHOTS'];
  if (folder == null) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}
