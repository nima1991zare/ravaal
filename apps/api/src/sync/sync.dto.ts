import { Type } from 'class-transformer';
import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsUUID,
  Matches,
  Max,
  Min,
  ValidateNested,
} from 'class-validator';

const ENTITY_TYPES = [
  'task',
  'project',
  'section',
  'tag',
  'note',
  'habit',
  'habit_entry',
  'routine',
  'calendar_event',
  'time_block',
];

export class SyncOperationDto {
  @ApiProperty({ example: 1 }) @IsInt() @Min(1) @Max(1) schemaVersion: number;
  @ApiProperty() @IsUUID() idempotencyKey: string;
  @ApiProperty({ enum: ENTITY_TYPES }) @IsIn(ENTITY_TYPES) entityType: string;
  @ApiProperty() @IsUUID() entityId: string;
  @ApiProperty({ enum: ['upsert', 'delete'] })
  @IsIn(['upsert', 'delete'])
  mutation: 'upsert' | 'delete';
  @ApiProperty() @IsInt() @Min(0) baseRevision: number;
  @ApiProperty()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(64)
  @Matches(/^[a-z][a-zA-Z0-9_]{0,63}$/, { each: true })
  changedFields: string[];
  @ApiProperty() @IsObject() payload: Record<string, unknown>;
  @ApiProperty() @Matches(/^\d{4}-\d{2}-\d{2}T/) clientTimestamp: string;
}

export class ResolveConflictDto {
  @ApiProperty({ enum: ['local', 'remote', 'merged'] })
  @IsIn(['local', 'remote', 'merged'])
  resolution: 'local' | 'remote' | 'merged';
  @ApiProperty({ required: false }) @IsOptional() @IsObject() payload?: Record<
    string,
    unknown
  >;
}

export class SyncDto {
  @ApiProperty() @Matches(/^\d+$/) cursor: string;
  @ApiProperty() @IsUUID() deviceId: string;
  @ApiProperty({ type: [SyncOperationDto] })
  @IsArray()
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => SyncOperationDto)
  operations: SyncOperationDto[];
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(500) limit = 200;
}
