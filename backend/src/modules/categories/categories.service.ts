import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsNull, Repository } from 'typeorm';
import { CategoryEntity } from '../../database/entities/category.entity';

@Injectable()
export class CategoriesService {
  constructor(
    @InjectRepository(CategoryEntity)
    private readonly categoriesRepo: Repository<CategoryEntity>,
  ) {}

  findAllForUser(userId: string) {
    return this.categoriesRepo.find({
      where: [
        { userId: IsNull(), deletedAt: IsNull() },
        { userId, deletedAt: IsNull() },
      ],
      order: { isDefault: 'DESC', name: 'ASC' },
    });
  }
}
