import * as fs from 'fs';
import * as path from 'path';
import { DataSource } from 'typeorm';
import { BudgetEntity } from './entities/budget.entity';
import { CategoryEntity } from './entities/category.entity';
import { PasswordResetTokenEntity } from './entities/password-reset-token.entity';
import { RefreshTokenEntity } from './entities/refresh-token.entity';
import { SyncIdempotencyEntity } from './entities/sync-idempotency.entity';
import { TransactionEntity } from './entities/transaction.entity';
import { UserEntity } from './entities/user.entity';

const envPath = path.resolve(__dirname, '../../.env');
if (fs.existsSync(envPath) && typeof process.loadEnvFile === 'function') {
  process.loadEnvFile(envPath);
}

export const AppDataSource = new DataSource({
  type: 'postgres',
  host: process.env.DATABASE_HOST ?? 'localhost',
  port: Number(process.env.DATABASE_PORT ?? '5432'),
  username: process.env.DATABASE_USER ?? 'spendwise',
  password: process.env.DATABASE_PASSWORD ?? 'spendwise_dev_password',
  database: process.env.DATABASE_NAME ?? 'spendwise',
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
  migrations: [__dirname + '/migrations/*{.ts,.js}'],
});
