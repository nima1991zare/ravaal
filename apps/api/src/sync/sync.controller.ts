import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentPrincipal, UserAuthGuard } from '../common/security.js';
import type { UserPrincipal } from '../common/security.js';
import { ResolveConflictDto, SyncDto } from './sync.dto.js';
import { SyncService } from './sync.service.js';

@ApiTags('sync')
@ApiBearerAuth()
@UseGuards(UserAuthGuard)
@Controller('v1/sync')
export class SyncController {
  constructor(private readonly service: SyncService) {}
  @Post() sync(
    @CurrentPrincipal() principal: UserPrincipal,
    @Body() dto: SyncDto,
  ) {
    return this.service.sync(principal.sub, principal.did, dto);
  }
  @Get('conflicts') conflicts(@CurrentPrincipal() principal: UserPrincipal) {
    return this.service.listConflicts(principal.sub);
  }
  @Get('conflicts/:id') conflict(
    @CurrentPrincipal() principal: UserPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.service.conflict(principal.sub, id);
  }
  @Post('conflicts/:id/resolve') resolve(
    @CurrentPrincipal() principal: UserPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResolveConflictDto,
  ) {
    return this.service.resolve(principal.sub, principal.did, id, dto);
  }
}
