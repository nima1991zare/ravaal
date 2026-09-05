import type { Environment } from '../config/environment.js';
import {
  DurableJobEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  IdempotencyKeyEntity,
  PurchaseEntity,
} from '../database/entities.js';
import { BillingService } from './billing.service.js';

describe('BillingService', () => {
  it('commits purchase, ledger, snapshot, idempotency, and durable consume job', async () => {
    const saved: Array<{ target: unknown; value: Record<string, unknown> }> =
      [];
    const expiredEnd = new Date(Date.now() - 86400000);
    const manager = {
      query: vi.fn(),
      findOne: vi.fn(async (target) =>
        target === EntitlementSnapshotEntity
          ? {
              id: 'snapshot',
              userId: 'user',
              productId: 'ravaal_premium_30d',
              startsAt: new Date(0),
              endsAt: expiredEnd,
            }
          : null,
      ),
      create: vi.fn((_target, value) => value),
      save: vi.fn(async (target, value) => {
        saved.push({ target, value });
        return value;
      }),
    };
    const purchaseRepository = {
      update: vi.fn(),
      findOneBy: vi
        .fn()
        .mockResolvedValue({ id: 'purchase-id', consumptionState: 'pending' }),
    };
    const durableRepository = {
      findOneBy: vi.fn().mockResolvedValue({ id: 'consume-job' }),
      update: vi.fn().mockResolvedValue({ affected: 1 }),
    };
    const dataSource = {
      transaction: vi.fn(async (levelOrCallback, maybeCallback) =>
        (maybeCallback ?? levelOrCallback)(manager),
      ),
      getRepository: vi.fn((target) =>
        target === PurchaseEntity ? purchaseRepository : durableRepository,
      ),
    };
    const idempotency = { findOneBy: vi.fn().mockResolvedValue(null) };
    const snapshots = { findOne: vi.fn() };
    const myket = {
      verify: vi.fn().mockResolvedValue({
        purchaseState: 0,
        consumptionState: 0,
        productId: 'ravaal_premium_30d',
        packageName: 'ir.example.app',
        orderId: 'provider-order',
      }),
      consume: vi.fn().mockResolvedValue(undefined),
    };
    const service = new BillingService(
      dataSource as never,
      idempotency as never,
      snapshots as never,
      myket,
      {
        purchaseHmacKey: 'h'.repeat(32),
        purchaseEncryptionKey: Buffer.alloc(32, 7),
      } as Environment,
    );

    const result = await service.verify(
      '20c88d44-4b5d-4c67-9241-d70ac78a246b',
      {
        productId: 'ravaal_premium_30d',
        purchaseToken: 'secret-purchase-token',
      },
      'billing_request_1',
    );

    expect(result.active).toBe(true);
    expect(myket.verify).toHaveBeenCalledOnce();
    expect(manager.query).toHaveBeenCalledTimes(3);
    expect(myket.consume).toHaveBeenCalledOnce();
    expect(saved.map(({ target }) => target)).toEqual(
      expect.arrayContaining([
        PurchaseEntity,
        EntitlementLedgerEntity,
        EntitlementSnapshotEntity,
        DurableJobEntity,
        IdempotencyKeyEntity,
      ]),
    );
    const purchase = saved.find(
      ({ target }) => target === PurchaseEntity,
    )!.value;
    expect(purchase.tokenCiphertext).not.toContain('secret-purchase-token');
    expect(purchase).not.toHaveProperty('purchaseToken');
    const snapshot = saved.find(
      ({ target }) => target === EntitlementSnapshotEntity,
    )!.value;
    expect((snapshot.startsAt as Date).getTime()).toBeGreaterThan(
      expiredEnd.getTime(),
    );
  });
});
