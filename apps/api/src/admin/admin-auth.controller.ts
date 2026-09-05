import {
  Body,
  Controller,
  Get,
  HttpCode,
  Ip,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { AdminAuthGuard, CurrentPrincipal } from '../common/security.js';
import type { AdminPrincipal } from '../common/security.js';
import { AdminAuthService } from './admin-auth.service.js';
import {
  AdminLoginDto,
  AdminLoginResponseDto,
  AdminMeResponseDto,
} from './admin.dto.js';

@ApiTags('admin-auth')
@Controller(['v1/admin/auth', 'admin/auth'])
export class AdminAuthController {
  constructor(private readonly auth: AdminAuthService) {}
  @Post('login')
  @HttpCode(200)
  @ApiOkResponse({ type: AdminLoginResponseDto })
  login(@Body() dto: AdminLoginDto, @Ip() ip: string) {
    return this.auth.login(dto, ip);
  }
  @Get('me')
  @ApiBearerAuth()
  @UseGuards(AdminAuthGuard)
  @ApiOkResponse({ type: AdminMeResponseDto })
  me(@CurrentPrincipal() principal: AdminPrincipal) {
    return this.auth.me(principal.adminId);
  }
  @Post('logout')
  @HttpCode(204)
  @ApiBearerAuth()
  @UseGuards(AdminAuthGuard)
  logout(@CurrentPrincipal() principal: AdminPrincipal) {
    return this.auth.logout(principal.sessionId);
  }
}
