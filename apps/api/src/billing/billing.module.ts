import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from '../auth/auth.module.js';
import {
  DurableJobEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  IdempotencyKeyEntity,
  PurchaseEntity,
} from '../database/entities.js';
import { BillingController } from './billing.controller.js';
import { BillingService } from './billing.service.js';
import { MYKET_CLIENT, OfficialMyketClient } from './myket.client.js';
import { ConsumptionWorker } from './consumption.worker.js';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([
      PurchaseEntity,
      EntitlementLedgerEntity,
      EntitlementSnapshotEntity,
      IdempotencyKeyEntity,
      DurableJobEntity,
    ]),
  ],
  controllers: [BillingController],
  providers: [
    BillingService,
    ConsumptionWorker,
    OfficialMyketClient,
    { provide: MYKET_CLIENT, useExisting: OfficialMyketClient },
  ],
  exports: [BillingService, MYKET_CLIENT],
})
export class BillingModule {}
