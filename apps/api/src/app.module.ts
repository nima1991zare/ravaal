import { Module } from '@nestjs/common';
import { APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { AccountModule } from './account/account.module.js';
import { AdminModule } from './admin/admin.module.js';
import { AuthModule } from './auth/auth.module.js';
import { BillingModule } from './billing/billing.module.js';
import {
  RequestLoggingInterceptor,
  StructuredLogger,
} from './common/logging.js';
import { AppRateLimitGuard } from './common/rate-limit.js';
import { EnvironmentModule } from './config/environment.module.js';
import { ContentModule } from './content/content.module.js';
import { DatabaseModule } from './database/database.module.js';
import { HealthModule } from './health/health.module.js';
import { SyncModule } from './sync/sync.module.js';

@Module({
  imports: [
    EnvironmentModule,
    DatabaseModule,
    AuthModule,
    BillingModule,
    SyncModule,
    AccountModule,
    ContentModule,
    AdminModule,
    HealthModule,
  ],
  providers: [
    StructuredLogger,
    { provide: APP_GUARD, useClass: AppRateLimitGuard },
    { provide: APP_INTERCEPTOR, useClass: RequestLoggingInterceptor },
  ],
})
export class AppModule {}
