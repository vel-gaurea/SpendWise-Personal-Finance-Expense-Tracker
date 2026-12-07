import { NotFoundException } from '@nestjs/common';
import { Repository } from 'typeorm';
import { CategoryEntity } from '../../database/entities/category.entity';
import { TransactionEntity } from '../../database/entities/transaction.entity';
import { TransactionsService } from './transactions.service';

describe('TransactionsService ownership', () => {
  it('scopes lookups strictly to authenticated userId', async () => {
    const stored: TransactionEntity[] = [
      {
        id: 'tx-user-a',
        userId: 'user-a',
        categoryId: 'cat-exp-food',
        type: 'expense',
        amountMinor: 1500,
        currencyCode: 'INR',
        occurredAt: new Date(),
        note: 'Private note',
        paymentMethod: 'upi',
        version: 1,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
      },
    ];

    const txRepo = {
      find: jest.fn(async ({ where }: { where: { userId: string } }) =>
        stored.filter((t) => t.userId === where.userId && t.deletedAt === null),
      ),
      findOne: jest.fn(
        async ({ where }: { where: { id: string; userId: string } }) =>
          stored.find(
            (t) =>
              t.id === where.id &&
              t.userId === where.userId &&
              t.deletedAt === null,
          ) ?? null,
      ),
    } as unknown as Repository<TransactionEntity>;

    const catRepo = {} as Repository<CategoryEntity>;
    const service = new TransactionsService(txRepo, catRepo);

    const userAList = await service.findAllForUser('user-a');
    expect(userAList).toHaveLength(1);

    const userBList = await service.findAllForUser('user-b');
    expect(userBList).toHaveLength(0);

    await expect(
      service.findOneForUser('user-b', 'tx-user-a'),
    ).rejects.toThrow(NotFoundException);
  });
});
