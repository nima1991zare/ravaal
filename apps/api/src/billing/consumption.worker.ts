import {
  Inject,
  Injectable,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { DataSource, LessThanOrEqual } from 'typeorm';
import { decrypt } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { DurableJobEntity, PurchaseEntity } from '../database/entities.js';
import { MYKET_CLIENT } from './myket.client.js';
import type { MyketClient } from './myket.client.js';

@Injectable()
export class ConsumptionWorker
  implements OnApplicationBootstrap, OnApplicationShutdown
{
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(
    private readonly dataSource: DataSource,
    @Inject(MYKET_CLIENT) private readonly myket: MyketClient,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  onApplicationBootstrap(): void {
    this.timer = setInterval(
      () => void this.tick().catch(() => undefined),
      30_000,
    );
    this.timer.unref();
  }

  onApplicationShutdown(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async tick(): Promise<void> {
    if (this.running) return;
    this.running = true;
    try {
      await this.dataSource.getRepository(DurableJobEntity).update(
        {
          type: 'myket.consume',
          state: 'processing',
          nextAttemptAt: LessThanOrEqual(new Date()),
        },
        { state: 'queued' },
      );
      const jobs = await this.dataSource.getRepository(DurableJobEntity).find({
        where: {
          type: 'myket.consume',
          state: 'queued',
          nextAttemptAt: LessThanOrEqual(new Date()),
        },
        order: { createdAt: 'ASC' },
        take: 10,
      });
      for (const job of jobs) {
        const claimed = await this.dataSource
          .getRepository(DurableJobEntity)
          .update(
            { id: job.id, state: 'queued' },
            {
              state: 'processing',
              nextAttemptAt: new Date(Date.now() + 10 * 60_000),
            },
          );
        if (claimed.affected) await this.consume(job);
      }
    } finally {
      this.running = false;
    }
  }

  private async consume(job: DurableJobEntity): Promise<void> {
    const purchaseId = job.payload.purchaseId;
    if (typeof purchaseId !== 'string') {
      await this.dataSource
        .getRepository(DurableJobEntity)
        .update(
          { id: job.id, state: 'processing' },
          { state: 'dead_letter', lastErrorCode: 'INVALID_JOB_PAYLOAD' },
        );
      return;
    }
    const purchase = await this.dataSource
      .getRepository(PurchaseEntity)
      .findOneBy({ id: purchaseId });
    if (!purchase) {
      await this.dataSource
        .getRepository(DurableJobEntity)
        .update(
          { id: job.id, state: 'processing' },
          { state: 'dead_letter', lastErrorCode: 'PURCHASE_NOT_FOUND' },
        );
      return;
    }
    try {
      await this.myket.consume(
        purchase.productId,
        decrypt(purchase.tokenCiphertext, this.env.purchaseEncryptionKey),
      );
      await this.dataSource.transaction(async (manager) => {
        await manager.update(
          PurchaseEntity,
          { id: purchase.id },
          { consumptionState: 'consumed' },
        );
        await manager.update(
          DurableJobEntity,
          { id: job.id, state: 'processing' },
          { state: 'completed' },
        );
      });
    } catch {
      const attempts = job.attempts + 1;
      await this.dataSource.getRepository(DurableJobEntity).update(
        { id: job.id, state: 'processing' },
        {
          state: attempts >= 8 ? 'dead_letter' : 'queued',
          attempts,
          nextAttemptAt: new Date(
            Date.now() + Math.min(3600, 2 ** attempts * 30) * 1000,
          ),
          lastErrorCode: 'MYKET_CONSUME_FAILED',
        },
      );
    }
  }
}
