import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsDefined,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  Max,
  Min,
} from 'class-validator';

export class AdminLoginDto {
  @ApiProperty() @Matches(/^[^@\s]+@[^@\s]+\.[^@\s]+$/) email: string;
  @ApiProperty() @IsString() @Length(12, 256) password: string;
  @ApiProperty() @Matches(/^\d{6}$/) mfaCode: string;
}

export class AdminLoginResponseDto {
  @ApiProperty() accessToken: string;
  @ApiProperty({ minimum: 300, maximum: 28_800 }) expiresIn: number;
}

export class AdminMeResponseDto {
  @ApiProperty() id: string;
  @ApiProperty() displayName: string;
  @ApiProperty({ enum: ['support', 'content', 'finance', 'analyst', 'owner'] })
  role: string;
  @ApiProperty({ type: [String] }) permissions: string[];
}

export class ReasonDto {
  @ApiProperty() @IsString() @Length(5, 500) reason: string;
}

export class SearchUsersDto {
  @ApiProperty() @IsString() @Length(3, 128) query: string;
}

export class AnalyticsRangeDto {
  @ApiProperty({ enum: ['7d', '30d', '90d'], default: '30d' })
  @IsIn(['7d', '30d', '90d'])
  range: '7d' | '30d' | '90d' = '30d';
}

export class AdjustmentDto extends ReasonDto {
  @ApiProperty({ enum: ['grant', 'revoke'] })
  @IsIn(['grant', 'revoke'])
  action: 'grant' | 'revoke';
  @ApiProperty() @IsInt() @Min(-365) @Max(365) days: number;
}

export class FeatureFlagDto extends ReasonDto {
  @ApiProperty() @Matches(/^[a-z][a-z0-9_.-]{2,63}$/) key: string;
  @ApiProperty()
  @IsIn(['development', 'staging', 'production'])
  environment: string;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() enabled?: boolean;
  @ApiProperty() @IsInt() @Min(0) @Max(100) enabledPercentage: number;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(1, 32)
  minimumVersion?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(1, 32)
  maximumVersion?: string;
  @ApiPropertyOptional() @IsOptional() entitlementRequired?: string | boolean;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() killSwitch?: boolean;
}

export class HolidayDatasetDto extends ReasonDto {
  @ApiProperty() @IsInt() @Min(1400) @Max(1500) year: number;
  @ApiProperty() @IsString() @Length(1, 32) version: string;
  @ApiProperty() @IsString() @Length(5, 500) source: string;
  @ApiProperty() @IsDefined() records: Record<string, unknown> | unknown[];
}

export class TemplateDto extends ReasonDto {
  @ApiProperty() @IsString() @Length(2, 200) title: string;
  @ApiProperty() @IsString() @Length(2, 64) category: string;
  @ApiProperty() @IsString() @Length(2, 20_000) content: string;
  @ApiPropertyOptional()
  @IsOptional()
  @Matches(/^[a-z]{2}(?:-[A-Z]{2})?$/)
  locale?: string;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() premium?: boolean;
}

export class TicketUpdateDto extends ReasonDto {
  @ApiPropertyOptional() @IsOptional() @IsUUID() id?: string;
  @ApiProperty()
  @IsIn(['open', 'in_progress', 'waiting_user', 'resolved', 'closed'])
  status: string;
  @ApiPropertyOptional() @IsOptional() @IsUUID() assignedTo?: string;
}

export class ExportRetryDto extends ReasonDto {
  @ApiPropertyOptional() @IsOptional() @IsUUID() id?: string;
}

export class MinimumVersionDto extends ReasonDto {
  @ApiProperty() @IsIn(['android', 'ios', 'web']) platform: string;
  @ApiProperty() @IsIn(['production', 'beta']) channel: string;
  @ApiProperty() @Matches(/^\d+\.\d+\.\d+$/) minimumVersion: string;
  @ApiProperty() @Matches(/^\d+\.\d+\.\d+$/) recommendedVersion: string;
  @ApiPropertyOptional()
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}T/)
  forceAfter?: string;
}

export class CampaignDto extends ReasonDto {
  @ApiProperty() @IsString() @Length(2, 100) name: string;
  @ApiProperty() @IsObject() audienceRule: Record<string, unknown>;
  @ApiProperty() @IsString() @Length(2, 200) title: string;
  @ApiProperty() @IsString() @Length(2, 2000) body: string;
  @ApiProperty() @IsBoolean() consentRequired: boolean;
  @ApiProperty() @Matches(/^\d{4}-\d{2}-\d{2}T/) scheduledAt: string;
}
