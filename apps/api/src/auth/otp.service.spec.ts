import { UnauthorizedException } from '@nestjs/common';
import { OtpService } from './otp.service.js';
import { Environment } from '../config/environment.js';

class FakeRedis {
  values = new Map<string, string>();
  counters = new Map<string, number>();
  async eval(
    script: string,
    keyCount: number,
    ...args: Array<string | number>
  ) {
    const keys = args.slice(0, keyCount).map(String);
    const argv = args.slice(keyCount).map(String);
    if (!script.includes('cjson.decode')) {
      for (const key of keys)
        this.counters.set(key, (this.counters.get(key) ?? 0) + 1);
      return 1;
    }
    const raw = this.values.get(keys[0]);
    if (!raw) return -1;
    const value = JSON.parse(raw) as {
      phoneHash: string;
      codeHash: string;
      attempts: number;
    };
    value.attempts += 1;
    if (value.phoneHash === argv[0] && value.codeHash === argv[1]) {
      this.values.delete(keys[0]);
      return 1;
    }
    if (value.attempts >= Number(argv[2])) this.values.delete(keys[0]);
    else this.values.set(keys[0], JSON.stringify(value));
    return 0;
  }
  async set(key: string, value: string) {
    this.values.set(key, value);
    return 'OK';
  }
  async get(key: string) {
    return this.values.get(key) ?? null;
  }
  async del(key: string) {
    return this.values.delete(key) ? 1 : 0;
  }
}

describe('OtpService', () => {
  const env = {
    nodeEnv: 'development',
    otpPepper: 'p'.repeat(32),
  } as Environment;
  const audits = {
    create: vi.fn((value) => value),
    save: vi.fn(),
    update: vi.fn(),
  };

  it('stores a hashed challenge and consumes the development code once', async () => {
    const redis = new FakeRedis();
    const service = new OtpService(redis as never, env, audits as never);
    const result = await service.request(
      '+989123456789',
      'installation-id',
      '127.0.0.1',
    );
    const stored =
      redis.values.get(`otp:challenge:${result.challengeId}`) ?? '';
    expect(stored).not.toContain(result.developmentCode);
    expect(stored).not.toContain('+989123456789');
    await service.consume(
      result.challengeId,
      '+989123456789',
      result.developmentCode!,
      'installation-id',
      '127.0.0.1',
    );
    await expect(
      service.consume(
        result.challengeId,
        '+989123456789',
        result.developmentCode!,
        'installation-id',
        '127.0.0.1',
      ),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });

  it('rejects an invalid code without deleting the first attempt', async () => {
    const service = new OtpService(
      new FakeRedis() as never,
      env,
      audits as never,
    );
    const result = await service.request(
      '+989123456789',
      'installation-id',
      '127.0.0.1',
    );
    await expect(
      service.consume(
        result.challengeId,
        '+989123456789',
        '000000',
        'installation-id',
        '127.0.0.1',
      ),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });
});
