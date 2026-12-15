import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/auth_api_client.dart';
import '../../core/network/memory_api_client.dart';
import '../../core/providers/app_settings_provider.dart';
import '../auth/auth_provider.dart';

final memoryApiClientProvider = Provider<MemoryApiClient>((ref) {
  return MemoryApiClient(ref.read(authApiClientProvider));
});

class MemoryState {
  const MemoryState({
    this.activeMemories = const [],
    this.pendingMemories = const [],
    this.activeCount = 0,
    this.pendingCount = 0,
    this.nextCursor,
    this.settings = const MemorySettings(),
    this.searchQuery = '',
    this.categoryFilter,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final List<MemoryItem> activeMemories;
  final List<MemoryItem> pendingMemories;
  final int activeCount;
  final int pendingCount;
  final String? nextCursor;
  final MemorySettings settings;
  final String searchQuery;
  final MemoryCategoryType? categoryFilter;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isSubmitting;
  final String? errorMessage;

  MemoryState copyWith({
    List<MemoryItem>? activeMemories,
    List<MemoryItem>? pendingMemories,
    int? activeCount,
    int? pendingCount,
    String? nextCursor,
    bool clearNextCursor = false,
    MemorySettings? settings,
    String? searchQuery,
    MemoryCategoryType? categoryFilter,
    bool clearCategoryFilter = false,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MemoryState(
      activeMemories: activeMemories ?? this.activeMemories,
      pendingMemories: pendingMemories ?? this.pendingMemories,
      activeCount: activeCount ?? this.activeCount,
      pendingCount: pendingCount ?? this.pendingCount,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      settings: settings ?? this.settings,
      searchQuery: searchQuery ?? this.searchQuery,
      categoryFilter: clearCategoryFilter
          ? null
          : (categoryFilter ?? this.categoryFilter),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MemoryNotifier extends Notifier<MemoryState> {
  @override
  MemoryState build() {
    // Watching auth user/status guarantees private memory state clears
    // immediately on logout or account switch.
    ref.watch(
      authProvider.select((a) => '${a.status.name}:${a.user?.id ?? ''}'),
    );
    return const MemoryState();
  }

  bool get _isLocalPreview =>
      kDebugMode && ref.read(authProvider).status == AuthStatus.localPreview;

  bool get _isAuthenticated =>
      ref.read(authProvider).status == AuthStatus.authenticated;

  Future<void> refresh() async {
    if (_isLocalPreview) {
      state = state.copyWith(isLoading: false, clearError: true);
      return;
    }
    if (!_isAuthenticated || state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;

      final results = await Future.wait([
        api.listMemories(
          status: 'active',
          category: state.categoryFilter,
          query: state.searchQuery,
          limit: 20,
          language: lang,
        ),
        api.listMemories(status: 'pending_consent', limit: 20, language: lang),
        api.getSettings(language: lang),
      ]);

      final activePage = results[0] as MemoryListPage;
      final pendingPage = results[1] as MemoryListPage;
      final settings = results[2] as MemorySettings;

      state = state.copyWith(
        activeMemories: activePage.memories,
        pendingMemories: pendingPage.memories,
        activeCount: activePage.activeCount,
        pendingCount: pendingPage.pendingCount,
        nextCursor: activePage.nextCursor,
        clearNextCursor: activePage.nextCursor == null,
        settings: settings,
        isLoading: false,
      );
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load personal memories.',
      );
    }
  }

  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    if (_isLocalPreview ||
        !_isAuthenticated ||
        cursor == null ||
        state.isLoadingMore) {
      return;
    }

    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final nextPage = await api.listMemories(
        status: 'active',
        category: state.categoryFilter,
        query: state.searchQuery,
        cursor: cursor,
        limit: 20,
        language: lang,
      );

      final existingIds = state.activeMemories.map((m) => m.id).toSet();
      final merged = [
        ...state.activeMemories,
        ...nextPage.memories.where((m) => !existingIds.contains(m.id)),
      ];

      state = state.copyWith(
        activeMemories: merged,
        activeCount: nextPage.activeCount,
        pendingCount: nextPage.pendingCount,
        nextCursor: nextPage.nextCursor,
        clearNextCursor: nextPage.nextCursor == null,
        isLoadingMore: false,
      );
    } on AuthApiException catch (e) {
      state = state.copyWith(isLoadingMore: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: 'Unable to load more memories.',
      );
    }
  }

  Future<void> setFilters({
    String? searchQuery,
    MemoryCategoryType? categoryFilter,
    bool clearCategoryFilter = false,
  }) async {
    state = state.copyWith(
      searchQuery: searchQuery ?? state.searchQuery,
      categoryFilter: categoryFilter,
      clearCategoryFilter: clearCategoryFilter,
      clearNextCursor: true,
    );
    await refresh();
  }

  Future<bool> createMemory({
    required MemoryCategoryType category,
    required String content,
    bool isPinned = false,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty || state.isSubmitting) return false;

    if (_isLocalPreview) {
      final now = DateTime.now();
      final item = MemoryItem(
        id: 'local-mem-${now.millisecondsSinceEpoch}',
        category: category,
        content: trimmed,
        normalizedKey: '${category.name}:manual',
        language: ref.read(appSettingsProvider).language,
        sourceType: 'manual',
        confidence: 1.0,
        status: 'active',
        isPinned: isPinned,
        isSensitive: false,
        createdAt: now,
        updatedAt: now,
      );
      state = state.copyWith(
        activeMemories: [item, ...state.activeMemories],
        activeCount: state.activeCount + 1,
      );
      return true;
    }

    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final created = await api.createMemory(
        category: category,
        content: trimmed,
        language: lang,
        isPinned: isPinned,
      );

      if (created.isPendingConsent) {
        state = state.copyWith(
          pendingMemories: [created, ...state.pendingMemories],
          pendingCount: state.pendingCount + 1,
          isSubmitting: false,
        );
      } else {
        state = state.copyWith(
          activeMemories: [created, ...state.activeMemories],
          activeCount: state.activeCount + 1,
          isSubmitting: false,
        );
      }
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to save memory.',
      );
      return false;
    }
  }

  Future<bool> updateMemory(
    String memoryId, {
    String? content,
    MemoryCategoryType? category,
  }) async {
    if (state.isSubmitting) return false;
    if (_isLocalPreview) {
      state = state.copyWith(
        activeMemories: state.activeMemories
            .map(
              (m) => m.id == memoryId
                  ? m.copyWith(content: content, category: category)
                  : m,
            )
            .toList(),
      );
      return true;
    }
    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final updated = await api.updateMemory(
        memoryId,
        content: content,
        category: category,
        language: lang,
      );
      state = state.copyWith(
        activeMemories: state.activeMemories
            .map((m) => m.id == memoryId ? updated : m)
            .toList(),
        isSubmitting: false,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to update memory.',
      );
      return false;
    }
  }

  Future<bool> togglePin(MemoryItem item) async {
    if (state.isSubmitting) return false;
    final nextPinned = !item.isPinned;

    if (_isLocalPreview) {
      state = state.copyWith(
        activeMemories: state.activeMemories
            .map((m) => m.id == item.id ? m.copyWith(isPinned: nextPinned) : m)
            .toList(),
      );
      return true;
    }
    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final updated = await api.setPinned(item.id, nextPinned, language: lang);
      final list = state.activeMemories
          .map((m) => m.id == item.id ? updated : m)
          .toList();
      list.sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
      state = state.copyWith(activeMemories: list, isSubmitting: false);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to update pin state.',
      );
      return false;
    }
  }

  Future<bool> approvePending(String memoryId) async {
    if (state.isSubmitting || !_isAuthenticated) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final approved = await api.approveMemory(memoryId, language: lang);
      state = state.copyWith(
        pendingMemories: state.pendingMemories
            .where((m) => m.id != memoryId)
            .toList(),
        pendingCount: (state.pendingCount - 1).clamp(0, 100000),
        activeMemories: [approved, ...state.activeMemories],
        activeCount: state.activeCount + 1,
        isSubmitting: false,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to approve memory.',
      );
      return false;
    }
  }

  Future<bool> dismissPending(String memoryId) async {
    if (state.isSubmitting || !_isAuthenticated) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      await api.dismissMemory(memoryId, language: lang);
      state = state.copyWith(
        pendingMemories: state.pendingMemories
            .where((m) => m.id != memoryId)
            .toList(),
        pendingCount: (state.pendingCount - 1).clamp(0, 100000),
        isSubmitting: false,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to dismiss memory.',
      );
      return false;
    }
  }

  Future<bool> deleteMemory(String memoryId) async {
    if (state.isSubmitting) return false;
    if (_isLocalPreview) {
      state = state.copyWith(
        activeMemories: state.activeMemories
            .where((m) => m.id != memoryId)
            .toList(),
        activeCount: (state.activeCount - 1).clamp(0, 100000),
      );
      return true;
    }
    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      await api.deleteMemory(memoryId, language: lang);
      state = state.copyWith(
        activeMemories: state.activeMemories
            .where((m) => m.id != memoryId)
            .toList(),
        activeCount: (state.activeCount - 1).clamp(0, 100000),
        isSubmitting: false,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to delete memory.',
      );
      return false;
    }
  }

  Future<bool> clearAllMemories() async {
    if (state.isSubmitting) return false;
    if (_isLocalPreview) {
      state = state.copyWith(
        activeMemories: const [],
        pendingMemories: const [],
        activeCount: 0,
        pendingCount: 0,
        clearNextCursor: true,
      );
      return true;
    }
    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      await api.clearMemories(scope: 'all', language: lang);
      state = state.copyWith(
        activeMemories: const [],
        pendingMemories: const [],
        activeCount: 0,
        pendingCount: 0,
        clearNextCursor: true,
        isSubmitting: false,
      );
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to clear memories.',
      );
      return false;
    }
  }

  Future<bool> updateSettings({
    bool? memoryEnabled,
    bool? autoExtractEnabled,
    bool? askBeforeSavingSensitive,
    int? retentionDays,
    bool clearRetentionDays = false,
  }) async {
    if (state.isSubmitting) return false;
    if (_isLocalPreview) {
      state = state.copyWith(
        settings: state.settings.copyWith(
          memoryEnabled: memoryEnabled,
          autoExtractEnabled: autoExtractEnabled,
          askBeforeSavingSensitive: askBeforeSavingSensitive,
          retentionDays: retentionDays,
          clearRetentionDays: clearRetentionDays,
        ),
      );
      return true;
    }
    if (!_isAuthenticated) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(memoryApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final updated = await api.updateSettings(
        memoryEnabled: memoryEnabled,
        autoExtractEnabled: autoExtractEnabled,
        askBeforeSavingSensitive: askBeforeSavingSensitive,
        retentionDays: retentionDays,
        clearRetentionDays: clearRetentionDays,
        language: lang,
      );
      state = state.copyWith(settings: updated, isSubmitting: false);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to update memory settings.',
      );
      return false;
    }
  }
}

final memoryProvider = NotifierProvider<MemoryNotifier, MemoryState>(
  MemoryNotifier.new,
);
