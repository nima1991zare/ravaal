import {
  BadRequestException,
  Controller,
  Get,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { InjectRepository } from '@nestjs/typeorm';
import { MoreThan, Repository } from 'typeorm';
import { CurrentPrincipal, UserAuthGuard } from '../common/security.js';
import type { UserPrincipal } from '../common/security.js';
import {
  FeatureFlagEntity,
  EntitlementSnapshotEntity,
  HolidayDatasetEntity,
  TemplateEntity,
} from '../database/entities.js';

@ApiTags('content')
@ApiBearerAuth()
@UseGuards(UserAuthGuard)
@Controller('v1')
export class ContentController {
  constructor(
    @InjectRepository(FeatureFlagEntity)
    private readonly flags: Repository<FeatureFlagEntity>,
    @InjectRepository(HolidayDatasetEntity)
    private readonly holidays: Repository<HolidayDatasetEntity>,
    @InjectRepository(TemplateEntity)
    private readonly templates: Repository<TemplateEntity>,
    @InjectRepository(EntitlementSnapshotEntity)
    private readonly entitlements: Repository<EntitlementSnapshotEntity>,
  ) {}

  @Get('feature-flags')
  async featureFlags() {
    const rows = await this.flags.find({
      where: { environment: process.env.NODE_ENV ?? 'development' },
      take: 500,
    });
    return rows.map((flag) => ({
      key: flag.key,
      enabled: flag.enabled && !flag.killSwitch,
      enabledPercentage: flag.enabledPercentage,
      minimumVersion: flag.minimumVersion,
      maximumVersion: flag.maximumVersion,
      entitlementRequired: flag.entitlementRequired,
    }));
  }

  @Get('holidays')
  holidaysList() {
    return this.holidays.find({
      where: { status: 'published' },
      order: { effectiveDate: 'DESC' },
      take: 20,
    });
  }

  @Get('templates')
  async templatesList(
    @CurrentPrincipal() principal: UserPrincipal,
    @Query('locale') locale = 'fa-IR',
  ) {
    if (!/^[a-z]{2}(?:-[A-Z]{2})?$/.test(locale))
      throw new BadRequestException('LOCALE_INVALID');
    const premium = await this.entitlements.existsBy({
      userId: principal.sub,
      productId: 'ravaal_premium_30d',
      endsAt: MoreThan(new Date()),
    });
    return this.templates.find({
      where: premium
        ? [
            { locale, published: true, premium: false },
            { locale, published: true, premium: true },
          ]
        : { locale, published: true, premium: false },
      order: { category: 'ASC', version: 'DESC' },
      take: 200,
    });
  }
}
