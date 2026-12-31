import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/widgets/card_sheet.dart';
import '../../core/widgets/deck_button.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../today/presentation/providers/today_signal.dart';
import '../today/presentation/widgets/photo_sheets.dart';
import 'meeting.dart';
import 'meeting_repository.dart';

/// Your favourite photo of a visit, a few words, or both. True once saved.
Future<bool> showMeetingForm(
  BuildContext context, {
  required DateTime metOn,
  required DateTime lastDay,
  MeetingPage? mine,
}) async =>
    await showCardSheet<bool>(
      context: context,
      title: 'Your favourite moment',
      body: 'One photo and a line from you. Your partner adds theirs.',
      pinned: true,
      builder: (_) =>
          _MeetingForm(metOn: metOn, lastDay: lastDay, mine: mine),
    ) ??
    false;

class _MeetingForm extends ConsumerStatefulWidget {
  const _MeetingForm({
    required this.metOn,
    required this.lastDay,
    this.mine,
  });

  final DateTime metOn;
  final DateTime lastDay;
  final MeetingPage? mine;

  @override
  ConsumerState<_MeetingForm> createState() => _MeetingFormState();
}

class _MeetingFormState extends ConsumerState<_MeetingForm> {
  late final _words = TextEditingController(text: widget.mine?.words);
  File? _file;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _problem = null);
    final (file, problem) = await pickPhoto(source);
    if (!mounted) return;
    setState(() {
      _file = file ?? _file;
      _problem = problem;
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final id = await ref.read(activeCoupleIdProvider.future);
      if (id == null || !mounted) return;
      final words = _words.text.trim();
      await ref.read(meetingRepositoryProvider).keep(
        id,
        metOn: widget.metOn,
        lastDay: widget.lastDay,
        photo: _file,
        oldPhoto: widget.mine?.photo,
        words: words.isEmpty ? null : words,
      );
      unawaited(HapticFeedback.mediumImpact());
      unawaited(tellPartner(ref));
      ref.invalidate(meetingsProvider);
      await ref.read(meetingsProvider.future);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('meeting not saved: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = 'Not saved. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Saving needs it, so it must be here before anyone taps.
    ref.watch(activeCoupleIdProvider);
    final file = _file;
    final old = widget.mine?.photo;
    final pictured = file != null || old != null;
    final ready = pictured || _words.text.trim().isNotEmpty;
    return SheetForm(
      footer: DeckButton(
        label: 'Save to our memories',
        busy: _busy,
        onPressed: ready ? _save : null,
      ),
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pictured) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: SizedBox(
                height: (room - 290).clamp(120.0, 280.0),
                child: file != null
                    ? Image.file(
                        file,
                        fit: BoxFit.cover,
                        semanticLabel: 'Your photo',
                      )
                    : ColoredBox(
                        color: AppColors.table,
                        child: PrivatePhoto(path: old!, width: 320),
                      ),
              ),
            ),
            DeckLink(
              label: 'Choose another photo',
              onStock: true,
              onPressed: _busy ? null : () => _pick(ImageSource.gallery),
            ),
          ] else
            Row(
              children: [
                for (final (i, (label, icon, source)) in [
                  ('Choose a photo', AppIcons.image, ImageSource.gallery),
                  ('Take one', AppIcons.camera, ImageSource.camera),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _Source(
                      label: label,
                      icon: icon,
                      onTap: () => _pick(source),
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _words,
            maxLength: 140,
            minLines: 1,
            maxLines: 3,
            buildCounter: quietCounter,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'The best bit',
              hintText: 'Pancakes at 2 am',
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 12),
            Text(
              _problem!,
              style: text.labelMedium?.copyWith(color: AppColors.red),
            ),
          ],
        ],
      ),
    );
  }
}

class _Source extends StatelessWidget {
  const _Source({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: AppColors.morning,
      borderRadius: BorderRadius.circular(AppRadii.handCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 22),
          child: Column(
            children: [
              Icon(icon, size: 34, color: AppColors.ink),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
