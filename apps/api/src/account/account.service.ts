import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import { DataSource, IsNull, Repository } from 'typeorm';
import {
  AccountRequestEntity,
  DurableJobEntity,
  ExportJobEntity,
  ExportArtifactEntity,
  SessionEntity,
  SupportTicketEntity,
  UserEntity,
} from '../database/entities.js';
import { decrypt, sha256 } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import {
  DeleteRequestDto,
  ExportRequestDto,
  SupportTicketDto,
} from './account.dto.js';

@Injectable()
export class AccountService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(AccountRequestEntity)
    private readonly requests: Repository<AccountRequestEntity>,
    @InjectRepository(ExportJobEntity)
    private readonly exports: Repository<ExportJobEntity>,
    @InjectRepository(SupportTicketEntity)
    private readonly tickets: Repository<SupportTicketEntity>,
    @InjectRepository(ExportArtifactEntity)
    private readonly artifacts: Repository<ExportArtifactEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  key(value?: string): string {
    if (!value || !/^[A-Za-z0-9_-]{8,128}$/.test(value))
      throw new BadRequestException('IDEMPOTENCY_KEY_REQUIRED');
    return value;
  }

  async requestExport(userId: string, key: string, dto: ExportRequestDto) {
    key = this.key(key);
    const requestHash = sha256(dto);
    const existing = await this.requests.findOneBy({
      userId,
      type: 'export',
      idempotencyKey: key,
    });
    if (existing) {
      if (existing.requestHash !== requestHash)
        throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
      return { requestId: existing.id, state: existing.state };
    }
    return this.dataSource.transaction(async (manager) => {
      await manager.query(
        `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
        [`account.export:${userId}:${key}`],
      );
      const replay = await manager.findOneBy(AccountRequestEntity, {
        userId,
        type: 'export',
        idempotencyKey: key,
      });
      if (replay) {
        if (replay.requestHash !== requestHash)
          throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
        return { requestId: replay.id, state: replay.state };
      }
      const request = await manager.save(
        AccountRequestEntity,
        manager.create(AccountRequestEntity, {
          id: randomUUID(),
          userId,
          type: 'export',
          idempotencyKey: key,
          requestHash,
          reason: null,
          state: 'queued',
          executeAfter: null,
        }),
      );
      const job = await manager.save(
        ExportJobEntity,
        manager.create(ExportJobEntity, {
          id: randomUUID(),
          userId,
          format: dto.format,
          state: 'queued',
          storageKey: null,
          failureCode: null,
          expiresAt: null,
        }),
      );
      await manager.save(
        DurableJobEntity,
        manager.create(DurableJobEntity, {
          id: randomUUID(),
          type: 'account.export',
          payload: { requestId: request.id, exportJobId: job.id },
          state: 'queued',
          attempts: 0,
          nextAttemptAt: new Date(),
          lastErrorCode: null,
        }),
      );
      return { requestId: request.id, state: request.state };
    });
  }

  async requestDelete(userId: string, key: string, dto: DeleteRequestDto) {
    key = this.key(key);
    const requestHash = sha256(dto);
    const existing = await this.requests.findOneBy({
      userId,
      type: 'delete',
      idempotencyKey: key,
    });
    if (existing) {
      if (existing.requestHash !== requestHash)
        throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
      return {
        requestId: existing.id,
        state: existing.state,
        executeAfter: existing.executeAfter,
      };
    }
    return this.dataSource.transaction(async (manager) => {
      await manager.query(
        `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
        [`account.delete:${userId}:${key}`],
      );
      const replay = await manager.findOneBy(AccountRequestEntity, {
        userId,
        type: 'delete',
        idempotencyKey: key,
      });
      if (replay) {
        if (replay.requestHash !== requestHash)
          throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
        return {
          requestId: replay.id,
          state: replay.state,
          executeAfter: replay.executeAfter,
        };
      }
      const executeAfter = new Date(
        Date.now() + this.env.deleteGraceDays * 86400000,
      );
      const request = await manager.save(
        AccountRequestEntity,
        manager.create(AccountRequestEntity, {
          id: randomUUID(),
          userId,
          type: 'delete',
          idempotencyKey: key,
          requestHash,
          reason: dto.reason ?? null,
          state: 'queued',
          executeAfter,
        }),
      );
      await manager.update(
        UserEntity,
        { id: userId },
        { status: 'deletion_requested', deleteAfter: executeAfter },
      );
      await manager.update(
        SessionEntity,
        { userId, revokedAt: IsNull() },
        { revokedAt: new Date() },
      );
      await manager.save(
        DurableJobEntity,
        manager.create(DurableJobEntity, {
          id: randomUUID(),
          type: 'account.delete',
          payload: { requestId: request.id },
          state: 'queued',
          attempts: 0,
          nextAttemptAt: executeAfter,
          lastErrorCode: null,
        }),
      );
      return { requestId: request.id, state: request.state, executeAfter };
    });
  }

  listExports(userId: string) {
    return this.exports.find({
      where: { userId },
      order: { createdAt: 'DESC' },
      take: 100,
      select: {
        id: true,
        format: true,
        state: true,
        expiresAt: true,
        failureCode: true,
        createdAt: true,
      },
    });
  }

  async exportArtifact(userId: string, id: string) {
    const job = await this.exports.findOneBy({ id, userId });
    if (
      !job ||
      job.state !== 'completed' ||
      !job.expiresAt ||
      job.expiresAt <= new Date()
    )
      throw new BadRequestException('EXPORT_NOT_AVAILABLE');
    const artifact = await this.artifacts.findOneBy({ jobId: id });
    if (!artifact) throw new BadRequestException('EXPORT_NOT_AVAILABLE');
    const content = decrypt(artifact.ciphertext, this.env.exportEncryptionKey);
    if (sha256(content) !== artifact.checksum)
      throw new BadRequestException('EXPORT_INTEGRITY_FAILED');
    return JSON.parse(content) as Record<string, unknown>;
  }

  async createTicket(userId: string, dto: SupportTicketDto) {
    const ticket = await this.tickets.save(
      this.tickets.create({
        id: randomUUID(),
        userId,
        category: dto.category,
        message: dto.message,
        status: 'open',
        assignedAdminId: null,
        diagnosticBundleRef: null,
      }),
    );
    return {
      id: ticket.id,
      category: ticket.category,
      status: ticket.status,
      createdAt: ticket.createdAt,
    };
  }

  listTickets(userId: string) {
    return this.tickets.find({
      where: { userId },
      order: { createdAt: 'DESC' },
      take: 100,
      select: {
        id: true,
        category: true,
        status: true,
        createdAt: true,
        updatedAt: true,
      },
    });
  }
}
