import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_theme.dart';
import 'deck_button.dart';
import 'table_page.dart';

/// A tall card pulled up from the edge of the table.
///
/// With [pinned], [builder] returns a [SheetForm], which keeps its button on
/// screen while the rest scrolls.
Future<T?> showCardSheet<T>({
  required BuildContext context,
  required String title,
  String? body,
  bool pinned = false,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.stock,
    barrierColor: const Color(0x802B1230),
    constraints: const BoxConstraints(maxWidth: kColumnWidth),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final header = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: text.titleLarge)),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body,
              style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ],
      );
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlay,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: pinned
                ? _SheetHeader(
                    header: header,
                    child: Builder(builder: builder),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: 18),
                        builder(context),
                      ],
                    ),
                  ),
          ),
        ),
      );
    },
  );
}

class _SheetHeader extends InheritedWidget {
  const _SheetHeader({required this.header, required super.child});

  final Widget header;

  @override
  bool updateShouldNotify(_SheetHeader old) => old.header != header;
}

/// What a pinned sheet holds. [footer] never leaves the screen, also above the
/// keyboard. Only what is above it scrolls, and only when it has to.
class SheetForm extends StatelessWidget {
  const SheetForm({
    super.key,
    required this.builder,
    this.footer,
    this.gap = 16,
  });

  /// Gets the height it has, so it can fit itself to the phone.
  final Widget Function(BuildContext context, double room) builder;
  final Widget? footer;

  /// Between the title and what follows.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final header = context
        .dependOnInheritedWidgetOfExactType<_SheetHeader>()
        ?.header;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 22, 20, footer == null ? 20 : 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (header != null) ...[header, SizedBox(height: gap)],
                  builder(context, box.maxHeight),
                ],
              ),
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: footer,
          ),
      ],
    );
  }
}

/// Counts letters only once there are few left.
Widget? quietCounter(
  BuildContext context, {
  required int currentLength,
  required int? maxLength,
  required bool isFocused,
}) => maxLength == null || currentLength < maxLength * 0.8
    ? null
    : Text(
        '$currentLength/$maxLength',
        style: Theme.of(context).textTheme.labelSmall,
      );

Future<bool> confirmOnCard({
  required BuildContext context,
  required String title,
  required String body,
  required String action,
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final result = await showCardSheet<bool>(
    context: context,
    title: title,
    body: body,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeckButton(
          label: action,
          kind: danger ? DeckButtonKind.danger : DeckButtonKind.main,
          onPressed: () => Navigator.pop(context, true),
        ),
        const SizedBox(height: 10),
        DeckButton(
          label: cancel,
          kind: DeckButtonKind.onStock,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    ),
  );
  return result ?? false;
}

void notify(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
