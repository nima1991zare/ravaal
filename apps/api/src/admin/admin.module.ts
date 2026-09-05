import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from '../auth/auth.module.js';
import {
  AdminUserEntity,
  AdminSessionEntity,
  AdminIdempotencyEntity,
  AuditEventEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  ExportJobEntity,
  FeatureFlagEntity,
  HolidayDatasetEntity,
  PurchaseEntity,
  SupportTicketEntity,
  TemplateEntity,
  UserEntity,
  MinimumVersionEntity,
  CampaignEntity,
  DurableJobEntity,
} from '../database/entities.js';
import { AdminController } from './admin.controller.js';
import { AdminService } from './admin.service.js';
import { AdminAuthController } from './admin-auth.controller.js';
import { AdminAuthService } from './admin-auth.service.js';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([
      AdminUserEntity,
      AdminSessionEntity,
      AdminIdempotencyEntity,
      AuditEventEntity,
      UserEntity,
      PurchaseEntity,
      EntitlementLedgerEntity,
      EntitlementSnapshotEntity,
      FeatureFlagEntity,
      HolidayDatasetEntity,
      TemplateEntity,
      SupportTicketEntity,
      ExportJobEntity,
      MinimumVersionEntity,
      CampaignEntity,
      DurableJobEntity,
    ]),
  ],
  controllers: [AdminController, AdminAuthController],
  providers: [AdminService, AdminAuthService],
})
export class AdminModule {}
