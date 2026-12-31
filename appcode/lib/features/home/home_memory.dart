import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/iso_date.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../daily_photo/domain/daily_photo.dart';
import '../dates/special_date.dart';
import '../figure/domain/figure.dart';
import '../meetings/meeting.dart';
import '../people/data/people.dart';
import '../pet/pet.dart';
import '../streaks/streak.dart';
import '../today/presentation/providers/ritual_providers.dart';
import '../visit/data/visit_repository.dart';
import 'presentation/providers/partner_status_provider.dart';

/// Home as it last looked, kept on this phone. Without it, every start would
/// show made-up people in made-up clothes until the server answered.
///
/// It never holds an answer to the question, only whether there is one.
@immutable
class HomeMemory {
  const HomeMemory({
    required this.uid,
    required this.coupleId,
    required this.day,
    this.people = const People(),
    this.status = const PartnerStatus(),
    this.today,
    this.myClothes,
    this.theirClothes,
    this.photos,
    this.plan,
    this.stage,
    this.dates,
    this.pet,
    this.streaks,
  });

  final String uid;
  final String coupleId;

  /// The shared day that [today], the clothes and the photos belong to.
  final String day;
  final People people;
  final PartnerStatus status;
  final TodayStatus? today;
  final Clothes? myClothes;
  final Clothes? theirClothes;
  final TodayPhotos? photos;
  final VisitPlan? plan;
  final VisitStage? stage;
  final List<SpecialDate>? dates;
  final Pet? pet;
  final Streaks? streaks;

  /// Without anything that has run out since it was saved.
  HomeMemory at(String today, DateTime now) {
    final sameDay = today == day;
    return HomeMemory(
      uid: uid,
      coupleId: coupleId,
      day: today,
      people: people,
      status: status.at(now),
      today: sameDay ? this.today : null,
      myClothes: sameDay ? myClothes : null,
      theirClothes: sameDay ? theirClothes : null,
      photos: sameDay ? photos : null,
      plan: plan,
      stage: sameDay ? stage : null,
      dates: dates,
      pet: sameDay ? pet : pet?.nextDay(),
      streaks: sameDay ? streaks : null,
    );
  }

  String encode() => jsonEncode({
        'uid': uid,
        'couple': coupleId,
        'day': day,
        'me': _personOut(people.me),
        'partner': _personOut(people.partner),
        'keeps_hours': people.keepsHours,
        'moods': {
          'mine': status.myMood,
          'mine_at': status.myMoodAt?.toIso8601String(),
          'theirs': status.mood,
          'theirs_at': status.moodAt?.toIso8601String(),
          'my_sleep': status.iAmAsleep ? status.sleptAt?.toIso8601String() : null,
          'their_sleep': status.partnerAsleep
              ? status.partnerSleptAt?.toIso8601String()
              : null,
        },
        if (today case final today?)
          'today': {
            'question': today.question.name,
            'photo': today.photo.name,
            'outfit': today.outfit.name,
            'question_turned': today.questionTurned,
            'photo_turned': today.photoTurned,
          },
        'my_clothes': _clothesOut(myClothes),
        'their_clothes': _clothesOut(theirClothes),
        if (photos case final photos?)
          'photos': {
            'mine': _photoOut(photos.mine),
            'theirs': _photoOut(photos.theirs),
            'shared': photos.theyShared,
          },
        if (plan case final plan?)
          'visit': {
            'day': isoDate(plan.day),
            'ask': plan.askAfter?.toIso8601String(),
          },
        'stage': stage?.name,
        if (dates case final dates?)
          'dates': [
            for (final date in dates)
              {
                'id': date.id,
                'kind': date.kind.name,
                'day': isoDate(date.day),
                'mine': date.mine,
                'title': date.title,
              },
          ],
        'pet': pet?.toJson(),
        'streaks': streaks?.toJson(),
      });

  /// Null for anything unreadable. Home then waits for the server instead.
  static HomeMemory? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final moods = map['moods'] as Map<String, dynamic>;
      final today = map['today'] as Map<String, dynamic>?;
      final photos = map['photos'] as Map<String, dynamic>?;
      final visit = map['visit'] as Map<String, dynamic>?;
      final dates = map['dates'] as List?;
      final mySleep = _time(moods['my_sleep']);
      final theirSleep = _time(moods['their_sleep']);
      return HomeMemory(
        uid: map['uid'] as String,
        coupleId: map['couple'] as String,
        day: map['day'] as String,
        people: People(
          me: _personIn(map['me']),
          partner: _personIn(map['partner']),
          keepsHours: map['keeps_hours'] == true,
        ),
        status: PartnerStatus(
          myMood: moods['mine'] as String?,
          myMoodAt: _time(moods['mine_at']),
          mood: moods['theirs'] as String?,
          moodAt: _time(moods['theirs_at']),
          iAmAsleep: mySleep != null,
          sleptAt: mySleep,
          partnerAsleep: theirSleep != null,
          partnerSleptAt: theirSleep,
        ),
        today: today == null
            ? null
            : TodayStatus(
                question: PairState.values.byName(today['question'] as String),
                photo: PairState.values.byName(today['photo'] as String),
                outfit: PairState.values.byName(today['outfit'] as String),
                questionTurned: today['question_turned'] == true,
                photoTurned: today['photo_turned'] == true,
              ),
        myClothes: _clothesIn(map['my_clothes']),
        theirClothes: _clothesIn(map['their_clothes']),
        photos: photos == null
            ? null
            : TodayPhotos(
                mine: _photoIn(photos['mine']),
                theirs: _photoIn(photos['theirs']),
                theyShared: photos['shared'] == true,
              ),
        plan: visit == null
            ? null
            : (
                day: DateTime.parse(visit['day'] as String),
                askAfter: _time(visit['ask']),
              ),
        stage: VisitStage.values.asNameMap()[map['stage']],
        dates: dates == null
            ? null
            : [
                for (final date in dates.cast<Map<String, dynamic>>())
                  SpecialDate(
                    id: date['id'] as String,
                    kind: DateKind.values.byName(date['kind'] as String),
                    day: DateTime.parse(date['day'] as String),
                    mine: date['mine'] == true,
                    title: date['title'] as String?,
                  ),
              ],
        pet: Pet.fromJson(map['pet']),
        streaks: Streaks.fromJson(map['streaks']),
      );
    } catch (e) {
      debugPrint('the saved Home could not be read: $e');
      return null;
    }
  }
}

DateTime? _time(Object? raw) => raw is String ? DateTime.tryParse(raw) : null;

/// The same shape as a row, so one reader serves both.
Map<String, dynamic>? _personOut(Person? person) => person == null
    ? null
    : {
        'id': person.id,
        'display_name': person.name,
        'timezone': person.timezone,
        'figure': person.figure?.toJson(),
        'day_hours': person.hours?.toJson(),
      };

Person? _personIn(Object? raw) =>
    raw is Map<String, dynamic> ? Person.fromRow(raw) : null;

Map<String, dynamic>? _clothesOut(Clothes? clothes) => clothes == null
    ? null
    : {
        'top': clothes.top.toARGB32(),
        'bottom': clothes.bottom.toARGB32(),
        'top_kind': clothes.topKind.name,
        'bottom_kind': clothes.bottomKind.name,
      };

Clothes? _clothesIn(Object? raw) => raw is! Map
    ? null
    : Clothes(
        Color(raw['top'] as int),
        Color(raw['bottom'] as int),
        topKind: TopKind.values.byName(raw['top_kind'] as String),
        bottomKind: BottomKind.values.byName(raw['bottom_kind'] as String),
      );

Map<String, dynamic>? _photoOut(DailyPhoto? photo) => photo == null
    ? null
    : {
        'id': photo.id,
        'user_id': photo.userId,
        'storage_path': photo.storagePath,
        'created_at': photo.createdAt.toIso8601String(),
      };

DailyPhoto? _photoIn(Object? raw) =>
    raw is Map<String, dynamic> ? DailyPhoto.fromJson(raw) : null;

/// What was on the phone when the app started. Set before the first frame.
final savedHomeProvider = Provider<String?>((ref) => null);

final homeMemoryProvider =
    NotifierProvider<HomeMemoryKeeper, HomeMemory?>(HomeMemoryKeeper.new);

/// Holds the saved Home until the server has answered everything, then lets go.
/// Later saves only go to the phone: feeding them back would redraw Home, which
/// would save it again.
class HomeMemoryKeeper extends Notifier<HomeMemory?> {
  String? _saved;
  HomeMemory? _last;

  /// How the two were when last seen, for the moment a source starts over.
  PartnerStatus? lastStatus(String? uid, String? coupleId) =>
      _last?.uid == uid && _last?.coupleId == coupleId
          ? _last?.status.at(DateTime.now())
          : null;

  @override
  HomeMemory? build() {
    // Signing out clears the phone, so it must not live on here.
    ref.listen(currentUserIdProvider, (_, uid) {
      if (uid != null) return;
      _saved = _last = null;
      state = null;
    });
    return _last = HomeMemory.decode(_saved = ref.read(savedHomeProvider));
  }

  void keep(HomeMemory memory) {
    final raw = memory.encode();
    if (raw == _saved) return;
    _saved = raw;
    _last = memory;
    unawaited(_write(raw));
  }

  void letGo() => state = null;

  Future<void> _write(String raw) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CacheKeys.home, raw);
    } catch (e) {
      debugPrint('Home was not saved: $e');
    }
  }
}

/// The saved Home, only while it belongs to the people signed in right now.
final rememberedProvider = Provider<HomeMemory?>((ref) {
  final memory = ref.watch(homeMemoryProvider);
  if (memory == null ||
      memory.uid != ref.watch(currentUserIdProvider) ||
      memory.coupleId !=
          ref.watch(activeCoupleIdProvider.select((v) => v.value))) {
    return null;
  }
  return memory.at(ref.watch(sharedDayProvider), DateTime.now());
});

/// What the server said, or [saved] while it has not said anything useful yet.
///
/// Before the couple is known, a source answers with a [blank] value. That must
/// not count as an answer while the real one is on its way.
T? liveOr<T>(AsyncValue<T> live, T? saved, {required bool Function(T) blank}) {
  if (live.hasValue) {
    final value = live.value as T;
    if (!blank(value) || (!live.isLoading && !live.hasError)) return value;
    return saved ?? value;
  }
  return saved;
}
