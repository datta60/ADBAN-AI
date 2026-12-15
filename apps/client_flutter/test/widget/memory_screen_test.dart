import 'dart:convert';

import 'package:adban_ai/app/adban_app.dart';
import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/memory_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/memory/memory_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryTestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: 'u-mem',
      email: 'mem@adban.ai',
      displayName: 'Arnob Datta',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}
}

Map<String, dynamic> _memJson(
  String id,
  String content, {
  String category = 'preference',
  String status = 'active',
  bool isPinned = false,
  bool isSensitive = false,
}) => {
  'id': id,
  'category': category,
  'content': content,
  'normalizedKey': '$category:$id',
  'keywords': const <String>[],
  'language': 'en',
  'sourceType': 'chat',
  'confidence': 0.95,
  'status': status,
  'isPinned': isPinned,
  'isSensitive': isSensitive,
  'lastAccessedAt': null,
  'accessCount': 0,
  'expiresAt': null,
  'createdAt': '2026-12-15T12:00:00.000Z',
  'updatedAt': '2026-12-15T12:00:00.000Z',
};

Widget _buildMemoryTestApp(MemoryApiClient apiClient) {
  return ProviderScope(
    overrides: [
      preferencesStorageProvider.overrideWithValue(
        InMemoryPreferencesStorage(),
      ),
      secureTokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
      authProvider.overrideWith(_MemoryTestAuthNotifier.new),
      memoryApiClientProvider.overrideWithValue(apiClient),
    ],
    child: const AdbanAiApp(
      initialLocation: '/memory',
      splashAutoNavigate: false,
    ),
  );
}

void main() {
  testWidgets(
    'MemoryScreen renders live counts, hides sensitive pending preview, supports approve and clear-all',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-ui-1');

      var active = [_memJson('a1', 'Prefers dark mode')];
      var pending = [
        _memJson(
          'p1',
          'Secret passport XZ998877',
          category: 'profile',
          status: 'pending_consent',
          isSensitive: true,
        ),
      ];

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/memories/settings') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': true,
                  'autoExtractEnabled': true,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': null,
                },
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories') && request.method == 'GET') {
          final status = request.url.queryParameters['status'] ?? 'active';
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memories': status == 'pending_consent' ? pending : active,
                'counts': {'active': active.length, 'pending': pending.length},
                'nextCursor': null,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories/p1/approve')) {
          final approved = _memJson(
            'p1',
            'Approved passport detail',
            category: 'profile',
            isSensitive: true,
          );
          pending = [];
          active = [approved, ...active];
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': approved},
            }),
            200,
          );
        }
        if (path.endsWith('/memories') && request.method == 'DELETE') {
          active = [];
          pending = [];
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'deletedCount': 2},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final api = MemoryApiClient(
        AuthApiClient(
          tokenStorage: tokenStorage,
          httpClient: mockHttp,
          isWeb: false,
        ),
      );

      await tester.pumpWidget(_buildMemoryTestApp(api));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Active: 1'), findsOneWidget);
      expect(find.text('Pending Review: 1'), findsOneWidget);
      expect(find.text('Prefers dark mode'), findsOneWidget);

      // Sensitive pending content must NOT be exposed in preview
      expect(find.text('Secret passport XZ998877'), findsNothing);
      expect(
        find.text('Sensitive personal detail awaiting your explicit approval'),
        findsOneWidget,
      );

      // Approve pending memory
      await tester.tap(find.text('Allow & Save'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Active: 2'), findsOneWidget);
      expect(find.text('Pending Review: 0'), findsOneWidget);

      // Clear all with confirmation dialog
      await tester.tap(find.text('Clear All'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Clear All Memories'), findsOneWidget);

      await tester.tap(find.text('Clear All').last);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No personal memories yet'), findsOneWidget);
    },
  );

  testWidgets(
    'MemoryScreen supports settings updates and en/bn/hi localization',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-ui-l10n');

      var memoryEnabled = true;
      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/memories/settings')) {
          if (request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            memoryEnabled = (body['memoryEnabled'] as bool?) ?? memoryEnabled;
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': memoryEnabled,
                  'autoExtractEnabled': true,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': null,
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'memories': const [],
              'counts': {'active': 0, 'pending': 0},
              'nextCursor': null,
            },
          }),
          200,
        );
      });

      final api = MemoryApiClient(
        AuthApiClient(
          tokenStorage: tokenStorage,
          httpClient: mockHttp,
          isWeb: false,
        ),
      );

      await tester.pumpWidget(_buildMemoryTestApp(api));
      await tester.pump(const Duration(milliseconds: 200));

      // Open Privacy Settings dialog and toggle Enable Personal Memory
      await tester.tap(find.text('Privacy Settings'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Memory Privacy Settings'), findsOneWidget);

      await tester.tap(find.text('Enable Personal Memory'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(memoryEnabled, isFalse);

      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 200));

      // Switch language to Bangla and Hindi via appSettingsProvider
      final container = ProviderScope.containerOf(
        tester.element(find.text('Personal Memory Dashboard')),
      );
      await container
          .read(appSettingsProvider.notifier)
          .setLanguage(SupportedLanguage.bn);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('গোপনীয়তা সেটিংস'), findsOneWidget);

      await container
          .read(appSettingsProvider.notifier)
          .setLanguage(SupportedLanguage.hi);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('गोपनीयता सेटिंग्स'), findsOneWidget);
    },
  );
}
