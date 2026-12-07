import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsNull, Repository } from 'typeorm';
import { v4 as uuidv4 } from 'uuid';
import { CategoryEntity } from '../../database/entities/category.entity';
import { TransactionEntity } from '../../database/entities/transaction.entity';
import { CreateTransactionDto, UpdateTransactionDto } from './dto/transaction.dto';

@Injectable()
export class TransactionsService {
  constructor(
    @InjectRepository(TransactionEntity)
    private readonly transactionsRepo: Repository<TransactionEntity>,
    @InjectRepository(CategoryEntity)
    private readonly categoriesRepo: Repository<CategoryEntity>,
  ) {}

  findAllForUser(userId: string) {
    return this.transactionsRepo.find({
      where: { userId, deletedAt: IsNull() },
      order: { occurredAt: 'DESC', createdAt: 'DESC' },
    });
  }

  async findOneForUser(userId: string, id: string) {
    const entity = await this.transactionsRepo.findOne({
      where: { id, userId, deletedAt: IsNull() },
    });
    if (!entity) {
      throw new NotFoundException('Transaction not found.');
    }
    return entity;
  }

  async createForUser(userId: string, dto: CreateTransactionDto) {
    await this.verifyCategory(userId, dto.categoryId, dto.type);
    const entity = this.transactionsRepo.create({
      id: dto.id ?? uuidv4(),
      userId,
      categoryId: dto.categoryId,
      type: dto.type,
      amountMinor: dto.amountMinor,
      currencyCode: dto.currencyCode.trim().toUpperCase(),
      occurredAt: new Date(dto.occurredAt),
      note: dto.note?.trim() || null,
      paymentMethod: dto.paymentMethod ?? null,
      version: 1,
    });
    return this.transactionsRepo.save(entity);
  }

  async updateForUser(userId: string, id: string, dto: UpdateTransactionDto) {
    const existing = await this.findOneForUser(userId, id);
    const nextType = dto.type ?? existing.type;
    const nextCategory = dto.categoryId ?? existing.categoryId;
    await this.verifyCategory(userId, nextCategory, nextType);

    existing.categoryId = nextCategory;
    existing.type = nextType;
    if (dto.amountMinor !== undefined) existing.amountMinor = dto.amountMinor;
    if (dto.currencyCode !== undefined) {
      existing.currencyCode = dto.currencyCode.trim().toUpperCase();
    }
    if (dto.occurredAt !== undefined) {
      existing.occurredAt = new Date(dto.occurredAt);
    }
    if (dto.note !== undefined) existing.note = dto.note?.trim() || null;
    if (dto.paymentMethod !== undefined) {
      existing.paymentMethod = dto.paymentMethod;
    }
    existing.version += 1;

    return this.transactionsRepo.save(existing);
  }

  async softDeleteForUser(userId: string, id: string) {
    const existing = await this.findOneForUser(userId, id);
    existing.deletedAt = new Date();
    existing.version += 1;
    await this.transactionsRepo.save(existing);
  }

  private async verifyCategory(
    userId: string,
    categoryId: string,
    type: 'income' | 'expense',
  ) {
    const category = await this.categoriesRepo.findOne({
      where: [
        { id: categoryId, userId: IsNull(), deletedAt: IsNull() },
        { id: categoryId, userId, deletedAt: IsNull() },
      ],
    });
    if (!category) {
      throw new BadRequestException('Selected category does not exist.');
    }
    if (category.type !== type) {
      throw new BadRequestException(
        `Category belongs to ${category.type}, not ${type}.`,
      );
    }
  }
}
