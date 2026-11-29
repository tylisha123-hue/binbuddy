import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/authentication/presentation/auth_screens.dart';
import '../features/chatbot/presentation/chat_screen.dart';
import '../features/chatbot/presentation/history_screen.dart';
import '../features/collector_support/presentation/calculator_screen.dart';
import '../features/collector_support/presentation/collector_screen.dart';
import '../features/education/presentation/learn_tab_screen.dart';
import '../features/education/presentation/lesson_screen.dart';
import '../features/education/presentation/quiz_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/system_check_screen.dart';
import '../features/onboarding/presentation/language_selection_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/onboarding/presentation/splash_screen.dart';
import '../features/profile/presentation/settings_screen.dart';
import '../features/voice/presentation/voice_screen.dart';
import '../features/waste_scanner/presentation/scan_result_screen.dart';
import '../features/waste_scanner/presentation/scan_screen.dart';
import '../shared/widgets/main_shell.dart';

/// All route paths in one place.
class AppRoutes {
  const AppRoutes._();

  static const splash = '/';
  static const language = '/language';
  static const onboarding = '/onboarding';

  // Bottom-navigation tabs
  static const home = '/home';
  static const learn = '/learn';
  static const settings = '/settings';

  // Full-screen pages opened on top of the tabs
  static const chat = '/chat';
  static const voice = '/voice';
  static const scan = '/scan';
  static const scanResult = '/scan/result';
  static const collector = '/collector';
  static const collectorCalc = '/collector/calculator'; // ?code=PET_BOTTLE
  static const login = '/login';
  static const register = '/register';
  static const history = '/history';
  static const systemCheck = '/system-check';

  static String lessonPath(String slug) => '/lesson/$slug';
  static String quizPath(String slug) => '/lesson/$slug/quiz';
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.language,
        builder: (context, state) => const LanguageSelectionScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: AppRoutes.home, builder: (context, state) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: AppRoutes.learn, builder: (context, state) => const LearnTabScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (context, state) => const SettingsScreen(),
            ),
          ]),
        ],
      ),

      GoRoute(path: AppRoutes.chat, builder: (context, state) => const ChatScreen()),
      GoRoute(path: AppRoutes.voice, builder: (context, state) => const VoiceScreen()),
      GoRoute(
        path: AppRoutes.scan,
        builder: (context, state) => const ScanScreen(),
        routes: [
          GoRoute(path: 'result', builder: (context, state) => const ScanResultScreen()),
        ],
      ),
      GoRoute(
        path: AppRoutes.collector,
        builder: (context, state) => const CollectorScreen(),
        routes: [
          GoRoute(
            path: 'calculator',
            builder: (context, state) =>
                CalculatorScreen(materialCode: state.uri.queryParameters['code'] ?? 'PET_BOTTLE'),
          ),
        ],
      ),
      GoRoute(
        path: '/lesson/:slug',
        builder: (context, state) => LessonScreen(slug: state.pathParameters['slug']!),
        routes: [
          GoRoute(
            path: 'quiz',
            builder: (context, state) => QuizScreen(slug: state.pathParameters['slug']!),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: AppRoutes.register, builder: (context, state) => const RegisterScreen()),
      GoRoute(path: AppRoutes.history, builder: (context, state) => const HistoryScreen()),
      GoRoute(
        path: AppRoutes.systemCheck,
        builder: (context, state) => const SystemCheckScreen(),
      ),
    ],
  );
});
