import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/partner_scene.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../figure/domain/figure.dart';
import '../../figure/domain/looks.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../figure/presentation/figure_screen.dart';
import '../../figure/presentation/gender_row.dart';
import '../../home/presentation/home_sheets.dart';
import '../../today/presentation/widgets/outfit_sheet.dart';
import 'auth_view_model.dart';
import 'profile_setup_view_model.dart';

/// Two short steps: your name, then how you are drawn. Saved together.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _name = TextEditingController();
  bool _drawing = false;
  Figure _figure = const Figure();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() {
    if (_name.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _drawing = true);
  }

  void _wear(Figure figure) {
    HapticFeedback.selectionClick();
    setState(() => _figure = figure);
  }

  void _save() => ref
      .read(profileSetupViewModelProvider.notifier)
      .setupProfile(_name.text.trim(), _figure);

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_drawing,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _drawing = false);
        },
        child: _drawing ? _look(context) : _nameStep(context),
      );

  Widget _nameStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return TablePage(
      title: 'First, your name',
      footer: DeckLink(
        label: 'Sign out',
        onPressed: () => ref.read(authViewModelProvider.notifier).signOut(),
      ),
      child: PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('What does your partner call you?',
                style: text.headlineMedium),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _next(),
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            const SizedBox(height: 6),
            Text('You can change this in Settings.',
                style: text.bodyMedium?.copyWith(color: AppColors.inkSoft)),
            const SizedBox(height: 16),
            DeckButton(
              label: 'Next: draw yourself',
              onPressed: _name.text.trim().isEmpty ? null : _next,
            ),
          ],
        ),
      ),
    );
  }

  Widget _look(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = ref.watch(profileSetupViewModelProvider);
    final gender = _figure.gender;
    final clothes = Clothes.defaultFor(null, gender);
    final grown = MediaQuery.textScalerOf(context).scale(1);
    Widget heading(String label) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label, style: text.titleMedium),
        );
    return TablePage(
      title: 'Hi ${_name.text.trim()}, draw yourself',
      scroll: false,
      actions: [
        TableIconButton(
          icon: AppIcons.edit,
          label: 'Change your name',
          onPressed:
              state.isLoading ? null : () => setState(() => _drawing = false),
        ),
      ],
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.hasError && !state.isLoading) ...[
            Text(
              'Not saved. Check your connection and try again.',
              textAlign: TextAlign.center,
              style: text.labelMedium?.copyWith(color: AppColors.red),
            ),
            const SizedBox(height: 8),
          ],
          DeckButton(
            label: gender == null ? 'Pick one to start' : 'That’s me',
            busy: state.isLoading,
            onPressed: gender == null ? null : _save,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, page) {
          // The picture takes what the choices leave.
          final rest = 270 + 100 * grown;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PlayCard(
                  color: sceneLight(ref.watch(mySceneProvider)),
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    height: (page.maxHeight - rest).clamp(130.0, 340.0),
                    child: Semantics(
                      image: true,
                      label: 'How you look',
                      child: _Pop(
                        key: ValueKey(_figure),
                        child: CustomPaint(
                          painter: FigurePainter(
                            figure: _figure,
                            clothes: clothes,
                            mood: gender == null
                                ? FaceMood.calm
                                : FaceMood.happy,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                PlayCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GenderHeading(),
                      GenderRow(
                        selected: gender,
                        skin: _figure.skin,
                        onPick: (one) => _wear(withGender(_figure, one)),
                      ),
                      const SizedBox(height: 12),
                      if (gender == null)
                        Text(
                          'This picks your starting look, and whether the app '
                          'says she, he or they. Only your partner sees it.',
                          style: text.bodyMedium
                              ?.copyWith(color: AppColors.inkSoft),
                        )
                      else ...[
                        heading('Pick a look'),
                        Row(
                          children: [
                            for (final (i, look) in looksFor(gender).indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _LookCard(
                                  number: i + 1,
                                  figure: look.copyWith(skin: _figure.skin),
                                  clothes: clothes,
                                  selected:
                                      look.copyWith(skin: _figure.skin) ==
                                          _figure,
                                  onPick: _wear,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        // All six in sight, however narrow the phone.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              for (final (i, name) in skinNames.indexed)
                                Swatch(
                                  color: Figure.skins[i],
                                  label: name,
                                  selected: _figure.skin == i,
                                  onTap: () =>
                                      _wear(_figure.copyWith(skin: i)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LookCard extends StatelessWidget {
  const _LookCard({
    required this.number,
    required this.figure,
    required this.clothes,
    required this.selected,
    required this.onPick,
  });

  final int number;
  final Figure figure;
  final Clothes clothes;
  final bool selected;
  final ValueChanged<Figure> onPick;

  @override
  Widget build(BuildContext context) => ChoiceCard(
        label: 'Look $number',
        showLabel: false,
        selected: selected,
        onTap: () => onPick(figure),
        child: LayoutBuilder(
          builder: (context, box) => FigureHead(
            // What they hold would only show as a scrap at the edge.
            figure: figure.copyWith(held: HeldThing.nothing),
            clothes: clothes,
            size: math.min(box.maxWidth, 60),
          ),
        ),
      );
}

/// A small bounce each time you change something.
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.9, end: 1),
        duration: AppMotion.reduced(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, size, child) => Transform.scale(
          scale: size,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
        child: child,
      );
}
