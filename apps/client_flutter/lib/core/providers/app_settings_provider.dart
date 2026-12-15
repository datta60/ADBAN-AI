import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../storage/preferences_storage.dart';

class AppSettingsState {
  const AppSettingsState({
    this.language = SupportedLanguage.en,
    this.themePreference = AppThemePreference.dark,
    this.proactivityLevel = ProactivityLevel.balanced,
    this.banglishMode = BanglishResponseMode.banglaScript,
    this.autoSaveMemory = true,
    this.askBeforeSensitiveMemory = true,
    this.memoryRetentionDays = 90,
    this.onboardingCompleted = false,
  });

  final SupportedLanguage language;
  final AppThemePreference themePreference;
  final ProactivityLevel proactivityLevel;
  final BanglishResponseMode banglishMode;
  final bool autoSaveMemory;
  final bool askBeforeSensitiveMemory;
  final int memoryRetentionDays;
  final bool onboardingCompleted;

  AppSettingsState copyWith({
    SupportedLanguage? language,
    AppThemePreference? themePreference,
    ProactivityLevel? proactivityLevel,
    BanglishResponseMode? banglishMode,
    bool? autoSaveMemory,
    bool? askBeforeSensitiveMemory,
    int? memoryRetentionDays,
    bool? onboardingCompleted,
  }) {
    return AppSettingsState(
      language: language ?? this.language,
      themePreference: themePreference ?? this.themePreference,
      proactivityLevel: proactivityLevel ?? this.proactivityLevel,
      banglishMode: banglishMode ?? this.banglishMode,
      autoSaveMemory: autoSaveMemory ?? this.autoSaveMemory,
      askBeforeSensitiveMemory:
          askBeforeSensitiveMemory ?? this.askBeforeSensitiveMemory,
      memoryRetentionDays: memoryRetentionDays ?? this.memoryRetentionDays,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }
}

final preferencesStorageProvider = Provider<PreferencesStorage>((ref) {
  return createPlatformPreferencesStorage();
});

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  static const _kLangKey = 'language_code';
  static const _kThemeKey = 'theme_mode';
  static const _kOnboardingKey = 'onboarding_completed';

  @override
  AppSettingsState build() {
    Future.microtask(_hydrate);
    return const AppSettingsState();
  }

  Future<void> _hydrate() async {
    final storage = ref.read(preferencesStorageProvider);
    final savedLang = await storage.read(_kLangKey);
    final savedTheme = await storage.read(_kThemeKey);
    final savedOnboarding = await storage.read(_kOnboardingKey);

    state = state.copyWith(
      language: savedLang != null
          ? SupportedLanguage.fromCode(savedLang)
          : state.language,
      themePreference: savedTheme != null
          ? AppThemePreference.values.firstWhere(
              (t) => t.name == savedTheme,
              orElse: () => AppThemePreference.dark,
            )
          : state.themePreference,
      onboardingCompleted: savedOnboarding == 'true',
    );
  }

  Future<void> setLanguage(SupportedLanguage language) async {
    state = state.copyWith(language: language);
    await ref.read(preferencesStorageProvider).write(_kLangKey, language.code);
  }

  Future<void> setThemePreference(AppThemePreference theme) async {
    state = state.copyWith(themePreference: theme);
    await ref.read(preferencesStorageProvider).write(_kThemeKey, theme.name);
  }

  void setProactivity(ProactivityLevel level) {
    state = state.copyWith(proactivityLevel: level);
  }

  void setBanglishMode(BanglishResponseMode mode) {
    state = state.copyWith(banglishMode: mode);
  }

  void setAutoSaveMemory(bool enabled) {
    state = state.copyWith(autoSaveMemory: enabled);
  }

  void setAskBeforeSensitiveMemory(bool enabled) {
    state = state.copyWith(askBeforeSensitiveMemory: enabled);
  }

  void setMemoryRetentionDays(int days) {
    state = state.copyWith(memoryRetentionDays: days);
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(onboardingCompleted: true);
    await ref.read(preferencesStorageProvider).write(_kOnboardingKey, 'true');
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
      AppSettingsNotifier.new,
    );
