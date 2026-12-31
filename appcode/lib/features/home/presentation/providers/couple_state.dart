import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../../connection/data/supabase_connection_repository.dart';
import '../../../connection/domain/love_drop_message.dart';
import '../../../auth/data/supabase_auth_repository.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../home_memory.dart';
import 'home_providers.dart';
import 'partner_status_provider.dart';

class SeatNote {
  const SeatNote(
    this.text, {
    this.emoji,
    this.hidden = false,
    required this.createdAt,
  });

  final String text;
  final String? emoji;
  final bool hidden;
  final DateTime createdAt;

  bool get isExpired => DateTime.now().isAfter(createdAt.add(kLoveNoteTtl));

  SeatNote hide() =>
      SeatNote(text, emoji: emoji, hidden: true, createdAt: createdAt);

  SeatNote copyHiddenFrom(SeatNote? other) {
    if (other == null || other.text != text) return this;
    return SeatNote(
      text,
      emoji: emoji,
      hidden: other.hidden,
      createdAt: createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SeatNote &&
      text == other.text &&
      emoji == other.emoji &&
      hidden == other.hidden &&
      createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(text, emoji, hidden, createdAt);
}

@immutable
class CardMoods {
  const CardMoods({
    this.myMood,
    this.theirMood,
    this.iAmAsleep = false,
    this.theyAreAsleep = false,
    this.myNote,
    this.theirNote,
  });

  final String? myMood;
  final String? theirMood;
  final bool iAmAsleep;
  final bool theyAreAsleep;
  final SeatNote? myNote;
  final SeatNote? theirNote;

  @override
  bool operator ==(Object other) =>
      other is CardMoods &&
      myMood == other.myMood &&
      theirMood == other.theirMood &&
      iAmAsleep == other.iAmAsleep &&
      theyAreAsleep == other.theyAreAsleep &&
      myNote == other.myNote &&
      theirNote == other.theirNote;

  @override
  int get hashCode => Object.hash(
      myMood, theirMood, iAmAsleep, theyAreAsleep, myNote, theirNote);
}

/// What each person feels right now, including changes this phone has made
/// but the server has not confirmed yet.
class CardMoodNotifier extends Notifier<CardMoods> {
  Timer? _noteExpiryTimer;
  String? _optimisticMyMood;
  bool? _optimisticAsleep;
  SeatNote? _myNote;
  SeatNote? _theirNote;
  String? _hydratedFor;
  String? _notesFor;
  bool _hydrateRunning = false;
  bool _touchedMine = false;
  bool _touchedTheirs = false;

  @override
  CardMoods build() {
    ref.onDispose(() {
      _noteExpiryTimer?.cancel();
    });

    ref.listen(partnerStatusProvider, (previous, next) {
      final mine = next.unwrapPrevious().asData?.value.myMood;
      if (mine != null && mine == _optimisticMyMood) {
        _optimisticMyMood = null;
      }
      final asleep = next.unwrapPrevious().asData?.value.iAmAsleep;
      if (asleep != null && asleep == _optimisticAsleep) {
        _optimisticAsleep = null;
      }
      _syncFromStatus();
    });

    ref.watch(currentUserIdProvider);
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    if (coupleId != _notesFor) {
      _notesFor = coupleId;
      _hydratedFor = null;
      _myNote = _theirNote = null;
      _touchedMine = _touchedTheirs = false;
      _optimisticMyMood = null;
      _optimisticAsleep = null;
    }
    if (coupleId != null) {
      ref.listen(loveDropsProvider(coupleId), (previous, next) {
        if (previous == null) return;
        final drop = next.unwrapPrevious().asData?.value;
        if (drop == null) return;
        _receiveNote(drop);
      });
      Future.microtask(() => _hydrateNotes(coupleId));
    }

    return _fromStatus();
  }

  void setMyMood(String? mood) {
    _optimisticMyMood = mood;
    _syncFromStatus();
  }

  void setMyAsleep(bool asleep) {
    _optimisticAsleep = asleep;
    _syncFromStatus();
  }

  void _receiveNote(LoveDropMessage drop) {
    final text = drop.message?.trim() ?? '';
    if (text.isEmpty || drop.type == 'Promise') return;
    _theirNote =
        SeatNote(text, emoji: drop.emoji, createdAt: DateTime.now());
    _touchedTheirs = true;
    _keepNotes();
  }

  void noteSent(String text, String? emoji) {
    _myNote = SeatNote(text, emoji: emoji, createdAt: DateTime.now());
    _touchedMine = true;
    _keepNotes();
  }

  void _keepNotes() {
    unawaited(_writeCache());
    _scheduleNoteExpiry();
    _syncFromStatus();
  }

  Future<void> refreshNotes() async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    _hydratedFor = null;
    // Notes may have arrived while the app was away, so the server wins again.
    _touchedMine = _touchedTheirs = false;
    await _hydrateNotes(id);
  }

  Future<void> _hydrateNotes(String coupleId) async {
    if (_hydrateRunning) return;
    if (_hydratedFor == coupleId) return;
    _hydrateRunning = true;
    try {
      await _readCache(coupleId);
      if (_myNote != null || _theirNote != null) _syncFromStatus();

      List<LatestLoveNote> notes = const [];
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          notes = await ref
              .read(connectionRepositoryProvider)
              .fetchLatestNotes(coupleId);
          lastError = null;
          if (notes.isNotEmpty) break;
        } catch (e) {
          lastError = e;
          debugPrint('hydrate notes attempt $attempt failed: $e');
        }
        if (attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 350 * (attempt + 1)),
          );
        }
      }
      if (lastError != null && notes.isEmpty) {
        _dropExpiredNotes();
        _scheduleNoteExpiry();
        _syncFromStatus();
        _hydratedFor = null;
        return;
      }

      final uid = ref.read(supabaseClientProvider).auth.currentUser?.id;
      for (final note in notes) {
        final incoming = SeatNote(
          note.message,
          emoji: note.emoji,
          createdAt: note.createdAt,
        );
        if (note.senderId == uid) {
          if (!_touchedMine) {
            _myNote = incoming.copyHiddenFrom(_myNote);
          }
        } else {
          if (!_touchedTheirs) {
            _theirNote = incoming.copyHiddenFrom(_theirNote);
          }
        }
      }
      if (notes.isNotEmpty) {
        _hydratedFor = coupleId;
        await _writeCache();
      } else if (_myNote != null || _theirNote != null || lastError == null) {
        _hydratedFor = coupleId;
      } else {
        _hydratedFor = null;
      }
      _dropExpiredNotes();
      _scheduleNoteExpiry();
      _syncFromStatus();
    } catch (e, st) {
      debugPrint('hydrate notes failed: $e\n$st');
      _hydratedFor = null;
    } finally {
      _hydrateRunning = false;
    }
  }

  Future<void> _readCache(String coupleId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(CacheKeys.loveNotes(coupleId));
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _myNote ??= _seatFromCache(map['my']);
      _theirNote ??= _seatFromCache(map['their']);
    } catch (e) {
      debugPrint('love note cache read failed: $e');
    }
  }

  Future<void> _writeCache() async {
    final coupleId = ref.read(activeCoupleIdProvider).value;
    if (coupleId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        CacheKeys.loveNotes(coupleId),
        jsonEncode({
          'my': _seatToCache(_myNote),
          'their': _seatToCache(_theirNote),
        }),
      );
    } catch (e) {
      debugPrint('love note cache write failed: $e');
    }
  }

  static Map<String, dynamic>? _seatToCache(SeatNote? note) {
    if (note == null || note.isExpired) return null;
    return {
      'text': note.text,
      'emoji': note.emoji,
      'hidden': note.hidden,
      'at': note.createdAt.toIso8601String(),
    };
  }

  static SeatNote? _seatFromCache(Object? raw) {
    if (raw is! Map) return null;
    final text = (raw['text'] as String?)?.trim() ?? '';
    if (text.isEmpty) return null;
    final at = DateTime.tryParse('${raw['at'] ?? ''}');
    if (at == null) return null;
    final seat = SeatNote(
      text,
      emoji: raw['emoji'] as String?,
      hidden: raw['hidden'] == true,
      createdAt: at,
    );
    if (seat.isExpired) return null;
    return seat;
  }

  void _dropExpiredNotes() {
    var changed = false;
    if (_myNote != null && _myNote!.isExpired) {
      _myNote = null;
      _touchedMine = false;
      changed = true;
    }
    if (_theirNote != null && _theirNote!.isExpired) {
      _theirNote = null;
      _touchedTheirs = false;
      changed = true;
    }
    if (changed) unawaited(_writeCache());
  }

  void _scheduleNoteExpiry() {
    _noteExpiryTimer?.cancel();
    DateTime? next;
    for (final note in [_myNote, _theirNote]) {
      if (note == null || note.isExpired) continue;
      final end = note.createdAt.add(kLoveNoteTtl);
      if (next == null || end.isBefore(next)) next = end;
    }
    if (next == null) {
      _dropExpiredNotes();
      return;
    }
    var wait = next.difference(DateTime.now());
    if (wait.isNegative) wait = Duration.zero;
    _noteExpiryTimer = Timer(wait, () {
      _dropExpiredNotes();
      _syncFromStatus();
      _scheduleNoteExpiry();
    });
  }

  void dismissNote({required bool mine}) {
    if (mine) {
      _myNote = _myNote?.hide();
    } else {
      _theirNote = _theirNote?.hide();
    }
    _syncFromStatus();
    unawaited(_writeCache());
  }

  void _syncFromStatus() {
    final next = _fromStatus();
    if (next != state) state = next;
  }

  CardMoods _fromStatus() {
    final status =
        ref.read(partnerStatusProvider).unwrapPrevious().asData?.value ??
            ref.read(homeMemoryProvider.notifier).lastStatus(
                ref.read(currentUserIdProvider),
                ref.read(activeCoupleIdProvider).value);
    SeatNote? live(SeatNote? note) =>
        note == null || note.isExpired || note.hidden ? null : note;
    return CardMoods(
      myMood: _optimisticMyMood ?? status?.myMood,
      theirMood: status?.mood,
      iAmAsleep: _optimisticAsleep ?? status?.iAmAsleep ?? false,
      theyAreAsleep: status?.partnerAsleep ?? false,
      myNote: live(_myNote),
      theirNote: live(_theirNote),
    );
  }
}

final cardMoodProvider =
    NotifierProvider<CardMoodNotifier, CardMoods>(CardMoodNotifier.new);
