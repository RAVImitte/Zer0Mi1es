import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/clock_text.dart';
import '../../core/utils/names.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/table_page.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../dates/dates_screen.dart' show dateIcon;
import '../dates/special_date_repository.dart';
import '../pet/pet.dart';
import '../pet/pet_painter.dart';
import '../pet/pet_repository.dart';
import '../promises/data/promise_repository.dart';
import '../stickers/sticker.dart';
import '../visit/presentation/countdown_card.dart';
import 'memory_stack.dart';

/// What the two of them look forward to, and what they keep.
class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final held = ref
        .watch(promisesProvider)
        .value
        ?.where((p) => !p.fromMe && !p.used)
        .length;
    final stickers = ref.watch(stickersProvider) ?? const <Sticker>[];
    final earned = {for (final s in stickers) if (s.earned) s.id};
    final seen = ref.watch(stickersSeenProvider);
    final fresh = seen == null ? 0 : earned.difference(seen).length;
    void go(String route) => context.push(route);
    final home = ref.watch(petProvider).value;
    final pet = home?.pet;
    final dates = ref.watch(specialDatesProvider);
    final now = ref.watch(nowProvider);
    final next = ref.watch(nextDateProvider);
    final near = next?.daysLeft(now);
    final keeps = [
      if (home?.ready ?? true)
        _Keep(
          label: pet?.name ?? 'Your pet',
          detail: pet == null
              ? 'Pick one'
              : switch (pet.mood) {
                  PetMood.lonely => 'Misses you',
                  PetMood.hungry => pet.kind == PetKind.tree
                      ? 'Thirsty'
                      : 'Hungry',
                  _ => pet.stageText,
                },
          color: pet == null || !pet.fed ? AppColors.sun : AppColors.mint,
          onTap: () => go(AppRoutes.pet),
          mark: SizedBox(
            width: 36,
            height: 40,
            child: CustomPaint(
              painter: PetPainter(
                kind: pet?.kind ?? PetKind.dog,
                stage: pet?.stage ?? 2,
                mood: pet?.mood ?? PetMood.content,
                shadow: false,
                fill: true,
              ),
            ),
          ),
        ),
      if (!dates.hasValue || dates.value != null)
        _Keep(
          label: 'Dates',
          detail: next == null
              ? 'Add birthdays'
              : near == 0
              ? 'Today!'
              : '${dayText(next.next(now), now: now)}, '
                    '${near == 1 ? 'tomorrow' : '$near days'}',
          icon: next == null ? AppIcons.dates : dateIcon(next.kind),
          color: near != null && near <= 14 ? AppColors.sun : AppColors.blush,
          onTap: () => go(AppRoutes.dates),
        ),
      _Keep(
        label: 'Promises',
        detail: held == null || held == 0 ? 'Give one' : '$held to use',
        icon: AppIcons.promise,
        color: AppColors.dawn,
        onTap: () => go(AppRoutes.promises),
      ),
      _Keep(
        label: 'Stickers',
        detail: fresh > 0
            ? '$fresh new'
            : '${earned.length} of ${stickers.length}',
        icon: AppIcons.sticker,
        color: fresh > 0 ? AppColors.sun : AppColors.morning,
        onTap: () => go(AppRoutes.stickers),
      ),
    ];
    return TablePage(
      title: 'You and $partner',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CountdownCard(onTap: () => go(AppRoutes.visit)),
          const SizedBox(height: 14),
          for (var i = 0; i < keeps.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: keeps[i]),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < keeps.length
                      ? keeps[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          MemoryStack(partner: partner),
        ],
      ),
    );
  }
}

class _Keep extends StatelessWidget {
  const _Keep({
    required this.label,
    required this.detail,
    required this.color,
    required this.onTap,
    this.icon,
    this.mark,
  });

  final String label;
  final String detail;
  final IconData? icon;

  /// A drawing, where an icon would say too little.
  final Widget? mark;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget line(String words, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(words, maxLines: 1, style: style),
    );
    return Semantics(
        button: true,
        label: '$label, $detail',
        excludeSemantics: true,
        onTap: onTap,
      child: PlayCard(
        radius: AppRadii.handCard,
        color: color,
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: 36,
              height: 40,
              child: mark ?? Icon(icon, size: 30, color: AppColors.ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  line(label, text.labelLarge),
                  line(detail, text.labelMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
