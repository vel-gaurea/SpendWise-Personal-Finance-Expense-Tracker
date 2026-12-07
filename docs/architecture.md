# SpendWise Architecture Notes

## Core Architectural Decisions

1. **Feature-Oriented Layered Structure**
   - `lib/app/` — App entry widget (`SpendWiseApp`), centralized `GoRouter` configuration, and Material 3 light/dark themes with semantic `SpendWiseColors`.
   - `lib/core/` — Shared infrastructure (`widgets/`, and in upcoming phases `database/`, `network/`, `utils/`, `errors/`).
   - `lib/features/` — Vertical feature modules (`dashboard`, `transactions`, `budgets`, `analytics`, `settings`, and later `auth`, `categories`).

2. **State Management & Dependency Injection (`flutter_riverpod`)**
   - Uses Riverpod 3 `Notifier` / `NotifierProvider` and `Provider` for predictable, testable state without global mutable singletons.
   - `ProviderScope` wraps the root app in `lib/main.dart`.

3. **Navigation (`go_router`)**
   - Uses `StatefulShellRoute.indexedStack` for the four primary destinations (`Dashboard`, `Transactions`, `Budgets`, `Analytics`) so tab navigation preserves scroll/state.
   - Uses a separate top-level route (`/settings`) on the root navigator for Profile & Settings.
   - Responsive shell (`AppShellScaffold`): uses `NavigationBar` on compact widths (`< 600px`) and `NavigationRail` on wider layouts (`>= 600px`).

4. **Financial Correctness & Offline-First Policy (Phases 2–8)**
   - All monetary values will be stored as integer minor units (e.g., paise) with explicit currency codes — never floating-point arithmetic.
   - Local SQLite persistence via Drift (`Phase 2`) serves as the primary UI read source so all core flows operate offline.
