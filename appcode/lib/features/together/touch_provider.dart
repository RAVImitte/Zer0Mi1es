import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../couple/data/supabase_couple_repository.dart';

/// Who has a finger on the band right now.
class TouchState {
  const TouchState({this.mine = false, this.theirs = false});

  final bool mine;
  final bool theirs;

  bool get together => mine && theirs;

  @override
  bool operator ==(Object other) =>
      other is TouchState && mine == other.mine && theirs == other.theirs;

  @override
  int get hashCode => Object.hash(mine, theirs);
}

final touchProvider =
    NotifierProvider.autoDispose<TouchNotifier, TouchState>(TouchNotifier.new);

/// Live only. Nothing about a touch is stored.
class TouchNotifier extends Notifier<TouchState> {
  static const _beat = Duration(milliseconds: 700);
  static const _stale = Duration(milliseconds: 1900);

  RealtimeChannel? _channel;
  Timer? _heartbeat;
  Timer? _expiry;
  String? _uid;

  @override
  TouchState build() {
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    _uid = ref.watch(currentUserIdProvider);
    final client = ref.watch(supabaseClientProvider);
    if (coupleId != null && _uid != null) {
      final channel = client.channel('touch:$coupleId');
      channel.onBroadcast(event: 'hold', callback: _onRemote).subscribe();
      _channel = channel;
      ref.onDispose(() {
        _heartbeat?.cancel();
        _expiry?.cancel();
        _channel = null;
        client.removeChannel(channel);
      });
    }
    return const TouchState();
  }

  void _onRemote(Map<String, dynamic> payload) {
    if (payload['user_id'] == _uid) return;
    _expiry?.cancel();
    if (payload['down'] == true) {
      _set(TouchState(mine: state.mine, theirs: true));
      _expiry = Timer(
          _stale, () => _set(TouchState(mine: state.mine, theirs: false)));
    } else {
      _set(TouchState(mine: state.mine, theirs: false));
    }
  }

  void hold(bool down) {
    _heartbeat?.cancel();
    _set(TouchState(mine: down, theirs: state.theirs));
    _send(down);
    if (down) _heartbeat = Timer.periodic(_beat, (_) => _send(true));
  }

  void _send(bool down) => _channel?.sendBroadcastMessage(
      event: 'hold', payload: {'user_id': _uid, 'down': down});

  void _set(TouchState next) {
    if (!state.together && next.together) HapticFeedback.heavyImpact();
    state = next;
  }
}
