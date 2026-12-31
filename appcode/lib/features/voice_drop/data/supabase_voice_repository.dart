import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/notifications/push_dispatcher.dart';
import '../../../core/supabase/missing.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../domain/voice_drop.dart';

final voiceRepositoryProvider = Provider<VoiceDropRepository>((ref) {
  return VoiceDropRepository(ref.watch(supabaseClientProvider));
});

class VoiceDropRepository {
  VoiceDropRepository(this._client) : _push = PushDispatcher(_client);

  final SupabaseClient _client;
  final PushDispatcher _push;

  Future<void> send({
    required String coupleId,
    required File file,
    required int durationMs,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final path = '$coupleId/$uid/$id.m4a';
    await _client.storage.from('voice').upload(path, file);
    await _client.from('voice_drops').insert({
      'couple_id': coupleId,
      'sender_id': uid,
      'storage_path': path,
      'duration_ms': durationMs,
    });
    await _push.notify(table: 'voice_drops', record: {
      'couple_id': coupleId,
      'user_id': uid,
      'sender_id': uid,
    });
  }

  Future<String> signedUrl(String path) {
    return _client.storage.from('voice').createSignedUrl(path, 3600);
  }

  Future<List<VoiceDrop>> _starred(String coupleId, String uid) async {
    try {
      final rows = await _client
          .from('voice_drops')
          .select()
          .eq('couple_id', coupleId)
          .neq('sender_id', uid)
          .not('kept_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(200);
      return [for (final row in rows) VoiceDrop.fromMap(row)];
    } on PostgrestException catch (e) {
      if (isMissing(e)) return const [];
      rethrow;
    }
  }

  /// Taking the star off one that is older than a day lets it go for good.
  Future<void> star(VoiceDrop voice, {required bool on}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    if (!on && voice.expired) {
      await _client.from('voice_drops').delete().eq('id', voice.id);
      return;
    }
    await _client.from('voice_drops').update({
      'kept_at': on ? DateTime.now().toUtc().toIso8601String() : null,
      'kept_by': on ? uid : null,
    }).eq('id', voice.id);
  }

  Stream<List<VoiceDrop>> watchPartnerDrops(String coupleId) {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return Stream.value(const []);

    final controller = StreamController<List<VoiceDrop>>();

    Future<void> fetch() async {
      final rows = await _client
          .from('voice_drops')
          .select()
          .eq('couple_id', coupleId)
          .neq('sender_id', uid)
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at', ascending: false)
          .limit(12);
      final fresh = [
        for (final row in rows)
          VoiceDrop.fromMap(Map<String, dynamic>.from(row as Map)),
      ];
      final starred = await _starred(coupleId, uid);
      if (!controller.isClosed) {
        final ids = {for (final one in fresh) one.id};
        controller.add([
          ...fresh,
          for (final one in starred)
            if (!ids.contains(one.id)) one,
        ]);
      }
    }

    fetch();
    final channel = _client.channel('public:voice:$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'voice_drops',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: (_) => fetch(),
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
      controller.close();
    };
    return controller.stream;
  }
}