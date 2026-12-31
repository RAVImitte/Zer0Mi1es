import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/partner_scene.dart';
import '../../auth/data/supabase_auth_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/domain/looks.dart';
import '../../home/home_memory.dart';
import '../../hours/day_hours.dart';
import '../../today/presentation/providers/today_signal.dart';

@immutable
class Person {
  const Person({
    required this.id,
    this.name,
    this.timezone,
    this.figure,
    this.hours,
  });

  final String id;
  final String? name;
  final String? timezone;

  /// Null until they draw themselves.
  final Figure? figure;

  /// Null until they say when they are up.
  final DayHours? hours;

  factory Person.fromRow(Map<String, dynamic> row) => Person(
        id: row['id'] as String,
        name: row['display_name'] as String?,
        timezone: row['timezone'] as String?,
        figure: Figure.fromJson(row['figure']),
        hours: DayHours.fromJson(row['day_hours']),
      );
}

@immutable
class People {
  const People({this.me, this.partner, this.keepsHours = true});

  final Person? me;
  final Person? partner;

  /// False when this database cannot save anyone's hours yet.
  final bool keepsHours;
}

class PeopleRepository {
  PeopleRepository(this._client);

  final SupabaseClient _client;

  Future<People> load(String? coupleId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const People();
    String? partnerId;
    if (coupleId != null) {
      final couple = await _client
          .from('couples')
          .select('bear_id, bunny_id')
          .eq('id', coupleId)
          .maybeSingle();
      if (couple != null) {
        final other = couple['bear_id'] == uid ? 'bunny_id' : 'bear_id';
        partnerId = couple[other] as String?;
      }
    }
    final ids = [uid, ?partnerId];
    // An older database does not have the later columns yet.
    var columns = 'id, display_name, timezone, figure, day_hours';
    late List<Map<String, dynamic>> rows;
    while (true) {
      try {
        rows =
            await _client.from('profiles').select(columns).inFilter('id', ids);
        break;
      } on PostgrestException catch (e) {
        final last = columns.lastIndexOf(', ');
        if (e.code != '42703' || columns.endsWith('timezone')) rethrow;
        columns = columns.substring(0, last);
      }
    }
    Person? find(String? id) {
      for (final row in rows) {
        if (row['id'] == id) return Person.fromRow(row);
      }
      return null;
    }

    return People(
      me: find(uid),
      partner: find(partnerId),
      keepsHours: columns.endsWith('day_hours'),
    );
  }

  Future<void> saveFigure(Figure figure) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _client
        .from('profiles')
        .update({'figure': figure.toJson()}).eq('id', uid);
  }

  Future<void> saveHours(DayHours hours) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _client
        .from('profiles')
        .update({'day_hours': hours.toJson()}).eq('id', uid);
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>(
    (ref) => PeopleRepository(ref.watch(supabaseClientProvider)));

final peopleProvider = FutureProvider<People>((ref) {
  ref.watch(currentUserIdProvider);
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  // The partner may have changed their hours while this was open.
  ref.listen(todaySignalProvider, (_, look) {
    if (!look.routine) ref.invalidateSelf();
  });
  return ref.watch(peopleRepositoryProvider).load(coupleId);
});

/// Both of them, as last seen until the server answers.
final knownPeopleProvider = Provider<People?>((ref) => liveOr(
    ref.watch(peopleProvider), ref.watch(rememberedProvider)?.people,
    blank: (people) => people.partner == null));

final myFigureProvider = Provider<Figure>((ref) => figureOf(
    ref.watch(knownPeopleProvider)?.me?.figure,
    ref.watch(myRoleProvider).value));

final partnerFigureProvider = Provider<Figure>((ref) => figureOf(
    ref.watch(knownPeopleProvider)?.partner?.figure,
    ref.watch(partnerRoleProvider).value));

/// How to write about the partner.
final partnerPronounsProvider = Provider<Pronouns>((ref) => Pronouns.of(
    ref.watch(partnerFigureProvider.select((figure) => figure.gender))));

@immutable
class PartnerClock {
  const PartnerClock({required this.time, this.offset});

  final DateTime time;

  /// "6½ hours ahead", or null when both share a clock.
  final String? offset;

  PartnerScene get scene => sceneForHour(time.hour);
}

/// Null when the partner's time zone is not known.
final partnerClockProvider = Provider<PartnerClock?>((ref) {
  final zone = ref.watch(knownPeopleProvider)?.partner?.timezone;
  final now = ref.watch(nowProvider);
  final theirs = timeIn(zone, now);
  if (theirs == null) return null;
  return PartnerClock(
    time: theirs,
    offset: offsetText(theirs.timeZoneOffset, now.timeZoneOffset),
  );
});
