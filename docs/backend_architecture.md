# SpendWise Backend & Sync Architecture

## Architectural Decisions (Phase 7 & 8)

1. **Stack & Hosting / Deployment Approach**
   - **Framework:** NestJS (TypeScript, Node.js 22) + PostgreSQL 16.
   - **Deployment:** Single stateless API service (`backend/`) packaged with `Dockerfile` and `docker-compose.yml` for local PostgreSQL. Designed for straightforward single-instance PaaS or VPS deployment with managed PostgreSQL (no microservices, message brokers, or Kubernetes).

2. **Authentication & Session Lifecycle**
   - **Access & Refresh Tokens:** Short-lived JWT access tokens (Bearer header) paired with revocable, SHA-256-hashed refresh tokens persisted in `refresh_tokens`.
   - **Password Hashing:** `bcryptjs` (salt rounds = 12). Passwords are never logged or returned in API payloads.
   - **Password Recovery:** `POST /api/v1/auth/forgot-password` creates a single-use, expiring hashed reset token (`password_reset_tokens`); `POST /api/v1/auth/reset-password` validates the token, updates the password hash, and revokes active refresh tokens.
   - **Client Storage:** Flutter stores tokens exclusively in `flutter_secure_storage` and clears protected state on logout or unrecoverable `401 Unauthorized`.

3. **API Versioning**
   - Global URI prefix `/api/v1` (e.g., `/api/v1/auth/login`, `/api/v1/transactions`, `/api/v1/budgets`, `/api/v1/sync/push`, `/api/v1/sync/pull`).

4. **Database Migrations**
   - Explicit TypeORM migrations in `backend/src/database/migrations/` with `synchronize: false`. Schema changes are applied deterministically via `npm run migration:run`.

5. **User Data Ownership Rules**
   - All financial endpoints require `JwtAuthGuard`.
   - Ownership is derived exclusively from the verified JWT `sub` claim (`req.user.userId`) — client-supplied `userId` fields are ignored/rejected.
   - Queries and mutations filter strictly by `user_id = req.user.userId`; missing or non-owned IDs return `404 Not Found`.

6. **Sync Protocol & Conflict Policy**
   - **Idempotent Push (`POST /api/v1/sync/push`):** Accepts batched outbox mutations (`entityType`, `entityId`, `operation`, `idempotencyKey`, `expectedVersion`, `payload`). Idempotency keys are recorded in `sync_idempotency_keys` inside the same database transaction so retries never create duplicates.
   - **Delta Pull (`GET /api/v1/sync/pull?since=<iso>`):** Returns records (including `deletedAt` tombstones) modified after `since` for the authenticated user.
   - **Conflict Resolution:** Optimistic concurrency via integer `version` (`serverVersion`). When `expectedVersion !== current.version`, the item returns `status: "conflict"` with the authoritative server snapshot. The Flutter client marks the local record `sync_status = conflict` without silently overwriting user edits, allowing explicit user choice ("Keep Mine" or "Use Server").
