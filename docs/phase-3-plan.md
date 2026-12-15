# ADBAN AI — Phase 3: AI Chat Engine Implementation Plan

**Project:** ADBAN AI (*Arnob Datta · Bangladesh* — *"Your Personal Intelligence"*)  
**Baseline Commit:** `130d36e` (`main`)  
**Scope:** Phase 3 — Conversational Intelligence Foundation (Provider-Independent AI + Authenticated Chat & Conversation Persistence)  
**Cost Policy:** Zero paid dependencies, zero OpenAI/cloud API keys required; uses a local `MockAIProvider` behind `IAIProvider` and `mongodb-memory-server` / local MongoDB.

---

## 1. Architecture Overview

Phase 3 replaces the Phase 1 `501 PHASE_NOT_ENABLED` stub for `/api/v1/chat` and introduces `/api/v1/conversations` while preserving all Phase 1 UI/UX and Phase 2 JWT + MongoDB authentication without modification.

```text
Flutter Client (apps/client_flutter)
  ├── ChatNotifier / ConversationsNotifier (Riverpod)
  ├── ChatApiClient (reuses JWT Bearer + 401 single-flight refresh + Web CSRF)
  └── ChatScreen & HistoryScreen (loading, send, retry, new, rename, delete)
          │
          ▼ HTTPS (Authorization: Bearer <accessToken>, X-ADBAN-Lang: en|bn|hi)
Express API Gateway (services/api_gateway)
  ├── requireAuth (Phase 2 JWT verification -> req.user.id)
  ├── createLanguageGuard (strict en | bn | hi)
  ├── per-user RateLimiter & Zod Validation
  ├── ChatService & ConversationService (strict userId ownership enforcement)
  ├── IAIProvider Adapter Layer
  │     ├── MockAIProvider (Phase 3 default: zero keys, en/bn/Banglish/hi aware)
  │     └── [Future Phase 3+/4: OpenAIProvider / GeminiProvider via env flag]
  └── MongoDB Repositories
        ├── ConversationRepository (conversations collection)
        └── MessageRepository (messages collection)
```

---

## 2. Provider-Independent AI Architecture

### 2.1 `IAIProvider` Interface (`services/api_gateway/src/modules/ai/ai.provider.ts`)

```ts
export interface AIMessageInput {
  role: 'system' | 'user' | 'assistant';
  content: string;
}

export interface AIGenerateRequest {
  userId: string;
  conversationId: string;
  language: SupportedLanguage; // 'en' | 'bn' | 'hi'
  messages: AIMessageInput[];
  personality: {
    proactivityLevel: 'off' | 'balanced' | 'proactive';
    banglishResponseMode: 'bangla_script' | 'match_user';
  };
  maxOutputTokens?: number;
}

export interface AIGenerateResult {
  content: string;
  provider: string;      // e.g. 'mock-local'
  model: string;         // e.g. 'adban-mock-v1'
  usage: {
    inputTokens: number;
    outputTokens: number;
  };
  finishReason: 'stop' | 'length';
}

export interface IAIProvider {
  readonly name: string;
  generateReply(request: AIGenerateRequest): Promise<AIGenerateResult>;
}
```

### 2.2 `MockAIProvider` (`services/api_gateway/src/modules/ai/mock.provider.ts`)
- **Zero external calls, zero API keys, zero cost.**
- **Hybrid Jarvis + Friendly Persona:** Analytical, structured, proactive when `proactivityLevel` allows, and **strictly truthful** (never claims to have executed files, desktop commands, or live web searches).
- **Multilingual & Banglish Awareness:**
  - Detects Romanized Bangla/Banglish keywords (e.g., `koro`, `ache`, `amar`, `ajke`, `kemon`) when `language === 'bn'` and responds in natural Bangladeshi Bangla (`bn-BD`) or matches style based on `banglishResponseMode`.
  - Generates natural, context-aware responses in English (`en`), Bangla (`bn`), and Hindi (`hi`) referencing the latest user prompt and recent conversation context.
  - Computes deterministic approximate token counts (`inputTokens`, `outputTokens`) for usage tracking readiness.
- **Provider Factory (`ai.factory.ts`):** Reads `AI_PROVIDER` from `EnvSchema` (default `'mock'`). Future providers (`openai`, etc.) plug into this factory without touching controllers, routes, or repositories.

---

## 3. MongoDB Schema & Indexes

Add collection initialization to `MongoAtlasAdapter.ensureIndexes(db)` in `services/api_gateway/src/db/mongoClient.ts`:

### 3.1 `conversations` Collection
- **Fields:**
  - `_id`: `ObjectId`
  - `userId`: `ObjectId` (owner; always derived from `req.user.id`)
  - `title`: `string` (1–120 chars; auto-generated from first user message if omitted)
  - `language`: `'en' | 'bn' | 'hi'`
  - `lastMessagePreview`: `string` (up to 160 chars)
  - `messageCount`: `number`
  - `isPinned`: `boolean` (default `false`)
  - `isDeleted`: `boolean` (default `false`)
  - `deletedAt`: `Date | null`
  - `lastMessageAt`: `Date`
  - `createdAt`: `Date`
  - `updatedAt`: `Date`
- **Indexes:**
  - `{ userId: 1, isDeleted: 1, lastMessageAt: -1 }` (`idx_conversations_user_recent`)
  - `{ userId: 1, isPinned: 1, lastMessageAt: -1 }` (`idx_conversations_user_pinned`)

### 3.2 `messages` Collection
- **Fields:**
  - `_id`: `ObjectId`
  - `conversationId`: `ObjectId`
  - `userId`: `ObjectId` (redundant owner key for defense-in-depth tenant isolation)
  - `sequence`: `number` (strictly monotonic `1, 2, 3...` per conversation for deterministic ordering even within the same millisecond)
  - `role`: `'user' | 'assistant'`
  - `content`: `string` (max 4,000 chars for user input)
  - `language`: `'en' | 'bn' | 'hi'`
  - `aiMeta`: `{ provider: string; model: string; inputTokens: number; outputTokens: number } | null`
  - `isDeleted`: `boolean` (default `false`)
  - `createdAt`: `Date`
- **Indexes:**
  - `{ conversationId: 1, sequence: 1 }` (unique, `idx_messages_conv_seq_unique`)
  - `{ userId: 1, createdAt: -1 }` (`idx_messages_user_created`)

---

## 4. REST API Contracts (`/api/v1`)

All endpoints below require `Authorization: Bearer <accessToken>` (`requireAuth`) and enforce `req.language` ∈ `{'en', 'bn', 'hi'}`.

| Method & Path | Purpose | Request Body / Query (Zod Validated) | Success Response (`2xx`) |
| :--- | :--- | :--- | :--- |
| `GET /api/v1/conversations` | List user's conversations | `?limit=20&cursor=<iso>&pinned=true&q=<search>` | `200`: `{ conversations: Conversation[], nextCursor }` |
| `POST /api/v1/conversations` | Create new conversation | `{ title?: string, language?: 'en'\|'bn'\|'hi' }` | `201`: `{ conversation }` |
| `GET /api/v1/conversations/:id` | Get conversation + ordered messages | `?limit=50` | `200`: `{ conversation, messages: Message[] }` |
| `PATCH /api/v1/conversations/:id` | Rename title or toggle pin | `{ title?: string, isPinned?: boolean }` | `200`: `{ conversation }` |
| `DELETE /api/v1/conversations/:id` | Soft-delete conversation & its messages | — | `200`: `{ deleted: true, id }` |
| `POST /api/v1/chat/messages` | Send user message & get AI reply | `{ conversationId?: string, content: string, language?: 'en'\|'bn'\|'hi' }` | `201`: `{ conversation, userMessage, assistantMessage }` |

*Notes:*
- If `conversationId` is omitted on `POST /api/v1/chat/messages`, the backend atomically creates a new conversation titled from the first ~48 characters of `content`.
- Cross-user `conversationId` lookups always filter by `{ _id, userId, isDeleted: false }` and return `404 CONVERSATION_NOT_FOUND` (preventing ID enumeration).

---

## 5. Flutter Integration (`apps/client_flutter`)

1. **Authenticated API Layer (`lib/core/network/chat_api_client.dart`):**
   - Shares `SecureTokenStorage`, `http.Client` (`BrowserClient` with `withCredentials: true` on Web), and 401 refresh logic (extract a small shared `AuthorizedHttpHelper` or extend `AuthApiClient` token-refresh hook cleanly without duplicating refresh logic).
2. **Riverpod State (`lib/features/chat/chat_provider.dart`):**
   - `ConversationsNotifier`: fetches history, creates new conversations, renames titles, pins/unpins, and deletes conversations.
   - `ActiveChatNotifier`: loads messages for active `conversationId`, handles `isSending` loading state, optimistic user message display with rollback/retry on error, and updates `ConversationsNotifier` list on reply.
3. **UI Updates:**
   - **[chat_screen.dart](file:///Users/arnobdatta/Documents/ADBAN-AI/apps/client_flutter/lib/features/chat/chat_screen.dart):** Connect to `ActiveChatNotifier` when `authStatus == AuthStatus.authenticated` (preserving `kDebugMode` sample preview only when in `localPreview`). Add loading indicator while awaiting AI reply, inline error banner with retry button, "New Chat" header action, and conversation title display/rename dialog.
   - **[history_screen.dart](file:///Users/arnobdatta/Documents/ADBAN-AI/apps/client_flutter/lib/features/history/history_screen.dart):** Load live conversations from `ConversationsNotifier`, support search, pinned filter, rename title, delete confirmation dialog, and tap-to-open `/chat?conversationId=<id>`.
4. **Localization (`app_en.arb`, `app_bn.arb`, `app_hi.arb`):**
   - Add strings for empty chat state, sending/thinking indicator, rename conversation, delete confirmation, and chat error/retry messages across `en`, `bn`, and `hi`.

---

## 6. Security & Usage Guardrails

1. **Authentication & Ownership:** Every `/conversations/*` and `/chat/*` route uses `requireAuth`; all MongoDB queries scope strictly by `ObjectId(req.user.id)`.
2. **Input Validation (Zod):**
   - Enforce `ObjectId` format check (`400 INVALID_ID` on malformed IDs).
   - Message `content`: trimmed, min `1` char, max `4000` chars.
   - Conversation `title`: trimmed, min `1` char, max `120` chars.
   - Language: strictly `'en' | 'bn' | 'hi'`.
3. **Per-User Rate Limiting:** Extend `createRateLimiter` (or add a `keyBy: 'user'` option) to enforce per-user chat burst limits (e.g., `30 messages / minute` outside test mode).
4. **No Arbitrary Tool/Command Execution:** `IAIProvider` returns plain text + metadata only; no `eval`, shell execution, or unapproved tool invocation is triggered from AI responses.
5. **Zero Exposed Secrets:** No AI provider keys exist in Flutter or client responses; `AI_PROVIDER` defaults to `'mock'`.

---

## 7. Testing Plan

### Backend (`services/api_gateway/tests/chat.test.ts`, `tests/ai.test.ts`)
- `MockAIProvider` unit tests: verifies `en`, `bn` (including Banglish detection), and `hi` responses, truthfulness, and token usage fields.
- Conversation CRUD integration tests against `mongodb-memory-server`: create, list, rename, pin, soft-delete, cascade message hiding.
- Security & guardrail tests:
  - `401` on all chat/conversation endpoints without Bearer token.
  - Cross-user isolation: User B cannot read, rename, delete, or post into User A's conversation (`404`).
  - Zod rejection on empty messages, `>4000` char messages, invalid `conversationId`, and unsupported language (`fr`).
  - Message `sequence` ordering preserved across multi-turn exchanges.
  - Per-user rate limiter returns `429 RATE_LIMIT_EXCEEDED`.

### Flutter (`test/unit/chat_api_and_provider_test.dart`, `test/widget_test.dart`)
- `ChatApiClient` unit tests with `MockClient`: verifies `POST /chat/messages`, `GET /conversations`, `PATCH`, `DELETE`, and 401 token refresh retry.
- Widget tests: sending a message shows loading indicator then assistant reply, error state displays retry, creating/deleting/renaming conversations updates `HistoryScreen` & `ChatScreen`, and `en`/`bn`/`hi` localization switches cleanly.

---

## 8. Implementation Order, Dependencies & Risks

### Implementation Stages
1. **Stage 1 — AI Provider Layer & Env:** Add `AI_PROVIDER` (`'mock'`) to `env.ts`, implement `IAIProvider`, `MockAIProvider`, and `ai.factory.ts` + unit tests.
2. **Stage 2 — MongoDB Repositories & Indexes:** Add `conversations` & `messages` indexes to `mongoClient.ts`, implement `ConversationRepository` & `MessageRepository` + DB tests.
3. **Stage 3 — Chat & Conversation APIs:** Implement Zod schemas, `ConversationService`, `ChatService`, per-user rate limit, routers, wire into `v1.router.ts`, and run full `chat.test.ts` security & integration suite.
4. **Stage 4 — Flutter Integration & Tests:** Extract shared authorized HTTP helper, add `ChatApiClient`, Riverpod `chat_provider.dart`, update `ChatScreen`, `HistoryScreen`, `app_router.dart`, ARB localizations (`en`/`bn`/`hi`), and run `flutter analyze`, `flutter test`, and `flutter build web --release`.

### Dependencies & Risks
- **Dependencies:** Existing Phase 2 `requireAuth`, `MongoAtlasAdapter`, `UserRepository` (for user language/personality preferences), and Flutter `AuthApiClient` token refresh flow. No new external npm or pub packages required.
- **Risks & Mitigations:**
  - *Message ordering collisions under fast concurrent sends:* Mitigated by using an explicit monotonic `sequence` field with a unique compound index `{ conversationId: 1, sequence: 1 }` and atomic `$inc` on `conversations.messageCount`.
  - *Duplicate 401 refresh logic between `AuthApiClient` and `ChatApiClient`:* Mitigated by sharing a single `AuthorizedHttpClient` / token-refresh coordinator in `lib/core/network/`.
  - *Breaking Phase 1–2 tests or `localPreview` debug flow:* Mitigated by keeping debug-only `localPreview` fallback cleanly separated in `ChatNotifier` and keeping all Phase 1/2 tests green.
