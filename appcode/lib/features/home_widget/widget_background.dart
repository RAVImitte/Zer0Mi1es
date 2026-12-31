import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/iso_date.dart';
import '../../core/utils/names.dart';
import '../connection/data/supabase_connection_repository.dart';
import '../daily_photo/data/supabase_photo_repository.dart';
import '../daily_question/data/supabase_question_repository.dart';
import '../figure/domain/figure.dart';
import '../figure/domain/looks.dart';
import '../home/presentation/providers/partner_status_provider.dart';
import '../outfit/data/supabase_outfit_repository.dart';
import '../people/data/people.dart';
import '../today/presentation/providers/ritual_providers.dart';
import '../visit/data/visit_repository.dart';
import 'widget_snapshot.dart';

const _channel = MethodChannel('zeromiles/widget');
const _portName = 'zeromiles.widget';

/// Lets the widget borrow this app's sign-in while the app is alive.
///
/// Two copies of one sign-in would each renew it, and the server then signs
/// both out. So the widget asks here first, and only signs in on its own when
/// nobody answers.
void answerWidget([Future<String> Function(String job) run = _withThisApp]) {
  IsolateNameServer.removePortNameMapping(_portName);
  final port = ReceivePort();
  IsolateNameServer.registerPortWithName(port.sendPort, _portName);
  port.listen((message) async {
    if (message case [final String job, final SendPort reply]) {
      final go = ReceivePort();
      reply.send(go.sendPort);
      try {
        // Only starts once the widget has heard us. Otherwise it may already
        // be doing the job itself, and one tap would send two kisses.
        await go.first.timeout(const Duration(seconds: 5));
        reply.send(await run(job));
      } on TimeoutException {
        go.close();
      }
    }
  });
}

Future<String> _withThisApp(String job) =>
    runWidgetJob(job, Supabase.instance.client);

/// Runs in its own small engine, started by `WidgetWorker`.
Future<void> runWidgetEngine() async {
  WidgetsFlutterBinding.ensureInitialized();
  var result = 'failed';
  try {
    final job = await _channel.invokeMethod<String>('job') ?? 'refresh';
    result = await askApp(job) ?? await _alone(job);
  } catch (e) {
    debugPrint('widget job failed: $e');
  }
  await _channel.invokeMethod<void>('done', result);
}

/// Null when nobody took the job, so it is safe to do it here.
@visibleForTesting
Future<String?> askApp(String job) async {
  final app = IsolateNameServer.lookupPortByName(_portName);
  if (app == null) return null;
  final inbox = ReceivePort();
  final answers = StreamIterator<dynamic>(inbox);
  try {
    app.send([job, inbox.sendPort]);
    final heard = await answers.moveNext().timeout(
      const Duration(seconds: 2),
      onTimeout: () => false,
    );
    if (!heard) return null;
    (answers.current as SendPort).send(null);
    final done = await answers.moveNext().timeout(
      const Duration(seconds: 25),
      onTimeout: () => false,
    );
    return done ? answers.current as String : 'unsure';
  } finally {
    inbox.close();
  }
}

Future<String> _alone(String job) async {
  if (!Env.isConfigured) return 'failed';
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  try {
    return await runWidgetJob(job, Supabase.instance.client);
  } finally {
    // A renewed sign-in is saved just after it arrives. Let that finish.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await Supabase.instance.dispose();
  }
}

/// 'sent', 'done', 'failed', or 'unsure' when it may have worked.
Future<String> runWidgetJob(String job, SupabaseClient client) async {
  final uid = client.auth.currentUser?.id;
  if (uid == null) return 'failed';
  if (job == 'refresh') {
    try {
      final (paired, snapshot) = await fetchSnapshot(
        client,
        uid,
      ).timeout(const Duration(seconds: 25));
      paired ? await saveSnapshot(snapshot!) : await clearWidget('unpaired');
      return 'done';
    } catch (e) {
      // Offline, most likely. What is shown stays.
      debugPrint('widget refresh failed: $e');
      return 'failed';
    }
  }
  if (job != 'Kiss' && job != 'Hug') return 'failed';
  try {
    final coupleId = await _coupleId(
      client,
      uid,
    ).timeout(const Duration(seconds: 10));
    if (coupleId == null) return 'failed';
    await SupabaseConnectionRepository(client)
        .sendLoveDrop(coupleId, job)
        .timeout(
          const Duration(seconds: 15),
          onTimeout: () => throw const _Unsure(),
        );
    return 'sent';
  } on _Unsure {
    return 'unsure';
  } catch (e) {
    debugPrint('widget $job failed: $e');
    return 'failed';
  }
}

class _Unsure implements Exception {
  const _Unsure();
}

Future<String?> _coupleId(SupabaseClient client, String uid) async {
  final rows = await client
      .from('couples')
      .select('id, bear_id, bunny_id')
      .or('bear_id.eq.$uid,bunny_id.eq.$uid');
  for (final row in rows) {
    if (row['bear_id'] != null && row['bunny_id'] != null) {
      return row['id'] as String;
    }
  }
  return null;
}

/// Reads everything once. Opens no live connections, because the app may have
/// its own open on the same client.
Future<(bool, WidgetSnapshot?)> fetchSnapshot(
  SupabaseClient client,
  String uid,
) async {
  final id = await _coupleId(client, uid);
  if (id == null) return (false, null);
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final outfits = SupabaseOutfitRepository(client);
  final photos = SupabasePhotoRepository(client);

  final (people, moods, signals, outfit, myOutfit, visit, question) = await (
    PeopleRepository(client).load(id),
    client.from('moods').select('user_id, mood, updated_at').eq('couple_id', id),
    client
        .from('connection_signals')
        .select('user_id, signal_type, created_at')
        .eq('couple_id', id)
        .inFilter('signal_type', ['goodNight', 'goodMorning'])
        .order('created_at', ascending: false)
        .limit(10),
    outfits.watchPartnerOutfit(id).first,
    outfits.watchMyOutfit(id).first,
    VisitRepository(client).load(id).then((plan) => plan?.day),
    SupabaseQuestionRepository(client).todaysQuestion(id),
  ).wait;
  final (shared, theyShared) = await (
    photos.watchTodayPhotos(id).first,
    photos.hasPartnerUploadedPhoto(id),
  ).wait;

  String? moodOf({required bool mine}) {
    for (final row in moods) {
      if ((row['user_id'] == uid) == mine) return moodNow(row, DateTime.now());
    }
    return null;
  }

  DateTime? asleepUntil({required bool mine}) {
    for (final row in signals) {
      if ((row['user_id'] == uid) != mine) continue;
      final at = DateTime.tryParse('${row['created_at']}');
      return stillAsleep(row['signal_type'] as String?, at, DateTime.now())
          ? at!.add(kSleepLasts)
          : null;
    }
    return null;
  }

  final role = prefs.getString(CacheKeys.myRole);
  final theirRole = role == CoupleRole.bear
      ? CoupleRole.bunny
      : CoupleRole.bear;
  final turned = prefs.getStringList(CacheKeys.turnedCards) ?? const [];
  final day = sharedDay();
  final until = asleepUntil(mine: false);
  final theirFigure = figureOf(people.partner?.figure, theirRole);
  final myFigure = figureOf(people.me?.figure, role);
  return (
    true,
    WidgetSnapshot(
      coupleId: id,
      name: firstName(people.partner?.name),
      zone: people.partner?.timezone,
      mood: moodOf(mine: false),
      asleep: until != null,
      asleepUntil: until,
      myMood: moodOf(mine: true),
      iAmAsleep: asleepUntil(mine: true) != null,
      figure: theirFigure,
      clothes: clothesFromRow(outfit) ?? Clothes.defaultFor(theirRole, theirFigure.gender),
      myFigure: myFigure,
      myClothes: clothesFromRow(myOutfit) ?? Clothes.defaultFor(role, myFigure.gender),
      visit: visit,
      day: day,
      question: pairStatus(
        questionPair(question),
        opened: turned.contains(questionCardId(question.connectionId)),
      ),
      photo: pairStatus(
        pairState(
          mine: shared.any((photo) => photo.userId == uid),
          theirs: theyShared,
        ),
        opened: turned.contains(photoCardId(day)),
      ),
    ),
  );
}
