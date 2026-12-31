import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../../core/widgets/table_page.dart';
import '../providers/partner_status_provider.dart';

String talkRequestText(String name, String type) => switch (type) {
      'call' => '$name wants to call',
      'video_call' => '$name wants to video chat',
      _ => '$name wants to text',
    };

String talkReplyText(String name, String status) => switch (status) {
      'pending' => 'Waiting for $name to answer',
      'yes' => '$name said okay',
      'soon' || 'give_me_10' => '$name will be free in a bit',
      'tonight' => '$name said tonight',
      _ => '$name can’t right now',
    };

/// A talk request, or the answer to yours.
class TalkStrip extends StatelessWidget {
  const TalkStrip({
    super.key,
    required this.talk,
    required this.partnerName,
    required this.onReply,
    required this.onHide,
  });

  final TalkSignal talk;
  final String partnerName;
  final ValueChanged<String> onReply;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (talk.fromMe) {
      return Semantics(
        liveRegion: true,
        child: PlayCard(
          radius: AppRadii.control,
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(talkReplyText(partnerName, talk.status),
                    style: text.labelMedium),
              ),
              TableIconButton(
                icon: AppIcons.close,
                label: 'Hide this',
                color: AppColors.ink,
                onPressed: onHide,
              ),
            ],
          ),
        ),
      );
    }
    return Semantics(
      liveRegion: true,
      child: PlayCard(
        radius: AppRadii.control,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(talkRequestText(partnerName, talk.type),
                style: text.labelLarge),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, (label, status)) in const [
                  ('Okay', 'yes'),
                  ('In a bit', 'soon'),
                  ('Tonight', 'tonight'),
                  ('Not now', 'not_now'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _Reply(
                      label: label,
                      main: i == 0,
                      onTap: () => onReply(status),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Reply extends StatelessWidget {
  const _Reply({required this.label, required this.main, required this.onTap});

  final String label;
  final bool main;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: main ? AppColors.sun : AppColors.stockShade,
          borderRadius: BorderRadius.circular(AppRadii.field),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        style: Theme.of(context).textTheme.labelMedium),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
