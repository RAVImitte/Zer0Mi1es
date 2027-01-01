import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/splash_screen.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/table_page.dart';
import '../../auth/data/supabase_auth_repository.dart';
import '../../connection/data/supabase_connection_repository.dart';
import '../../connection/domain/love_drop_message.dart';
import '../../dates/dress_up.dart';
import '../../dates/special_date.dart';
import '../../dates/special_date_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/domain/looks.dart';
import '../../home_widget/widget_sync.dart';
import '../../hours/day_hours.dart';
import '../../hours/hours_providers.dart';
import '../../hours/request_talk.dart';
import '../../matches/match_providers.dart';
import '../../meetings/meeting.dart';
import '../../meetings/meeting_repository.dart';
import '../../notifications/data/push_notification_service.dart';
import '../../people/data/people.dart';
import '../../pet/pet_repository.dart';
import '../../streaks/streak_repository.dart';
import '../../today/presentation/providers/ritual_providers.dart';
import '../../today/presentation/widgets/outfit_sheet.dart';
import '../../together/online_provider.dart';
import '../../together/touch_provider.dart';
import '../../visit/data/visit_repository.dart';
import '../../voice_drop/domain/voice_drop.dart';
import '../../voice_drop/presentation/providers/voice_providers.dart';
import '../../voice_drop/presentation/voice_player.dart';
import '../card_photos.dart';
import '../home_memory.dart';
import '../home_ready.dart';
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

  /// Long enough that brushing the button never wipes how someone feels.
  static const _comfortAfter = Duration(seconds: 2);
  Timer? _comfortTimer;
  DateTime? _heldAt;
  bool _pendingSleep = false;
  bool _guide = false;
  int _guideAt = 0;
  DateTime? _leftAt;

  /// Home stays behind the heart until it can be drawn whole, and then never
  /// goes back.
  bool _whole = false;
  bool _warming = false;
  static const _patience = Duration(seconds: 5);
  bool _waitedEnough = false;
  Timer? _patienceTimer;

  /// Known whether anything was left. Until then nothing may celebrate, or it
  /// would play out of sight behind the cards.
  bool _checked = false;

  /// A note tapped above someone's head: whose, and what it says.
  ({SeatNote note, bool mine})? _reading;

  /// Asleep when the cards were left, so the morning greeting is honest.
  bool _awayWhileAsleep = false;

  StreamSubscription<Uri?>? _widgetTaps;
  StreamSubscription<String>? _noticeTaps;

  /// The tap that started the app counts once, however often Home is rebuilt.
  static bool _openedFromWidget = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _patienceTimer = Timer(_patience, () {
      if (mounted && !_whole) setState(() => _waitedEnough = true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _patienceTimer?.cancel();
    _sleepTimer?.cancel();
    _comfortTimer?.cancel();
    _widgetTaps?.cancel();
    _noticeTaps?.cancel();
    cancelHomeWidget();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openWhenReady() {
    if (_whole) return;
    // Without a couple id, Home would wrongly ask them to pair.
    if (_waitedEnough && ref.read(activeCoupleIdProvider).hasValue) {
      _whole = true;
      return;
    }
    if (!ref.watch(homeReadyProvider) || _warming) return;
    final photos = ref.read(rememberedProvider)?.photos;
    final files = [
      for (final photo in [photos?.mine, photos?.theirs])
        if (photo != null) ?CardPhotos.saved(photo.storagePath),
    ];
    if (files.isEmpty) {
      _whole = true;
      return;
    }
    _warming = true;
    Future.wait([
      for (final file in files)
        precacheImage(CardPhotos.image(file), context, onError: (_, _) {}),
    ]).timeout(const Duration(milliseconds: 400), onTimeout: () => []).then((_) {
      if (mounted) setState(() => _whole = true);
    });
  }

  Future<void> _start() async {
    unawaited(_quietly('notifications', _listenToNotifications));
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

  Future<void> _listenToNotifications() async {
    final push = ref.read(pushNotificationServiceProvider);
    push.homeInFront =
        () => mounted && (ModalRoute.of(context)?.isCurrent ?? false);
    _noticeTaps = push.taps.listen(_goTo);
    final opened = await push.start();
    await push.clearAll();
    if (opened != null) unawaited(_quietly('notification', () => _goTo(opened)));
    // Last, because the first time it waits for an answer.
    await push.register();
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
    await _goTo(what);
  }

  /// From outside the app: the widget, or a notification.
  Future<void> _goTo(String what) async {
    await ref
        .read(activeCoupleIdProvider.future)
        .timeout(const Duration(seconds: 8));
    if (!mounted) return;
    // Whatever was open before closes, so Back always leads Home.
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (what != 'home') await _open(what);
  }

  Future<void> _checkAway() async {
    final paired = ref.read(activeCoupleIdProvider).value != null;
    await ref.read(awayDropsProvider.notifier).check();
    if (mounted) {
      setState(() {
        _awayWhileAsleep = ref.read(cardMoodProvider).iAmAsleep;
        _checked = _checked || paired;
      });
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
      unawaited(_quietly('notifications',
          () => ref.read(pushNotificationServiceProvider).clearAll()));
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
    final sent = await _try(
      () => ref.read(connectionRepositoryProvider).sendLoveDrop(id, type),
      '$type not sent.',
    );
    if (sent && mounted) ref.invalidate(petProvider);
    return sent;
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
      case 'pet':
        unawaited(context.push(AppRoutes.pet));
      case 'dates':
        unawaited(context.push(AppRoutes.dates));
      case 'voice':
        unawaited(context.push(AppRoutes.voice));
      case 'draw':
        unawaited(context.push(AppRoutes.canvas));
      case 'box':
        unawaited(context.push(AppRoutes.box));
      case 'promise':
        unawaited(context.push(AppRoutes.promises));
      case 'note':
        await _note();
      case 'talk':
        await requestTalk(context, ref, _partner);
      case 'me' || 'partner':
        _look(what);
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
          ref.invalidate(petProvider);
          return true;
        } catch (e) {
          debugPrint('note failed: $e');
          return false;
        }
      },
    );
  }

  /// Someone who picks a mood is up, and should look it.
  Future<void> _feel(String mood) async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    final saved = await _changeMood(id, mood);
    if (saved && mounted && ref.read(cardMoodProvider).iAmAsleep) _sleep();
  }

  /// The widget can ask for this while Home is still behind the heart.
  String? _lookLater;

  void _look(String who) {
    final view = _view.currentState;
    _lookLater = view == null ? who : null;
    who == 'me' ? view?.lookAtMe() : view?.lookAtPartner();
  }

  void _holdingHands(bool together) {
    _comfortTimer?.cancel();
    if (!together) return;
    _comfortTimer = Timer(_comfortAfter, () {
      _heldAt = DateTime.now();
      _comfort();
    });
  }

  /// A kiss, hug or sorry can help when you are not both here to hold hands.
  /// Only the person who feels it decides whether it did.
  void _offerComfort(String type) {
    if (!const {'Kiss', 'Hug', 'Sorry'}.contains(type) ||
        !isHardMood(ref.read(cardMoodProvider).myMood)) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 10),
        persist: false,
        content: Text(comfortText(type, _partner)),
        action: SnackBarAction(
          label: 'Yes',
          onPressed: () {
            final id = ref.read(activeCoupleIdProvider).value;
            if (mounted && id != null) _changeMood(id, kCalm);
          },
        ),
      ));
  }

  /// Holding hands turns a hard mood calm. Each phone changes only its own
  /// person, who can take it back.
  Future<void> _comfort() async {
    final id = ref.read(activeCoupleIdProvider).value;
    final before = ref.read(cardMoodProvider).myMood;
    if (!mounted || id == null || before == null || !isHardMood(before)) {
      return;
    }
    if (!await _changeMood(id, kCalm) || !mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('Holding hands with $_partner calmed you down'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (mounted) _changeMood(id, before);
          },
        ),
      ));
  }

  Future<bool> _changeMood(String id, String mood) async {
    final moods = ref.read(cardMoodProvider.notifier)..setMyMood(mood);
    final saved = await _try(
      () => ref.read(connectionRepositoryProvider).updateMood(id, mood),
      'Mood not changed.',
    );
    if (!saved && mounted) moods.setMyMood(null);
    return saved;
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
    if (!mounted) return;
    saved ? ref.invalidate(petProvider) : moods.setMyAsleep(!asleep);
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

  /// Celebrates what you have in common, once a day each, and only while Home
  /// is in plain sight.
  void _celebrate({required bool covered}) {
    final done = ref.watch(celebratedProvider);
    final matches = ref.watch(matchesProvider);
    final day = ref.watch(sharedDayProvider);
    if (covered || done == null || matches.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      for (final match in matches) {
        final seen = ref.read(celebratedProvider);
        if (seen == null || seen.contains('$day ${match.id}')) continue;
        ref.read(celebratedProvider.notifier).add(day, match);
        _view.currentState?.celebrate(match);
      }
    });
  }

  Clothes _clothes({required bool mine}) => mine
      ? ref.read(myClothesProvider) ??
          Clothes.defaultFor(ref.read(myRoleProvider).value,
              ref.read(myFigureProvider).gender)
      : ref.read(partnerClothesProvider) ??
          Clothes.defaultFor(ref.read(partnerRoleProvider).value,
              ref.read(partnerFigureProvider).gender);

  Future<void> _closeGuide() async {
    setState(() {
      _guide = false;
      _guideAt = 0;
    });
    ref.read(guideRequestedProvider.notifier).set(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(CacheKeys.howSeen, true);
  }

  // Drawing ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    bindHomeWidget(ref);
    final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
    // Both sit above the early return: a couple that loads late must still
    // trigger the check, and the result must survive until it is shown.
    ref.listen(activeCoupleIdProvider.select((v) => v.value), (before, now) {
      if (now != null && before != now) _checkAway();
    });
    final awayDrops = ref.watch(awayDropsProvider);
    ref.listen(homeToRememberProvider, (_, now) {
      if (now == null) return;
      ref.read(homeMemoryProvider.notifier).keep(now);
      if (ref.read(homeMemoryProvider) == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(homeMemoryProvider.notifier).letGo();
      });
    });
    _openWhenReady();
    if (_whole && _lookLater != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final who = _lookLater;
        if (mounted && who != null) _look(who);
      });
    }

    if (coupleId != null) {
      ref.listen(touchProvider.select((touch) => touch.together),
          (_, together) => _holdingHands(together));
      ref.listen(todayStatusProvider, (before, now) {
        if (before == null || now == null) return;
        final words = partnerAdded(before.question, now.question,
                photo: false, partner: _partner) ??
            partnerAdded(before.photo, now.photo,
                photo: true, partner: _partner);
        if (words == null) return;
        HapticFeedback.lightImpact();
        _view.currentState?.say(words);
      });
      ref.listen(cardMoodProvider.select((moods) => moods.theirMood),
          (before, now) {
        if (!isHardMood(before) || now != kCalm) return;
        // Yours to claim only if you were just holding hands.
        final held = _heldAt;
        final together = held != null &&
            DateTime.now().difference(held) < const Duration(seconds: 15);
        _view.currentState?.say(together
            ? 'You calmed $_partner down'
            : '$_partner feels calmer now');
      });
      ref.listen(loveDropsProvider(coupleId), (before, next) {
        final drop = next.value;
        if (drop == null || identical(before?.value, drop)) return;
        ref.invalidate(petProvider);
        final arrived = AwayDrop(
          type: drop.type,
          message: drop.message,
          emoji: drop.emoji,
          createdAt: drop.createdAt ?? DateTime.now(),
        );
        final away = ref.read(awayDropsProvider.notifier);
        // Home may still be behind the heart, with nowhere to play it.
        if (drop.type == 'Note' || _view.currentState == null) {
          HapticFeedback.mediumImpact();
          away.addLive(arrived);
        } else {
          // The hug first, the question after.
          _view.currentState?.receive(arrived).then((_) {
            if (mounted) _offerComfort(arrived.type);
          });
          away.sawLive();
        }
      });
    }

    final partner = firstName(ref.watch(partnerNameProvider).value);
    final moods = ref.watch(cardMoodProvider);
    final now = ref.watch(nowProvider);
    final theirClock = ref.watch(partnerClockProvider);
    final myScene = ref.watch(mySceneProvider);
    ref.watch(myRoleProvider);
    ref.watch(partnerRoleProvider);
    final visitDay = ref.watch(knownVisitPlanProvider)?.day;
    final stage = ref.watch(visitStageProvider);
    final special = ref.watch(nextDateProvider);
    final party = ref.watch(todaysDateProvider);
    // Meeting beats everything. A birthday or anniversary only shows on the day
    // and the day before.
    final meeting = visitDay != null && daysUntil(visitDay, now) == 0;
    final onTheDay = meeting ? null : headerFor(special, partner, now);
    final header =
        onTheDay ??
        switch (stage) {
          VisitStage.ask => 'How was your visit?',
          VisitStage.together => 'You two are together',
          _ => ref.watch(visitTextProvider),
        };
    final overlap = ref.watch(overlapProvider);
    final today = ref.watch(todayStatusProvider);
    final newVoices = ref.watch(newVoiceCountProvider);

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
              festive: party == null
                  ? null
                  : dressUp(ref.watch(partnerFigureProvider), party,
                      mine: false),
              clothes: _clothes(mine: false),
              dressed: ref.watch(partnerClothesProvider) != null,
              scene: theirClock?.scene ?? myScene,
              note: moods.theirNote?.text,
              noteEmoji: moods.theirNote?.emoji,
              online: ref.watch(partnerOnlineProvider),
            ),
      me: Seat(
        name: 'You',
        time: clockText(now),
        mood: moods.iAmAsleep ? 'Asleep' : moods.myMood,
        face: faceForMood(moods.myMood, asleep: moods.iAmAsleep),
        figure: ref.watch(myFigureProvider),
        festive: party == null
            ? null
            : dressUp(ref.watch(myFigureProvider), party, mine: true),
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
        partner: ref.watch(partnerFigureProvider),
        partnerClothes: _clothes(mine: false),
        theirMood: moods.theirMood,
        newVoices: newVoices,
        daysLeft: visitDay == null ? null : daysUntil(visitDay, now),
        visit: stage,
        myPhoto: _photo(mine: true),
        theirPhoto: _photo(mine: false),
        streaks: ref.watch(streaksProvider),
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
              myMood: moods.myMood,
              theirMood: moods.theirMood,
              free: overlap != null && overlap.now
                  ? 'Both ${overlap.word} until ${hourText(overlap.to)}'
                  : null,
              theyUsuallySleep: theirClock != null &&
                  !(ref.watch(partnerHoursProvider)?.awakeAt(theirClock.time) ??
                      true),
            ),
      touch: coupleId == null
          ? const TouchState()
          : ref.watch(touchProvider),
      header: coupleId == null ? null : header,
      pet: coupleId == null ? null : ref.watch(knownPetProvider),
      matches: coupleId == null ? const [] : ref.watch(matchesProvider),
      newInBox: newVoices,
      undrawn: ref.watch(peopleProvider.select((p) =>
          p.value?.me != null && p.value!.me!.figure == null)),
    );
    final overlay = _overlay(partner, data, awayDrops);
    if (coupleId != null) {
      _celebrate(
          covered: overlay != null ||
              !_checked ||
              !_whole ||
              !ref.watch(homeLiveProvider));
    }

    return TableSurface(
      resize: false,
      roomy: true,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        layoutBuilder: (current, before) =>
            Stack(fit: StackFit.expand, children: [...before, ?current]),
        child: !_whole
            ? const OpeningHeart()
            : HomeView(
                key: _view,
                data: data,
                onSend: _send,
                onOpen: _open,
                onSettings: () => context.push(AppRoutes.settings),
                onPair: () => context.push(AppRoutes.couple),
                onHold: (down) => ref.read(touchProvider.notifier).hold(down),
                onMood: _feel,
                onSleep: _sleep,
                onOpenHeader: () => context
                    .push(onTheDay == null ? AppRoutes.visit : AppRoutes.dates),
                onTapTheirNote: moods.theirNote == null
                    ? null
                    : () => setState(
                        () => _reading = (note: moods.theirNote!, mine: false)),
                onTapMyNote: moods.myNote == null
                    ? null
                    : () => setState(
                        () => _reading = (note: moods.myNote!, mine: true)),
                talk: _talkStrip(partner),
                overlay: overlay,
                onCloseOverlay: _reading == null
                    ? null
                    : () => setState(() => _reading = null),
              ),
      ),
    );
  }

  /// Today's photo on its card. Null until its link has loaded.
  Widget? _photo({required bool mine}) {
    final photos = ref.watch(todayPhotosPairProvider).value ??
        ref.watch(rememberedProvider)?.photos;
    final photo = mine ? photos?.mine : photos?.theirs;
    if (photo == null) return null;
    const waiting = ColoredBox(color: AppColors.afternoon);
    final kept = ref.watch(cardPhotoProvider(photo.storagePath));
    final file = CardPhotos.saved(photo.storagePath) ?? kept.value;
    if (file != null) {
      return Image(
        image: CardPhotos.image(file),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => waiting,
      );
    }
    if (kept.isLoading && !kept.hasError) return waiting;
    final link = ref.watch(photoUrlProvider(photo.storagePath)).value;
    if (link == null) return waiting;
    return Image.network(
      link,
      fit: BoxFit.cover,
      cacheWidth: 300,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => waiting,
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
      final cards =
          _guideCards(ref.watch(partnerPronounsProvider)).sublist(_guideAt);
      return DealtStack(
        key: const ValueKey('guide'),
        title: 'How Zero Miles works',
        lastHint: 'Swipe to start',
        skipLabel: 'Skip this',
        onAllAway: _closeGuide,
        onAway: (_) {
          cards.length == 1 ? _closeGuide() : setState(() => _guideAt++);
        },
        cards: cards,
      );
    }
    final reading = _reading;
    if (reading != null) {
      return DealtStack(
        key: const ValueKey('reading'),
        title: reading.mine ? 'Your note to $partner' : 'From $partner',
        onAway: (_) {
          ref.read(cardMoodProvider.notifier).dismissNote(mine: reading.mine);
          setState(() => _reading = null);
        },
        cards: [
          DealtCard(
            id: 'reading',
            title: reading.note.emoji ?? '💌',
            time: clockText(reading.note.createdAt.toLocal()),
            body: reading.note.text,
            keep: true,
          ),
        ],
      );
    }
    final boxed = ref.watch(boxedVoicesProvider);
    final voices = boxed == null
        ? const <VoiceDrop>[]
        : [
            for (final voice in ref.watch(partnerVoicesProvider).value ??
                const <VoiceDrop>[])
              if (!voice.onlyStarred && !boxed.contains(voice.id)) voice,
          ];
    if (drops.isEmpty && voices.isEmpty) return null;
    final cards = <DealtCard, Object>{
      for (final drop in drops) _dropCard(drop, data): drop,
      // Oldest first, like everything else that was left.
      for (final voice in voices.reversed)
        DealtCard(
          id: voice.id,
          title: 'Voice note',
          time: clockText(voice.sentAt.toLocal()),
          art: VoiceCard(key: ValueKey(voice.id), voice: voice),
          keep: true,
        ): voice,
    };
    void put(Object thing) {
      switch (thing) {
        case AwayDrop():
          ref.read(awayDropsProvider.notifier).putAway(thing);
          _offerComfort(thing.type);
          // Once it is in the box, it no longer hangs over their head.
          if (thing.type == 'Note' &&
              ref.read(cardMoodProvider).theirNote?.text == thing.message) {
            ref.read(cardMoodProvider.notifier).dismissNote(mine: false);
          }
        case VoiceDrop():
          ref.read(boxedVoicesProvider.notifier).put(thing.id);
      }
    }

    return DealtStack(
      key: const ValueKey('left'),
      title: _awayWhileAsleep
          ? '$partner left these while you slept'
          : cards.length == 1
              ? 'From $partner'
              : '$partner left these for you',
      onAway: (card) {
        for (final MapEntry(key: one, value: thing) in cards.entries) {
          if (one.id == card.id) put(thing);
        }
      },
      onAllAway: () => cards.values.toList().forEach(put),
      cards: cards.keys.toList(),
    );
  }

  DealtCard _dropCard(AwayDrop drop, HomeData data) {
    final words = (drop.message ?? '').trim();
    return DealtCard(
      id: '${drop.type} ${drop.createdAt.microsecondsSinceEpoch}',
      title: drop.count > 1 ? '${drop.type} × ${drop.count}' : drop.type,
      time: clockText(drop.createdAt.toLocal()),
      body: words.isEmpty
          ? null
          : [if ((drop.emoji ?? '').isNotEmpty) drop.emoji!, words].join(' '),
      keep: drop.type == 'Note',
      art: words.isEmpty
          ? GestureArt(
              type: drop.type,
              me: data.me.figure,
              myClothes: data.me.clothes,
              partner: (data.partner ?? data.me).figure,
              partnerClothes: (data.partner ?? data.me).clothes,
            )
          : null,
    );
  }
}

List<DealtCard> _guideCards(Pronouns they) => [
  DealtCard(
    id: 'you two',
    title: 'This is you two',
    body: 'Your partner is on the right, under ${they.owner} own sky. Tap '
        '${they.object} to see how ${they.are}. A green light means '
        '${they.short} in the app right now.',
  ),
  const DealtCard(
    id: 'you',
    title: 'Tap yourself',
    body: 'Pick how you feel. Swipe down on yourself to say good night.',
  ),
  const DealtCard(
    id: 'cards',
    title: 'Flick a card up',
    body: 'Slide along your cards, then flick one up to open it. Yellow means '
        'it’s your turn.',
  ),
  const DealtCard(
    id: 'love',
    title: 'Send love',
    body: 'Pull up Love, slide to Kiss, Hug or Sorry, and let go. It sends '
        'straight away.',
  ),
  DealtCard(
    id: 'box',
    title: 'Keep what ${they.subject} send${they.verb}',
    body: 'Notes and voice messages come up here. Swipe them away and they go '
        'into your box at the top.',
  ),
];
