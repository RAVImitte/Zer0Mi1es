import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/card_sheet.dart';
import '../../../../core/widgets/deck_button.dart';
import '../../../../core/widgets/table_page.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../../daily_question/data/supabase_question_repository.dart';
import '../../../daily_question/domain/daily_question_state.dart';
import '../../../daily_question/domain/question_repository.dart';
import '../../../daily_question/presentation/providers/question_providers.dart';
import '../../../figure/domain/looks.dart';
import '../providers/today_signal.dart';

Future<void> readAnswer(
  BuildContext context, {
  required String title,
  required String answer,
  required String guessTitle,
  String? guess,
}) => showCardSheet<void>(
  context: context,
  title: title,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(answer, style: text.bodyLarge),
        if ((guess ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(guessTitle, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(
            guess!.trim(),
            style: text.bodyLarge?.copyWith(color: AppColors.inkSoft),
          ),
        ],
      ],
    );
  },
);

Future<void> showAnswerSheet(
  BuildContext context,
  DailyQuestionState state,
  String partner, {
  Pronouns they = Pronouns.they,
}) => showCardSheet<void>(
  context: context,
  title: state.questionText ?? 'Today’s question',
  body: 'Hidden from $partner until ${they.subject} answer${they.verb} too.',
  pinned: true,
  builder: (context) => _AnswerForm(state: state, partner: partner),
);

class _AnswerForm extends ConsumerStatefulWidget {
  const _AnswerForm({required this.state, required this.partner});

  final DailyQuestionState state;
  final String partner;

  @override
  ConsumerState<_AnswerForm> createState() => _AnswerFormState();
}

class _AnswerFormState extends ConsumerState<_AnswerForm> {
  late final _answer = TextEditingController(text: widget.state.myAnswer);
  late final _guess = TextEditingController(text: widget.state.myGuess);
  bool _busy = false;
  bool _failed = false;

  bool get _editing => (widget.state.myAnswer ?? '').trim().isNotEmpty;

  @override
  void dispose() {
    _answer.dispose();
    _guess.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final repo = ref.read(questionRepositoryProvider);
      final id = widget.state.connectionId!;
      final answer = _answer.text.trim();
      final guess = _guess.text.trim();
      await (_editing
          ? repo.editAnswer(id, answer, guess)
          : repo.submitAnswer(id, answer, guess));
      unawaited(tellPartner(ref));
      ref.invalidate(dailyQuestionStateProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('answer failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SheetForm(
    footer: DeckButton(
      label: 'Save your answer',
      busy: _busy,
      onPressed: _answer.text.trim().isEmpty ? null : _save,
    ),
    builder: (context, room) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _answer,
          autofocus: true,
          buildCounter: quietCounter,
          minLines: 3,
          maxLines: 6,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Your answer',
            alignLabelWithHint: true,
            errorText: _failed
                ? 'Not saved. Check your connection and try again.'
                : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _guess,
          buildCounter: quietCounter,
          maxLines: 2,
          minLines: 1,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Guess ${widget.partner}’s answer (optional)',
          ),
        ),
      ],
    ),
  );
}

Future<void> showTomorrowSheet(BuildContext context, String partner) =>
    showCardSheet<void>(
      context: context,
      title: 'Tomorrow’s question',
      pinned: true,
      builder: (context) => _TomorrowForm(partner: partner),
    );

class _TomorrowForm extends ConsumerStatefulWidget {
  const _TomorrowForm({required this.partner});

  final String partner;

  @override
  ConsumerState<_TomorrowForm> createState() => _TomorrowFormState();
}

class _TomorrowFormState extends ConsumerState<_TomorrowForm> {
  final _text = TextEditingController();
  bool _loading = true;
  bool _taken = false;
  bool _loadFailed = false;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final id = ref.read(activeCoupleIdProvider).value;
      final existing = id == null
          ? null
          : await ref.read(questionRepositoryProvider).tomorrowsQuestion(id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _taken = existing != null && !existing.mine;
        if (existing != null && existing.mine) _text.text = existing.text;
      });
    } catch (e) {
      debugPrint('tomorrow failed: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _save() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(questionRepositoryProvider)
          .scheduleQuestionForTomorrow(id, _text.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      notify(context, 'Saved for tomorrow.');
    } on TomorrowTaken {
      if (mounted) {
        setState(() {
          _busy = false;
          _taken = true;
        });
      }
    } catch (e) {
      debugPrint('schedule failed: $e');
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
    if (_loading) {
      return SheetForm(
        builder: (_, _) => const TableLoading(label: 'Checking tomorrow'),
      );
    }
    if (_taken) {
      return SheetForm(
        builder: (_, _) => Text(
          '${widget.partner} already wrote this one. You’ll see it tomorrow.',
          style: text.bodyLarge,
        ),
      );
    }
    if (_loadFailed) {
      return SheetForm(
        footer: DeckButton(label: 'Try again', onPressed: _load),
        builder: (_, _) =>
            Text('Couldn’t check tomorrow’s question.', style: text.bodyLarge),
      );
    }
    return SheetForm(
      footer: DeckButton(
        label: 'Save for tomorrow',
        busy: _busy,
        onPressed: _text.text.trim().isEmpty ? null : _save,
      ),
      builder: (context, room) => TextField(
        controller: _text,
        autofocus: true,
        buildCounter: quietCounter,
        minLines: 2,
        maxLines: 4,
        maxLength: 160,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Your question for both of you',
          alignLabelWithHint: true,
          errorText: _failed
              ? 'Not saved. Check your connection and try again.'
              : null,
        ),
      ),
    );
  }
}
