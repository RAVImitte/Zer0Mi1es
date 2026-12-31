import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../people/data/people.dart';
import '../data/promise_repository.dart';

class PromisesScreen extends ConsumerWidget {
  const PromisesScreen({super.key});

  Future<void> _use(BuildContext context, WidgetRef ref, Promise promise,
      String partner) async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Use this promise now?',
      body: '“${promise.text}” is used up after this.',
      action: 'Use it',
      cancel: 'Keep holding it',
    );
    if (!ok || !context.mounted) return;
    HapticFeedback.mediumImpact();
    await _do(context, ref,
        () => ref.read(promiseRepositoryProvider).use(promise.id),
        failed: 'Not used. Check your connection and try again.');
  }

  Future<void> _takeBack(
      BuildContext context, WidgetRef ref, Promise promise) async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Take this promise back?',
      body: '“${promise.text}” disappears for both of you.',
      action: 'Take it back',
      cancel: 'Leave it',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await _do(context, ref,
        () => ref.read(promiseRepositoryProvider).takeBack(promise.id),
        failed: 'Not taken back. Check your connection and try again.');
  }

  Future<void> _do(BuildContext context, WidgetRef ref,
      Future<void> Function() run,
      {required String failed}) async {
    try {
      await run();
    } catch (e) {
      debugPrint('promise change failed: $e');
      if (context.mounted) notify(context, failed);
    }
    if (context.mounted) ref.invalidate(promisesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final they = ref.watch(partnerPronounsProvider);
    final promises = ref.watch(promisesProvider);
    final all = promises.value;
    if (all == null) {
      return TablePage(
        title: 'Promises',
        child: promises.hasError
            ? TableMessage.failed(
                title: 'Promises didn’t load',
                onRetry: () => ref.invalidate(promisesProvider),
              )
            : const TableLoading(label: 'Loading promises'),
      );
    }
    final held = all.where((p) => !p.fromMe && !p.used).toList();
    final given = all.where((p) => p.fromMe && !p.used).toList();
    final used = all.where((p) => p.used).toList();
    return TablePage(
      title: 'Promises',
      footer: DeckButton(
        label: 'Make a promise to $partner',
        onPressed: () => showCardSheet<void>(
          context: context,
          title: 'I promise you',
          body: '$partner keeps this until ${they.subject} use${they.verb} it.',
          builder: (context) => _PromiseForm(partner: partner),
        ),
      ),
      child: all.isEmpty
          ? TableMessage(
              title: 'One breakfast in bed',
              body: 'Write down something you’ll do when you’re together. '
                  '${they.subjectFirst} hold${they.verb} it until '
                  '${they.subject} want${they.verb} it.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (held.isNotEmpty) ...[
                  _heading(context, 'You’re holding'),
                  for (final p in held)
                    _PromiseCard(
                      promise: p,
                      action: 'Use it',
                      onAction: () => _use(context, ref, p, partner),
                    ),
                  const SizedBox(height: 18),
                ],
                if (given.isNotEmpty) ...[
                  _heading(context, '$partner is holding'),
                  for (final p in given)
                    _PromiseCard(
                      promise: p,
                      action: 'Take it back',
                      onAction: () => _takeBack(context, ref, p),
                    ),
                  const SizedBox(height: 18),
                ],
                if (used.isNotEmpty) ...[
                  _heading(context, 'Used'),
                  for (final p in used)
                    _PromiseCard(
                      promise: p,
                      usedText:
                          '${p.fromMe ? partner : 'You'} used it on ${dayText(p.usedAt!.toLocal())}',
                    ),
                ],
              ],
            ),
    );
  }

  Widget _heading(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(label,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: AppColors.onTable)),
      );
}

class _PromiseCard extends StatelessWidget {
  const _PromiseCard({
    required this.promise,
    this.action,
    this.onAction,
    this.usedText,
  });

  final Promise promise;
  final String? action;
  final VoidCallback? onAction;
  final String? usedText;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PlayCard(
        color: usedText == null ? AppColors.stock : AppColors.stockShade,
        padding: const EdgeInsets.fromLTRB(18, 16, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(promise.text,
                  style: text.titleLarge?.copyWith(height: 1.2)),
            ),
            if (usedText != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 6),
                child: Text(usedText!, style: text.labelMedium),
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: DeckLink(
                    label: action!, onStock: true, onPressed: onAction),
              ),
          ],
        ),
      ),
    );
  }
}

class _PromiseForm extends ConsumerStatefulWidget {
  const _PromiseForm({required this.partner});

  final String partner;

  @override
  ConsumerState<_PromiseForm> createState() => _PromiseFormState();
}

class _PromiseFormState extends ConsumerState<_PromiseForm> {
  final _text = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _give() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(promiseRepositoryProvider).give(id, _text.text.trim());
      ref.invalidate(promisesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('promise failed: $e');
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
            controller: _text,
            autofocus: true,
            minLines: 1,
            maxLines: 3,
            maxLength: kPromiseMaxChars,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Your promise',
              hintText: 'One breakfast in bed',
              errorText: _failed
                  ? 'Not given. Check your connection and try again.'
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          DeckButton(
            label: 'Give it to ${widget.partner}',
            busy: _busy,
            onPressed: _text.text.trim().isEmpty ? null : _give,
          ),
        ],
      );
}
