import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { randomUUID } from 'node:crypto';
import {
  DataSource,
  EntityManager,
  In,
  MoreThan,
  Not,
  Repository,
} from 'typeorm';
import { hmac, sha256, stableJson } from '../common/crypto.js';
import type { AdminPrincipal } from '../common/security.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import {
  AuditEventEntity,
  AdminIdempotencyEntity,
  CampaignEntity,
  DurableJobEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  ExportJobEntity,
  FeatureFlagEntity,
  HolidayDatasetEntity,
  JsonObject,
  MinimumVersionEntity,
  PurchaseEntity,
  SupportTicketEntity,
  TemplateEntity,
  UserEntity,
} from '../database/entities.js';
import { maskPhone, normalizeIranianPhone } from '../auth/phone.js';
import {
  AdjustmentDto,
  CampaignDto,
  FeatureFlagDto,
  HolidayDatasetDto,
  MinimumVersionDto,
  SearchUsersDto,
  TemplateDto,
  TicketUpdateDto,
} from './admin.dto.js';

@Injectable()
export class AdminService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(UserEntity)
    private readonly users: Repository<UserEntity>,
    @InjectRepository(PurchaseEntity)
    private readonly purchases: Repository<PurchaseEntity>,
    @InjectRepository(EntitlementSnapshotEntity)
    private readonly snapshots: Repository<EntitlementSnapshotEntity>,
    @InjectRepository(FeatureFlagEntity)
    private readonly flags: Repository<FeatureFlagEntity>,
    @InjectRepository(HolidayDatasetEntity)
    private readonly holidays: Repository<HolidayDatasetEntity>,
    @InjectRepository(TemplateEntity)
    private readonly templates: Repository<TemplateEntity>,
    @InjectRepository(SupportTicketEntity)
    private readonly tickets: Repository<SupportTicketEntity>,
    @InjectRepository(ExportJobEntity)
    private readonly exports: Repository<ExportJobEntity>,
    @InjectRepository(MinimumVersionEntity)
    private readonly versions: Repository<MinimumVersionEntity>,
    @InjectRepository(CampaignEntity)
    private readonly campaigns: Repository<CampaignEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  private audit(
    manager: EntityManager,
    actor: AdminPrincipal,
    action: string,
    targetType: string,
    targetId: string,
    reason: string,
    ip: string,
    diff: JsonObject = {},
  ) {
    return manager.save(
      AuditEventEntity,
      manager.create(AuditEventEntity, {
        id: randomUUID(),
        actorId: actor.adminId,
        action,
        targetType,
        targetId,
        reason,
        redactedDiff: diff,
        ipHash: hmac(ip, this.env.otpPepper),
      }),
    );
  }

  private async mutation<T extends object>(
    actor: AdminPrincipal,
    route: string,
    key: string | undefined,
    request: object,
    operation: (manager: EntityManager) => Promise<T>,
  ): Promise<T> {
    if (
      !key ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(
        key,
      )
    )
      throw new BadRequestException('IDEMPOTENCY_KEY_REQUIRED');
    const requestHash = sha256(request);
    return this.dataSource.transaction('SERIALIZABLE', async (manager) => {
      await manager.query(
        `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`,
        [`admin:${actor.adminId}:${route}:${key}`],
      );
      const existing = await manager.findOneBy(AdminIdempotencyEntity, {
        actorId: actor.adminId,
        route,
        key,
      });
      if (existing) {
        if (existing.requestHash !== requestHash)
          throw new ConflictException('IDEMPOTENCY_KEY_REUSED');
        return existing.response as unknown as T;
      }
      const response = await operation(manager);
      await manager.save(
        AdminIdempotencyEntity,
        manager.create(AdminIdempotencyEntity, {
          id: randomUUID(),
          actorId: actor.adminId,
          route,
          key,
          requestHash,
          response: JSON.parse(JSON.stringify(response)) as JsonObject,
          expiresAt: new Date(Date.now() + 7 * 86400000),
        }),
      );
      return response;
    });
  }

  async metrics(range: '7d' | '30d' | '90d' = '30d') {
    const days = Number(range.slice(0, -1));
    const end = new Date();
    const start = new Date(end.getTime() - days * 86400000);
    const [row] = (await this.dataSource.query(
      `SELECT
        (SELECT COUNT(*)::int FROM users WHERE created_at >= $1 AND created_at < $2) AS users,
        (SELECT COUNT(*)::int FROM purchases WHERE state='verified' AND created_at >= $1 AND created_at < $2) AS purchases,
        (SELECT COUNT(*)::int FROM entitlement_snapshots WHERE ends_at > $2) AS entitlements,
        (SELECT COUNT(*)::int FROM support_tickets WHERE status='open' AND created_at >= $1 AND created_at < $2) AS tickets,
        (SELECT COUNT(*)::int FROM export_jobs WHERE state='queued' AND created_at >= $1 AND created_at < $2) AS exports`,
      [start, end],
    )) as Array<{
      users: number;
      purchases: number;
      entitlements: number;
      tickets: number;
      exports: number;
    }>;
    return {
      range,
      users: Number(row.users),
      verifiedPurchases: Number(row.purchases),
      activeEntitlements: Number(row.entitlements),
      openTickets: Number(row.tickets),
      queuedExports: Number(row.exports),
      generatedAt: new Date().toISOString(),
    };
  }

  async metric(key: string, range: '7d' | '30d' | '90d') {
    const days = Number(range.slice(0, -1));
    const end = new Date();
    const start = new Date(end.getTime() - days * 86400000);
    const previousStart = new Date(start.getTime() - days * 86400000);
    const count = (value: unknown) => Number(value ?? 0);
    if (key === 'active-users') {
      const [row] = (await this.dataSource.query(
        `SELECT COUNT(DISTINCT user_id) FILTER (WHERE last_seen_at >= $1 AND last_seen_at < $2)::int AS current,
                COUNT(DISTINCT user_id) FILTER (WHERE last_seen_at >= $3 AND last_seen_at < $1)::int AS previous
         FROM devices WHERE revoked_at IS NULL AND last_seen_at >= $3 AND last_seen_at < $2`,
        [start, end, previousStart],
      )) as Array<{ current: number; previous: number }>;
      const current = count(row.current);
      const previous = count(row.previous);
      return [
        {
          period: range,
          activeUsers: current,
          previousPeriod: previous,
          changePercent: previous
            ? Number((((current - previous) / previous) * 100).toFixed(2))
            : current
              ? null
              : 0,
        },
      ];
    }
    if (key === 'retention') {
      const [row] = (await this.dataSource.query(
        `SELECT COUNT(*)::int AS eligible,
          COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM devices d WHERE d.user_id=u.id AND d.revoked_at IS NULL AND d.last_seen_at >= $1 AND d.last_seen_at < $2))::int AS retained
         FROM users u WHERE u.created_at < $1 AND u.status = 'active'`,
        [start, end],
      )) as Array<{ eligible: number; retained: number }>;
      const eligible = count(row.eligible);
      const retained = count(row.retained);
      return [
        {
          cohort: range,
          eligibleUsers: eligible,
          retainedUsers: retained,
          rate: eligible
            ? Number(((retained / eligible) * 100).toFixed(2))
            : null,
        },
      ];
    }
    if (key === 'purchases') {
      const [row] = (await this.dataSource.query(
        `SELECT COUNT(*)::int AS count, COUNT(*) FILTER (WHERE state='verified')::int AS verified
         FROM purchases WHERE created_at >= $1 AND created_at < $2`,
        [start, end],
      )) as Array<{ count: number; verified: number }>;
      return [
        {
          period: range,
          count: count(row.count),
          verifiedCount: count(row.verified),
          amountRial: null,
          unavailableFields: ['amountRial'],
        },
      ];
    }
    if (key === 'premium') {
      const [row] = (await this.dataSource.query(
        `SELECT (SELECT COUNT(*)::int FROM entitlement_snapshots WHERE ends_at > $2) AS active,
          COUNT(*) FILTER (WHERE kind IN ('grant','adjust'))::int AS granted,
          COUNT(*) FILTER (WHERE kind='revoke')::int AS revoked
         FROM entitlement_ledger WHERE created_at >= $1 AND created_at < $2`,
        [start, end],
      )) as Array<{ active: number; granted: number; revoked: number }>;
      return [
        {
          period: range,
          active: count(row.active),
          granted: count(row.granted),
          revoked: count(row.revoked),
        },
      ];
    }
    if (key === 'expiry') {
      const future = new Date(end.getTime() + days * 86400000);
      const [row] = (await this.dataSource.query(
        `SELECT COUNT(*) FILTER (WHERE ends_at > $2 AND ends_at <= $3)::int AS expiring,
          COUNT(*) FILTER (WHERE ends_at >= $1 AND ends_at <= $2)::int AS expired
         FROM entitlement_snapshots`,
        [start, end, future],
      )) as Array<{ expiring: number; expired: number }>;
      return [
        {
          window: range,
          expiring: count(row.expiring),
          expired: count(row.expired),
        },
      ];
    }
    if (key === 'refunds') {
      throw new ServiceUnavailableException({
        code: 'METRIC_UNAVAILABLE',
        message: 'Refund data source is not configured',
      });
    }
    throw new NotFoundException('METRIC_NOT_FOUND');
  }

  private userProjection(user: UserEntity, active = false) {
    return {
      id: user.id,
      identifierMasked: maskPhone(user.phoneE164),
      phoneMasked: maskPhone(user.phoneE164),
      status: user.status,
      premiumStatus: active ? 'active' : 'inactive',
      lastActiveAt: user.updatedAt,
    };
  }

  async search(actor: AdminPrincipal, dto: SearchUsersDto, ip: string) {
    return this.dataSource.transaction(async (manager) => {
      let user: UserEntity | null = null;
      if (/^[0-9a-f-]{36}$/i.test(dto.query))
        user = await manager.findOneBy(UserEntity, { id: dto.query });
      else {
        try {
          user = await manager.findOneBy(UserEntity, {
            phoneE164: normalizeIranianPhone(dto.query),
          });
        } catch {
          user = null;
        }
      }
      await this.audit(
        manager,
        actor,
        'user.search',
        'user',
        user?.id ?? 'none',
        'authorized masked lookup',
        ip,
      );
      if (!user) return { items: [] };
      const active = await manager.existsBy(EntitlementSnapshotEntity, {
        userId: user.id,
        endsAt: MoreThan(new Date()),
      });
      return { items: [this.userProjection(user, active)] };
    });
  }

  async userDetail(actor: AdminPrincipal, userId: string, ip: string) {
    return this.dataSource.transaction(async (manager) => {
      const user = await manager.findOneBy(UserEntity, { id: userId });
      if (!user) throw new NotFoundException('USER_NOT_FOUND');
      const active = await manager.existsBy(EntitlementSnapshotEntity, {
        userId,
        endsAt: MoreThan(new Date()),
      });
      await this.audit(
        manager,
        actor,
        'user.detail.read',
        'user',
        userId,
        'authorized support detail',
        ip,
      );
      const snapshot = await manager.findOneBy(EntitlementSnapshotEntity, {
        userId,
        productId: 'ravaal_premium_30d',
      });
      return {
        ...this.userProjection(user, active),
        entitlementEndsAt: snapshot?.endsAt ?? null,
      };
    });
  }

  async timeline(actor: AdminPrincipal, userId: string, ip: string) {
    return this.dataSource.transaction(async (manager) => {
      const purchases = await manager.find(PurchaseEntity, {
        where: { userId },
        order: { createdAt: 'DESC' },
        take: 200,
        select: {
          id: true,
          provider: true,
          productId: true,
          state: true,
          consumptionState: true,
          verifiedAt: true,
          createdAt: true,
        },
      });
      await this.audit(
        manager,
        actor,
        'purchase.timeline.read',
        'user',
        userId,
        'authorized billing timeline',
        ip,
      );
      return purchases;
    });
  }

  async entitlements(actor: AdminPrincipal, userId: string, ip: string) {
    return this.dataSource.transaction(async (manager) => {
      const rows = await manager.find(EntitlementLedgerEntity, {
        where: { userId },
        order: { createdAt: 'DESC' },
        take: 200,
      });
      await this.audit(
        manager,
        actor,
        'entitlement.timeline.read',
        'user',
        userId,
        'authorized entitlement timeline',
        ip,
      );
      return rows;
    });
  }

  async adjust(
    actor: AdminPrincipal,
    userId: string,
    dto: AdjustmentDto,
    ip: string,
    key?: string,
  ) {
    if (Math.abs(dto.days) > 31 && !actor.roles.includes('owner'))
      throw new ForbiddenException('OWNER_APPROVAL_REQUIRED');
    return this.mutation(
      actor,
      'users.entitlements.adjust',
      key,
      { userId, ...dto },
      async (manager) => {
        if (!(await manager.existsBy(UserEntity, { id: userId })))
          throw new NotFoundException('USER_NOT_FOUND');
        let snapshot = await manager.findOne(EntitlementSnapshotEntity, {
          where: { userId, productId: 'ravaal_premium_30d' },
          lock: { mode: 'pessimistic_write' },
        });
        const now = new Date();
        const base =
          snapshot?.endsAt && snapshot.endsAt > now ? snapshot.endsAt : now;
        const signedDays =
          dto.action === 'revoke' ? -Math.abs(dto.days) : Math.abs(dto.days);
        const endsAt = new Date(
          Math.max(now.getTime(), base.getTime() + signedDays * 86400000),
        );
        const ledger = await manager.save(
          EntitlementLedgerEntity,
          manager.create(EntitlementLedgerEntity, {
            id: randomUUID(),
            userId,
            productId: 'ravaal_premium_30d',
            kind: dto.action === 'grant' ? 'adjust' : 'revoke',
            sourcePurchaseId: null,
            startsAt:
              snapshot?.endsAt && snapshot.endsAt > now
                ? snapshot.startsAt
                : now,
            endsAt,
            reason: dto.reason,
            actorId: actor.adminId,
          }),
        );
        if (!snapshot)
          snapshot = manager.create(EntitlementSnapshotEntity, {
            id: randomUUID(),
            userId,
            productId: 'ravaal_premium_30d',
          });
        snapshot.startsAt =
          snapshot.endsAt && snapshot.endsAt > now ? snapshot.startsAt : now;
        snapshot.endsAt = endsAt;
        snapshot.ledgerEntryId = ledger.id;
        await manager.save(EntitlementSnapshotEntity, snapshot);
        await this.audit(
          manager,
          actor,
          'entitlement.adjust',
          'user',
          userId,
          dto.reason,
          ip,
          { days: signedDays, endsAt: endsAt.toISOString() },
        );
        return { productId: snapshot.productId, active: endsAt > now, endsAt };
      },
    );
  }

  listFlags() {
    return this.flags.find({
      order: { key: 'ASC', environment: 'ASC' },
      take: 1000,
    });
  }
  async saveFlag(
    actor: AdminPrincipal,
    dto: FeatureFlagDto,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'config.feature-flags.create',
      key,
      dto,
      async (manager) => {
        let flag = await manager.findOneBy(FeatureFlagEntity, {
          key: dto.key,
          environment: dto.environment,
        });
        if (!flag)
          flag = manager.create(FeatureFlagEntity, {
            id: randomUUID(),
            key: dto.key,
            environment: dto.environment,
          });
        Object.assign(flag, {
          enabled: dto.enabled ?? dto.enabledPercentage > 0,
          enabledPercentage: dto.enabledPercentage,
          minimumVersion: dto.minimumVersion ?? null,
          maximumVersion: dto.maximumVersion ?? null,
          entitlementRequired: dto.entitlementRequired
            ? 'ravaal_premium_30d'
            : null,
          killSwitch: dto.killSwitch ?? false,
          updatedBy: actor.adminId,
        });
        flag = await manager.save(FeatureFlagEntity, flag);
        await this.audit(
          manager,
          actor,
          'feature_flag.save',
          'feature_flag',
          flag.id,
          dto.reason,
          ip,
          { key: flag.key, environment: flag.environment },
        );
        return flag;
      },
    );
  }

  listHolidays() {
    return this.holidays
      .find({ order: { effectiveDate: 'DESC' }, take: 100 })
      .then((rows) =>
        rows.map((row) => ({
          ...row,
          year: Number(row.effectiveDate.slice(0, 4)),
          recordsCount: Object.keys(row.holidays).length,
          updatedAt: row.publishedAt ?? row.createdAt,
        })),
      );
  }
  async saveHoliday(
    actor: AdminPrincipal,
    dto: HolidayDatasetDto,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'holidays.datasets.create',
      key,
      dto as unknown as JsonObject,
      async (manager) => {
        let item = await manager.findOneBy(HolidayDatasetEntity, {
          version: dto.version,
        });
        if (!item)
          item = manager.create(HolidayDatasetEntity, {
            id: randomUUID(),
            version: dto.version,
          });
        const records = Array.isArray(dto.records)
          ? Object.fromEntries(
              dto.records.map((value, index) => [String(index), value]),
            )
          : dto.records;
        Object.assign(item, {
          source: dto.source,
          checksum: sha256(stableJson(records)),
          effectiveDate: `${dto.year}-01-01`,
          status: 'draft',
          holidays: records,
          publishedAt: null,
        });
        item = await manager.save(HolidayDatasetEntity, item);
        await this.audit(
          manager,
          actor,
          'holiday_dataset.save',
          'holiday_dataset',
          item.id,
          dto.reason,
          ip,
          { version: dto.version },
        );
        return item;
      },
    );
  }

  listTemplates() {
    return this.templates
      .find({ order: { updatedAt: 'DESC' }, take: 500 })
      .then((rows) =>
        rows.map((row) => ({
          id: row.id,
          title: row.title,
          category: row.category,
          status: row.published ? 'published' : 'draft',
          version: row.version,
          updatedAt: row.updatedAt,
        })),
      );
  }
  async saveTemplate(
    actor: AdminPrincipal,
    dto: TemplateDto,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'templates.create',
      key,
      dto,
      async (manager) => {
        const latest = await manager.findOne(TemplateEntity, {
          where: { locale: dto.locale ?? 'fa-IR', category: dto.category },
          order: { version: 'DESC' },
        });
        const item = await manager.save(
          TemplateEntity,
          manager.create(TemplateEntity, {
            id: randomUUID(),
            locale: dto.locale ?? 'fa-IR',
            category: dto.category,
            version: (latest?.version ?? 0) + 1,
            title: dto.title,
            definition: { content: dto.content },
            medicationNotice: null,
            premium: dto.premium ?? false,
            published: false,
          }),
        );
        await this.audit(
          manager,
          actor,
          'template.create',
          'template',
          item.id,
          dto.reason,
          ip,
          { locale: item.locale, category: item.category },
        );
        return item;
      },
    );
  }

  async listTickets(actor: AdminPrincipal, ip: string) {
    const rows = await this.tickets.find({
      order: { createdAt: 'DESC' },
      take: 200,
    });
    const users = new Map(
      (
        await this.users.findBy({
          id: In([...new Set(rows.map((row) => row.userId))]),
        })
      ).map((user) => [user.id, user]),
    );
    const result = rows.map((row) => ({
      id: row.id,
      userMasked: users.get(row.userId)
        ? maskPhone(users.get(row.userId)!.phoneE164)
        : 'unknown',
      category: row.category,
      status: row.status,
      priority: row.priority,
      assignedTo: row.assignedAdminId,
      updatedAt: row.updatedAt,
    }));
    await this.dataSource.transaction((manager) =>
      this.audit(
        manager,
        actor,
        'support_ticket.list.read',
        'support_ticket',
        'collection',
        'authorized support queue',
        ip,
      ),
    );
    return result;
  }
  async updateTicket(
    actor: AdminPrincipal,
    id: string,
    dto: TicketUpdateDto,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'support.tickets.update',
      key,
      { id, ...dto },
      async (manager) => {
        const ticket = await manager.findOne(SupportTicketEntity, {
          where: { id },
          lock: { mode: 'pessimistic_write' },
        });
        if (!ticket) throw new NotFoundException('TICKET_NOT_FOUND');
        const before = ticket.status;
        ticket.status = dto.status;
        ticket.assignedAdminId = dto.assignedTo ?? actor.adminId;
        await manager.save(SupportTicketEntity, ticket);
        await this.audit(
          manager,
          actor,
          'support_ticket.update',
          'support_ticket',
          id,
          dto.reason,
          ip,
          { statusBefore: before, statusAfter: dto.status },
        );
        return {
          id,
          status: ticket.status,
          assignedTo: ticket.assignedAdminId,
        };
      },
    );
  }

  async listExports(actor: AdminPrincipal, ip: string) {
    const rows = await this.exports.find({
      order: { createdAt: 'DESC' },
      take: 200,
      select: {
        id: true,
        userId: true,
        format: true,
        state: true,
        failureCode: true,
        expiresAt: true,
        createdAt: true,
      },
    });
    const users = new Map(
      (
        await this.users.findBy({
          id: In([...new Set(rows.map((row) => row.userId))]),
        })
      ).map((user) => [user.id, user]),
    );
    const result = rows.map(({ userId, ...row }) => ({
      ...row,
      userMasked: users.get(userId)
        ? maskPhone(users.get(userId)!.phoneE164)
        : 'unknown',
    }));
    await this.dataSource.transaction((manager) =>
      this.audit(
        manager,
        actor,
        'export_job.list.read',
        'export_job',
        'collection',
        'authorized privacy queue',
        ip,
      ),
    );
    return result;
  }
  async retryExport(
    actor: AdminPrincipal,
    id: string,
    reason: string,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'exports.jobs.retry',
      key,
      { id, reason },
      async (manager) => {
        const job = await manager.findOne(ExportJobEntity, {
          where: { id },
          lock: { mode: 'pessimistic_write' },
        });
        if (!job || !['failed', 'dead_letter'].includes(job.state))
          throw new ConflictException('EXPORT_NOT_RETRYABLE');
        const durable = (
          await manager.find(DurableJobEntity, {
            where: { type: 'account.export', state: Not('completed') },
          })
        ).find((item) => item.payload.exportJobId === id);
        if (!durable)
          throw new NotFoundException('EXPORT_JOB_RECORD_NOT_FOUND');
        job.state = 'queued';
        job.failureCode = null;
        await manager.save(ExportJobEntity, job);
        durable.state = 'queued';
        durable.attempts = 0;
        durable.nextAttemptAt = new Date();
        durable.lastErrorCode = null;
        await manager.save(DurableJobEntity, durable);
        await this.audit(
          manager,
          actor,
          'export.retry',
          'export_job',
          id,
          reason,
          ip,
        );
        return { id, state: 'queued' };
      },
    );
  }

  async billingFailures() {
    const jobs = await this.dataSource.getRepository(DurableJobEntity).find({
      where: { type: 'myket.consume', state: Not('completed') },
      take: 200,
    });
    return jobs.map((job) => ({
      id: job.id,
      userMasked: 'opaque',
      code: job.lastErrorCode ?? 'CONSUME_PENDING',
      status: job.state,
      occurredAt: job.updatedAt,
    }));
  }

  listVersions() {
    return this.versions.find({ order: { platform: 'ASC', channel: 'ASC' } });
  }
  async saveVersion(
    actor: AdminPrincipal,
    dto: MinimumVersionDto,
    ip: string,
    key?: string,
  ) {
    return this.mutation(
      actor,
      'config.minimum-versions.create',
      key,
      dto,
      async (manager) => {
        let item = await manager.findOneBy(MinimumVersionEntity, {
          platform: dto.platform,
          channel: dto.channel,
        });
        if (!item)
          item = manager.create(MinimumVersionEntity, {
            id: randomUUID(),
            platform: dto.platform,
            channel: dto.channel,
          });
        Object.assign(item, {
          minimumVersion: dto.minimumVersion,
          recommendedVersion: dto.recommendedVersion,
          forceAfter: dto.forceAfter ? new Date(dto.forceAfter) : null,
          updatedBy: actor.adminId,
        });
        item = await manager.save(MinimumVersionEntity, item);
        await this.audit(
          manager,
          actor,
          'minimum_version.save',
          'minimum_version',
          item.id,
          dto.reason,
          ip,
          { platform: dto.platform, channel: dto.channel },
        );
        return item;
      },
    );
  }

  listCampaigns() {
    return this.campaigns
      .find({ order: { createdAt: 'DESC' }, take: 200 })
      .then((rows) =>
        rows.map((row) => ({
          id: row.id,
          name: row.name,
          state: row.state,
          audienceSummary: Object.keys(row.audienceRule).join(','),
          consentRequired: row.consentRequired,
          scheduledAt: row.scheduledAt,
        })),
      );
  }
  async createCampaign(
    actor: AdminPrincipal,
    dto: CampaignDto,
    ip: string,
    key?: string,
  ) {
    if (!dto.consentRequired)
      throw new BadRequestException('CAMPAIGN_CONSENT_REQUIRED');
    return this.mutation(
      actor,
      'campaigns.create',
      key,
      dto,
      async (manager) => {
        const item = await manager.save(
          CampaignEntity,
          manager.create(CampaignEntity, {
            id: randomUUID(),
            ...dto,
            scheduledAt: new Date(dto.scheduledAt),
            state: 'draft',
            createdBy: actor.adminId,
          }),
        );
        await this.audit(
          manager,
          actor,
          'campaign.create',
          'campaign',
          item.id,
          dto.reason,
          ip,
          { nameHash: sha256(dto.name) },
        );
        return { id: item.id, state: item.state };
      },
    );
  }

  async auditEvents(actor: AdminPrincipal, ip: string) {
    const rows = await this.dataSource
      .getRepository(AuditEventEntity)
      .find({ order: { createdAt: 'DESC' }, take: 500 });
    await this.dataSource.transaction((manager) =>
      this.audit(
        manager,
        actor,
        'audit.list.read',
        'audit_event',
        'collection',
        'authorized audit review',
        ip,
      ),
    );
    return rows.map(
      ({ id, actorId, action, targetType, targetId, reason, createdAt }) => ({
        id,
        actor: actorId,
        action,
        targetType,
        targetId,
        reason,
        createdAt,
      }),
    );
  }
}
