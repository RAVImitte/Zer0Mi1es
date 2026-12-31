import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/card_sheet.dart';
import '../data/supabase_voice_repository.dart';
import '../domain/voice_drop.dart';
import 'providers/voice_providers.dart';

/// Makes a voice note stay for good, or lets it go again.
class VoiceStar extends ConsumerStatefulWidget {
  const VoiceStar({super.key, required this.voice});

  final VoiceDrop voice;

  @override
  ConsumerState<VoiceStar> createState() => _VoiceStarState();
}

class _VoiceStarState extends ConsumerState<VoiceStar>
    with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// What was just tapped, until the saved answer is back.
  bool? _picked;

  bool get _on => _picked ?? widget.voice.starred;

  @override
  void didUpdateWidget(VoiceStar old) {
    super.didUpdateWidget(old);
    if (widget.voice.starred == _picked) _picked = null;
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final on = !_on;
    if (!on && widget.voice.expired) {
      final sure = await confirmOnCard(
        context: context,
        title: 'Let this one go?',
        body: 'It’s older than a day, so without its star it’s gone for good.',
        action: 'Let it go',
        cancel: 'Leave the star',
        danger: true,
      );
      if (!sure || !mounted) return;
    }
    setState(() => _picked = on);
    if (on && !AppMotion.reduced(context)) _pop.forward(from: 0);
    HapticFeedback.lightImpact();
    try {
      await ref.read(voiceRepositoryProvider).star(widget.voice, on: on);
      if (mounted) ref.invalidate(partnerVoicesProvider);
    } catch (e) {
      debugPrint('star not saved: $e');
      if (!mounted) return;
      setState(() => _picked = null);
      notify(context, 'Not saved. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: _on,
    label: 'Star, stays for good',
    excludeSemantics: true,
    onTap: _toggle,
    child: InkResponse(
      onTap: _toggle,
      radius: 26,
      child: SizedBox.square(
        dimension: 48,
        child: AnimatedBuilder(
          animation: _pop,
          builder: (context, child) => Transform.scale(
            scale: 1 + 0.45 * math.sin(_pop.value * math.pi),
            child: Transform.rotate(
              angle: _pop.value * 2 * math.pi / 5,
              child: child,
            ),
          ),
          // White behind it, so gold shows on a yellow card too.
          child: Container(
            margin: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: StarMark(on: _on),
          ),
        ),
      ),
    ),
  );
}

/// A round-cornered star, gold once it is on.
class StarMark extends StatelessWidget {
  const StarMark({super.key, required this.on, this.size = 26});

  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: CustomPaint(size: Size.square(size), painter: _StarPainter(on)),
  );
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.on);

  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset(0, size.height * 0.04));
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final at =
          center +
          Offset.fromDirection(
            i * math.pi / 5 - math.pi / 2,
            size.width * (i.isEven ? 0.46 : 0.23),
          );
      i == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
    }
    star.close();
    canvas
      ..drawPath(star, Paint()..color = on ? AppColors.sun : Colors.white)
      ..drawPath(
        star,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = size.width * 0.1,
      );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.on != on;
}
