import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/partner_scene.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../home/presentation/home_sheets.dart';
import '../../people/data/people.dart';
import '../../today/presentation/providers/ritual_providers.dart';
import '../../today/presentation/widgets/outfit_sheet.dart';
import '../domain/figure.dart';
import 'figure_painter.dart';

const _hairNames = {
  HairStyle.short: 'Short',
  HairStyle.long: 'Long',
  HairStyle.curly: 'Curly',
  HairStyle.bun: 'Bun',
  HairStyle.bob: 'Bob',
  HairStyle.locs: 'Locs',
  HairStyle.buzz: 'Buzz cut',
  HairStyle.covered: 'Covered',
  HairStyle.bald: 'Bald',
};

const _heldNames = {
  HeldThing.nothing: 'Nothing',
  HeldThing.flower: 'Flower',
  HeldThing.boba: 'Bubble tea',
  HeldThing.cup: 'Hot drink',
  HeldThing.controller: 'Controller',
  HeldThing.laptop: 'Laptop',
  HeldThing.phone: 'Phone',
  HeldThing.camera: 'Camera',
  HeldThing.guitar: 'Guitar',
  HeldThing.ball: 'Football',
  HeldThing.book: 'Book',
  HeldThing.teddy: 'Teddy',
  HeldThing.cat: 'Cat',
  HeldThing.balloon: 'Balloon',
  HeldThing.plant: 'Plant',
};

const _headNames = {
  Headwear.none: 'Nothing',
  Headwear.cap: 'Cap',
  Headwear.beanie: 'Beanie',
  Headwear.headphones: 'Headphones',
  Headwear.bow: 'Bow',
  Headwear.flower: 'Flower',
  Headwear.catEars: 'Cat ears',
};

const _extraNames = {
  Extra.sunglasses: 'Sunglasses',
  Extra.earrings: 'Earrings',
  Extra.necklace: 'Necklace',
  Extra.scarf: 'Scarf',
};

const _skinNames = ['Lightest', 'Light', 'Tan', 'Brown', 'Deep', 'Deepest'];
const _hairColorNames = [
  'Black', 'Dark brown', 'Brown', 'Blonde', 'Red', 'Grey', 'Pink', 'Blue', //
];

const _art = 52.0;

class FigureScreen extends ConsumerStatefulWidget {
  const FigureScreen({super.key});

  @override
  ConsumerState<FigureScreen> createState() => _FigureScreenState();
}

class _FigureScreenState extends ConsumerState<FigureScreen> {
  Figure? _edited;
  _Group _group = _Group.hair;
  bool _busy = false;

  Future<void> _save() async {
    final figure = _edited;
    if (figure == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(peopleRepositoryProvider).saveFigure(figure);
      ref.invalidate(peopleProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('figure failed: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      notify(context, 'Not saved. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final Figure saved = ref.watch(myFigureProvider);
    final Figure figure = _edited ?? saved;
    final clothes =
        ref.watch(myClothesProvider) ??
        Clothes.defaultFor(ref.watch(myRoleProvider).value);
    void set(Figure next) => setState(() => _edited = next);
    Widget head(Figure shown) => FigureHead(
      figure: shown,
      clothes: clothes,
      mood: FaceMood.calm,
      size: _art,
    );
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(label, style: text.titleMedium),
    );
    Widget grid(List<Widget> cards) => LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final card in cards)
            SizedBox(width: (box.maxWidth - 24) / 4, child: card),
        ],
      ),
    );
    List<Widget> group(_Group shown) => switch (shown) {
      _Group.face => [
        heading('Skin'),
        ColorRow(
          anyColor: false,
          colors: Map.fromIterables(_skinNames, Figure.skins),
          selected: figure.skinTone,
          onPick: (c) => set(figure.copyWith(skin: Figure.skins.indexOf(c))),
        ),
        const SizedBox(height: 16),
        grid([
          ChoiceCard(
            label: 'Glasses',
            selected: figure.glasses,
            onTap: () => set(figure.copyWith(glasses: !figure.glasses)),
            child: head(figure.copyWith(glasses: true)),
          ),
          ChoiceCard(
            label: 'Beard',
            selected: figure.beard,
            onTap: () => set(figure.copyWith(beard: !figure.beard)),
            child: head(figure.copyWith(beard: true)),
          ),
        ]),
      ],
      _Group.hair => [
        grid([
          for (final MapEntry(key: style, value: name) in _hairNames.entries)
            ChoiceCard(
              label: name,
              selected: figure.hair == style,
              onTap: () => set(figure.copyWith(hair: style)),
              child: head(figure.copyWith(hair: style)),
            ),
        ]),
        if (figure.hair != HairStyle.bald) ...[
          const SizedBox(height: 16),
          heading(
            figure.hair == HairStyle.covered ? 'Scarf colour' : 'Hair colour',
          ),
          ColorRow(
            anyColor: false,
            colors: Map.fromIterables(_hairColorNames, Figure.hairColors),
            selected: figure.hairTone,
            onPick: (c) =>
                set(figure.copyWith(hairColor: Figure.hairColors.indexOf(c))),
          ),
        ],
      ],
      _Group.hats => [
        grid([
          for (final MapEntry(key: worn, value: name) in _headNames.entries)
            ChoiceCard(
              label: name,
              selected: figure.headwear == worn,
              onTap: () => set(figure.copyWith(headwear: worn)),
              child: head(figure.copyWith(headwear: worn)),
            ),
        ]),
      ],
      _Group.extras => [
        grid([
          for (final MapEntry(key: extra, value: name) in _extraNames.entries)
            ChoiceCard(
              label: name,
              selected: figure.extras.contains(extra),
              onTap: () => set(figure.toggle(extra)),
              child: CustomPaint(
                size: const Size.square(_art),
                painter: FigurePainter(
                  figure: figure.copyWith(
                    extras: {extra},
                    held: HeldThing.nothing,
                  ),
                  clothes: clothes,
                  crop: const Rect.fromLTWH(74, 34, 132, 156),
                ),
              ),
            ),
        ]),
      ],
      _Group.holding => [
        grid([
          for (final MapEntry(key: thing, value: name) in _heldNames.entries)
            ChoiceCard(
              label: name,
              selected: figure.held == thing,
              onTap: () => set(figure.copyWith(held: thing)),
              child: CustomPaint(
                size: const Size.square(_art),
                painter: FigurePainter(
                  figure: figure.copyWith(held: thing),
                  clothes: clothes,
                  crop: FigureArt.thingBox,
                  thingOnly: true,
                ),
              ),
            ),
        ]),
      ],
    };
    return TablePage(
      title: 'Your figure',
      scroll: false,
      footer: DeckButton(
        label: 'Save your figure',
        busy: _busy,
        onPressed: _edited == null ? null : _save,
      ),
      child: LayoutBuilder(
        builder: (context, page) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: PlayCard(
                color: sceneLight(ref.watch(mySceneProvider)),
                padding: EdgeInsets.zero,
                child: SizedBox(
                  height: (page.maxHeight - 492).clamp(140.0, 260.0),
                  width: double.infinity,
                  child: Semantics(
                    image: true,
                    label: 'How your figure looks',
                    child: CustomPaint(
                      painter: FigurePainter(
                        figure: figure,
                        clothes: clothes,
                        mood: FaceMood.happy,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _Groups(
              shown: _group,
              onPick: (group) => setState(() => _group = group),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                color: AppColors.stock,
                child: SingleChildScrollView(
                  key: ValueKey(_group),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: AppColors.ink),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: group(_group),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Group {
  face('Face'),
  hair('Hair'),
  hats('Hats'),
  extras('Extras'),
  holding('Holding');

  const _Group(this.label);
  final String label;
}

/// Tabs, so each group fits without a long scroll.
class _Groups extends StatelessWidget {
  const _Groups({required this.shown, required this.onPick});

  final _Group shown;
  final ValueChanged<_Group> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        for (final group in _Group.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: group == shown,
              label: group.label,
              excludeSemantics: true,
              child: Material(
                color: group == shown ? AppColors.stock : AppColors.table,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onPick(group),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        group.label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: group == shown
                                  ? AppColors.ink
                                  : AppColors.onTableSoft,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
