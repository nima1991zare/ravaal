import {
  Inject,
  Injectable,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { DataSource, In, LessThanOrEqual } from 'typeorm';
import { encrypt, hmac, sha256 } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import {
  AccountRequestEntity,
  ConflictEntity,
  DeviceEntity,
  DurableJobEntity,
  EntitlementLedgerEntity,
  ExportArtifactEntity,
  ExportJobEntity,
  PurchaseEntity,
  SessionEntity,
  SupportTicketEntity,
  SyncChangeEntity,
  SyncRecordEntity,
  UserEntity,
} from '../database/entities.js';

@Injectable()
export class AccountWorker
  implements OnApplicationBootstrap, OnApplicationShutdown
{
  private timer?: NodeJS.Timeout;
  private running = false;
  constructor(
    private readonly dataSource: DataSource,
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
      const repository = this.dataSource.getRepository(DurableJobEntity);
      await repository
        .createQueryBuilder()
        .update()
        .set({ state: 'queued' })
        .where("type IN ('account.export','account.delete')")
        .andWhere("state = 'processing'")
        .andWhere('next_attempt_at <= :now', { now: new Date() })
        .execute();
      const jobs = await repository.find({
        where: [
          {
            type: 'account.export',
            state: 'queued',
            nextAttemptAt: LessThanOrEqual(new Date()),
          },
          {
            type: 'account.delete',
            state: 'queued',
            nextAttemptAt: LessThanOrEqual(new Date()),
          },
        ],
        order: { createdAt: 'ASC' },
        take: 5,
      });
      for (const job of jobs) {
        const claim = await repository.update(
          { id: job.id, state: 'queued' },
          {
            state: 'processing',
            nextAttemptAt: new Date(Date.now() + 10 * 60_000),
          },
        );
        if (!claim.affected) continue;
        try {
          if (job.type === 'account.export') await this.createExport(job);
          else await this.deleteAccount(job);
          await repository.update(
            { id: job.id, state: 'processing' },
            { state: 'completed', lastErrorCode: null },
          );
        } catch {
          const attempts = job.attempts + 1;
          if (
            job.type === 'account.export' &&
            typeof job.payload.exportJobId === 'string'
          ) {
            await this.dataSource.getRepository(ExportJobEntity).update(
              { id: job.payload.exportJobId },
              {
                state: attempts >= 5 ? 'dead_letter' : 'failed',
                failureCode: 'EXPORT_GENERATION_FAILED',
              },
            );
          }
          await repository.update(
            { id: job.id, state: 'processing' },
            {
              state: attempts >= 5 ? 'dead_letter' : 'queued',
              attempts,
              lastErrorCode: 'ACCOUNT_JOB_FAILED',
              nextAttemptAt: new Date(
                Date.now() + Math.min(3600, 2 ** attempts * 30) * 1000,
              ),
            },
          );
        }
      }
    } finally {
      this.running = false;
    }
  }

  private async createExport(job: DurableJobEntity): Promise<void> {
    const requestId = job.payload.requestId;
    const exportJobId = job.payload.exportJobId;
    if (typeof requestId !== 'string' || typeof exportJobId !== 'string')
      throw new Error('INVALID_JOB');
    const request = await this.dataSource
      .getRepository(AccountRequestEntity)
      .findOneBy({ id: requestId });
    if (!request || request.type !== 'export')
      throw new Error('INVALID_REQUEST');
    const userId = request.userId;
    const [user, records, purchases, ledger, tickets] = await Promise.all([
      this.dataSource.getRepository(UserEntity).findOneByOrFail({ id: userId }),
      this.dataSource
        .getRepository(SyncRecordEntity)
        .find({ where: { userId } }),
      this.dataSource.getRepository(PurchaseEntity).find({
        where: { userId },
        select: {
          id: true,
          provider: true,
          productId: true,
          state: true,
          consumptionState: true,
          verifiedAt: true,
          createdAt: true,
        },
      }),
      this.dataSource
        .getRepository(EntitlementLedgerEntity)
        .find({ where: { userId } }),
      this.dataSource
        .getRepository(SupportTicketEntity)
        .find({ where: { userId } }),
    ]);
    const content = JSON.stringify({
      exportedAt: new Date().toISOString(),
      user: { id: user.id, phone: user.phoneE164, status: user.status },
      records,
      purchases,
      ledger,
      tickets,
    });
    if (Buffer.byteLength(content) > 10 * 1024 * 1024)
      throw new Error('EXPORT_TOO_LARGE');
    await this.dataSource.transaction(async (manager) => {
      await manager.save(
        ExportArtifactEntity,
        manager.create(ExportArtifactEntity, {
          id: randomUUID(),
          jobId: exportJobId,
          ciphertext: encrypt(content, this.env.exportEncryptionKey),
          checksum: sha256(content),
        }),
      );
      await manager.update(
        ExportJobEntity,
        { id: exportJobId, userId },
        {
          state: 'completed',
          expiresAt: new Date(Date.now() + 24 * 60 * 60_000),
        },
      );
      await manager.update(
        AccountRequestEntity,
        { id: requestId },
        { state: 'completed' },
      );
    });
  }

  private async deleteAccount(job: DurableJobEntity): Promise<void> {
    const requestId = job.payload.requestId;
    if (typeof requestId !== 'string') throw new Error('INVALID_JOB');
    await this.dataSource.transaction('SERIALIZABLE', async (manager) => {
      const request = await manager.findOne(AccountRequestEntity, {
        where: { id: requestId },
        lock: { mode: 'pessimistic_write' },
      });
      if (
        !request ||
        request.type !== 'delete' ||
        !request.executeAfter ||
        request.executeAfter > new Date()
      )
        throw new Error('DELETE_NOT_DUE');
      await manager.delete(ConflictEntity, { userId: request.userId });
      await manager.delete(SyncRecordEntity, { userId: request.userId });
      await manager.delete(SyncChangeEntity, { userId: request.userId });
      await manager.delete(SupportTicketEntity, { userId: request.userId });
      const exports = await manager.findBy(ExportJobEntity, {
        userId: request.userId,
      });
      if (exports.length)
        await manager.delete(ExportArtifactEntity, {
          jobId: In(exports.map((item) => item.id)),
        });
      await manager.delete(ExportJobEntity, { userId: request.userId });
      await manager.delete(SessionEntity, { userId: request.userId });
      await manager.delete(DeviceEntity, { userId: request.userId });
      await manager.update(
        UserEntity,
        { id: request.userId },
        {
          phoneE164: `deleted:${hmac(request.userId, this.env.otpPepper)}`,
          status: 'deleted',
          deleteAfter: null,
        },
      );
      request.state = 'completed';
      request.reason = null;
      await manager.save(AccountRequestEntity, request);
    });
  }
}
