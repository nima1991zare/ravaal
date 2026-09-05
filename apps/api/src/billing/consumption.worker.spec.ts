import { encrypt } from '../common/crypto.js';
import type { Environment } from '../config/environment.js';
import { DurableJobEntity, PurchaseEntity } from '../database/entities.js';
import { ConsumptionWorker } from './consumption.worker.js';

describe('ConsumptionWorker', () => {
  it('dead-letters a consume job after the bounded eighth attempt', async () => {
    const updates: Array<Record<string, unknown>> = [];
    const job = {
      id: 'job',
      type: 'myket.consume',
      state: 'queued',
      attempts: 7,
      payload: { purchaseId: 'purchase' },
      createdAt: new Date(),
      nextAttemptAt: new Date(),
    };
    const jobs = {
      find: vi.fn().mockResolvedValue([job]),
      update: vi.fn(async (criteria, update) => {
        updates.push(update);
        return {
          affected:
            criteria.id === 'job' || criteria.state === 'processing' ? 1 : 0,
        };
      }),
    };
    const key = Buffer.alloc(32, 9);
    const purchases = {
      findOneBy: vi.fn().mockResolvedValue({
        id: 'purchase',
        productId: 'ravaal_premium_30d',
        tokenCiphertext: encrypt('purchase-token', key),
      }),
    };
    const dataSource = {
      getRepository: vi.fn((target) =>
        target === DurableJobEntity ? jobs : purchases,
      ),
    };
    const worker = new ConsumptionWorker(
      dataSource as never,
      {
        verify: vi.fn(),
        consume: vi.fn().mockRejectedValue(new Error('provider unavailable')),
      },
      { purchaseEncryptionKey: key } as Environment,
    );
    await worker.tick();
    expect(updates).toContainEqual(
      expect.objectContaining({ state: 'dead_letter', attempts: 8 }),
    );
    expect(dataSource.getRepository).toHaveBeenCalledWith(PurchaseEntity);
  });
});
