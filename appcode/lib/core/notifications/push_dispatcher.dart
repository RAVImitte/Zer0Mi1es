import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PushDispatcher {
  PushDispatcher(this._client);

  final SupabaseClient _client;

  /// Asks the server to tell the partner about something just saved in
  /// [table].
  ///
  /// It looks up who did what by itself. So nothing private travels along, and
  /// a changed app cannot send words of its own.
  Future<void> notify(String table, {String? type, String? status}) async {
    try {
      await _client.functions.invoke('push-notification', body: {
        'table': table,
        'record': {'type': ?type, 'status': ?status},
      });
    } catch (e) {
      debugPrint('Failed to trigger notification: $e');
    }
  }
}
