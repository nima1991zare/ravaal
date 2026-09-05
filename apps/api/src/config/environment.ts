export type Environment = {
  nodeEnv: 'development' | 'staging' | 'production';
  port: number;
  databaseUrl: string;
  databaseSsl: boolean;
  databasePoolSize: number;
  redisUrl: string;
  corsOrigins: string[];
  trustedProxyHops: number;
  globalRateLimit: number;
  jwtAccessSecret: string;
  jwtIssuer: string;
  jwtAudience: string;
  jwtAccessTtl: string;
  accessTtlSeconds: number;
  refreshTtlDays: number;
  adminSessionTtlSeconds: number;
  otpPepper: string;
  purchaseHmacKey: string;
  purchaseEncryptionKey: Buffer;
  exportEncryptionKey: Buffer;
  adminMfaEncryptionKey: Buffer;
  myketBaseUrl: string;
  myketPackageName: string;
  myketServerToken?: string;
  smsProviderUrl?: string;
  smsProviderToken?: string;
  deleteGraceDays: number;
  swaggerEnabled: boolean;
};

function required(name: string): string {
  const value = process.env[name]?.trim();
  if (!value) throw new Error(`Missing required environment variable: ${name}`);
  return value;
}

function secret(name: string, minimum = 32): string {
  const value = required(name);
  if (value.length < minimum)
    throw new Error(`${name} must be at least ${minimum} characters`);
  return value;
}

function integer(
  name: string,
  fallback: number,
  minimum: number,
  maximum: number,
): number {
  const value = Number(process.env[name] ?? fallback);
  if (!Number.isInteger(value) || value < minimum || value > maximum) {
    throw new Error(`${name} must be an integer from ${minimum} to ${maximum}`);
  }
  return value;
}

function key(name: string): Buffer {
  const value = Buffer.from(required(name), 'base64');
  if (value.length !== 32)
    throw new Error(`${name} must be a base64 encoded 32-byte key`);
  return value;
}

function url(name: string, protocols: string[]): URL {
  let value: URL;
  try {
    value = new URL(required(name));
  } catch {
    throw new Error(`${name} must be a valid URL`);
  }
  if (!protocols.includes(value.protocol))
    throw new Error(`${name} must use ${protocols.join(' or ')}`);
  return value;
}

function durationSeconds(value: string): number {
  const match = /^(\d+)(s|m|h)$/.exec(value);
  if (!match) throw new Error('JWT_ACCESS_TTL must use s, m, or h');
  const seconds = Number(match[1]) * ({ s: 1, m: 60, h: 3600 }[match[2]] ?? 0);
  if (seconds < 60 || seconds > 3600)
    throw new Error('JWT_ACCESS_TTL must be between 60 seconds and 1 hour');
  return seconds;
}

export function loadEnvironment(): Environment {
  const nodeEnv = required('NODE_ENV');
  if (!['development', 'staging', 'production'].includes(nodeEnv)) {
    throw new Error(
      'NODE_ENV must explicitly be development, staging, or production',
    );
  }
  const hardened = nodeEnv !== 'development';
  const databaseUrl = url('DATABASE_URL', ['postgres:', 'postgresql:']);
  const redisUrl = url(
    'REDIS_URL',
    hardened ? ['rediss:'] : ['redis:', 'rediss:'],
  );
  const databaseSsl = process.env.DATABASE_SSL === 'true';
  if (hardened && !databaseSsl)
    throw new Error('DATABASE_SSL=true is required outside development');
  if (hardened && databaseUrl.searchParams.get('sslmode') === 'disable')
    throw new Error('DATABASE_URL cannot disable TLS');
  const myketBaseUrl = url(
    'MYKET_API_BASE_URL',
    hardened ? ['https:'] : ['http:', 'https:'],
  );
  const smsProviderUrl = process.env.SMS_PROVIDER_URL?.trim();
  if (smsProviderUrl) {
    const parsed = new URL(smsProviderUrl);
    if (hardened && parsed.protocol !== 'https:')
      throw new Error('SMS_PROVIDER_URL must use HTTPS');
  }
  const myketServerToken = process.env.MYKET_SERVER_TOKEN?.trim();
  const smsProviderToken = process.env.SMS_PROVIDER_TOKEN?.trim();
  const myketPackageName = process.env.MYKET_PACKAGE_NAME?.trim() ?? '';
  if (
    hardened &&
    (!myketServerToken ||
      !myketPackageName ||
      !smsProviderUrl ||
      !smsProviderToken)
  ) {
    throw new Error(
      'Staging/production require complete Myket and SMS provider configuration',
    );
  }
  const corsOrigins = required('CORS_ORIGINS')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  if (!corsOrigins.length || corsOrigins.includes('*'))
    throw new Error('CORS_ORIGINS must be a non-wildcard allow-list');
  if (
    hardened &&
    corsOrigins.some((origin) => new URL(origin).protocol !== 'https:')
  )
    throw new Error('CORS origins must use HTTPS');
  const jwtAccessTtl = process.env.JWT_ACCESS_TTL ?? '15m';
  return {
    nodeEnv: nodeEnv as Environment['nodeEnv'],
    port: integer('PORT', 3000, 1, 65535),
    databaseUrl: databaseUrl.toString(),
    databaseSsl,
    databasePoolSize: integer('DATABASE_POOL_SIZE', 10, 2, 100),
    redisUrl: redisUrl.toString(),
    corsOrigins,
    trustedProxyHops: integer('TRUST_PROXY_HOPS', 0, 0, 3),
    globalRateLimit: integer('GLOBAL_RATE_LIMIT_PER_MINUTE', 120, 10, 5000),
    jwtAccessSecret: secret('JWT_ACCESS_SECRET', 48),
    jwtIssuer: required('JWT_ISSUER'),
    jwtAudience: required('JWT_AUDIENCE'),
    jwtAccessTtl,
    accessTtlSeconds: durationSeconds(jwtAccessTtl),
    refreshTtlDays: integer('REFRESH_TOKEN_TTL_DAYS', 30, 1, 90),
    adminSessionTtlSeconds: integer(
      'ADMIN_SESSION_TTL_SECONDS',
      3600,
      300,
      28800,
    ),
    otpPepper: secret('OTP_PEPPER'),
    purchaseHmacKey: secret('PURCHASE_TOKEN_HMAC_KEY'),
    purchaseEncryptionKey: key('PURCHASE_TOKEN_ENCRYPTION_KEY'),
    exportEncryptionKey: key('EXPORT_ENCRYPTION_KEY'),
    adminMfaEncryptionKey: key('ADMIN_MFA_ENCRYPTION_KEY'),
    myketBaseUrl: myketBaseUrl.toString().replace(/\/$/, ''),
    myketPackageName,
    myketServerToken,
    smsProviderUrl,
    smsProviderToken,
    deleteGraceDays: integer('DELETE_GRACE_DAYS', 7, 0, 30),
    swaggerEnabled:
      process.env.SWAGGER_ENABLED === 'true' && nodeEnv !== 'production',
  };
}

export const ENVIRONMENT = Symbol('ENVIRONMENT');
