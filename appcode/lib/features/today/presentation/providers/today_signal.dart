import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/data/supabase_auth_repository.dart';
import '../../../couple/data/supabase_couple_repository.dart';

/// A reason to look again. [routine] ones can be skipped when there is nothing
/// left to wait for.
@immutable
class LookAgain {
  const LookAgain(this.count, {this.routine = false});

  final int count;
  final bool routine;
}

/// Says when the partner may have added today's answer or photo.
///
/// The database keeps their row hidden until yours is in, so it never announces
/// the change either. The two apps tell each other instead, and only that
/// something was added, never what.
final todaySignalProvider =
    NotifierProvider<TodaySignal, LookAgain>(TodaySignal.new);

class TodaySignal extends Notifier<LookAgain> {
  /// Covers a partner on an older version, or a message lost on a bad line.
  static const every = Duration(seconds: 45);

  RealtimeChannel? _channel;
  String? _uid;

  @override
  LookAgain build() {
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    final uid = _uid = ref.watch(currentUserIdProvider);
    if (coupleId == null || uid == null) return const LookAgain(0);
    final client = ref.watch(supabaseClientProvider);
    var joined = false;
    final channel = client.channel('today:$coupleId');
    channel.onBroadcast(
      event: 'added',
      callback: (payload) {
        if (payload['user_id'] != uid) _look();
      },
    ).subscribe((status, _) {
      if (status != RealtimeSubscribeStatus.subscribed) return;
      // Back after a break: something may have been missed.
      if (joined) _look();
      joined = true;
    });
    _channel = channel;
    final life = AppLifecycleListener(onShow: _look);
    final timer = Timer.periodic(every, (_) {
      final life = WidgetsBinding.instance.lifecycleState;
      if (life == null || life == AppLifecycleState.resumed) {
        _look(routine: true);
      }
    });
    ref.onDispose(() {
      _channel = null;
      timer.cancel();
      life.dispose();
      client.removeChannel(channel);
    });
    return const LookAgain(0);
  }

  void _look({bool routine = false}) {
    if (ref.mounted) state = LookAgain(state.count + 1, routine: routine);
  }

  Future<void> tell() async => _channel
      ?.sendBroadcastMessage(event: 'added', payload: {'user_id': _uid});
}

/// Lets the partner's app know. What was added is already saved, so a failure
/// here must never look like one.
Future<void> tellPartner(WidgetRef ref) async {
  try {
    await ref.read(todaySignalProvider.notifier).tell();
  } catch (e) {
    debugPrint('today signal: $e');
  }
}
