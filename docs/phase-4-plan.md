# ADBAN AI — Phase 4: Voice Conversation Implementation Plan

**Project:** ADBAN AI (*Arnob Datta · Bangladesh* — *"Your Personal Intelligence"*)  
**Baseline Commit:** `f4d60f5` (`main`)  
**Scope:** Phase 4 — Provider-Independent Voice Conversation (Free/Local-First STT & TTS + Phase 3 Chat Engine Integration)  
**Cost Policy:** Zero paid APIs, zero cloud voice billing, and zero API keys required; uses on-device / browser-native STT & TTS first while keeping cloud voice adapters pluggable.

---

## 1. Current State vs. Phase 4 Target

- **Already Implemented (Phases 1–3):**
  - Visual foundation in [voice_screen.dart](file:///Users/arnobdatta/Documents/ADBAN-AI/apps/client_flutter/lib/features/voice/voice_screen.dart) and 60fps [voice_orb.dart](file:///Users/arnobdatta/Documents/ADBAN-AI/apps/client_flutter/lib/core/widgets/voice_orb.dart) (`idle`, `listening`, `thinking`, `speaking`).
  - Phase 3 authenticated chat & conversation persistence (`POST /api/v1/chat/messages`, `/api/v1/conversations/*`).
  - `/api/v1/voice` placeholder returning `501 PHASE_NOT_ENABLED` in [v1.router.ts](file:///Users/arnobdatta/Documents/ADBAN-AI/services/api_gateway/src/modules/v1.router.ts).
- **Phase 4 Additions (Implemented in Phase 4 upon approval):**
  - Real on-device/browser STT & TTS behind replaceable interfaces.
  - Explicit microphone permission flow, Start/Stop/Mute/Interrupt controls, and opt-in Continuous Conversation loop.
  - Unified voice + text conversation history persisted via Phase 3 Chat Engine.
- **Future Possibilities (Deferred Beyond Phase 4):**
  - Paid cloud STT/TTS providers (OpenAI Whisper/Realtime, Google Cloud Chirp STT / Neural2 TTS, ElevenLabs) for enhanced Bangladeshi Bangla (`bn-BD`) prosody and Banglish code-switching.
  - Full-duplex WebSocket audio streaming and server-side VAD.

---

## 2. Voice Architecture & Provider-Independent Interfaces

```text
Flutter Voice UI (VoiceScreen + VoiceOrb)
  │
  ├── VoiceSessionController (Riverpod Notifier)
  │     ├── Permission & Consent Gate (explicit Start, active-mic indicator)
  │     ├── IVoiceSttService
  │     │     ├── DeviceSttService (speech_to_text: OS / Web Speech API)
  │     │     └── Fallback/MockSttService (tests & unsupported browsers)
  │     ├── Phase 3 Chat Integration (ActiveChatNotifier / ChatApiClient)
  │     │     └── POST /api/v1/chat/messages (inputMode: 'voice')
  │     └── IVoiceTtsService
  │           ├── DeviceTtsService (flutter_tts: OS / Web speechSynthesis)
  │           └── Fallback/SilentTtsService (tests & headless mode)
  │
  └── Backend API Gateway (services/api_gateway)
        ├── /api/v1/voice/capabilities (reports active voice mode & strict en/bn/hi)
        ├── ISTTProvider / ITTSProvider interfaces (MockVoiceProvider default)
        └── messages.inputMode ('text' | 'voice') in Phase 3 MongoDB schema
```

### 2.1 Flutter Interfaces (`apps/client_flutter/lib/features/voice/services/`)
- **`IVoiceSttService`:**
  - `Future<bool> initialize()`
  - `Future<bool> hasPermission()` / `Future<bool> requestPermission()`
  - `Future<List<String>> availableLocales()`
  - `Future<void> startListening({required SupportedLanguage language, required void Function(String text, bool isFinal) onResult, required void Function(String error) onError})`
  - `Future<void> stopListening()` / `Future<void> cancelListening()`
- **`IVoiceTtsService`:**
  - `Future<void> initialize()`
  - `Future<void> speak(String text, {required SupportedLanguage language})`
  - `Future<void> stop()` (instant **Interrupt / Barge-In** cancellation)
  - `void setCallbacks({VoidCallback? onStart, VoidCallback? onComplete, void Function(String)? onError})`

### 2.2 Backend Interfaces (`services/api_gateway/src/modules/voice/`)
- **`ISTTProvider` & `ITTSProvider`:** Clean async interfaces + `MockVoiceProvider` (`voice.factory.ts` driven by `VOICE_PROVIDER=device|mock`), ensuring future cloud STT/TTS providers plug into the backend without changing Flutter or Chat contracts.
- **Endpoint:** `GET /api/v1/voice/capabilities` (protected by `requireAuth`, returns supported locales `en-US`, `bn-BD`, `hi-IN`, active provider mode `'device_local'`, and strict 3-language contract).

---

## 3. Free / Local STT & TTS Options and Language Mapping

| Capability | Primary Free/Local Package | License / Cost | Language Mapping (`en`, `bn`, `hi` Only) |
| :--- | :--- | :--- | :--- |
| **STT** | `speech_to_text` (Flutter) | BSD / Free, no API key | `en` $\rightarrow$ `en_US`<br>`bn` $\rightarrow$ `bn_BD` (fallback `bn_IN`)<br>`hi` $\rightarrow$ `hi_IN` |
| **TTS** | `flutter_tts` (Flutter) | MIT / Free, no API key | `en` $\rightarrow$ `en-US`<br>`bn` $\rightarrow$ `bn-BD` (fallback `bn-IN`)<br>`hi` $\rightarrow$ `hi-IN` |

*Bangla & Hindi Quality Note:* On-device OS speech packs vary by device. If `bn-BD` is unavailable on a specific host, the service falls back gracefully to `bn-IN` (if installed) or displays a clear notice offering text input in the active conversation.

---

## 4. Platform Compatibility & Known Limitations

| Platform | STT (`speech_to_text`) | TTS (`flutter_tts`) | Permissions & Notes |
| :--- | :--- | :--- | :--- |
| **Android** | Supported (Google Speech Services) | Supported (Android TTS) | `RECORD_AUDIO` in `AndroidManifest.xml` + runtime prompt. |
| **iOS** | Supported (Apple `SFSpeechRecognizer`) | Supported (`AVSpeechSynthesizer`) | `NSMicrophoneUsageDescription` & `NSSpeechRecognitionUsageDescription` in `Info.plist`. |
| **macOS** | Supported (macOS Speech / Dictation) | Supported (`AVSpeechSynthesizer`) | Hardened Runtime mic entitlement + `Info.plist` usage descriptions. |
| **Windows** | Limited / OS-pack dependent | Supported (Windows SAPI) | Windows Microphone privacy toggle; requires testing on Windows host. |
| **Web** | **Chrome / Edge only** (`webkitSpeechRecognition`) | Supported (`window.speechSynthesis`) | Requires HTTPS (or `localhost`); **Firefox & Safari** lack full Web Speech STT and fall back gracefully to text input. |

---

## 5. Conversation Flow, Controls & Chat Engine Integration

1. **Voice State Machine (`VoiceSessionController`):**
   - `idle` $\xrightarrow{\text{Start / Tap Orb}}$ checks permission $\rightarrow$ `listening` (displays live partial transcript + active mic indicator).
   - Final transcript (or manual Stop) $\rightarrow$ `thinking` $\rightarrow$ sends text via `ActiveChatNotifier.sendMessage(transcript, inputMode: 'voice')` to `POST /api/v1/chat/messages`.
   - AI reply received $\rightarrow$ `speaking` (`IVoiceTtsService.speak(reply, language)`).
   - On TTS completion: if `continuousMode == true && !isMuted`, transitions back to `listening` after a brief 400ms cooldown; otherwise returns to `idle`.
2. **User Controls:**
   - **Start / Stop:** Explicit mic activation/deactivation.
   - **Mute:** Silences mic input and pauses continuous auto-listen without ending the conversation.
   - **Interrupt (Barge-In):** Immediately calls `tts.stop()` during `speaking` and transitions to `listening` (or `idle`).
3. **Unified History:** Voice turns are saved in MongoDB `conversations` and `messages` (adding optional `inputMode: 'text' | 'voice'` validated by Zod in `SendMessageSchema`), so all voice exchanges appear in `HistoryScreen` and `ChatScreen`.

---

## 6. Security, Privacy & Offline Fallback

1. **Explicit Consent & Zero Silent Recording:** Microphone capture starts **only** on explicit user tap (`Start`); `VoiceScreen` displays a high-visibility active-mic indicator whenever `listening` is active and releases the mic immediately on `Stop`, `Mute`, or screen disposal.
2. **Zero Raw Audio Transmission:** In Phase 4, STT runs locally on-device/browser; only the resulting UTF-8 transcript is sent over authenticated HTTPS to `/api/v1/chat/messages`.
3. **Strict Language & Input Guardrails:** Transcripts pass the same Phase 3 Zod bounds (1–4000 chars), per-user rate limiting, and `en`/`bn`/`hi` enforcement.
4. **Error Handling & Offline Fallback:** Permission denied, missing OS language pack, unsupported browser STT, or network errors display localized (`en`/`bn`/`hi`) inline recovery actions (open text composer / retry) without crashing.

---

## 7. Implementation Stages (6 Stages)

1. **Stage 1 — Voice Architecture & Interfaces:** Backend `ISTTProvider`/`ITTSProvider` + `MockVoiceProvider` + `/api/v1/voice/capabilities`; Flutter `IVoiceSttService` & `IVoiceTtsService` interfaces.
2. **Stage 2 — STT Implementation:** `speech_to_text` adapter, permission handling, `en`/`bn-BD`/`hi-IN` locale selection, and unsupported/offline fallback.
3. **Stage 3 — TTS Implementation:** `flutter_tts` adapter, language voice selection, and immediate `stop()` interrupt support.
4. **Stage 4 — Flutter Voice UI:** Upgrade `VoiceScreen` with live `VoiceOrb` binding, Start/Stop/Mute/Interrupt/Continuous controls, live transcript, active-mic privacy pill, and `en`/`bn`/`hi` ARB strings.
5. **Stage 5 — Chat Engine Integration:** Add optional `inputMode: 'voice' | 'text'` to Phase 3 `SendMessageSchema` / `messages` repo and connect `VoiceSessionController` to `ActiveChatNotifier` for unified voice history.
6. **Stage 6 — Testing & Security Verification:** Backend `voice.test.ts` + Flutter unit/widget tests (mocked STT/TTS, interrupt/barge-in, continuous loop, permission denial, `en`/`bn`/`hi` localization, `flutter analyze`, `flutter test`, `flutter build web --release`).
