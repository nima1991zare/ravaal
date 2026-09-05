import {
  Body,
  Controller,
  Get,
  Headers,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentPrincipal, UserAuthGuard } from '../common/security.js';
import type { UserPrincipal } from '../common/security.js';
import { BillingService } from './billing.service.js';
import { RestoreDto, VerifyPurchaseDto } from './billing.dto.js';

@ApiTags('billing')
@ApiBearerAuth()
@UseGuards(UserAuthGuard)
@Controller('v1')
export class BillingController {
  constructor(private readonly billing: BillingService) {}
  @Get('entitlement') entitlement(
    @CurrentPrincipal() principal: UserPrincipal,
  ) {
    return this.billing.entitlement(principal.sub);
  }
  @Post('billing/myket/verify') verify(
    @CurrentPrincipal() principal: UserPrincipal,
    @Body() dto: VerifyPurchaseDto,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.billing.verify(
      principal.sub,
      dto,
      this.billing.validateKey(key),
    );
  }
  @Post('billing/myket/restore') restore(
    @CurrentPrincipal() principal: UserPrincipal,
    @Body() dto: RestoreDto,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.billing.restore(
      principal.sub,
      dto,
      this.billing.validateKey(key),
    );
  }
}
