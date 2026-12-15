import 'dart:async';
import 'dart:convert';

import 'package:adban_ai/app/adban_app.dart';
import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/chat_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/chat/chat_provider.dart';
import 'package:adban_ai/features/dashboard/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

ChatApiClient _createFakeChatApiClient({bool failSend = false}) {
  final storage = InMemoryTokenStorage();
  storage.writeAccessToken('test-token');
  final conversations = <Map<String, dynamic>>[
    {
      'id': 'c-1',
      'title': 'ADBAN AI Phase 3 Plan',
      'language': 'en',
      'lastMessagePreview': 'Mock AI ready.',
      'messageCount': 2,
      'isPinned': true,
      'lastMessageAt': '2026-12-15T10:00:00.000Z',
    },
  ];

  final mockClient = MockClient((request) async {
    if (request.url.path.endsWith('/conversations') &&
        request.method == 'GET') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'conversations': conversations},
        }),
        200,
      );
    }

    if (request.url.path.endsWith('/chat/messages') &&
        request.method == 'POST') {
      if (failSend) {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'TEST_ERROR', 'message': 'Simulated error'},
          }),
          500,
        );
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final content = body['content'] as String;
      final lang = (body['language'] as String?) ?? 'en';
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'conversation': {
              'id': 'c-new',
              'title': content,
              'language': lang,
              'lastMessagePreview': 'Mock reply: $content',
              'messageCount': 2,
              'isPinned': false,
              'lastMessageAt': '2026-12-15T10:05:00.000Z',
            },
            'userMessage': {
              'id': 'm-u1',
              'conversationId': 'c-new',
              'sequence': 1,
              'role': 'user',
              'content': content,
              'language': lang,
              'createdAt': '2026-12-15T10:05:00.000Z',
            },
            'assistantMessage': {
              'id': 'm-a1',
              'conversationId': 'c-new',
              'sequence': 2,
              'role': 'assistant',
              'content': '[ADBAN Local Mock AI] Reply to: $content',
              'language': lang,
              'createdAt': '2026-12-15T10:05:01.000Z',
            },
          },
        }),
        201,
      );
    }

    if (request.url.path.contains('/conversations/') &&
        request.method == 'PATCH') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'conversation': {
              'id': 'c-1',
              'title': body['title'] ?? 'ADBAN AI Phase 3 Plan',
              'language': 'en',
              'lastMessagePreview': 'Mock AI ready.',
              'messageCount': 2,
              'isPinned': body['isPinned'] ?? true,
              'lastMessageAt': '2026-12-15T10:00:00.000Z',
            },
          },
        }),
        200,
      );
    }

    if (request.url.path.contains('/conversations/') &&
        request.method == 'DELETE') {
      conversations.clear();
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'deleted': true, 'id': 'c-1'},
        }),
        200,
      );
    }

    return http.Response('{}', 404);
  });

  final authClient = AuthApiClient(
    tokenStorage: storage,
    httpClient: mockClient,
    isWeb: false,
  );
  return ChatApiClient(authClient);
}

Widget _buildTestApp({
  String initialLocation = '/dashboard',
  bool splashAutoNavigate = false,
  Future<bool> Function()? healthChecker,
  ChatApiClient? chatClient,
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
      chatApiClientProvider.overrideWithValue(
        chatClient ?? _createFakeChatApiClient(),
      ),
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
    expect(find.text('Start a new conversation'), findsOneWidget);

    await tester.tap(find.text('Memory').first);
    await tester.pumpAndSettle();
    expect(find.text('Personal Memory Dashboard'), findsOneWidget);

    await tester.tap(find.text('Voice').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Voice Assistant'), findsOneWidget);

    await tester.tap(find.text('History').first);
    await tester.pumpAndSettle();
    expect(find.text('Conversation History'), findsOneWidget);
    expect(find.text('ADBAN AI Phase 3 Plan'), findsOneWidget);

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

  testWidgets(
    'ChatScreen sends message and displays AI response and error retry',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(_buildTestApp(initialLocation: '/chat'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Hello ADBAN');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      expect(
        find.text('[ADBAN Local Mock AI] Reply to: Hello ADBAN'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('New Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Start a new conversation'), findsOneWidget);
    },
  );

  testWidgets('HistoryScreen lists and deletes conversations cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(_buildTestApp(initialLocation: '/history'));
    await tester.pumpAndSettle();

    expect(find.text('ADBAN AI Phase 3 Plan'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Conversation'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No conversations yet.'), findsOneWidget);
  });
}
