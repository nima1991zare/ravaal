import {
  ConflictEntity,
  IdempotencyKeyEntity,
  SyncChangeEntity,
  SyncRecordEntity,
} from '../database/entities.js';
import { SyncService } from './sync.service.js';

const operation = {
  schemaVersion: 1,
  idempotencyKey: '10c88d44-4b5d-4c67-9241-d70ac78a246b',
  entityType: 'task',
  entityId: '20c88d44-4b5d-4c67-9241-d70ac78a246b',
  mutation: 'upsert' as const,
  baseRevision: 0,
  changedFields: ['title'],
  payload: { title: 'private value' },
  clientTimestamp: '2026-08-27T12:00:00.000Z',
};

function setup(record: Record<string, unknown> | null) {
  const saved: Array<{ target: unknown; value: Record<string, unknown> }> = [];
  const manager = {
    query: vi.fn(),
    findOne: vi.fn(async (target) => {
      if (target === IdempotencyKeyEntity) return null;
      if (target === SyncRecordEntity) return record;
      return null;
    }),
    create: vi.fn((_target, value) => value),
    save: vi.fn(async (target, value) => {
      if (target === ConflictEntity) value.id = 'conflict-id';
      saved.push({ target, value });
      return value;
    }),
  };
  const dataSource = {
    transaction: vi.fn(async (_level, callback) => callback(manager)),
    getRepository: vi.fn(() => ({ find: vi.fn().mockResolvedValue([]) })),
  };
  return { service: new SyncService(dataSource as never), saved };
}

describe('SyncService', () => {
  it('rejects unsupported schema fields before persistence', async () => {
    const { service } = setup(null);
    await expect(
      service.sync(
        '30c88d44-4b5d-4c67-9241-d70ac78a246b',
        '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        {
          cursor: '0',
          deviceId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
          operations: [
            {
              ...operation,
              changedFields: ['secret'],
              payload: { secret: 'value' },
            },
          ],
          limit: 200,
        },
      ),
    ).rejects.toThrow('SYNC_SCHEMA_OR_FIELD_UNSUPPORTED');
  });

  it('rejects a client revision ahead of the server', async () => {
    const { service } = setup({
      id: 'record',
      revision: '2',
      data: {},
      fieldVersions: {},
      deletedAt: null,
    });
    await expect(
      service.sync(
        '30c88d44-4b5d-4c67-9241-d70ac78a246b',
        '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        {
          cursor: '0',
          deviceId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
          operations: [{ ...operation, baseRevision: 3 }],
          limit: 200,
        },
      ),
    ).rejects.toThrow('SYNC_FUTURE_REVISION');
  });
  it('persists an accepted revision, change, and replay response', async () => {
    const { service, saved } = setup(null);
    const result = await service.sync(
      '30c88d44-4b5d-4c67-9241-d70ac78a246b',
      '40c88d44-4b5d-4c67-9241-d70ac78a246b',
      {
        cursor: '0',
        deviceId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        operations: [operation],
        limit: 200,
      },
    );
    expect(result.operations[0]).toMatchObject({
      status: 'accepted',
      revision: '1',
    });
    expect(saved.map(({ target }) => target)).toEqual(
      expect.arrayContaining([
        SyncRecordEntity,
        SyncChangeEntity,
        IdempotencyKeyEntity,
      ]),
    );
  });

  it('preserves both values in a meaningful text conflict', async () => {
    const { service, saved } = setup({
      id: 'record-id',
      revision: '2',
      data: { title: 'server value' },
      fieldVersions: { title: '2' },
      deletedAt: null,
    });
    const result = await service.sync(
      '30c88d44-4b5d-4c67-9241-d70ac78a246b',
      '40c88d44-4b5d-4c67-9241-d70ac78a246b',
      {
        cursor: '0',
        deviceId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        operations: [{ ...operation, baseRevision: 1 }],
        limit: 200,
      },
    );
    expect(result.operations[0]).toMatchObject({
      status: 'conflict',
      conflictId: 'conflict-id',
    });
    const conflict = saved.find(
      ({ target }) => target === ConflictEntity,
    )!.value;
    expect(conflict.localPayload).toEqual({ title: 'private value' });
    expect(conflict.remotePayload).toEqual({ title: 'server value' });
  });

  it('does not let a stale status edit undo explicit completion', async () => {
    const { service } = setup({
      id: 'record-id',
      revision: '2',
      data: { status: 'completed' },
      fieldVersions: { status: '2' },
      deletedAt: null,
    });
    const result = await service.sync(
      '30c88d44-4b5d-4c67-9241-d70ac78a246b',
      '40c88d44-4b5d-4c67-9241-d70ac78a246b',
      {
        cursor: '0',
        deviceId: '40c88d44-4b5d-4c67-9241-d70ac78a246b',
        operations: [
          {
            ...operation,
            baseRevision: 1,
            changedFields: ['status'],
            payload: { status: 'pending' },
          },
        ],
        limit: 200,
      },
    );
    expect(result.operations[0].status).toBe('conflict');
  });
});
