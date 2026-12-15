# ADBAN AI — Phase 5: Personal Memory System (Stage 0 Plan)

**Project:** ADBAN AI (*Arnob Datta · Bangladesh* — *"Your Personal Intelligence"*)
**Baseline Commit:** `d5659f9` (`main`)
**Scope:** Phase 5 — Privacy-First Personal Memory System (Extraction, Storage, Retrieval, Context Injection, Management UI, and Privacy Controls)
**Cost Policy:** Zero paid APIs, zero external vector databases, and zero API keys required. Uses local-first deterministic extraction + MongoDB text/keyword/recency/importance scoring by default, while keeping LLM/embedding adapters pluggable for future phases.

---

## 1. Existing Architecture & Integration Points (Phases 1–4)

Phase 5 builds directly on existing, verified infrastructure without breaking Phases 1–4:

- **API Gateway (`services/api_gateway`):**
  - `src/modules/v1.router.ts` already reserves `{ path: '/memories', name: 'memories', phase: 5 }` (`501 PHASE_NOT_ENABLED`).
  - `createRequireAuth(tokenService)` and `createRateLimiter(...)` protect authenticated user routes.
  - `ChatService.sendMessage(...)` (`src/modules/chat/chat.service.ts`) fetches user preferences and recent conversation messages, builds `AIGenerateRequest`, calls `IAIProvider.generateReply(...)`, and persists messages.
  - `MongoAtlasAdapter` (`src/db/mongoClient.ts`) manages collections and indexes in `ensureIndexes(db)`.
- **Flutter Client (`apps/client_flutter`):**
  - `MemoryScreen` (`lib/features/memory/memory_screen.dart`) currently renders a sample-data UI (`SampleMemoryItem`, `MemoryCategory`: `profile | preference | routine | project`, search, category filter, consent banner, edit dialog, pin/delete).
  - `AuthApiClient` + `ChatApiClient` handle JWT Bearer auth, automatic `401` refresh-token rotation, and Web CSRF headers.
  - Localization strictly supports `en`, `bn`, and `hi` via `AppLocalizations` (`app_en.arb`, `app_bn.arb`, `app_hi.arb`).

---

## 2. Architecture Overview

```text
User Message (Chat / Voice)
  │
  ▼
ChatService.sendMessage()
  ├── 1. Load User Memory Settings (memoryEnabled, autoExtract, retentionDays, ...)
  ├── 2. MemoryRetriever.retrieveRelevant(userId, query, language)
  │       ├── Filter: userId == req.user.id, status == 'active', not expired
  │       └── Rank: pinned boost + keyword/token overlap (en/bn/Banglish/hi) + recency + confidence
  ├── 3. Inject Top-K Approved Memories into AIGenerateRequest (system context)
  ├── 4. IAIProvider.generateReply(...)
  └── 5. MemoryExtractor.analyzeTurn(userMessage, language, existingMemories)
          ├── Secret/Credential Redaction Guard (NEVER extract passwords, tokens, keys, OTPs)
          ├── Sensitive-PII Classifier (financial, health, ID, address -> pending_consent)
          ├── Duplicate & Conflict Check (upsert/supersede vs new candidate)
          └── Save 'active' (non-sensitive if autoExtract ON) OR 'pending_consent' (ask user)

Flutter Client
  ├── MemoryScreen -> Riverpod MemoryNotifier -> MemoryApiClient (/api/v1/memories)
  │     ├── Pending Consent Review Queue (Approve / Dismiss)
  │     ├── Search, Category Filter, Pin/Unpin, Edit Content, Soft/Hard Delete
  │     └── Memory Privacy Settings (Enable/Pause, Auto-Extract, Retention Days, Clear All)
  └── ChatScreen / VoiceScreen -> Context-aware AI replies + optional "Memory saved / Review" notice
```

### Provider-Independent Extraction & Retrieval Design
- **`IMemoryExtractor` interface:**
  - `RuleBasedMemoryExtractor` (Phase 5 default, free, offline-capable): deterministic multilingual pattern + entity/preference rules for English, Bangla, Banglish, and Hindi, plus strict secret/PII scrubbing.
  - Future pluggable `LLMExtractorAdapter` (optional when external AI provider is enabled later).
- **`IMemoryRetriever` interface:**
  - `MongoMemoryRetriever` (Phase 5 default, free): MongoDB filtered query + in-process hybrid scoring (pinned weight, multilingual normalized token/BM25-style overlap, confidence, recency decay). No paid Atlas Vector Search cluster required.

---

## 3. Proposed MongoDB Collections & Indexes

### 3.1 `memories` Collection
```ts
interface MemoryDocument {
  _id: ObjectId;
  userId: ObjectId;                  // Strict owner isolation
  category: 'profile' | 'preference' | 'routine' | 'project' | 'fact';
  content: string;                   // Concise, editable memory statement (max 500 chars)
  normalizedKey: string;             // Canonical key for duplicate/conflict detection (e.g., "pref:theme", "profile:city")
  keywords: string[];                // Normalized multilingual tokens for retrieval
  language: 'en' | 'bn' | 'hi';
  sourceType: 'chat' | 'voice' | 'manual';
  sourceConversationId?: ObjectId;
  sourceMessageId?: ObjectId;
  confidence: number;                // 0.0 - 1.0
  status: 'active' | 'pending_consent' | 'superseded' | 'deleted';
  isPinned: boolean;
  isSensitive: boolean;              // Flagged PII/sensitive -> requires explicit approval
  supersededById?: ObjectId;         // Points to newer conflicting memory if replaced
  lastAccessedAt?: Date;
  accessCount: number;
  expiresAt?: Date | null;           // Optional TTL / retention expiration
  deletedAt?: Date | null;
  createdAt: Date;
  updatedAt: Date;
}
```

**Indexes on `memories`:**
1. `{ userId: 1, status: 1, isPinned: -1, updatedAt: -1 }` (`idx_memories_user_active`) — Primary listing & active retrieval.
2. `{ userId: 1, category: 1, status: 1 }` (`idx_memories_user_category`) — Category filtering.
3. `{ userId: 1, normalizedKey: 1, status: 1 }` (`idx_memories_user_normkey`) — Duplicate & conflict resolution.
4. `{ expiresAt: 1 }` (`idx_memories_expiresAt_ttl`, `{ expireAfterSeconds: 0, partialFilterExpression: { expiresAt: { $type: 'date' } } }`) — Automatic retention expiration when `expiresAt` is set.
5. `{ userId: 1, content: 'text', keywords: 'text' }` (`idx_memories_text_search`, with `default_language: 'none'` so Bangla/Hindi/Banglish tokens are not mangled by English stemmers).

### 3.2 `memory_settings` Collection (or `users.memorySettings` subdocument)
Storing in a dedicated `memory_settings` collection (keyed by unique `userId`) avoids bloating auth `users` queries and keeps defaults clean for legacy users:
```ts
interface MemorySettingsDocument {
  _id: ObjectId;
  userId: ObjectId;                  // Unique index
  memoryEnabled: boolean;            // Default: true (master switch for retrieval & storage)
  autoExtractEnabled: boolean;       // Default: true (non-sensitive facts/preferences)
  askBeforeSavingSensitive: boolean; // Default: true (locked safe default)
  retentionDays: number | null;      // null = keep until deleted; e.g. 30 | 90 | 365
  updatedAt: Date;
}
```
**Index:** `{ userId: 1 }` (`unique: true`, `idx_memory_settings_user_unique`).

---

## 4. Backend API Endpoint Specifications (`/api/v1/memories`)

All endpoints require `createRequireAuth(tokenService)`, validate inputs with Zod, enforce `userId = req.user!.id`, and apply per-user rate limiting.

| Method | Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/memories` | List/search user memories | `?status=active\|pending_consent&category=...&q=...&limit=30&cursor=...` | `{ memories, counts: { active, pending }, nextCursor }` |
| `POST` | `/api/v1/memories` | Create manual memory | `{ category, content, language?, isPinned? }` | `201 { memory }` |
| `PATCH` | `/api/v1/memories/:id` | Edit content, category, pin, or approve/dismiss pending | `{ content?, category?, isPinned?, action?: 'approve' \| 'dismiss' }` | `200 { memory }` |
| `DELETE` | `/api/v1/memories/:id` | Permanently delete (or scrub & mark deleted) a memory | — | `200 { deleted: true }` |
| `DELETE` | `/api/v1/memories` | Clear all memories for authenticated user | `?scope=all\|pending` | `200 { deletedCount }` |
| `GET` | `/api/v1/memories/settings` | Get user's memory privacy settings | — | `200 { settings }` |
| `PATCH` | `/api/v1/memories/settings` | Update memory privacy/retention settings | `{ memoryEnabled?, autoExtractEnabled?, askBeforeSavingSensitive?, retentionDays? }` | `200 { settings }` |

**Chat Integration Addition (`POST /api/v1/chat/messages`):**
- Existing request schema remains backward-compatible.
- Response `data` optionally includes `memoryEvents?: { savedCount: number; pendingConsentCount: number }` so the client can notify the user transparently without exposing sensitive payloads in logs.

---

## 5. Memory Extraction, Conflict & Retrieval Workflow

1. **Secret & Credential Exclusion (Hard Block):**
   - Regex & heuristic pre-filter rejects/scrubs strings matching passwords, JWTs, API keys (`sk-`, `ghp_`, `Bearer `), OTPs, PINs, or private keys *before* any storage or pending queue.
2. **Sensitive Personal Info Detection (`pending_consent`):**
   - Banking/card numbers, national IDs/NID/passports, medical/health details, exact home addresses, or explicit `"remember my secret..."` patterns are never auto-activated. They are either refused (credentials) or placed in `pending_consent` with `isSensitive: true` for explicit user approval in `MemoryScreen`.
3. **Duplicate & Conflict Handling:**
   - Each extracted candidate computes a `normalizedKey` (e.g., `profile:name`, `pref:coffee`, `routine:sleep`).
   - **Exact/near-duplicate:** updates `updatedAt`, refreshes `confidence`, and avoids creating duplicate cards.
   - **Conflicting value for same `normalizedKey`** (e.g., user moves from Dhaka to Chittagong): inserts the new memory as `active` (or `pending_consent` if sensitive) and marks the older memory `status: 'superseded'` with `supersededById` so AI context never receives contradictory facts.
4. **Retrieval & Context Injection:**
   - Only `status: 'active'` memories with `userId == req.user.id` and `(expiresAt == null || expiresAt > now)` are eligible.
   - Deleted (`deleted`) and `pending_consent` memories are **strictly excluded** from AI prompts.
   - Top-K (e.g. max `8` memories, capped by token/character budget `<= 1200` chars) are formatted as a structured read-only `[Personal Memory Context]` system block in `AIGenerateRequest.messages`.
   - `MockAIProvider` acknowledges relevant injected memories naturally in `en`, `bn`, or `hi` without fabricating unstored facts.
5. **Hard Deletion Guarantee:**
   - `DELETE /api/v1/memories/:id` and `DELETE /api/v1/memories` perform hard deletion (`deleteOne` / `deleteMany` scoped by `{ _id, userId }`) so deleted memories cannot linger or leak into future context.

---

## 6. Flutter Screen & State-Management Plan

- **API Client (`lib/core/network/memory_api_client.dart`):**
  - Uses `AuthApiClient.sendAuthorized(...)` for automatic Bearer injection, `401` refresh retry, and Web CSRF handling.
  - Defines typed models: `MemoryItem`, `MemorySettings`, `MemoryListResponse`.
- **Riverpod State (`lib/features/memory/memory_provider.dart`):**
  - `MemoryNotifier` manages `activeMemories`, `pendingMemories`, `settings`, `searchQuery`, `categoryFilter`, `isLoading`, `errorMessage`.
  - Watches `authProvider` (clears state on logout / user switch; supports `localPreview` in `kDebugMode` only).
- **UI Upgrade (`lib/features/memory/memory_screen.dart`):**
  - Replaces static `AdbanSampleData.initialMemories` with live `memoryProvider` state.
  - Preserves existing ADBAN AI design system:
    - Pending Consent review cards (Approve / Dismiss) with amber privacy indicator.
    - Search bar + category chips (`All`, `Profile`, `Preference`, `Routine`, `Project`, `Fact`).
    - Memory cards showing content, category, source badge (`Chat` / `Voice` / `Manual`), confidence indicator, Pin/Unpin, Edit dialog, and Delete confirmation.
    - Memory Privacy Controls drawer/dialog (Master toggle, Auto-extract toggle, Retention selector, Clear All with confirmation).
  - Strict `en` / `bn` / `hi` localization via `app_en.arb`, `app_bn.arb`, `app_hi.arb`.

---

## 7. Privacy & Security Threat Analysis

| Threat | Mitigation |
| :--- | :--- |
| **Cross-user memory leakage (IDOR)** | Every DB query and mutation filters by `{ _id, userId: req.user.id }`. No admin/cross-tenant memory endpoint exists. |
| **Credential/secret persistence** | Pre-extraction secret filter blocks passwords, JWTs, API keys, OTPs, and private keys before DB write. |
| **Silent PII harvesting** | Sensitive categories default to `pending_consent` (`askBeforeSavingSensitive: true`) and never enter AI context until approved. |
| **Deleted memory resurrection** | `DELETE` performs hard deletion (`deleteOne`/`deleteMany`) and retrieval queries enforce `status: 'active'`. |
| **Prompt injection via stored memory** | Memories are injected inside a clearly delimited read-only `[Personal Memory Context]` system block, capped in length, and `MockAIProvider`/future providers treat them as user data, never executable instructions or tool commands. |
| **Sensitive log exposure** | Structured logger never logs memory `content` or PII payloads; only counts/IDs/error codes. |
| **Rate-limit / storage abuse** | Per-user rate limits on `/api/v1/memories`, max `500` chars per memory, and max active memory cap per user (e.g., `500`). |

---

## 8. Platform & Localization Considerations

- **English (`en`), Bangla (`bn`), Hindi (`hi`) only:**
  - `RuleBasedMemoryExtractor` must support Unicode Bengali (`\u0980-\u09FF`), Devanagari (`\u0900-\u097F`), and Romanized Banglish (`amar basha...`, `ami ... pochondo kori`, `my name is...`, `mera naam...`).
  - MongoDB text index uses `default_language: 'none'` plus normalized keyword array so Bangla and Hindi tokens are indexed accurately.
  - All new UI labels, consent prompts, and empty/error states added to `app_en.arb`, `app_bn.arb`, and `app_hi.arb`.
- **Cross-platform:**
  - Backend-stored memories sync automatically across Windows, macOS, Android, iOS, and Web via authenticated REST APIs.
  - Offline/debug preview remains strictly gated behind `kDebugMode`.

---

## 9. Staged Implementation Roadmap

### Stage 1 — MongoDB Memory Storage & Settings Repositories
- **Scope:** `memories` and `memory_settings` schemas, indexes in `MongoAtlasAdapter`, `MemoryRepository` (CRUD, ownership checks, hard delete, clear all, text/keyword search), `MemorySettingsRepository`.
- **Files:** `services/api_gateway/src/db/mongoClient.ts`, `src/db/repositories/memory.repository.ts`, `src/db/repositories/memorySettings.repository.ts`, `tests/memory.db.test.ts`.
- **Dependencies:** Existing MongoDB adapter & `mongodb-memory-server` test harness.
- **Security:** Strict `userId` scoping on every query; hard delete verification; TTL index for `expiresAt`.
- **Acceptance Criteria:** DB tests verify CRUD, user isolation, hard deletion, superseding, and TTL/expiration filtering.

### Stage 2 — Memory Extraction, Secret Redaction & Retrieval Engine
- **Scope:** `IMemoryExtractor`, `IMemoryRetriever`, `RuleBasedMemoryExtractor` (en/bn/Banglish/hi), secret/credential blocker, sensitive PII classifier, duplicate/conflict resolver, relevance scorer.
- **Files:** `services/api_gateway/src/modules/memory/memory.extractor.ts`, `memory.retriever.ts`, `memory.privacy.ts`, `tests/memory.engine.test.ts`.
- **Dependencies:** Stage 1 repositories.
- **Security:** Unit tests proving passwords/tokens/API keys are never saved, sensitive PII goes to `pending_consent`, and deleted/pending memories are never retrieved.
- **Acceptance Criteria:** Unit tests pass for English, Bangla, Banglish, Hindi extraction, conflict superseding, and relevance ranking.

### Stage 3 — Memory REST APIs (`/api/v1/memories`) & Service Layer
- **Scope:** `MemoryService`, `MemorySchema` (Zod), `createMemoryRouter`, mount in `v1.router.ts` (replacing Phase 5 `501` placeholder).
- **Files:** `services/api_gateway/src/modules/memory/memory.schema.ts`, `memory.service.ts`, `memory.router.ts`, `src/modules/v1.router.ts`, `tests/memory.api.test.ts`, `tests/api.test.ts`.
- **Dependencies:** Stages 1–2, `requireAuth`, `rateLimit`.
- **Security:** Auth required on all routes, Zod validation, ownership `404` on cross-user access, per-user rate limiting.
- **Acceptance Criteria:** Supertest suite passes for all CRUD, consent approve/dismiss, settings update, clear-all, and cross-user isolation tests.

### Stage 4 — Chat & Voice Context Integration
- **Scope:** Connect `ChatService.sendMessage` to `MemoryRetriever` (inject top-K active memories into `AIGenerateRequest`) and `MemoryExtractor` (post-turn extraction respecting `memoryEnabled` & `autoExtractEnabled`), update `MockAIProvider` to use injected memories naturally, return `memoryEvents` metadata.
- **Files:** `services/api_gateway/src/modules/chat/chat.service.ts`, `src/modules/ai/ai.provider.ts`, `src/modules/ai/mock.ai.provider.ts`, `tests/chat.test.ts`.
- **Dependencies:** Stages 1–3.
- **Security:** `memoryEnabled == false` skips both retrieval and extraction; deleted/pending memories never enter AI prompt; failed AI calls do not persist bogus memories.
- **Acceptance Criteria:** Integration tests verify cross-conversation memory recall in chat/voice turns and zero recall after memory deletion.

### Stage 5 — Flutter Memory API Client, Riverpod State & Live UI
- **Scope:** `MemoryApiClient`, `MemoryNotifier` (`memory_provider.dart`), upgrade `MemoryScreen` from sample data to live API integration, add privacy settings UI, surface subtle memory notice in chat/voice if desired, and add `en`/`bn`/`hi` ARB strings.
- **Files:** `apps/client_flutter/lib/core/network/memory_api_client.dart`, `lib/features/memory/memory_provider.dart`, `lib/features/memory/memory_screen.dart`, `lib/core/l10n/app_*.arb` + generated l10n, `test/unit/memory_api_and_provider_test.dart`, `test/widget/memory_screen_test.dart`.
- **Dependencies:** Stages 1–4.
- **Security:** `localPreview` gated by `kDebugMode`; `401` refresh retry via `AuthApiClient`; explicit user confirmation for Clear All.
- **Acceptance Criteria:** `flutter analyze`, `flutter test` (unit + widget), and `flutter build web --release` pass.

### Stage 6 — Phase 5 Final Security Audit & Verification
- **Scope:** End-to-end verification of backend + Flutter suites, IDOR/secret/deletion/prompt-injection audit, `.gitignore`/secret check, and release-mode preview guard check.
- **Acceptance Criteria:** Zero failing tests, zero lint/typecheck errors, clean security audit before commit.

---

## 10. Risks & Mitigations

1. **False positives in rule-based extraction:** Keep extraction conservative, assign confidence scores, and let users edit/delete or disable `autoExtractEnabled` at any time.
2. **Bangla / Banglish / Hindi tokenization:** Avoid English-only stemming; normalize Unicode + diacritics and index with `default_language: 'none'` + keyword tokens.
3. **Context window bloat:** Cap injected memories (`<= 8` items, `<= 1200` chars) prioritized by pin status, relevance, and recency.
4. **No paid LLM extractor in Phase 5:** Abstract extraction behind `IMemoryExtractor` so a future paid/local LLM extractor can drop in without changing APIs or UI.
