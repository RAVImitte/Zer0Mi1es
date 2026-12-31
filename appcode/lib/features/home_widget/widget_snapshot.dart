import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/utils/iso_date.dart';
import '../figure/domain/figure.dart';
import 'widget_art.dart';

const kWidgetProvider = 'com.example.zer0mi1es.PartnerWidgetProvider';

/// Everything the home-screen widget may show.
///
/// Anyone who picks up the phone can read it. So it never holds a received
/// kiss, a note, an answer, a photo or a request to talk (ADR-0012).
@immutable
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.coupleId,
    required this.name,
    required this.zone,
    required this.mood,
    required this.asleep,
    required this.myMood,
    required this.iAmAsleep,
    required this.figure,
    required this.clothes,
    required this.myFigure,
    required this.myClothes,
    required this.visit,
    required this.day,
    required this.question,
    required this.photo,
    this.asleepUntil,
  });

  final String coupleId;
  final String name;

  /// The partner's time zone, so the widget's clock runs without the app.
  final String? zone;
  final String? mood;
  final bool asleep;

  /// When known. Nobody is shown asleep for longer than this.
  final DateTime? asleepUntil;
  final String? myMood;
  final bool iAmAsleep;
  final Figure figure;
  final Clothes clothes;
  final Figure myFigure;
  final Clothes myClothes;
  final DateTime? visit;

  /// The shared day [question] and [photo] are about.
  final String day;
  final String question;
  final String photo;

  @override
  bool operator ==(Object other) =>
      other is WidgetSnapshot &&
      coupleId == other.coupleId &&
      name == other.name &&
      zone == other.zone &&
      mood == other.mood &&
      asleep == other.asleep &&
      asleepUntil == other.asleepUntil &&
      myMood == other.myMood &&
      iAmAsleep == other.iAmAsleep &&
      figure == other.figure &&
      clothes == other.clothes &&
      myFigure == other.myFigure &&
      myClothes == other.myClothes &&
      visit == other.visit &&
      day == other.day &&
      question == other.question &&
      photo == other.photo;

  @override
  int get hashCode => Object.hash(
    coupleId,
    name,
    zone,
    mood,
    asleep,
    myMood,
    iAmAsleep,
    figure,
    clothes,
    myFigure,
    myClothes,
    visit,
    day,
    question,
    photo,
  );

  /// What `PartnerWidgetProvider` reads.
  Map<String, String> toValues(DateTime now) => {
    'w_state': 'ready',
    'w_couple': coupleId,
    'w_name': name,
    'w_zone': zone ?? '',
    'w_mood': mood ?? '',
    'w_face': faceForMood(mood).name,
    'w_asleep_until': asleep
        ? '${(asleepUntil ?? now.add(const Duration(hours: 10))).millisecondsSinceEpoch}'
        : '0',
    'w_my_mood': iAmAsleep ? 'Asleep' : myMood ?? '',
    'w_visit': visit == null ? '' : isoDate(visit),
    'w_day': day,
    'w_question': question,
    'w_photo': photo,
  };
}

Future<void> _put(Map<String, String> values) async {
  for (final MapEntry(:key, :value) in values.entries) {
    await HomeWidget.saveWidgetData<String>(key, value);
  }
}

Future<void> saveSnapshot(WidgetSnapshot snapshot) async {
  final now = DateTime.now();
  await saveWidgetArt(snapshot);
  await _put({
    ...snapshot.toValues(now),
    'w_synced': '${now.millisecondsSinceEpoch}',
  });
  await redrawWidget();
}

/// Forgets the couple. [state] is 'unpaired' or 'signed_out'.
Future<void> clearWidget(String state) async {
  await _put({
    'w_state': state,
    for (final key in const [
      'w_couple', 'w_name', 'w_zone', 'w_mood', 'w_my_mood', 'w_visit', //
      'w_day', 'w_question', 'w_photo', 'w_send', 'w_synced',
    ])
      key: '',
  });
  await deleteWidgetArt();
  await redrawWidget();
}

/// Marks what is shown as old. The widget then fetches again by itself.
Future<void> expireWidget() async {
  await _put({'w_synced': '1', 'w_tried': '1'});
  await redrawWidget();
}

Future<void> redrawWidget() =>
    HomeWidget.updateWidget(qualifiedAndroidName: kWidgetProvider);
