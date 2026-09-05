# Security Threat Model

Scope: Android app, API, PostgreSQL, Redis, S3, Myket integration and admin panel. Review is required for each release that changes trust boundaries.

## Assets

Task/habit content, phone numbers, sessions, OTPs, purchase tokens, entitlement ledger, attachments, exports, admin actions, signing keys, Myket access token and analytics consent.

## Trust boundaries

Device storage, Android IPC/notifications, public Internet, edge/API, Redis, PostgreSQL, object storage, Myket server API, OTP provider and admin browser are separate boundaries. Device and client responses are untrusted.

## Threats and controls

| Threat | Control | Verification |
|---|---|---|
| OTP guessing/flooding | normalized +98, hashed challenge, short TTL, per phone/IP/device rate limits, resend cooldown, generic responses | abuse and race tests |
| refresh theft/replay | Android Keystore-backed storage, rotation families, reuse detection, device revoke, short access TTL | replay old refresh test |
| account enumeration | uniform OTP response/timing envelope and masked admin search | API contract test |
| forged premium | backend Myket Verify, product/package match, HMAC token dedupe, append-only ledger | tamper/replay/concurrency tests |
| token leakage | encrypt purchase token, redact logs/errors/admin, never analytics | automated log scan |
| sync overwrite/replay | base revisions, changed fields, idempotency hash, semantic conflict copies | conflict matrix tests |
| SQL/NoSQL injection | DTO allow-list, parameterized ORM, no raw interpolation | SAST and API fuzz |
| attachment abuse | MIME sniff, size/quota, malware hook, opaque key, checksum, short signed URL, no SVG active content | malicious upload suite |
| deep-link spoof | strict host/path allow-list, UUID validation, auth/ownership on destination, no secrets in URL | intent fuzz |
| Android IPC spoof | non-exported components by default, explicit permissions/validation for required receivers | manifest audit |
| notification disclosure | private visibility default and optional hidden titles | lock-screen device test |
| local DB extraction | OS sandbox, backup exclusion for secrets, optional encrypted DB decision based on threat/performance test | rooted-device risk documented |
| admin takeover | phishing-resistant MFA where available, short session, RBAC, CSRF, same-site cookies, IP/risk alert | role and session tests |
| privilege misuse | least privilege, reason-required finance adjustment, dual review above threshold, immutable audit | audit scenario test |
| supply-chain compromise | lockfiles, Dependabot-equivalent scan, SBOM, checksum/review native SDK, signed CI artifacts | CI gate |
| secret exposure | environment secret manager, rotation, no client server token, repository secret scan | pre-commit/CI scan |
| telemetry privacy | event/property allow-list, pseudonymous IDs, consent, retention, no content/phone/file names | schema rejection tests |
| deletion failure | idempotent deletion job, revoke sessions, cascade/anonymize policy, backup expiry disclosure | end-to-end deletion test |
| backup compromise | encrypted backup, separate KMS access, audited restore, retention | restore drill |
| denial of service | edge and route limits, body size, pagination, circuit breaker to providers, queue backpressure | load/chaos test |

## Sensitive logging policy

Never log phone, OTP, access/refresh token, Myket token/order in full, task title/body, note, habit title, attachment name/content, signed URL or export content. Logs use trace ID, opaque user/device hash, allow-listed error code, duration and coarse result.

## Privacy and retention gates

Exact retention durations, subprocessors, legal basis, contact identity and Iranian legal requirements must be approved before production. Persian privacy/terms files are templates only until qualified Iranian counsel signs off.

## Residual risks

- Compromised/rooted devices can observe user-visible content; root detection is not treated as a reliable security boundary.
- SMS OTP is vulnerable to SIM swap; device/session visibility, alerts and reauthentication reduce but do not remove risk.
- Public Myket refund/revocation semantics are incomplete; operational reconciliation is required until a supported status API exists.
- Name/trademark conflict is a launch risk outside technical controls.
