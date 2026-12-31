import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/utils/names.dart';
import '../../core/widgets/deck_button.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/table_page.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../today/presentation/widgets/photo_sheets.dart';
import 'meeting.dart';
import 'meeting_form.dart';
import 'meeting_repository.dart';

Future<void> openMeeting(BuildContext context, Meeting meeting) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MeetingPageScreen(id: meeting.id)),
    );

/// What each of them kept, yours first, taped in at an angle.
class _Keepsakes extends StatelessWidget {
  const _Keepsakes({
    required this.meeting,
    required this.partner,
    required this.height,
    required this.width,
    this.onAdd,
  });

  final Meeting meeting;
  final String partner;
  final double height;

  /// Logical width of one, so small ones load small pictures.
  final double width;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget side(MeetingPage? page, {required bool mine}) {
      if (page == null) {
        return mine && onAdd != null
            ? Semantics(
                button: true,
                child: Material(
                  color: AppColors.sun,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onAdd,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(AppIcons.camera, size: 30),
                          const SizedBox(height: 4),
                          Text('Add yours', style: text.labelLarge),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            : CardPlace(label: mine ? 'Yours' : '$partner’s is coming');
      }
      final photo = page.photo;
      return Container(
        padding: photo == null
            ? const EdgeInsets.all(7)
            : const EdgeInsets.fromLTRB(5, 5, 5, 11),
        decoration: BoxDecoration(
          color: photo == null ? AppColors.morning : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: photo == null
            ? Center(
                child: _FittedWords(page.words ?? '', style: text.labelMedium!),
              )
            : Semantics(
                image: true,
                label: mine ? 'Your photo' : '$partner’s photo',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: ColoredBox(
                    color: AppColors.table,
                    child: SizedBox.expand(
                      child: PrivatePhoto(path: photo, width: width),
                    ),
                  ),
                ),
              ),
      );
    }

    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: Transform.rotate(
              angle: -0.025,
              child: side(meeting.mine, mine: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Transform.rotate(
              angle: 0.02,
              child: side(meeting.theirs, mine: false),
            ),
          ),
        ],
      ),
    );
  }
}

/// As large as fits without breaking a word. Only a long story is cut short,
/// and only between lines.
class _FittedWords extends StatelessWidget {
  const _FittedWords(this.words, {required this.style});

  final String words;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      TextPainter laid(String words, double size, [double? width]) =>
          TextPainter(
            text: TextSpan(
              text: words,
              style: DefaultTextStyle.of(context).style
                  .merge(style)
                  .copyWith(fontSize: size),
            ),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout(maxWidth: width ?? double.infinity);
      var size = style.fontSize ?? 14;
      double line = 0;
      for (; size >= 9; size -= 0.5) {
        final whole = laid(words, size, box.maxWidth);
        line = whole.preferredLineHeight;
        final high = whole.height;
        whole.dispose();
        final widest = words.split(RegExp(r'\s+')).map((word) {
          final one = laid(word, size);
          final wide = one.width;
          one.dispose();
          return wide;
        }).reduce((a, b) => a > b ? a : b);
        if (high <= box.maxHeight && widest <= box.maxWidth) break;
      }
      return Text(
        words,
        textAlign: TextAlign.center,
        maxLines: (box.maxHeight / line).floor().clamp(1, 99),
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(fontSize: size < 9 ? 9 : size),
      );
    },
  );
}

/// A visit, shown large.
class MeetingHero extends StatelessWidget {
  const MeetingHero({
    super.key,
    required this.meeting,
    required this.partner,
    this.onTap,
  });

  final Meeting meeting;
  final String partner;

  /// Opens the visit itself when null.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: PlayCard(
        color: AppColors.dawn,
        padding: const EdgeInsets.all(14),
        onTap: onTap ?? () => openMeeting(context, meeting),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Keepsakes(
              meeting: meeting,
              partner: partner,
              height: 132,
              width: 170,
              onAdd: () => showMeetingForm(
                context,
                metOn: meeting.metOn,
                lastDay: meeting.lastDay,
              ),
            ),
            const SizedBox(height: 12),
            Text(meeting.length, style: text.titleMedium),
            Text(
              meeting.when(),
              style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// One visit among many.
class MeetingTile extends StatelessWidget {
  const MeetingTile({super.key, required this.meeting, required this.partner});

  final Meeting meeting;
  final String partner;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: PlayCard(
        radius: AppRadii.handCard,
        color: AppColors.dawn,
        padding: const EdgeInsets.all(12),
        onTap: () => openMeeting(context, meeting),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Keepsakes(
              meeting: meeting,
              partner: partner,
              height: 88,
              width: 80,
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(meeting.length, style: text.labelLarge),
            ),
            Text(
              meeting.when(),
              style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// One visit in full.
class MeetingPageScreen extends ConsumerWidget {
  const MeetingPageScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final all = ref.watch(meetingsProvider).value ?? const <Meeting>[];
    final found = all.where((m) => m.id == id);
    if (found.isEmpty) {
      return const TablePage(
        title: 'You met',
        child: TableLoading(label: 'Loading your visit'),
      );
    }
    final meeting = found.first;
    void edit() => showMeetingForm(
      context,
      metOn: meeting.metOn,
      lastDay: meeting.lastDay,
      mine: meeting.mine,
    );
    Widget side(MeetingPage? page, String name) {
      final photo = page?.photo, words = page?.words;
      return PlayCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photo != null) ...[
              Semantics(
                image: true,
                label: '$name’s photo',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  child: ColoredBox(
                    color: AppColors.table,
                    child: AspectRatio(
                      aspectRatio: 1.12,
                      child: PrivatePhoto(path: photo, width: 340),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              name,
              style: text.titleMedium?.copyWith(color: AppColors.red),
            ),
            if (words != null)
              Text(words, style: text.bodyLarge)
            else if (page == null)
              Text(
                'Nothing added yet',
                style: text.bodyLarge?.copyWith(color: AppColors.inkSoft),
              ),
          ],
        ),
      );
    }

    return TablePage(
      title: '${meeting.length}, ${meeting.when()}',
      footer: DeckButton(
        label: meeting.mine == null ? 'Add yours' : 'Change yours',
        kind: meeting.mine == null
            ? DeckButtonKind.main
            : DeckButtonKind.onTable,
        onPressed: edit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          side(meeting.mine, 'You'),
          const SizedBox(height: 14),
          side(meeting.theirs, partner),
        ],
      ),
    );
  }
}
