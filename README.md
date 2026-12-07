# SpendWise — Personal Finance & Expense Tracker

An offline-first personal finance and expense tracker built with **Flutter**, **Drift (SQLite)**, **Riverpod**, **GoRouter**, and a **NestJS + PostgreSQL** REST backend.

## Implemented Features

- **Transactions (Offline-First):** Create, edit, and soft-delete income/expense transactions with integer minor-unit math (`amount_minor` paise/cents), explicit ISO currency codes, category selection, date/time, payment method, optional note, search, filters (type, category, date range), and sorting.
- **Dashboard:** Single-source-of-truth balance, period income/expenses/net cash flow (`This Month`, `Last Month`, `Last 30 Days`, `All Time`), daily spending trend, monthly budget progress preview, and recent transactions.
- **Budgets:** Monthly overall and category-specific spending limits with spent/remaining amounts, utilization percentage, and `On track` / `Approaching limit` (≥80%) / `Exceeded` states across month boundaries.
- **Analytics:** `fl_chart` monthly income-vs-expense bar chart and category expense donut breakdown with accessible ranked category list and date-range presets/custom picker.
- **Authentication & Backend (`backend/`):** NestJS + PostgreSQL REST API (`/api/v1`) with registration, login, rotating refresh tokens, logout, password reset flow, and strict per-user record ownership (`JwtAuthGuard`). Tokens are stored in `flutter_secure_storage`, never SQLite.
- **Offline Synchronization:** Persistent `sync_outbox` queue with UUID idempotency keys, exponential backoff retries, lifecycle/connectivity triggers, delta pulls with tombstones, and non-destructive optimistic-concurrency conflict handling.
- **Hardening & Export:** Light/dark/system Material 3 themes, configurable default currency (`INR`, `USD`, `EUR`, `GBP`, `JPY`), and RFC-4180 formula-safe CSV transaction export.

## Documentation

- [AGENTS.md](AGENTS.md) — Roadmap, engineering rules, and quality gates
- [docs/architecture.md](docs/architecture.md) — Flutter layered architecture decisions
- [docs/database_schema.md](docs/database_schema.md) — Local SQLite schema, constraints, and sync decisions
- [docs/backend_architecture.md](docs/backend_architecture.md) — NestJS API versioning, auth, ownership, and conflict policy

## Key Flutter Dependencies

- `flutter_riverpod`: State management and dependency injection
- `go_router`: Declarative navigation shell and auth route guards
- `drift` / `drift_flutter`: Typed local SQLite persistence, reactive queries, and migrations
- `uuid`: Client-generated UUID primary keys and sync idempotency keys
- `fl_chart`: Accessible income/expense and category charts
- `dio`: HTTP client with timeout, Bearer auth, and single-flight token refresh interceptors
- `flutter_secure_storage`: Keychain/Keystore session token persistence
- `connectivity_plus`: Network state hint for background sync triggers

## Local Setup & Verification

### 1. Flutter App

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format lib test
flutter analyze
flutter test
```

Run on Chrome or Android emulator:

```bash
flutter run -d chrome
# Or with custom local API URL for Android emulator:
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

### 2. NestJS + PostgreSQL Backend

```bash
cd backend
cp .env.example .env   # Configure local credentials and JWT secrets
docker compose up -d --wait
npm install
npm run migration:run
npm run build
npm test
npm run test:e2e
npm run start:dev
```

## Release Preparation

### Android Release Build

1. Configure release keystore properties in `android/key.properties` (never commit signing keys or `.env` files) and update `signingConfigs` in `android/app/build.gradle.kts`.
2. Build a release App Bundle or APK pointing at your production HTTPS API:

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.example.com/api/v1
# Or split APKs:
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

### iOS Validation

- iOS builds, code signing, and physical iPhone testing require macOS with Xcode (`flutter build ipa` / Xcode Runner target) and were not run on Ubuntu.

## Current Limitations

- **Single-account ledger:** Multiple bank/wallet accounts and recurring transactions are deferred post-MVP enhancements.
- **Custom categories & conflict UI:** The repository layer supports custom category creation, safe reassignment, and conflict resolution, while UI screens currently expose seeded default categories and automatic conflict flagging.
- **Email delivery for password reset:** `POST /api/v1/auth/forgot-password` generates and persists single-use hashed reset tokens; an SMTP/mail provider is not wired in local dev.
- **Physical device & iOS testing:** Verified via unit, widget, Drift SQLite, and live PostgreSQL e2e tests; physical Android/iOS hardware testing and custom app icons remain pending device availability.
