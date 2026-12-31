import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/deck_button.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../canvas/presentation/card_back.dart';

@immutable
class DealtCard {
  const DealtCard({required this.title, this.body, this.art, this.time});

  final String title;
  final String? body;
  final Widget? art;
  final String? time;
}

/// Cards handed to you one at a time. Used for what a partner left, and for
/// the first look around.
class DealtStack extends StatefulWidget {
  const DealtStack({
    super.key,
    required this.title,
    required this.cards,
    required this.doneLabel,
    required this.onDone,
  });

  final String title;
  final List<DealtCard> cards;
  final String doneLabel;
  final VoidCallback onDone;

  @override
  State<DealtStack> createState() => _DealtStackState();
}

class _DealtStackState extends State<DealtStack> {
  int _at = 0;

  void _next() {
    if (_at >= widget.cards.length - 1) {
      widget.onDone();
    } else {
      setState(() => _at++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final left = widget.cards.length - _at - 1;
    final reduced = AppMotion.reduced(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(widget.title,
                style: text.headlineMedium?.copyWith(color: AppColors.onTable)),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                  child: AspectRatio(
                    aspectRatio: kCardAspect,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = left.clamp(0, 3); i > 0; i--)
                          Transform.translate(
                            offset: Offset(3.0 * i, 2.0 * i),
                            child: Transform.rotate(
                              angle: 0.05 * i,
                              child: const CardBack(radius: AppRadii.card),
                            ),
                          ),
                        AnimatedSwitcher(
                          duration:
                              reduced ? Duration.zero : AppMotion.base * 1.4,
                          switchInCurve: AppMotion.curve,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) {
                            final leaving = child.key != ValueKey(_at);
                            return SlideTransition(
                              position: Tween(
                                begin: leaving
                                    ? const Offset(-1.3, 0.1)
                                    : const Offset(0.04, 0.02),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            );
                          },
                          child: _Face(
                              key: ValueKey(_at), card: widget.cards[_at]),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          DeckButton(
            label: left == 0 ? widget.doneLabel : 'Next',
            onPressed: _next,
          ),
          if (left > 0)
            DeckLink(label: 'Skip the rest', onPressed: widget.onDone)
          else
            const SizedBox(height: 48),
        ],
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({super.key, required this.card});

  final DealtCard card;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox.expand(
      child: PlayCard(
        angle: -0.035,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.title,
                style: text.headlineMedium?.copyWith(color: AppColors.red)),
            if (card.time != null) ...[
              const SizedBox(height: 4),
              Text(card.time!,
                  style:
                      text.labelSmall?.copyWith(color: AppColors.inkSoft)),
            ],
            const SizedBox(height: 12),
            if (card.body != null)
              Flexible(
                child: SingleChildScrollView(
                  child: Text(card.body!,
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w500, height: 1.3)),
                ),
              ),
            if (card.art != null)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: card.art,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
