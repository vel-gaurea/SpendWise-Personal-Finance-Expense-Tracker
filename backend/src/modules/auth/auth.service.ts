import {
  BadRequestException,
  ConflictException,
  Injectable,
  Optional,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import * as bcrypt from 'bcryptjs';
import { createHash, randomBytes, randomInt } from 'crypto';
import { IsNull, MoreThan, Repository } from 'typeorm';
import { PasswordResetTokenEntity } from '../../database/entities/password-reset-token.entity';
import { RefreshTokenEntity } from '../../database/entities/refresh-token.entity';
import { UserEntity } from '../../database/entities/user.entity';
import {
  ForgotPasswordDto,
  LoginDto,
  RegisterDto,
  ResetPasswordDto,
} from './dto/auth.dto';
import { MailService } from './mail.service';

export interface AuthResponse {
  user: {
    id: string;
    email: string;
    displayName: string;
    defaultCurrency: string;
    createdAt: Date;
    updatedAt: Date;
  };
  accessToken: string;
  refreshToken: string;
}

@Injectable()
export class AuthService {
  constructor(
    @InjectRepository(UserEntity)
    private readonly usersRepo: Repository<UserEntity>,
    @InjectRepository(RefreshTokenEntity)
    private readonly refreshTokensRepo: Repository<RefreshTokenEntity>,
    @InjectRepository(PasswordResetTokenEntity)
    private readonly resetTokensRepo: Repository<PasswordResetTokenEntity>,
    private readonly jwtService: JwtService,
    private readonly configService: ConfigService,
    @Optional() private readonly mailService?: MailService,
  ) {}

  async register(dto: RegisterDto): Promise<AuthResponse> {
    const email = dto.email.trim().toLowerCase();
    const existing = await this.usersRepo.findOne({ where: { email } });
    if (existing) {
      throw new ConflictException('An account with this email already exists.');
    }

    const passwordHash = await bcrypt.hash(dto.password, 12);
    const user = this.usersRepo.create({
      email,
      displayName: dto.displayName.trim(),
      passwordHash,
      defaultCurrency: (dto.defaultCurrency ?? 'INR').trim().toUpperCase(),
    });
    const saved = await this.usersRepo.save(user);
    return this.issueSession(saved);
  }

  async login(dto: LoginDto): Promise<AuthResponse> {
    const email = dto.email.trim().toLowerCase();
    const user = await this.usersRepo.findOne({ where: { email } });
    if (!user) {
      throw new UnauthorizedException('Invalid email or password.');
    }

    const matches = await bcrypt.compare(dto.password, user.passwordHash);
    if (!matches) {
      throw new UnauthorizedException('Invalid email or password.');
    }

    return this.issueSession(user);
  }

  async refresh(rawRefreshToken: string): Promise<AuthResponse> {
    const tokenHash = this.hashToken(rawRefreshToken);
    const existing = await this.refreshTokensRepo.findOne({
      where: {
        tokenHash,
        revokedAt: IsNull(),
        expiresAt: MoreThan(new Date()),
      },
    });
    if (!existing) {
      throw new UnauthorizedException('Session expired. Please sign in again.');
    }

    const user = await this.usersRepo.findOne({
      where: { id: existing.userId },
    });
    if (!user) {
      throw new UnauthorizedException('User account no longer exists.');
    }

    existing.revokedAt = new Date();
    await this.refreshTokensRepo.save(existing);

    return this.issueSession(user);
  }

  async logout(userId: string, rawRefreshToken: string): Promise<void> {
    const tokenHash = this.hashToken(rawRefreshToken);
    await this.refreshTokensRepo.update(
      { userId, tokenHash, revokedAt: IsNull() },
      { revokedAt: new Date() },
    );
  }

  async forgotPassword(dto: ForgotPasswordDto): Promise<{ message: string }> {
    const email = dto.email.trim().toLowerCase();
    const user = await this.usersRepo.findOne({ where: { email } });
    if (user) {
      const rawToken = await this.createPasswordResetToken(user.id);
      if (this.mailService) {
        await this.mailService.sendPasswordReset(
          user.email,
          rawToken,
          user.displayName,
        );
      }
    }
    return {
      message:
        'If an account exists for that email, we have sent a 6-digit password reset code.',
    };
  }

  /**
   * Generates and persists a single-use 6-digit password reset code (15 min TTL).
   * Returns the raw code for delivery via mail/notification transport.
   */
  async createPasswordResetToken(userId: string): Promise<string> {
    const rawToken = randomInt(100000, 1000000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000);
    const entity = this.resetTokensRepo.create({
      userId,
      tokenHash: this.hashToken(rawToken),
      expiresAt,
      usedAt: null,
    });
    await this.resetTokensRepo.save(entity);
    return rawToken;
  }

  async resetPassword(dto: ResetPasswordDto): Promise<{ message: string }> {
    const tokenHash = this.hashToken(dto.token.trim());
    const record = await this.resetTokensRepo.findOne({
      where: {
        tokenHash,
        usedAt: IsNull(),
        expiresAt: MoreThan(new Date()),
      },
    });
    if (!record) {
      throw new BadRequestException('Reset token is invalid or has expired.');
    }

    const passwordHash = await bcrypt.hash(dto.newPassword, 12);
    await this.usersRepo.update({ id: record.userId }, { passwordHash });

    const now = new Date();
    record.usedAt = now;
    await this.resetTokensRepo.save(record);

    // Revoke all existing sessions after password change.
    await this.refreshTokensRepo.update(
      { userId: record.userId, revokedAt: IsNull() },
      { revokedAt: now },
    );

    return { message: 'Password updated successfully.' };
  }

  private async issueSession(user: UserEntity): Promise<AuthResponse> {
    const accessToken = await this.jwtService.signAsync({
      sub: user.id,
      email: user.email,
    });

    const rawRefreshToken = randomBytes(40).toString('hex');
    const refreshTtlDays = Number(
      this.configService.get<string>('JWT_REFRESH_TTL_DAYS', '30'),
    );
    const expiresAt = new Date(
      Date.now() + refreshTtlDays * 24 * 60 * 60 * 1000,
    );

    const tokenEntity = this.refreshTokensRepo.create({
      userId: user.id,
      tokenHash: this.hashToken(rawRefreshToken),
      expiresAt,
      revokedAt: null,
    });
    await this.refreshTokensRepo.save(tokenEntity);

    return {
      user: {
        id: user.id,
        email: user.email,
        displayName: user.displayName,
        defaultCurrency: user.defaultCurrency,
        createdAt: user.createdAt,
        updatedAt: user.updatedAt,
      },
      accessToken,
      refreshToken: rawRefreshToken,
    };
  }

  private hashToken(raw: string): string {
    return createHash('sha256').update(raw).digest('hex');
  }
}
