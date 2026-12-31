import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../figure/presentation/figure_painter.dart' show heartPath;
import 'pet.dart';
import 'pet_painter.dart';
import 'pet_pose.dart';

/// The pet, breathing. Tap it and it jumps.
class LivePet extends StatefulWidget {
  const LivePet({super.key, required this.pet});

  final Pet pet;

  @override
  State<LivePet> createState() => _LivePetState();
}

class _LivePetState extends State<LivePet> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final now = elapsed.inMicroseconds / 1e6;
      // Breathing does not need every frame.
      if (now - _time.value >= 1 / 30) _time.value = now;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moves = AppMotion.idle && !AppMotion.reduced(context);
    if (moves && !_ticker.isActive) _ticker.start();
    if (!moves && _ticker.isActive) _ticker.stop();
  }

  @override
  void didUpdateWidget(LivePet old) {
    super.didUpdateWidget(old);
    if (widget.pet.bowl > old.pet.bowl) _hop();
  }

  void _hop() {
    if (!AppMotion.reduced(context)) _jump.forward(from: 0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _jump.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    return Semantics(
      button: true,
      label: 'Pet ${pet.name}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          _hop();
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_time, _jump]),
          builder: (context, _) {
            final p = _jump.value;
            return CustomPaint(
              foregroundPainter: _Hearts(p),
              painter: PetPainter(
                kind: pet.kind,
                stage: pet.stage,
                mood: _jump.isAnimating ? PetMood.happy : pet.mood,
                time: _time.value,
                pose: _jump.isAnimating
                    ? PetPose(
                        hop: 13 * math.sin(p * math.pi * 3).abs() * (1 - p),
                        awake: true,
                      )
                    : const PetPose(),
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }
}

class _Hearts extends CustomPainter {
  const _Hearts(this.p);

  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0 || p >= 1) return;
    for (var i = 0; i < 4; i++) {
      final life = (p * 1.4 - i * 0.12).clamp(0.0, 1.0);
      if (life <= 0 || life >= 1) continue;
      canvas.drawPath(
        heartPath(
          Offset(
            size.width * (0.5 + (i - 1.5) * 0.13) + 5 * math.sin(life * 6 + i),
            size.height * (0.42 - 0.34 * life),
          ),
          7.0 + i % 2 * 3,
        ),
        Paint()
          ..color = (i.isEven ? AppColors.red : AppColors.blush)
              .withValues(alpha: math.sin(life * math.pi)),
      );
    }
  }

  @override
  bool shouldRepaint(_Hearts old) => old.p != p;
}
