import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import * as request from 'supertest';
import { DataSource } from 'typeorm';
import { AppModule } from '../src/app.module';

describe('SpendWise API (e2e)', () => {
  let app: INestApplication;
  let dataSource: DataSource;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('api/v1');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();
    dataSource = app.get(DataSource);
  });

  afterAll(async () => {
    if (dataSource?.isInitialized) {
      await dataSource.query('DELETE FROM sync_idempotency_keys');
      await dataSource.query('DELETE FROM users');
    }
    await app.close();
  });

  it('enforces authentication and strict per-user record ownership', async () => {
    await request(app.getHttpServer())
      .get('/api/v1/transactions')
      .expect(401);

    const regA = await request(app.getHttpServer())
      .post('/api/v1/auth/register')
      .send({
        email: 'user-a@spendwise.test',
        displayName: 'User A',
        password: 'StrongPassword1!',
      })
      .expect(201);

    const regB = await request(app.getHttpServer())
      .post('/api/v1/auth/register')
      .send({
        email: 'user-b@spendwise.test',
        displayName: 'User B',
        password: 'StrongPassword2!',
      })
      .expect(201);

    const tokenA = regA.body.accessToken as string;
    const tokenB = regB.body.accessToken as string;

    const createdTx = await request(app.getHttpServer())
      .post('/api/v1/transactions')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({
        categoryId: 'cat-exp-food',
        type: 'expense',
        amountMinor: 45000,
        currencyCode: 'INR',
        occurredAt: new Date().toISOString(),
        note: 'User A private lunch',
        paymentMethod: 'upi',
      })
      .expect(201);

    const txId = createdTx.body.id as string;

    // User A sees their transaction.
    const listA = await request(app.getHttpServer())
      .get('/api/v1/transactions')
      .set('Authorization', `Bearer ${tokenA}`)
      .expect(200);
    expect(listA.body).toHaveLength(1);
    expect(listA.body[0].id).toBe(txId);

    // User B cannot see or access User A's transaction.
    const listB = await request(app.getHttpServer())
      .get('/api/v1/transactions')
      .set('Authorization', `Bearer ${tokenB}`)
      .expect(200);
    expect(listB.body).toHaveLength(0);

    await request(app.getHttpServer())
      .get(`/api/v1/transactions/${txId}`)
      .set('Authorization', `Bearer ${tokenB}`)
      .expect(404);

    // Refresh & logout lifecycle.
    const refreshedA = await request(app.getHttpServer())
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: regA.body.refreshToken })
      .expect(200);
    expect(refreshedA.body.accessToken).toBeTruthy();

    await request(app.getHttpServer())
      .post('/api/v1/auth/logout')
      .set('Authorization', `Bearer ${refreshedA.body.accessToken}`)
      .send({ refreshToken: refreshedA.body.refreshToken })
      .expect(204);

    await request(app.getHttpServer())
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: refreshedA.body.refreshToken })
      .expect(401);
  });

  it('handles idempotent sync push, conflicts, and delta pull tombstones', async () => {
    const reg = await request(app.getHttpServer())
      .post('/api/v1/auth/register')
      .send({
        email: 'sync-user@spendwise.test',
        displayName: 'Sync User',
        password: 'StrongPassword1!',
      })
      .expect(201);

    const token = reg.body.accessToken as string;
    const txId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const createKey = 'idem-create-1';

    // 1. Push create
    const push1 = await request(app.getHttpServer())
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${token}`)
      .send({
        changes: [
          {
            outboxId: '11111111-1111-4111-8111-111111111111',
            idempotencyKey: createKey,
            entityType: 'transaction',
            entityId: txId,
            operation: 'create',
            expectedVersion: 0,
            payload: {
              categoryId: 'cat-exp-food',
              type: 'expense',
              amountMinor: 12000,
              currencyCode: 'INR',
              occurredAt: '2026-12-01T10:00:00.000Z',
              note: 'Offline coffee',
            },
          },
        ],
      })
      .expect(201);

    expect(push1.body.results[0].status).toBe('applied');
    expect(push1.body.results[0].serverVersion).toBe(1);

    // 2. Retry same idempotencyKey -> returns applied with no duplicate row
    const pushRetry = await request(app.getHttpServer())
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${token}`)
      .send({
        changes: [
          {
            outboxId: '11111111-1111-4111-8111-111111111111',
            idempotencyKey: createKey,
            entityType: 'transaction',
            entityId: txId,
            operation: 'create',
            expectedVersion: 0,
            payload: {
              categoryId: 'cat-exp-food',
              type: 'expense',
              amountMinor: 12000,
              currencyCode: 'INR',
              occurredAt: '2026-12-01T10:00:00.000Z',
              note: 'Offline coffee',
            },
          },
        ],
      })
      .expect(201);

    expect(pushRetry.body.results[0].status).toBe('applied');
    expect(pushRetry.body.results[0].serverVersion).toBe(1);

    // 3. Valid update increments version to 2
    const pushUpdate = await request(app.getHttpServer())
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${token}`)
      .send({
        changes: [
          {
            outboxId: '22222222-2222-4222-8222-222222222222',
            idempotencyKey: 'idem-update-1',
            entityType: 'transaction',
            entityId: txId,
            operation: 'update',
            expectedVersion: 1,
            payload: { amountMinor: 15000 },
          },
        ],
      })
      .expect(201);

    expect(pushUpdate.body.results[0].status).toBe('applied');
    expect(pushUpdate.body.results[0].serverVersion).toBe(2);

    // 4. Stale update with expectedVersion=1 -> conflict, preserves 15000
    const pushConflict = await request(app.getHttpServer())
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${token}`)
      .send({
        changes: [
          {
            outboxId: '33333333-3333-4333-8333-333333333333',
            idempotencyKey: 'idem-conflict-1',
            entityType: 'transaction',
            entityId: txId,
            operation: 'update',
            expectedVersion: 1,
            payload: { amountMinor: 99999 },
          },
        ],
      })
      .expect(201);

    expect(pushConflict.body.results[0].status).toBe('conflict');
    expect(pushConflict.body.results[0].serverVersion).toBe(2);
    expect(pushConflict.body.results[0].serverRecord.amountMinor).toBe(15000);

    // 5. Delete & pull tombstone
    await request(app.getHttpServer())
      .post('/api/v1/sync/push')
      .set('Authorization', `Bearer ${token}`)
      .send({
        changes: [
          {
            outboxId: '44444444-4444-4444-8444-444444444444',
            idempotencyKey: 'idem-delete-1',
            entityType: 'transaction',
            entityId: txId,
            operation: 'delete',
            expectedVersion: 2,
          },
        ],
      })
      .expect(201);

    const pulled = await request(app.getHttpServer())
      .get('/api/v1/sync/pull')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(pulled.body.transactions).toHaveLength(1);
    expect(pulled.body.transactions[0].deletedAt).not.toBeNull();
  });
});
