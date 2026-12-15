import 'package:go_router/go_router.dart';

import '../core/widgets/app_shell.dart';
import '../features/chat/chat_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/history/history_screen.dart';
import '../features/memory/memory_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/settings/language_selector_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/theme_selector_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/voice/voice_screen.dart';

GoRouter createAdbanRouter({
  String initialLocation = '/splash',
  bool splashAutoNavigate = true,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => SplashScreen(
          autoNavigate: splashAutoNavigate,
        ),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(
            currentPath: state.uri.path,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: DashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (context, state) => NoTransitionPage(
              child: ChatScreen(
                initialPrompt: state.uri.queryParameters['prompt'],
              ),
            ),
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HistoryScreen(),
            ),
          ),
          GoRoute(
            path: '/voice',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: VoiceScreen(),
            ),
          ),
          GoRoute(
            path: '/memory',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: MemoryScreen(),
            ),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: SettingsScreen(),
            ),
          ),
          GoRoute(
            path: '/settings/language',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: LanguageSelectorScreen(),
            ),
          ),
          GoRoute(
            path: '/settings/theme',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ThemeSelectorScreen(),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ProfileScreen(),
            ),
          ),
        ],
      ),
    ],
  );
}
