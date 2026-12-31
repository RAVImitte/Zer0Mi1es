import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import '../core/config/env.dart';
import '../features/home_widget/widget_background.dart';
import '../features/notifications/data/push_notification_service.dart';
import '../firebase_options.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();

  if (!Env.isConfigured) {
    runApp(const _MissingServer());
    return;
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );
  answerWidget();

  runApp(const ProviderScope(child: Zer0Mi1esApp()));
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
