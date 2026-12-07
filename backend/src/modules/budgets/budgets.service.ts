import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsNull, Repository } from 'typeorm';
import { v4 as uuidv4 } from 'uuid';
import { BudgetEntity } from '../../database/entities/budget.entity';
import { CategoryEntity } from '../../database/entities/category.entity';
import { UpsertBudgetDto } from './dto/budget.dto';

@Injectable()
export class BudgetsService {
  constructor(
    @InjectRepository(BudgetEntity)
    private readonly budgetsRepo: Repository<BudgetEntity>,
    @InjectRepository(CategoryEntity)
    private readonly categoriesRepo: Repository<CategoryEntity>,
  ) {}

  findAllForUser(userId: string) {
    return this.budgetsRepo.find({
      where: { userId, deletedAt: IsNull() },
      order: { periodStart: 'DESC', createdAt: 'ASC' },
    });
  }

  async upsertForUser(userId: string, dto: UpsertBudgetDto) {
    const categoryId = dto.categoryId ?? null;
    if (categoryId !== null) {
      const category = await this.categoriesRepo.findOne({
        where: [
          { id: categoryId, userId: IsNull(), deletedAt: IsNull() },
          { id: categoryId, userId, deletedAt: IsNull() },
        ],
      });
      if (!category || category.type !== 'expense') {
        throw new BadRequestException(
          'Budget category must be an active expense category.',
        );
      }
    }

    const periodStart = new Date(dto.periodStart);
    const existing = await this.budgetsRepo.findOne({
      where: {
        userId,
        categoryId: categoryId === null ? IsNull() : categoryId,
        periodStart,
        deletedAt: IsNull(),
      },
    });

    if (existing) {
      existing.amountMinor = dto.amountMinor;
      existing.currencyCode = dto.currencyCode.trim().toUpperCase();
      existing.version += 1;
      return this.budgetsRepo.save(existing);
    }

    const entity = this.budgetsRepo.create({
      id: dto.id ?? uuidv4(),
      userId,
      categoryId,
      period: dto.period ?? 'monthly',
      periodStart,
      amountMinor: dto.amountMinor,
      currencyCode: dto.currencyCode.trim().toUpperCase(),
      version: 1,
    });
    return this.budgetsRepo.save(entity);
  }

  async softDeleteForUser(userId: string, id: string) {
    const existing = await this.budgetsRepo.findOne({
      where: { id, userId, deletedAt: IsNull() },
    });
    if (!existing) {
      throw new NotFoundException('Budget not found.');
    }
    existing.deletedAt = new Date();
    existing.version += 1;
    await this.budgetsRepo.save(existing);
  }
}
