# SpendWise Database Schema & Decisions

## Schema Scope & Design Decisions

1. **Multiple Accounts (MVP Scope):** **No.** SpendWise uses a single ledger per user in MVP. Transactions track `payment_method` (`cash`, `upi`, `debit_card`, `credit_card`, `bank_transfer`, `other`) as an attribute rather than separate account balances.
2. **Currency & Monetary Representation:**
   - All monetary values are stored as integer minor units (`amount_minor`, e.g., paise where `₹1.00 = 100`), never binary floating-point (`double`).
   - `currency_code` (ISO-4217 uppercase 3-letter code, default `INR`) is stored explicitly on every `Transaction` and `Budget`.
   - User default currency is configurable in profile/settings (default `INR`).
3. **Category Deletion & Reassignment:**
   - Seeded system default categories (`is_default = true`, `user_id = NULL`) cannot be deleted.
   - Custom categories use soft deletion (`deleted_at` timestamp). Deleting a category referenced by active transactions requires reassigning those transactions to another category (within a single database transaction) before setting `deleted_at`, or blocking deletion if no target is provided.
4. **Tombstones & Deleted Record Sync:**
   - `categories`, `transactions`, and `budgets` use soft deletion via nullable `deleted_at` (`DateTime?`).
   - Standard UI queries filter `deleted_at IS NULL`.
   - Deleting an entity sets `deleted_at`, updates `updated_at`, marks `sync_status = pending_delete`, and records a `delete` operation in `sync_outbox`.
5. **Versioning & Conflict Resolution:**
   - Records include `server_version` (integer, `0` before first sync), `sync_status`, `last_synced_at`, and `updated_at`.
   - Local mutations enqueue an idempotent `sync_outbox` item (`idempotency_key` UUID v4).
   - Server uses optimistic concurrency checks on `server_version`. On conflict (`409`), the client does not silently discard pending user edits; it preserves conflict metadata (`sync_status = conflict`) for explicit resolution.
6. **Offline-First Local Ownership:**
   - A seeded local profile (`id = 'local-user'`) satisfies `user_id` foreign-key ownership in offline mode until Phase 7 authentication links a server account.
   - Passwords and auth tokens are never stored in SQLite.

## Tables (`schemaVersion = 1`)

### `users`
- `id` `TEXT PRIMARY KEY` (UUID or `'local-user'`)
- `email` `TEXT NOT NULL`
- `display_name` `TEXT NOT NULL`
- `default_currency` `TEXT NOT NULL DEFAULT 'INR'`
- `created_at` `INTEGER NOT NULL` (epoch ms / Drift DateTime)
- `updated_at` `INTEGER NOT NULL`

### `categories`
- `id` `TEXT PRIMARY KEY` (UUID or deterministic seed ID)
- `user_id` `TEXT NULL REFERENCES users(id)` (`NULL` for system defaults)
- `name` `TEXT NOT NULL`
- `type` `TEXT NOT NULL CHECK (type IN ('income', 'expense'))`
- `icon_key` `TEXT NOT NULL`
- `color_value` `INTEGER NOT NULL`
- `is_default` `INTEGER NOT NULL DEFAULT 0`
- `created_at` `INTEGER NOT NULL`
- `updated_at` `INTEGER NOT NULL`
- `deleted_at` `INTEGER NULL`

### `transactions`
- `id` `TEXT PRIMARY KEY` (UUID v4)
- `user_id` `TEXT NOT NULL REFERENCES users(id)`
- `category_id` `TEXT NOT NULL REFERENCES categories(id)`
- `type` `TEXT NOT NULL CHECK (type IN ('income', 'expense'))`
- `amount_minor` `INTEGER NOT NULL CHECK (amount_minor > 0)`
- `currency_code` `TEXT NOT NULL`
- `occurred_at` `INTEGER NOT NULL`
- `note` `TEXT NULL`
- `payment_method` `TEXT NULL`
- `created_at` `INTEGER NOT NULL`
- `updated_at` `INTEGER NOT NULL`
- `deleted_at` `INTEGER NULL`
- `sync_status` `TEXT NOT NULL DEFAULT 'pending_create'`
- `last_synced_at` `INTEGER NULL`
- `server_version` `INTEGER NOT NULL DEFAULT 0`

### `budgets`
- `id` `TEXT PRIMARY KEY` (UUID v4)
- `user_id` `TEXT NOT NULL REFERENCES users(id)`
- `category_id` `TEXT NULL REFERENCES categories(id)` (`NULL` = monthly overall budget)
- `period` `TEXT NOT NULL DEFAULT 'monthly'`
- `period_start` `INTEGER NOT NULL` (normalized month start `YYYY-MM-01 00:00:00`)
- `amount_minor` `INTEGER NOT NULL CHECK (amount_minor > 0)`
- `currency_code` `TEXT NOT NULL`
- `created_at` `INTEGER NOT NULL`
- `updated_at` `INTEGER NOT NULL`
- `deleted_at` `INTEGER NULL`
- `sync_status` `TEXT NOT NULL DEFAULT 'pending_create'`
- `last_synced_at` `INTEGER NULL`
- `server_version` `INTEGER NOT NULL DEFAULT 0`

### `sync_outbox`
- `id` `TEXT PRIMARY KEY` (UUID v4)
- `entity_type` `TEXT NOT NULL` (`'transaction' | 'budget' | 'category'`)
- `entity_id` `TEXT NOT NULL`
- `operation` `TEXT NOT NULL` (`'create' | 'update' | 'delete'`)
- `local_changed_at` `INTEGER NOT NULL`
- `retry_count` `INTEGER NOT NULL DEFAULT 0`
- `last_error` `TEXT NULL` (sanitized message, never tokens or secrets)
- `idempotency_key` `TEXT NOT NULL UNIQUE`

## Migration Strategy

- `PRAGMA foreign_keys = ON` is enforced on every database open (`beforeOpen`).
- Schema upgrades are handled deterministically in `AppDatabase.migration` (`onUpgrade`) using Drift's `Migrator`, preserving existing user data and re-running idempotent default category seeding when needed.
