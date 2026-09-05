# Database Schema

All domain IDs are UUIDv7-compatible UUIDs generated client-side where offline creation is allowed. Cloud records carry `revision bigint`, `created_at timestamptz`, `updated_at timestamptz`, nullable `deleted_at` and `last_writer_device_id`.

## Identity and billing

| Table | Key fields and constraints |
|---|---|
| `users` | `id`, unique encrypted/normalized `phone_e164`, `status`, `delete_after`, timestamps |
| `profiles` | unique `user_id`, `display_name`, `locale`, `digit_style`, `timezone`, consent versions |
| `devices` | `id`, `user_id`, installation public ID, platform/version, last seen, revoked_at; unique user/install |
| `sessions` | `id`, device/user, refresh token family, Argon2 token hash, previous hash/reuse marker, expires/revoked |
| `otp_challenges` | durable audit metadata only; challenge hash/value remain TTL-bound in Redis |
| `purchases` | provider, product, order hash, token keyed-HMAC, token encrypted vault reference, state, verified_at; unique provider/token HMAC |
| `entitlement_ledger` | append-only grant/revoke/expire/adjust entries, source purchase, starts/ends, reason, actor; no update/delete |
| `entitlement_snapshots` | user/product current computed range and ledger high-water mark |

## Planning

| Table | Key fields |
|---|---|
| `projects` | user, name, color token, sort key, archived |
| `sections` | project, name, sort key |
| `tags` | user, normalized unique name, display name |
| `tasks` | user/project/section, title, description, status, priority, start/due UTC, start/due local date/time/timezone, all-day, estimate, recurrence series, parent occurrence, sort key, sync state |
| `task_tags` | task/tag composite key |
| `subtasks` | task, title, completed, sort key |
| `task_dependencies` | task/depends_on composite; cycle rejected in service and deferred DB validation job |
| `notes` | owner type/id, body, revision metadata |
| `reminders` | owner type/id, trigger UTC, local date/time/timezone, offset, channel, exact preference, schedule generation, fired/cancelled |
| `recurrence_rules` | owner, RFC5545-compatible rule subset, timezone, local anchor, end date/count, schema version |
| `recurrence_exclusions` | rule/local date and optional replacement occurrence |
| `calendar_events` | user, title, description, start/end UTC and local fields, all-day, source/device calendar ID |
| `time_blocks` | owner task/event, start/end, timezone, overlap acknowledgement |

## Habits, routines and focus

| Table | Key fields |
|---|---|
| `habits` | user, type, title, unit, target/min/max, reduction flag, schedule type/value, start/end, paused |
| `habit_entries` | habit, local date, value/duration/status, note, timezone; unique habit/local date/entry slot |
| `streak_freezes` | habit/local date, entitlement ledger reference, reason; unique habit/date |
| `routines` | user, name, category, schedule, estimate, paused |
| `routine_steps` | routine, title, estimate, optional linked owner, sort key |
| `routine_runs` | routine, local date, started/paused/completed UTC, state, current step |
| `routine_step_runs` | run/step, status, start/end, unique run/step |
| `focus_sessions` | user, linked owner, mode, planned seconds, elapsed seconds, state, start/end UTC, recovery anchors, project snapshot |

## Content, files and review

| Table | Key fields |
|---|---|
| `attachments` | user/owner, opaque storage key, encrypted original metadata, MIME, size, checksum, upload state |
| `templates` | locale, category, version, title/body definition, medication notice, premium, published |
| `holidays` | dataset/version, local date, title, official/source URL, type |
| `holiday_datasets` | version, source, checksum, effective/published dates, status |
| `reviews` | user, type daily/weekly, local range, planned/completed/postponed counts, summary snapshot |
| `export_jobs` | user, format, range, state, storage key, expires, failure code |

## Sync, operations and administration

| Table | Key fields |
|---|---|
| `sync_changes` | monotonic sequence, user, entity type/id, revision, operation, changed fields, server timestamp |
| `sync_cursors` | user/device, last sequence, last success |
| `idempotency_keys` | scope/user/key, request hash, status/response reference, expiry; unique scope/user/key |
| `conflicts` | user/entity, local/remote revision and encrypted payload references, fields, state/resolution |
| `feature_flags` | key/environment, targeting, version bounds, enabled, updated by |
| `admin_users` | identity, MFA state, status |
| `admin_roles` | support/content/finance/analyst/owner |
| `admin_permissions` | role/resource/action composite |
| `audit_events` | append-only actor, action, target type/opaque ID, reason, before/after redacted diff, IP prefix/hash, timestamp |
| `support_tickets` | user, category, status, assigned admin, consented diagnostic bundle reference |
| `campaigns` | audience rule, Persian content, consent requirement, schedule, state, creator |
| `analytics_events` | pseudonymous installation/account hash, allow-listed event, allow-listed numeric/enumerated properties, time |

## Critical indexes

- Tasks: `(user_id, status, due_local_date)`, `(user_id, project_id, status, sort_key)`, partial active/not-deleted.
- Search: normalized title/description generated column with Persian normalization and trigram/FTS index; raw text never analytics.
- Reminders: partial `(trigger_at_utc)` where fired/cancelled are null.
- Habit entries: `(habit_id, local_date desc)`.
- Sync changes: `(user_id, sequence)` and retention partition by time/sequence.
- Ledger: `(user_id, product_id, created_at)` plus immutable unique source entry.
- Audit and analytics: time partitions with explicit retention.

## Local Drift additions

Local tables mirror user-owned domain records and add `local_revision`, `server_revision`, `sync_state`, `dirty_fields`, `conflict_id`. `outbox_operations` stores operation UUID/idempotency key, entity, base revision, payload, attempts, next attempt and last safe error code. `notification_schedule` stores Android alarm identity/generation. `app_meta` stores schema version, holiday version, sync cursor and last successful sync.
