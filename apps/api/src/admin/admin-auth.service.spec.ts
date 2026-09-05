import { hash } from 'argon2';
import { encrypt } from '../common/crypto.js';
import { AdminAuthService } from './admin-auth.service.js';

describe('AdminAuthService', () => {
  it('creates a separate opaque admin session only after password and current TOTP proof', async () => {
    const passwordHash = await hash('strong-password');
    vi.useFakeTimers();
    vi.setSystemTime(59_000);
    const key = Buffer.alloc(32, 4);
    const admins = {
      findOneBy: vi.fn().mockResolvedValue({
        id: 'admin',
        status: 'active',
        mfaVerified: true,
        passwordHash,
        mfaSecretCiphertext: encrypt('GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', key),
      }),
    };
    const sessions = {
      create: vi.fn((value) => value),
      save: vi.fn(async (value) => value),
    };
    const service = new AdminAuthService(
      admins as never,
      sessions as never,
      {
        adminMfaEncryptionKey: key,
        adminSessionTtlSeconds: 3600,
        otpPepper: 'p'.repeat(32),
      } as never,
    );
    const result = await service.login(
      {
        email: 'admin@example.com',
        password: 'strong-password',
        mfaCode: '287082',
      },
      '127.0.0.1',
    );
    expect(result.accessToken).toMatch(/^[0-9a-f-]{36}\.[A-Za-z0-9_-]+$/);
    expect(sessions.save).toHaveBeenCalledWith(
      expect.objectContaining({
        mfaVerifiedAt: expect.any(Date),
        revokedAt: null,
      }),
    );
    vi.useRealTimers();
  });
});
