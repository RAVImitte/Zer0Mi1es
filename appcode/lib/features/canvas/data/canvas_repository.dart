import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';

class CanvasMural {
  const CanvasMural({required this.strokes, required this.updatedAt});

  final List<Map<String, dynamic>> strokes;
  final DateTime updatedAt;
}

/// A drawing the two of them finished and kept.
class KeptPage {
  const KeptPage({required this.url, required this.keptAt});

  final String url;
  final DateTime keptAt;
}

final canvasRepositoryProvider = Provider<CanvasRepository>((ref) {
  return CanvasRepository(ref.watch(supabaseClientProvider));
});

class CanvasRepository {
  CanvasRepository(this._client);

  final SupabaseClient _client;

  Future<CanvasMural?> load(String coupleId) async {
    final row = await _client
        .from('canvases')
        .select('strokes, updated_at')
        .eq('couple_id', coupleId)
        .maybeSingle();
    if (row == null) return null;
    final raw = row['strokes'];
    final strokes = raw is List
        ? raw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];
    return CanvasMural(
      strokes: strokes,
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }

  Future<void> save(String coupleId, List<Map<String, dynamic>> strokes) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client.from('canvases').upsert({
      'couple_id': coupleId,
      'storage_path': '$coupleId/mural.png',
      'strokes': strokes,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'updated_by': uid,
    });
  }

  static const _pages = 'canvas';

  /// Keeps a finished page as a picture in the couple's private folder.
  Future<void> keepPage(String coupleId, Uint8List png) async {
    final name = 'page_${DateTime.now().toUtc().millisecondsSinceEpoch}.png';
    await _client.storage.from(_pages).uploadBinary(
          '$coupleId/$name',
          png,
          fileOptions: const FileOptions(contentType: 'image/png'),
        );
  }

  /// Every kept page, newest first, with links that last an hour.
  Future<List<KeptPage>> pages(String coupleId) async {
    final files = await _client.storage.from(_pages).list(
          path: coupleId,
          searchOptions: const SearchOptions(
            limit: 200,
            sortBy: SortBy(column: 'name', order: 'desc'),
          ),
        );
    final found = <(String, DateTime)>[];
    for (final file in files) {
      final at = RegExp(r'^page_(\d+)\.png$').firstMatch(file.name);
      if (at == null) continue;
      found.add((
        '$coupleId/${file.name}',
        DateTime.fromMillisecondsSinceEpoch(int.parse(at.group(1)!)),
      ));
    }
    if (found.isEmpty) return const [];
    final links = await _client.storage
        .from(_pages)
        .createSignedUrlsResult([for (final (path, _) in found) path], 3600);
    final byPath = {
      for (final link in links.whereType<SignedUrlSuccess>())
        link.path: link.signedUrl,
    };
    return [
      for (final (path, at) in found)
        if (byPath[path] case final String url when url.isNotEmpty)
          KeptPage(url: url, keptAt: at),
    ];
  }

  RealtimeChannel subscribe(
    String coupleId, {
    required void Function(CanvasMural mural) onRemote,
  }) {
    final uid = _client.auth.currentUser?.id;
    final channel = _client.channel('public:canvases:$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'canvases',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record['updated_by'] == uid) return;
            final raw = record['strokes'];
            final strokes = raw is List
                ? raw
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList()
                : <Map<String, dynamic>>[];
            final updatedAt = DateTime.tryParse('${record['updated_at']}');
            onRemote(CanvasMural(
              strokes: strokes,
              updatedAt: updatedAt ?? DateTime.now().toUtc(),
            ));
          },
        )
        .subscribe();
    return channel;
  }
}
