import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/table_page.dart';
import '../deck/data/deck_repository.dart';
import 'sticker.dart';

/// What the two of them have collected, and what comes next.
class StickersScreen extends ConsumerStatefulWidget {
  const StickersScreen({super.key});

  @override
  ConsumerState<StickersScreen> createState() => _StickersScreenState();
}

class _StickersScreenState extends ConsumerState<StickersScreen> {
  /// New when this page was opened. They stay marked until you leave.
  Set<String>? _fresh;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final stickers = ref.watch(stickersProvider);
    final seen = ref.watch(stickersSeenProvider);
    if (stickers == null) {
      return TablePage(
        title: 'Your stickers',
        child: ref.watch(deckProvider).hasError
            ? TableMessage.failed(
                title: 'Your stickers didn’t load',
                onRetry: () => ref.invalidate(deckProvider),
              )
            : const TableLoading(label: 'Loading your stickers'),
      );
    }
    final earned = {for (final s in stickers.where((s) => s.earned)) s.id};
    if (_fresh == null && seen != null) {
      _fresh = earned.difference(seen);
      if (_fresh!.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => ref.read(stickersSeenProvider.notifier).saw(earned),
        );
      }
    }
    return TablePage(
      title: 'Your stickers',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            earned.isEmpty
                ? 'You earn these together. Missing a day never takes one '
                      'away.'
                : '${earned.length} of ${stickers.length} so far. Missing a '
                      'day never takes one away.',
            style: text.bodyLarge?.copyWith(color: AppColors.onTableSoft),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) {
              final across = box.maxWidth > 440 ? 3 : 2;
              final width = (box.maxWidth - 16 * (across - 1)) / across;
              return Wrap(
                spacing: 16,
                runSpacing: 24,
                children: [
                  for (final (i, sticker) in stickers.indexed)
                    SizedBox(
                      width: width,
                      child: _StickerTile(
                        sticker: sticker,
                        fresh: _fresh?.contains(sticker.id) ?? false,
                        angle: i.isEven ? -0.06 : 0.05,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.sticker,
    required this.fresh,
    required this.angle,
  });

  final Sticker sticker;
  final bool fresh;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final earned = sticker.earned;
    final art = Transform.rotate(
      angle: earned ? angle : 0,
      child: CustomPaint(
        painter: _StickerPainter(earned ? sticker.color : null),
        child: SizedBox.square(
          dimension: 112,
          child: Icon(
            sticker.icon,
            size: 46,
            color: earned ? AppColors.ink : AppColors.onTableSoft,
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Column(
        children: [
          if (fresh && !AppMotion.reduced(context))
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 2.1, end: 1),
              duration: const Duration(milliseconds: 620),
              curve: Curves.bounceOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: art,
            )
          else
            art,
          const SizedBox(height: 8),
          if (fresh)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.sun,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('New', style: text.labelSmall),
            ),
          Text(
            sticker.title,
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(color: AppColors.onTable),
          ),
          const SizedBox(height: 2),
          Text(
            earned || sticker.goal == 1
                ? sticker.how
                : '${sticker.how}. ${sticker.count} so far.',
            textAlign: TextAlign.center,
            style: text.labelMedium?.copyWith(
              color: AppColors.onTableSoft,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// A scalloped sticker with a white edge. Without a colour: its empty place.
class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.color);

  final Color? color;

  Path _scallop(Offset c, double r) {
    final path = Path();
    const bumps = 11;
    for (var i = 0; i <= 120; i++) {
      final a = i / 120 * 2 * math.pi;
      final at = c + Offset.fromDirection(a, r * (1 + 0.055 * math.cos(a * bumps)));
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = _scallop(c, size.width * 0.45);
    final fill = color;
    if (fill == null) {
      final dash = Paint()
        ..color = AppColors.onTableSoft
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.5;
      for (final metric in outer.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 14) {
          canvas.drawPath(metric.extractPath(at, at + 7), dash);
        }
      }
      return;
    }
    canvas
      ..drawPath(
        outer.shift(const Offset(0, 4)),
        Paint()
          ..color = AppColors.shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawPath(outer, Paint()..color = Colors.white)
      ..drawPath(_scallop(c, size.width * 0.385), Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.color != color;
}
