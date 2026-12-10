import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  HttpCode,
  HttpException,
  HttpStatus,
  Logger,
  NotFoundException,
  Post,
  Req,
  ServiceUnavailableException,
  UnauthorizedException
} from '@nestjs/common';
import * as crypto from 'crypto';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { vendorNotificationService } from '../../vendors/services/vendor-notification.service';
import {
  DELIVERY_PARTNER_ACCESS_TTL_SEC,
  DELIVERY_PARTNER_REFRESH_TTL_SEC,
  DELIVERY_PARTNER_ROLE,
  DeliveryPartnerOtpPurpose,
  generateDeliveryPartnerOtp,
  hashDeliveryPartnerOtp,
  isDeliveryPartnerDevOtpMode,
  isValidEmailAddress,
  isValidIndianMobile,
  isValidIndianPincode,
  normalizeDeliveryPartnerPhone,
  signDeliveryPartnerAccessToken,
  signDeliveryPartnerRefreshToken,
  signDeliveryPartnerRegistrationToken,
  verifyDeliveryPartnerAccessToken,
  verifyDeliveryPartnerRefreshToken,
  verifyDeliveryPartnerRegistrationToken
} from '../delivery-partner-auth.util';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService
} from '../services/delivery-partner-persistence.service';

interface OtpChallengeRecord {
  challengeToken: string;
  phone: string;
  purpose: DeliveryPartnerOtpPurpose;
  tenantId: string;
  otpHash: string;
  salt: string;
  expiresAt: number;
  resendAvailableAt: number;
  attempts: number;
  consumed: boolean;
}

const OTP_TTL_MS = 5 * 60 * 1000;
const OTP_RESEND_COOLDOWN_MS = 30 * 1000;
const OTP_MAX_VERIFY_ATTEMPTS = 5;
const OTP_MAX_SEND_PER_WINDOW = 5;
const OTP_SEND_WINDOW_MS = 10 * 60 * 1000;
const IP_RATE_WINDOW_MS = 10 * 60 * 1000;
const IP_MAX_OTP_REQUESTS = 30;

function extractClientIp(req: any): string {
  const forwarded = req?.headers?.['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.trim()) {
    return forwarded.split(',')[0].trim();
  }
  return req?.ip || req?.connection?.remoteAddress || 'unknown';
}

function sanitizePartnerDto(record: DeliveryPartnerProfileRecord) {
  return {
    id: record.id,
    tenantId: record.tenantId,
    fullName: record.fullName,
    phone: record.phone,
    email: record.email || null,
    city: record.city,
    state: record.state,
    pincode: record.pincode,
    referralCode: record.referralCode || null,
    role: DELIVERY_PARTNER_ROLE,
    status: record.status,
    kycStatus: record.kycStatus,
    availabilityStatus: record.availabilityStatus || 'OFFLINE',
    availabilityUpdatedAt: record.availabilityUpdatedAt || null,
    rejectionReason: record.rejectionReason || null,
    suspensionReason: record.suspensionReason || null,
    isPhoneVerified: record.isPhoneVerified,
    termsAccepted: record.termsAccepted,
    lastLoginAt: record.lastLoginAt || null,
    createdAt: record.createdAt
  };
}

@Controller('api/v1/delivery-partner/auth')
export class DeliveryPartnerAuthController {
  private readonly logger = new Logger(DeliveryPartnerAuthController.name);
  private readonly otpChallenges = new Map<string, OtpChallengeRecord>();
  private readonly latestChallengeByKey = new Map<string, string>();
  private readonly otpSendHistory = new Map<string, number[]>();
  private readonly ipSendHistory = new Map<string, number[]>();
  private readonly revokedRefreshJtis = new Set<string>();
  private readonly consumedRegJtis = new Set<string>();

  private challengeKey(phone: string, purpose: DeliveryPartnerOtpPurpose): string {
    return `${purpose}:${phone}`;
  }

  private assertNotSuspended(partner: DeliveryPartnerProfileRecord) {
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException(
        partner.suspensionReason
          ? `Your Delivery Partner account is suspended: ${partner.suspensionReason}`
          : 'Your Delivery Partner account is suspended. Please contact BUILDORA 60 support.'
      );
    }
  }

  @Post('request-otp')
  @HttpCode(HttpStatus.OK)
  async requestOtp(
    @Body() body: { phone?: string; purpose?: string },
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @Req() req: any
  ) {
    const phone = normalizeDeliveryPartnerPhone(body?.phone);
    if (!isValidIndianMobile(phone)) {
      throw new BadRequestException('Please enter a valid 10-digit Indian mobile number.');
    }

    const rawPurpose = String(body?.purpose || 'LOGIN').trim().toUpperCase();
    if (rawPurpose !== 'LOGIN' && rawPurpose !== 'REGISTER') {
      throw new BadRequestException('OTP purpose must be LOGIN or REGISTER.');
    }
    const purpose = rawPurpose as DeliveryPartnerOtpPurpose;
    const tenantId = headerTenantId?.trim() || 'tenant-blr-01';

    // Account state precondition checks
    const existingPartner = await deliveryPartnerPersistenceService.findByPhone(phone);
    if (purpose === 'LOGIN') {
      if (!existingPartner) {
        throw new NotFoundException(
          'No Delivery Partner account found with this mobile number. Please register first.'
        );
      }
      this.assertNotSuspended(existingPartner);
    } else if (existingPartner) {
      throw new ConflictException(
        'A Delivery Partner account with this mobile number already exists. Please login instead.'
      );
    }

    const now = Date.now();
    const clientIp = extractClientIp(req);
    const recentIpCalls = (this.ipSendHistory.get(clientIp) || []).filter(
      (ts) => now - ts < IP_RATE_WINDOW_MS
    );
    if (recentIpCalls.length >= IP_MAX_OTP_REQUESTS) {
      throw new HttpException(
        'Too many OTP requests from this network. Please try again later.',
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const key = this.challengeKey(phone, purpose);
    const previousId = this.latestChallengeByKey.get(key);
    const previous = previousId ? this.otpChallenges.get(previousId) : undefined;
    if (previous && !previous.consumed && now < previous.resendAvailableAt) {
      const waitSec = Math.max(1, Math.ceil((previous.resendAvailableAt - now) / 1000));
      throw new HttpException(
        `Please wait ${waitSec} seconds before requesting another OTP.`,
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const recentPhoneSends = (this.otpSendHistory.get(key) || []).filter(
      (ts) => now - ts < OTP_SEND_WINDOW_MS
    );
    if (recentPhoneSends.length >= OTP_MAX_SEND_PER_WINDOW) {
      throw new HttpException(
        'Maximum OTP attempts reached for this number. Please try again after 10 minutes.',
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const otp = generateDeliveryPartnerOtp();
    const salt = crypto.randomBytes(12).toString('hex');
    const challengeToken = `dp_otp_${crypto.randomBytes(18).toString('hex')}`;
    const devMode = isDeliveryPartnerDevOtpMode();

    let smsDelivered = false;
    if (!devMode) {
      const smsRes = await vendorNotificationService.sendSms({
        phone,
        message: `Your BUILDORA 60 Delivery Partner OTP is ${otp}. Valid for 5 minutes. Do not share this code with anyone.`,
        otp
      } as any);
      smsDelivered = smsRes.delivered;

      if (!smsDelivered) {
        throw new ServiceUnavailableException(
          'Unable to send OTP SMS right now. Please try again shortly.'
        );
      }
    }

    if (previousId) {
      this.otpChallenges.delete(previousId);
    }

    this.otpChallenges.set(challengeToken, {
      challengeToken,
      phone,
      purpose,
      tenantId,
      otpHash: hashDeliveryPartnerOtp(phone, purpose, otp, salt),
      salt,
      expiresAt: now + OTP_TTL_MS,
      resendAvailableAt: now + OTP_RESEND_COOLDOWN_MS,
      attempts: 0,
      consumed: false
    });
    this.latestChallengeByKey.set(key, challengeToken);

    recentPhoneSends.push(now);
    this.otpSendHistory.set(key, recentPhoneSends);

    recentIpCalls.push(now);
    this.ipSendHistory.set(clientIp, recentIpCalls);

    if (devMode && !smsDelivered) {
      this.logger.log(`[DEV OTP Fallback] Delivery Partner ${purpose} OTP prepared for +91 ${phone}.`);
    }

    return {
      success: true,
      message: `OTP sent to +91 ${phone}.`,
      phone,
      purpose,
      challengeToken,
      expiresInSeconds: Math.floor(OTP_TTL_MS / 1000),
      resendAfterSeconds: Math.floor(OTP_RESEND_COOLDOWN_MS / 1000),
      devMode,
      ...(devMode ? { devOtp: otp } : {})
    };
  }

  @Post('verify-otp')
  @HttpCode(HttpStatus.OK)
  async verifyOtp(
    @Body()
    body: {
      phone?: string;
      otp?: string;
      challengeToken?: string;
      purpose?: string;
    },
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const phone = normalizeDeliveryPartnerPhone(body?.phone);
    const otp = String(body?.otp || '').trim();
    const rawPurpose = String(body?.purpose || 'LOGIN').trim().toUpperCase();

    if (!isValidIndianMobile(phone)) {
      throw new BadRequestException('Please provide a valid 10-digit mobile number.');
    }
    if (!/^\d{4,6}$/.test(otp)) {
      throw new BadRequestException('Please enter the valid 6-digit OTP.');
    }
    if (rawPurpose !== 'LOGIN' && rawPurpose !== 'REGISTER') {
      throw new BadRequestException('OTP verification purpose must be LOGIN or REGISTER.');
    }

    const purpose = rawPurpose as DeliveryPartnerOtpPurpose;
    const key = this.challengeKey(phone, purpose);
    const challengeToken =
      body?.challengeToken?.trim() || this.latestChallengeByKey.get(key) || '';
    const challenge = this.otpChallenges.get(challengeToken);

    if (!challenge || challenge.phone !== phone || challenge.purpose !== purpose) {
      throw new UnauthorizedException('OTP session not found or expired. Please request a new OTP.');
    }
    if (challenge.consumed) {
      throw new UnauthorizedException('This OTP has already been used. Please request a new OTP.');
    }
    if (Date.now() > challenge.expiresAt) {
      this.otpChallenges.delete(challengeToken);
      throw new UnauthorizedException('OTP has expired. Please request a new OTP.');
    }
    if (challenge.attempts >= OTP_MAX_VERIFY_ATTEMPTS) {
      this.otpChallenges.delete(challengeToken);
      throw new HttpException(
        'Too many invalid OTP attempts. Please request a new OTP.',
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const expectedHash = hashDeliveryPartnerOtp(phone, purpose, otp, challenge.salt);
    const actualBuf = Buffer.from(expectedHash, 'hex');
    const storedBuf = Buffer.from(challenge.otpHash, 'hex');
    const matched =
      actualBuf.length === storedBuf.length && crypto.timingSafeEqual(actualBuf, storedBuf);

    if (!matched) {
      challenge.attempts += 1;
      const remaining = Math.max(0, OTP_MAX_VERIFY_ATTEMPTS - challenge.attempts);
      throw new UnauthorizedException(
        remaining > 0
          ? `Invalid OTP. ${remaining} attempt(s) remaining.`
          : 'Too many invalid OTP attempts. Please request a new OTP.'
      );
    }

    challenge.consumed = true;
    this.otpChallenges.delete(challengeToken);
    if (this.latestChallengeByKey.get(key) === challengeToken) {
      this.latestChallengeByKey.delete(key);
    }

    const tenantId = headerTenantId?.trim() || challenge.tenantId || 'tenant-blr-01';

    if (purpose === 'REGISTER') {
      const existing = await deliveryPartnerPersistenceService.findByPhone(phone);
      if (existing) {
        throw new ConflictException(
          'A Delivery Partner account with this mobile number already exists. Please login instead.'
        );
      }

      const registrationToken = signDeliveryPartnerRegistrationToken(phone, tenantId);
      return {
        success: true,
        message: 'Mobile number verified. Complete registration to create your partner account.',
        phone,
        purpose: 'REGISTER',
        phoneVerified: true,
        registrationToken
      };
    }

    const partner = await deliveryPartnerPersistenceService.findByPhone(phone);
    if (!partner) {
      throw new NotFoundException(
        'No Delivery Partner account found for this mobile number. Please register first.'
      );
    }
    this.assertNotSuspended(partner);

    const updatedPartner =
      (await deliveryPartnerPersistenceService.updatePartner(partner.id, {
        isPhoneVerified: true,
        lastLoginAt: new Date().toISOString()
      })) || partner;

    const token = signDeliveryPartnerAccessToken({
      partnerId: updatedPartner.id,
      phone: updatedPartner.phone,
      fullName: updatedPartner.fullName,
      tenantId: updatedPartner.tenantId
    });
    const refreshToken = signDeliveryPartnerRefreshToken({
      partnerId: updatedPartner.id,
      phone: updatedPartner.phone,
      tenantId: updatedPartner.tenantId
    });

    companyAdminDataService.recordAuditLog({
      tenantId: updatedPartner.tenantId,
      module: 'DELIVERY_PARTNER_AUTH',
      action: 'PARTNER_LOGIN',
      entityType: 'DELIVERY_PARTNER',
      entityId: updatedPartner.id,
      description: `Delivery Partner ${updatedPartner.fullName} signed in via mobile OTP.`,
      performedBy: updatedPartner.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    return {
      success: true,
      message: 'Login successful.',
      role: DELIVERY_PARTNER_ROLE,
      token,
      refreshToken,
      expiresIn: DELIVERY_PARTNER_ACCESS_TTL_SEC,
      refreshExpiresIn: DELIVERY_PARTNER_REFRESH_TTL_SEC,
      accountStatus: updatedPartner.status,
      partner: sanitizePartnerDto(updatedPartner)
    };
  }

  @Post('register')
  @HttpCode(HttpStatus.CREATED)
  async register(
    @Body()
    body: {
      fullName?: string;
      phone?: string;
      email?: string;
      city?: string;
      state?: string;
      pincode?: string;
      referralCode?: string;
      termsAccepted?: boolean;
      registrationToken?: string;
    },
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const fullName = String(body?.fullName || '').trim();
    const phone = normalizeDeliveryPartnerPhone(body?.phone);
    const email = String(body?.email || '').trim().toLowerCase();
    const city = String(body?.city || '').trim();
    const state = String(body?.state || '').trim();
    const pincode = String(body?.pincode || '').trim();
    const referralCode = String(body?.referralCode || '').trim().toUpperCase();
    const registrationToken = String(body?.registrationToken || '').trim();

    if (fullName.length < 2) {
      throw new BadRequestException('Please enter your full name (minimum 2 characters).');
    }
    if (!isValidIndianMobile(phone)) {
      throw new BadRequestException('Please enter a valid 10-digit Indian mobile number.');
    }
    if (email && !isValidEmailAddress(email)) {
      throw new BadRequestException('Please enter a valid email address.');
    }
    if (city.length < 2) {
      throw new BadRequestException('Please enter your city.');
    }
    if (state.length < 2) {
      throw new BadRequestException('Please enter your state.');
    }
    if (!isValidIndianPincode(pincode)) {
      throw new BadRequestException('Please enter a valid 6-digit Indian PIN code.');
    }
    if (body?.termsAccepted !== true) {
      throw new BadRequestException(
        'You must accept the Delivery Partner Terms & Conditions and Privacy Policy.'
      );
    }

    const devDummyAllowed =
      isDeliveryPartnerDevOtpMode() &&
      registrationToken === 'dev-dummy-verified-token';

    let verifiedReg: ReturnType<typeof verifyDeliveryPartnerRegistrationToken> = null;
    if (!devDummyAllowed) {
      verifiedReg = verifyDeliveryPartnerRegistrationToken(registrationToken);
      if (!verifiedReg || verifiedReg.phone !== phone) {
        throw new UnauthorizedException(
          'Mobile number OTP verification is required before completing registration.'
        );
      }
      if (this.consumedRegJtis.has(verifiedReg.jti)) {
        throw new UnauthorizedException(
          'This registration verification token has already been used. Please verify OTP again.'
        );
      }
    } else {
      const existing = await deliveryPartnerPersistenceService.findByPhone(phone);
      if (existing) {
        throw new ConflictException(
          'A Delivery Partner account with this mobile number already exists. Please login instead.'
        );
      }
    }

    const tenantId = headerTenantId?.trim() || verifiedReg?.tenantId || 'tenant-blr-01';
    const nowIso = new Date().toISOString();
    const partnerRecord: DeliveryPartnerProfileRecord = {
      id: `dp-${Date.now()}-${crypto.randomInt(100, 999)}`,
      tenantId,
      fullName,
      phone,
      ...(email ? { email } : {}),
      city,
      state,
      pincode,
      ...(referralCode ? { referralCode } : {}),
      role: DELIVERY_PARTNER_ROLE,
      status: 'KYC_PENDING',
      kycStatus: 'NOT_SUBMITTED',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: nowIso,
      lastLoginAt: nowIso,
      createdAt: nowIso,
      updatedAt: nowIso
    };

    const created = await deliveryPartnerPersistenceService.createPartner(partnerRecord);
    if (verifiedReg) {
      this.consumedRegJtis.add(verifiedReg.jti);
    }

    const token = signDeliveryPartnerAccessToken({
      partnerId: created.id,
      phone: created.phone,
      fullName: created.fullName,
      tenantId: created.tenantId
    });
    const refreshToken = signDeliveryPartnerRefreshToken({
      partnerId: created.id,
      phone: created.phone,
      tenantId: created.tenantId
    });

    companyAdminDataService.recordAuditLog({
      tenantId: created.tenantId,
      module: 'DELIVERY_PARTNER_AUTH',
      action: 'PARTNER_REGISTERED',
      entityType: 'DELIVERY_PARTNER',
      entityId: created.id,
      description: `New Delivery Partner registered: ${created.fullName} (+91 ${created.phone}, ${created.city}).`,
      performedBy: created.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    return {
      success: true,
      message: 'Registration completed successfully. Please proceed to KYC verification.',
      role: DELIVERY_PARTNER_ROLE,
      token,
      refreshToken,
      expiresIn: DELIVERY_PARTNER_ACCESS_TTL_SEC,
      refreshExpiresIn: DELIVERY_PARTNER_REFRESH_TTL_SEC,
      accountStatus: created.status,
      partner: sanitizePartnerDto(created)
    };
  }

  @Post('refresh')
  @HttpCode(HttpStatus.OK)
  async refresh(@Body() body: { refreshToken?: string }) {
    const refreshToken = String(body?.refreshToken || '').trim();
    const decoded = verifyDeliveryPartnerRefreshToken(refreshToken);
    if (!decoded) {
      throw new UnauthorizedException('Invalid or expired refresh token. Please login again.');
    }
    if (this.revokedRefreshJtis.has(decoded.jti)) {
      throw new UnauthorizedException('Session has been revoked. Please login again.');
    }

    const partner = await deliveryPartnerPersistenceService.findById(decoded.partnerId);
    if (!partner) {
      throw new UnauthorizedException('Delivery Partner account no longer exists.');
    }
    this.assertNotSuspended(partner);

    const token = signDeliveryPartnerAccessToken({
      partnerId: partner.id,
      phone: partner.phone,
      fullName: partner.fullName,
      tenantId: partner.tenantId
    });

    return {
      success: true,
      role: DELIVERY_PARTNER_ROLE,
      token,
      expiresIn: DELIVERY_PARTNER_ACCESS_TTL_SEC,
      accountStatus: partner.status
    };
  }

  @Get('session')
  async session(@Headers('authorization') authHeader?: string) {
    if (!authHeader?.startsWith('Bearer ')) {
      return { authenticated: false };
    }
    const token = authHeader.slice(7).trim();
    const decoded = verifyDeliveryPartnerAccessToken(token);
    if (!decoded) {
      return { authenticated: false };
    }

    const partner = await deliveryPartnerPersistenceService.findById(decoded.partnerId);
    if (!partner) {
      return { authenticated: false };
    }

    return {
      authenticated: true,
      role: DELIVERY_PARTNER_ROLE,
      accountStatus: partner.status,
      partner: sanitizePartnerDto(partner)
    };
  }

  @Post('logout')
  @HttpCode(HttpStatus.OK)
  async logout(@Body() body: { refreshToken?: string }) {
    if (body?.refreshToken) {
      const decoded = verifyDeliveryPartnerRefreshToken(body.refreshToken);
      if (decoded?.jti) {
        this.revokedRefreshJtis.add(decoded.jti);
      }
    }
    return {
      success: true,
      message: 'Logged out successfully.'
    };
  }
}
