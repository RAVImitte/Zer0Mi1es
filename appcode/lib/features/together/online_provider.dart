import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../couple/data/supabase_couple_repository.dart';

/// True while the partner has the app open. Live only: nothing is stored, so
/// there is no "last seen" to read into.
final partnerOnlineProvider =
    NotifierProvider<PartnerOnline, bool>(PartnerOnline.new);

class PartnerOnline extends Notifier<bool> {
  /// A lift or a tunnel should not make the light flicker.
  static const _grace = Duration(seconds: 5);

  Timer? _leaving;

  @override
  bool build() {
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    final uid = ref.watch(currentUserIdProvider);
    if (coupleId == null || uid == null) return false;
    final client = ref.watch(supabaseClientProvider);
    final channel = client.channel(
      'online:$coupleId',
      opts: RealtimeChannelConfig(key: uid),
    );
    var joined = false;
    var open = true;

    void sync() {
      final here = channel.presenceState().any(
            (one) => one.key != uid && one.presences.isNotEmpty,
          );
      _leaving?.cancel();
      if (here) {
        state = true;
      } else if (state) {
        _leaving = Timer(_grace, () => state = false);
      }
    }

    Future<void> show() async {
      if (!joined) return;
      try {
        await (open ? channel.track(const {'here': true}) : channel.untrack());
      } catch (e) {
        debugPrint('online light: $e');
      }
    }

    channel
        .onPresenceSync((_) => sync())
        .onPresenceJoin((_) => sync())
        .onPresenceLeave((_) => sync())
        .subscribe((status, _) {
      joined = status == RealtimeSubscribeStatus.subscribed;
      show();
    });

    final life = AppLifecycleListener(
      onHide: () {
        open = false;
        show();
      },
      onShow: () {
        open = true;
        show();
      },
    );
    ref.onDispose(() {
      _leaving?.cancel();
      life.dispose();
      client.removeChannel(channel);
    });
    return false;
  }
}
