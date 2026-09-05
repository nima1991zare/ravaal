import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Redis } from 'ioredis';
import { hmac } from './crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { REDIS } from '../database/database.module.js';

export const SkipRateLimit = () => SetMetadata('skipRateLimit', true);

@Injectable()
export class AppRateLimitGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    @Inject(REDIS) private readonly redis: Redis,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    if (
      this.reflector.getAllAndOverride<boolean>('skipRateLimit', [
        context.getHandler(),
        context.getClass(),
      ])
    )
      return true;
    const request = context
      .switchToHttp()
      .getRequest<{ ip: string; method: string }>();
    const route = `${context.getClass().name}:${context.getHandler().name}:${request.method}`;
    const key = `http:rate:${hmac(request.ip || 'unknown', this.env.otpPepper)}:${route}`;
    const count = Number(
      await this.redis.eval(
        `local n=redis.call('INCR',KEYS[1]); if n==1 then redis.call('EXPIRE',KEYS[1],60) end; return n`,
        1,
        key,
      ),
    );
    if (count > this.env.globalRateLimit)
      throw new HttpException('RATE_LIMITED', HttpStatus.TOO_MANY_REQUESTS);
    return true;
  }
}
