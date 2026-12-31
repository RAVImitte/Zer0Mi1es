import 'package:flutter/material.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/core/widgets/table_page.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/home_cards.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/together/touch_provider.dart';

import 'world.dart';

HomeData homeData({
  bool paired = true,
  String theirMood = 'Happy',
  FaceMood theirFace = FaceMood.happy,
  FaceMood myFace = FaceMood.tired,
  PartnerScene theirScene = PartnerScene.evening,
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
              dressed: true,
              scene: theirScene,
              note: note,
              noteEmoji: note == null ? null : '💌',
            )
          : null,
      me: Seat(
        name: 'You',
        time: '9:41 am',
        mood: paired ? 'Tired' : null,
        face: paired ? myFace : FaceMood.happy,
        figure: me,
        clothes: myClothes,
        dressed: paired,
        scene: PartnerScene.morning,
      ),
      cards: homeCards(
        today: today,
        me: me,
        myClothes: myClothes,
        dressed: true,
        partner: mira,
        partnerClothes: theirClothes,
        theirMood: theirMood,
        newVoices: 1,
        daysLeft: 23,
      ),
      band: band,
      touch: touch,
      header: paired ? '23 days until you meet' : null,
    );

Widget homeView({
  Key? key,
  HomeData? data,
  Future<bool> Function(String)? onSend,
  ValueChanged<String>? onOpen,
  VoidCallback? onPair,
  ValueChanged<bool>? onHold,
  Widget? talk,
  Widget? overlay,
}) =>
    TableSurface(
      resize: false,
      child: HomeView(
        key: key,
        data: data ?? homeData(),
        onSend: onSend ?? (_) async => true,
        onOpen: onOpen ?? (_) {},
        onSettings: () {},
        onPair: onPair ?? () {},
        onHold: onHold ?? (_) {},
        onOpenHeader: () {},
        talk: talk,
        overlay: overlay,
      ),
    );
