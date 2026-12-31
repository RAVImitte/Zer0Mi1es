import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import 'auth_view_model.dart';
import 'profile_setup_view_model.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    ref.read(profileSetupViewModelProvider.notifier).setupProfile(name);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = ref.watch(profileSetupViewModelProvider);
    return TablePage(
      title: 'What should they call you?',
      footer: DeckLink(
        label: 'Sign out',
        onPressed: state.isLoading
            ? null
            : () => ref.read(authViewModelProvider.notifier).signOut(),
      ),
      child: PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('What does your partner call you?',
                style: text.headlineMedium),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Your name',
                errorText: state.hasError && !state.isLoading
                    ? 'Not saved. Check your connection and try again.'
                    : null,
              ),
            ),
            const SizedBox(height: 6),
            Text('You can change this in Settings.',
                style: text.bodyMedium?.copyWith(color: AppColors.inkSoft)),
            const SizedBox(height: 16),
            DeckButton(
              label: 'Save name',
              busy: state.isLoading,
              onPressed: _name.text.trim().isEmpty ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
