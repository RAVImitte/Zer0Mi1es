import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/card_sheet.dart';
import '../../../../core/widgets/deck_button.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/domain/looks.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../../../home/presentation/home_sheets.dart';
import '../../../outfit/data/supabase_outfit_repository.dart';
import '../../../outfit/presentation/providers/outfit_providers.dart';
import '../../../people/data/people.dart';
import '../providers/ritual_providers.dart';

const _tops = <String, Color>{
  'White': Color(0xFFF7F4F0),
  'Black': Color(0xFF222222),
  'Grey': Color(0xFFA6A8AD),
  'Navy': Color(0xFF2A3F5F),
  'Light blue': Color(0xFF8FB5D4),
  'Pink': Color(0xFFEFA3B8),
  'Red': Color(0xFFCF3341),
  'Yellow': Color(0xFFF5C842),
  'Green': Color(0xFF3E8E5A),
  'Olive': Color(0xFF6A704C),
  'Lilac': Color(0xFFBCA7E8),
  'Cream': Color(0xFFE8D9C4),
  'Burgundy': Color(0xFF7A3542),
  'Brown': Color(0xFF6B4A36),
};

const _bottoms = <String, Color>{
  'Denim': Color(0xFF3C5680),
  'Light denim': Color(0xFF8FB5D4),
  'Black': Color(0xFF222222),
  'Dark grey': Color(0xFF4A4E56),
  'Grey': Color(0xFFA6A8AD),
  'White': Color(0xFFF7F4F0),
  'Khaki': Color(0xFFC4A574),
  'Cream': Color(0xFFE8D9C4),
  'Olive': Color(0xFF6A704C),
  'Navy': Color(0xFF2A3F5F),
  'Pink': Color(0xFFEFA3B8),
  'Brown': Color(0xFF6B4A36),
};

Future<void> showOutfitSheet(BuildContext context) => showCardSheet<void>(
  context: context,
  title: 'What are you wearing?',
  pinned: true,
  builder: (context) => const _OutfitForm(),
);

class _OutfitForm extends ConsumerStatefulWidget {
  const _OutfitForm();

  @override
  ConsumerState<_OutfitForm> createState() => _OutfitFormState();
}

class _OutfitFormState extends ConsumerState<_OutfitForm> {
  late Clothes _worn;

  /// What they had on when this opened.
  late final Clothes _before;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _worn =
        ref.read(myClothesProvider) ??
        Clothes.defaultFor(null, ref.read(myFigureProvider).gender);
    _before = _worn;
  }

  Future<void> _save() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(outfitRepositoryProvider).saveOutfit(id, _worn);
      ref.invalidate(myOutfitProvider(id));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('outfit failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final figure = ref.watch(myFigureProvider);
    void wear({
      TopKind? topKind,
      BottomKind? bottomKind,
      Color? top,
      Color? bottom,
    }) => setState(
      () => _worn = Clothes(
        top ?? _worn.top,
        bottom ?? _worn.bottom,
        topKind: topKind ?? _worn.topKind,
        bottomKind: bottomKind ?? _worn.bottomKind,
      ),
    );
    final grown = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final cardHeight = 60 + 26 * grown;
    Widget kinds<T>(
      Map<T, String> names,
      T selected,
      Rect crop,
      Clothes Function(T kind) worn,
      ValueChanged<T> onPick,
    ) => SizedBox(
      height: cardHeight,
      child: _FromSelected(
        index: names.keys.toList().indexOf(selected),
        extent: 88,
        children: [
          for (final MapEntry(key: kind, value: name) in names.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 80,
                child: ChoiceCard(
                  label: name,
                  selected: kind == selected,
                  onTap: () => onPick(kind),
                  child: CustomPaint(
                    size: const Size(66, 44),
                    painter: FigurePainter(
                      figure: figure.copyWith(
                        held: HeldThing.nothing,
                        extras: const {},
                      ),
                      clothes: worn(kind),
                      crop: crop,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    Widget heading(String label, String now) => Row(
      children: [
        Text(label, style: text.titleMedium),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              now,
              style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ),
        ),
      ],
    );
    final pieces = _worn.pieces;
    // Everything below the picture, so the picture takes what is left.
    final rest = 22 + 28 * grown + 12 + 2 * (24 * grown + cardHeight + 58) + 30;
    return SheetForm(
      gap: 12,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed) ...[
            Text(
              'Not saved. Check your connection and try again.',
              style: text.labelMedium?.copyWith(color: AppColors.red),
            ),
            const SizedBox(height: 8),
          ],
          DeckButton(label: 'Wear this today', busy: _busy, onPressed: _save),
        ],
      ),
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.handCard),
            child: Container(
              height: (room - rest).clamp(120.0, 260.0),
              color: AppColors.morning,
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: FigurePainter(
                    figure: figure,
                    clothes: _worn,
                    mood: FaceMood.happy,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          heading('Top', pieces.first),
          const SizedBox(height: 6),
          kinds(
            offered(
              topNames,
              figure.gender,
              first: topsFirst(figure.gender),
              worn: {_before.topKind},
            ),
            _worn.topKind,
            FigureArt.topBox,
            (kind) => Clothes(
              _worn.top,
              _worn.bottom,
              topKind: kind,
              bottomKind: _worn.bottomKind,
            ),
            (kind) => wear(topKind: kind),
          ),
          ColorRow(
            colors: _tops,
            selected: _worn.top,
            onPick: (color) => wear(top: color),
          ),
          const SizedBox(height: 10),
          if (_worn.onePiece)
            // Same height as the pickers, so nothing jumps.
            SizedBox(
              height: 24 * grown + 6 + cardHeight + 52,
              child: Center(
                child: Text(
                  'A dress is the whole outfit.',
                  style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
                ),
              ),
            )
          else ...[
            heading('Bottom', pieces.last),
            const SizedBox(height: 6),
            kinds(
              offered(
                bottomNames,
                figure.gender,
                first: bottomsFirst(figure.gender),
                worn: {_before.bottomKind},
              ),
              _worn.bottomKind,
              FigureArt.legsBox,
              (kind) => Clothes(
                _worn.top,
                _worn.bottom,
                topKind: TopKind.tee,
                bottomKind: kind,
              ),
              (kind) => wear(bottomKind: kind),
            ),
            ColorRow(
              colors: _bottoms,
              selected: _worn.bottom,
              onPick: (color) => wear(bottom: color),
            ),
          ],
        ],
      ),
    );
  }
}

/// A sideways row that opens showing what is already picked.
class _FromSelected extends StatefulWidget {
  const _FromSelected({
    required this.index,
    required this.extent,
    required this.children,
  });

  final int index;
  final double extent;
  final List<Widget> children;

  @override
  State<_FromSelected> createState() => _FromSelectedState();
}

class _FromSelectedState extends State<_FromSelected> {
  late final _scroll = ScrollController(
    initialScrollOffset: widget.index < 3
        ? 0
        : (widget.index - 1) * widget.extent,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    children: widget.children,
  );
}

/// Swatches in one scrolling row, ending in a free choice.
class ColorRow extends StatelessWidget {
  const ColorRow({
    super.key,
    required this.colors,
    required this.selected,
    required this.onPick,
    this.anyColor = true,
  });

  final Map<String, Color> colors;
  final Color selected;
  final ValueChanged<Color> onPick;
  final bool anyColor;

  Future<void> _other(BuildContext context) async {
    var picked = selected;
    final color = await showCardSheet<Color>(
      context: context,
      title: 'Any colour',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => ColorPicker(
              pickerColor: picked,
              onColorChanged: (value) => picked = value,
              enableAlpha: false,
              labelTypes: const [],
              colorPickerWidth: box.maxWidth,
              pickerAreaHeightPercent: 0.55,
              pickerAreaBorderRadius: BorderRadius.circular(AppRadii.field),
            ),
          ),
          const SizedBox(height: 14),
          DeckButton(
            label: 'Use this colour',
            onPressed: () => Navigator.pop(context, picked),
          ),
        ],
      ),
    );
    if (color != null) onPick(color);
  }

  @override
  Widget build(BuildContext context) {
    final custom = !colors.values.contains(selected);
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          for (final MapEntry(key: name, value: color) in colors.entries)
            Swatch(
              color: color,
              label: name,
              selected: color == selected,
              onTap: () => onPick(color),
            ),
          if (custom && anyColor)
            Swatch(
              color: selected,
              label: 'Your colour',
              selected: true,
              onTap: () => _other(context),
            ),
          if (anyColor)
            TextButton(
              onPressed: () => _other(context),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                minimumSize: const Size(48, 48),
                textStyle: Theme.of(context).textTheme.labelMedium,
              ),
              child: const Text('Any colour'),
            ),
        ],
      ),
    );
  }
}

class Swatch extends StatelessWidget {
  const Swatch({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.field),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.field),
            border: Border.all(
              color: selected ? AppColors.ink : Colors.transparent,
              width: 3,
            ),
          ),
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: AppColors.inkSoft),
            ),
          ),
        ),
      ),
    ),
  );
}
