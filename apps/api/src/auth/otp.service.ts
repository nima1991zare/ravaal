import {
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import type { Redis } from 'ioredis';
import { randomInt, randomUUID } from 'node:crypto';
import { Repository } from 'typeorm';
import { hmac } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { REDIS } from '../database/database.module.js';
import { OtpChallengeEntity } from '../database/entities.js';

type StoredChallenge = {
  codeHash: string;
  phoneHash: string;
  attempts: number;
};

const REQUEST_RATE_SCRIPT = `
for i=1,#KEYS do
  local n=redis.call('INCR',KEYS[i])
  if n==1 then redis.call('EXPIRE',KEYS[i],ARGV[i*2]) end
  if n>tonumber(ARGV[i*2-1]) then return 0 end
end
return 1`;

const VERIFY_SCRIPT = `
for i=2,#KEYS do
  local n=redis.call('INCR',KEYS[i])
  if n==1 then redis.call('EXPIRE',KEYS[i],300) end
  if n>tonumber(ARGV[i+2]) then return -2 end
end
local raw=redis.call('GET',KEYS[1])
if not raw then return -1 end
local ok,value=pcall(cjson.decode,raw)
if not ok then redis.call('DEL',KEYS[1]); return -1 end
value.attempts=(value.attempts or 0)+1
if value.phoneHash==ARGV[1] and value.codeHash==ARGV[2] then redis.call('DEL',KEYS[1]); return 1 end
if value.attempts>=tonumber(ARGV[3]) then redis.call('DEL',KEYS[1])
else redis.call('SET',KEYS[1],cjson.encode(value),'KEEPTTL') end
return 0`;

@Injectable()
export class OtpService {
  constructor(
    @Inject(REDIS) private readonly redis: Redis,
    @Inject(ENVIRONMENT) private readonly env: Environment,
    @InjectRepository(OtpChallengeEntity)
    private readonly audits: Repository<OtpChallengeEntity>,
  ) {}

  private opaque(value: string): string {
    return hmac(value, this.env.otpPepper);
  }

  private async rateLimit(
    keys: Array<[string, number, number]>,
  ): Promise<void> {
    const result = await this.redis.eval(
      REQUEST_RATE_SCRIPT,
      keys.length,
      ...keys.map(([key]) => key),
      ...keys.flatMap(([, max, window]) => [max, window]),
    );
    if (Number(result) !== 1)
      throw new HttpException('OTP_RATE_LIMITED', HttpStatus.TOO_MANY_REQUESTS);
  }

  async request(
    phone: string,
    device: string,
    ip: string,
  ): Promise<{
    challengeId: string;
    retryAfterSeconds: number;
    developmentCode?: string;
  }> {
    const phoneHash = this.opaque(phone);
    const deviceHash = this.opaque(device);
    await this.rateLimit([
      [`otp:rate:phone:${phoneHash}`, 5, 3600],
      [`otp:rate:device:${deviceHash}`, 8, 3600],
      [`otp:rate:ip:${this.opaque(ip)}`, 20, 3600],
      [`otp:cooldown:${phoneHash}`, 1, 60],
    ]);
    const code = randomInt(100000, 1000000).toString();
    const challengeId = randomUUID();
    const stored: StoredChallenge = {
      codeHash: this.opaque(`${challengeId}:${code}`),
      phoneHash,
      attempts: 0,
    };
    await this.redis.set(
      `otp:challenge:${challengeId}`,
      JSON.stringify(stored),
      'EX',
      300,
    );
    try {
      await this.send(phone, code);
    } catch {
      await this.redis.del(`otp:challenge:${challengeId}`);
      throw new ServiceUnavailableException('OTP_DELIVERY_UNAVAILABLE');
    }
    await this.audits.save(
      this.audits.create({
        id: challengeId,
        phoneHash,
        deviceHash,
        outcome: 'requested',
        verifiedAt: null,
      }),
    );
    return {
      challengeId,
      retryAfterSeconds: 60,
      ...(this.env.nodeEnv === 'development' ? { developmentCode: code } : {}),
    };
  }

  private async send(phone: string, code: string): Promise<void> {
    if (this.env.nodeEnv === 'development') return;
    if (!this.env.smsProviderUrl || !this.env.smsProviderToken)
      throw new Error('SMS_NOT_CONFIGURED');
    const response = await fetch(this.env.smsProviderUrl, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${this.env.smsProviderToken}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({ recipient: phone, code }),
      signal: AbortSignal.timeout(5000),
    });
    if (!response.ok) throw new Error('SMS_REJECTED');
  }

  async consume(
    challengeId: string,
    phone: string,
    code: string,
    device: string,
    ip: string,
  ): Promise<void> {
    const phoneHash = this.opaque(phone);
    const result = Number(
      await this.redis.eval(
        VERIFY_SCRIPT,
        5,
        `otp:challenge:${challengeId}`,
        `otp:verify:challenge:${challengeId}`,
        `otp:verify:phone:${phoneHash}`,
        `otp:verify:device:${this.opaque(device)}`,
        `otp:verify:ip:${this.opaque(ip)}`,
        phoneHash,
        this.opaque(`${challengeId}:${code}`),
        5,
        8,
        10,
        10,
        30,
      ),
    );
    if (result === -2)
      throw new HttpException('OTP_RATE_LIMITED', HttpStatus.TOO_MANY_REQUESTS);
    if (result !== 1) throw new UnauthorizedException('OTP_INVALID_OR_EXPIRED');
    await this.audits.update(
      { id: challengeId },
      { outcome: 'verified', verifiedAt: new Date() },
    );
  }
}
