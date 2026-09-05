import {
  Controller,
  Get,
  Inject,
  ServiceUnavailableException,
} from '@nestjs/common';
import { DataSource } from 'typeorm';
import type { Redis } from 'ioredis';
import { Public } from '../common/security.js';
import { SkipRateLimit } from '../common/rate-limit.js';
import { REDIS } from '../database/database.module.js';

@Controller('health')
export class HealthController {
  constructor(
    private readonly dataSource: DataSource,
    @Inject(REDIS) private readonly redis: Redis,
  ) {}

  @Public() @SkipRateLimit() @Get('live') live() {
    return { status: 'ok' };
  }

  @Public()
  @Get('ready')
  async ready() {
    try {
      await Promise.all([this.dataSource.query('SELECT 1'), this.redis.ping()]);
      return { status: 'ready', checks: { postgres: 'up', redis: 'up' } };
    } catch {
      throw new ServiceUnavailableException({
        status: 'not_ready',
        checks: { dependencies: 'down' },
      });
    }
  }
}
