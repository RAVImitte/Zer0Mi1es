import 'package:supabase_flutter/supabase_flutter.dart';

bool isWrongCredentials(AuthException error) {
  final message = error.message.toLowerCase();
  return message.contains('invalid login') ||
      message.contains('invalid credentials');
}

String humanizeAuthError(Object error, {bool isSignIn = false}) {
  // First: its text holds the web address, which contains the word "password".
  if (error is AuthRetryableFetchException) {
    return 'Can’t reach Zero Miles. Check your internet connection and try '
        'again.';
  }
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (isWrongCredentials(error)) return 'Wrong email or password.';
    if (error.statusCode == '429') {
      return 'Too many tries. Wait a few minutes, then try again.';
    }
    if (message.contains('should be different')) {
      return 'That’s your current password. Choose a different one.';
    }
    if (message.contains('already registered') ||
        message.contains('already been registered')) {
      return 'That email already has an account.';
    }
    if (message.contains('email not confirmed')) {
      return 'Check your email to confirm your account.';
    }
    final looksLikeLength = message.contains('at least') ||
        message.contains('too short') ||
        message.contains('weak password') ||
        message.contains('password should');
    if (!isSignIn && looksLikeLength) {
      return 'Use at least 8 characters for your password.';
    }
    return error.message;
  }
  return 'Something went wrong. Try again.';
}

bool isValidEmail(String email) {
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
}