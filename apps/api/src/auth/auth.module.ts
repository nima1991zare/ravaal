import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';
import {
  AdminUserEntity,
  AdminSessionEntity,
  DeviceEntity,
  OtpChallengeEntity,
  RefreshTokenHistoryEntity,
  SessionEntity,
  UserEntity,
} from '../database/entities.js';
import { AdminAuthGuard, UserAuthGuard } from '../common/security.js';
import { AuthController, SessionsController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { OtpService } from './otp.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      UserEntity,
      DeviceEntity,
      SessionEntity,
      RefreshTokenHistoryEntity,
      OtpChallengeEntity,
      AdminUserEntity,
      AdminSessionEntity,
    ]),
    JwtModule.registerAsync({
      inject: [ENVIRONMENT],
      useFactory: (env: Environment) => ({
        secret: env.jwtAccessSecret,
        signOptions: {
          expiresIn: env.jwtAccessTtl as never,
          issuer: env.jwtIssuer,
          audience: env.jwtAudience,
          algorithm: 'HS256',
        },
        verifyOptions: {
          issuer: env.jwtIssuer,
          audience: env.jwtAudience,
          algorithms: ['HS256'],
        },
      }),
    }),
  ],
  controllers: [AuthController, SessionsController],
  providers: [AuthService, OtpService, UserAuthGuard, AdminAuthGuard],
  exports: [JwtModule, UserAuthGuard, AdminAuthGuard],
})
export class AuthModule {}
