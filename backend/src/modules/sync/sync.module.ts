import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { BudgetEntity } from '../../database/entities/budget.entity';
import { SyncIdempotencyEntity } from '../../database/entities/sync-idempotency.entity';
import { TransactionEntity } from '../../database/entities/transaction.entity';
import { SyncController } from './sync.controller';
import { SyncService } from './sync.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      TransactionEntity,
      BudgetEntity,
      SyncIdempotencyEntity,
    ]),
  ],
  controllers: [SyncController],
  providers: [SyncService],
})
export class SyncModule {}
