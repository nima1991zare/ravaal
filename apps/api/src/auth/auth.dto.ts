import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  Length,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';

export class DeviceDto {
  @ApiProperty() @IsString() @Length(8, 128) installationId: string;
  @ApiProperty({ enum: ['android', 'ios', 'web'] })
  @IsIn(['android', 'ios', 'web'])
  platform: string;
  @ApiProperty() @IsString() @Length(1, 32) appVersion: string;
}

export class OtpRequestDto extends DeviceDto {
  @ApiProperty({ example: '+989*********' })
  @IsString()
  @MinLength(10)
  @MaxLength(24)
  phone: string;
}

export class OtpVerifyDto extends OtpRequestDto {
  @ApiProperty() @Matches(/^\d{6}$/) code: string;
  @ApiProperty() @Matches(/^[0-9a-f-]{36}$/i) challengeId: string;
}

export class RefreshDto {
  @ApiProperty()
  @IsString()
  @MinLength(40)
  @MaxLength(512)
  refreshToken: string;
}

export class LogoutDto {
  @ApiPropertyOptional() @IsOptional() @IsString() refreshToken?: string;
}
