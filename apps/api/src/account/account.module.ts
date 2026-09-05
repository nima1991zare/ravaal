import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from '../auth/auth.module.js';
import {
  AccountRequestEntity,
  DurableJobEntity,
  ExportJobEntity,
  ExportArtifactEntity,
  SessionEntity,
  SupportTicketEntity,
  UserEntity,
} from '../database/entities.js';
import { AccountController } from './account.controller.js';
import { AccountService } from './account.service.js';
import { AccountWorker } from './account.worker.js';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([
      AccountRequestEntity,
      ExportJobEntity,
      ExportArtifactEntity,
      DurableJobEntity,
      UserEntity,
      SessionEntity,
      SupportTicketEntity,
    ]),
  ],
  controllers: [AccountController],
  providers: [AccountService, AccountWorker],
})
export class AccountModule {}
