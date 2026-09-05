import { UnauthorizedException } from '@nestjs/common';
import { UserAuthGuard } from './security.js';

function context(request: Record<string, unknown>) {
  return {
    getHandler: () => function handler() {},
    getClass: () => class Controller {},
    switchToHttp: () => ({ getRequest: () => request }),
  } as never;
}

describe('UserAuthGuard', () => {
  const principal = {
    kind: 'user',
    sub: 'user',
    sid: 'session',
    did: 'device',
  };
  const reflector = { getAllAndOverride: vi.fn().mockReturnValue(false) };
  const jwt = { verifyAsync: vi.fn().mockResolvedValue(principal) };
  const sessions = {
    findOneBy: vi.fn().mockResolvedValue({
      id: 'session',
      userId: 'user',
      deviceId: 'device',
      revokedAt: null,
      expiresAt: new Date(Date.now() + 60_000),
    }),
  };
  const devices = {
    findOneBy: vi
      .fn()
      .mockResolvedValue({ id: 'device', userId: 'user', revokedAt: null }),
  };
  const users = {
    findOneBy: vi.fn().mockResolvedValue({ id: 'user', status: 'active' }),
  };
  const env = { jwtIssuer: 'issuer', jwtAudience: 'audience' };

  it('pins JWT issuer, audience, and algorithm and binds active database trust', async () => {
    const guard = new UserAuthGuard(
      reflector as never,
      jwt as never,
      sessions as never,
      devices as never,
      users as never,
      env as never,
    );
    const request = { headers: { authorization: 'Bearer token' } };
    await expect(guard.canActivate(context(request))).resolves.toBe(true);
    expect(jwt.verifyAsync).toHaveBeenCalledWith('token', {
      issuer: 'issuer',
      audience: 'audience',
      algorithms: ['HS256'],
    });
    expect(request).toHaveProperty('principal', principal);
  });

  it('rejects a session bound to another device', async () => {
    const mismatched = {
      findOneBy: vi.fn().mockResolvedValue({
        id: 'session',
        userId: 'user',
        deviceId: 'other',
        revokedAt: null,
        expiresAt: new Date(Date.now() + 60_000),
      }),
    };
    const guard = new UserAuthGuard(
      reflector as never,
      jwt as never,
      mismatched as never,
      devices as never,
      users as never,
      env as never,
    );
    await expect(
      guard.canActivate(
        context({ headers: { authorization: 'Bearer token' } }),
      ),
    ).rejects.toBeInstanceOf(UnauthorizedException);
  });
});
