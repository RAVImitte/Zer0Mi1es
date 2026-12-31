import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/features/home/presentation/providers/couple_state.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/home_widget/widget_background.dart';
import 'package:zer0mi1es/features/home_widget/widget_snapshot.dart';
import 'package:zer0mi1es/features/home_widget/widget_sync.dart';

import 'support/world.dart';

class FixedMoods extends CardMoodNotifier {
  @override
  CardMoods build() => CardMoods(
    myMood: 'Excited',
    theirMood: 'Happy',
    theirNote: SeatNote('meet me at nine', createdAt: DateTime.now()),
  );
}

Future<WidgetSnapshot> snapshot({bool turned = false}) async {
  final box = ProviderContainer(
    overrides: [
      ...world(
        today: answered,
        visit: DateTime(2026, 11, 6),
        turned: {if (turned) 'question:q1'},
      ),
      partnerStatusProvider.overrideWith(
        (ref) => Stream.value(const PartnerStatus()),
      ),
      cardMoodProvider.overrideWith(FixedMoods.new),
    ],
  );
  addTearDown(box.dispose);
  box.listen(widgetSnapshotProvider, (_, _) {});
  await pumpEventQueue();
  final now = box.read(widgetSnapshotProvider);
  return now!;
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final saved = <String, Object?>{};
  late Directory folder;
  var redrawn = 0;

  setUp(() {
    saved.clear();
    redrawn = 0;
    folder = Directory.systemTemp.createTempSync('zm_widget');
    messenger
      ..setMockMethodCallHandler(const MethodChannel('home_widget'), (
        call,
      ) async {
        final args = call.arguments as Map?;
        switch (call.method) {
          case 'saveWidgetData':
            saved[args!['id'] as String] = args['data'];
          case 'getWidgetData':
            return saved[args!['id']];
          case 'updateWidget':
            redrawn++;
        }
        return true;
      })
      ..setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => folder.path,
      );
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('it shows how you both are, and nothing you were sent', () async {
    final values = (await snapshot()).toValues(DateTime.now());
    expect(values['w_name'], 'Mira');
    expect(values['w_mood'], 'Happy');
    expect(values['w_face'], 'happy');
    expect(values['w_my_mood'], 'Excited');
    expect(values['w_visit'], '2026-11-06');
    expect(values['w_question'], 'Open it');
    expect(values['w_photo'], 'Unlock it');
    final all = values.values.join('\n');
    for (final secret in [
      'meet me at nine',
      answered.partnerAnswer!,
      answered.myAnswer!,
      answered.questionText!,
    ]) {
      expect(all, isNot(contains(secret)));
    }
  });

  test('nobody stays asleep on it for ever', () async {
    final now = DateTime(2026, 10, 14, 23);
    WidgetSnapshot asleep(DateTime? until) => WidgetSnapshot(
      coupleId: 'c1',
      name: 'Mira',
      zone: null,
      mood: 'Happy',
      asleep: true,
      asleepUntil: until,
      myMood: null,
      iAmAsleep: false,
      figure: mira,
      clothes: theirsOn,
      myFigure: me,
      myClothes: mineOn,
      visit: null,
      day: '2026-10-14',
      question: 'Waiting',
      photo: 'Waiting',
    );
    int ends(DateTime? until) =>
        int.parse(asleep(until).toValues(now)['w_asleep_until']!);
    expect(
      ends(null),
      now.add(const Duration(hours: 10)).millisecondsSinceEpoch,
    );
    final until = now.add(const Duration(hours: 2));
    expect(ends(until), until.millisecondsSinceEpoch);
  });

  testWidgets('saves every face, then forgets it all on signing out', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final now = await snapshot();
      await saveSnapshot(now);
      final names = Directory(
        '${folder.path}/widget',
      ).listSync().map((f) => f.uri.pathSegments.last).toSet();
      expect(names, hasLength(10));
      expect(names, containsAll(['partner_asleep.png', 'me.png', 'hug.png']));
      expect(saved['w_state'], 'ready');
      expect(redrawn, 1);

      await clearWidget('signed_out');
      expect(saved['w_state'], 'signed_out');
      expect(saved['w_name'], '');
      expect(saved['w_mood'], '');
      expect(Directory('${folder.path}/widget').existsSync(), isFalse);
      expect(redrawn, 2);

      // Pairing again draws them again.
      await saveSnapshot(now);
      expect(
        File('${folder.path}/widget/partner_happy.png').existsSync(),
        isTrue,
      );
    });
  });

  group('one tap sends one kiss', () {
    test('the open app does it, once', () async {
      final done = <String>[];
      answerWidget((job) async {
        done.add(job);
        return 'sent';
      });
      expect(await askApp('Kiss'), 'sent');
      expect(done, ['Kiss']);
    });

    test('an app that answers too late does nothing', () async {
      final done = <String>[];
      answerWidget((job) async {
        done.add(job);
        return 'sent';
      });
      // A widget that asked and then gave up waiting never says go.
      final inbox = ReceivePort();
      IsolateNameServer.lookupPortByName(
        'zeromiles.widget',
      )!.send(['Kiss', inbox.sendPort]);
      await inbox.first;
      await Future<void>.delayed(const Duration(milliseconds: 5300));
      expect(done, isEmpty);
    });

    test('a closed app leaves it to the widget', () async {
      final gone = ReceivePort()..close();
      IsolateNameServer.removePortNameMapping('zeromiles.widget');
      IsolateNameServer.registerPortWithName(gone.sendPort, 'zeromiles.widget');
      expect(await askApp('Kiss'), isNull);
    });
  });
}
