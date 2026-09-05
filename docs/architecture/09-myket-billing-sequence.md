# Myket Billing Sequence

Verified SDK: [`com.github.myketstore:myket-billing-client:1.19`](https://github.com/myketstore/myket-billing-client/releases/tag/1.19), released 2026-01-05.

Official sources: [Java integration](https://myket.ir/kb/pages/java/), [API reference](https://myket.ir/kb/pages/myket-payment-api-reference/), [server Verify](https://myket.ir/kb/pages/server-to-server-payment-validation-api/), [consume API](https://myket.ir/kb/pages/api-consume/).

## Supported commercial model

Current documentation permits only `inapp` and explicitly disables subscriptions. Production therefore sells `ravaal_premium_30d` as a repeatable consumable 30-day access pass for 990,000 IRR. It does not auto-renew. `ravaal_premium_monthly` remains disabled until Myket supplies documented subscription behavior.

## Purchase sequence

```mermaid
sequenceDiagram
  participant U as User
  participant A as Android app
  participant M as Myket
  participant B as Ravaal API
  participant DB as Ledger
  U->>A: Buy 30-day access
  A->>M: Query SKU details
  M-->>A: Localized title and price
  A->>M: Launch purchase
  M-->>A: Purchase result/token/signature
  A->>B: POST verify with idempotency key
  B->>M: Server Verify using X-Access-Token
  M-->>B: purchaseState/order/product
  B->>DB: Atomic purchase + grant ledger
  DB-->>B: Current entitlement
  B-->>A: Verified entitlement
  B->>M: Consume after durable grant
  A-->>U: Premium active
```

## Rules

- Account is required before purchase; anonymous drafts remain local and are preserved.
- UI displays Myket localized price and the explicit product promise «۳۰ روز، ۹۹٬۰۰۰ تومان، بدون تمدید خودکار».
- Local signature validation is defense in depth only. Premium opens solely from API entitlement.
- Verify endpoint deduplicates using HMAC(token), provider order and request idempotency key.
- Full token is encrypted only where needed for Verify/consume, never logged, returned to admin or sent to analytics.
- Grant and purchase state commit in one serializable transaction. Replays return the original result.
- Consumption occurs after durable grant. Failure queues retry and cannot duplicate entitlement.
- Inventory reconciliation runs on login, restore, app resume after pending and support action.
- Already-owned routes into reconciliation rather than a generic failure.
- Cancel leaves draft and plan unchanged. Pending shows «پرداخت در حال بررسی است» and polls with bounded backoff.
- Myket absent/outdated/unavailable provides install/update/retry actions without blocking back.
- Refund/revocation API semantics are not publicly complete. Finance reconciliation and support can append a reasoned revoke adjustment; automated revocation stays disabled until written semantics exist.
- No Google-style acknowledge call is invented; only documented Myket Verify/consume behavior is used.

## Restore

Owned inventory is queried through Myket, each unknown token is sent to backend, and ledger is reconciled. Consumed historical passes require the account ledger, so restore first authenticates and returns all valid grants independent of one device inventory.

## Test gates

- Package reservation and RSA public key from Myket panel.
- Low-price staging SKU because no public sandbox was documented.
- Success, cancel, unavailable, item unavailable, developer error, generic error, already owned, pending-like interrupted return and consume retry.
- Tampered signature, token/product mismatch, replay, concurrent Verify and backend timeout after charge.
- Reviewer account and Persian instructions in submission notes.
