import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/app_shell.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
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

bool _isPublicPath(String path) {
  return path == '/splash' ||
      path == '/onboarding' ||
      path.startsWith('/auth/');
}

GoRouter createAdbanRouter({
  required AuthState Function() readAuthState,
  Listenable? refreshListenable,
  String initialLocation = '/splash',
  bool splashAutoNavigate = true,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final auth = readAuthState();
      final path = state.uri.path;

      if (auth.status == AuthStatus.checking) {
        return null;
      }

      if (!auth.canAccessWorkspace && !_isPublicPath(path)) {
        return '/auth/login';
      }

      if (auth.canAccessWorkspace && path.startsWith('/auth/')) {
        return '/dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) =>
            SplashScreen(autoNavigate: splashAutoNavigate),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(currentPath: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: DashboardScreen()),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (context, state) => NoTransitionPage(
              child: ChatScreen(
                initialPrompt: state.uri.queryParameters['prompt'],
                conversationId: state.uri.queryParameters['conversationId'],
              ),
            ),
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HistoryScreen()),
          ),
          GoRoute(
            path: '/voice',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: VoiceScreen()),
          ),
          GoRoute(
            path: '/memory',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: MemoryScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SettingsScreen()),
          ),
          GoRoute(
            path: '/settings/language',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: LanguageSelectorScreen()),
          ),
          GoRoute(
            path: '/settings/theme',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ThemeSelectorScreen()),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ProfileScreen()),
          ),
        ],
      ),
    ],
  );
}
