import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from '../auth/auth.module.js';
import {
  EntitlementSnapshotEntity,
  FeatureFlagEntity,
  HolidayDatasetEntity,
  TemplateEntity,
} from '../database/entities.js';
import { ContentController } from './content.controller.js';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([
      FeatureFlagEntity,
      HolidayDatasetEntity,
      TemplateEntity,
      EntitlementSnapshotEntity,
    ]),
  ],
  controllers: [ContentController],
})
export class ContentModule {}
