import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import { DataSource, Repository } from 'typeorm';
import { encrypt, hmac, sha256 } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import {
  DurableJobEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  IdempotencyKeyEntity,
  JsonObject,
  PurchaseEntity,
} from '../database/entities.js';
import { RestoreDto, VerifyPurchaseDto } from './billing.dto.js';
import { MYKET_CLIENT } from './myket.client.js';
import type { MyketClient } from './myket.client.js';

export type EntitlementResult = {
  productId: string;
  active: boolean;
  startsAt: string;
  endsAt: string;
};

@Injectable()
export class BillingService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(IdempotencyKeyEntity)
    private readonly idempotency: Repository<IdempotencyKeyEntity>,
    @InjectRepository(EntitlementSnapshotEntity)
    private readonly snapshots: Repository<EntitlementSnapshotEntity>,
    @Inject(MYKET_CLIENT) private readonly myket: MyketClient,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  validateKey(key?: string): string {
    if (!key || !/^[A-Za-z0-9_-]{8,128}$/.test(key))
      throw new BadRequestException('IDEMPOTENCY_KEY_REQUIRED');
    return key;
  }

  private result(snapshot: EntitlementSnapshotEntity): EntitlementResult {
    return {
      productId: snapshot.productId,
      active: snapshot.endsAt > new Date(),
      startsAt: snapshot.startsAt.toISOString(),
      endsAt: snapshot.endsAt.toISOString(),
    };
  }

  async entitlement(
    userId: string,
  ): Promise<EntitlementResult | { productId: string; active: false }> {
    const snapshot = await this.snapshots.findOne({
      where: { userId, productId: 'ravaal_premium_30d' },
    });
    return snapshot
      ? this.result(snapshot)
      : { productId: 'ravaal_premium_30d', active: false };
  }

  async verify(
    userId: string,
    dto: VerifyPurchaseDto,
    key: string,
  ): Promise<EntitlementResult> {
    key = this.validateKey(key);
    const requestHash = sha256({
      productId: dto.productId,
      tokenHmac: hmac(dto.purchaseToken, this.env.purchaseHmacKey),
    });
    const replay = await this.idempotency.findOneBy({
      scope: 'billing.verify',
      userId,
      key,
    });
    if (replay) {
      if (replay.requestHash !== requestHash)
        throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
      return replay.response as EntitlementResult;
    }
    const tokenHmac = hmac(dto.purchaseToken, this.env.purchaseHmacKey);
    const result = await this.dataSource.transaction(
      'SERIALIZABLE',
      async (manager) => {
        await manager.query(
          `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
          [`billing.verify:${userId}:${key}`],
        );
        await manager.query(
          `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
          [`billing.token:${tokenHmac}`],
        );
        const duplicateKey = await manager.findOne(IdempotencyKeyEntity, {
          where: { scope: 'billing.verify', userId, key },
        });
        if (duplicateKey) {
          if (duplicateKey.requestHash !== requestHash)
            throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
          return duplicateKey.response as EntitlementResult;
        }
        const verified = await this.myket.verify(
          dto.productId,
          dto.purchaseToken,
        );
        const orderHmac = hmac(verified.orderId, this.env.purchaseHmacKey);
        await manager.query(
          `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
          [`billing.order:${orderHmac}`],
        );
        let purchase = await manager.findOne(PurchaseEntity, {
          where: { tokenHmac },
          lock: { mode: 'pessimistic_write' },
        });
        const duplicateOrder = await manager.findOne(PurchaseEntity, {
          where: { orderHmac },
          lock: { mode: 'pessimistic_write' },
        });
        if (duplicateOrder && duplicateOrder.tokenHmac !== tokenHmac)
          throw new ForbiddenException('PURCHASE_ORDER_ALREADY_CLAIMED');
        let snapshot = await manager.findOne(EntitlementSnapshotEntity, {
          where: { userId, productId: dto.productId },
          lock: { mode: 'pessimistic_write' },
        });
        if (purchase && purchase.userId !== userId)
          throw new ForbiddenException('PURCHASE_ALREADY_CLAIMED');
        if (!purchase) {
          purchase = await manager.save(
            PurchaseEntity,
            manager.create(PurchaseEntity, {
              id: randomUUID(),
              userId,
              provider: 'myket',
              productId: dto.productId,
              tokenHmac,
              orderHmac,
              tokenCiphertext: encrypt(
                dto.purchaseToken,
                this.env.purchaseEncryptionKey,
              ),
              state: 'verified',
              consumptionState:
                verified.consumptionState === 1 ? 'consumed' : 'pending',
              verifiedAt: new Date(),
            }),
          );
          const now = new Date();
          const startsAt =
            snapshot?.endsAt && snapshot.endsAt > now ? snapshot.endsAt : now;
          const endsAt = new Date(startsAt.getTime() + 30 * 86400000);
          const ledger = await manager.save(
            EntitlementLedgerEntity,
            manager.create(EntitlementLedgerEntity, {
              id: randomUUID(),
              userId,
              productId: dto.productId,
              kind: 'grant',
              sourcePurchaseId: purchase.id,
              startsAt,
              endsAt,
              reason: 'verified_myket_purchase',
              actorId: null,
            }),
          );
          if (!snapshot)
            snapshot = manager.create(EntitlementSnapshotEntity, {
              id: randomUUID(),
              userId,
              productId: dto.productId,
            });
          Object.assign(snapshot, {
            startsAt:
              snapshot && snapshot.endsAt > now ? snapshot.startsAt : startsAt,
            endsAt,
            ledgerEntryId: ledger.id,
          });
          snapshot = await manager.save(EntitlementSnapshotEntity, snapshot);
          if (verified.consumptionState === 0)
            await manager.save(
              DurableJobEntity,
              manager.create(DurableJobEntity, {
                id: randomUUID(),
                type: 'myket.consume',
                payload: { purchaseId: purchase.id },
                state: 'queued',
                attempts: 0,
                nextAttemptAt: new Date(),
                lastErrorCode: null,
              }),
            );
        }
        if (!snapshot) throw new ConflictException('ENTITLEMENT_INCONSISTENT');
        const response = this.result(snapshot);
        await manager.save(
          IdempotencyKeyEntity,
          manager.create(IdempotencyKeyEntity, {
            id: randomUUID(),
            scope: 'billing.verify',
            userId,
            key,
            requestHash,
            status: 'completed',
            response: response as unknown as JsonObject,
            expiresAt: new Date(Date.now() + 90 * 86400000),
          }),
        );
        return response;
      },
    );
    const persistedPurchase = await this.dataSource
      .getRepository(PurchaseEntity)
      .findOneBy({ tokenHmac });
    const jobs = this.dataSource.getRepository(DurableJobEntity);
    const consumeJob =
      persistedPurchase?.consumptionState === 'pending'
        ? await jobs.findOneBy({
            type: 'myket.consume',
            state: 'queued',
            payload: { purchaseId: persistedPurchase.id },
          })
        : null;
    const claimed = consumeJob
      ? await jobs.update(
          { id: consumeJob.id, state: 'queued' },
          {
            state: 'processing',
            nextAttemptAt: new Date(Date.now() + 10 * 60_000),
          },
        )
      : null;
    if (persistedPurchase && consumeJob && claimed?.affected)
      try {
        await this.myket.consume(dto.productId, dto.purchaseToken);
        await this.dataSource.transaction(async (manager) => {
          await manager.update(
            PurchaseEntity,
            { tokenHmac },
            { consumptionState: 'consumed' },
          );
          await manager.update(
            DurableJobEntity,
            { id: consumeJob.id, state: 'processing' },
            { state: 'completed' },
          );
        });
      } catch {
        await jobs.update(
          { id: consumeJob.id, state: 'processing' },
          {
            state: 'queued',
            attempts: 1,
            lastErrorCode: 'MYKET_CONSUME_FAILED',
            nextAttemptAt: new Date(Date.now() + 60_000),
          },
        );
      }
    return result;
  }

  async restore(userId: string, dto: RestoreDto, key: string) {
    key = this.validateKey(key);
    const entitlements = [];
    for (let index = 0; index < dto.purchases.length; index += 1) {
      entitlements.push(
        await this.verify(
          userId,
          dto.purchases[index],
          `${sha256(key).slice(0, 32)}_${index}`,
        ),
      );
    }
    return {
      reconciled: entitlements.length,
      entitlement: await this.entitlement(userId),
    };
  }
}
