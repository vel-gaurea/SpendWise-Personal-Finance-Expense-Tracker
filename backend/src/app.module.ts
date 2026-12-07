import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { BudgetEntity } from './database/entities/budget.entity';
import { CategoryEntity } from './database/entities/category.entity';
import { PasswordResetTokenEntity } from './database/entities/password-reset-token.entity';
import { RefreshTokenEntity } from './database/entities/refresh-token.entity';
import { SyncIdempotencyEntity } from './database/entities/sync-idempotency.entity';
import { TransactionEntity } from './database/entities/transaction.entity';
import { UserEntity } from './database/entities/user.entity';
import { HealthController } from './health.controller';
import { AuthModule } from './modules/auth/auth.module';
import { BudgetsModule } from './modules/budgets/budgets.module';
import { CategoriesModule } from './modules/categories/categories.module';
import { SyncModule } from './modules/sync/sync.module';
import { TransactionsModule } from './modules/transactions/transactions.module';
import { UsersModule } from './modules/users/users.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: '.env',
    }),
    TypeOrmModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        type: 'postgres',
        host: config.get<string>('DATABASE_HOST', 'localhost'),
        port: Number(config.get<string>('DATABASE_PORT', '5432')),
        username: config.get<string>('DATABASE_USER', 'spendwise'),
        password: config.get<string>(
          'DATABASE_PASSWORD',
          'spendwise_dev_password',
        ),
        database: config.get<string>('DATABASE_NAME', 'spendwise'),
        synchronize: false,
        entities: [
          UserEntity,
          RefreshTokenEntity,
          PasswordResetTokenEntity,
          CategoryEntity,
          TransactionEntity,
          BudgetEntity,
          SyncIdempotencyEntity,
        ],
      }),
    }),
    AuthModule,
    UsersModule,
    CategoriesModule,
    TransactionsModule,
    BudgetsModule,
    SyncModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
