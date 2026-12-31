import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../../../meetings/meeting.dart';
import '../../../streaks/streak.dart';
import '../../../today/presentation/providers/ritual_providers.dart';
import '../home_copy.dart';
import 'card_drawing.dart';
import 'card_hand.dart';
import 'gesture_art.dart';
import 'stage_art.dart';

/// Home's six cards, always in this order so a thumb learns where each one is.
List<HandCard> homeCards({
  required TodayStatus? today,
  required Figure me,
  required Clothes myClothes,
  required Figure partner,
  required Clothes partnerClothes,
  String? theirMood,
  int newVoices = 0,
  int? daysLeft,
  VisitStage visit = VisitStage.planned,
  Widget? myPhoto,
  Widget? theirPhoto,
  Streaks? streaks,
}) {
  final love = loveOptions(theirMood);
  final question = pairStage(
    today?.question,
    opened: today?.questionTurned ?? false,
  );
  final photo = pairStage(today?.photo, opened: today?.photoTurned ?? false);
  final outfit = outfitStage(today);
  final theyPicked =
      today?.outfit == PairState.theirs || today?.outfit == PairState.both;
  return [
    HandCard(
      id: 'love',
      label: 'Love',
      status: 'Pull up',
      hint: 'Kiss, hug, sorry or promise',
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
        0 => 'Pull up',
        _ => '$newVoices new',
      },
      hint: 'Note, voice, draw or talk',
      fill: AppColors.blush,
      fresh: newVoices > 0,
      choices: messageOptions(newVoices: newVoices),
      art: const CustomPaint(painter: _Envelope(), child: SizedBox.expand()),
    ),
    HandCard(
      id: 'question',
      label: 'Question',
      status: question.words,
      stage: question,
      streak: streakNow(streaks?.question ?? 0, today?.question),
      art: QuestionArt(stage: question),
    ),
    HandCard(
      id: 'photo',
      label: 'Photo',
      status: photo.words,
      stage: photo,
      streak: streakNow(streaks?.photo ?? 0, today?.photo),
      art: PhotoArt(stage: photo, mine: myPhoto, theirs: theirPhoto),
    ),
    HandCard(
      id: 'outfit',
      label: 'Outfit',
      status: outfitStatus(today),
      stage: outfit,
      streak: streakNow(streaks?.outfit ?? 0, today?.outfit),
      art: OutfitArt(
        stage: outfit,
        me: me,
        mine: myClothes,
        partner: partner,
        theirs: theyPicked ? partnerClothes : null,
      ),
    ),
    HandCard(
      id: 'us',
      label: 'Us',
      status: switch ((visit, daysLeft)) {
        (VisitStage.ask, _) => 'You met!',
        (VisitStage.together, _) => 'Together',
        (_, null || < 1) => 'Memories',
        (_, 1) => '1 day',
        _ => '$daysLeft days',
      },
      fresh: visit == VisitStage.ask,
      fill: visit == VisitStage.ask ? AppColors.sun : AppColors.stock,
      art: FittedBox(
        child: SizedBox(
          width: 104,
          height: 66,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: FigureHead(
                  figure: me.copyWith(held: HeldThing.nothing),
                  clothes: myClothes,
                  mood: FaceMood.happy,
                  size: 66,
                ),
              ),
              Positioned(
                right: 0,
                child: FigureHead(
                  figure: partner.copyWith(held: HeldThing.nothing),
                  clothes: partnerClothes,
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

/// Today's photos as prints. Theirs lies on top once you both have one.
class _Hearts extends CardDrawing {
  const _Hearts();

  @override
  void draw(Canvas canvas) {
    void heart(double x, double y, double r, double turn, Color fill) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(turn);
      drawShape(canvas, heartPath(Offset.zero, r), fill);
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
    drawShape(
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
      cardInk,
    );
    drawShape(canvas, heartPath(const Offset(42, 37), 10), AppColors.red);
  }
}
