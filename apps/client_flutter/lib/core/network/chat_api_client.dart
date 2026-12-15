import '../constants/app_constants.dart';
import 'auth_api_client.dart';

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.language,
    required this.lastMessagePreview,
    required this.messageCount,
    required this.isPinned,
    required this.lastMessageAt,
  });

  final String id;
  final String title;
  final SupportedLanguage language;
  final String lastMessagePreview;
  final int messageCount;
  final bool isPinned;
  final DateTime lastMessageAt;

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id'] as String,
      title: json['title'] as String,
      language: SupportedLanguage.fromCode(json['language'] as String?),
      lastMessagePreview: (json['lastMessagePreview'] as String?) ?? '',
      messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
      isPinned: (json['isPinned'] as bool?) ?? false,
      lastMessageAt:
          DateTime.tryParse((json['lastMessageAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.conversationId,
    required this.sequence,
    required this.role,
    required this.content,
    required this.language,
    required this.createdAt,
    this.inputMode = 'text',
    this.provider,
    this.model,
  });

  final String id;
  final String conversationId;
  final int sequence;
  final String role; // 'user' | 'assistant'
  final String content;
  final SupportedLanguage language;
  final DateTime createdAt;
  final String inputMode; // 'text' | 'voice'
  final String? provider;
  final String? model;

  bool get isUser => role == 'user';

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    final aiMeta = json['aiMeta'] as Map<String, dynamic>?;
    return ChatMessageItem(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      sequence: (json['sequence'] as num?)?.toInt() ?? 0,
      role: json['role'] as String,
      content: json['content'] as String,
      language: SupportedLanguage.fromCode(json['language'] as String?),
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      inputMode: (json['inputMode'] as String?) ?? 'text',
      provider: aiMeta?['provider'] as String?,
      model: aiMeta?['model'] as String?,
    );
  }
}

class ChatSendResult {
  const ChatSendResult({
    required this.conversation,
    required this.userMessage,
    required this.assistantMessage,
  });

  final ChatConversation conversation;
  final ChatMessageItem userMessage;
  final ChatMessageItem assistantMessage;
}

class ChatApiClient {
  ChatApiClient(this._authClient);

  final AuthApiClient _authClient;

  Future<List<ChatConversation>> listConversations({
    SupportedLanguage language = SupportedLanguage.en,
    int limit = 20,
    bool? pinnedOnly,
    String? query,
  }) async {
    final params = <String, String>{'limit': '$limit'};
    if (pinnedOnly == true) params['pinned'] = 'true';
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();

    final uri = Uri(path: '/conversations', queryParameters: params);
    final data = await _authClient.authorizedGet(
      uri.toString(),
      language: language,
    );
    final raw = (data['conversations'] as List<dynamic>?) ?? const [];
    return raw
        .map((e) => ChatConversation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatConversation> createConversation({
    String? title,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedPost(
      '/conversations',
      body: {'title': ?title, 'language': language.code},
      language: language,
    );
    return ChatConversation.fromJson(
      data['conversation'] as Map<String, dynamic>,
    );
  }

  Future<({ChatConversation conversation, List<ChatMessageItem> messages})>
  getConversation(
    String conversationId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedGet(
      '/conversations/$conversationId',
      language: language,
    );
    final conv = ChatConversation.fromJson(
      data['conversation'] as Map<String, dynamic>,
    );
    final rawMsgs = (data['messages'] as List<dynamic>?) ?? const [];
    final msgs = rawMsgs
        .map((e) => ChatMessageItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return (conversation: conv, messages: msgs);
  }

  Future<ChatConversation> updateConversation(
    String conversationId, {
    String? title,
    bool? isPinned,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedPatch(
      '/conversations/$conversationId',
      body: {'title': ?title, 'isPinned': ?isPinned},
      language: language,
    );
    return ChatConversation.fromJson(
      data['conversation'] as Map<String, dynamic>,
    );
  }

  Future<void> deleteConversation(
    String conversationId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    await _authClient.authorizedDelete(
      '/conversations/$conversationId',
      language: language,
    );
  }

  Future<ChatSendResult> sendMessage({
    String? conversationId,
    required String content,
    SupportedLanguage language = SupportedLanguage.en,
    String inputMode = 'text',
  }) async {
    final data = await _authClient.authorizedPost(
      '/chat/messages',
      body: {
        'conversationId': ?conversationId,
        'content': content,
        'language': language.code,
        'inputMode': inputMode,
      },
      language: language,
    );
    return ChatSendResult(
      conversation: ChatConversation.fromJson(
        data['conversation'] as Map<String, dynamic>,
      ),
      userMessage: ChatMessageItem.fromJson(
        data['userMessage'] as Map<String, dynamic>,
      ),
      assistantMessage: ChatMessageItem.fromJson(
        data['assistantMessage'] as Map<String, dynamic>,
      ),
    );
  }
}
