import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/utils/clock_text.dart';
import '../../core/utils/names.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/table_page.dart';
import '../connection/data/supabase_connection_repository.dart';
import '../connection/domain/love_drop_message.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../voice_drop/domain/voice_drop.dart';
import '../voice_drop/presentation/providers/voice_providers.dart';
import '../voice_drop/presentation/voice_player.dart';
import '../voice_drop/presentation/voice_star.dart';

final keptNotesProvider = FutureProvider.autoDispose<List<KeptNote>>((
  ref,
) async {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return const [];
  return ref.watch(connectionRepositoryProvider).fetchNoteHistory(id);
});

enum _Show { all, voice, notes, starred }

/// Every note, and the voice messages that are new or starred.
class BoxScreen extends ConsumerStatefulWidget {
  const BoxScreen({super.key});

  @override
  ConsumerState<BoxScreen> createState() => _BoxScreenState();
}

class _BoxScreenState extends ConsumerState<BoxScreen> {
  _Show _show = _Show.all;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final notes = ref.watch(keptNotesProvider);
    final voices = ref.watch(partnerVoicesProvider);
    final failed =
        (notes.hasError && !notes.hasValue) ||
        (voices.hasError && !voices.hasValue);
    final things = <(DateTime, Object)>[
      if (_show == _Show.all || _show == _Show.notes)
        for (final note in notes.value ?? const <KeptNote>[])
          (note.createdAt.toLocal(), note),
      if (_show != _Show.notes)
        for (final voice in voices.value ?? const <VoiceDrop>[])
          if (_show != _Show.starred || voice.starred)
            (voice.sentAt.toLocal(), voice),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    String? day;
    return TablePage(
      title: 'Your box',
      child: failed
          ? TableMessage.failed(
              title: 'Your box didn’t open',
              onRetry: () {
                ref.invalidate(keptNotesProvider);
                ref.invalidate(partnerVoicesProvider);
              },
            )
          : !notes.hasValue || !voices.hasValue
          ? const TableLoading(label: 'Opening your box')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, what) in const [
                      ('All', _Show.all),
                      ('Voice', _Show.voice),
                      ('Notes', _Show.notes),
                    ])
                      _Pick(
                        label: label,
                        selected: _show == what,
                        onTap: () => setState(() => _show = what),
                      ),
                    if (voices.value?.any((v) => v.canStar) ?? false)
                      _Pick(
                        label: 'Starred',
                        mark: const StarMark(on: true, size: 22),
                        selected: _show == _Show.starred,
                        onTap: () => setState(() => _show = _Show.starred),
                      ),
                  ],
                ),
                if (things.isEmpty)
                  TableMessage(
                    title: 'Nothing here yet',
                    body: switch (_show) {
                      _Show.voice =>
                        'Voice notes from $partner stay here for 24 hours. '
                            'Star one and it stays for good.',
                      _Show.starred =>
                        'Tap the star on a voice note and you can always come '
                            'back to it.',
                      _ =>
                        'Swipe a note or voice message away and it lands here.',
                    },
                  ),
                for (final (at, thing) in things) ...[
                  if (_dayName(at) case final name when name != day) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 10),
                      child: Semantics(
                        header: true,
                        child: Text(
                          day = name,
                          style: text.titleMedium?.copyWith(
                            color: AppColors.onTable,
                          ),
                        ),
                      ),
                    ),
                  ],
                  switch (thing) {
                    VoiceDrop() => VoiceRow(
                      key: ValueKey(thing.id),
                      voice: thing,
                      from: '$partner, ${clockText(at)}',
                    ),
                    KeptNote() => _NoteRow(
                      note: thing,
                      from:
                          '${thing.mine ? 'You' : partner}, ${clockText(at)}',
                    ),
                    _ => const SizedBox.shrink(),
                  },
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }

  static String _dayName(DateTime at) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(at.year, at.month, at.day)).inHours;
    return switch ((days / 24).round()) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => dayText(at),
    };
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note, required this.from});

  final KeptNote note;
  final String from;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: PlayCard(
        radius: AppRadii.control,
        color: note.mine ? AppColors.stockShade : AppColors.stock,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: Text(
                (note.emoji ?? '').isEmpty ? '💌' : note.emoji!,
                style: const TextStyle(fontSize: 21),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(note.text, style: text.bodyLarge),
                  const SizedBox(height: 4),
                  Text(
                    from,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.inkSoft,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.label,
    required this.selected,
    required this.onTap,
    this.mark,
  });

  final String label;

  /// Shown in place of the words, which are still read out.
  final Widget? mark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: mark == null ? null : label,
    child: Material(
      color: selected ? AppColors.sun : AppColors.stock,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.ink : Colors.transparent,
          width: 2.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: 48,
            minWidth: mark == null ? 70 : 52,
          ),
          child: Center(
            widthFactor: 1,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: mark == null ? 16 : 6),
              child:
                  mark ??
                  Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
          ),
        ),
      ),
    ),
  );
}
