import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsString,
  Length,
  Matches,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export class VerifyPurchaseDto {
  @ApiProperty({ example: 'ravaal_premium_30d' })
  @Matches(/^ravaal_premium_30d$/)
  productId: string;
  @ApiProperty() @IsString() @Length(16, 4096) purchaseToken: string;
}

export class RestoreDto {
  @ApiProperty({ type: [VerifyPurchaseDto] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(20)
  @ValidateNested({ each: true })
  @Type(() => VerifyPurchaseDto)
  purchases: VerifyPurchaseDto[];
}
