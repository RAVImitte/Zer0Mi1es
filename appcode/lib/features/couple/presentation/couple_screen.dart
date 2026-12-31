import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../data/supabase_couple_repository.dart';
import 'couple_view_model.dart';

const kPairCodeLength = 6;

String pairingProblem(String raw) {
  final text = raw.toLowerCase();
  if (text.contains('already in a couple')) {
    return 'One of you is already paired with someone.';
  }
  if (text.contains('expired')) {
    return 'That code has expired. Ask for a new one.';
  }
  if (text.contains('already been used')) {
    return 'That code has been used. Ask for a new one.';
  }
  if (text.contains('yourself')) {
    return 'That’s your own code. Your partner enters it on their phone.';
  }
  if (text.contains('invalid token')) {
    return 'No match. Check the six characters.';
  }
  return 'Couldn’t pair. Check your connection and try again.';
}

class CoupleScreen extends ConsumerStatefulWidget {
  const CoupleScreen({super.key});

  @override
  ConsumerState<CoupleScreen> createState() => _CoupleScreenState();
}

class _CoupleScreenState extends ConsumerState<CoupleScreen> {
  final _code = TextEditingController();

  /// The error belongs to whichever button was pressed last.
  bool _joining = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _join() {
    if (_code.text.length != kPairCodeLength) return;
    _joining = true;
    FocusScope.of(context).unfocus();
    ref.read(coupleViewModelProvider.notifier).joinCouple(_code.text);
  }

  void _create() {
    _joining = false;
    ref.read(coupleViewModelProvider.notifier).createCouple();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = ref.watch(coupleViewModelProvider);
    final paired = ref.watch(activeCoupleIdProvider).value != null;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    ref.listen(activeCoupleIdProvider.select((v) => v.value), (before, now) {
      if (before != null || now == null) return;
      HapticFeedback.heavyImpact();
      ref.invalidate(partnerNameProvider);
      ref.invalidate(myRoleProvider);
      context.go(AppRoutes.home);
    });

    if (paired) {
      return TablePage(
        title: 'Your partner',
        child: PlayCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('You’re paired with $partner', style: text.headlineMedium),
              const SizedBox(height: 8),
              Text('This is only for the two of you. Nobody else can join.',
                  style: text.bodyLarge),
            ],
          ),
        ),
      );
    }

    final error =
        state.errorMessage == null ? null : pairingProblem(state.errorMessage!);
    final token = state.generatedToken;
    return TablePage(
      title: 'Pair with your partner',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayCard(
            angle: -0.012,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(token == null ? 'Your half' : 'Your code',
                    style: text.headlineMedium),
                const SizedBox(height: 6),
                if (token == null) ...[
                  Text('Make a code and send it to your partner.',
                      style:
                          text.bodyLarge?.copyWith(color: AppColors.inkSoft)),
                  const SizedBox(height: 16),
                  if (error != null && !_joining) ...[
                    Text(error,
                        style:
                            text.labelMedium?.copyWith(color: AppColors.red)),
                    const SizedBox(height: 10),
                  ],
                  DeckButton(
                    label: 'Make a code',
                    busy: state.isLoading && !_joining,
                    onPressed: state.isLoading ? null : _create,
                  ),
                ] else ...[
                  Semantics(
                    label: token.split('').join(' '),
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        token,
                        style: text.displaySmall?.copyWith(
                          fontSize: 60,
                          letterSpacing: 5,
                          color: AppColors.red,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your partner enters this on their phone. Zero Miles opens '
                    'as soon as they do.',
                    style: text.bodyLarge?.copyWith(color: AppColors.inkSoft),
                  ),
                  const SizedBox(height: 16),
                  DeckButton(
                    label: 'Share code',
                    icon: AppIcons.share,
                    onPressed: () => Share.share(
                        'Join me on Zero Miles. Our pairing code is $token.'),
                  ),
                  const SizedBox(height: 10),
                  DeckButton(
                    label: 'Copy code',
                    icon: AppIcons.copy,
                    kind: DeckButtonKind.onStock,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: token));
                      if (context.mounted) notify(context, 'Code copied.');
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          PlayCard(
            angle: 0.01,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Their half', style: text.headlineMedium),
                const SizedBox(height: 6),
                Text('Got a code from them? Enter it here.',
                    style: text.bodyLarge?.copyWith(color: AppColors.inkSoft)),
                const SizedBox(height: 14),
                TextField(
                  controller: _code,
                  textAlign: TextAlign.center,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [PairCodeFormatter()],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _join(),
                  style: text.displaySmall
                      ?.copyWith(fontSize: 34, letterSpacing: 6),
                  decoration: InputDecoration(
                    labelText: 'Six-character code',
                    errorText: _joining ? error : null,
                  ),
                ),
                const SizedBox(height: 14),
                DeckButton(
                  label: 'Join the halves',
                  busy: state.isLoading && _joining,
                  onPressed:
                      _code.text.length == kPairCodeLength && !state.isLoading
                          ? _join
                          : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Uppercase letters and digits only, so a pasted "ab3 9kq" still works.
class PairCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var clean =
        newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (clean.length > kPairCodeLength) {
      clean = clean.substring(0, kPairCodeLength);
    }
    return TextEditingValue(
      text: clean,
      selection: TextSelection.collapsed(offset: clean.length),
    );
  }
}
