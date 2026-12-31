import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/time/clock_provider.dart';
import '../../core/widgets/card_sheet.dart';
import '../connection/data/supabase_connection_repository.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/presentation/home_sheets.dart';
import '../home/presentation/providers/partner_status_provider.dart';
import 'day_hours.dart';
import 'hours_providers.dart';

/// "Both free tonight, 8 to 10 pm", for places that lead to the hours page.
String? overlapLine(Overlap? overlap, DateTime now) {
  if (overlap == null) return null;
  final when = whenText(overlap, now);
  return 'Both ${overlap.word} ${when[0].toLowerCase()}${when.substring(1)}';
}

/// Asks the partner to talk. [fromHours] leaves out the way to a page that is
/// already open.
Future<void> requestTalk(
  BuildContext context,
  WidgetRef ref,
  String partner, {
  bool fromHours = false,
}) async {
  final id = ref.read(activeCoupleIdProvider).value;
  if (id == null) return;
  final type = await askToTalk(
    context,
    partner,
    bestTime: fromHours
        ? null
        : overlapLine(ref.read(overlapProvider), ref.read(nowProvider)),
  );
  if (type == null || !context.mounted) return;
  if (type == 'hours') {
    await context.push(AppRoutes.hours);
    return;
  }
  try {
    await ref.read(connectionRepositoryProvider).sendSignal(id, type);
    if (!context.mounted) return;
    ref.invalidate(partnerStatusProvider);
    if (fromHours) notify(context, 'Asked $partner to talk.');
  } catch (e) {
    debugPrint('talk request: $e');
    if (context.mounted) {
      notify(context,
          'Request not sent. Check your connection and try again.');
    }
  }
}
