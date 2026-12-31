import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../canvas/presentation/card_back.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../../../today/presentation/providers/ritual_providers.dart';
import '../home_copy.dart';
import 'card_hand.dart';
import 'gesture_art.dart';

/// Home's six cards, always in this order so a thumb learns where each one is.
List<HandCard> homeCards({
  required TodayStatus? today,
  required Figure me,
  required Clothes myClothes,
  required bool dressed,
  required Figure partner,
  required Clothes partnerClothes,
  String? theirMood,
  int newVoices = 0,
  int? daysLeft,
  Widget? myPhoto,
}) {
  final love = loveOptions(theirMood);
  final question = pairStatus(
    today?.question,
    opened: today?.questionTurned ?? false,
  );
  final photo = pairStatus(today?.photo, opened: today?.photoTurned ?? false);
  final outfit = outfitStatus(today);
  return [
    HandCard(
      id: 'love',
      label: 'Love',
      status: 'Hold to send',
      hint: 'Kiss, hug or sorry',
      fill: AppColors.red,
      ink: Colors.white,
      choices: love,
      art: love.first.id == 'Hug'
          ? GestureArt(
              type: 'Hug',
              me: me,
              myClothes: myClothes,
              partner: partner,
              partnerClothes: partnerClothes,
            )
          : const CustomPaint(painter: _Hearts(), child: SizedBox.expand()),
    ),
    HandCard(
      id: 'message',
      label: 'Message',
      status: switch (newVoices) {
        0 => 'Hold to pick',
        1 => '1 new voice',
        _ => '$newVoices new voices',
      },
      hint: 'Note, voice, talk or promise',
      fill: AppColors.blush,
      fresh: newVoices > 0,
      choices: messageOptions(newVoices: newVoices),
      art: const CustomPaint(painter: _Envelope(), child: SizedBox.expand()),
    ),
    HandCard(
      id: 'question',
      label: 'Question',
      status: question,
      wantsYou: asksForYou(question),
      art: const CustomPaint(painter: AskingArt(), child: SizedBox.expand()),
    ),
    HandCard(
      id: 'photo',
      label: 'Photo',
      status: photo,
      wantsYou: asksForYou(photo),
      art: photo == 'Open it'
          ? const Center(
              child: AspectRatio(
                aspectRatio: kCardAspect,
                child: CardBack(radius: 9),
              ),
            )
          : myPhoto ??
                const CustomPaint(painter: SnapArt(), child: SizedBox.expand()),
    ),
    HandCard(
      id: 'outfit',
      label: 'Outfit',
      status: outfit,
      wantsYou: asksForYou(outfit),
      art: dressed
          ? CustomPaint(
              painter: FigurePainter(
                figure: me.copyWith(held: HeldThing.nothing, extras: const {}),
                clothes: myClothes,
                crop: const Rect.fromLTWH(70, 130, 140, 168),
              ),
              child: const SizedBox.expand(),
            )
          : FittedBox(child: Icon(AppIcons.outfit, color: AppColors.ink)),
    ),
    HandCard(
      id: 'us',
      label: 'Us',
      status: switch (daysLeft) {
        null || < 1 => 'Memories',
        1 => '1 day to go',
        _ => '$daysLeft days to go',
      },
      art: FittedBox(
        child: SizedBox(
          width: 104,
          height: 66,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: FigureHead(
                  figure: partner,
                  clothes: partnerClothes,
                  mood: FaceMood.happy,
                  size: 66,
                ),
              ),
              Positioned(
                right: 0,
                child: FigureHead(
                  figure: me,
                  clothes: myClothes,
                  mood: FaceMood.happy,
                  size: 66,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ];
}

Paint get _ink => Paint()
  ..color = AppColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = 3
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _shape(Canvas canvas, Path path, Color fill) => canvas
  ..drawPath(path, Paint()..color = fill)
  ..drawPath(path, _ink);

/// Small drawings share one 84 by 66 canvas, scaled to the card.
abstract class CardDrawing extends CustomPainter {
  const CardDrawing();

  void draw(Canvas canvas);

  @override
  void paint(Canvas canvas, Size size) {
    final fit = applyBoxFit(BoxFit.contain, const Size(84, 66), size);
    final scale = fit.destination.width / 84;
    canvas
      ..save()
      ..translate((size.width - 84 * scale) / 2, (size.height - 66 * scale) / 2)
      ..scale(scale);
    draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CardDrawing old) => false;
}

class _Hearts extends CardDrawing {
  const _Hearts();

  @override
  void draw(Canvas canvas) {
    void heart(double x, double y, double r, double turn, Color fill) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(turn);
      _shape(canvas, heartPath(Offset.zero, r), fill);
      canvas.restore();
    }

    heart(29, 29, 20, -0.24, AppColors.blush);
    heart(54, 39, 21, 0.2, Colors.white);
  }
}

class _Envelope extends CardDrawing {
  const _Envelope();

  @override
  void draw(Canvas canvas) {
    canvas
      ..translate(42, 33)
      ..rotate(-0.07)
      ..translate(-42, -33);
    _shape(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(8, 10, 68, 47),
          const Radius.circular(8),
        ),
      ),
      Colors.white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(11, 14)
        ..lineTo(42, 37)
        ..lineTo(73, 14),
      _ink,
    );
    _shape(canvas, heartPath(const Offset(42, 37), 10), AppColors.red);
  }
}

class AskingArt extends CardDrawing {
  const AskingArt();

  @override
  void draw(Canvas canvas) {
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(12, 5, 60, 46),
          const Radius.circular(19),
        ),
      );
    final tail = Path()
      ..moveTo(25, 46)
      ..lineTo(21, 62)
      ..lineTo(42, 49)
      ..close();
    _shape(
      canvas,
      Path.combine(PathOperation.union, bubble, tail),
      AppColors.morning,
    );
    canvas
      ..drawPath(
        Path()
          ..moveTo(34, 22)
          ..cubicTo(34, 10, 52, 11, 50, 22)
          ..cubicTo(49, 28, 42, 27, 42, 34),
        _ink..strokeWidth = 5,
      )
      ..drawCircle(const Offset(42, 42.5), 3, Paint()..color = AppColors.ink);
  }
}

class SnapArt extends CardDrawing {
  const SnapArt();

  @override
  void draw(Canvas canvas) {
    canvas
      ..translate(42, 33)
      ..rotate(0.08)
      ..translate(-42, -33);
    _shape(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(15, 3, 54, 60),
          const Radius.circular(6),
        ),
      ),
      Colors.white,
    );
    const view = Rect.fromLTWH(21, 9, 42, 38);
    canvas
      ..save()
      ..clipRect(view)
      ..drawRect(view, Paint()..color = AppColors.afternoon)
      ..drawCircle(const Offset(52, 19), 6, Paint()..color = AppColors.sun)
      ..drawOval(
        const Rect.fromLTWH(10, 32, 44, 34),
        Paint()..color = AppColors.mint,
      )
      ..drawOval(
        const Rect.fromLTWH(38, 36, 40, 30),
        Paint()..color = const Color(0xFF9FD8B4),
      )
      ..restore()
      ..drawRect(view, _ink..strokeWidth = 2.5);
  }
}
