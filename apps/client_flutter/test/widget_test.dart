import 'dart:async';

import 'package:adban_ai/app/adban_app.dart';
import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/dashboard/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initialState);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;

  @override
  Future<void> hydrateSession() async {}

  @override
  Future<void> logout() async {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

const _sampleAuthUser = AuthUserProfile(
  id: 'user-1',
  email: 'arnob@adban.ai',
  displayName: 'Arnob Datta',
  language: SupportedLanguage.en,
  theme: AppThemePreference.dark,
);

Widget _buildTestApp({
  String initialLocation = '/dashboard',
  bool splashAutoNavigate = false,
  Future<bool> Function()? healthChecker,
  AuthState authState = const AuthState(
    status: AuthStatus.authenticated,
    user: _sampleAuthUser,
  ),
}) {
  return ProviderScope(
    overrides: [
      preferencesStorageProvider.overrideWithValue(
        InMemoryPreferencesStorage(),
      ),
      secureTokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
      authProvider.overrideWith(() => _TestAuthNotifier(authState)),
      if (healthChecker != null)
        backendHealthCheckerProvider.overrideWithValue(healthChecker),
    ],
    child: AdbanAiApp(
      initialLocation: initialLocation,
      splashAutoNavigate: splashAutoNavigate,
    ),
  );
}

void main() {
  testWidgets('Splash screen displays ADBAN AI brand and tagline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildTestApp(initialLocation: '/splash', splashAutoNavigate: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('ADBAN AI'), findsOneWidget);
    expect(find.text('Your Personal Intelligence'), findsOneWidget);
  });

  testWidgets('Desktop shell navigates across core screens cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Good morning, Arnob'), findsOneWidget);

    await tester.tap(find.text('Chat').first);
    await tester.pumpAndSettle();
    expect(find.text('Proposed Action · Approval Required'), findsOneWidget);

    await tester.tap(find.text('Memory').first);
    await tester.pumpAndSettle();
    expect(find.text('Personal Memory Dashboard'), findsOneWidget);

    await tester.tap(find.text('Voice').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Voice Assistant'), findsOneWidget);

    await tester.tap(find.text('History').first);
    await tester.pumpAndSettle();
    expect(find.text('Conversation History'), findsOneWidget);

    await tester.tap(find.text('Profile').first);
    await tester.pumpAndSettle();
    expect(find.text('Profile & Devices'), findsOneWidget);
    expect(find.text('arnob@adban.ai'), findsOneWidget);
  });

  testWidgets('Language selector switches strictly between en, bn, and hi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      _buildTestApp(initialLocation: '/settings/language'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Language Selector'), findsOneWidget);

    await tester.tap(find.text('বাংলা · Bangla'));
    await tester.pumpAndSettle();
    expect(find.text('ভাষা নির্বাচন'), findsOneWidget);

    await tester.tap(find.text('हिन्दी · Hindi'));
    await tester.pumpAndSettle();
    expect(find.text('भाषा चयन'), findsOneWidget);
  });

  testWidgets('Mobile viewport renders bottom navigation without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/dashboard'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Good morning, Arnob'), findsOneWidget);
  });

  testWidgets('Dashboard shows loading, connected, and manual refresh states', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final firstCheck = Completer<bool>();
    var callCount = 0;

    await tester.pumpWidget(
      _buildTestApp(
        initialLocation: '/dashboard',
        healthChecker: () {
          callCount++;
          if (callCount == 1) return firstCheck.future;
          return Future.value(true);
        },
      ),
    );
    await tester.pump();

    expect(find.text('Checking Backend Connection...'), findsOneWidget);

    firstCheck.complete(false);
    await tester.pumpAndSettle();

    expect(
      find.text('Backend Disconnected · Check API Server'),
      findsOneWidget,
    );

    final refreshButton = find.byTooltip('Refresh backend status');
    await tester.ensureVisible(refreshButton);
    await tester.pumpAndSettle();
    await tester.tap(refreshButton);
    await tester.pumpAndSettle();

    expect(callCount, 2);
    expect(find.text('Backend Connected · API Health OK'), findsOneWidget);
  });

  testWidgets(
    'Unauthenticated user redirects to Login screen with en/bn/hi support',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _buildTestApp(
          initialLocation: '/dashboard',
          authState: const AuthState(status: AuthStatus.unauthenticated),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);

      await tester.tap(find.text('BN'));
      await tester.pumpAndSettle();
      expect(find.text('স্বাগতম'), findsOneWidget);

      await tester.tap(find.text('HI'));
      await tester.pumpAndSettle();
      expect(find.text('पुनः स्वागत है'), findsOneWidget);

      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New to ADBAN AI? Create an account'));
      await tester.pumpAndSettle();
      expect(find.text('Create Your Account'), findsOneWidget);
    },
  );

  testWidgets('Authenticated profile sign out redirects to Login screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/profile'));
    await tester.pumpAndSettle();

    expect(find.text('Authenticated Session'), findsOneWidget);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
  });
}
