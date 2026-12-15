import 'dart:convert';

import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/chat_api_client.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ChatApiClient', () {
    test(
      'sends message, retries 401 via refresh, lists, renames, and deletes',
      () async {
        final storage = InMemoryTokenStorage();
        await storage.writeAccessToken('acc-1');
        await storage.writeRefreshToken('ref-1');

        var sendCalls = 0;
        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'acc-2',
                  'refreshToken': 'ref-2',
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob',
                    'preferences': {'language': 'bn', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/chat/messages') &&
              request.method == 'POST') {
            sendCalls++;
            if (sendCalls == 1) {
              return http.Response(
                jsonEncode({
                  'success': false,
                  'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
                }),
                401,
              );
            }
            expect(request.headers['Authorization'], 'Bearer acc-2');
            expect(request.headers['X-ADBAN-Lang'], 'bn');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'conversation': {
                    'id': 'c1',
                    'title': 'Ajke amar kaj',
                    'language': 'bn',
                    'lastMessagePreview': 'Mock reply',
                    'messageCount': 2,
                    'isPinned': false,
                    'lastMessageAt': '2026-12-15T10:00:00.000Z',
                  },
                  'userMessage': {
                    'id': 'm1',
                    'conversationId': 'c1',
                    'sequence': 1,
                    'role': 'user',
                    'content': 'Ajke amar kaj ki?',
                    'language': 'bn',
                    'createdAt': '2026-12-15T10:00:00.000Z',
                  },
                  'assistantMessage': {
                    'id': 'm2',
                    'conversationId': 'c1',
                    'sequence': 2,
                    'role': 'assistant',
                    'content': 'Mock reply',
                    'language': 'bn',
                    'aiMeta': {
                      'provider': 'mock-local',
                      'model': 'adban-mock-v1',
                    },
                    'createdAt': '2026-12-15T10:00:01.000Z',
                  },
                },
              }),
              201,
            );
          }

          if (request.url.path.endsWith('/conversations') &&
              request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'conversations': [
                    {
                      'id': 'c1',
                      'title': 'Ajke amar kaj',
                      'language': 'bn',
                      'lastMessagePreview': 'Mock reply',
                      'messageCount': 2,
                      'isPinned': false,
                      'lastMessageAt': '2026-12-15T10:00:00.000Z',
                    },
                  ],
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/conversations/c1') &&
              request.method == 'PATCH') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'conversation': {
                    'id': 'c1',
                    'title': 'Renamed Chat',
                    'language': 'bn',
                    'lastMessagePreview': 'Mock reply',
                    'messageCount': 2,
                    'isPinned': true,
                    'lastMessageAt': '2026-12-15T10:00:00.000Z',
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/conversations/c1') &&
              request.method == 'DELETE') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'deleted': true, 'id': 'c1'},
              }),
              200,
            );
          }

          return http.Response('{}', 404);
        });

        final authClient = AuthApiClient(
          tokenStorage: storage,
          httpClient: mockHttp,
          isWeb: false,
        );
        final chatClient = ChatApiClient(authClient);

        final sendRes = await chatClient.sendMessage(
          content: 'Ajke amar kaj ki?',
          language: SupportedLanguage.bn,
        );
        expect(sendCalls, 2);
        expect(sendRes.conversation.id, 'c1');
        expect(sendRes.assistantMessage.content, 'Mock reply');

        final list = await chatClient.listConversations(
          language: SupportedLanguage.bn,
        );
        expect(list.length, 1);

        final updated = await chatClient.updateConversation(
          'c1',
          title: 'Renamed Chat',
          isPinned: true,
          language: SupportedLanguage.bn,
        );
        expect(updated.title, 'Renamed Chat');
        expect(updated.isPinned, true);

        await chatClient.deleteConversation(
          'c1',
          language: SupportedLanguage.bn,
        );
      },
    );
  });
}
