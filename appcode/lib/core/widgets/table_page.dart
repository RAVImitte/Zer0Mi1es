import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../time/clock_provider.dart';
import '../utils/partner_scene.dart';
import 'app_offline_banner.dart';
import 'deck_button.dart';

/// Widest a phone-shaped column gets on tablets and unfolded screens.
const kColumnWidth = 520.0;

/// The soft background every screen sits on.
class TableSurface extends ConsumerWidget {
  const TableSurface({
    super.key,
    required this.child,
    this.resize = true,
    this.roomy = false,
  });

  final Widget child;
  final bool resize;

  /// Fills a tablet instead of staying a phone-wide column. See [RoomyScale].
  final bool roomy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlay,
      child: Scaffold(
        resizeToAvoidBottomInset: resize,
        backgroundColor: tableFor(ref.watch(mySceneProvider)),
        body: DefaultTextStyle.merge(
          style: const TextStyle(color: AppColors.onTable),
          child: roomy
              ? RoomyScale(child: child)
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: kColumnWidth),
                    child: child,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Fills the screen, and on a tablet draws everything in it larger by the same
/// amount. Phones are left exactly as they are.
class RoomyScale extends StatelessWidget {
  const RoomyScale({super.key, required this.child});

  final Widget child;

  static double of(Size size) =>
      math.min(size.width / 600, size.height / 820).clamp(1.0, 1.45);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final media = MediaQuery.of(context);
          final scale = of(box.biggest);
          final size = box.biggest / scale;
          return SizedBox.fromSize(
            size: box.biggest,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox.fromSize(
                size: size,
                child: MediaQuery(
                  data: media.copyWith(
                    size: size,
                    devicePixelRatio: media.devicePixelRatio * scale,
                    padding: media.padding / scale,
                    viewPadding: media.viewPadding / scale,
                    viewInsets: media.viewInsets / scale,
                  ),
                  child: child,
                ),
              ),
            ),
          );
        },
      );
}

class TablePage extends StatelessWidget {
  const TablePage({
    super.key,
    required this.title,
    required this.child,
    this.footer,
    this.actions = const [],
    this.scroll = true,
  });

  final String title;
  final Widget child;

  /// Stays above the keyboard and the system bar.
  final Widget? footer;
  final List<Widget> actions;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    const side = EdgeInsets.symmetric(horizontal: 20);
    return TableSurface(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(canPop ? 6 : 20, 6, 8, 6),
              child: Row(
                children: [
                  if (canPop)
                    TableIconButton(
                      icon: AppIcons.back,
                      label: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: AppColors.onTable),
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            const Padding(padding: side, child: AppOfflineBanner()),
            Expanded(
              child: scroll
                  ? SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      child: child,
                    )
                  : child,
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

class TableIconButton extends StatelessWidget {
  const TableIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.onTable,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        color: color,
        disabledColor: color.withValues(alpha: 0.45),
        icon: Icon(icon, size: 25),
      );
}

/// One message in the middle of the table, with the next thing to do.
class TableMessage extends StatelessWidget {
  const TableMessage({
    super.key,
    required this.title,
    this.body,
    this.action,
    this.onAction,
  });

  /// Failed to load, with a way to try again.
  const TableMessage.failed({
    super.key,
    required this.title,
    required VoidCallback onRetry,
  })  : body = 'Check your connection, then try again.',
        action = 'Try again',
        onAction = onRetry;

  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(color: AppColors.onTable)),
            if (body != null) ...[
              const SizedBox(height: 10),
              Text(body!,
                  textAlign: TextAlign.center,
                  style:
                      text.bodyLarge?.copyWith(color: AppColors.onTableSoft)),
            ],
            if (action != null) ...[
              const SizedBox(height: 22),
              DeckButton(
                label: action!,
                onPressed: onAction,
                kind: DeckButtonKind.onTable,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class TableLoading extends StatelessWidget {
  const TableLoading({super.key, this.label = 'Loading'});

  final String label;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: CircularProgressIndicator(semanticsLabel: label),
        ),
      );
}
