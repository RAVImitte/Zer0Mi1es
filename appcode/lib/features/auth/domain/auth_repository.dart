import 'package:supabase_flutter/supabase_flutter.dart';
import '../../figure/domain/figure.dart';

abstract class AuthRepository {
  Stream<AuthState> get authState;

  Session? get currentSession;

  Future<void> signIn(String email, String password);

  Future<void> signUp(String email, String password);

  Future<void> resetPassword(String email);

  Future<void> updatePassword(String password);

  Future<void> signOut();

  Future<void> setupProfile(String displayName, Figure figure);

  Future<void> updateDisplayName(String displayName);

  Future<void> syncTimezone(String ianaName);

  Future<void> deleteAccount();
}
