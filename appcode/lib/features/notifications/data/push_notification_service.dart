import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/notifications/this_device.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../home_widget/widget_snapshot.dart';
import '../notice.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Something changed for the couple, so the widget looks again.
  try {
    await expireWidget();
  } catch (e) {
    debugPrint('widget not told: $e');
  }
}

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  return PushNotificationService(ref.watch(supabaseClientProvider));
});

class PushNotificationService {
  PushNotificationService(this._supabase);

  final SupabaseClient _supabase;
  final _fcm = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  bool _started = false;

  /// Where each notification tapped from now on leads.
  Stream<String> get taps => _taps.stream;

  /// Whether Home is what they are looking at right now.
  bool Function() homeInFront = () => false;

  /// Safe to call each time Home opens. Returns where the notification that
  /// started the app leads, the first time only.
  Future<String?> start() async {
    if (_started) return null;
    _started = true;
    try {
      await _prepareLocal();
    } catch (e) {
      debugPrint('notifications in the open app will not show: $e');
    }

    // With the app open, this app decides what is worth showing.
    await _fcm.setForegroundNotificationPresentationOptions();
    FirebaseMessaging.onMessage.listen(_arrivedInApp);
    FirebaseMessaging.onMessageOpenedApp
        .listen((message) => _taps.add(placeToOpen(message.data)));
    _fcm.onTokenRefresh.listen(_remember);

    final opener = await _fcm.getInitialMessage();
    if (opener != null) return placeToOpen(opener.data);
    final launch = await _local.getNotificationAppLaunchDetails();
    return launch != null && launch.didNotificationLaunchApp
        ? launch.notificationResponse?.payload
        : null;
  }

  Future<void> _prepareLocal() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_heart'),
        // Firebase asks for permission below.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (tapped) =>
          _taps.add(tapped.payload ?? 'home'),
    );
    final android = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      for (final channel in NoticeChannel.values) {
        await android.createNotificationChannel(channel.android);
      }
      // The one channel older versions put everything in.
      await android.deleteNotificationChannel(channelId: 'zer0mi1es_channel');
    }
  }

  /// Asks for permission, then lets this phone ring.
  Future<void> register() async {
    final settings = await _fcm.requestPermission();
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      debugPrint('notifications are not allowed');
      return;
    }
    final token = await _fcm.getToken();
    if (token != null) await _remember(token);
  }

  /// They are in the app now, where everything can be seen.
  Future<void> clearAll() => _local.cancelAll();

  Future<void> _arrivedInApp(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    if (homeInFront() && homeShowsIt(message.data)) return;
    final channel = NoticeChannel.of(notification.android?.channelId);
    final tag = notification.android?.tag;
    try {
      await _local.show(
        // Android's own ones use 0 with a tag, so a newer one replaces either.
        id: tag == null ? message.hashCode & 0x7fffffff : 0,
        title: notification.title,
        body: notification.body,
        payload: placeToOpen(message.data),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.label,
            channelDescription: channel.about,
            importance: channel.importance,
            priority: channel == NoticeChannel.quiet
                ? Priority.low
                : Priority.high,
            tag: tag,
          ),
          iOS: DarwinNotificationDetails(
            presentSound: channel != NoticeChannel.quiet,
          ),
        ),
      );
    } catch (e) {
      debugPrint('notification not shown: $e');
    }
  }

  Future<void> _remember(String token) async {
    try {
      await rememberThisDevice(_supabase, token);
    } catch (e) {
      debugPrint('this phone was not saved for notifications: $e');
    }
  }
}
