# ADBAN AI — Your Personal Intelligence

**ADBAN AI** (*Arnob Datta · Bangladesh*) is a cross-platform personal AI assistant designed for **Windows, macOS, Android, iOS, and Web**, with strict first-class support for **English (`en`), Bangla (`bn`), and Hindi (`hi`)**.

> **Current Stage:** Phase 1 — Project Foundation & UI/UX (Local development only; no paid cloud resources or live AI APIs connected).

---

## Monorepo Structure

```text
ADBAN-AI/
├── apps/
│   └── client_flutter/        # Cross-platform Flutter app (Riverpod, GoRouter, Drift, en/bn/hi)
├── services/
│   ├── api_gateway/           # Node.js + Express + TypeScript + Zod backend foundation
│   └── desktop_agent/         # Python desktop agent placeholder (implemented in Phase 8)
├── packages/
│   └── contracts/             # Shared brand, API version, and strict language contracts
├── docs/
│   └── setup/                 # Cross-platform build & verification guides
└── .github/workflows/         # CI checks for backend and Flutter Web
```

---

## Quick Start (Phase 1 Local Development)

### 1. Backend API Gateway (`services/api_gateway`)

```bash
cd services/api_gateway
cp .env.example .env
npm install
npm test
npm run build
npm run dev
```

Verify health endpoint:

```bash
curl http://localhost:4000/api/v1/health
```

### 2. Flutter Client (`apps/client_flutter`)

```bash
cd apps/client_flutter
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build web
```

To preview in Chrome:

```bash
flutter run -d chrome
```

---

## Supported Languages (Strictly Enforced)

- **English (`en`)**
- **Bangla (`bn`)** — Natural Bangladeshi Bangla & Banglish/code-switching awareness
- **Hindi (`hi`)**

No additional languages are supported or permitted by the API or UI validators.

---

## Cross-Platform Build Status & Requirements

See [docs/setup/cross-platform-builds.md](docs/setup/cross-platform-builds.md) for OS-specific SDK, signing, and permission requirements across Windows, macOS, Android, iOS, and Web.
