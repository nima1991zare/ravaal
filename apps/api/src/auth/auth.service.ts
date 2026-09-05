import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { hash, verify } from 'argon2';
import { randomBytes, randomUUID } from 'node:crypto';
import { DataSource, IsNull, Repository } from 'typeorm';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { Inject } from '@nestjs/common';
import {
  DeviceEntity,
  RefreshTokenHistoryEntity,
  SessionEntity,
  UserEntity,
} from '../database/entities.js';
import { OtpVerifyDto } from './auth.dto.js';
import { OtpService } from './otp.service.js';
import { normalizeIranianPhone } from './phone.js';

export type TokenPair = {
  accessToken: string;
  refreshToken: string;
  accessExpiresInSeconds: number;
};

@Injectable()
export class AuthService {
  constructor(
    private readonly otp: OtpService,
    private readonly jwt: JwtService,
    private readonly dataSource: DataSource,
    @InjectRepository(SessionEntity)
    private readonly sessions: Repository<SessionEntity>,
    @InjectRepository(DeviceEntity)
    private readonly devices: Repository<DeviceEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  normalize(phone: string): string {
    return normalizeIranianPhone(phone);
  }

  private async tokens(session: SessionEntity): Promise<TokenPair> {
    const secret = randomBytes(32).toString('base64url');
    session.previousTokenHash = session.tokenHash || null;
    session.tokenHash = await hash(secret);
    session.lastUsedAt = new Date();
    await this.sessions.save(session);
    const accessToken = await this.jwt.signAsync({
      kind: 'user',
      sub: session.userId,
      sid: session.id,
      did: session.deviceId,
    });
    return {
      accessToken,
      refreshToken: `${session.id}.${secret}`,
      accessExpiresInSeconds: this.env.accessTtlSeconds,
    };
  }

  async verifyOtp(dto: OtpVerifyDto, ip: string): Promise<TokenPair> {
    const phone = this.normalize(dto.phone);
    await this.otp.consume(
      dto.challengeId,
      phone,
      dto.code,
      dto.installationId,
      ip,
    );
    const session = await this.dataSource.transaction(async (manager) => {
      let user = await manager.findOne(UserEntity, {
        where: { phoneE164: phone },
      });
      if (!user)
        user = await manager.save(
          UserEntity,
          manager.create(UserEntity, {
            id: randomUUID(),
            phoneE164: phone,
            status: 'active',
            deleteAfter: null,
          }),
        );
      if (user.status !== 'active')
        throw new UnauthorizedException('ACCOUNT_UNAVAILABLE');
      let device = await manager.findOne(DeviceEntity, {
        where: { userId: user.id, installationId: dto.installationId },
      });
      if (!device) {
        device = manager.create(DeviceEntity, {
          id: randomUUID(),
          userId: user.id,
          installationId: dto.installationId,
        });
      }
      Object.assign(device, {
        platform: dto.platform,
        appVersion: dto.appVersion,
        lastSeenAt: new Date(),
        revokedAt: null,
      });
      await manager.save(DeviceEntity, device);
      return manager.save(
        SessionEntity,
        manager.create(SessionEntity, {
          id: randomUUID(),
          userId: user.id,
          deviceId: device.id,
          familyId: randomUUID(),
          tokenHash: '',
          previousTokenHash: null,
          reuseDetectedAt: null,
          expiresAt: new Date(Date.now() + this.env.refreshTtlDays * 86400000),
          revokedAt: null,
          lastUsedAt: new Date(),
        }),
      );
    });
    return this.tokens(session);
  }

  private parseRefresh(raw: string): [string, string] {
    const separator = raw.indexOf('.');
    if (separator < 1) throw new UnauthorizedException('REFRESH_TOKEN_INVALID');
    return [raw.slice(0, separator), raw.slice(separator + 1)];
  }

  async refresh(raw: string): Promise<TokenPair> {
    const [sessionId, secret] = this.parseRefresh(raw);
    const result = await this.dataSource.transaction(async (manager) => {
      const session = await manager.findOne(SessionEntity, {
        where: { id: sessionId },
        lock: { mode: 'pessimistic_write' },
      });
      if (!session || session.revokedAt || session.expiresAt <= new Date())
        throw new UnauthorizedException('REFRESH_TOKEN_INVALID');
      if (!(await verify(session.tokenHash, secret))) {
        const history = await manager.find(RefreshTokenHistoryEntity, {
          where: { sessionId: session.id },
          order: { rotatedAt: 'DESC' },
        });
        let reused = false;
        for (const item of history) {
          if (
            item.expiresAt > new Date() &&
            (await verify(item.tokenHash, secret))
          ) {
            reused = true;
            break;
          }
        }
        if (reused) {
          const now = new Date();
          await manager.update(
            SessionEntity,
            { familyId: session.familyId, revokedAt: IsNull() },
            { revokedAt: now, reuseDetectedAt: now },
          );
          return { reuseDetected: true } as const;
        }
        throw new UnauthorizedException('REFRESH_TOKEN_INVALID');
      }
      const nextSecret = randomBytes(32).toString('base64url');
      await manager.save(
        RefreshTokenHistoryEntity,
        manager.create(RefreshTokenHistoryEntity, {
          id: randomUUID(),
          sessionId: session.id,
          familyId: session.familyId,
          tokenHash: session.tokenHash,
          rotatedAt: new Date(),
          expiresAt: session.expiresAt,
        }),
      );
      session.previousTokenHash = session.tokenHash;
      session.tokenHash = await hash(nextSecret);
      session.lastUsedAt = new Date();
      await manager.save(SessionEntity, session);
      const accessToken = await this.jwt.signAsync({
        kind: 'user',
        sub: session.userId,
        sid: session.id,
        did: session.deviceId,
      });
      return {
        accessToken,
        refreshToken: `${session.id}.${nextSecret}`,
        accessExpiresInSeconds: this.env.accessTtlSeconds,
      };
    });
    if ('reuseDetected' in result)
      throw new ConflictException('REFRESH_TOKEN_REUSE_DETECTED');
    return result;
  }

  async logout(sessionId: string): Promise<void> {
    await this.sessions.update({ id: sessionId }, { revokedAt: new Date() });
  }
  async logoutAll(userId: string): Promise<void> {
    await this.sessions.update(
      { userId, revokedAt: IsNull() },
      { revokedAt: new Date() },
    );
  }

  async listSessions(userId: string) {
    const sessions = await this.sessions.find({
      where: { userId },
      order: { createdAt: 'DESC' },
      take: 100,
    });
    const devices = new Map(
      (await this.devices.find({ where: { userId } })).map((device) => [
        device.id,
        device,
      ]),
    );
    return sessions.map((session) => ({
      id: session.id,
      deviceId: session.deviceId,
      platform: devices.get(session.deviceId)?.platform,
      appVersion: devices.get(session.deviceId)?.appVersion,
      lastUsedAt: session.lastUsedAt,
      expiresAt: session.expiresAt,
      revokedAt: session.revokedAt,
    }));
  }

  async revokeDevice(userId: string, deviceId: string): Promise<void> {
    const result = await this.devices.update(
      { id: deviceId, userId },
      { revokedAt: new Date() },
    );
    if (!result.affected) throw new UnauthorizedException('DEVICE_NOT_FOUND');
    await this.sessions.update(
      { deviceId, userId, revokedAt: IsNull() },
      { revokedAt: new Date() },
    );
  }
}
