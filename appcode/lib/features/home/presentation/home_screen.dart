import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/table_page.dart';
import '../../auth/data/supabase_auth_repository.dart';
import '../../connection/data/supabase_connection_repository.dart';
import '../../connection/domain/love_drop_message.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../home_widget/widget_sync.dart';
import '../../notifications/data/push_notification_service.dart';
import '../../people/data/people.dart';
import '../../today/presentation/providers/ritual_providers.dart';
import '../../today/presentation/widgets/outfit_sheet.dart';
import '../../together/touch_provider.dart';
import '../../visit/data/visit_repository.dart';
import '../../voice_drop/presentation/providers/voice_providers.dart';
import 'home_copy.dart';
import 'home_sheets.dart';
import 'home_view.dart';
import 'providers/couple_state.dart';
import 'providers/home_providers.dart';
import 'providers/partner_status_provider.dart';
import 'widgets/dealt_stack.dart';
import 'widgets/gesture_art.dart';
import 'widgets/home_cards.dart';
import 'widgets/talk_strip.dart';

/// Set when someone asks to see the first-run cards again.
final guideRequestedProvider =
    NotifierProvider<GuideRequested, bool>(GuideRequested.new);

class GuideRequested extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final _view = GlobalKey<HomeViewState>();
  static const _sleepGrace = Duration(seconds: 5);
  Timer? _sleepTimer;
  bool _pendingSleep = false;
  bool _guide = false;
  DateTime? _leftAt;

  /// Asleep when the cards were left, so the morning greeting is honest.
  bool _awayWhileAsleep = false;

  StreamSubscription<Uri?>? _widgetTaps;

  /// The tap that started the app counts once, however often Home is rebuilt.
  static bool _openedFromWidget = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _widgetTaps?.cancel();
    cancelHomeWidget();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    unawaited(_quietly('notifications',
        () => ref.read(pushNotificationServiceProvider).initialize()));
    unawaited(_quietly('time zone', () async {
      final zone = await FlutterTimezone.getLocalTimezone();
      if (mounted) await ref.read(authRepositoryProvider).syncTimezone(zone);
    }));
    unawaited(_quietly('widget', _listenToWidget));
    final prefs = await SharedPreferences.getInstance();
    if (mounted && !(prefs.getBool(CacheKeys.howSeen) ?? false)) {
      setState(() => _guide = true);
    }
    // Covers the couple already being cached before this screen listened.
    if (mounted) await _checkAway();
  }

  Future<void> _quietly(String what, Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      debugPrint('$what setup failed: $e');
    }
  }

  Future<void> _listenToWidget() async {
    if (!Platform.isAndroid) return;
    _widgetTaps = HomeWidget.widgetClicked.listen(_openFromWidget);
    if (_openedFromWidget) return;
    _openedFromWidget = true;
    await _openFromWidget(await HomeWidget.initiallyLaunchedFromHomeWidget());
  }

  /// zeromiles://widget/question opens the question, and so on.
  Future<void> _openFromWidget(Uri? link) async {
    if (link?.host != 'widget' || link!.pathSegments.isEmpty) return;
    final what = link.pathSegments.first;
    if (!const {'question', 'photo', 'visit', 'me', 'partner'}.contains(what)) {
      return;
    }
    await ref
        .read(activeCoupleIdProvider.future)
        .timeout(const Duration(seconds: 8));
    if (!mounted) return;
    // Whatever was open before closes, so Back always leads Home.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await _open(what);
  }

  Future<void> _checkAway() async {
    await ref.read(awayDropsProvider.notifier).check();
    if (mounted) {
      setState(() => _awayWhileAsleep = ref.read(cardMoodProvider).iAmAsleep);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt = DateTime.now();
      // Locking the phone is how most people say good night.
      unawaited(_sendSleep());
      flushHomeWidget(ref);
    }
    if (state == AppLifecycleState.resumed && _leftAt != null) {
      _leftAt = null;
      ref.read(cardMoodProvider.notifier).refreshNotes();
      _checkAway();
    }
  }

  // What Home can do -----------------------------------------------------

  String get _partner => firstName(ref.read(partnerNameProvider).value);

  Future<bool> _try(Future<void> Function() run, String failed) async {
    try {
      await run();
      return true;
    } catch (e) {
      debugPrint('$failed $e');
      if (mounted) notify(context, '$failed Check your connection and try again.');
      return false;
    }
  }

  Future<bool> _send(String type) async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return false;
    return _try(
      () => ref.read(connectionRepositoryProvider).sendLoveDrop(id, type),
      '$type not sent.',
    );
  }

  Future<void> _open(String what) async {
    if (what == 'figure') {
      unawaited(context.push(AppRoutes.figure));
      return;
    }
    if (ref.read(activeCoupleIdProvider).value == null) {
      unawaited(context.push(AppRoutes.couple));
      return;
    }
    switch (what) {
      case 'question':
        unawaited(context.push(AppRoutes.question));
      case 'photo':
        unawaited(context.push(AppRoutes.photo));
      case 'outfit':
        await showOutfitSheet(context);
      case 'visit':
        unawaited(context.push(AppRoutes.visit));
      case 'us':
        unawaited(context.push(AppRoutes.us));
      case 'voice':
        unawaited(context.push(AppRoutes.voice));
      case 'promise':
        unawaited(context.push(AppRoutes.promises));
      case 'note':
        await _note();
      case 'talk':
        await _talk();
      case 'me':
        await _aboutMe();
      case 'partner':
        await _aboutPartner();
    }
  }

  Future<void> _note() async {
    final id = ref.read(activeCoupleIdProvider).value!;
    await writeNote(
      context,
      _partner,
      onSend: (note) async {
        try {
          await ref.read(connectionRepositoryProvider).sendLoveDrop(id, 'Note',
              message: note.text, emoji: note.emoji);
          ref
              .read(cardMoodProvider.notifier)
              .noteSent(note.text, note.emoji);
          _view.currentState?.playMine('Note');
          return true;
        } catch (e) {
          debugPrint('note failed: $e');
          return false;
        }
      },
    );
  }

  Future<void> _talk() async {
    final id = ref.read(activeCoupleIdProvider).value!;
    final type = await askToTalk(context, _partner);
    if (type == null || !mounted) return;
    final sent = await _try(
      () => ref.read(connectionRepositoryProvider).sendSignal(id, type),
      'Request not sent.',
    );
    if (sent) ref.invalidate(partnerStatusProvider);
  }

  Future<void> _aboutMe() async {
    final id = ref.read(activeCoupleIdProvider).value!;
    final now = ref.read(cardMoodProvider);
    final picked = await showMySheet(
      context,
      figure: ref.read(myFigureProvider),
      clothes: _clothes(mine: true),
      partnerName: _partner,
      mood: now.myMood,
      asleep: now.iAmAsleep,
    );
    if (picked == null || !mounted) return;
    switch (picked) {
      case MyOutfit():
        await showOutfitSheet(context);
      case MySleep():
        _sleep();
      case MyMood(:final mood):
        final moods = ref.read(cardMoodProvider.notifier)..setMyMood(mood);
        final saved = await _try(
          () => ref.read(connectionRepositoryProvider).updateMood(id, mood),
          'Mood not changed.',
        );
        if (!saved) moods.setMyMood(null);
    }
  }

  Future<void> _aboutPartner() async {
    final moods = ref.read(cardMoodProvider);
    final clock = ref.read(partnerClockProvider);
    await showPartnerSheet(
      context,
      name: _partner,
      figure: ref.read(partnerFigureProvider),
      clothes: _clothes(mine: false),
      dressed: ref.read(partnerClothesProvider) != null,
      face: faceForMood(moods.theirMood, asleep: moods.theyAreAsleep),
      mood: moods.theyAreAsleep ? 'Asleep' : moods.theirMood,
      when: clock == null
          ? null
          : [clockText(clock.time), ?clock.offset].join(', '),
      scene: clock?.scene ?? ref.read(mySceneProvider),
      note: moods.theirNote,
    );
  }

  /// Good night waits a few seconds, so a second thought never reaches the
  /// partner as another notification.
  void _sleep() {
    final moods = ref.read(cardMoodProvider.notifier);
    final asleep = !ref.read(cardMoodProvider).iAmAsleep;
    HapticFeedback.lightImpact();
    moods.setMyAsleep(asleep);
    if (_sleepTimer != null) {
      // Back to what the partner already knows.
      _sleepTimer!.cancel();
      _sleepTimer = null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      return;
    }
    _pendingSleep = asleep;
    _sleepTimer = Timer(_sleepGrace, _sendSleep);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: _sleepGrace,
        content: Text(asleep
            ? 'Telling $_partner good night'
            : 'Telling $_partner good morning'),
        action: SnackBarAction(label: 'Undo', onPressed: _undoSleep),
      ));
  }

  void _undoSleep() {
    if (_sleepTimer == null || !mounted) return;
    _sleep();
  }

  Future<void> _sendSleep() async {
    if (_sleepTimer == null) return;
    _sleepTimer!.cancel();
    _sleepTimer = null;
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    final asleep = _pendingSleep;
    final moods = ref.read(cardMoodProvider.notifier);
    final saved = await _try(
      () => ref
          .read(connectionRepositoryProvider)
          .sendSignal(id, asleep ? 'goodNight' : 'goodMorning'),
      asleep ? 'Good night not sent.' : 'Good morning not sent.',
    );
    if (!saved && mounted) moods.setMyAsleep(!asleep);
  }

  Future<void> _reply(TalkSignal talk, String status) async {
    final hidden = ref.read(dismissedTalkIdsProvider.notifier);
    hidden.add(talk.id);
    final saved = await _try(
      () => ref
          .read(connectionRepositoryProvider)
          .acknowledgeSignal(talk.id, status),
      'Answer not sent.',
    );
    if (!saved) {
      hidden.remove(talk.id);
    } else if (status == 'yes' && mounted) {
      await openTalkApps(context, talk.type);
    }
  }

  Future<void> _readNote(SeatNote note, {required bool mine}) async {
    final away = await readNote(
      context,
      title: mine ? 'Your note to $_partner' : 'From $_partner',
      text: note.text,
      emoji: note.emoji,
    );
    if (away) {
      ref.read(cardMoodProvider.notifier).dismissNote(mine: mine);
    }
  }

  Clothes _clothes({required bool mine}) => mine
      ? ref.read(myClothesProvider) ??
          Clothes.defaultFor(ref.read(myRoleProvider).value)
      : ref.read(partnerClothesProvider) ??
          Clothes.defaultFor(ref.read(partnerRoleProvider).value);

  Future<void> _closeGuide() async {
    setState(() => _guide = false);
    ref.read(guideRequestedProvider.notifier).set(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(CacheKeys.howSeen, true);
  }

  // Drawing ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    bindHomeWidget(ref);
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    final couple = ref.watch(activeCoupleIdProvider);
    // Both sit above the early return: a couple that loads late must still
    // trigger the check, and the result must survive until it is shown.
    ref.listen(activeCoupleIdProvider.select((v) => v.value), (before, now) {
      if (now != null && before != now) _checkAway();
    });
    final awayDrops = ref.watch(awayDropsProvider);
    if (couple.isLoading && !couple.hasValue) {
      return const TableSurface(child: TableLoading(label: 'Loading'));
    }

    if (coupleId != null) {
      ref.listen(loveDropsProvider(coupleId), (before, next) {
        final drop = next.value;
        if (drop == null || identical(before?.value, drop)) return;
        _view.currentState?.receive(AwayDrop(
          type: drop.type,
          message: drop.message,
          emoji: drop.emoji,
          createdAt: DateTime.now(),
        ));
        ref.read(awayDropsProvider.notifier).sawLive();
      });
    }

    final partner = firstName(ref.watch(partnerNameProvider).value);
    final moods = ref.watch(cardMoodProvider);
    final now = ref.watch(nowProvider);
    final theirClock = ref.watch(partnerClockProvider);
    final myScene = ref.watch(mySceneProvider);
    ref.watch(myRoleProvider);
    ref.watch(partnerRoleProvider);
    final visit = ref.watch(visitTextProvider);
    final visitDay = ref.watch(visitDateProvider).value;
    final today = ref.watch(todayStatusProvider);

    final data = HomeData(
      partnerName: partner,
      partner: coupleId == null
          ? null
          : Seat(
              name: partner,
              time: theirClock == null ? null : clockText(theirClock.time),
              offset: theirClock?.offset,
              mood: moods.theyAreAsleep ? 'Asleep' : moods.theirMood,
              face: faceForMood(moods.theirMood, asleep: moods.theyAreAsleep),
              figure: ref.watch(partnerFigureProvider),
              clothes: _clothes(mine: false),
              dressed: ref.watch(partnerClothesProvider) != null,
              scene: theirClock?.scene ?? myScene,
              note: moods.theirNote?.text,
              noteEmoji: moods.theirNote?.emoji,
            ),
      me: Seat(
        name: 'You',
        time: clockText(now),
        mood: moods.iAmAsleep ? 'Asleep' : moods.myMood,
        face: faceForMood(moods.myMood, asleep: moods.iAmAsleep),
        figure: ref.watch(myFigureProvider),
        clothes: _clothes(mine: true),
        dressed: ref.watch(myClothesProvider) != null,
        scene: myScene,
        note: moods.myNote?.text,
        noteEmoji: moods.myNote?.emoji,
      ),
      cards: homeCards(
        today: today,
        me: ref.watch(myFigureProvider),
        myClothes: _clothes(mine: true),
        dressed: ref.watch(myClothesProvider) != null,
        partner: ref.watch(partnerFigureProvider),
        partnerClothes: _clothes(mine: false),
        theirMood: moods.theirMood,
        newVoices: ref.watch(newVoiceCountProvider),
        daysLeft: visitDay == null ? null : daysUntil(visitDay, now),
        myPhoto: _myPhoto(),
      ),
      band: coupleId == null
          ? null
          : bandText(
              partner: partner,
              iAmAsleep: moods.iAmAsleep,
              theyAreAsleep: moods.theyAreAsleep,
              myHour: now.hour,
              theirHour: theirClock?.time.hour,
              theirTime:
                  theirClock == null ? null : clockText(theirClock.time),
            ),
      touch: coupleId == null
          ? const TouchState()
          : ref.watch(touchProvider),
      header: coupleId == null ? null : visit,
    );

    return TableSurface(
      resize: false,
      child: HomeView(
        key: _view,
        data: data,
        onSend: _send,
        onOpen: _open,
        onSettings: () => context.push(AppRoutes.settings),
        onPair: () => context.push(AppRoutes.couple),
        onHold: (down) => ref.read(touchProvider.notifier).hold(down),
        onOpenHeader: () => context.push(AppRoutes.visit),
        onTapTheirNote: moods.theirNote == null
            ? null
            : () => _readNote(moods.theirNote!, mine: false),
        onTapMyNote: moods.myNote == null
            ? null
            : () => _readNote(moods.myNote!, mine: true),
        talk: _talkStrip(partner),
        overlay: _overlay(partner, data, awayDrops),
      ),
    );
  }

  /// Today's photo on its card. Until it has loaded, the card shows a drawing.
  Widget? _myPhoto() {
    final photo = ref.watch(todayPhotosPairProvider).value?.mine;
    if (photo == null) return null;
    final link = ref.watch(photoUrlProvider(photo.storagePath)).value;
    if (link == null) return null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        link,
        fit: BoxFit.cover,
        cacheWidth: 300,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }

  Widget? _talkStrip(String partner) {
    final talk = ref
        .watch(partnerStatusProvider)
        .unwrapPrevious()
        .asData
        ?.value
        .talk;
    if (talk == null) return null;
    // Hiding "waiting" must not also hide the answer when it comes.
    final key = talk.fromMe ? '${talk.id}:${talk.status}' : talk.id;
    if (ref.watch(dismissedTalkIdsProvider).contains(key)) return null;
    return TalkStrip(
      talk: talk,
      partnerName: partner,
      onReply: (status) => _reply(talk, status),
      onHide: () => ref.read(dismissedTalkIdsProvider.notifier).add(key),
    );
  }

  Widget? _overlay(String partner, HomeData data, List<AwayDrop> drops) {
    if (_guide || ref.watch(guideRequestedProvider)) {
      return DealtStack(
        key: const ValueKey('guide'),
        title: 'How Zero Miles works',
        doneLabel: 'Start',
        onDone: _closeGuide,
        cards: const [
          DealtCard(
            title: 'This is you two',
            body: 'Your partner stands on the left, under their own sky. You '
                'are on the right. Tap yourself to set your mood, outfit or '
                'say good night.',
          ),
          DealtCard(
            title: 'Send love',
            body: 'Hold the Love card, slide to Kiss, Hug or Sorry, and let '
                'go. It sends straight away.',
          ),
          DealtCard(
            title: 'Slide the cards',
            body: 'Yellow means it’s your turn. There’s a new question and photo each day. You see each '
                'other’s once you’ve both added yours.',
          ),
        ],
      );
    }
    if (drops.isEmpty) return null;
    return DealtStack(
      key: ValueKey(drops.first.createdAt),
      title: _awayWhileAsleep
          ? '$partner left these while you slept'
          : '$partner left these for you',
      doneLabel: 'Done',
      onDone: () => ref.read(awayDropsProvider.notifier).clear(),
      cards: [
        for (final drop in drops)
          DealtCard(
            title: drop.count > 1 ? '${drop.type} × ${drop.count}' : drop.type,
            time: clockText(drop.createdAt.toLocal()),
            body: (drop.message ?? '').isEmpty
                ? null
                : [
                    if ((drop.emoji ?? '').isNotEmpty) drop.emoji!,
                    drop.message!,
                  ].join(' '),
            art: (drop.message ?? '').isEmpty
                ? GestureArt(
                    type: drop.type,
                    me: data.me.figure,
                    myClothes: data.me.clothes,
                    partner: (data.partner ?? data.me).figure,
                    partnerClothes: (data.partner ?? data.me).clothes,
                  )
                : null,
          ),
      ],
    );
  }
}
