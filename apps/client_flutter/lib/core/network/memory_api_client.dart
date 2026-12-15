import '../constants/app_constants.dart';
import 'auth_api_client.dart';

enum MemoryCategoryType {
  profile,
  preference,
  routine,
  project,
  fact;

  static MemoryCategoryType fromWire(String? raw) {
    return MemoryCategoryType.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => MemoryCategoryType.fact,
    );
  }
}

class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.category,
    required this.content,
    required this.normalizedKey,
    required this.language,
    required this.sourceType,
    required this.confidence,
    required this.status,
    required this.isPinned,
    required this.isSensitive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final MemoryCategoryType category;
  final String content;
  final String normalizedKey;
  final SupportedLanguage language;
  final String sourceType; // 'chat' | 'voice' | 'manual'
  final double confidence;
  final String status; // 'active' | 'pending_consent' | 'superseded'
  final bool isPinned;
  final bool isSensitive;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPendingConsent => status == 'pending_consent';

  MemoryItem copyWith({
    MemoryCategoryType? category,
    String? content,
    String? status,
    bool? isPinned,
    bool? isSensitive,
    DateTime? updatedAt,
  }) {
    return MemoryItem(
      id: id,
      category: category ?? this.category,
      content: content ?? this.content,
      normalizedKey: normalizedKey,
      language: language,
      sourceType: sourceType,
      confidence: confidence,
      status: status ?? this.status,
      isPinned: isPinned ?? this.isPinned,
      isSensitive: isSensitive ?? this.isSensitive,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory MemoryItem.fromJson(Map<String, dynamic> json) {
    return MemoryItem(
      id: json['id'] as String,
      category: MemoryCategoryType.fromWire(json['category'] as String?),
      content: (json['content'] as String?) ?? '',
      normalizedKey: (json['normalizedKey'] as String?) ?? '',
      language: SupportedLanguage.fromCode(json['language'] as String?),
      sourceType: (json['sourceType'] as String?) ?? 'manual',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 1.0,
      status: (json['status'] as String?) ?? 'active',
      isPinned: (json['isPinned'] as bool?) ?? false,
      isSensitive: (json['isSensitive'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class MemorySettings {
  const MemorySettings({
    this.memoryEnabled = true,
    this.autoExtractEnabled = true,
    this.askBeforeSavingSensitive = true,
    this.retentionDays,
  });

  final bool memoryEnabled;
  final bool autoExtractEnabled;
  final bool askBeforeSavingSensitive;
  final int? retentionDays;

  MemorySettings copyWith({
    bool? memoryEnabled,
    bool? autoExtractEnabled,
    bool? askBeforeSavingSensitive,
    int? retentionDays,
    bool clearRetentionDays = false,
  }) {
    return MemorySettings(
      memoryEnabled: memoryEnabled ?? this.memoryEnabled,
      autoExtractEnabled: autoExtractEnabled ?? this.autoExtractEnabled,
      askBeforeSavingSensitive:
          askBeforeSavingSensitive ?? this.askBeforeSavingSensitive,
      retentionDays: clearRetentionDays
          ? null
          : (retentionDays ?? this.retentionDays),
    );
  }

  factory MemorySettings.fromJson(Map<String, dynamic> json) {
    return MemorySettings(
      memoryEnabled: (json['memoryEnabled'] as bool?) ?? true,
      autoExtractEnabled: (json['autoExtractEnabled'] as bool?) ?? true,
      askBeforeSavingSensitive:
          (json['askBeforeSavingSensitive'] as bool?) ?? true,
      retentionDays: (json['retentionDays'] as num?)?.toInt(),
    );
  }
}

class MemoryListPage {
  const MemoryListPage({
    required this.memories,
    required this.activeCount,
    required this.pendingCount,
    required this.nextCursor,
  });

  final List<MemoryItem> memories;
  final int activeCount;
  final int pendingCount;
  final String? nextCursor;
}

class MemoryApiClient {
  MemoryApiClient(this._authClient);

  final AuthApiClient _authClient;

  Future<MemoryListPage> listMemories({
    String status = 'active',
    MemoryCategoryType? category,
    String? query,
    int limit = 20,
    String? cursor,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final params = <String, String>{'status': status, 'limit': '$limit'};
    if (category != null) params['category'] = category.name;
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (cursor != null && cursor.isNotEmpty) params['cursor'] = cursor;

    final uri = Uri(path: '/memories', queryParameters: params);
    final data = await _authClient.authorizedGet(
      uri.toString(),
      language: language,
    );
    final raw = (data['memories'] as List<dynamic>?) ?? const [];
    final counts = data['counts'] as Map<String, dynamic>?;

    return MemoryListPage(
      memories: raw
          .map((e) => MemoryItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeCount: (counts?['active'] as num?)?.toInt() ?? raw.length,
      pendingCount: (counts?['pending'] as num?)?.toInt() ?? 0,
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<MemoryItem> createMemory({
    required MemoryCategoryType category,
    required String content,
    SupportedLanguage language = SupportedLanguage.en,
    bool? isPinned,
  }) async {
    final data = await _authClient.authorizedPost(
      '/memories',
      body: {
        'category': category.name,
        'content': content.trim(),
        'language': language.code,
        'isPinned': ?isPinned,
      },
      language: language,
    );
    return MemoryItem.fromJson(data['memory'] as Map<String, dynamic>);
  }

  Future<MemoryItem> getMemory(
    String memoryId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedGet(
      '/memories/$memoryId',
      language: language,
    );
    return MemoryItem.fromJson(data['memory'] as Map<String, dynamic>);
  }

  Future<MemoryItem> updateMemory(
    String memoryId, {
    String? content,
    MemoryCategoryType? category,
    bool? isPinned,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedPatch(
      '/memories/$memoryId',
      body: {
        'content': ?content?.trim(),
        if (category != null) 'category': category.name,
        'isPinned': ?isPinned,
      },
      language: language,
    );
    return MemoryItem.fromJson(data['memory'] as Map<String, dynamic>);
  }

  Future<void> deleteMemory(
    String memoryId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    await _authClient.authorizedDelete(
      '/memories/$memoryId',
      language: language,
    );
  }

  Future<MemoryItem> setPinned(
    String memoryId,
    bool isPinned, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedPatch(
      '/memories/$memoryId/pin',
      body: {'isPinned': isPinned},
      language: language,
    );
    return MemoryItem.fromJson(data['memory'] as Map<String, dynamic>);
  }

  Future<MemoryItem> approveMemory(
    String memoryId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedPost(
      '/memories/$memoryId/approve',
      language: language,
    );
    return MemoryItem.fromJson(data['memory'] as Map<String, dynamic>);
  }

  Future<void> dismissMemory(
    String memoryId, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    await _authClient.authorizedPost(
      '/memories/$memoryId/dismiss',
      language: language,
    );
  }

  Future<int> clearMemories({
    String scope = 'all',
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final uri = Uri(path: '/memories', queryParameters: {'scope': scope});
    final data = await _authClient.authorizedDelete(
      uri.toString(),
      language: language,
    );
    return (data['deletedCount'] as num?)?.toInt() ?? 0;
  }

  Future<MemorySettings> getSettings({
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedGet(
      '/memories/settings',
      language: language,
    );
    return MemorySettings.fromJson(data['settings'] as Map<String, dynamic>);
  }

  Future<MemorySettings> updateSettings({
    bool? memoryEnabled,
    bool? autoExtractEnabled,
    bool? askBeforeSavingSensitive,
    int? retentionDays,
    bool clearRetentionDays = false,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final body = <String, dynamic>{
      'memoryEnabled': ?memoryEnabled,
      'autoExtractEnabled': ?autoExtractEnabled,
      'askBeforeSavingSensitive': ?askBeforeSavingSensitive,
    };
    if (clearRetentionDays) {
      body['retentionDays'] = null;
    } else if (retentionDays != null) {
      body['retentionDays'] = retentionDays;
    }

    final data = await _authClient.authorizedPatch(
      '/memories/settings',
      body: body,
      language: language,
    );
    return MemorySettings.fromJson(data['settings'] as Map<String, dynamic>);
  }
}
