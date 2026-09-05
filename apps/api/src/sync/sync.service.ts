import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { DataSource, MoreThan } from 'typeorm';
import { sha256 } from '../common/crypto.js';
import {
  ConflictEntity,
  IdempotencyKeyEntity,
  JsonObject,
  SyncChangeEntity,
  SyncRecordEntity,
} from '../database/entities.js';
import { ResolveConflictDto, SyncDto, SyncOperationDto } from './sync.dto.js';

const PAYLOAD_FIELDS: Record<string, Record<number, string[]>> = {
  task: {
    1: [
      'title',
      'description',
      'status',
      'priority',
      'projectId',
      'sectionId',
      'dueAt',
      'sortKey',
    ],
  },
  project: { 1: ['name', 'color', 'sortKey', 'archived'] },
  section: { 1: ['name', 'projectId', 'sortKey'] },
  tag: { 1: ['name', 'displayName'] },
  note: { 1: ['body', 'ownerType', 'ownerId'] },
  habit: { 1: ['title', 'type', 'unit', 'target', 'paused'] },
  habit_entry: {
    1: ['habitId', 'localDate', 'slot', 'value', 'status', 'note'],
  },
  routine: { 1: ['name', 'category', 'schedule', 'estimate', 'paused'] },
  calendar_event: { 1: ['title', 'description', 'startAt', 'endAt', 'allDay'] },
  time_block: { 1: ['ownerType', 'ownerId', 'startAt', 'endAt', 'timezone'] },
};

type OperationResult = {
  idempotencyKey: string;
  status: 'accepted' | 'conflict';
  revision?: string;
  conflictId?: string;
};

@Injectable()
export class SyncService {
  constructor(private readonly dataSource: DataSource) {}

  async sync(userId: string, authenticatedDeviceId: string, dto: SyncDto) {
    if (authenticatedDeviceId !== dto.deviceId)
      throw new ForbiddenException('DEVICE_MISMATCH');
    const results: OperationResult[] = [];
    for (const operation of dto.operations)
      results.push(await this.apply(userId, dto.deviceId, operation));
    const changes = await this.dataSource.getRepository(SyncChangeEntity).find({
      where: { userId, sequence: MoreThan(dto.cursor) },
      order: { sequence: 'ASC' },
      take: dto.limit,
    });
    return {
      operations: results,
      changes: changes.map((change) => ({
        sequence: change.sequence,
        entityType: change.entityType,
        entityId: change.entityId,
        revision: change.revision,
        operation: change.operation,
        changedFields: change.changedFields,
        data: change.data,
        serverTimestamp: change.serverTimestamp,
      })),
      nextCursor: changes.at(-1)?.sequence ?? dto.cursor,
      serverTime: new Date().toISOString(),
    };
  }

  private validatePayload(operation: SyncOperationDto): void {
    if (Buffer.byteLength(JSON.stringify(operation.payload)) > 64 * 1024)
      throw new BadRequestException('SYNC_PAYLOAD_TOO_LARGE');
    const keys = Object.keys(operation.payload);
    const allowed =
      PAYLOAD_FIELDS[operation.entityType]?.[operation.schemaVersion];
    if (
      !allowed ||
      operation.changedFields.some((field) => !allowed.includes(field))
    )
      throw new BadRequestException('SYNC_SCHEMA_OR_FIELD_UNSUPPORTED');
    if (
      Object.values(operation.payload).some(
        (value) =>
          value !== null &&
          !['string', 'number', 'boolean'].includes(typeof value),
      )
    )
      throw new BadRequestException('SYNC_PAYLOAD_VALUE_INVALID');
    if (
      'status' in operation.payload &&
      !['pending', 'in_progress', 'completed', 'cancelled'].includes(
        String(operation.payload.status),
      )
    )
      throw new BadRequestException('SYNC_STATUS_INVALID');
    if (
      'title' in operation.payload &&
      (typeof operation.payload.title !== 'string' ||
        operation.payload.title.length > 500)
    )
      throw new BadRequestException('SYNC_TITLE_INVALID');
    if (
      operation.mutation === 'upsert' &&
      (keys.length !== operation.changedFields.length ||
        keys.some((key) => !operation.changedFields.includes(key)))
    ) {
      throw new BadRequestException('SYNC_CHANGED_FIELDS_MISMATCH');
    }
    if (operation.mutation === 'delete' && keys.length)
      throw new BadRequestException('SYNC_DELETE_PAYLOAD_NOT_EMPTY');
  }

  private async apply(
    userId: string,
    deviceId: string,
    operation: SyncOperationDto,
  ): Promise<OperationResult> {
    this.validatePayload(operation);
    const requestHash = sha256(operation);
    return this.dataSource.transaction('SERIALIZABLE', async (manager) => {
      await manager.query(
        `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
        [`sync.key:${userId}:${operation.idempotencyKey}`],
      );
      await manager.query(
        `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
        [`sync.entity:${userId}:${operation.entityType}:${operation.entityId}`],
      );
      const existingKey = await manager.findOne(IdempotencyKeyEntity, {
        where: {
          scope: 'sync.operation',
          userId,
          key: operation.idempotencyKey,
        },
      });
      if (existingKey) {
        if (existingKey.requestHash !== requestHash)
          throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
        return existingKey.response as OperationResult;
      }
      let record = await manager.findOne(SyncRecordEntity, {
        where: {
          userId,
          entityType: operation.entityType,
          entityId: operation.entityId,
        },
        lock: { mode: 'pessimistic_write' },
      });
      if (!record && operation.baseRevision !== 0)
        throw new ConflictException('SYNC_ENTITY_NOT_FOUND');
      const currentRevision = Number(record?.revision ?? 0);
      if (operation.baseRevision > currentRevision)
        throw new ConflictException('SYNC_FUTURE_REVISION');
      const changedSinceBase = Object.entries(record?.fieldVersions ?? {})
        .filter(([, revision]) => Number(revision) > operation.baseRevision)
        .map(([field]) => field);
      const overlapping = operation.changedFields.filter((field) =>
        changedSinceBase.includes(field),
      );
      const meaningful = overlapping.filter((field) =>
        ['title', 'description', 'note', 'body', 'rule'].includes(field),
      );
      if (
        overlapping.includes('status') &&
        record?.data.status === 'completed' &&
        operation.payload.status !== 'completed'
      )
        meaningful.push('status');
      if (
        record &&
        currentRevision !== operation.baseRevision &&
        (meaningful.length || record.deletedAt)
      ) {
        const conflict = await manager.save(
          ConflictEntity,
          manager.create(ConflictEntity, {
            id: randomUUID(),
            userId,
            entityType: operation.entityType,
            entityId: operation.entityId,
            localRevision: String(operation.baseRevision),
            remoteRevision: record.revision,
            localPayload: operation.payload,
            remotePayload: record.data,
            fields: meaningful.length ? meaningful : operation.changedFields,
            state: 'open',
          }),
        );
        const result: OperationResult = {
          idempotencyKey: operation.idempotencyKey,
          status: 'conflict',
          conflictId: conflict.id,
        };
        await this.saveIdempotency(
          manager,
          userId,
          operation.idempotencyKey,
          requestHash,
          result,
        );
        return result;
      }
      const revision = String(currentRevision + 1);
      if (!record) {
        record = manager.create(SyncRecordEntity, {
          id: randomUUID(),
          userId,
          entityType: operation.entityType,
          entityId: operation.entityId,
          revision,
          data: {},
          fieldVersions: {},
          lastWriterDeviceId: deviceId,
          deletedAt: null,
        });
      }
      record.revision = revision;
      record.lastWriterDeviceId = deviceId;
      if (operation.mutation === 'delete') record.deletedAt = new Date();
      else {
        record.deletedAt = null;
        record.data = { ...record.data, ...operation.payload };
      }
      record.fieldVersions = {
        ...record.fieldVersions,
        ...Object.fromEntries(
          operation.changedFields.map((field) => [field, revision]),
        ),
      };
      await manager.save(SyncRecordEntity, record);
      await manager.save(
        SyncChangeEntity,
        manager.create(SyncChangeEntity, {
          userId,
          entityType: operation.entityType,
          entityId: operation.entityId,
          revision,
          operation: operation.mutation === 'delete' ? 'tombstone' : 'upsert',
          changedFields: operation.changedFields,
          data: operation.mutation === 'delete' ? null : record.data,
        }),
      );
      const result: OperationResult = {
        idempotencyKey: operation.idempotencyKey,
        status: 'accepted',
        revision,
      };
      await this.saveIdempotency(
        manager,
        userId,
        operation.idempotencyKey,
        requestHash,
        result,
      );
      return result;
    });
  }

  async listConflicts(userId: string) {
    const rows = await this.dataSource.getRepository(ConflictEntity).find({
      where: { userId, state: 'open' },
      order: { createdAt: 'DESC' },
      take: 200,
    });
    return rows.map(
      ({
        id,
        entityType,
        entityId,
        localRevision,
        remoteRevision,
        fields,
        state,
        createdAt,
      }) => ({
        id,
        entityType,
        entityId,
        localRevision,
        remoteRevision,
        fields,
        state,
        createdAt,
      }),
    );
  }

  async conflict(userId: string, id: string) {
    const row = await this.dataSource
      .getRepository(ConflictEntity)
      .findOneBy({ id, userId });
    if (!row) throw new BadRequestException('CONFLICT_NOT_FOUND');
    return row;
  }

  async resolve(
    userId: string,
    deviceId: string,
    id: string,
    dto: ResolveConflictDto,
  ) {
    return this.dataSource.transaction('SERIALIZABLE', async (manager) => {
      const conflict = await manager.findOne(ConflictEntity, {
        where: { id, userId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!conflict || conflict.state !== 'open')
        throw new ConflictException('CONFLICT_NOT_OPEN');
      const record = await manager.findOne(SyncRecordEntity, {
        where: {
          userId,
          entityType: conflict.entityType,
          entityId: conflict.entityId,
        },
        lock: { mode: 'pessimistic_write' },
      });
      if (!record) throw new ConflictException('SYNC_ENTITY_NOT_FOUND');
      let patch: JsonObject = {};
      if (dto.resolution === 'local') patch = conflict.localPayload;
      if (dto.resolution === 'merged') {
        if (
          !dto.payload ||
          Object.keys(dto.payload).some(
            (field) => !conflict.fields.includes(field),
          )
        )
          throw new BadRequestException('CONFLICT_MERGE_INVALID');
        patch = dto.payload;
      }
      const revision = String(Number(record.revision) + 1);
      record.data = { ...record.data, ...patch };
      record.revision = revision;
      record.lastWriterDeviceId = deviceId;
      record.fieldVersions = {
        ...record.fieldVersions,
        ...Object.fromEntries(
          conflict.fields.map((field) => [field, revision]),
        ),
      };
      await manager.save(SyncRecordEntity, record);
      conflict.state = 'resolved';
      conflict.resolution = dto.resolution;
      conflict.resolvedAt = new Date();
      conflict.resolvedByDeviceId = deviceId;
      await manager.save(ConflictEntity, conflict);
      await manager.save(
        SyncChangeEntity,
        manager.create(SyncChangeEntity, {
          userId,
          entityType: record.entityType,
          entityId: record.entityId,
          revision,
          operation: 'conflict_resolved',
          changedFields: conflict.fields,
          data: record.data,
        }),
      );
      return {
        id,
        state: conflict.state,
        resolution: conflict.resolution,
        revision,
      };
    });
  }

  private async saveIdempotency(
    manager: DataSource['manager'],
    userId: string,
    key: string,
    requestHash: string,
    response: OperationResult,
  ) {
    await manager.save(
      IdempotencyKeyEntity,
      manager.create(IdempotencyKeyEntity, {
        id: randomUUID(),
        scope: 'sync.operation',
        userId,
        key,
        requestHash,
        status: 'completed',
        response: response as unknown as JsonObject,
        expiresAt: new Date(Date.now() + 90 * 86400000),
      }),
    );
  }
}
