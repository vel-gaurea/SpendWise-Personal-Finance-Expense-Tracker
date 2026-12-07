import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, EntityManager, IsNull, MoreThan, Repository } from 'typeorm';
import { BudgetEntity } from '../../database/entities/budget.entity';
import { CategoryEntity } from '../../database/entities/category.entity';
import { SyncIdempotencyEntity } from '../../database/entities/sync-idempotency.entity';
import { TransactionEntity } from '../../database/entities/transaction.entity';
import { SyncPushItemDto } from './dto/sync.dto';

export interface SyncPushResultItem {
  outboxId: string;
  entityType: 'transaction' | 'budget';
  entityId: string;
  status: 'applied' | 'conflict' | 'rejected';
  serverVersion?: number;
  serverRecord?: unknown;
  reason?: string;
}

@Injectable()
export class SyncService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(TransactionEntity)
    private readonly transactionsRepo: Repository<TransactionEntity>,
    @InjectRepository(BudgetEntity)
    private readonly budgetsRepo: Repository<BudgetEntity>,
  ) {}

  async pushChanges(
    userId: string,
    changes: SyncPushItemDto[],
  ): Promise<{ serverTime: string; results: SyncPushResultItem[] }> {
    const results: SyncPushResultItem[] = [];

    for (const item of changes) {
      const result = await this.processSingleChange(userId, item);
      results.push(result);
    }

    return {
      serverTime: new Date().toISOString(),
      results,
    };
  }

  async pullChanges(userId: string, since?: string) {
    const sinceDate = since ? new Date(since) : new Date(0);
    const validSince = Number.isNaN(sinceDate.getTime())
      ? new Date(0)
      : sinceDate;

    const [transactions, budgets] = await Promise.all([
      this.transactionsRepo.find({
        where: { userId, updatedAt: MoreThan(validSince) },
        order: { updatedAt: 'ASC' },
      }),
      this.budgetsRepo.find({
        where: { userId, updatedAt: MoreThan(validSince) },
        order: { updatedAt: 'ASC' },
      }),
    ]);

    return {
      serverTime: new Date().toISOString(),
      transactions,
      budgets,
    };
  }

  private async processSingleChange(
    userId: string,
    item: SyncPushItemDto,
  ): Promise<SyncPushResultItem> {
    return this.dataSource.transaction(async (manager) => {
      const idempotencyRepo = manager.getRepository(SyncIdempotencyEntity);
      const existingKey = await idempotencyRepo.findOne({
        where: { userId, idempotencyKey: item.idempotencyKey },
      });

      if (existingKey) {
        if (item.entityType === 'transaction') {
          const current = await manager.getRepository(TransactionEntity).findOne({
            where: { id: item.entityId, userId },
          });
          return {
            outboxId: item.outboxId,
            entityType: item.entityType,
            entityId: item.entityId,
            status: 'applied',
            serverVersion: current?.version ?? 1,
            serverRecord: current ?? undefined,
          };
        } else {
          const current = await manager.getRepository(BudgetEntity).findOne({
            where: { id: item.entityId, userId },
          });
          return {
            outboxId: item.outboxId,
            entityType: item.entityType,
            entityId: item.entityId,
            status: 'applied',
            serverVersion: current?.version ?? 1,
            serverRecord: current ?? undefined,
          };
        }
      }

      const result =
        item.entityType === 'transaction'
          ? await this.applyTransactionChange(manager, userId, item)
          : await this.applyBudgetChange(manager, userId, item);

      if (result.status === 'applied') {
        await idempotencyRepo.save(
          idempotencyRepo.create({
            userId,
            idempotencyKey: item.idempotencyKey,
            entityType: item.entityType,
            entityId: item.entityId,
            operation: item.operation,
          }),
        );
      }

      return result;
    });
  }

  private async applyTransactionChange(
    manager: DataSource['manager'],
    userId: string,
    item: SyncPushItemDto,
  ): Promise<SyncPushResultItem> {
    const repo = manager.getRepository(TransactionEntity);
    const existing = await repo.findOne({ where: { id: item.entityId } });
    if (existing && existing.userId !== userId) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'rejected',
        reason: 'Ownership mismatch.',
      };
    }

    const payload = item.payload ?? {};

    if (item.operation === 'create') {
      if (existing) {
        return {
          outboxId: item.outboxId,
          entityType: item.entityType,
          entityId: item.entityId,
          status: 'conflict',
          serverVersion: existing.version,
          serverRecord: existing,
          reason: 'Transaction already exists on server.',
        };
      }

      const amountMinor = Number(payload['amountMinor'] ?? 0);
      if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
        return {
          outboxId: item.outboxId,
          entityType: item.entityType,
          entityId: item.entityId,
          status: 'rejected',
          reason: 'Invalid amountMinor.',
        };
      }

      const categoryId = String(payload['categoryId']);
      const category = await this.findActiveCategory(
        manager,
        categoryId,
        userId,
      );
      if (!category) {
        return {
          outboxId: item.outboxId,
          entityType: item.entityType,
          entityId: item.entityId,
          status: 'rejected',
          reason: 'Category does not exist.',
        };
      }

      const created = repo.create({
        id: item.entityId,
        userId,
        categoryId,
        type: payload['type'] === 'income' ? 'income' : 'expense',
        amountMinor,
        currencyCode: String(payload['currencyCode'] ?? 'INR')
          .trim()
          .toUpperCase(),
        occurredAt: new Date(String(payload['occurredAt'])),
        note:
          typeof payload['note'] === 'string' && payload['note'].trim() !== ''
            ? payload['note'].trim()
            : null,
        paymentMethod:
          typeof payload['paymentMethod'] === 'string'
            ? payload['paymentMethod']
            : null,
        version: 1,
      });
      const saved = await repo.save(created);
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'applied',
        serverVersion: saved.version,
        serverRecord: saved,
      };
    }

    if (!existing) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'rejected',
        reason: 'Transaction not found on server.',
      };
    }

    if (existing.version !== item.expectedVersion) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'conflict',
        serverVersion: existing.version,
        serverRecord: existing,
        reason: 'Server record has a newer version.',
      };
    }

    if (item.operation === 'update') {
      if (payload['categoryId'] !== undefined) {
        existing.categoryId = String(payload['categoryId']);
      }
      if (payload['type'] !== undefined) {
        existing.type = payload['type'] === 'income' ? 'income' : 'expense';
      }
      if (payload['amountMinor'] !== undefined) {
        const amt = Number(payload['amountMinor']);
        if (!Number.isInteger(amt) || amt <= 0) {
          return {
            outboxId: item.outboxId,
            entityType: item.entityType,
            entityId: item.entityId,
            status: 'rejected',
            reason: 'Invalid amountMinor.',
          };
        }
        existing.amountMinor = amt;
      }
      if (payload['currencyCode'] !== undefined) {
        existing.currencyCode = String(payload['currencyCode'])
          .trim()
          .toUpperCase();
      }
      if (payload['occurredAt'] !== undefined) {
        existing.occurredAt = new Date(String(payload['occurredAt']));
      }
      if ('note' in payload) {
        existing.note =
          typeof payload['note'] === 'string' && payload['note'].trim() !== ''
            ? payload['note'].trim()
            : null;
      }
      if ('paymentMethod' in payload) {
        existing.paymentMethod =
          typeof payload['paymentMethod'] === 'string'
            ? payload['paymentMethod']
            : null;
      }
      existing.version += 1;
      const saved = await repo.save(existing);
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'applied',
        serverVersion: saved.version,
        serverRecord: saved,
      };
    }

    // delete
    existing.deletedAt = new Date();
    existing.version += 1;
    const saved = await repo.save(existing);
    return {
      outboxId: item.outboxId,
      entityType: item.entityType,
      entityId: item.entityId,
      status: 'applied',
      serverVersion: saved.version,
      serverRecord: saved,
    };
  }

  private async applyBudgetChange(
    manager: DataSource['manager'],
    userId: string,
    item: SyncPushItemDto,
  ): Promise<SyncPushResultItem> {
    const repo = manager.getRepository(BudgetEntity);
    const existing = await repo.findOne({ where: { id: item.entityId } });
    if (existing && existing.userId !== userId) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'rejected',
        reason: 'Ownership mismatch.',
      };
    }

    const payload = item.payload ?? {};

    if (item.operation === 'create') {
      if (existing) {
        return {
          outboxId: item.outboxId,
          entityType: item.entityType,
          entityId: item.entityId,
          status: 'conflict',
          serverVersion: existing.version,
          serverRecord: existing,
          reason: 'Budget already exists on server.',
        };
      }

      const amountMinor = Number(payload['amountMinor'] ?? 0);
      if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
        return {
          outboxId: item.outboxId,
          entityType: item.entityType,
          entityId: item.entityId,
          status: 'rejected',
          reason: 'Invalid amountMinor.',
        };
      }

      const categoryId =
          typeof payload['categoryId'] === 'string'
            ? payload['categoryId']
            : null;
      if (categoryId !== null) {
        const category = await this.findActiveCategory(
          manager,
          categoryId,
          userId,
        );
        if (!category || category.type !== 'expense') {
          return {
            outboxId: item.outboxId,
            entityType: item.entityType,
            entityId: item.entityId,
            status: 'rejected',
            reason: 'Budget category must be an active expense category.',
          };
        }
      }

      const created = repo.create({
        id: item.entityId,
        userId,
        categoryId,
        period: 'monthly',
        periodStart: new Date(String(payload['periodStart'])),
        amountMinor,
        currencyCode: String(payload['currencyCode'] ?? 'INR')
          .trim()
          .toUpperCase(),
        version: 1,
      });
      const saved = await repo.save(created);
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'applied',
        serverVersion: saved.version,
        serverRecord: saved,
      };
    }

    if (!existing) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'rejected',
        reason: 'Budget not found on server.',
      };
    }

    if (existing.version !== item.expectedVersion) {
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'conflict',
        serverVersion: existing.version,
        serverRecord: existing,
        reason: 'Server budget has a newer version.',
      };
    }

    if (item.operation === 'update') {
      if ('categoryId' in payload) {
        existing.categoryId =
          typeof payload['categoryId'] === 'string'
            ? payload['categoryId']
            : null;
      }
      if (payload['periodStart'] !== undefined) {
        existing.periodStart = new Date(String(payload['periodStart']));
      }
      if (payload['amountMinor'] !== undefined) {
        const amt = Number(payload['amountMinor']);
        if (!Number.isInteger(amt) || amt <= 0) {
          return {
            outboxId: item.outboxId,
            entityType: item.entityType,
            entityId: item.entityId,
            status: 'rejected',
            reason: 'Invalid amountMinor.',
          };
        }
        existing.amountMinor = amt;
      }
      if (payload['currencyCode'] !== undefined) {
        existing.currencyCode = String(payload['currencyCode'])
          .trim()
          .toUpperCase();
      }
      existing.version += 1;
      const saved = await repo.save(existing);
      return {
        outboxId: item.outboxId,
        entityType: item.entityType,
        entityId: item.entityId,
        status: 'applied',
        serverVersion: saved.version,
        serverRecord: saved,
      };
    }

    existing.deletedAt = new Date();
    existing.version += 1;
    const saved = await repo.save(existing);
    return {
      outboxId: item.outboxId,
      entityType: item.entityType,
      entityId: item.entityId,
      status: 'applied',
      serverVersion: saved.version,
      serverRecord: saved,
    };
  }

  private findActiveCategory(
    manager: EntityManager,
    categoryId: string,
    userId: string,
  ) {
    return manager.getRepository(CategoryEntity).findOne({
      where: [
        { id: categoryId, userId: IsNull(), deletedAt: IsNull() },
        { id: categoryId, userId, deletedAt: IsNull() },
      ],
    });
  }
}
