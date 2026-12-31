import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/partner_scene.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../connection/domain/love_drop_message.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import 'providers/couple_state.dart';

const kMoods = ['Happy', 'Excited', 'Tired', 'Sad', 'Angry', 'Devastated'];

sealed class MyChoice {}

class MyMood extends MyChoice {
  MyMood(this.mood);
  final String mood;
}

class MySleep extends MyChoice {}

class MyOutfit extends MyChoice {}

/// Everything about you today: mood first, because it changes most.
Future<MyChoice?> showMySheet(
  BuildContext context, {
  required Figure figure,
  required Clothes clothes,
  required String partnerName,
  required bool asleep,
  String? mood,
}) {
  final selected = mood == 'Overwhelmed' ? 'Angry' : mood;
  return showCardSheet<MyChoice>(
    context: context,
    title: 'How are you?',
    body: '$partnerName sees this next to you.',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 20) / 3;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final mood in kMoods)
                  SizedBox(
                    width: width,
                    child: ChoiceCard(
                      label: mood,
                      selected: mood == selected,
                      onTap: () => Navigator.pop(context, MyMood(mood)),
                      child: FigureHead(
                        figure: figure,
                        clothes: clothes,
                        mood: faceForMood(mood),
                        size: 78,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        DeckButton(
          label: 'Change your outfit',
          icon: AppIcons.outfit,
          kind: DeckButtonKind.onStock,
          onPressed: () => Navigator.pop(context, MyOutfit()),
        ),
        const SizedBox(height: 10),
        DeckButton(
          label: asleep ? 'Say good morning' : 'Say good night',
          icon: asleep ? AppIcons.wake : AppIcons.sleep,
          kind: DeckButtonKind.onStock,
          onPressed: () => Navigator.pop(context, MySleep()),
        ),
      ],
    ),
  );
}

/// A closer look at the partner.
Future<void> showPartnerSheet(
  BuildContext context, {
  required String name,
  required Figure figure,
  required Clothes clothes,
  required bool dressed,
  required FaceMood face,
  required PartnerScene scene,
  String? mood,
  String? when,
  SeatNote? note,
}) => showCardSheet<void>(
  context: context,
  title: name,
  body: when,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    Widget fact(IconData icon, String words) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: AppColors.red),
          const SizedBox(width: 12),
          Expanded(child: Text(words, style: text.bodyLarge)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.handCard),
          child: Container(
            height: 270,
            color: sceneLight(scene),
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: FigurePainter(
                  figure: figure,
                  clothes: clothes,
                  mood: face,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        fact(AppIcons.mood, mood ?? 'No mood set'),
        fact(AppIcons.outfit, dressed ? clothes.words : 'No outfit yet today'),
        if (note != null)
          fact(
            AppIcons.chat,
            [
              if ((note.emoji ?? '').isNotEmpty) note.emoji!,
              note.text,
            ].join(' '),
          ),
      ],
    );
  },
);

/// A small card that can be chosen. Selection is shown by fill and outline.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.sun : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.handCard),
        side: BorderSide(
          color: selected ? AppColors.ink : AppColors.stockShade,
          width: selected ? 3 : 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              child,
              const SizedBox(height: 6),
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
      ),
    ),
  );
}

typedef NoteDraft = ({String text, String emoji});

const _noteEmoji = [
  '💌',
  '❤️',
  '🥰',
  '😘',
  '🌙',
  '⭐',
  '🌸',
  '🤗',
  '🥺',
  '✨',
  '💭',
];

/// The sheet stays open until the note is really sent, so a lost connection
/// never costs anyone their words.
Future<void> writeNote(
  BuildContext context,
  String partnerName, {
  required Future<bool> Function(NoteDraft note) onSend,
}) => showCardSheet<void>(
  context: context,
  title: 'Note to $partnerName',
  body: 'It shows above your head for 8 hours.',
  pinned: true,
  builder: (context) => _NoteForm(onSend: onSend),
);

class _NoteForm extends StatefulWidget {
  const _NoteForm({required this.onSend});

  final Future<bool> Function(NoteDraft note) onSend;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  final _text = TextEditingController();
  String _emoji = _noteEmoji.first;
  bool _busy = false;
  bool _failed = false;

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final sent = await widget.onSend((text: _text.text.trim(), emoji: _emoji));
    if (!mounted) return;
    if (sent) {
      Navigator.pop(context);
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _text.text.trim().isNotEmpty;
    return SheetForm(
      footer: DeckButton(
        label: 'Send note',
        busy: _busy,
        onPressed: ready ? _send : null,
      ),
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            buildCounter: quietCounter,
            minLines: 3,
            maxLines: 4,
            maxLength: kLoveNoteMaxChars,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Your note',
              errorText: _failed
                  ? 'Not sent. Check your connection and try again.'
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final emoji in _noteEmoji)
                  Semantics(
                    button: true,
                    selected: emoji == _emoji,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.field),
                      onTap: () => setState(() => _emoji = emoji),
                      child: Container(
                        width: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: emoji == _emoji ? AppColors.sun : null,
                          borderRadius: BorderRadius.circular(AppRadii.field),
                        ),
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<String?> askToTalk(BuildContext context, String partnerName) =>
    showCardSheet<String>(
      context: context,
      title: 'Ask $partnerName to talk',
      body: 'This only asks. You place the call yourselves.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, type, icon) in [
            ('Ask to text', 'text', AppIcons.chat),
            ('Ask for a call', 'call', AppIcons.call),
            ('Ask for a video call', 'video_call', AppIcons.video),
          ]) ...[
            DeckButton(
              label: label,
              icon: icon,
              kind: DeckButtonKind.onStock,
              onPressed: () => Navigator.pop(context, type),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );

/// After saying okay, get to the real conversation.
Future<void> openTalkApps(BuildContext context, String type) {
  final options = [
    ('Open Messages', 'sms:', AppIcons.chat),
    if (type != 'text') ('Open Phone', 'tel:', AppIcons.call),
    if (type == 'video_call' && Platform.isIOS)
      ('Open FaceTime', 'facetime:', AppIcons.video),
  ];
  return showCardSheet<void>(
    context: context,
    title: 'Start talking',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, uri, icon) in options) ...[
          DeckButton(
            label: label,
            icon: icon,
            kind: DeckButtonKind.onStock,
            onPressed: () async {
              Navigator.pop(sheet);
              var opened = false;
              try {
                opened = await launchUrl(Uri.parse(uri));
              } catch (_) {}
              if (!opened && context.mounted) {
                notify(
                  context,
                  'That app didn’t open. Try it from your phone.',
                );
              }
            },
          ),
          const SizedBox(height: 10),
        ],
        DeckLink(
          label: 'Stay here',
          onStock: true,
          onPressed: () => Navigator.pop(sheet),
        ),
      ],
    ),
  );
}

/// Full note, with a way to put it away.
Future<bool> readNote(
  BuildContext context, {
  required String title,
  required String text,
  String? emoji,
}) async {
  final away = await showCardSheet<bool>(
    context: context,
    title: title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          [if ((emoji ?? '').isNotEmpty) emoji!, text].join(' '),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w500,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 22),
        DeckButton(
          label: 'Leave it up',
          onPressed: () => Navigator.pop(context, false),
        ),
        const SizedBox(height: 10),
        DeckButton(
          label: 'Put it away',
          kind: DeckButtonKind.onStock,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return away ?? false;
}
