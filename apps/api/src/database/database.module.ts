import {
  Global,
  Inject,
  Injectable,
  Module,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Redis } from 'ioredis';
import { ENVIRONMENT, Environment } from '../config/environment.js';
import { ENTITIES } from './entities.js';

export const REDIS = Symbol('REDIS');

@Injectable()
class RedisLifecycle implements OnApplicationBootstrap, OnApplicationShutdown {
  constructor(@Inject(REDIS) private readonly redis: Redis) {}
  async onApplicationBootstrap() {
    if (this.redis.status === 'wait') await this.redis.connect();
  }
  async onApplicationShutdown() {
    if (this.redis.status !== 'end') await this.redis.quit();
  }
}

@Global()
@Module({
  imports: [
    TypeOrmModule.forRootAsync({
      inject: [ENVIRONMENT],
      useFactory: (env: Environment) => ({
        type: 'postgres',
        url: env.databaseUrl,
        entities: ENTITIES,
        synchronize: false,
        migrationsRun: false,
        ssl: env.databaseSsl ? { rejectUnauthorized: true } : false,
        extra: { max: env.databasePoolSize },
      }),
    }),
  ],
  providers: [
    {
      provide: REDIS,
      inject: [ENVIRONMENT],
      useFactory: (env: Environment) =>
        new Redis(env.redisUrl, {
          lazyConnect: true,
          enableOfflineQueue: false,
          maxRetriesPerRequest: 1,
        }),
    },
    RedisLifecycle,
  ],
  exports: [REDIS],
})
export class DatabaseModule {}
