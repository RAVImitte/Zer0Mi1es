import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/constants/app_constants.dart';
import '../core/time/time_zones.dart';
import '../features/home/card_photos.dart';
import '../features/home/home_memory.dart';
import '../features/home_widget/widget_background.dart';
import '../features/notifications/data/push_notification_service.dart';
import '../firebase_options.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  loadTimeZones();

  if (!Env.isConfigured) {
    runApp(const _MissingServer());
    return;
  }

  // None of these needs another, so they start together.
  final opening = Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
    ),
    CardPhotos.open(),
  ]);
  final prefs = await SharedPreferences.getInstance();
  await opening;
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  answerWidget();

  runApp(ProviderScope(
    overrides: [
      savedHomeProvider.overrideWithValue(prefs.getString(CacheKeys.home)),
    ],
    child: const Zer0Mi1esApp(),
  ));
}

/// Says so plainly, or every sign-in looks like a wrong password.
class _MissingServer extends StatelessWidget {
  const _MissingServer();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This build has no server address. Build it again with '
            '--dart-define-from-file=.env',
            style: TextStyle(fontSize: 20),
          ),
        ),
      ),
    ),
  );
}
