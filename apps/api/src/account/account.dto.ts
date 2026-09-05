import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, Length } from 'class-validator';

export class ExportRequestDto {
  @ApiProperty({ enum: ['json'] }) @IsIn(['json']) format: string;
}

export class DeleteRequestDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(3, 256)
  reason?: string;
}

export class SupportTicketDto {
  @ApiProperty()
  @IsIn(['billing', 'account', 'sync', 'other'])
  category: string;
  @ApiProperty() @IsString() @Length(3, 4000) message: string;
}
