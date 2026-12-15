import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/voice_api_client.dart';
import '../../core/providers/app_settings_provider.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_provider.dart';
import 'services/device_stt_service.dart';
import 'services/device_tts_service.dart';
import 'services/voice_interfaces.dart';

enum VoiceConversationPhase { idle, listening, thinking, speaking, error }

class VoiceSessionState {
  const VoiceSessionState({
    this.phase = VoiceConversationPhase.idle,
    this.hasMicPermission = false,
    this.isMuted = false,
    this.continuousMode = false,
    this.partialTranscript = '',
    this.finalTranscript = '',
    this.lastReply = '',
    this.errorMessage,
    this.sttProviderName = 'device_speech_to_text',
    this.ttsProviderName = 'device_flutter_tts',
  });

  final VoiceConversationPhase phase;
  final bool hasMicPermission;
  final bool isMuted;

  /// Continuous listening is strictly OFF by default per Phase 4 privacy rules.
  final bool continuousMode;
  final String partialTranscript;
  final String finalTranscript;
  final String lastReply;
  final String? errorMessage;
  final String sttProviderName;
  final String ttsProviderName;

  bool get isMicActive => phase == VoiceConversationPhase.listening && !isMuted;

  VoiceSessionState copyWith({
    VoiceConversationPhase? phase,
    bool? hasMicPermission,
    bool? isMuted,
    bool? continuousMode,
    String? partialTranscript,
    String? finalTranscript,
    String? lastReply,
    String? errorMessage,
    bool clearError = false,
    String? sttProviderName,
    String? ttsProviderName,
  }) {
    return VoiceSessionState(
      phase: phase ?? this.phase,
      hasMicPermission: hasMicPermission ?? this.hasMicPermission,
      isMuted: isMuted ?? this.isMuted,
      continuousMode: continuousMode ?? this.continuousMode,
      partialTranscript: partialTranscript ?? this.partialTranscript,
      finalTranscript: finalTranscript ?? this.finalTranscript,
      lastReply: lastReply ?? this.lastReply,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sttProviderName: sttProviderName ?? this.sttProviderName,
      ttsProviderName: ttsProviderName ?? this.ttsProviderName,
    );
  }
}

final voiceSttServiceProvider = Provider<IVoiceSttService>((ref) {
  final svc = DeviceSttService();
  ref.onDispose(svc.dispose);
  return svc;
});

final voiceTtsServiceProvider = Provider<IVoiceTtsService>((ref) {
  final svc = DeviceTtsService();
  ref.onDispose(svc.dispose);
  return svc;
});

final voiceApiClientProvider = Provider<VoiceApiClient>((ref) {
  return VoiceApiClient(ref.read(authApiClientProvider));
});

class VoiceSessionController extends Notifier<VoiceSessionState> {
  int _sessionGeneration = 0;
  bool _turnSubmittedForCurrentListen = false;
  bool _isSubmittingTurn = false;

  @override
  VoiceSessionState build() {
    ref.watch(
      authProvider.select((a) => '${a.status.name}:${a.user?.id ?? ''}'),
    );
    final stt = ref.read(voiceSttServiceProvider);
    final tts = ref.read(voiceTtsServiceProvider);

    tts.setCallbacks(
      onStart: () {
        if (state.phase != VoiceConversationPhase.idle) {
          state = state.copyWith(
            phase: VoiceConversationPhase.speaking,
            clearError: true,
          );
        }
      },
      onComplete: () {
        if (state.phase == VoiceConversationPhase.speaking) {
          state = state.copyWith(phase: VoiceConversationPhase.idle);
          if (state.continuousMode && !state.isMuted) {
            Future.microtask(startListening);
          }
        }
      },
      onError: (msg) {
        state = state.copyWith(
          phase: VoiceConversationPhase.error,
          errorMessage: msg,
        );
      },
    );

    return VoiceSessionState(
      sttProviderName: stt.providerName,
      ttsProviderName: tts.providerName,
    );
  }

  /// Explicit user-triggered listening start. Never auto-records without consent.
  Future<bool> startListening() async {
    final stt = ref.read(voiceSttServiceProvider);
    final tts = ref.read(voiceTtsServiceProvider);
    final lang = ref.read(appSettingsProvider).language;

    final gen = ++_sessionGeneration;
    _turnSubmittedForCurrentListen = false;

    if (state.phase == VoiceConversationPhase.speaking) {
      await tts.stop();
    }

    if (state.isMuted) {
      state = state.copyWith(isMuted: false, clearError: true);
    }

    final initialized = await stt.initialize();
    var granted = await stt.hasPermission();
    if (!granted && initialized) {
      granted = await stt.requestPermission();
    }

    if (gen != _sessionGeneration) return false;

    if (!initialized || !granted) {
      state = state.copyWith(
        phase: VoiceConversationPhase.error,
        hasMicPermission: granted,
        sttProviderName: stt.providerName,
        errorMessage: !initialized
            ? 'Speech recognition is unavailable on this device or browser.'
            : 'Microphone permission is required for voice input.',
      );
      return false;
    }

    state = state.copyWith(
      phase: VoiceConversationPhase.listening,
      hasMicPermission: true,
      partialTranscript: '',
      sttProviderName: stt.providerName,
      clearError: true,
    );

    await stt.startListening(
      language: lang,
      onResult: (transcript, isFinal) {
        if (gen != _sessionGeneration) return;
        if (!isFinal) {
          state = state.copyWith(partialTranscript: transcript);
          return;
        }
        _handleFinalTranscript(transcript, gen);
      },
      onError: (err) {
        if (gen != _sessionGeneration) return;
        state = state.copyWith(
          phase: VoiceConversationPhase.error,
          sttProviderName: stt.providerName,
          errorMessage: err,
        );
      },
    );

    return true;
  }

  Future<void> _handleFinalTranscript(String rawTranscript, int gen) async {
    if (gen != _sessionGeneration) return;
    if (_turnSubmittedForCurrentListen || _isSubmittingTurn) return;
    if (state.phase != VoiceConversationPhase.listening) return;

    final trimmed = rawTranscript.trim();
    if (trimmed.isEmpty) {
      await ref.read(voiceSttServiceProvider).stopListening();
      if (gen == _sessionGeneration) {
        state = state.copyWith(
          phase: VoiceConversationPhase.idle,
          partialTranscript: '',
        );
      }
      return;
    }

    _turnSubmittedForCurrentListen = true;
    _isSubmittingTurn = true;

    try {
      await ref.read(voiceSttServiceProvider).stopListening();
      if (gen != _sessionGeneration) return;

      state = state.copyWith(
        phase: VoiceConversationPhase.thinking,
        finalTranscript: trimmed,
        partialTranscript: trimmed,
        clearError: true,
      );

      final ok = await ref
          .read(activeChatProvider.notifier)
          .sendMessage(trimmed, inputMode: 'voice');

      if (gen != _sessionGeneration) return;

      if (!ok) {
        final chatErr = ref.read(activeChatProvider).errorMessage;
        state = state.copyWith(
          phase: VoiceConversationPhase.error,
          errorMessage: chatErr ?? 'Unable to get AI response.',
        );
        return;
      }

      final messages = ref.read(activeChatProvider).messages;
      final reply = messages.isNotEmpty ? messages.last.content : '';
      if (reply.isEmpty) {
        state = state.copyWith(phase: VoiceConversationPhase.idle);
        return;
      }

      await speakResponse(reply);
    } finally {
      _isSubmittingTurn = false;
    }
  }

  /// Stops active listening and any active TTS playback cleanly.
  Future<void> stopListening() async {
    _sessionGeneration++;
    await ref.read(voiceSttServiceProvider).stopListening();
    await ref.read(voiceTtsServiceProvider).stop();
    if (state.phase != VoiceConversationPhase.idle) {
      state = state.copyWith(phase: VoiceConversationPhase.idle);
    }
  }

  Future<void> toggleMute() async {
    final nextMuted = !state.isMuted;
    if (nextMuted) {
      _sessionGeneration++;
      await ref.read(voiceSttServiceProvider).cancelListening();
      await ref.read(voiceTtsServiceProvider).stop();
      final nextPhase =
          state.phase == VoiceConversationPhase.listening ||
              state.phase == VoiceConversationPhase.speaking ||
              state.phase == VoiceConversationPhase.thinking
          ? VoiceConversationPhase.idle
          : state.phase;
      state = state.copyWith(isMuted: true, phase: nextPhase);
      return;
    }
    state = state.copyWith(isMuted: false);
  }

  /// Speaks a response using TTS unless muted.
  Future<void> speakResponse(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(lastReply: trimmed, clearError: true);
    if (state.isMuted) {
      state = state.copyWith(phase: VoiceConversationPhase.idle);
      return;
    }

    final tts = ref.read(voiceTtsServiceProvider);
    final lang = ref.read(appSettingsProvider).language;
    state = state.copyWith(
      phase: VoiceConversationPhase.speaking,
      ttsProviderName: tts.providerName,
    );
    await tts.speak(trimmed, language: lang);
  }

  /// Immediately stops TTS playback and cancels active STT (barge-in control).
  Future<void> interrupt() async {
    _sessionGeneration++;
    await ref.read(voiceTtsServiceProvider).stop();
    await ref.read(voiceSttServiceProvider).cancelListening();
    state = state.copyWith(
      phase: VoiceConversationPhase.idle,
      clearError: true,
    );
  }

  void setContinuousMode(bool enabled) {
    state = state.copyWith(continuousMode: enabled);
  }

  void clearError() {
    state = state.copyWith(
      phase: VoiceConversationPhase.idle,
      clearError: true,
    );
  }
}

final voiceSessionProvider =
    NotifierProvider<VoiceSessionController, VoiceSessionState>(
      VoiceSessionController.new,
    );
