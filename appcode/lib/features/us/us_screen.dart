import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/utils/names.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/stock_row.dart';
import '../../core/widgets/table_page.dart';
import '../canvas/presentation/card_back.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../deck/data/deck_repository.dart';
import '../promises/data/promise_repository.dart';
import '../visit/data/visit_repository.dart';

/// Everything the two of them keep.
class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final days = ref.watch(deckProvider).value?.length;
    final held = ref
        .watch(promisesProvider)
        .value
        ?.where((p) => !p.fromMe && !p.used)
        .length;
    void go(String route) => context.push(route);
    return TablePage(
      title: 'You and $partner',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: 'Your days',
            excludeSemantics: true,
            onTap: () => go(AppRoutes.deck),
            child: GestureDetector(
              onTap: () => go(AppRoutes.deck),
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  SizedBox(
                    width: 138,
                    height: 138 / kCardAspect + 14,
                    child: Stack(
                      children: [
                        for (final (i, angle)
                            in const [0.1, 0.03, -0.05].indexed)
                          Positioned.fill(
                            left: 4,
                            right: 12,
                            top: 4,
                            bottom: 10,
                            child: Transform.rotate(
                              angle: angle,
                              child: i == 2
                                  ? const CardBack()
                                  : const CardBackFace(),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your days',
                            style: text.displaySmall
                                ?.copyWith(color: AppColors.onTable)),
                        const SizedBox(height: 6),
                        Text(
                          switch (days) {
                            null => 'Every day you both answered',
                            0 => 'Your first one comes when you both answer '
                                'a question',
                            1 => '1 day kept',
                            final n => '$n days kept',
                          },
                          style: text.bodyLarge
                              ?.copyWith(color: AppColors.onTableSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          PlayCard(
            radius: AppRadii.card,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                StockRow(
                  label: 'Next visit',
                  detail: ref.watch(visitTextProvider) ?? 'No date yet',
                  onTap: () => go(AppRoutes.visit),
                ),
                StockRow(
                  label: 'Promises',
                  detail: switch (held) {
                    null || 0 => 'Give one to $partner',
                    1 => 'You’re holding 1',
                    final n => 'You’re holding $n',
                  },
                  onTap: () => go(AppRoutes.promises),
                ),
                StockRow(
                  label: 'Your drawing',
                  detail: 'Draw together, live',
                  onTap: () => go(AppRoutes.canvas),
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
