import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../daily_photo/data/supabase_photo_repository.dart';

/// Today's photos for the card on Home, kept on this phone so they are there at
/// once the next time. Everything else still loads them from the server.
abstract final class CardPhotos {
  /// Null until [open], and in tests. Photos then come from the server.
  static Directory? folder;

  static const _keepFor = Duration(days: 2);

  static Future<void> open() async {
    try {
      final cache = await getApplicationCacheDirectory();
      folder = await Directory('${cache.path}/card_photos').create();
    } catch (e) {
      debugPrint('no place to keep card photos: $e');
    }
  }

  static File? _file(String path) => folder == null
      ? null
      : File('${folder!.path}/${path.replaceAll(RegExp(r'[^\w.-]'), '_')}');

  static File? saved(String path) {
    final file = _file(path);
    return file != null && file.existsSync() ? file : null;
  }

  static Future<File?> save(String path, Uint8List bytes) async {
    final file = _file(path);
    if (file == null) return null;
    await for (final old in folder!.list()) {
      final age = DateTime.now().difference((await old.stat()).modified);
      if (age > _keepFor) await old.delete();
    }
    // Renamed once whole, so a half-written photo is never shown.
    final part = await File('${file.path}.part').writeAsBytes(bytes);
    return part.rename(file.path);
  }

  static Future<void> clear() async {
    final here = folder;
    if (here == null) return;
    try {
      await for (final file in here.list()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('card photos not cleared: $e');
    }
  }

  static ImageProvider image(File file) =>
      ResizeImage(FileImage(file), width: 300);
}

/// Null when this phone cannot keep photos.
final cardPhotoProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, path) async {
  if (CardPhotos.folder == null) return null;
  return CardPhotos.saved(path) ??
      await CardPhotos.save(
          path, await ref.watch(photoRepositoryProvider).download(path));
});
