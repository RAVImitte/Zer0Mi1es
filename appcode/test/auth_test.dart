import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/core/routing/router.dart';
import 'package:zer0mi1es/core/theme/app_theme.dart';
import 'package:zer0mi1es/core/utils/auth_copy.dart';
import 'package:zer0mi1es/features/auth/data/supabase_auth_repository.dart';
import 'package:zer0mi1es/features/auth/domain/auth_repository.dart';
import 'package:zer0mi1es/features/auth/presentation/auth_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/new_password_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/profile_setup_screen.dart';

import 'support/world.dart';

final _session = Session(
  accessToken: 'token',
  tokenType: 'bearer',
  user: const User(
    id: 'me',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

class FakeAuth implements AuthRepository {
  FakeAuth({this.password = 'open sesame'});

  final String password;
  final tried = <String>[];
  final events = StreamController<AuthState>.broadcast();
  String? saved;
  Object? refuse;
  Session? session;

  @override
  Stream<AuthState> get authState => events.stream;

  @override
  Session? get currentSession => session;

  @override
  Future<void> signIn(String email, String password) async {
    tried.add(password);
    if (password != this.password) {
      throw const AuthException('Invalid login credentials', statusCode: '400');
    }
  }

  @override
  Future<void> updatePassword(String password) async {
    if (refuse != null) throw refuse!;
    saved = password;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadFonts);

  Future<void> signIn(WidgetTester tester, FakeAuth auth, String typed) async {
    await show(tester, const AuthScreen(), overrides: [
      ...world(paired: false),
      authRepositoryProvider.overrideWithValue(auth),
    ]);
    await tester.enterText(find.byType(TextField).first, 'a@b.co ');
    await tester.enterText(find.byType(TextField).last, typed);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a stray space after the password still signs in',
      (tester) async {
    final auth = FakeAuth();
    await signIn(tester, auth, 'open sesame ');
    expect(auth.tried, ['open sesame ', 'open sesame']);
    expect(find.text('Wrong email or password.'), findsNothing);
  });

  testWidgets('a password that really ends in a space works first time',
      (tester) async {
    final auth = FakeAuth(password: 'open sesame ');
    await signIn(tester, auth, 'open sesame ');
    expect(auth.tried, ['open sesame ']);
  });

  testWidgets('a wrong password is tried once and explained', (tester) async {
    final auth = FakeAuth();
    await signIn(tester, auth, 'nope');
    expect(auth.tried, ['nope']);
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  test('no connection is never called a wrong password', () {
    final copy = humanizeAuthError(
      AuthRetryableFetchException(
        message: 'SocketException: Failed host lookup, '
            'uri=https://x.supabase.co/auth/v1/token?grant_type=password',
      ),
      isSignIn: true,
    );
    expect(copy, contains('internet connection'));
  });

  testWidgets('a reset link opens the new password screen, then lets go',
      (tester) async {
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = phone * 2;
    addTearDown(tester.view.reset);
    final auth = FakeAuth();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...world(paired: false, authEvents: auth.events.stream),
        authRepositoryProvider.overrideWithValue(auth),
        registrationStatusProvider
            .overrideWith((ref) => Stream.value(RegistrationStatus.signedUp)),
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: AppTheme.theme,
          routerConfig: ref.watch(routerProvider),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AuthScreen), findsOneWidget);

    auth.events.addError(const AuthException('Email link is invalid'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('has expired'), findsOneWidget);

    auth.session = _session;
    auth.events.add(AuthState(AuthChangeEvent.passwordRecovery, _session));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(NewPasswordScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'short');
    await tester.tap(find.text('Save password'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Use at least 8 characters'), findsOneWidget);

    auth.refuse = const AuthException(
        'New password should be different from the old password.',
        statusCode: '422');
    await tester.enterText(find.byType(TextField), 'long enough ');
    await tester.tap(find.text('Save password'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Choose a different one'), findsOneWidget);

    auth.refuse = null;
    await tester.tap(find.text('Save password'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(auth.saved, 'long enough');
    expect(find.byType(NewPasswordScreen), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });
}
