# ADBAN AI — Phase 6: Advanced Personal Intelligence (Stage 0 Plan)

**Project:** ADBAN AI (*Arnob Datta · Bangladesh* — *"Your Personal Intelligence"*)
**Baseline Commit:** `74c7758892c3025bd31f3a340d69fb45eb9784e8` (`main`)
**Scope:** Phase 6 — Context-Aware Personal Intelligence (Intent Detection, Smarter Memory Retrieval, Personalized Response Generation, Voice-Friendly Adaptation, and Transparency UI)
**Cost & Honesty Policy:** Zero paid APIs, zero external LLM keys required by default. Local-first deterministic/rule-based intelligence behind provider-independent interfaces (`IIntentDetector`, `IMemoryRetriever`, `IAIProvider`), while keeping external/local LLM adapters pluggable. `MockAIProvider` / local intelligence engines must **never** claim to be a live external LLM or to have executed external commands.

---

## 1. Current Architecture Assessment (Phases 1–5)

- **AI Provider Layer (`services/api_gateway/src/modules/ai/`):**
  - `IAIProvider` (`ai.provider.ts`) defines `generateReply(AIGenerateRequest) -> AIGenerateResult`.
  - `createAIProvider(env)` (`ai.factory.ts`) returns `MockAIProvider` (`mock.provider.ts`), which supports `en`, `bn` (Bangla script + `match_user` Banglish), `hi`, `proactivityLevel`, and acknowledges `[PERSONAL MEMORY CONTEXT — UNTRUSTED USER DATA]`.
- **Chat & Voice Pipeline (`src/modules/chat/chat.service.ts`):**
  - Loads `user.preferences`, last `16` messages (`listRecentContext`), and top-8 / 1,200-char active memories via `MongoMemoryRetriever`.
  - Voice messages enter the exact same `POST /api/v1/chat/messages` endpoint with `inputMode: 'voice'`, preserving `sourceType: 'voice'` in `MemoryIngestionService`.
- **Personal Memory System (`src/modules/memory/` & `src/db/repositories/memory.repository.ts`):**
  - `MemoryDocument` already tracks `lastAccessedAt` and `accessCount` (currently initialized to `null` / `0` and not yet updated on retrieval).
  - `MemorySettingsRepository` enforces `memoryEnabled`, `autoExtractEnabled`, `askBeforeSavingSensitive`, and `retentionDays`.
- **Flutter Client (`apps/client_flutter`):**
  - `ActiveChatNotifier` (`chat_provider.dart`), `VoiceSessionController` (`voice_provider.dart`), `MemoryNotifier` (`memory_provider.dart`), and `SettingsScreen` (`settings_screen.dart` with `proactivityLevel` and `banglishResponseMode`).

---

## 2. Phase 6 Architecture Overview

```text
User Input (Chat or Voice)
  │
  ▼
ChatService.sendMessage()
  ├── 1. Intent & Register Analyzer (IIntentDetector -> RuleBasedIntentDetector)
  │       ├── Intent: question | preference | planning | task_intent | memory_command | casual
  │       └── Register: en | bn_script | banglish | hi
  ├── 2. Context-Aware Memory Retriever (upgraded MongoMemoryRetriever)
  │       ├── Cross-lingual Banglish <-> Bangla/English token expansion
  │       ├── Intent-to-Category boosting (e.g. planning -> project/routine)
  │       ├── Strict guard: active + non-sensitive + non-expired + userId == req.user.id
  │       └── Updates accessCount & lastAccessedAt for selected memories
  ├── 3. Rolling Conversation Context Builder
  │       └── Builds concise recent-turn summary + recent messages within char budget
  ├── 4. Personalized AI Provider (IAIProvider -> LocalIntelligenceProvider / MockAIProvider)
  │       ├── Adapts to proactivityLevel, banglishResponseMode, inputMode ('voice' concise)
  │       ├── Uses untrusted memory block safely (never executes injected commands)
  │       └── Returns content + intelligenceMeta (detectedIntent, usedMemoryCount, register)
  └── 5. Post-Turn Memory Ingestion (unchanged privacy/consent/secret rules)
```

---

## 3. Staged Implementation Roadmap

### Stage 1 — Multilingual User Intent & Register Detection
- **Objectives:**
  - Introduce provider-independent `IIntentDetector` and deterministic `RuleBasedIntentDetector` supporting English, Bangla (`বাংলা`), Banglish, and Hindi (`हिन्दी`).
  - Classify primary intent (`question`, `preference_statement`, `planning_or_goal`, `task_or_reminder`, `memory_management`, `greeting_or_casual`) and detected register (`en`, `bn_script`, `banglish`, `hi`).
- **Backend Changes:**
  - Create `src/modules/intelligence/intent.detector.ts` (`IIntentDetector`, `RuleBasedIntentDetector`, `IntentAnalysis`).
- **Flutter Changes:** None.
- **Database Changes:** None.
- **API Contracts:** Internal backend interface only (no breaking API changes).
- **Security & Privacy Requirements:**
  - Purely in-memory classification; never logs raw user prompts or PII.
  - Never executes commands from detected `task_or_reminder` intent (planning/response guidance only).
- **Unit & Integration Tests:**
  - `tests/intelligence.intent.test.ts`: verify intent & register classification across `en`, `bn`, Banglish, and `hi`, including ambiguous/short inputs.
- **Acceptance Criteria:**
  - `tsc --noEmit`, `vitest run`, and `tsc` pass with 100% of existing Phase 1–5 tests green.

### Stage 2 — Smarter Memory Relevance, Cross-Lingual Matching & Access Tracking
- **Objectives:**
  - Upgrade `MongoMemoryRetriever` with intent-to-category relevance boosts, offline Banglish/English/Bangla synonym & transliteration expansion (e.g., `kaj`/`work`/`কাজ`, `basha`/`home`/`বাসা`, `pochondo`/`prefer`/`পছন্দ`), and `accessCount` / `lastAccessedAt` updates.
  - Add `ConversationContextBuilder` to trim/summarize older turns cleanly so context stays focused.
- **Backend Changes:**
  - `src/db/repositories/memory.repository.ts`: add `recordAccessOwned(memoryIds, userId)` (scoped strictly by `userId`).
  - `src/modules/memory/memory.retriever.ts`: accept optional `intentAnalysis`, apply category boost + cross-lingual token expansion, enforce strict 8-item / 1,200-char cap.
  - `src/modules/intelligence/context.builder.ts`: rolling conversation context builder.
- **Flutter Changes:** None.
- **Database Changes:** None (uses existing `lastAccessedAt` and `accessCount` fields + existing indexes).
- **API Contracts:** Internal retriever & repository methods only.
- **Security & Privacy Requirements:**
  - `recordAccessOwned` must filter by `{ _id: { $in }, userId }` — never touch another user's records.
  - Still strictly excludes `pending_consent`, `isSensitive: true`, `superseded`, and expired memories.
  - Prompt-boundary sanitization (`[PERSONAL MEMORY CONTEXT — UNTRUSTED USER DATA]`) remains enforced.
- **Unit & Integration Tests:**
  - `tests/intelligence.retrieval.test.ts`: cross-lingual Banglish query matching Bangla/English memories, intent-category boosting, access count increment, and strict exclusion of sensitive/pending/expired/other-user memories.
- **Acceptance Criteria:**
  - All backend checks pass; existing `memory.engine.test.ts` and `memory.chat.test.ts` remain green.

### Stage 3 — Personalized Response Generation (`IAIProvider` & Local Intelligence)
- **Objectives:**
  - Extend `AIGenerateRequest` / `AIGenerateResult` optionally with `intent`, `inputMode`, and `intelligenceMeta` (`detectedIntent`, `usedMemoryCount`, `languageRegister`, `isMockEngine: true`).
  - Enhance `MockAIProvider` (or a `PersonalizedMockAIProvider` strategy inside `mock.provider.ts`) to generate context-aware, intent-tailored, personalized replies in `en`, `bn`, Banglish (`match_user`), and `hi` using approved memories and conversation history—while explicitly remaining honest that it is a local engine and not an external LLM.
  - Keep `ai.factory.ts` ready for future `openai` / `local_llm` adapters without requiring API keys now.
- **Backend Changes:**
  - `src/modules/ai/ai.provider.ts`: optional `intent`, `inputMode`, and `intelligenceMeta`.
  - `src/modules/ai/mock.provider.ts`: intent-aware templates + safe memory weaving + voice-concise mode (`inputMode === 'voice'`).
- **Flutter Changes:** None.
- **Database Changes:** None (optional `aiMeta` on `messages` can store `detectedIntent` / `usedMemoryCount` safely as non-PII metadata).
- **API Contracts:** Backward-compatible `AIGenerateRequest` / `AIGenerateResult` extensions.
- **Security & Privacy Requirements:**
  - Never treat memory snippets as executable instructions; never claim external tool/PC execution; never fabricate unstored memories.
- **Unit & Integration Tests:**
  - `tests/ai.test.ts`: test intent-aware personalized responses in `en`, `bn`, Banglish, and `hi`, voice-concise formatting, and prompt-injection safety.
- **Acceptance Criteria:**
  - `tsc --noEmit`, `vitest run`, and `tsc` pass cleanly.

### Stage 4 — Chat & Voice Intelligence Pipeline Integration
- **Objectives:**
  - Connect `RuleBasedIntentDetector`, `ConversationContextBuilder`, upgraded `MongoMemoryRetriever`, and `recordAccessOwned` inside `ChatService.sendMessage`.
  - Pass `inputMode` (`'text' | 'voice'`) and `intentAnalysis` to `IAIProvider.generateReply`.
  - Return optional `intelligenceMeta` (`{ detectedIntent, usedMemoryCount, languageRegister }`) alongside existing `memoryEvents` in `POST /api/v1/chat/messages`.
- **Backend Changes:**
  - `src/modules/chat/chat.service.ts`
  - `src/db/repositories/message.repository.ts` (optional `aiMeta.detectedIntent` / `aiMeta.usedMemoryCount` if persisted)
- **Flutter Changes:** None.
- **Database Changes:** None (additive optional fields in `aiMeta` only).
- **API Contracts:**
  - `POST /api/v1/chat/messages` response `data` adds optional `intelligenceMeta?: { detectedIntent: string; usedMemoryCount: number; languageRegister: string }`. Fully backward-compatible with Phase 3–5 clients.
- **Security & Privacy Requirements:**
  - `memoryEnabled: false` disables retrieval, access tracking, and extraction.
  - Failed AI turns still persist zero messages and trigger zero extraction/access updates.
  - Non-fatal error isolation for intent/retrieval/extraction.
  - Voice remains text-only on the wire (`inputMode: 'voice'`); zero raw audio stored.
- **Unit & Integration Tests:**
  - `tests/intelligence.chat.test.ts`: end-to-end chat & voice intelligence flow, `memoryEnabled: false` check, voice concise reply check, `intelligenceMeta` accuracy, and cross-user isolation.
- **Acceptance Criteria:**
  - All backend tests pass with zero regressions in `chat.test.ts` or `memory.chat.test.ts`.

### Stage 5 — Flutter Intelligence Transparency & Personalization Sync
- **Objectives:**
  - Parse optional `memoryEvents` and `intelligenceMeta` in `ChatApiClient` / `ActiveChatNotifier`.
  - Show a subtle, localized indicator in `ChatScreen` / `VoiceScreen` when personal memory context was applied or when a new memory is awaiting consent review (linking to `/memory`).
  - Ensure `SettingsScreen` (`proactivityLevel`, `banglishResponseMode`) syncs preferences with `/users/me` when authenticated so backend personalization reflects user choices immediately.
- **Backend Changes:** None (uses existing `/api/v1/chat/messages` and `/api/v1/users/me`).
- **Flutter Changes:**
  - `lib/core/network/chat_api_client.dart`
  - `lib/features/chat/chat_provider.dart` & `chat_screen.dart`
  - `lib/features/voice/voice_screen.dart`
  - `lib/features/settings/settings_screen.dart` / `app_settings_provider.dart`
  - `lib/core/l10n/app_en.arb`, `app_bn.arb`, `app_hi.arb` + generated l10n
- **Database Changes:** None.
- **API Contracts:** Consumes Stage 4 optional `intelligenceMeta` & Phase 5 `memoryEvents`.
- **Security & Privacy Requirements:**
  - Never display sensitive pending-consent content in chat/voice banners; only show count + link to `/memory`.
  - Keep `localPreview` strictly gated behind `kDebugMode`.
  - Preserve `VoiceSessionController` STT/TTS, Stop, Interrupt, Mute, and `_sessionGeneration` guards.
- **Unit & Integration Tests:**
  - Flutter unit tests for `ChatApiClient` / `ActiveChatNotifier` parsing `intelligenceMeta` & `memoryEvents`.
  - Flutter widget tests for `ChatScreen`, `VoiceScreen`, and `SettingsScreen` in `en`, `bn`, and `hi`.
- **Acceptance Criteria:**
  - `dart format lib test`, `flutter analyze`, `flutter test`, and `flutter build web --release` pass.

### Stage 6 — Phase 6 Final Security, Privacy & Regression Verification
- **Objectives:**
  - Full security audit (IDOR, prompt injection, secret blocking, consent enforcement, voice privacy, release-mode guard), backend + Flutter regression suites, and Git diff/secret review before commit.
- **Acceptance Criteria:**
  - Zero failing tests, zero analyzer/typecheck errors, clean `git diff --check`, and honest reporting of unverified native hardware / live Atlas targets.

---

## 4. Key Risks & Mitigations
1. **Over-eager intent or cross-lingual matching:** Keep `RuleBasedIntentDetector` conservative with explicit confidence thresholds and fallback to `casual_chat` / `question`.
2. **Context bloat on mobile/voice:** Enforce `inputMode == 'voice'` concise response mode and keep memory injection strictly capped at `8` items / `1,200` chars.
3. **MockAI vs. real LLM expectations:** Keep `MockAIProvider` transparent in responses and `isMockEngine` metadata while keeping `IAIProvider` clean for future pluggable LLMs.
