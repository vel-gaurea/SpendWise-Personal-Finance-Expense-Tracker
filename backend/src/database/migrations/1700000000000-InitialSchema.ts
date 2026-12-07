import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitialSchema1700000000000 implements MigrationInterface {
  name = 'InitialSchema1700000000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "pgcrypto"`);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "users" (
        "id" uuid NOT NULL DEFAULT gen_random_uuid(),
        "email" character varying(255) NOT NULL,
        "display_name" character varying(120) NOT NULL,
        "password_hash" character varying(255) NOT NULL,
        "default_currency" character varying(3) NOT NULL DEFAULT 'INR',
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT "PK_users" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_users_email" UNIQUE ("email")
      )
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "refresh_tokens" (
        "id" uuid NOT NULL DEFAULT gen_random_uuid(),
        "user_id" uuid NOT NULL,
        "token_hash" character varying(128) NOT NULL,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "revoked_at" TIMESTAMPTZ NULL,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT "PK_refresh_tokens" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_refresh_tokens_hash" UNIQUE ("token_hash"),
        CONSTRAINT "FK_refresh_tokens_user" FOREIGN KEY ("user_id")
          REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "password_reset_tokens" (
        "id" uuid NOT NULL DEFAULT gen_random_uuid(),
        "user_id" uuid NOT NULL,
        "token_hash" character varying(128) NOT NULL,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "used_at" TIMESTAMPTZ NULL,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT "PK_password_reset_tokens" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_password_reset_tokens_hash" UNIQUE ("token_hash"),
        CONSTRAINT "FK_password_reset_tokens_user" FOREIGN KEY ("user_id")
          REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "categories" (
        "id" character varying(64) NOT NULL,
        "user_id" uuid NULL,
        "name" character varying(60) NOT NULL,
        "type" character varying(16) NOT NULL,
        "icon_key" character varying(48) NOT NULL,
        "color_value" bigint NOT NULL,
        "is_default" boolean NOT NULL DEFAULT false,
        "version" integer NOT NULL DEFAULT 1,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "deleted_at" TIMESTAMPTZ NULL,
        CONSTRAINT "PK_categories" PRIMARY KEY ("id"),
        CONSTRAINT "CHK_categories_type" CHECK ("type" IN ('income', 'expense')),
        CONSTRAINT "FK_categories_user" FOREIGN KEY ("user_id")
          REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "transactions" (
        "id" uuid NOT NULL,
        "user_id" uuid NOT NULL,
        "category_id" character varying(64) NOT NULL,
        "type" character varying(16) NOT NULL,
        "amount_minor" bigint NOT NULL,
        "currency_code" character varying(3) NOT NULL,
        "occurred_at" TIMESTAMPTZ NOT NULL,
        "note" character varying(240) NULL,
        "payment_method" character varying(32) NULL,
        "version" integer NOT NULL DEFAULT 1,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "deleted_at" TIMESTAMPTZ NULL,
        CONSTRAINT "PK_transactions" PRIMARY KEY ("id"),
        CONSTRAINT "CHK_transactions_type" CHECK ("type" IN ('income', 'expense')),
        CONSTRAINT "CHK_transactions_amount" CHECK ("amount_minor" > 0),
        CONSTRAINT "FK_transactions_user" FOREIGN KEY ("user_id")
          REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_transactions_category" FOREIGN KEY ("category_id")
          REFERENCES "categories"("id")
      )
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS "IDX_transactions_user_occurred"
      ON "transactions" ("user_id", "occurred_at" DESC)
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "budgets" (
        "id" uuid NOT NULL,
        "user_id" uuid NOT NULL,
        "category_id" character varying(64) NULL,
        "period" character varying(16) NOT NULL DEFAULT 'monthly',
        "period_start" TIMESTAMPTZ NOT NULL,
        "amount_minor" bigint NOT NULL,
        "currency_code" character varying(3) NOT NULL,
        "version" integer NOT NULL DEFAULT 1,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "deleted_at" TIMESTAMPTZ NULL,
        CONSTRAINT "PK_budgets" PRIMARY KEY ("id"),
        CONSTRAINT "CHK_budgets_period" CHECK ("period" IN ('monthly')),
        CONSTRAINT "CHK_budgets_amount" CHECK ("amount_minor" > 0),
        CONSTRAINT "FK_budgets_user" FOREIGN KEY ("user_id")
          REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_budgets_category" FOREIGN KEY ("category_id")
          REFERENCES "categories"("id")
      )
    `);

    await queryRunner.query(`
      CREATE INDEX IF NOT EXISTS "IDX_budgets_user_period"
      ON "budgets" ("user_id", "period_start")
    `);

    await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "sync_idempotency_keys" (
        "id" uuid NOT NULL DEFAULT gen_random_uuid(),
        "user_id" uuid NOT NULL,
        "idempotency_key" character varying(128) NOT NULL,
        "entity_type" character varying(32) NOT NULL,
        "entity_id" character varying(64) NOT NULL,
        "operation" character varying(16) NOT NULL,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT "PK_sync_idempotency" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_sync_idempotency_user_key" UNIQUE ("user_id", "idempotency_key")
      )
    `);

    await queryRunner.query(`
      INSERT INTO "categories" ("id", "user_id", "name", "type", "icon_key", "color_value", "is_default")
      VALUES
        ('cat-exp-food', NULL, 'Food & Dining', 'expense', 'restaurant', 4293548556, true),
        ('cat-exp-groceries', NULL, 'Groceries', 'expense', 'shopping_cart', 4279673674, true),
        ('cat-exp-transport', NULL, 'Transport', 'expense', 'directions_car', 4278355143, true),
        ('cat-exp-bills', NULL, 'Bills & Utilities', 'expense', 'receipt_long', 4292442118, true),
        ('cat-exp-housing', NULL, 'Rent & Housing', 'expense', 'home', 4286331885, true),
        ('cat-exp-health', NULL, 'Health & Medical', 'expense', 'medical_services', 4292617766, true),
        ('cat-exp-shopping', NULL, 'Shopping', 'expense', 'shopping_bag', 4292552567, true),
        ('cat-exp-entertainment', NULL, 'Entertainment', 'expense', 'movie', 4287837162, true),
        ('cat-exp-education', NULL, 'Education', 'expense', 'school', 4280640491, true),
        ('cat-exp-other', NULL, 'Other Expense', 'expense', 'category', 4284771467, true),
        ('cat-inc-salary', NULL, 'Salary', 'income', 'work', 4279599165, true),
        ('cat-inc-freelance', NULL, 'Freelance', 'income', 'laptop_mac', 4279079048, true),
        ('cat-inc-business', NULL, 'Business', 'income', 'storefront', 4278413729, true),
        ('cat-inc-investment', NULL, 'Investments', 'income', 'trending_up', 4283385573, true),
        ('cat-inc-gift', NULL, 'Gifts & Refunds', 'income', 'card_giftcard', 4290782931, true),
        ('cat-inc-other', NULL, 'Other Income', 'income', 'payments', 4282865001, true)
      ON CONFLICT ("id") DO NOTHING
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "sync_idempotency_keys"`);
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_budgets_user_period"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "budgets"`);
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_transactions_user_occurred"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "transactions"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "categories"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "password_reset_tokens"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "refresh_tokens"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "users"`);
  }
}
