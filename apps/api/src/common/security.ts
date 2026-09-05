import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { Request } from 'express';
import { Repository } from 'typeorm';
import {
  AdminSessionEntity,
  AdminUserEntity,
  DeviceEntity,
  SessionEntity,
  UserEntity,
} from '../database/entities.js';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import { Inject } from '@nestjs/common';
import { verify } from 'argon2';
import { hmac } from './crypto.js';
import { effectivePermissions } from '../admin/permissions.js';
import type { AdminPermission } from '../admin/permissions.js';

export type UserPrincipal = {
  kind: 'user';
  sub: string;
  sid: string;
  did: string;
};
export type AdminPrincipal = {
  kind: 'admin';
  adminId: string;
  sessionId: string;
  roles: string[];
  permissions: AdminPermission[];
};
export type Principal = UserPrincipal | AdminPrincipal;
export type AuthenticatedRequest = Request & {
  principal: Principal;
  traceId?: string;
};

export const Public = () => SetMetadata('public', true);
export const CurrentPrincipal = createParamDecorator(
  (_data: unknown, context: ExecutionContext) =>
    context.switchToHttp().getRequest<AuthenticatedRequest>().principal,
);

function bearer(request: Request): string {
  const value = request.headers.authorization;
  if (!value?.startsWith('Bearer '))
    throw new UnauthorizedException('AUTH_REQUIRED');
  return value.slice(7);
}

@Injectable()
export class UserAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    @InjectRepository(SessionEntity)
    private readonly sessions: Repository<SessionEntity>,
    @InjectRepository(DeviceEntity)
    private readonly devices: Repository<DeviceEntity>,
    @InjectRepository(UserEntity)
    private readonly users: Repository<UserEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    if (
      this.reflector.getAllAndOverride<boolean>('public', [
        context.getHandler(),
        context.getClass(),
      ])
    )
      return true;
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    let principal: UserPrincipal;
    try {
      principal = await this.jwt.verifyAsync<UserPrincipal>(bearer(request), {
        issuer: this.env.jwtIssuer,
        audience: this.env.jwtAudience,
        algorithms: ['HS256'],
      });
    } catch {
      throw new UnauthorizedException('ACCESS_TOKEN_INVALID');
    }
    if (
      principal.kind !== 'user' ||
      !principal.sub ||
      !principal.sid ||
      !principal.did
    ) {
      throw new UnauthorizedException('ACCESS_TOKEN_INVALID');
    }
    const [session, device, user] = await Promise.all([
      this.sessions.findOneBy({ id: principal.sid, userId: principal.sub }),
      this.devices.findOneBy({ id: principal.did, userId: principal.sub }),
      this.users.findOneBy({ id: principal.sub }),
    ]);
    if (
      !session ||
      session.revokedAt ||
      session.expiresAt <= new Date() ||
      session.deviceId !== principal.did ||
      !device ||
      device.revokedAt ||
      !user ||
      user.status !== 'active'
    ) {
      throw new UnauthorizedException('SESSION_REVOKED');
    }
    request.principal = principal;
    return true;
  }
}

@Injectable()
export class AdminAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    @InjectRepository(AdminUserEntity)
    private readonly admins: Repository<AdminUserEntity>,
    @InjectRepository(AdminSessionEntity)
    private readonly sessions: Repository<AdminSessionEntity>,
    @Inject(ENVIRONMENT) private readonly env: Environment,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const raw = bearer(request);
    const separator = raw.indexOf('.');
    if (separator < 1) throw new UnauthorizedException('ADMIN_AUTH_REQUIRED');
    const session = await this.sessions.findOneBy({
      id: raw.slice(0, separator),
    });
    if (
      !session ||
      session.revokedAt ||
      session.expiresAt <= new Date() ||
      session.ipHash !== hmac(request.ip ?? 'unknown', this.env.otpPepper) ||
      !(await verify(session.tokenHash, raw.slice(separator + 1)))
    ) {
      throw new UnauthorizedException('ADMIN_AUTH_REQUIRED');
    }
    const admin = await this.admins.findOneBy({ id: session.adminId });
    if (
      !admin ||
      admin.status !== 'active' ||
      !admin.mfaVerified ||
      Date.now() - session.mfaVerifiedAt.getTime() > 8 * 60 * 60_000
    ) {
      throw new UnauthorizedException('ADMIN_AUTH_REQUIRED');
    }
    const required = this.reflector.getAllAndOverride<AdminPermission>(
      'adminPermission',
      [context.getHandler(), context.getClass()],
    );
    const permissions = effectivePermissions(admin.roles);
    if (required && !permissions.includes(required)) {
      throw new ForbiddenException('ADMIN_PERMISSION_REQUIRED');
    }
    session.lastSeenAt = new Date();
    await this.sessions.save(session);
    request.principal = {
      kind: 'admin',
      adminId: admin.id,
      sessionId: session.id,
      roles: admin.roles,
      permissions,
    };
    return true;
  }
}
