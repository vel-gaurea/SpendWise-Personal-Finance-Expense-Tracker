import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsString, Length, MaxLength, MinLength, IsOptional } from 'class-validator';
import { Repository } from 'typeorm';
import { UserEntity } from '../../database/entities/user.entity';

export class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  displayName?: string;

  @IsOptional()
  @IsString()
  @Length(3, 3)
  defaultCurrency?: string;
}

@Injectable()
export class UsersService {
  constructor(
    @InjectRepository(UserEntity)
    private readonly usersRepo: Repository<UserEntity>,
  ) {}

  async getProfile(userId: string) {
    const user = await this.usersRepo.findOne({ where: { id: userId } });
    if (!user) {
      throw new NotFoundException('User not found.');
    }
    return {
      id: user.id,
      email: user.email,
      displayName: user.displayName,
      defaultCurrency: user.defaultCurrency,
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
    };
  }

  async updateProfile(userId: string, dto: UpdateProfileDto) {
    const user = await this.usersRepo.findOne({ where: { id: userId } });
    if (!user) {
      throw new NotFoundException('User not found.');
    }
    if (dto.displayName !== undefined) {
      user.displayName = dto.displayName.trim();
    }
    if (dto.defaultCurrency !== undefined) {
      user.defaultCurrency = dto.defaultCurrency.trim().toUpperCase();
    }
    const saved = await this.usersRepo.save(user);
    return {
      id: saved.id,
      email: saved.email,
      displayName: saved.displayName,
      defaultCurrency: saved.defaultCurrency,
      createdAt: saved.createdAt,
      updatedAt: saved.updatedAt,
    };
  }
}
