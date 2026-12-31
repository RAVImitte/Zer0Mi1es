import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import '../../../core/utils/auth_copy.dart';
import '../data/supabase_auth_repository.dart';
import '../../home_widget/widget_sync.dart';

part 'auth_view_model.g.dart';

@riverpod
class AuthViewModel extends _$AuthViewModel {
  @override
  AsyncValue<void> build() {
    return const AsyncValue.data(null);
  }

  Future<void> signIn(String email, String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      try {
        await repo.signIn(email, password);
      } on AuthException catch (e) {
        // Keyboards add a space after a suggestion, and some accounts were made
        // by a version that removed it. Try once more without the outer spaces.
        final trimmed = password.trim();
        if (!isWrongCredentials(e) || trimmed.isEmpty || trimmed == password) {
          rethrow;
        }
        await repo.signIn(email, trimmed);
      }
    });
  }

  Future<void> signUp(String email, String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.signUp(email, password.trim());
    });
  }

  Future<void> resetPassword(String email) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.resetPassword(email);
    });
  }

  Future<void> updatePassword(String password) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.updatePassword(password.trim());
    });
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.signOut();
      await forgetHomeWidget();
    });
  }

  Future<void> deleteAccount() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.deleteAccount();
      await forgetHomeWidget();
    });
  }
}
