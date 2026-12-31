import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/time/clock_provider.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../domain/kept_day.dart';
import '../../today/presentation/providers/ritual_providers.dart';

final deckRepositoryProvider = Provider<DeckRepository>(
    (ref) => DeckRepository(ref.watch(supabaseClientProvider)));

final deckProvider = FutureProvider.autoDispose<List<KeptDay>>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const [];
  return ref
      .watch(deckRepositoryProvider)
      .load(coupleId, upTo: ref.watch(sharedDayProvider));
});

class DeckRepository {
  DeckRepository(this._client);

  final SupabaseClient _client;

  /// The deck reads the most recent year; older cards stay in the database.
  static const _limit = 366;

  Future<List<KeptDay>> load(String coupleId, {required String upTo}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return const [];
    final questions = await _client
        .from('daily_connections')
        .select('date, question, daily_answers(*)')
        .eq('couple_id', coupleId)
        .lte('date', upTo)
        .order('date', ascending: false)
        .limit(_limit);
    if (questions.isEmpty) return const [];
    final from = questions.last['date'] as String;
    final (photos, outfits) = await (
      _client
          .from('daily_photos')
          .select('date, user_id, storage_path')
          .eq('couple_id', coupleId)
          .gte('date', from),
      _client
          .from('daily_outfits')
          .select('date, user_id, top_color, bottom_color, top_kind, bottom_kind')
          .eq('couple_id', coupleId)
          .gte('date', from),
    ).wait;
    return keptDays(
      uid: uid,
      questions: questions,
      photos: photos,
      outfits: outfits,
    );
  }
}

/// A day joins the deck once both people answered its question.
List<KeptDay> keptDays({
  required String uid,
  required List<Map<String, dynamic>> questions,
  required List<Map<String, dynamic>> photos,
  required List<Map<String, dynamic>> outfits,
}) {
  Map<String, dynamic>? pick(
    List<Map<String, dynamic>> rows,
    Object? date, {
    required bool mine,
  }) {
    for (final row in rows) {
      if (row['date'] == date && (row['user_id'] == uid) == mine) return row;
    }
    return null;
  }

  String? text(Object? value) {
    final trimmed = (value as String?)?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  final days = <KeptDay>[];
  for (final row in questions) {
    final answers =
        (row['daily_answers'] as List? ?? const []).cast<Map<String, dynamic>>();
    Map<String, dynamic>? mine;
    Map<String, dynamic>? theirs;
    for (final answer in answers) {
      if (answer['user_id'] == uid) {
        mine = answer;
      } else {
        theirs = answer;
      }
    }
    final myAnswer = text(mine?['answer']);
    final partnerAnswer = text(theirs?['answer']);
    if (myAnswer == null || partnerAnswer == null) continue;
    final date = row['date'];
    final myPhoto = pick(photos, date, mine: true);
    final partnerPhoto = pick(photos, date, mine: false);
    final both = myPhoto != null && partnerPhoto != null;
    days.add(KeptDay(
      date: DateTime.parse(date as String),
      question: row['question'] as String? ?? '',
      myAnswer: myAnswer,
      partnerAnswer: partnerAnswer,
      myGuess: text(mine?['guess']),
      partnerGuess: text(theirs?['guess']),
      myPhoto: both ? myPhoto['storage_path'] as String? : null,
      partnerPhoto: both ? partnerPhoto['storage_path'] as String? : null,
      myClothes: clothesFromRow(pick(outfits, date, mine: true)),
      partnerClothes: clothesFromRow(pick(outfits, date, mine: false)),
    ));
  }
  return days;
}
