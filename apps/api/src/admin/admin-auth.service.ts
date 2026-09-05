import { Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { hash, verify } from 'argon2';
import { randomBytes, randomUUID } from 'node:crypto';
import { Repository } from 'typeorm';
import { decrypt, hmac, verifyTotp } from '../common/crypto.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { AdminSessionEntity, AdminUserEntity } from '../database/entities.js';
import { AdminLoginDto } from './admin.dto.js';
import { effectivePermissions } from './permissions.js';

@Injectable()
export class AdminAuthService {
  constructor(
    @InjectRepository(AdminUserEntity)
    private readonly admins: Repository<AdminUserEntity>,
    @InjectRepository(AdminSessionEntity)
    private readonly sessions: Repository<AdminSessionEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  async login(dto: AdminLoginDto, ip: string) {
    const admin = await this.admins.findOneBy({
      email: dto.email.trim().toLowerCase(),
    });
    if (
      !admin ||
      admin.status !== 'active' ||
      !admin.mfaVerified ||
      !(await verify(admin.passwordHash, dto.password))
    ) {
      throw new UnauthorizedException('ADMIN_CREDENTIALS_INVALID');
    }
    let secret: string;
    try {
      secret = decrypt(
        admin.mfaSecretCiphertext,
        this.env.adminMfaEncryptionKey,
      );
    } catch {
      throw new UnauthorizedException('ADMIN_CREDENTIALS_INVALID');
    }
    if (!verifyTotp(secret, dto.mfaCode))
      throw new UnauthorizedException('ADMIN_MFA_INVALID');
    const token = randomBytes(32).toString('base64url');
    const now = new Date();
    const session = await this.sessions.save(
      this.sessions.create({
        id: randomUUID(),
        adminId: admin.id,
        tokenHash: await hash(token),
        mfaVerifiedAt: now,
        expiresAt: new Date(
          now.getTime() + this.env.adminSessionTtlSeconds * 1000,
        ),
        lastSeenAt: now,
        ipHash: hmac(ip, this.env.otpPepper),
        revokedAt: null,
      }),
    );
    return {
      accessToken: `${session.id}.${token}`,
      expiresIn: this.env.adminSessionTtlSeconds,
    };
  }

  async me(adminId: string) {
    const admin = await this.admins.findOneByOrFail({ id: adminId });
    const role = admin.roles[0];
    return {
      id: admin.id,
      displayName: admin.displayName,
      role,
      permissions: effectivePermissions(admin.roles),
    };
  }

  async logout(sessionId: string): Promise<void> {
    await this.sessions.update({ id: sessionId }, { revokedAt: new Date() });
  }
}
