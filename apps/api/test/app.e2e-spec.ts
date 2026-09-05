import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AuthController } from '../src/auth/auth.controller.js';
import { AuthService } from '../src/auth/auth.service.js';
import { OtpService } from '../src/auth/otp.service.js';
import { HealthController } from '../src/health/health.controller.js';
import { REDIS } from '../src/database/database.module.js';
import { DataSource } from 'typeorm';
import { UserAuthGuard } from '../src/common/security.js';
import { AdminAuthGuard } from '../src/common/security.js';
import { AdminAuthController } from '../src/admin/admin-auth.controller.js';
import { AdminAuthService } from '../src/admin/admin-auth.service.js';
import { AdminController } from '../src/admin/admin.controller.js';
import { AdminService } from '../src/admin/admin.service.js';

describe('HTTP contracts', () => {
  let app: INestApplication;
  const otp = {
    request: vi.fn().mockResolvedValue({
      challengeId: '10c88d44-4b5d-4c67-9241-d70ac78a246b',
      retryAfterSeconds: 60,
    }),
  };
  const auth = {
    normalize: vi.fn(() => '+989123456789'),
    verifyOtp: vi.fn(),
    refresh: vi.fn(),
  };
  const adminAuth = {
    login: vi.fn().mockResolvedValue({
      accessToken: 'session.opaque-secret-value',
      expiresIn: 3600,
    }),
    me: vi.fn(),
    logout: vi.fn(),
  };
  const admin = {
    metric: vi.fn().mockResolvedValue([{ period: '7d', activeUsers: 2 }]),
    saveFlag: vi.fn().mockResolvedValue({ id: 'flag', key: 'feature.test' }),
    adjust: vi.fn().mockResolvedValue({ active: true }),
    saveVersion: vi.fn().mockResolvedValue({ platform: 'android' }),
    saveHoliday: vi.fn().mockResolvedValue({ id: 'holiday' }),
    saveTemplate: vi.fn().mockResolvedValue({ id: 'template' }),
    updateTicket: vi.fn().mockResolvedValue({
      id: '10000000-0000-4000-8000-000000000002',
      status: 'resolved',
    }),
    retryExport: vi.fn().mockResolvedValue({ id: 'export', state: 'queued' }),
    createCampaign: vi
      .fn()
      .mockResolvedValue({ id: 'campaign', state: 'draft' }),
    search: vi.fn().mockResolvedValue({ items: [] }),
  };

  beforeAll(async () => {
    const builder = Test.createTestingModule({
      controllers: [
        AuthController,
        AdminAuthController,
        AdminController,
        HealthController,
      ],
      providers: [
        { provide: AuthService, useValue: auth },
        { provide: AdminAuthService, useValue: adminAuth },
        { provide: AdminService, useValue: admin },
        { provide: OtpService, useValue: otp },
        {
          provide: DataSource,
          useValue: { query: vi.fn().mockResolvedValue([{ '?column?': 1 }]) },
        },
        {
          provide: REDIS,
          useValue: { ping: vi.fn().mockResolvedValue('PONG') },
        },
      ],
    });
    const module = await builder
      .overrideGuard(UserAuthGuard)
      .useValue({ canActivate: () => true })
      .overrideGuard(AdminAuthGuard)
      .useValue({ canActivate: () => true })
      .compile();
    app = module.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        transform: true,
        whitelist: true,
        forbidNonWhitelisted: true,
      }),
    );
    await app.init();
  });

  afterAll(() => app?.close());

  it('reports liveness and dependency readiness separately', async () => {
    await request(app.getHttpServer())
      .get('/health/live')
      .expect(200, { status: 'ok' });
    await request(app.getHttpServer())
      .get('/health/ready')
      .expect(200, {
        status: 'ready',
        checks: { postgres: 'up', redis: 'up' },
      });
  });

  it('validates and normalizes OTP requests without echoing a phone', async () => {
    const response = await request(app.getHttpServer())
      .post('/v1/auth/otp/request')
      .send({
        phone: '۰۹۱۲۳۴۵۶۷۸۹',
        installationId: 'installation-123',
        platform: 'android',
        appVersion: '1.0.0',
      })
      .expect(202);
    expect(response.text).not.toContain('09123456789');
    expect(auth.normalize).toHaveBeenCalledWith('۰۹۱۲۳۴۵۶۷۸۹');
  });

  it('rejects unknown request fields', () =>
    request(app.getHttpServer())
      .post('/v1/auth/otp/request')
      .send({
        phone: '09123456789',
        installationId: 'installation-123',
        platform: 'android',
        appVersion: '1.0.0',
        unexpected: true,
      })
      .expect(400));

  it('exposes canonical versioned admin login and requires MFA input', async () => {
    await request(app.getHttpServer())
      .post('/v1/admin/auth/login')
      .send({
        email: 'admin@example.com',
        password: 'strong-password',
        mfaCode: '123456',
      })
      .expect(200);
    await request(app.getHttpServer())
      .post('/v1/admin/auth/login')
      .send({
        email: 'admin@example.com',
        password: 'strong-password',
      })
      .expect(400);
  });

  it('matches panel analytics range and feature-flag mutation contracts', async () => {
    await request(app.getHttpServer())
      .get('/v1/admin/analytics/active-users?range=7d')
      .expect(200);
    expect(admin.metric).toHaveBeenCalledWith('active-users', '7d');
    await request(app.getHttpServer())
      .get('/v1/admin/analytics/active-users?range=1y')
      .expect(400);

    const key = '123e4567-e89b-42d3-a456-426614174000';
    await request(app.getHttpServer())
      .post('/v1/admin/config/feature-flags')
      .set('Idempotency-Key', key)
      .send({
        key: 'feature.test',
        environment: 'staging',
        enabledPercentage: 25,
        entitlementRequired: false,
        killSwitch: false,
        reason: 'panel rollout',
      })
      .expect(201);
    expect(admin.saveFlag).toHaveBeenCalledWith(
      undefined,
      expect.objectContaining({ key: 'feature.test', enabledPercentage: 25 }),
      expect.any(String),
      key,
    );
  });

  it('accepts every panel mutation method, path, header, and DTO shape', async () => {
    const key = '123e4567-e89b-42d3-a456-426614174001';
    const userId = '10000000-0000-4000-8000-000000000001';
    const ticketId = '10000000-0000-4000-8000-000000000002';
    const exportId = '10000000-0000-4000-8000-000000000003';
    const calls: Array<{
      method: 'post' | 'patch';
      path: string;
      body: Record<string, unknown>;
    }> = [
      {
        method: 'post',
        path: `/v1/admin/users/${userId}/entitlements/adjust`,
        body: {
          action: 'grant',
          days: 30,
          reason: 'support-approved adjustment',
        },
      },
      {
        method: 'post',
        path: '/v1/admin/config/minimum-versions',
        body: {
          platform: 'android',
          channel: 'production',
          minimumVersion: '1.2.3',
          recommendedVersion: '1.3.0',
          reason: 'security release policy',
        },
      },
      {
        method: 'post',
        path: '/v1/admin/holidays/datasets',
        body: {
          year: 1405,
          version: '1405.1',
          source: 'official calendar source',
          records: [{ date: '1405-01-01' }],
          reason: 'annual dataset import',
        },
      },
      {
        method: 'post',
        path: '/v1/admin/templates',
        body: {
          title: 'Template',
          category: 'planning',
          content: 'Template content',
          reason: 'reviewed content draft',
        },
      },
      {
        method: 'patch',
        path: `/v1/admin/support/tickets/${ticketId}`,
        body: {
          id: ticketId,
          status: 'resolved',
          reason: 'issue resolved by support',
        },
      },
      {
        method: 'post',
        path: `/v1/admin/exports/jobs/${exportId}/retry`,
        body: { id: exportId, reason: 'transient worker failure resolved' },
      },
      {
        method: 'post',
        path: '/v1/admin/campaigns',
        body: {
          name: 'Internal campaign',
          audienceRule: { locale: 'fa-IR' },
          title: 'Notice',
          body: 'Notification body',
          scheduledAt: '2026-09-01T08:00:00.000Z',
          consentRequired: true,
          reason: 'approved communication',
        },
      },
    ];
    for (const call of calls) {
      await request(app.getHttpServer())
        [call.method](call.path)
        .set('Idempotency-Key', key)
        .send(call.body)
        .expect((response) => {
          if (response.status < 200 || response.status >= 300)
            throw new Error(`Unexpected ${response.status}: ${response.text}`);
        });
    }
  });

  it('matches the panel masked-user search contract', () =>
    request(app.getHttpServer())
      .post('/v1/admin/users/search')
      .send({ query: '+989123456789' })
      .expect(201, { items: [] }));
});
