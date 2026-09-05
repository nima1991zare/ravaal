import {
  Body,
  Controller,
  Get,
  HttpCode,
  Ip,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentPrincipal, Public, UserAuthGuard } from '../common/security.js';
import type { UserPrincipal } from '../common/security.js';
import { AuthService } from './auth.service.js';
import {
  LogoutDto,
  OtpRequestDto,
  OtpVerifyDto,
  RefreshDto,
} from './auth.dto.js';
import { OtpService } from './otp.service.js';

@ApiTags('auth')
@Controller('v1/auth')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly otp: OtpService,
  ) {}

  @Public()
  @Post('otp/request')
  @HttpCode(202)
  requestOtp(@Body() dto: OtpRequestDto, @Ip() ip: string) {
    return this.otp.request(
      this.auth.normalize(dto.phone),
      dto.installationId,
      ip,
    );
  }

  @Public()
  @Post('otp/verify')
  @HttpCode(200)
  verifyOtp(@Body() dto: OtpVerifyDto, @Ip() ip: string) {
    return this.auth.verifyOtp(dto, ip);
  }

  @Public()
  @Post('refresh')
  @HttpCode(200)
  refresh(@Body() dto: RefreshDto) {
    return this.auth.refresh(dto.refreshToken);
  }

  @ApiBearerAuth()
  @UseGuards(UserAuthGuard)
  @Post('logout')
  @HttpCode(204)
  async logout(
    @CurrentPrincipal() principal: UserPrincipal,
    @Body() _dto: LogoutDto,
  ): Promise<void> {
    await this.auth.logout(principal.sid);
  }

  @ApiBearerAuth()
  @UseGuards(UserAuthGuard)
  @Post('logout-all')
  @HttpCode(204)
  logoutAll(@CurrentPrincipal() principal: UserPrincipal) {
    return this.auth.logoutAll(principal.sub);
  }
}

@ApiTags('sessions')
@ApiBearerAuth()
@UseGuards(UserAuthGuard)
@Controller('v1')
export class SessionsController {
  constructor(private readonly auth: AuthService) {}
  @Get('sessions') list(@CurrentPrincipal() principal: UserPrincipal) {
    return this.auth.listSessions(principal.sub);
  }
  @Post('devices/:id/revoke')
  @HttpCode(204)
  revoke(
    @CurrentPrincipal() principal: UserPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.auth.revokeDevice(principal.sub, id);
  }
}
