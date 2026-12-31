import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/names.dart';
import '../../core/utils/partner_scene.dart';
import '../../core/widgets/card_sheet.dart';
import '../../core/widgets/deck_button.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/table_page.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../figure/presentation/figure_painter.dart' show heartPath;
import '../home/presentation/home_sheets.dart' show ChoiceCard;
import '../today/presentation/providers/today_signal.dart';
import '../today/presentation/widgets/outfit_sheet.dart';
import 'live_pet.dart';
import 'pet.dart';
import 'pet_painter.dart';
import 'pet_repository.dart';

/// Everything that feeds it, in the order the hearts are worth it.
final _feeds = <(String, String, IconData)>[
  ('question', 'Question', AppIcons.question),
  ('photo', 'Photo', AppIcons.photo),
  ('love', 'Love', AppIcons.love),
  ('voice', 'Voice', AppIcons.mic),
  ('outfit', 'Outfit', AppIcons.outfit),
  ('sleep', 'Good night', AppIcons.sleep),
];

/// The one thing they raise together.
class PetScreen extends ConsumerWidget {
  const PetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(petProvider);
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final value = home.value;
    if (value == null || !value.ready) {
      return TablePage(
        title: 'Your pet',
        child: home.hasError || value != null
            ? TableMessage.failed(
                title: 'Your pet didn’t load',
                onRetry: () => ref.invalidate(petProvider),
              )
            : const TableLoading(label: 'Loading your pet'),
      );
    }
    final pet = value.pet;
    if (pet == null) return const _PickPage();
    return TablePage(
      title: pet.name,
      actions: [
        TableIconButton(
          icon: AppIcons.edit,
          label: 'Change name or pet',
          onPressed: () => showCardSheet<void>(
            context: context,
            title: 'Change your pet',
            body: 'It keeps everything it has grown, whichever you pick.',
            pinned: true,
            builder: (_) => _PetForm(pet: pet),
          ),
        ),
        TableIconButton(
          icon: AppIcons.help,
          label: 'How it grows',
          onPressed: () => _explain(context, pet),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Scene(pet: pet),
          const SizedBox(height: 12),
          _Stages(kind: pet.kind, stage: pet.stage),
          const SizedBox(height: 12),
          _Bowl(pet: pet, partner: partner),
          const SizedBox(height: 12),
          for (final row in [_feeds.sublist(0, 3), _feeds.sublist(3)]) ...[
            if (row.first != _feeds.first) const SizedBox(height: 8),
            Row(
              children: [
                for (final (i, (id, label, icon)) in row.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Feed(
                      label: label,
                      icon: icon,
                      done: pet.today[id] ?? (mine: false, theirs: false),
                      partner: partner,
                      onTap: () => _do(context, id),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Straight to the thing itself, not an explanation of where it is.
  void _do(BuildContext context, String what) {
    switch (what) {
      case 'question':
        unawaited(context.push(AppRoutes.question));
      case 'photo':
        unawaited(context.push(AppRoutes.photo));
      case 'voice':
        unawaited(context.push(AppRoutes.voice));
      case 'outfit':
        unawaited(showOutfitSheet(context));
      default:
        context.go(AppRoutes.home);
    }
  }

  void _explain(BuildContext context, Pet pet) {
    final worth = pet.worth['question'] ?? 2;
    final water = pet.kind == PetKind.tree;
    unawaited(
      showCardSheet<void>(
        context: context,
        title: 'How ${pet.name} grows',
        builder: (context) {
          final text = Theme.of(context).textTheme;
          Widget point(IconData icon, String words) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 24, color: AppColors.red),
                const SizedBox(width: 14),
                Expanded(child: Text(words, style: text.bodyLarge)),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              point(
                AppIcons.love,
                'What you two do in a day gives hearts. The question and the '
                'photo give $worth each, the rest give 1. Do it both and '
                'there’s a bonus.',
              ),
              point(
                AppIcons.check,
                'Each thing counts once a day for each of you, so ten kisses '
                'give no more than one.',
              ),
              point(
                AppIcons.turn,
                'A day ${water ? 'dries up' : 'uses up'} ${pet.uses} hearts. '
                'With more, ${pet.name} grows. With fewer, it slowly goes '
                'back a stage. It never leaves you.',
              ),
              point(
                AppIcons.person,
                'When you’re in the same place it needs nothing. Go and be '
                'together.',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Scene extends ConsumerWidget {
  const _Scene({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scene = ref.watch(mySceneProvider);
    final ink = sceneInk(scene);
    final next = pet.stage < petStages
        ? stageName(pet.kind, pet.stage + 1)
        : null;
    final left = pet.to - pet.points;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: SizedBox(
        height: 232,
        child: CustomPaint(
          painter: _Hill(scene),
          child: Column(
            children: [
              const SizedBox(height: 14),
              Text(
                pet.stageText,
                style: text.titleLarge?.copyWith(color: ink),
              ),
              Text(
                next == null
                    ? 'As grown as it gets'
                    : '$left ${left == 1 ? 'heart' : 'hearts'} to $next',
                style: text.labelMedium?.copyWith(color: ink),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                  child: LivePet(pet: pet),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hill extends CustomPainter {
  const _Hill(this.scene);

  final PartnerScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dark = scene == PartnerScene.night || scene == PartnerScene.evening;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = sceneLight(scene))
      ..drawOval(
        Rect.fromLTWH(-w * 0.3, h * 0.66, w * 1.1, h * 0.8),
        Paint()
          ..color = dark ? const Color(0xFF7A67B8) : const Color(0xFFD9F3D0),
      )
      ..drawOval(
        Rect.fromLTWH(-w * 0.1, h * 0.78, w * 1.3, h * 0.7),
        Paint()..color = dark ? const Color(0xFF9A86CF) : AppColors.mint,
      );
  }

  @override
  bool shouldRepaint(_Hill old) => old.scene != scene;
}

/// Where it has been and where it can get to.
class _Stages extends StatelessWidget {
  const _Stages({required this.kind, this.stage});

  final PetKind kind;

  /// Null while picking, when every stage is still ahead.
  final int? stage;

  @override
  Widget build(BuildContext context) {
    final now = stage;
    return Semantics(
      label: now == null
          ? 'It grows in $petStages stages'
          : 'Stage $now of $petStages, ${stageName(kind, now)}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 1; i <= petStages; i++)
            Expanded(
              child: Container(
                height: 62,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.fromLTRB(2, 5, 2, 2),
                decoration: BoxDecoration(
                  color: i == now ? AppColors.sun : AppColors.stock,
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  border: Border.all(
                    color: i == now ? AppColors.ink : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: Opacity(
                  opacity: now == null || i <= now ? 1 : 0.38,
                  child: CustomPaint(
                    painter: PetPainter(
                      kind: kind,
                      stage: i,
                      shadow: false,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Today's hearts. A mark shows how many are enough.
class _Bowl extends StatelessWidget {
  const _Bowl({required this.pet, required this.partner});

  final Pet pet;
  final String partner;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PlayCard(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: '${pet.bowl} of ${pet.bowlSize} hearts today',
            child: SizedBox(
              height: 24,
              child: CustomPaint(
                painter: _HeartRow(
                  filled: pet.bowl,
                  size_: pet.bowlSize,
                  enough: pet.uses,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(petLine(pet, partner), style: text.bodyMedium),
        ],
      ),
    );
  }
}

class _HeartRow extends CustomPainter {
  const _HeartRow({
    required this.filled,
    required this.size_,
    required this.enough,
  });

  final int filled;
  final int size_;
  final int enough;

  @override
  void paint(Canvas canvas, Size size) {
    // The first few sit together: those are what a day needs.
    const gap = 9.0;
    final step = (size.width - gap) / size_;
    final r = (step * 0.42).clamp(4.0, 10.0);
    for (var i = 0; i < size_; i++) {
      final heart = heartPath(
        Offset(step * (i + 0.5) + (i >= enough ? gap : 0), size.height / 2),
        r,
      );
      final on = i < filled;
      canvas
        ..drawPath(
          heart,
          Paint()..color = on ? AppColors.red : AppColors.stockShade,
        )
        ..drawPath(
          heart,
          Paint()
            ..color = on || i < enough
                ? AppColors.ink
                : AppColors.inkSoft.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(_HeartRow old) => old.filled != filled;
}

/// One thing that feeds it, and which of you did it today.
class _Feed extends StatelessWidget {
  const _Feed({
    required this.label,
    required this.icon,
    required this.done,
    required this.partner,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final ({bool mine, bool theirs}) done;
  final String partner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final both = done.mine && done.theirs;
    return Semantics(
      button: true,
      label: '$label. ${switch (done) {
        (mine: true, theirs: true) => 'You both did it today',
        (mine: true, theirs: false) => 'You did it, $partner hasn’t yet',
        (mine: false, theirs: true) => '$partner did it, you haven’t yet',
        _ => 'Nobody did it yet',
      }}',
      excludeSemantics: true,
      onTap: onTap,
      child: PlayCard(
        radius: AppRadii.handCard,
        color: both
            ? AppColors.mint
            : done.mine
            ? AppColors.stock
            : AppColors.sun,
        padding: const EdgeInsets.fromLTRB(4, 9, 4, 8),
        onTap: onTap,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: AppColors.ink),
                const SizedBox(width: 8),
                CustomPaint(
                  size: const Size(34, 18),
                  painter: _Two(done.mine, done.theirs),
                ),
              ],
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Your heart, then theirs.
class _Two extends CustomPainter {
  const _Two(this.mine, this.theirs);

  final bool mine;
  final bool theirs;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, on) in [(9.0, mine), (25.0, theirs)]) {
      final heart = heartPath(Offset(x, size.height / 2), 7);
      canvas
        ..drawPath(heart, Paint()..color = on ? AppColors.red : Colors.white)
        ..drawPath(
          heart,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 1.9,
        );
    }
  }

  @override
  bool shouldRepaint(_Two old) => old.mine != mine || old.theirs != theirs;
}

/// The first visit: pick one, name it, done.
class _PickPage extends StatelessWidget {
  const _PickPage();

  @override
  Widget build(BuildContext context) => const _PetForm(page: true);
}

const _hints = {
  PetKind.dog: 'Biscuit',
  PetKind.cat: 'Momo',
  PetKind.tree: 'Fern',
};

class _PetForm extends ConsumerStatefulWidget {
  const _PetForm({this.pet, this.page = false});

  final Pet? pet;
  final bool page;

  @override
  ConsumerState<_PetForm> createState() => _PetFormState();
}

class _PetFormState extends ConsumerState<_PetForm> {
  late var _kind = widget.pet?.kind ?? PetKind.dog;
  late final _name = TextEditingController(text: widget.pet?.name);
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final id = await ref.read(activeCoupleIdProvider.future);
      if (id == null || !mounted) return;
      final pets = ref.read(petRepositoryProvider);
      final name = _name.text.trim();
      await (widget.pet == null
          ? pets.bringHome(id, _kind, name)
          : pets.change(id, _kind, name));
      unawaited(HapticFeedback.mediumImpact());
      unawaited(tellPartner(ref));
      ref.invalidate(petProvider);
      if (!mounted) return;
      if (!widget.page) return Navigator.pop(context);
      await ref.read(petProvider.future);
    } catch (e) {
      debugPrint('pet not saved: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = _name.text.trim();
    // Saving needs it, so it must be here before anyone taps.
    ref.watch(activeCoupleIdProvider);
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (i, kind) in PetKind.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: ChoiceCard(
                  label: petKindNames[kind]!,
                  selected: kind == _kind,
                  onTap: () => setState(() => _kind = kind),
                  child: SizedBox(
                    height: 84,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: PetPainter(
                        kind: kind,
                        stage: 3,
                        mood: kind == _kind ? PetMood.happy : PetMood.content,
                        fill: true,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _Stages(kind: _kind),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          maxLength: 16,
          buildCounter: quietCounter,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Name',
            hintText: _hints[_kind],
            errorText: _failed
                ? 'Not saved. Check your connection and try again.'
                : null,
          ),
        ),
      ],
    );
    final button = DeckButton(
      label: widget.pet != null
          ? 'Save'
          : name.isEmpty
          ? 'Give it a name'
          : _kind == PetKind.tree
          ? 'Plant $name'
          : 'Bring $name home',
      busy: _busy,
      onPressed: name.isEmpty ? null : _save,
    );
    if (!widget.page) {
      return SheetForm(footer: button, builder: (_, _) => fields);
    }
    return TablePage(
      title: 'Raise one together',
      footer: button,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'It grows on what you two do every day, and shrinks a little when '
            'you both go quiet.',
            style: text.bodyLarge?.copyWith(color: AppColors.onTableSoft),
          ),
          const SizedBox(height: 16),
          fields,
        ],
      ),
    );
  }
}
