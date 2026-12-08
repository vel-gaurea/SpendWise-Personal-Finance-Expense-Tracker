import { ConflictException, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { Repository } from 'typeorm';
import { PasswordResetTokenEntity } from '../../database/entities/password-reset-token.entity';
import { RefreshTokenEntity } from '../../database/entities/refresh-token.entity';
import { UserEntity } from '../../database/entities/user.entity';
import { AuthService } from './auth.service';
import { MailService } from './mail.service';

describe('AuthService', () => {
  let service: AuthService;
  let mailService: { sendPasswordReset: jest.Mock };
  let users: UserEntity[];
  let refreshTokens: RefreshTokenEntity[];
  let resetTokens: PasswordResetTokenEntity[];

  beforeEach(() => {
    users = [];
    refreshTokens = [];
    resetTokens = [];

    const usersRepo = {
      findOne: jest.fn(async ({ where }: { where: Partial<UserEntity> }) => {
        return users.find(
          (u) =>
            (where.email && u.email === where.email) ||
            (where.id && u.id === where.id),
        );
      }),
      create: jest.fn((data: Partial<UserEntity>) => ({
        id: 'user-1',
        createdAt: new Date(),
        updatedAt: new Date(),
        ...data,
      })),
      save: jest.fn(async (entity: UserEntity) => {
        const idx = users.findIndex((u) => u.id === entity.id);
        if (idx >= 0) users[idx] = entity;
        else users.push(entity);
        return entity;
      }),
      update: jest.fn(
        async (
          criteria: { id: string },
          partial: Partial<UserEntity>,
        ) => {
          const user = users.find((u) => u.id === criteria.id);
          if (user) Object.assign(user, partial);
        },
      ),
    } as unknown as Repository<UserEntity>;

    const refreshRepo = {
      create: jest.fn((data: Partial<RefreshTokenEntity>) => ({
        id: `rt-${refreshTokens.length + 1}`,
        createdAt: new Date(),
        ...data,
      })),
      save: jest.fn(async (entity: RefreshTokenEntity) => {
        const idx = refreshTokens.findIndex((t) => t.id === entity.id);
        if (idx >= 0) refreshTokens[idx] = entity;
        else refreshTokens.push(entity);
        return entity;
      }),
      findOne: jest.fn(
        async ({ where }: { where: { tokenHash: string } }) => {
          return refreshTokens.find(
            (t) =>
              t.tokenHash === where.tokenHash &&
              t.revokedAt === null &&
              t.expiresAt > new Date(),
          );
        },
      ),
      update: jest.fn(
        async (
          criteria: { userId: string; tokenHash?: string },
          partial: Partial<RefreshTokenEntity>,
        ) => {
          for (const token of refreshTokens) {
            if (
              token.userId === criteria.userId &&
              (!criteria.tokenHash || token.tokenHash === criteria.tokenHash) &&
              token.revokedAt === null
            ) {
              Object.assign(token, partial);
            }
          }
        },
      ),
    } as unknown as Repository<RefreshTokenEntity>;

    const resetRepo = {
      create: jest.fn((data: Partial<PasswordResetTokenEntity>) => ({
        id: `prt-${resetTokens.length + 1}`,
        createdAt: new Date(),
        ...data,
      })),
      save: jest.fn(async (entity: PasswordResetTokenEntity) => {
        const idx = resetTokens.findIndex((t) => t.id === entity.id);
        if (idx >= 0) resetTokens[idx] = entity;
        else resetTokens.push(entity);
        return entity;
      }),
      findOne: jest.fn(
        async ({ where }: { where: { tokenHash: string } }) => {
          return resetTokens.find(
            (t) =>
              t.tokenHash === where.tokenHash &&
              t.usedAt === null &&
              t.expiresAt > new Date(),
          );
        },
      ),
    } as unknown as Repository<PasswordResetTokenEntity>;

    const jwtService = {
      signAsync: jest.fn(async () => 'signed-jwt-token'),
    } as unknown as JwtService;

    const configService = {
      get: jest.fn((_k: string, def: string) => def),
    } as unknown as ConfigService;

    mailService = {
      sendPasswordReset: jest.fn(async () => undefined),
    };

    service = new AuthService(
      usersRepo,
      refreshRepo,
      resetRepo,
      jwtService,
      configService,
      mailService as unknown as MailService,
    );
  });

  it('registers a user with hashed password and rejects duplicate email', async () => {
    const res = await service.register({
      email: 'Alice@Example.com',
      displayName: 'Alice',
      password: 'Password123!',
    });

    expect(res.user.email).toBe('alice@example.com');
    expect(res.accessToken).toBe('signed-jwt-token');
    expect(res.refreshToken).toBeTruthy();
    expect(users[0].passwordHash).not.toBe('Password123!');
    expect(await bcrypt.compare('Password123!', users[0].passwordHash)).toBe(
      true,
    );

    await expect(
      service.register({
        email: 'alice@example.com',
        displayName: 'Alice',
        password: 'Password123!',
      }),
    ).rejects.toThrow(ConflictException);
  });

  it('rotates refresh tokens and revokes on logout', async () => {
    const registered = await service.register({
      email: 'bob@example.com',
      displayName: 'Bob',
      password: 'Password123!',
    });

    const refreshed = await service.refresh(registered.refreshToken);
    expect(refreshed.refreshToken).not.toBe(registered.refreshToken);

    // Reusing old token fails.
    await expect(service.refresh(registered.refreshToken)).rejects.toThrow(
      UnauthorizedException,
    );

    await service.logout(registered.user.id, refreshed.refreshToken);
    await expect(service.refresh(refreshed.refreshToken)).rejects.toThrow(
      UnauthorizedException,
    );
  });

  it('resets password and revokes existing refresh sessions', async () => {
    const registered = await service.register({
      email: 'carol@example.com',
      displayName: 'Carol',
      password: 'OldPassword1!',
    });

    const rawReset = await service.createPasswordResetToken(registered.user.id);
    await service.resetPassword({
      token: rawReset,
      newPassword: 'NewPassword2!',
    });

    // Old refresh token is revoked.
    await expect(service.refresh(registered.refreshToken)).rejects.toThrow(
      UnauthorizedException,
    );

    // New password works for login.
    const loggedIn = await service.login({
      email: 'carol@example.com',
      password: 'NewPassword2!',
    });
    expect(loggedIn.user.email).toBe('carol@example.com');
  });

  it('sends password reset email when forgotPassword matches an account', async () => {
    await service.register({
      email: 'dave@example.com',
      displayName: 'Dave',
      password: 'Password123!',
    });

    await service.forgotPassword({ email: 'dave@example.com' });
    expect(mailService.sendPasswordReset).toHaveBeenCalledTimes(1);
    expect(mailService.sendPasswordReset).toHaveBeenCalledWith(
      'dave@example.com',
      expect.stringMatching(/^\d{6}$/),
      'Dave',
    );

    await service.forgotPassword({ email: 'unknown@example.com' });
    expect(mailService.sendPasswordReset).toHaveBeenCalledTimes(1);
  });
});
