import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentPrincipal, UserAuthGuard } from '../common/security.js';
import type { UserPrincipal } from '../common/security.js';
import { AccountService } from './account.service.js';
import {
  DeleteRequestDto,
  ExportRequestDto,
  SupportTicketDto,
} from './account.dto.js';

@ApiTags('account')
@ApiBearerAuth()
@UseGuards(UserAuthGuard)
@Controller('v1')
export class AccountController {
  constructor(private readonly service: AccountService) {}
  @Post('account/export')
  @HttpCode(202)
  export(
    @CurrentPrincipal() principal: UserPrincipal,
    @Headers('idempotency-key') key: string | undefined,
    @Body() dto: ExportRequestDto,
  ) {
    return this.service.requestExport(
      principal.sub,
      this.service.key(key),
      dto,
    );
  }
  @Get('account/exports') exports(
    @CurrentPrincipal() principal: UserPrincipal,
  ) {
    return this.service.listExports(principal.sub);
  }
  @Get('account/exports/:id') artifact(
    @CurrentPrincipal() principal: UserPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.service.exportArtifact(principal.sub, id);
  }
  @Post('account/delete')
  @HttpCode(202)
  delete(
    @CurrentPrincipal() principal: UserPrincipal,
    @Headers('idempotency-key') key: string | undefined,
    @Body() dto: DeleteRequestDto,
  ) {
    return this.service.requestDelete(
      principal.sub,
      this.service.key(key),
      dto,
    );
  }
  @Post('support/tickets')
  ticket(
    @CurrentPrincipal() principal: UserPrincipal,
    @Body() dto: SupportTicketDto,
  ) {
    return this.service.createTicket(principal.sub, dto);
  }
  @Get('support/tickets')
  tickets(@CurrentPrincipal() principal: UserPrincipal) {
    return this.service.listTickets(principal.sub);
  }
}
