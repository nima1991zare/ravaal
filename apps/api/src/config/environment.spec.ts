import { loadEnvironment } from './environment.js';

const valid = {
  NODE_ENV: 'development',
  PORT: '3000',
  DATABASE_URL: 'postgresql://localhost/ravaal',
  DATABASE_SSL: 'false',
  REDIS_URL: 'redis://localhost:6379',
  CORS_ORIGINS: 'http://localhost:3001',
  JWT_ACCESS_SECRET: 'j'.repeat(48),
  JWT_ISSUER: 'ravaal-api',
  JWT_AUDIENCE: 'ravaal-mobile',
  OTP_PEPPER: 'o'.repeat(32),
  PURCHASE_TOKEN_HMAC_KEY: 'h'.repeat(32),
  PURCHASE_TOKEN_ENCRYPTION_KEY: Buffer.alloc(32, 1).toString('base64'),
  EXPORT_ENCRYPTION_KEY: Buffer.alloc(32, 2).toString('base64'),
  ADMIN_MFA_ENCRYPTION_KEY: Buffer.alloc(32, 3).toString('base64'),
  MYKET_API_BASE_URL: 'https://developer.myket.ir/api',
};

describe('loadEnvironment', () => {
  const original = process.env;
  beforeEach(() => {
    process.env = { ...valid };
  });
  afterAll(() => {
    process.env = original;
  });

  it('requires an explicit known NODE_ENV', () => {
    delete process.env.NODE_ENV;
    expect(() => loadEnvironment()).toThrow('NODE_ENV');
    process.env.NODE_ENV = 'test';
    expect(() => loadEnvironment()).toThrow('NODE_ENV');
  });

  it('validates ranges', () => {
    process.env.PORT = '70000';
    expect(() => loadEnvironment()).toThrow('PORT');
  });

  it('requires TLS and providers in staging', () => {
    process.env.NODE_ENV = 'staging';
    expect(() => loadEnvironment()).toThrow('REDIS_URL');
    process.env.REDIS_URL = 'rediss://redis.example';
    expect(() => loadEnvironment()).toThrow('DATABASE_SSL');
    process.env.DATABASE_SSL = 'true';
    expect(() => loadEnvironment()).toThrow('Myket');
  });

  it('parses a valid development environment', () => {
    expect(loadEnvironment()).toMatchObject({
      nodeEnv: 'development',
      accessTtlSeconds: 900,
      databasePoolSize: 10,
    });
  });
});
