import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/auth_copy.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../data/supabase_auth_repository.dart';
import 'auth_view_model.dart';

/// Where a reset link lands. The router leaves once the password is saved.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _password = TextEditingController();
  bool _hidden = true;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (ref.read(authViewModelProvider).isLoading) return;
    if (_password.text.trim().length < 8) {
      setState(() => _problem = 'Use at least 8 characters');
      return;
    }
    setState(() => _problem = null);
    await ref
        .read(authViewModelProvider.notifier)
        .updatePassword(_password.text);
    if (!mounted) return;
    final error = ref.read(authViewModelProvider).error;
    if (error != null) {
      setState(() => _problem = humanizeAuthError(error));
    } else {
      ref.read(passwordRecoveryProvider.notifier).complete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final busy = ref.watch(authViewModelProvider).isLoading;
    return TablePage(
      title: 'Choose a new password',
      footer: DeckLink(
        label: 'Keep my old password',
        onPressed: busy
            ? null
            : () => ref.read(passwordRecoveryProvider.notifier).complete(),
      ),
      child: PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('You’ll use this to sign in from now on.',
                style: text.bodyLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              autofocus: true,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'New password',
                helperText: 'At least 8 characters',
                errorText: _problem,
                errorMaxLines: 3,
                suffixIcon: TableIconButton(
                  icon: _hidden ? AppIcons.eye : AppIcons.eyeSlash,
                  label: _hidden ? 'Show password' : 'Hide password',
                  color: AppColors.inkSoft,
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ),
            const SizedBox(height: 16),
            DeckButton(
              label: 'Save password',
              busy: busy,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
