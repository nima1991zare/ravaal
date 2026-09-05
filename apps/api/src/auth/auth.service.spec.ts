import { ConflictException } from '@nestjs/common';
import { hash } from 'argon2';
import type { Environment } from '../config/environment.js';
import { AuthService } from './auth.service.js';

describe('AuthService refresh rotation', () => {
  it('commits family revocation before reporting previous-token reuse', async () => {
    const previousHash = await hash('previous-secret');
    const manager = {
      findOne: vi.fn().mockResolvedValue({
        id: '10c88d44-4b5d-4c67-9241-d70ac78a246b',
        userId: '20c88d44-4b5d-4c67-9241-d70ac78a246b',
        deviceId: '30c88d44-4b5d-4c67-9241-d70ac78a246b',
        familyId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        tokenHash: await hash('current-secret'),
        previousTokenHash: null,
        revokedAt: null,
        expiresAt: new Date(Date.now() + 60_000),
      }),
      find: vi
        .fn()
        .mockResolvedValue([
          { tokenHash: previousHash, expiresAt: new Date(Date.now() + 60_000) },
        ]),
      update: vi.fn().mockResolvedValue({ affected: 1 }),
    };
    let committed = false;
    const dataSource = {
      transaction: vi.fn(async (callback) => {
        const value = await callback(manager);
        committed = true;
        return value;
      }),
    };
    const service = new AuthService(
      {} as never,
      {} as never,
      dataSource as never,
      {} as never,
      {} as never,
      { refreshTtlDays: 30 } as Environment,
    );
    await expect(
      service.refresh('10c88d44-4b5d-4c67-9241-d70ac78a246b.previous-secret'),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(committed).toBe(true);
    expect(manager.update).toHaveBeenCalledWith(
      expect.anything(),
      expect.objectContaining({
        familyId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
      }),
      expect.objectContaining({
        revokedAt: expect.any(Date),
        reuseDetectedAt: expect.any(Date),
      }),
    );
  });
});
