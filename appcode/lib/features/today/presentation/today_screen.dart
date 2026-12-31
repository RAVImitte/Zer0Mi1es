import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/iso_date.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../canvas/presentation/card_back.dart';
import '../../connection/data/supabase_connection_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../daily_photo/domain/daily_photo.dart';
import '../../daily_photo/presentation/providers/photo_providers.dart';
import '../../daily_question/domain/daily_question_state.dart';
import '../../daily_question/presentation/providers/question_providers.dart';
import '../../people/data/people.dart';
import 'providers/ritual_providers.dart';
import 'widgets/photo_sheets.dart';
import 'widgets/question_sheets.dart';
import 'widgets/sealed_card.dart';

/// Today's question, on its own.
class QuestionScreen extends ConsumerWidget {
  const QuestionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = firstName(ref.watch(partnerNameProvider).value);
    return TablePage(
      title: 'Today’s question',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _QuestionPair(partner: partner),
          const SizedBox(height: 26),
          if (ref.watch(todayStatusProvider)?.question == PairState.mine) ...[
            _NudgeButton(partner: partner),
            const SizedBox(height: 10),
          ],
          DeckButton(
            label: 'Write tomorrow’s question',
            kind: DeckButtonKind.onTable,
            onPressed: () => showTomorrowSheet(context, partner),
          ),
          const _NextDay('New question'),
        ],
      ),
    );
  }
}

/// Today's photos, on their own.
class PhotoScreen extends ConsumerWidget {
  const PhotoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = firstName(ref.watch(partnerNameProvider).value);
    return TablePage(
      title: 'Today’s photos',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PhotoPair(partner: partner),
          const SizedBox(height: 26),
          if (ref.watch(todayStatusProvider)?.photo == PairState.mine)
            _NudgeButton(partner: partner),
          const _NextDay('New photos'),
        ],
      ),
    );
  }
}

class _NextDay extends ConsumerWidget {
  const _NextDay(this.what);

  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          '$what at ${clockText(nextSharedDay(ref.watch(nowProvider)))}',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: AppColors.onTableSoft),
        ),
      );
}

/// Yours to fill in. Bright, so it never looks like the side that is waiting.
class YourTurn extends StatelessWidget {
  const YourTurn({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: SizedBox.expand(
          child: PlayCard(
            radius: AppRadii.handCard,
            color: AppColors.sun,
            padding: const EdgeInsets.all(12),
            onTap: onTap,
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 40, color: AppColors.ink),
                    const SizedBox(height: 10),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Two cards side by side, the partner's first, with who they belong to.
class CardPair extends StatelessWidget {
  const CardPair({
    super.key,
    required this.title,
    required this.partner,
    required this.theirs,
    required this.mine,
    required this.theirStatus,
    required this.myStatus,
    this.action,
    this.aspect = kCardAspect,
  });

  final double aspect;
  final String title;
  final String partner;
  final Widget theirs;
  final Widget mine;
  final String theirStatus;
  final String myStatus;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget side(Widget card, String name, String status) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(aspectRatio: aspect, child: card),
              const SizedBox(height: 10),
              Text(name,
                  style: text.labelLarge?.copyWith(color: AppColors.onTable)),
              const SizedBox(height: 2),
              Text(status,
                  style: text.labelMedium
                      ?.copyWith(color: AppColors.onTableSoft)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title,
              style:
                  text.headlineMedium?.copyWith(color: AppColors.onTable)),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            side(mine, 'You', myStatus),
            const SizedBox(width: 14),
            side(theirs, partner, theirStatus),
          ],
        ),
        if (action != null) ...[const SizedBox(height: 14), action!],
      ],
    );
  }
}

/// Text printed on a card. Long answers open in full.
class AnswerFace extends StatelessWidget {
  const AnswerFace({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return SizedBox.expand(
      child: PlayCard(
        radius: AppRadii.handCard,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            maxLines: 8,
            style: text.length > 60
                ? style.bodyMedium
                : style.titleLarge?.copyWith(height: 1.18),
          ),
        ),
      ),
    );
  }
}

String _waitingFor(PairState pair, {required bool mine}) => switch (pair) {
      PairState.none => mine ? 'Your turn' : 'Not yet',
      PairState.theirs => mine ? 'Your turn' : 'Locked until yours is in',
      PairState.mine => mine ? 'Added' : 'Not yet',
      PairState.both => 'Added',
    };

class _Failed extends StatelessWidget {
  const _Failed({required this.what, required this.onRetry});

  final String what;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) =>
      TableMessage.failed(title: what, onRetry: onRetry);
}

class _QuestionPair extends ConsumerWidget {
  const _QuestionPair({required this.partner});

  final String partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final they = ref.watch(partnerPronounsProvider);
    final value = ref.watch(dailyQuestionStateProvider);
    final state = value.value;
    if (state == null || state.status == QuestionStatus.loading) {
      if (value.hasError) {
        return _Failed(
          what: 'Today’s question didn’t load',
          onRetry: () => ref.invalidate(dailyQuestionStateProvider),
        );
      }
      return const TableLoading(label: 'Loading today’s question');
    }
    if (state.connectionId == null) {
      return const TableMessage(
        title: 'No question yet today',
        body: 'It appears here as soon as it’s ready.',
      );
    }
    final pair = questionPair(state);
    final id = questionCardId(state.connectionId);
    _openOnce(context, ref, id, ready: pair == PairState.both);
    void answer() => showAnswerSheet(context, state, partner, they: they);

    final myAnswer = (state.myAnswer ?? '').trim();
    final theirAnswer = (state.partnerAnswer ?? '').trim();
    final locked = pair == PairState.theirs;
    return CardPair(
      title: state.questionText ?? '',
      partner: partner,
      theirStatus: _waitingFor(pair, mine: false),
      myStatus: _waitingFor(pair, mine: true),
      theirs: !locked && pair != PairState.both
          ? CardPlace(label: 'Waiting for $partner')
          : FlipCard(
              faceUp: !locked,
              back: SealedCard(
                what: Sealed.answer,
                label: '$partner’s answer, locked',
                action: 'Answer to unlock',
                onTap: locked ? answer : null,
              ),
              front: AnswerFace(
                text: theirAnswer,
                onTap: () => readAnswer(
                  context,
                  title: '$partner’s answer',
                  answer: theirAnswer,
                  guessTitle: 'You guessed',
                  guess: state.myGuess,
                ),
              ),
            ),
      mine: myAnswer.isEmpty
          ? YourTurn(
              label: 'Write your answer',
              icon: AppIcons.edit,
              onTap: answer,
            )
          : AnswerFace(
              text: myAnswer,
              onTap: pair == PairState.mine
                  ? answer
                  : () => readAnswer(
                        context,
                        title: 'Your answer',
                        answer: myAnswer,
                        guessTitle: '$partner guessed',
                        guess: state.partnerGuess,
                      ),
            ),
      action: pair == PairState.mine
          ? DeckLink(label: 'Change your answer', onPressed: answer)
          : null,
    );
  }
}

/// Seeing the pair is what settles the card on Home. Nothing to turn over.
void _openOnce(
  BuildContext context,
  WidgetRef ref,
  String id, {
  required bool ready,
}) {
  if (!ready || ref.watch(turnedCardsProvider).contains(id)) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) ref.read(turnedCardsProvider.notifier).turn(id);
  });
}

class _PhotoPair extends ConsumerWidget {
  const _PhotoPair({required this.partner});

  final String partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(todayPhotosPairProvider);
    final photos = value.value;
    final coupleId = ref.watch(activeCoupleIdProvider).value;
    if (photos == null) {
      if (value.hasError && coupleId != null) {
        return _Failed(
          what: 'Today’s photos didn’t load',
          onRetry: () => ref.invalidate(todayPhotosPairProvider),
        );
      }
      return const TableLoading(label: 'Loading today’s photos');
    }
    final pair = photos.pair;
    final id = photoCardId(ref.watch(sharedDayProvider));
    final theirs = photos.theirs;
    _openOnce(context, ref, id,
        ready: pair == PairState.both && theirs != null);

    void open(DailyPhoto photo, {required bool mine}) =>
        showPhoto(context, photo: photo, partner: partner, mine: mine);
    return CardPair(
      title: photos.mine != null
          ? 'A photo from each of you'
          : pair == PairState.theirs
              ? '$partner’s photo is waiting for yours'
              : 'Show $partner something from today',
      partner: partner,
      theirStatus: _waitingFor(pair, mine: false),
      myStatus: photos.mine != null && photos.mine!.reactionEmoji != null
          ? '$partner reacted ${photos.mine!.reactionEmoji}'
          : _waitingFor(pair, mine: true),
      theirs: theirs == null &&
              pair != PairState.theirs &&
              pair != PairState.both
          ? CardPlace(label: 'Waiting for $partner')
          : FlipCard(
              faceUp: theirs != null,
              back: SealedCard(
                what: Sealed.photo,
                label: '$partner’s photo, locked',
                action: pair == PairState.both
                    ? 'Tap to open'
                    : 'Add yours to unlock',
                onTap: pair == PairState.both
                    ? (coupleId == null
                        ? null
                        : () => ref.invalidate(todayPhotosProvider(coupleId)))
                    : () => showAddPhoto(context),
              ),
              front: theirs == null
                  ? const SizedBox.shrink()
                  : PhotoFace(
                      photo: theirs,
                      label: '$partner’s photo',
                      onTap: () => open(theirs, mine: false),
                    ),
            ),
      mine: photos.mine == null
          ? YourTurn(
              label: 'Add your photo',
              icon: AppIcons.camera,
              onTap: () => showAddPhoto(context),
            )
          : PhotoFace(
              photo: photos.mine!,
              label: 'Your photo',
              onTap: () => open(photos.mine!, mine: true),
            ),
    );
  }
}

/// A gentle reminder. Works once every ten minutes.
class _NudgeButton extends ConsumerStatefulWidget {
  const _NudgeButton({required this.partner});

  final String partner;

  @override
  ConsumerState<_NudgeButton> createState() => _NudgeButtonState();
}

class _NudgeButtonState extends ConsumerState<_NudgeButton> {
  static const _rest = Duration(minutes: 10);
  bool _busy = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    final at = DateTime.tryParse(prefs.getString(CacheKeys.nudge(id)) ?? '');
    if (mounted && at != null && DateTime.now().difference(at) < _rest) {
      setState(() => _sent = true);
    }
  }

  Future<void> _nudge() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(connectionRepositoryProvider).sendSignal(id, 'nudge');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          CacheKeys.nudge(id), DateTime.now().toIso8601String());
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      debugPrint('nudge failed: $e');
      if (mounted) {
        notify(context,
            'Reminder not sent. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DeckButton(
        label: _sent ? 'Reminder sent' : 'Remind ${widget.partner}',
        kind: DeckButtonKind.onTable,
        busy: _busy,
        onPressed: _sent ? null : _nudge,
      );
}
