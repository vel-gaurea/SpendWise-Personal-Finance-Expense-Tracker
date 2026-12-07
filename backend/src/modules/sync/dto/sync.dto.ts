import { Type } from 'class-transformer';
import {
  IsArray,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';

export class SyncPushItemDto {
  @IsUUID()
  outboxId!: string;

  @IsString()
  @MaxLength(128)
  idempotencyKey!: string;

  @IsIn(['transaction', 'budget'])
  entityType!: 'transaction' | 'budget';

  @IsUUID()
  entityId!: string;

  @IsIn(['create', 'update', 'delete'])
  operation!: 'create' | 'update' | 'delete';

  @IsInt()
  @Min(0)
  expectedVersion!: number;

  @IsOptional()
  @IsObject()
  payload?: Record<string, unknown>;
}

export class SyncPushDto {
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => SyncPushItemDto)
  changes!: SyncPushItemDto[];
}
