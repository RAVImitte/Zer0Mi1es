import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../data/canvas_repository.dart';
import 'card_back.dart';

final sketchbookProvider = FutureProvider.autoDispose<List<KeptPage>>((
  ref,
) async {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return const [];
  return ref.watch(canvasRepositoryProvider).pages(id);
});

/// Every page the two of them finished.
class SketchbookScreen extends ConsumerWidget {
  const SketchbookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(sketchbookProvider);
    final found = pages.value;
    if (found == null || found.isEmpty) {
      return TablePage(
        title: 'Your sketchbook',
        child: pages.hasError
            ? TableMessage.failed(
                title: 'Your sketchbook didn’t open',
                onRetry: () => ref.invalidate(sketchbookProvider),
              )
            : found == null
            ? const TableLoading(label: 'Opening your sketchbook')
            : const TableMessage(
                title: 'No pages yet',
                body: 'Finish a drawing, then keep it. It stays here for both '
                    'of you.',
              ),
      );
    }
    return TablePage(
      title: 'Your sketchbook',
      scroll: false,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisSpacing: 20,
          crossAxisSpacing: 18,
          childAspectRatio: 0.58,
        ),
        itemCount: found.length,
        itemBuilder: (context, i) {
          final page = found[i];
          final day = dayText(page.keptAt);
          return Semantics(
            button: true,
            label: 'Page from $day',
            excludeSemantics: true,
            child: Transform.rotate(
              angle: i.isEven ? -0.025 : 0.025,
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _OnePage(page: page, day: day),
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(child: _Picture(page: page, small: true)),
                    const SizedBox(height: 6),
                    Text(
                      day,
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: AppColors.onTable),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.page, this.small = false});

  final KeptPage page;
  final bool small;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: kCardAspect,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.stock,
        borderRadius: BorderRadius.circular(AppRadii.handCard),
        border: Border.all(color: AppColors.stock, width: 5),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        page.url,
        fit: BoxFit.cover,
        cacheWidth: small ? 480 : null,
        errorBuilder: (_, _, _) =>
            Center(child: Icon(AppIcons.image, color: AppColors.inkSoft)),
      ),
    ),
  );
}

class _OnePage extends StatelessWidget {
  const _OnePage({required this.page, required this.day});

  final KeptPage page;
  final String day;

  @override
  Widget build(BuildContext context) => TablePage(
    title: day,
    scroll: false,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: InteractiveViewer(
        maxScale: 4,
        child: Center(child: _Picture(page: page)),
      ),
    ),
  );
}
