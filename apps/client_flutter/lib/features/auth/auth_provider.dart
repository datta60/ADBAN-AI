import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/auth_api_client.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/storage/secure_token_storage.dart';

enum AuthStatus { checking, unauthenticated, authenticated, localPreview }

bool canAccessWorkspaceForMode({
  required AuthStatus status,
  required bool isDebugMode,
}) {
  return status == AuthStatus.authenticated ||
      (isDebugMode && status == AuthStatus.localPreview);
}

class AuthState {
  const AuthState({
    this.status = AuthStatus.checking,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthUserProfile? user;
  final bool isSubmitting;
  final String? errorMessage;

  bool get canAccessWorkspace =>
      canAccessWorkspaceForMode(status: status, isDebugMode: kDebugMode);

  AuthState copyWith({
    AuthStatus? status,
    AuthUserProfile? user,
    bool clearUser = false,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final secureTokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return createPlatformTokenStorage();
});

final authApiClientProvider = Provider<AuthApiClient>((ref) {
  return AuthApiClient(tokenStorage: ref.read(secureTokenStorageProvider));
});

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(hydrateSession);
    return const AuthState(status: AuthStatus.checking);
  }

  Future<void> hydrateSession() async {
    try {
      final api = ref.read(authApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final restoredUser = await api.refreshSession(
        language: lang,
        timeout: const Duration(seconds: 2),
      );

      if (restoredUser != null) {
        await _syncUserPreferences(restoredUser);
        state = AuthState(status: AuthStatus.authenticated, user: restoredUser);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> _syncUserPreferences(AuthUserProfile user) async {
    final settings = ref.read(appSettingsProvider.notifier);
    await settings.setLanguage(user.language);
    await settings.setThemePreference(user.theme);
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(authApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      final user = await api.login(
        email: email,
        password: password,
        language: lang,
      );
      await _syncUserPreferences(user);
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to reach ADBAN AI server.',
      );
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
    required SupportedLanguage preferredLanguage,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(authApiClientProvider);
      final user = await api.register(
        email: email,
        password: password,
        displayName: displayName,
        preferredLanguage: preferredLanguage,
      );
      await _syncUserPreferences(user);
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to reach ADBAN AI server.',
      );
      return false;
    }
  }

  Future<bool> updateProfile({
    String? displayName,
    SupportedLanguage? language,
    AppThemePreference? theme,
  }) async {
    if (state.status != AuthStatus.authenticated) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(authApiClientProvider);
      final updated = await api.updateProfile(
        displayName: displayName,
        language: language,
        theme: theme,
      );
      await _syncUserPreferences(updated);
      state = AuthState(status: AuthStatus.authenticated, user: updated);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Failed to update profile.',
      );
      return false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (state.status != AuthStatus.authenticated) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final api = ref.read(authApiClientProvider);
      final lang = ref.read(appSettingsProvider).language;
      await api.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        language: lang,
      );
      state = const AuthState(status: AuthStatus.unauthenticated);
      return true;
    } on AuthApiException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Failed to change password.',
      );
      return false;
    }
  }

  void enterLocalPreviewMode() {
    if (!kDebugMode) return;
    state = const AuthState(status: AuthStatus.localPreview);
  }

  Future<void> logout() async {
    final api = ref.read(authApiClientProvider);
    final lang = ref.read(appSettingsProvider).language;
    await api.logout(language: lang);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> logoutAll() async {
    final api = ref.read(authApiClientProvider);
    final lang = ref.read(appSettingsProvider).language;
    try {
      await api.logoutAll(language: lang);
    } finally {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
