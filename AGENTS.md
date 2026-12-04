# AGENTS.md --- SpendWise Project Guide

> **Purpose:** This file is the source of truth for AI coding agents
> working on SpendWise. Read it before making changes. Follow the phases
> in order, implement the application incrementally, verify each phase,
> and keep this document updated when an approved decision changes.

------------------------------------------------------------------------

## 1. Project identity and current state

**Project:** SpendWise --- Personal Finance & Expense Tracker\
**GitHub repository:**
https://github.com/vel-gaurea/SpendWise-Personal-Finance-Expense-Tracker\
**Repository folder:** `SpendWise-Personal-Finance-Expense-Tracker`\
**Current primary development environment:** Ubuntu 24.04, Antigravity
IDE\
**Framework:** Flutter\
**Language:** Dart

The Flutter application has already been initialized in the repository
root. Do not run `flutter create` again and do not create a nested
Flutter project.

The generated project currently includes the usual Flutter platform
folders (`android`, `ios`, `web`, `linux`, `macos`, `windows`), `lib/`,
`test/`, `pubspec.yaml`, and Flutter-generated configuration. Preserve
useful generated configuration and inspect files before changing them.

Environment verified by the user: - Flutter 3.50.1 stable - Dart
3.14.0 - Android SDK installed - `flutter doctor` reports the Android
toolchain and Chrome as ready - Linux desktop toolchain is not
installed; this is not required for the initial mobile scope - Physical
Android and iPhone testing are postponed until the application is
approximately 60--70% complete - iOS builds and deployment require macOS
and Xcode; Ubuntu cannot build/sign/run the iOS app on a physical iPhone

The GitHub remote is configured as `origin` and points to the repository
above. The repository was initially empty and the Flutter project was
then generated locally. Verify Git status before the first commit. Do
not overwrite, reset, force-push, or discard user work.

------------------------------------------------------------------------

## 2. Product vision

Build a polished, reliable, real-world personal finance application. It
should help a user understand where money comes from, where it goes, and
whether spending is within budget.

The app should be useful as a genuine personal tool and demonstrate
practical software engineering suitable for a Flutter developer
portfolio.

### Core product principles

1.  **Correctness before decoration:** Money calculations, transaction
    edits, and budget totals must be reliable.
2.  **Offline-first:** Users should be able to view and manage their own
    financial records without an internet connection.
3.  **Clear and approachable UX:** Financial information should be
    understandable without financial expertise.
4.  **Secure by default:** Financial records are private and must be
    scoped to the authenticated user.
5.  **Maintainable engineering:** Use clear boundaries and simple
    abstractions. Do not overengineer.
6.  **Incremental delivery:** Build, test, and verify one vertical
    feature slice at a time.

### Initial platform scope

-   Primary: Android
-   Shared Flutter codebase: Android and iOS
-   Web may be used for early UI previews, but do not treat web as the
    primary product platform.
-   iOS device validation will happen later on a Mac with Xcode.

------------------------------------------------------------------------

## 3. Features and scope

### 3.1 Authentication and profile

-   Registration and login
-   Logout
-   Session persistence and secure token storage
-   Password recovery flow
-   Basic user profile
-   All financial data belongs to one authenticated user
-   Handle expired sessions and unauthorized API responses safely

Do not store passwords locally or log credentials, access tokens, or
financial details.

### 3.2 Dashboard

Display: - Current balance for the selected period/account model - Total
income - Total expenses - Net cash flow - Monthly summary - Recent
transactions - Budget progress - Spending trend

Define calculation rules in one place and cover them with tests. Do not
duplicate money calculations across widgets.

### 3.3 Transactions

Support: - Create, read, update, and delete income and expense
transactions - Amount, type, category, date/time, optional note, and
payment method - Category selection - Search - Filter by date range,
type, and category - Sort by date and amount - Empty, loading,
validation, and error states

Store monetary values as integer minor units (for example, paise) rather
than floating-point values. Store currency code explicitly. Never use
binary floating-point arithmetic for financial totals.

### 3.4 Categories

-   Seed sensible default income and expense categories
-   Allow category selection when creating a transaction
-   Keep income and expense categories distinguishable
-   Consider custom categories after the core transaction flow is stable
-   Prevent deleting a category that is still referenced without a safe
    reassignment strategy

### 3.5 Budgets

-   Monthly overall budget
-   Category-specific monthly budgets
-   Amount spent and remaining amount
-   Progress percentage
-   Approaching-limit and exceeded-limit states
-   Correct handling of date boundaries and month changes

Budget totals must be derived from the same transaction source of truth
used by the dashboard.

### 3.6 Analytics

-   Income versus expenses over time
-   Expense breakdown by category
-   Monthly spending trends
-   Highest-spending categories
-   Clear date-range selection
-   Useful empty states when there is insufficient data

Use charts only where they communicate useful information. Provide
accessible labels and do not rely on color alone.

### 3.7 Offline-first behavior and synchronization

-   Persist core records locally in SQLite
-   App reads from the local database so primary screens remain usable
    offline
-   Create/update/delete operations should update local state promptly
-   Track pending local changes for later synchronization
-   Synchronize when connectivity returns and at sensible app lifecycle
    points
-   Show sync state and recoverable errors without blocking normal
    offline use
-   Avoid duplicate records when retrying a request
-   Handle server-side changes and conflicts using a documented policy
-   Never silently overwrite newer user data

Use stable client-generated IDs (UUIDs) for locally created records. Use
idempotency keys or equivalent safeguards for create operations. Define
timestamps and a version/conflict strategy before implementing sync.

Do not claim synchronization is complete until offline
create/update/delete, retry, duplicate prevention, and conflict behavior
are tested.

### 3.8 Later enhancements (not MVP blockers)

-   Recurring transactions
-   CSV export
-   Transaction reminders
-   Budget notifications
-   Additional payment methods/accounts
-   More advanced reports
-   Custom categories
-   Multi-currency support, if justified

Do not begin these until the core app is stable.

------------------------------------------------------------------------

## 4. Technology decisions

Use stable, maintained packages compatible with the installed
Flutter/Dart SDK. Check current package compatibility before adding
dependencies. Keep dependencies minimal and explain each addition in the
project README or an architecture note.

### Flutter application

-   **Flutter / Dart:** UI and application code
-   **Riverpod** (`flutter_riverpod`): state management and dependency
    injection
-   **GoRouter** (`go_router`): navigation and route guards
-   **SQLite via Drift** (`drift`, `drift_flutter` as appropriate):
    typed local persistence, migrations, and reactive queries
-   **Dio** (`dio`): HTTP client, interceptors, timeouts, and API error
    mapping
-   **Secure storage** (`flutter_secure_storage`): sensitive session
    credentials, after validating platform support
-   **Connectivity awareness:** use a maintained connectivity package
    only as a hint; actual network requests must still handle failures
-   **Charts** (`fl_chart`): add when the analytics phase begins
-   **UUID generation:** use a maintained UUID package or another robust
    ID strategy
-   **Date/formatting:** use standard Dart facilities where sufficient;
    add a package only if needed

Use Drift rather than manually scattering raw SQLite queries throughout
the UI. Drift is the chosen SQLite access layer; the product should
still accurately be described as using SQLite.

### Backend recommendation

Recommended direction: **NestJS + PostgreSQL**, implemented as a
separate backend service under a top-level `backend/` directory in this
repository only after the mobile MVP foundation is stable.

Reasons: - TypeScript and Node.js are relevant to the developer's
existing full-stack experience - NestJS provides a structured REST API -
PostgreSQL provides relational constraints and reliable transactions -
The backend can enforce authentication, ownership, validation, and
synchronization rules

Use a conventional REST API. Do not introduce microservices, message
brokers, Kubernetes, or complex infrastructure for this project.

Before backend implementation, document and confirm: -
Hosting/deployment approach - Authentication mechanism - API
versioning - Database migrations - User data ownership rules - Sync
protocol and conflict policy

If the agent discovers a strong reason to change this backend
recommendation, explain the trade-offs and ask before changing it. Do
not silently substitute Firebase, Supabase, or another backend.

### Testing

-   `flutter_test` for unit and widget tests
-   Test business rules and money calculations
-   Test repositories and database behavior
-   Test API serialization/error handling
-   Add integration tests for important user flows
-   Backend tests when the backend is introduced

------------------------------------------------------------------------

## 5. Architecture and code organization

Use a feature-oriented, layered architecture. Keep boundaries
understandable and avoid creating abstractions without a real need.

Suggested Flutter structure (adjust only when inspection demonstrates a
better, simpler structure):

``` text
lib/
  main.dart
  app/
    app.dart
    router/
      app_router.dart
    theme/
      app_theme.dart
      app_colors.dart
  core/
    database/
      app_database.dart
      tables/
      daos/
    network/
      api_client.dart
      api_exceptions.dart
    errors/
    utils/
    widgets/
  features/
    auth/
      data/
      domain/
      presentation/
    dashboard/
      data/
      domain/
      presentation/
    transactions/
      data/
      domain/
      presentation/
    categories/
      data/
      domain/
      presentation/
    budgets/
      data/
      domain/
      presentation/
    analytics/
      data/
      domain/
      presentation/
```

Responsibilities: - **Presentation:** screens, widgets, and UI
state/providers - **Domain:** business entities, rules, and use cases
when they add clarity - **Data:** local database access, API clients,
models, and repository implementations - **Core:** shared infrastructure
used by multiple features

Do not create empty folders or layers solely to match this diagram. Add
files when there is a real implementation.

### Dependency direction

-   Presentation depends on domain-facing interfaces/providers, not
    directly on SQL or HTTP details.
-   Data implements repository contracts and talks to SQLite or REST
    APIs.
-   Domain/business rules should not depend on Flutter widgets, Dio, or
    Drift.
-   Widgets should not contain database queries or financial calculation
    logic.

### State management

Use Riverpod consistently. Keep state close to the feature that owns it.
Avoid global mutable state and avoid creating providers for trivial
values that do not need shared state.

### Navigation

Use GoRouter. Centralize route definitions. Protect authenticated routes
based on session state. Ensure logout clears protected navigation state
appropriately.

------------------------------------------------------------------------

## 6. Initial data model

Design and document the schema before implementing persistence. Use UUID
primary keys, explicit ownership, timestamps, and migrations.

Minimum conceptual entities:

### User

Backend-owned identity: - `id` - `email` - `display_name` -
`created_at` - `updated_at`

Do not duplicate password credentials in the app database.

### Category

-   `id`
-   `user_id` (nullable only for system defaults, if that design is
    chosen)
-   `name`
-   `type` (`income` or `expense`)
-   `icon_key` or stable icon identifier
-   `color_value` or stable presentation token
-   `is_default`
-   `created_at`
-   `updated_at`
-   `deleted_at` or an equivalent safe deletion strategy if
    synchronization requires tombstones

### Transaction

-   `id`
-   `user_id`
-   `category_id`
-   `type` (`income` or `expense`)
-   `amount_minor` (integer)
-   `currency_code`
-   `occurred_at`
-   `note` (nullable)
-   `payment_method` (nullable or enum)
-   `created_at`
-   `updated_at`
-   `deleted_at` (for synchronized deletion/tombstones if needed)
-   local sync metadata such as `sync_status`, `last_synced_at`, and
    `server_version` where appropriate

### Budget

-   `id`
-   `user_id`
-   `category_id` (nullable for overall budget)
-   `period` (initially monthly)
-   `period_start`
-   `amount_minor`
-   `currency_code`
-   `created_at`
-   `updated_at`
-   deletion/sync metadata as needed

### Sync metadata / outbox

Choose a simple, reliable design. A local outbox/change queue may
track: - entity type - entity ID - operation - local change timestamp -
retry count - last error (sanitized) - idempotency key

Do not store sensitive server tokens in this table.

Before finalizing the schema, decide and document: - Whether multiple
accounts are in MVP scope (default: no) - Default currency strategy
(make currency explicit; initial default can be INR, configurable) -
Whether category deletion uses soft deletion/reassignment - How deleted
records are synchronized - How server versions and conflicts are
resolved

------------------------------------------------------------------------

## 7. UX and visual direction

Create a clean, modern personal-finance interface. It should feel
trustworthy, calm, and polished rather than flashy.

Design principles: - Clear information hierarchy - Strong readability
for amounts and labels - Consistent spacing, typography, and reusable
components - Thoughtful light and dark themes - Accessible contrast and
touch targets - Responsive layouts for different phone sizes -
Consistent loading, empty, success, and error states - Confirm
destructive actions - Validate amounts and dates with useful messages -
Avoid cluttered dashboards and unnecessary animations

Do not invent a brand logo or complex visual system before the basic
navigation and screens are understood. Define theme tokens centrally.

Initial screens: 1. Splash/session restoration 2. Login 3. Registration
4. Dashboard 5. Transaction list 6. Add/edit transaction 7. Budget
overview 8. Add/edit budget 9. Analytics 10. Profile/settings

------------------------------------------------------------------------

## 8. Development roadmap --- execute in order

The agent should work through these phases sequentially. At the start of
each phase, inspect the current repository and relevant existing code.
At the end of each phase, run the required checks, summarize changes,
and identify any unresolved issue. Continue to the next phase when
checks pass; do not wait for a new prompt after every small task. Stop
and ask the user only when a product decision, credential, external
account, paid service, or destructive action is genuinely required.

### Phase 0 --- Repository and baseline audit

-   Inspect the entire existing Flutter starter project.
-   Check `flutter --version`, `dart --version`, and `flutter doctor`.
-   Run `flutter pub get` and `flutter analyze`.
-   Run existing tests.
-   Record current Git branch/status and do not discard changes.
-   Explain the starter files and entry point.
-   Create or update README with setup instructions.
-   Do not add product features in this phase.

**Exit criteria:** clean baseline or clearly documented pre-existing
issues; app can run on an available supported target.

### Phase 1 --- Architecture foundation

-   Finalize the feature-oriented folder structure.
-   Add only the approved foundational packages.
-   Configure app entry point, Riverpod, GoRouter, theme, and app shell.
-   Add a simple navigation shell with placeholder feature destinations.
-   Add basic unit/widget tests.
-   Document key architecture decisions.

**Exit criteria:** app launches, navigation works, analysis passes,
tests pass.

### Phase 2 --- Local database and domain foundations

-   Finalize schema and migration strategy.
-   Implement Drift database and DAOs/repositories.
-   Implement domain models and validation.
-   Seed default categories safely.
-   Add tests for database CRUD, constraints, and migrations.

**Exit criteria:** local data layer is tested and no screen talks
directly to SQL.

### Phase 3 --- Transaction vertical slice

-   Build transaction list and transaction form.
-   Implement income/expense create, read, update, delete.
-   Add category, date, amount, note, and payment method fields.
-   Add search, filtering, sorting, and validation.
-   Persist through the repository and database.
-   Add unit, widget, and repository tests.

**Exit criteria:** transactions work completely offline and survive app
restarts.

### Phase 4 --- Dashboard

-   Implement balance, income, expenses, net cash flow, recent
    transactions, and period selection.
-   Reuse tested domain calculations.
-   Add loading, empty, and error states.
-   Test calculations and date boundaries.

**Exit criteria:** dashboard values match transaction records and test
fixtures.

### Phase 5 --- Budgets

-   Implement monthly overall and category budgets.
-   Show spent, remaining, and utilization.
-   Handle month boundaries, edits, and deleted categories.
-   Add tests for budget calculations and edge cases.

**Exit criteria:** budget calculations are accurate and update when
transactions change.

### Phase 6 --- Analytics

-   Add `fl_chart` or an equivalent approved chart package.
-   Implement category breakdown and income/expense trends.
-   Add date-range filters and accessible labels.
-   Test aggregation logic independently of widgets.

**Exit criteria:** charts accurately reflect the same source data as
dashboard and transactions.

### Phase 7 --- Backend and authentication

-   Implement the approved NestJS + PostgreSQL REST backend in
    `backend/`.
-   Define API contracts and validation.
-   Implement registration/login/session lifecycle and ownership
    enforcement.
-   Add migrations, backend tests, and local development instructions.
-   Integrate Dio in Flutter and map API errors safely.
-   Never commit secrets; provide `.env.example` with placeholders only.

**Exit criteria:** authenticated users can access only their own
server-side records; API and app tests pass.

### Phase 8 --- Offline synchronization

-   Implement outbox/change tracking and sync orchestration.
-   Sync pending creates, updates, and deletes.
-   Add idempotency and retry/backoff.
-   Handle conflicts using the documented policy.
-   Add visible sync status and recovery behavior.
-   Test offline edits, reconnect, duplicate retries, conflict handling,
    and app restart during sync.

**Exit criteria:** core records remain usable offline and synchronize
reliably without duplicates or silent data loss.

### Phase 9 --- Hardening and polish

-   Review accessibility, responsive layouts, and light/dark themes.
-   Improve validation and error messages.
-   Review secure storage, logs, user-data ownership, and API security.
-   Add recurring transactions, CSV export, and notifications only if
    core features are stable.
-   Run formatting, analysis, tests, and build checks.
-   Document limitations honestly.

**Exit criteria:** stable release candidate with no known critical
correctness or security issues.

### Phase 10 --- Release preparation

-   Configure app name, package identifiers, icons, and versioning.
-   Prepare Android release build instructions.
-   Validate on physical Android device when the user is ready (target:
    around 60--70% completion).
-   Plan iOS validation separately on macOS with Xcode.
-   Add screenshots and a clear project README.
-   Do not publish, deploy, or incur costs without explicit user
    approval.

------------------------------------------------------------------------

## 9. Quality gates and daily workflow

For every meaningful change: 1. Inspect relevant existing code before
editing. 2. Make the smallest coherent change. 3. Format Dart files
(`dart format`). 4. Run `flutter analyze`. 5. Run relevant tests
(`flutter test`). 6. Run a build or launch check when appropriate. 7.
Review the diff for accidental or unrelated changes. 8. Summarize files
changed, behavior added, commands run, and test results.

Before commits: - Check `git status` and `git diff`. - Never commit
`.env`, credentials, signing keys, or personal financial data. - Use
clear, conventional commit messages. - Do not push or create a remote
pull request unless the user asks or has explicitly authorized that
workflow.

Keep dependencies and generated files intentional. Do not manually edit
generated code when a generator is available; update source definitions
and regenerate.

------------------------------------------------------------------------

## 10. Agent operating instructions

1.  Read this entire file first.
2.  Inspect the actual repository; repository contents take precedence
    over assumptions in this document.
3.  Treat this file as the project plan, not permission to perform
    destructive operations.
4.  Work phase by phase in the order above.
5.  Do not generate the whole application in one giant code dump.
6.  Do not stop after architecture planning: once the baseline audit is
    complete, proceed with implementation phases in order, using the
    exit criteria.
7.  If a decision is explicitly marked as requiring approval, ask before
    proceeding.
8.  If a required credential or external service is missing, implement a
    local/mock development path where safe and document what is needed;
    never invent credentials.
9.  Do not claim a feature is complete until it is implemented and
    verified.
10. Keep this file and README synchronized with material architectural
    decisions and actual project status.
11. Prefer teaching through concise explanations alongside
    implementation. Explain unfamiliar concepts and important trade-offs
    in plain language.
12. Do not overengineer. No microservices, event streaming, Kubernetes,
    or premature abstractions.
13. Never delete user work, reset Git history, force-push, or overwrite
    configuration blindly.

### First action when this file is added

Start with **Phase 0 --- Repository and baseline audit**. Report the
findings and then continue through the roadmap, phase by phase, unless a
decision requiring user approval blocks progress.
