import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/sample_data.dart';
import '../../core/network/auth_api_client.dart';
import '../../core/network/chat_api_client.dart';
import '../../core/providers/app_settings_provider.dart';
import '../auth/auth_provider.dart';
import '../memory/memory_provider.dart';

final chatApiClientProvider = Provider<ChatApiClient>((ref) {
  return ChatApiClient(ref.read(authApiClientProvider));
});

class ConversationsState {
  const ConversationsState({
    this.items = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<ChatConversation> items;
  final bool isLoading;
  final String? errorMessage;

  ConversationsState copyWith({
    List<ChatConversation>? items,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ConversationsState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ConversationsNotifier extends Notifier<ConversationsState> {
  @override
  ConversationsState build() {
    ref.watch(
      authProvider.select((a) => '${a.status.name}:${a.user?.id ?? ''}'),
    );
    Future.microtask(load);
    return const ConversationsState();
  }

  bool get _isLiveAuth =>
      ref.read(authProvider).status == AuthStatus.authenticated;

  Future<void> load({bool? pinnedOnly, String? query}) async {
    if (!_isLiveAuth) {
      if (kDebugMode) {
        state = ConversationsState(
          items: AdbanSampleData.conversations
              .map(
                (c) => ChatConversation(
                  id: c.id,
                  title: c.title,
                  language: c.language,
                  lastMessagePreview: c.preview,
                  messageCount: c.messageCount,
                  isPinned: c.isPinned,
                  lastMessageAt: DateTime.now(),
                ),
              )
              .toList(),
        );
      }
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final api = ref.read(chatApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final items = await api.listConversations(
        language: lang,
        pinnedOnly: pinnedOnly,
        query: query,
      );
      state = ConversationsState(items: items);
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load conversations.',
      );
    }
  }

  void upsert(ChatConversation conv) {
    final next = List<ChatConversation>.of(state.items);
    final idx = next.indexWhere((c) => c.id == conv.id);
    if (idx >= 0) {
      next[idx] = conv;
    } else {
      next.insert(0, conv);
    }
    state = state.copyWith(items: next);
  }

  Future<ChatConversation?> createNew({String? title}) async {
    final lang = ref.read(appSettingsProvider).language;
    if (!_isLiveAuth) return null;

    try {
      final created = await ref
          .read(chatApiClientProvider)
          .createConversation(title: title, language: lang);
      upsert(created);
      return created;
    } catch (_) {
      return null;
    }
  }

  Future<bool> rename(String id, String title) async {
    if (!_isLiveAuth) {
      final next = state.items
          .map(
            (c) => c.id == id
                ? ChatConversation(
                    id: c.id,
                    title: title,
                    language: c.language,
                    lastMessagePreview: c.lastMessagePreview,
                    messageCount: c.messageCount,
                    isPinned: c.isPinned,
                    lastMessageAt: c.lastMessageAt,
                  )
                : c,
          )
          .toList();
      state = state.copyWith(items: next);
      return true;
    }
    try {
      final lang = ref.read(appSettingsProvider).language;
      final updated = await ref
          .read(chatApiClientProvider)
          .updateConversation(id, title: title, language: lang);
      upsert(updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> togglePin(ChatConversation conv) async {
    if (!_isLiveAuth) {
      final next = state.items
          .map(
            (c) => c.id == conv.id
                ? ChatConversation(
                    id: c.id,
                    title: c.title,
                    language: c.language,
                    lastMessagePreview: c.lastMessagePreview,
                    messageCount: c.messageCount,
                    isPinned: !c.isPinned,
                    lastMessageAt: c.lastMessageAt,
                  )
                : c,
          )
          .toList();
      state = state.copyWith(items: next);
      return true;
    }
    try {
      final lang = ref.read(appSettingsProvider).language;
      final updated = await ref
          .read(chatApiClientProvider)
          .updateConversation(
            conv.id,
            isPinned: !conv.isPinned,
            language: lang,
          );
      upsert(updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> delete(String id) async {
    if (!_isLiveAuth) {
      state = state.copyWith(
        items: state.items.where((c) => c.id != id).toList(),
      );
      return true;
    }
    try {
      final lang = ref.read(appSettingsProvider).language;
      await ref
          .read(chatApiClientProvider)
          .deleteConversation(id, language: lang);
      state = state.copyWith(
        items: state.items.where((c) => c.id != id).toList(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

final conversationsProvider =
    NotifierProvider<ConversationsNotifier, ConversationsState>(
      ConversationsNotifier.new,
    );

class ActiveChatState {
  const ActiveChatState({
    this.conversation,
    this.messages = const [],
    this.isLoading = false,
    this.isSending = false,
    this.errorMessage,
    this.lastFailedContent,
    this.lastIntelligenceMeta,
    this.lastMemoryEvents,
    this.messageIntelligence = const {},
  });

  final ChatConversation? conversation;
  final List<ChatMessageItem> messages;
  final bool isLoading;
  final bool isSending;
  final String? errorMessage;
  final String? lastFailedContent;
  final ChatIntelligenceMeta? lastIntelligenceMeta;
  final ChatMemoryEvents? lastMemoryEvents;
  final Map<String, ChatIntelligenceMeta> messageIntelligence;

  ActiveChatState copyWith({
    ChatConversation? conversation,
    bool clearConversation = false,
    List<ChatMessageItem>? messages,
    bool? isLoading,
    bool? isSending,
    String? errorMessage,
    bool clearError = false,
    String? lastFailedContent,
    bool clearFailedContent = false,
    ChatIntelligenceMeta? lastIntelligenceMeta,
    bool clearIntelligence = false,
    ChatMemoryEvents? lastMemoryEvents,
    bool clearMemoryEvents = false,
    Map<String, ChatIntelligenceMeta>? messageIntelligence,
  }) {
    return ActiveChatState(
      conversation: clearConversation
          ? null
          : (conversation ?? this.conversation),
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastFailedContent: clearFailedContent
          ? null
          : (lastFailedContent ?? this.lastFailedContent),
      lastIntelligenceMeta: clearIntelligence
          ? null
          : (lastIntelligenceMeta ?? this.lastIntelligenceMeta),
      lastMemoryEvents: clearMemoryEvents
          ? null
          : (lastMemoryEvents ?? this.lastMemoryEvents),
      messageIntelligence: messageIntelligence ?? this.messageIntelligence,
    );
  }
}

class ActiveChatNotifier extends Notifier<ActiveChatState> {
  @override
  ActiveChatState build() {
    ref.watch(
      authProvider.select((a) => '${a.status.name}:${a.user?.id ?? ''}'),
    );
    return const ActiveChatState();
  }

  bool get _isLiveAuth =>
      ref.read(authProvider).status == AuthStatus.authenticated;

  void startNewConversation() {
    state = const ActiveChatState();
  }

  Future<void> loadConversation(String conversationId) async {
    if (!_isLiveAuth) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final lang = ref.read(appSettingsProvider).language;
      final res = await ref
          .read(chatApiClientProvider)
          .getConversation(conversationId, language: lang);
      state = ActiveChatState(
        conversation: res.conversation,
        messages: res.messages,
      );
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load conversation messages.',
      );
    }
  }

  Future<bool> sendMessage(
    String rawContent, {
    String inputMode = 'text',
  }) async {
    final content = rawContent.trim();
    if (content.isEmpty || state.isSending) return false;

    final lang = ref.read(appSettingsProvider).language;

    if (!_isLiveAuth) {
      if (!kDebugMode) return false;
      final now = DateTime.now();
      final replyText = switch (lang) {
        SupportedLanguage.bn => 'আপনার বার্তা পেয়েছি। এটি লোকাল UI প্রিভিউ—লাইভ চ্যাট API-এর জন্য সাইন ইন করুন।',
        SupportedLanguage.hi => 'आपका संदेश प्राप्त हुआ। यह लोकल UI प्रीव्यू है—लाइव चैट API के लिए साइन इन करें।',
        SupportedLanguage.en => 'Message received in local UI preview. Sign in to use the live Phase 3 chat API.',
      };
      final next = List<ChatMessageItem>.of(state.messages)
        ..add(
          ChatMessageItem(
            id: 'local-u-${now.millisecondsSinceEpoch}',
            conversationId: 'local-preview',
            sequence: state.messages.length + 1,
            role: 'user',
            content: content,
            language: lang,
            createdAt: now,
            inputMode: inputMode,
          ),
        )
        ..add(
          ChatMessageItem(
            id: 'local-a-${now.millisecondsSinceEpoch}',
            conversationId: 'local-preview',
            sequence: state.messages.length + 2,
            role: 'assistant',
            content: replyText,
            language: lang,
            createdAt: now,
            inputMode: inputMode,
            provider: 'local-preview',
          ),
        );
      state = state.copyWith(messages: next, clearError: true);
      return true;
    }

    state = state.copyWith(
      isSending: true,
      clearError: true,
      clearFailedContent: true,
    );

    try {
      final res = await ref
          .read(chatApiClientProvider)
          .sendMessage(
            conversationId: state.conversation?.id,
            content: content,
            language: lang,
            inputMode: inputMode,
          );
      final updatedMsgs = List<ChatMessageItem>.of(state.messages)
        ..add(res.userMessage)
        ..add(res.assistantMessage);

      final updatedIntel = Map<String, ChatIntelligenceMeta>.of(
        state.messageIntelligence,
      );
      if (res.intelligenceMeta != null) {
        updatedIntel[res.assistantMessage.id] = res.intelligenceMeta!;
      }

      state = ActiveChatState(
        conversation: res.conversation,
        messages: updatedMsgs,
        lastIntelligenceMeta: res.intelligenceMeta,
        lastMemoryEvents: res.memoryEvents,
        messageIntelligence: updatedIntel,
      );
      ref.read(conversationsProvider.notifier).upsert(res.conversation);
      if (res.memoryEvents != null && res.memoryEvents!.hasEvents) {
        Future.microtask(() => ref.read(memoryProvider.notifier).refresh());
      }
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(
        isSending: false,
        errorMessage: e.message,
        lastFailedContent: content,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSending: false,
        errorMessage: 'Failed to send message. Check API server.',
        lastFailedContent: content,
      );
      return false;
    }
  }

  Future<bool> renameActive(String title) async {
    final conv = state.conversation;
    if (conv == null) return false;
    final ok = await ref
        .read(conversationsProvider.notifier)
        .rename(conv.id, title);
    if (ok) {
      state = state.copyWith(
        conversation: ChatConversation(
          id: conv.id,
          title: title,
          language: conv.language,
          lastMessagePreview: conv.lastMessagePreview,
          messageCount: conv.messageCount,
          isPinned: conv.isPinned,
          lastMessageAt: conv.lastMessageAt,
        ),
      );
    }
    return ok;
  }

  Future<bool> deleteActive() async {
    final conv = state.conversation;
    if (conv == null) return false;
    final ok = await ref.read(conversationsProvider.notifier).delete(conv.id);
    if (ok) {
      state = const ActiveChatState();
    }
    return ok;
  }
}

final activeChatProvider =
    NotifierProvider<ActiveChatNotifier, ActiveChatState>(
      ActiveChatNotifier.new,
    );
