import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radii.dart';

enum DeckButtonKind {
  /// The one main action on a screen.
  main,

  /// Second choice on the blue table.
  onTable,

  /// Second choice on white card stock.
  onStock,

  /// Removes something.
  danger,
}

class DeckButton extends StatelessWidget {
  const DeckButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = DeckButtonKind.main,
    this.busy = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final DeckButtonKind kind;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color text, Color? edge) = switch (kind) {
      DeckButtonKind.main => (AppColors.sun, AppColors.ink, null),
      DeckButtonKind.onTable => (
          Colors.transparent,
          AppColors.onTable,
          AppColors.onTable
        ),
      DeckButtonKind.onStock => (
          Colors.transparent,
          AppColors.ink,
          AppColors.ink
        ),
      DeckButtonKind.danger => (AppColors.red, Colors.white, null),
    };
    final enabled = onPressed != null && !busy;
    // A solid muted fill stays readable; fading the whole button would not.
    final off = !enabled && !busy;
    final onDark = kind == DeckButtonKind.onTable;
    final shownFill =
        off && edge == null ? AppColors.stockShade : fill;
    final shownText = off
        ? (onDark ? AppColors.onTableSoft : AppColors.inkSoft)
        : text;

    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: shownFill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: edge == null
              ? BorderSide.none
              : BorderSide(color: shownText, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy) ...[
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: shownText),
                    ),
                    const SizedBox(width: 10),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 22, color: shownText),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: shownText),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet text action with a full-size touch target.
class DeckLink extends StatelessWidget {
  const DeckLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.onStock = false,
    this.light = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool onStock;

  /// White, for use over a dimmed screen.
  final bool light;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: light
              ? Colors.white
              : onStock
                  ? AppColors.ink
                  : AppColors.onTable,
          disabledForegroundColor:
              onStock ? AppColors.inkSoft : AppColors.onTableSoft,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                decoration: TextDecoration.underline,
                decorationThickness: 2,
              ),
        ),
        child: Text(label, textAlign: TextAlign.center),
      );
}
