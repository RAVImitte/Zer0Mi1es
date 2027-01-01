import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/notifications/push_dispatcher.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../connection/data/supabase_connection_repository.dart';
import '../../connection/domain/connection_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';

const kPromiseMaxChars = 80;

@immutable
class Promise {
  const Promise({
    required this.id,
    required this.text,
    required this.fromMe,
    required this.createdAt,
    this.usedAt,
  });

  final String id;
  final String text;
  final bool fromMe;
  final DateTime createdAt;
  final DateTime? usedAt;

  bool get used => usedAt != null;

  factory Promise.fromRow(Map<String, dynamic> row, String uid) => Promise(
        id: row['id'] as String,
        text: row['body'] as String,
        fromMe: row['giver_id'] == uid,
        createdAt: DateTime.parse(row['created_at'] as String),
        usedAt: DateTime.tryParse('${row['used_at'] ?? ''}'),
      );
}

final promiseRepositoryProvider = Provider<PromiseRepository>((ref) =>
    PromiseRepository(
      ref.watch(supabaseClientProvider),
      ref.watch(connectionRepositoryProvider),
    ));

final promisesProvider = FutureProvider.autoDispose<List<Promise>>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const [];
  return ref.watch(promiseRepositoryProvider).load(coupleId);
});

class PromiseRepository {
  PromiseRepository(this._client, this._connection)
      : _push = PushDispatcher(_client);

  final SupabaseClient _client;
  final ConnectionRepository _connection;
  final PushDispatcher _push;

  String get _uid =>
      _client.auth.currentUser?.id ?? (throw StateError('Not signed in'));

  Future<List<Promise>> load(String coupleId) async {
    final uid = _uid;
    final rows = await _client
        .from('promises')
        .select('id, body, giver_id, created_at, used_at')
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(200);
    return [for (final row in rows) Promise.fromRow(row, uid)];
  }

  Future<void> give(String coupleId, String text) async {
    await _client.from('promises').insert({
      'couple_id': coupleId,
      'giver_id': _uid,
      'body': text,
    });
    // The promise is saved. A failed announcement must not look like a
    // failed promise, or people will write it twice.
    try {
      await _connection.sendLoveDrop(coupleId, 'Promise',
          message: text, emoji: '🤝');
    } catch (e) {
      debugPrint('promise announcement failed: $e');
    }
  }

  /// Only the person holding the promise can use it.
  Future<void> use(String id) async {
    final row = await _client
        .from('promises')
        .update({'used_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id)
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('Promise was not updated');
    await _push.notify('promises');
  }

  Future<void> takeBack(String id) async {
    final row = await _client
        .from('promises')
        .delete()
        .eq('id', id)
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('Promise was not removed');
  }
}
