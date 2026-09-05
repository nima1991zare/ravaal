import { ConflictException, ServiceUnavailableException } from '@nestjs/common';
import { sha256 } from '../common/crypto.js';
import { AdminIdempotencyEntity } from '../database/entities.js';
import { AdminService } from './admin.service.js';

const actor = {
  kind: 'admin' as const,
  adminId: '10000000-0000-4000-8000-000000000001',
  sessionId: 'session',
  roles: ['owner'],
  permissions: ['flags:write' as const],
};
const dto = {
  key: 'feature.test',
  environment: 'staging',
  enabledPercentage: 50,
  killSwitch: false,
  entitlementRequired: false,
  reason: 'controlled rollout',
};

function service(dataSource: Record<string, unknown>) {
  const repository = {} as never;
  return new AdminService(
    dataSource as never,
    repository,
    repository,
    repository,
    repository,
    repository,
    repository,
    repository,
    repository,
    repository,
    repository,
    { otpPepper: 'p'.repeat(32) } as never,
  );
}

describe('AdminService integration policy', () => {
  it('replays a response scoped to actor, route, key, and request hash without rerunning mutation', async () => {
    const manager = {
      query: vi.fn(),
      findOneBy: vi.fn(async (target) =>
        target === AdminIdempotencyEntity
          ? {
              actorId: actor.adminId,
              route: 'config.feature-flags.create',
              key: '123e4567-e89b-42d3-a456-426614174000',
              requestHash: sha256(dto),
              response: { id: 'saved', key: dto.key },
            }
          : null,
      ),
      save: vi.fn(),
      create: vi.fn(),
    };
    const dataSource = {
      transaction: vi.fn(async (_level, callback) => callback(manager)),
    };
    await expect(
      service(dataSource).saveFlag(
        actor,
        dto,
        '127.0.0.1',
        '123e4567-e89b-42d3-a456-426614174000',
      ),
    ).resolves.toEqual({ id: 'saved', key: dto.key });
    expect(manager.query).toHaveBeenCalledOnce();
    expect(manager.save).not.toHaveBeenCalled();
  });

  it('rejects reuse of the same scoped key with another request hash', async () => {
    const manager = {
      query: vi.fn(),
      findOneBy: vi
        .fn()
        .mockResolvedValue({ requestHash: 'different', response: {} }),
    };
    const dataSource = {
      transaction: vi.fn(async (_level, callback) => callback(manager)),
    };
    await expect(
      service(dataSource).saveFlag(
        actor,
        dto,
        '127.0.0.1',
        '123e4567-e89b-42d3-a456-426614174000',
      ),
    ).rejects.toBeInstanceOf(ConflictException);
  });

  it('applies the requested range to real active-user aggregate parameters', async () => {
    const query = vi.fn().mockResolvedValue([{ current: 9, previous: 6 }]);
    const result = await service({ query }).metric('active-users', '7d');
    expect(result).toEqual([
      { period: '7d', activeUsers: 9, previousPeriod: 6, changePercent: 50 },
    ]);
    const parameters = query.mock.calls[0][1] as Date[];
    expect(parameters[1].getTime() - parameters[0].getTime()).toBe(
      7 * 86400000,
    );
    expect(parameters[0].getTime() - parameters[2].getTime()).toBe(
      7 * 86400000,
    );
  });

  it('reports refunds as unavailable rather than returning fabricated zeroes', async () => {
    await expect(
      service({ query: vi.fn() }).metric('refunds', '30d'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });
});
