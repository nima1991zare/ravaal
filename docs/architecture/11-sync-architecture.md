# Synchronization Architecture

## Contract

`POST /v1/sync` accepts `cursor`, device ID and bounded operations. Each operation has UUID idempotency key, entity type/UUID, mutation, base server revision, changed fields and client UTC timestamp. Response returns accepted/rejected operation results, ordered changes, next cursor, server time and conflicts.

## Local write path

1. Validate entitlement and free limits against the latest cached signed snapshot with safe offline rules.
2. In one Drift transaction, mutate entity, increment local revision and append outbox operation.
3. UI reads the local state immediately and shows «در انتظار همگام‌سازی».
4. Worker sends batches when authenticated connectivity exists.

## Server apply

- Authenticate user/device and rate-limit.
- Deduplicate idempotency key and reject key reuse with different request hash.
- Lock entity, compare base revision and changed-field metadata.
- Apply non-conflicting changes, increment revision and append `sync_changes` with server timestamp.
- Create tombstone rather than hard delete within sync retention.
- Return the same result for replay.

## Conflict policy

| Data | Rule |
|---|---|
| completion/status | deterministic state machine; explicit user completion wins over stale edit, with audit |
| scalar preference | latest server receipt when harmless |
| title/description/note | never silently overwrite concurrent meaningful edits; preserve both and create conflict |
| ordering | fractional sort keys merge; rebalance server-side |
| recurrence | concurrent structural edits create conflict and preserve both rule snapshots |
| habit entry | merge unique date/slot; conflicting value requires review |
| deletion vs edit | tombstone plus recoverable edited copy; user decides |

## Retry

Exponential backoff with jitter, network-awareness and server `Retry-After`. Validation/auth/entitlement conflicts do not retry blindly. Outbox has bounded attempts only for surfacing; operations remain recoverable until user resolves or support export occurs.

## Attachments

Create metadata operation, request signed multipart URL, upload chunks with checksum, finalize idempotently, then link attachment. File retry is independent from text sync. Orphan uploads expire via lifecycle and cannot be read without authorization.

## Cursor and retention

Cursor is opaque to clients and monotonically maps to per-user change sequence. Full rebase is available after retention expiry: download snapshot to a new local database, replay unsent outbox against it, then atomically swap after integrity checks.

## UI states

- «همگام شد»: outbox empty and cursor current at last attempt.
- «در انتظار همگام‌سازی»: safe local operations pending.
- «آفلاین»: no usable network; local operation continues.
- «نیاز به بررسی»: at least one semantic conflict or permanent rejection.
