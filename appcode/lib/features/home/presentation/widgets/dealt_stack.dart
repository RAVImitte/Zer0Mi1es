import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/deck_button.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../box/box_art.dart';
import '../../../canvas/presentation/card_back.dart';

@immutable
class DealtCard {
  const DealtCard({
    required this.id,
    required this.title,
    this.body,
    this.art,
    this.time,
    this.keep = false,
  });

  final String id;
  final String title;
  final String? body;
  final Widget? art;
  final String? time;

  /// Goes into the box when it is swiped away.
  final bool keep;
}

/// Cards handed to you one at a time. Swipe one in any direction to put it
/// away. Notes and voice messages slide into the box, the rest fly off.
class DealtStack extends StatefulWidget {
  const DealtStack({
    super.key,
    required this.title,
    required this.cards,
    required this.onAway,
    this.onAllAway,
    this.lastHint,
    this.skipLabel = 'Put them all away',
  });

  final String title;
  final List<DealtCard> cards;
  final ValueChanged<DealtCard> onAway;

  /// Offered while there is more than one card left.
  final VoidCallback? onAllAway;
  final String skipLabel;

  /// Said under the last card.
  final String? lastHint;

  @override
  State<DealtStack> createState() => _DealtStackState();
}

class _DealtStackState extends State<DealtStack> with TickerProviderStateMixin {
  final _cardKey = GlobalKey();
  final _boxKey = GlobalKey();
  late final _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  final _gone = <String>{};
  Offset _drag = Offset.zero;
  Offset _backFrom = Offset.zero;
  DealtCard? _leaving;
  Offset _to = Offset.zero;

  @override
  void initState() {
    super.initState();
    _back.addListener(
      () => setState(
        () => _drag = Offset.lerp(
          _backFrom,
          Offset.zero,
          Curves.easeOutBack.transform(_back.value),
        )!,
      ),
    );
  }

  @override
  void dispose() {
    _leave.dispose();
    _back.dispose();
    super.dispose();
  }

  List<DealtCard> get _left => [
    for (final card in widget.cards)
      if (!_gone.contains(card.id)) card,
  ];

  void _let(DragEndDetails end) {
    final speed = end.velocity.pixelsPerSecond;
    if (_drag.distance > 84 || speed.distance > 650) {
      final way = speed.distance > 650 ? speed : _drag;
      _putAway(way / way.distance);
    } else {
      _backFrom = _drag;
      _back.forward(from: 0);
    }
  }

  Future<void> _putAway(Offset way) async {
    if (_leaving != null || _left.isEmpty) return;
    final card = _left.first;
    _back.stop();
    HapticFeedback.lightImpact();
    if (!AppMotion.reduced(context)) {
      final at = _cardKey.currentContext?.findRenderObject() as RenderBox?;
      final box = _boxKey.currentContext?.findRenderObject() as RenderBox?;
      _to = card.keep && at != null && box != null
          ? at.globalToLocal(
                  box.localToGlobal(box.size.topCenter(const Offset(0, 26))),
                ) -
                at.size.center(Offset.zero)
          : way * 900;
      setState(() => _leaving = card);
      _leave.duration = Duration(milliseconds: card.keep ? 720 : 380);
      await _leave.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
    }
    if (card.keep) HapticFeedback.mediumImpact();
    setState(() {
      _gone.add(card.id);
      _leaving = null;
      _drag = Offset.zero;
      _leave.value = 0;
    });
    widget.onAway(card);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final left = _left;
    if (left.isEmpty) return const SizedBox.shrink();
    final top = left.first;
    final behind = left.length - 1;
    final box = widget.cards.any((card) => card.keep);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: text.headlineMedium?.copyWith(color: Colors.white),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 20,
                  ),
                  child: AspectRatio(
                    key: _cardKey,
                    aspectRatio: kCardAspect,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = behind.clamp(0, 3); i > 1; i--)
                          Transform.translate(
                            offset: Offset(3.0 * i, 2.0 * i),
                            child: Transform.rotate(
                              angle: 0.05 * i,
                              child: const CardBack(radius: AppRadii.card),
                            ),
                          ),
                        if (behind > 0)
                          ExcludeSemantics(
                            child: IgnorePointer(
                              child: Transform.rotate(
                                angle: _leaving == null ? 0.05 : 0,
                                child: _Face(
                                  key: ValueKey(left[1].id),
                                  card: left[1],
                                ),
                              ),
                            ),
                          ),
                        _moving(top),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (box)
            Center(
              child: SizedBox(
                key: _boxKey,
                height: 84,
                child: AnimatedBuilder(
                  animation: _leave,
                  builder: (context, _) => Opacity(
                    opacity: top.keep ? 1 : 0.35,
                    child: _box(_leaving?.keep ?? false ? _leave.value : 0),
                  ),
                ),
              ),
            ),
          // The hint is also a button, for anyone who can't swipe.
          DeckLink(
            label: top.keep
                ? 'Swipe to keep it in your box'
                : behind == 0 && widget.lastHint != null
                ? widget.lastHint!
                : 'Swipe the card away',
            light: true,
            onPressed: () => _putAway(const Offset(-1, 0.1)),
          ),
          if (behind > 0 && widget.onAllAway != null)
            DeckLink(
              label: widget.skipLabel,
              light: true,
              onPressed: widget.onAllAway,
            )
          else
            const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _box(double t) {
    final open = Curves.easeOut.transform((t / 0.35).clamp(0, 1)) -
        Curves.easeIn.transform(((t - 0.76) / 0.16).clamp(0, 1));
    // A small gulp as the lid shuts.
    final gulp = math.sin(((t - 0.8) / 0.2).clamp(0, 1) * math.pi);
    return Transform.scale(
      scaleX: 1 + 0.1 * gulp,
      scaleY: 1 - 0.12 * gulp,
      alignment: Alignment.bottomCenter,
      child: BoxArt(open: open, size: 104),
    );
  }

  Widget _moving(DealtCard card) => AnimatedBuilder(
    animation: _leave,
    child: Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Put it away'): () =>
            _putAway(const Offset(-1, 0)),
      },
      child: GestureDetector(
        onPanStart: (_) => _back.stop(),
        onPanUpdate: (move) {
          if (_leaving == null) setState(() => _drag += move.delta);
        },
        onPanEnd: _let,
        onPanCancel: () => _let(DragEndDetails()),
        child: _Face(key: ValueKey(card.id), card: card),
      ),
    ),
    builder: (context, child) {
      final t = _leave.value;
      final keep = _leaving?.keep ?? false;
      // Into the box: shrink while still in the air, then drop in.
      final go = keep
          ? Curves.easeInOutCubic.transform((t / 0.78).clamp(0, 1))
          : Curves.easeIn.transform(t);
      final at = Offset.lerp(_drag, _to, go)! -
          (keep ? Offset(0, 46 * math.sin(go * math.pi)) : Offset.zero);
      return Transform.translate(
        offset: _leaving == null ? _drag : at,
        child: Transform.rotate(
          angle: (_drag.dx / 900).clamp(-0.3, 0.3) * (1 - go),
          child: Transform.scale(
            scale: keep ? 1 - 0.86 * go : 1,
            child: Opacity(
              opacity: keep ? 1 - ((go - 0.9) / 0.1).clamp(0.0, 1.0) : 1,
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

class _Face extends StatelessWidget {
  const _Face({super.key, required this.card});

  final DealtCard card;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox.expand(
      child: PlayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              card.title,
              style: text.headlineMedium?.copyWith(color: AppColors.red),
            ),
            if (card.time != null) ...[
              const SizedBox(height: 4),
              Text(
                card.time!,
                style: text.labelSmall?.copyWith(color: AppColors.inkSoft),
              ),
            ],
            const SizedBox(height: 12),
            if (card.body != null)
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    card.body!,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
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
