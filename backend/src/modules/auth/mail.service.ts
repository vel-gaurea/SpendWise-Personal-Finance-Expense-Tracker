import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';
import type { Transporter } from 'nodemailer';

@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);
  private transporterPromise: Promise<Transporter> | null = null;
  private isEthereal = false;

  constructor(private readonly configService: ConfigService) {}

  async sendPasswordReset(
    email: string,
    resetCode: string,
    displayName?: string,
  ): Promise<void> {
    if (this.configService.get<string>('NODE_ENV') === 'test') {
      return;
    }

    const transporter = await this.getTransporter();
    const from = this.configService.get<string>(
      'MAIL_FROM',
      'SpendWise <no-reply@spendwise.local>',
    );
    const greeting = displayName?.trim() ? `Hi ${displayName.trim()},` : 'Hi,';

    const info = await transporter.sendMail({
      from,
      to: email,
      subject: 'Your SpendWise Password Reset Code',
      text: [
        greeting,
        '',
        'We received a request to reset your SpendWise password.',
        '',
        `Your 6-digit reset code: ${resetCode}`,
        '',
        'Enter this code in the SpendWise app within 15 minutes to choose a new password.',
        'If you did not request this, you can safely ignore this email.',
      ].join('\n'),
      html: `
        <div style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;background:#f5f7fb;padding:28px 16px;">
          <div style="max-width:460px;margin:0 auto;background:#ffffff;border:1px solid #dce3ee;border-radius:16px;padding:28px;color:#0f172a;">
            <div style="font-size:18px;font-weight:700;color:#0284c7;margin-bottom:16px;">SpendWise</div>
            <p style="margin:0 0 12px;font-size:15px;">${greeting}</p>
            <p style="margin:0 0 20px;font-size:15px;line-height:1.5;color:#334155;">
              We received a request to reset your SpendWise password. Enter the verification code below in the app to set a new password:
            </p>
            <div style="text-align:center;background:#0f172a;color:#38bdf8;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:30px;font-weight:700;letter-spacing:8px;padding:16px 20px;border-radius:12px;margin:0 0 20px;">
              ${resetCode}
            </div>
            <p style="margin:0 0 8px;font-size:13px;color:#64748b;">
              This code expires in <strong>15 minutes</strong> and can only be used once.
            </p>
            <p style="margin:0;font-size:13px;color:#64748b;">
              If you did not request a password reset, you can safely ignore this email.
            </p>
          </div>
        </div>
      `,
    });

    if (this.isEthereal) {
      const previewUrl = nodemailer.getTestMessageUrl(info);
      if (previewUrl) {
        this.logger.log(`Password reset preview email: ${previewUrl}`);
      }
    }
  }

  private getTransporter(): Promise<Transporter> {
    if (!this.transporterPromise) {
      this.transporterPromise = this.createTransporter();
    }
    return this.transporterPromise;
  }

  private async createTransporter(): Promise<Transporter> {
    const host = this.configService.get<string>('SMTP_HOST')?.trim();
    if (host) {
      const port = Number(this.configService.get<string>('SMTP_PORT', '587'));
      const secure =
        this.configService.get<string>('SMTP_SECURE', 'false') === 'true' ||
        port === 465;
      const user = this.configService.get<string>('SMTP_USER')?.trim();
      const pass = this.configService.get<string>('SMTP_PASS')?.trim();

      return nodemailer.createTransport({
        host,
        port,
        secure,
        auth: user && pass ? { user, pass } : undefined,
      });
    }

    // No SMTP_HOST configured: fall back to Ethereal sandbox for local dev.
    this.isEthereal = true;
    const testAccount = await nodemailer.createTestAccount();
    this.logger.warn(
      'SMTP_HOST not configured; using Ethereal test inbox for password reset emails.',
    );
    return nodemailer.createTransport({
      host: testAccount.smtp.host,
      port: testAccount.smtp.port,
      secure: testAccount.smtp.secure,
      auth: {
        user: testAccount.user,
        pass: testAccount.pass,
      },
    });
  }
}
