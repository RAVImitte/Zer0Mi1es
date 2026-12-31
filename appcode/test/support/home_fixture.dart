import 'package:flutter/material.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/core/widgets/table_page.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/home_cards.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/matches/match.dart';
import 'package:zer0mi1es/features/meetings/meeting.dart';
import 'package:zer0mi1es/features/pet/pet.dart';
import 'package:zer0mi1es/features/streaks/streak.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/together/touch_provider.dart';

import 'world.dart';

HomeData homeData({
  bool paired = true,
  String theirMood = 'Happy',
  FaceMood theirFace = FaceMood.happy,
  FaceMood myFace = FaceMood.tired,
  PartnerScene theirScene = PartnerScene.evening,
  PartnerScene myScene = PartnerScene.morning,
  String? note,
  String? band = 'Both awake',
  TouchState touch = const TouchState(),
  Clothes myClothes = mineOn,
  Clothes theirClothes = theirsOn,
  String partnerName = 'Mira',
  TodayStatus today = const TodayStatus(
    question: PairState.theirs,
    photo: PairState.mine,
    outfit: PairState.both,
  ),
  bool online = false,
  bool undrawn = false,
  List<Match> matches = const [],
  Widget? myPhoto,
  Widget? theirPhoto,
  Pet? pet,
  Figure? myFestive,
  Figure? theirFestive,
  String? header = '23 days until you meet',
  VisitStage visit = VisitStage.planned,
  Streaks? streaks,
  String? myMood = 'Tired',
  bool theyDressed = true,
}) =>
    HomeData(
      partnerName: partnerName,
      partner: paired
          ? Seat(
              name: partnerName,
              time: '6:11 pm',
              offset: '8½ hours ahead',
              mood: theirMood,
              face: theirFace,
              figure: mira,
              clothes: theirClothes,
              dressed: theyDressed,
              scene: theirScene,
              note: note,
              noteEmoji: note == null ? null : '💌',
              online: online,
              festive: theirFestive,
            )
          : null,
      me: Seat(
        name: 'You',
        time: '9:41 am',
        mood: paired ? myMood : null,
        face: paired ? myFace : FaceMood.happy,
        figure: me,
        clothes: myClothes,
        dressed: paired,
        scene: myScene,
        festive: myFestive,
      ),
      pet: pet,
      cards: homeCards(
        today: today,
        me: me,
        myClothes: myClothes,
        partner: mira,
        partnerClothes: theirClothes,
        theirMood: theirMood,
        newVoices: 1,
        daysLeft: 23,
        visit: visit,
        myPhoto: myPhoto,
        theirPhoto: theirPhoto,
        streaks: streaks,
      ),
      matches: matches,
      newInBox: 1,
      undrawn: undrawn,
      band: band,
      touch: touch,
      header: paired ? header : null,
    );

Widget homeView({
  Key? key,
  HomeData? data,
  Future<bool> Function(String)? onSend,
  ValueChanged<String>? onOpen,
  VoidCallback? onPair,
  ValueChanged<bool>? onHold,
  ValueChanged<String>? onMood,
  VoidCallback? onSleep,
  Widget? talk,
  Widget? overlay,
}) =>
    TableSurface(
      resize: false,
      roomy: true,
      child: HomeView(
        key: key,
        data: data ?? homeData(),
        onSend: onSend ?? (_) async => true,
        onOpen: onOpen ?? (_) {},
        onSettings: () {},
        onPair: onPair ?? () {},
        onHold: onHold ?? (_) {},
        onMood: onMood ?? (_) {},
        onSleep: onSleep ?? () {},
        onOpenHeader: () {},
        talk: talk,
        overlay: overlay,
      ),
    );
