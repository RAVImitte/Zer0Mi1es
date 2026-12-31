import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

/// A tappable line on a sheet of card stock.
class StockRow extends StatelessWidget {
  const StockRow({
    super.key,
    required this.label,
    this.detail,
    this.icon,
    this.onTap,
    this.color = AppColors.ink,
    this.last = false,
  });

  final String label;
  final String? detail;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(
                  bottom: BorderSide(color: AppColors.stockShade, width: 2)),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 24, color: color),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: text.titleMedium?.copyWith(color: color)),
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(detail!,
                        style: text.labelMedium?.copyWith(
                            color: AppColors.inkSoft,
                            fontWeight: FontWeight.w500)),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              Icon(AppIcons.chevron, size: 20, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}
