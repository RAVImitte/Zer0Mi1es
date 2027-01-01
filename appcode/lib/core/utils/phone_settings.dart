import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens this app's page in the phone's settings.
Future<bool> openPhoneSettings() async {
  try {
    if (Platform.isIOS) return await launchUrl(Uri.parse('app-settings:'));
    return await FlutterLocalNotificationsPlugin()
            .openAppNotificationSettings() ??
        false;
  } catch (e) {
    debugPrint('settings did not open: $e');
    return false;
  }
}
