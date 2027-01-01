import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/core/notifications/push_dispatcher.dart';
import 'package:zer0mi1es/core/notifications/this_device.dart';
import 'package:zer0mi1es/features/notifications/notice.dart';

import 'support/fake_client.dart';

final _server = File(
  '../backend/supabase/functions/push-notification/message.ts',
).readAsStringSync();

void main() {
  const notYet = PostgrestException(message: '', code: 'PGRST202');

  group('the server and the app agree', () {
    test('on the channels', () {
      final type = RegExp(
        r'export type Channel =([^;]+);',
      ).firstMatch(_server)!.group(1)!;
      expect(
        RegExp(r'"(\w+)"').allMatches(type).map((m) => m.group(1)).toSet(),
        {for (final channel in NoticeChannel.values) channel.id},
      );
    });

    test('on where a tap leads', () {
      final places = {
        for (final line in RegExp(r'open: ([^,\n]+),').allMatches(_server))
          for (final m in RegExp(r'"(\w+)"').allMatches(line.group(1)!))
            m.group(1)!,
      };
      expect(places, containsAll(['promise', 'visit', 'dates', 'photo']));
      for (final place in places) {
        expect(placeToOpen({'open': place}), place);
      }
    });
  });

  test('a strange or older notification opens Home', () {
    expect(placeToOpen({}), 'home');
    expect(placeToOpen({'table': 'love_drops'}), 'home');
    expect(placeToOpen({'open': 'settings'}), 'home');
    expect(placeToOpen({'open': 7}), 'home');
  });

  test('Home keeps quiet only about what it shows itself', () {
    expect(homeShowsIt({'tag': 'Kiss'}), isTrue);
    expect(homeShowsIt({'tag': 'talk'}), isTrue);
    expect(homeShowsIt({'tag': 'mood'}), isTrue);
    expect(homeShowsIt({'tag': 'nudge'}), isFalse);
    expect(homeShowsIt({'tag': 'reaction'}), isFalse);
    expect(homeShowsIt({'tag': 'used:1'}), isFalse);
    expect(homeShowsIt({}), isFalse);
  });

  test('only the quiet channel is silent', () {
    for (final channel in NoticeChannel.values) {
      final loud = channel != NoticeChannel.quiet;
      expect(channel.android.playSound, loud, reason: channel.id);
      expect(channel.android.enableVibration, loud, reason: channel.id);
    }
    expect(NoticeChannel.of('gone'), NoticeChannel.messages);
  });

  test('a request says what kind it is and nothing private', () async {
    final client = RecordingClient();
    final push = PushDispatcher(client);
    await push.notify('love_drops', type: 'Note');
    await push.notify('connection_signals', status: 'yes');
    await push.notify('daily_photos');
    expect(client.asked.map((one) => one.$2), [
      {
        'table': 'love_drops',
        'record': {'type': 'Note'},
      },
      {
        'table': 'connection_signals',
        'record': {'status': 'yes'},
      },
      {'table': 'daily_photos', 'record': <String, dynamic>{}},
    ]);
  });

  group('this phone', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('joins the list, and leaves it on sign-out', () async {
      final client = RecordingClient();
      await rememberThisDevice(client, 'tablet');
      await forgetThisDevice(client);
      expect(client.asked, hasLength(2));
      expect(client.asked[0].$1, 'save_push_device');
      expect(client.asked[0].$2, {
        'p_token': 'tablet',
        'p_platform': 'android',
      });
      expect(client.asked[1].$1, 'forget_push_device');
      expect(client.asked[1].$2, {'p_token': 'tablet'});
      expect(CacheKeys.isPersonal(CacheKeys.pushToken), isTrue);
    });

    test('still works before the database has the list', () async {
      final client = RecordingClient(
        failing: {'save_push_device': notYet, 'forget_push_device': notYet},
      );
      await rememberThisDevice(client, 'phone');
      await forgetThisDevice(client);
      expect(
        [
          for (final (what, values) in client.asked)
            if (what.startsWith('update')) values,
        ],
        [
          {'fcm_token': 'phone'},
          {'fcm_token': null},
        ],
      );
    });

    test('a real failure is not mistaken for an older database', () async {
      final client = RecordingClient(
        failing: {
          'save_push_device': const PostgrestException(
            message: '',
            code: '42501',
          ),
        },
      );
      await expectLater(
        rememberThisDevice(client, 'phone'),
        throwsA(isA<PostgrestException>()),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CacheKeys.pushToken), isNull);
    });
  });
}
