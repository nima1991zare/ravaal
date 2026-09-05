import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from '../auth/auth.module.js';
import {
  ConflictEntity,
  IdempotencyKeyEntity,
  SyncChangeEntity,
  SyncRecordEntity,
} from '../database/entities.js';
import { SyncController } from './sync.controller.js';
import { SyncService } from './sync.service.js';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([
      SyncRecordEntity,
      SyncChangeEntity,
      ConflictEntity,
      IdempotencyKeyEntity,
    ]),
  ],
  controllers: [SyncController],
  providers: [SyncService],
})
export class SyncModule {}
