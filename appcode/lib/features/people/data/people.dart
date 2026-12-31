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

@immutable
class Person {
  const Person({required this.id, this.name, this.timezone, this.figure});

  final String id;
  final String? name;
  final String? timezone;

  /// Null until they draw themselves.
  final Figure? figure;

  factory Person.fromRow(Map<String, dynamic> row) => Person(
        id: row['id'] as String,
        name: row['display_name'] as String?,
        timezone: row['timezone'] as String?,
        figure: Figure.fromJson(row['figure']),
      );
}

@immutable
class People {
  const People({this.me, this.partner});

  final Person? me;
  final Person? partner;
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
    List<Map<String, dynamic>> rows;
    try {
      rows = await _client
          .from('profiles')
          .select('id, display_name, timezone, figure')
          .inFilter('id', ids);
    } on PostgrestException catch (e) {
      // 42703: the figure column has not been added to this database yet.
      if (e.code != '42703') rethrow;
      rows = await _client
          .from('profiles')
          .select('id, display_name, timezone')
          .inFilter('id', ids);
    }
    Person? find(String? id) {
      for (final row in rows) {
        if (row['id'] == id) return Person.fromRow(row);
      }
      return null;
    }

    return People(me: find(uid), partner: find(partnerId));
  }

  Future<void> saveFigure(Figure figure) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _client
        .from('profiles')
        .update({'figure': figure.toJson()}).eq('id', uid);
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>(
    (ref) => PeopleRepository(ref.watch(supabaseClientProvider)));

final peopleProvider = FutureProvider<People>((ref) {
  ref.watch(currentUserIdProvider);
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  return ref.watch(peopleRepositoryProvider).load(coupleId);
});

final myFigureProvider = Provider<Figure>((ref) =>
    ref.watch(peopleProvider).value?.me?.figure ??
    Figure.defaultFor(ref.watch(myRoleProvider).value));

final partnerFigureProvider = Provider<Figure>((ref) =>
    ref.watch(peopleProvider).value?.partner?.figure ??
    Figure.defaultFor(ref.watch(partnerRoleProvider).value));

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
  final zone = ref.watch(peopleProvider).value?.partner?.timezone;
  final now = ref.watch(nowProvider);
  final theirs = timeIn(zone, now);
  if (theirs == null) return null;
  return PartnerClock(
    time: theirs,
    offset: offsetText(theirs.timeZoneOffset, now.timeZoneOffset),
  );
});
