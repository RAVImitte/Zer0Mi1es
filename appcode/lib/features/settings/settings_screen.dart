import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/card_sheet.dart';
import '../../core/widgets/deck_button.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/stock_row.dart';
import '../../core/widgets/table_page.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../auth/presentation/auth_view_model.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/presentation/home_screen.dart';
import '../home_widget/widget_snapshot.dart';
import '../people/data/people.dart';
import '../voice_drop/presentation/voice_screen.dart' show openPhoneSettings;

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Sign out?',
      body: 'This phone stops getting your notifications. Everything stays '
          'saved for when you sign back in.',
      action: 'Sign out',
      cancel: 'Stay signed in',
    );
    if (!ok) return;
    HapticFeedback.lightImpact();
    await ref.read(authViewModelProvider.notifier).signOut();
  }

  Future<void> _addWidget(BuildContext context) async {
    if (await HomeWidget.isRequestPinWidgetSupported() ?? false) {
      await HomeWidget.requestPinWidget(qualifiedAndroidName: kWidgetProvider);
    } else if (context.mounted) {
      notify(
          context,
          'Hold an empty spot on your home screen, tap Widgets, then find '
          'Zero Miles.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paired = ref.watch(activeCoupleIdProvider).value != null;
    final partner = ref.watch(partnerNameProvider).value;
    final people = ref.watch(peopleProvider).value;
    final me = people?.me?.name;
    final hours = paired && (people?.keepsHours ?? false);
    final account = ref.watch(authViewModelProvider);
    ref.listen(authViewModelProvider, (before, next) {
      if (next.hasError && !next.isLoading) {
        notify(context, 'That didn’t work. Check your connection and try again.');
      }
    });
    return TablePage(
      title: 'Settings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                StockRow(
                  icon: AppIcons.person,
                  label: 'Your name',
                  detail: me,
                  onTap: () => showCardSheet<void>(
                    context: context,
                    title: 'Your name',
                    builder: (_) => _NameForm(name: me ?? ''),
                  ),
                ),
                StockRow(
                  icon: AppIcons.palette,
                  label: 'Your figure',
                  detail: 'Hair, hats, accessories and what you hold',
                  onTap: () => context.push(AppRoutes.figure),
                ),
                StockRow(
                  icon: AppIcons.love,
                  label: 'Your partner',
                  detail: paired ? (partner ?? 'Paired') : 'Not paired yet',
                  onTap: () => context.push(AppRoutes.couple),
                  last: !hours,
                ),
                if (hours)
                  StockRow(
                    icon: AppIcons.clock,
                    label: 'Your hours',
                    detail: 'When you’re awake or busy',
                    onTap: () => context.push(AppRoutes.hours),
                    last: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PlayCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                StockRow(
                  icon: AppIcons.bell,
                  label: 'Notifications',
                  detail: 'Opens your phone’s settings',
                  onTap: () async {
                    final opened = await openPhoneSettings();
                    if (!opened && context.mounted) {
                      notify(context,
                          'Open your phone’s settings, then find Zero Miles.');
                    }
                  },
                ),
                if (Platform.isAndroid)
                  StockRow(
                    icon: AppIcons.widget,
                    label: 'Home screen widget',
                    detail: 'See your partner and send a kiss without '
                        'opening the app',
                    onTap: () => _addWidget(context),
                  ),
                StockRow(
                  icon: AppIcons.help,
                  label: 'How Zero Miles works',
                  onTap: () {
                    ref.read(guideRequestedProvider.notifier).set(true);
                    context.go(AppRoutes.home);
                  },
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PlayCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                StockRow(
                  icon: AppIcons.logout,
                  label: 'Sign out',
                  onTap:
                      account.isLoading ? null : () => _signOut(context, ref),
                ),
                StockRow(
                  icon: AppIcons.trash,
                  label: 'Delete account',
                  color: AppColors.red,
                  onTap: account.isLoading
                      ? null
                      : () => showCardSheet<void>(
                            context: context,
                            title: 'Delete your account?',
                            body: 'This deletes your account, your pairing and '
                                'everything you both shared. It can’t be '
                                'undone.',
                            builder: (_) => const _DeleteForm(),
                          ),
                  last: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NameForm extends ConsumerStatefulWidget {
  const _NameForm({required this.name});

  final String name;

  @override
  ConsumerState<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends ConsumerState<_NameForm> {
  late final _name = TextEditingController(text: widget.name);
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .updateDisplayName(_name.text.trim());
      ref.invalidate(peopleProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('name failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Name your partner sees',
              errorText: _failed
                  ? 'Not saved. Check your connection and try again.'
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          DeckButton(
            label: 'Save name',
            busy: _busy,
            onPressed: _name.text.trim().isEmpty ? null : _save,
          ),
        ],
      );
}

class _DeleteForm extends ConsumerStatefulWidget {
  const _DeleteForm();

  @override
  ConsumerState<_DeleteForm> createState() => _DeleteFormState();
}

class _DeleteFormState extends ConsumerState<_DeleteForm> {
  final _word = TextEditingController();

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(authViewModelProvider).isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _word,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() {}),
          decoration:
              const InputDecoration(labelText: 'Type DELETE to confirm'),
        ),
        const SizedBox(height: 14),
        DeckButton(
          label: 'Delete everything',
          kind: DeckButtonKind.danger,
          busy: busy,
          onPressed: _word.text.trim().toUpperCase() != 'DELETE'
              ? null
              : () async {
                  final sheet = Navigator.of(context);
                  await ref
                      .read(authViewModelProvider.notifier)
                      .deleteAccount();
                  if (mounted) sheet.pop();
                },
        ),
        const SizedBox(height: 10),
        DeckButton(
          label: 'Keep my account',
          kind: DeckButtonKind.onStock,
          onPressed: busy ? null : () => Navigator.pop(context),
        ),
      ],
    );
  }
}
