# Technical Architecture

## Monorepo

```text
apps/mobile       Flutter + Riverpod + GoRouter + Drift
apps/api          NestJS + PostgreSQL + Redis + S3
apps/admin        Next.js + server-side RBAC
packages/contracts  OpenAPI-generated DTO clients and shared event names
infra             Docker Compose, deployment examples, monitoring
docs              product, architecture, security, QA and release evidence
```

## Mobile boundaries

```text
presentation -> application/use-cases -> domain
                       |
                 repository ports
                       |
        local Drift / remote API / Android platform
```

- Feature-first modules own UI, use-cases, repository interfaces and data adapters.
- Drift is the source of truth displayed by UI. Network responses are committed to Drift before providers update.
- Every local mutation writes domain data and outbox operation in one SQLite transaction.
- Riverpod providers expose immutable query states and scoped commands; widgets do not call HTTP/SQL directly.
- GoRouter uses canonical typed routes and `StatefulShellRoute` for tab state.
- Android native Kotlin owns AlarmManager receivers, boot/update/time-change recovery, foreground focus service, Myket Billing Client and widget/shortcut entry points.
- Flutter communicates through typed Method/Event Channels with versioned payloads and bounded error codes.

## Backend boundaries

Nest modules: auth, users, devices, sessions, billing, entitlement, sync, attachments, export, analytics, admin, holidays, templates, support and health.

- Controllers validate DTOs and authorize; services own transactions; repositories own parameterized ORM access.
- PostgreSQL is authoritative for cloud data and ledger. Redis stores hashed OTP challenges, distributed rate limits, short jobs and locks, never durable entitlement.
- S3 stores encrypted attachments/exports under opaque keys; clients receive short-lived signed URLs after authorization.
- Outbound jobs use a durable PostgreSQL job/outbox record with Redis-backed workers; Redis loss cannot lose business events.
- OpenAPI is generated in CI and breaking schema changes fail compatibility checks.

## Environments

| Property | Development | Staging | Production |
|---|---|---|---|
| API/domain | localhost | isolated staging domain | production domain |
| Database/Redis/S3 | Docker local | isolated managed resources | isolated HA resources |
| OTP | explicit development code in console-only local adapter | provider test route | provider production route |
| Billing | disabled adapter/local contract test | low-value Myket product and reviewer account | production Myket product |
| Analytics | local sink | staging project | production project |
| Secrets | `.env`, ignored | secret manager | secret manager + rotation |

Production build cannot select development adapters at runtime. Flavor, application ID suffix, API certificate host allow-list and feature flags are compile/release signed.

## Availability and performance

- Startup renders local Today after migrations; authentication/sync are non-blocking.
- List queries are indexed and paginated; exports, PDF and recurrence expansion run off the UI isolate.
- API idempotency is required for sync, purchase verify, export and delete requests.
- Health endpoints split liveness and readiness; structured logs contain trace IDs but no personal content.
- Backup is encrypted, restore-tested and measured with RPO/RTO approved before production.

## Feature flags

Flags have `key`, environment, enabled percentage, minimum/maximum version, entitlement requirement and kill-switch. Security/payment enforcement remains server-side even if UI flag cache is stale. Unknown flags default off.
