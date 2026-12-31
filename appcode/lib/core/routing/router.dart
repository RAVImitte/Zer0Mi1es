import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../app/splash_screen.dart';
import '../../features/box/box_screen.dart';
import '../../features/canvas/presentation/sketchbook_screen.dart';
import '../../features/stickers/stickers_screen.dart';
import '../../features/auth/data/supabase_auth_repository.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/auth/presentation/new_password_screen.dart';
import '../../features/auth/presentation/profile_setup_screen.dart';
import '../../features/couple/presentation/couple_screen.dart';
import '../../features/canvas/presentation/canvas_screen.dart';
import '../../features/dates/dates_screen.dart';
import '../../features/figure/presentation/figure_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/hours/hours_screen.dart';
import '../../features/pet/pet_screen.dart';
import '../../features/promises/presentation/promises_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/today/presentation/today_screen.dart';
import '../../features/us/us_screen.dart';
import '../../features/visit/presentation/visit_screen.dart';
import '../../features/voice_drop/presentation/voice_screen.dart';
import '../constants/app_constants.dart';
import 'app_routes.dart';
import 'router_notifier.dart';

part 'router.g.dart';

@riverpod
Future<void> appStartup(Ref ref) async {
  final authRepo = ref.read(authRepositoryProvider);
  if (authRepo.currentSession == null) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

@riverpod
GoRouter router(Ref ref) {
  final notifier = RouterNotifier(ref);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: (context, state) {
      final startup = ref.read(appStartupProvider);
      if (startup.isLoading) return AppRoutes.splash;

      final session = ref.read(authRepositoryProvider).currentSession;
      final isAuth = session != null;

      if (!isAuth) {
        return state.matchedLocation == AppRoutes.auth ? null : AppRoutes.auth;
      }

      if (ref.read(passwordRecoveryProvider)) {
        return state.matchedLocation == AppRoutes.newPassword
            ? null
            : AppRoutes.newPassword;
      }

      final registrationStatusStream = ref.read(registrationStatusProvider);
      final isStatusLoading =
          registrationStatusStream.isLoading && !registrationStatusStream.hasValue;
      if (isStatusLoading) {
        return state.matchedLocation == AppRoutes.splash ? null : AppRoutes.splash;
      }

      final status =
          registrationStatusStream.value ?? RegistrationStatus.signedUp;

      if (status == RegistrationStatus.signedUp) {
        return state.matchedLocation == AppRoutes.profileSetup
            ? null
            : AppRoutes.profileSetup;
      }

      if (status == RegistrationStatus.nameEntered ||
          status == RegistrationStatus.allDone) {
        final isSetupRoute = state.matchedLocation == AppRoutes.splash ||
            state.matchedLocation == AppRoutes.auth ||
            state.matchedLocation == AppRoutes.newPassword ||
            state.matchedLocation == AppRoutes.profileSetup;
        if (isSetupRoute) {
          return AppRoutes.home;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.auth,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: AppRoutes.newPassword,
        builder: (context, state) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileSetup,
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.couple,
        builder: (context, state) => const CoupleScreen(),
      ),
      GoRoute(
        path: AppRoutes.question,
        builder: (context, state) => const QuestionScreen(),
      ),
      GoRoute(
        path: AppRoutes.photo,
        builder: (context, state) => const PhotoScreen(),
      ),
      GoRoute(
        path: AppRoutes.voice,
        builder: (context, state) => const VoiceScreen(),
      ),
      GoRoute(
        path: AppRoutes.box,
        builder: (context, state) => const BoxScreen(),
      ),
      GoRoute(
        path: AppRoutes.stickers,
        builder: (context, state) => const StickersScreen(),
      ),
      GoRoute(
        path: AppRoutes.sketchbook,
        builder: (context, state) => const SketchbookScreen(),
      ),
      GoRoute(
        path: AppRoutes.us,
        builder: (context, state) => const UsScreen(),
      ),
      GoRoute(
        path: AppRoutes.promises,
        builder: (context, state) => const PromisesScreen(),
      ),
      GoRoute(
        path: AppRoutes.visit,
        builder: (context, state) => const VisitScreen(),
      ),
      GoRoute(
        path: AppRoutes.hours,
        builder: (context, state) => const HoursScreen(),
      ),
      GoRoute(
        path: AppRoutes.dates,
        builder: (context, state) => const DatesScreen(),
      ),
      GoRoute(
        path: AppRoutes.pet,
        builder: (context, state) => const PetScreen(),
      ),
      GoRoute(
        path: AppRoutes.figure,
        builder: (context, state) => const FigureScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.canvas,
        builder: (context, state) => const CanvasScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        // The heart stays put while Home loads behind it, so nothing slides.
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const HomeScreen()),
      ),
    ],
  );
}
