import {
  Body,
  Controller,
  Get,
  Headers,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { AdminAuthGuard, CurrentPrincipal } from '../common/security.js';
import { AdminPermissionRequired } from './permissions.js';
import { AdminIdempotentMutation } from './admin-swagger.js';
import type { AdminPrincipal } from '../common/security.js';
import { AdminService } from './admin.service.js';
import {
  AdjustmentDto,
  AnalyticsRangeDto,
  CampaignDto,
  FeatureFlagDto,
  HolidayDatasetDto,
  MinimumVersionDto,
  ExportRetryDto,
  SearchUsersDto,
  TemplateDto,
  TicketUpdateDto,
} from './admin.dto.js';

@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AdminAuthGuard)
@Controller(['v1/admin', 'admin'])
export class AdminController {
  constructor(private readonly service: AdminService) {}

  @Get('metrics')
  @AdminPermissionRequired('analytics:read')
  @ApiOkResponse({
    schema: {
      type: 'object',
      required: [
        'users',
        'verifiedPurchases',
        'activeEntitlements',
        'openTickets',
        'queuedExports',
        'generatedAt',
      ],
    },
  })
  metrics(@Query() query: AnalyticsRangeDto) {
    return this.service.metrics(query.range);
  }
  @Get('analytics/:key')
  @AdminPermissionRequired('analytics:read')
  @ApiOkResponse({
    schema: {
      type: 'array',
      items: { type: 'object', additionalProperties: true },
    },
  })
  metric(@Param('key') key: string, @Query() query: AnalyticsRangeDto) {
    return this.service.metric(key, query.range);
  }
  @Post('users/search') @AdminPermissionRequired('users:search') search(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: SearchUsersDto,
    @Ip() ip: string,
  ) {
    return this.service.search(actor, dto, ip);
  }
  @Get('users/:id') @AdminPermissionRequired('users:read') user(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Ip() ip: string,
  ) {
    return this.service.userDetail(actor, id, ip);
  }
  @Get('users/:id/purchases')
  @AdminPermissionRequired('billing:read')
  purchases(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Ip() ip: string,
  ) {
    return this.service.timeline(actor, id, ip);
  }
  @Get('users/:id/entitlements')
  @AdminPermissionRequired('users:read')
  entitlements(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Ip() ip: string,
  ) {
    return this.service.entitlements(actor, id, ip);
  }
  @Post('users/:id/entitlements/adjust')
  @AdminPermissionRequired('entitlements:adjust')
  @AdminIdempotentMutation()
  adjust(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AdjustmentDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.adjust(actor, id, dto, ip, key);
  }

  @Get('billing/failures')
  @AdminPermissionRequired('billing:read')
  failures() {
    return this.service.billingFailures();
  }
  @Get('config/feature-flags')
  @AdminPermissionRequired('flags:read')
  flags() {
    return this.service.listFlags();
  }
  @Post('config/feature-flags')
  @AdminPermissionRequired('flags:write')
  @AdminIdempotentMutation()
  saveFlag(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: FeatureFlagDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.saveFlag(actor, dto, ip, key);
  }
  @Get('config/minimum-versions')
  @AdminPermissionRequired('versions:read')
  versions() {
    return this.service.listVersions();
  }
  @Post('config/minimum-versions')
  @AdminPermissionRequired('versions:write')
  @AdminIdempotentMutation()
  saveVersion(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: MinimumVersionDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.saveVersion(actor, dto, ip, key);
  }

  @Get('holidays/datasets')
  @AdminPermissionRequired('holidays:read')
  holidays() {
    return this.service.listHolidays();
  }
  @Post('holidays/datasets')
  @AdminPermissionRequired('holidays:write')
  @AdminIdempotentMutation()
  saveHoliday(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: HolidayDatasetDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.saveHoliday(actor, dto, ip, key);
  }
  @Get('templates') @AdminPermissionRequired('templates:read') templates() {
    return this.service.listTemplates();
  }
  @Post('templates')
  @AdminPermissionRequired('templates:write')
  @AdminIdempotentMutation()
  saveTemplate(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: TemplateDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.saveTemplate(actor, dto, ip, key);
  }

  @Get('support/tickets') @AdminPermissionRequired('tickets:read') tickets(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Ip() ip: string,
  ) {
    return this.service.listTickets(actor, ip);
  }
  @Patch('support/tickets/:id')
  @AdminPermissionRequired('tickets:write')
  @AdminIdempotentMutation()
  updateTicket(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: TicketUpdateDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.updateTicket(actor, id, dto, ip, key);
  }
  @Get('exports/jobs')
  @AdminPermissionRequired('exports:read')
  exports(@CurrentPrincipal() actor: AdminPrincipal, @Ip() ip: string) {
    return this.service.listExports(actor, ip);
  }
  @Post('exports/jobs/:id/retry')
  @AdminPermissionRequired('exports:write')
  @AdminIdempotentMutation()
  retryExport(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ExportRetryDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.retryExport(actor, id, dto.reason, ip, key);
  }

  @Get('campaigns') @AdminPermissionRequired('campaigns:read') campaigns() {
    return this.service.listCampaigns();
  }
  @Post('campaigns')
  @AdminPermissionRequired('campaigns:write')
  @AdminIdempotentMutation()
  createCampaign(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Body() dto: CampaignDto,
    @Ip() ip: string,
    @Headers('idempotency-key') key?: string,
  ) {
    return this.service.createCampaign(actor, dto, ip, key);
  }
  @Get('audit/events') @AdminPermissionRequired('audit:read') audit(
    @CurrentPrincipal() actor: AdminPrincipal,
    @Ip() ip: string,
  ) {
    return this.service.auditEvents(actor, ip);
  }
}
