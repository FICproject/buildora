import { ForbiddenException, UnauthorizedException } from '@nestjs/common';
import * as crypto from 'crypto';

export const DELIVERY_PARTNER_ROLE = 'DELIVERY_PARTNER' as const;
export const DELIVERY_PARTNER_ACCESS_TTL_SEC = 60 * 60 * 24; // 24 hours
export const DELIVERY_PARTNER_REFRESH_TTL_SEC = 60 * 60 * 24 * 30; // 30 days
export const DELIVERY_PARTNER_REG_TTL_SEC = 60 * 15; // 15 minutes

export type DeliveryPartnerOtpPurpose = 'LOGIN' | 'REGISTER';

export type DeliveryPartnerAccountStatus =
  | 'KYC_PENDING'
  | 'PENDING_VERIFICATION'
  | 'APPROVED'
  | 'ACTIVE'
  | 'INACTIVE'
  | 'REJECTED'
  | 'SUSPENDED';

export interface DeliveryPartnerTokenPayload {
  partnerId: string;
  phone: string;
  fullName: string;
  tenantId: string;
  role: typeof DELIVERY_PARTNER_ROLE;
  tokenType: 'DELIVERY_PARTNER';
  iat: number;
  exp: number;
}

export interface DeliveryPartnerRefreshPayload {
  partnerId: string;
  phone: string;
  tenantId: string;
  role: typeof DELIVERY_PARTNER_ROLE;
  tokenType: 'DELIVERY_PARTNER_REFRESH';
  jti: string;
  iat: number;
  exp: number;
}

export interface DeliveryPartnerRegistrationTokenPayload {
  phone: string;
  tenantId: string;
  purpose: 'REGISTER';
  tokenType: 'DELIVERY_PARTNER_REG';
  jti: string;
  iat: number;
  exp: number;
}

function getSecret(): string {
  const configured = process.env.DELIVERY_PARTNER_JWT_SECRET || process.env.JWT_SECRET;
  if (configured) return configured;
  if (process.env.NODE_ENV === 'production') {
    throw new Error(
      'DELIVERY_PARTNER_JWT_SECRET or JWT_SECRET must be set in production mode.'
    );
  }
  return 'buildora-dev-delivery-partner-secret-change-in-prod';
}

function base64UrlEncode(input: string | Buffer): string {
  return Buffer.from(input)
    .toString('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

function base64UrlDecode(input: string): string {
  const padded =
    input.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (input.length % 4)) % 4);
  return Buffer.from(padded, 'base64').toString('utf8');
}

function signPayload(payload: object): string {
  const header = base64UrlEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = base64UrlEncode(JSON.stringify(payload));
  const sig = crypto
    .createHmac('sha256', getSecret())
    .update(`${header}.${body}`)
    .digest('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
  return `${header}.${body}.${sig}`;
}

function verifyJwtRaw<T>(token: string): T | null {
  if (!token || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  const expectedSig = crypto
    .createHmac('sha256', getSecret())
    .update(`${header}.${body}`)
    .digest('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');

  const sigBuf = Buffer.from(sig);
  const expectedBuf = Buffer.from(expectedSig);
  if (sigBuf.length !== expectedBuf.length || !crypto.timingSafeEqual(sigBuf, expectedBuf)) {
    return null;
  }

  try {
    const parsed = JSON.parse(base64UrlDecode(body));
    const now = Math.floor(Date.now() / 1000);
    if (typeof parsed.exp !== 'number' || parsed.exp < now) return null;
    return parsed as T;
  } catch {
    return null;
  }
}

export function signDeliveryPartnerAccessToken(
  payload: Omit<DeliveryPartnerTokenPayload, 'iat' | 'exp' | 'tokenType' | 'role'>
): string {
  const now = Math.floor(Date.now() / 1000);
  return signPayload({
    ...payload,
    role: DELIVERY_PARTNER_ROLE,
    tokenType: 'DELIVERY_PARTNER',
    iat: now,
    exp: now + DELIVERY_PARTNER_ACCESS_TTL_SEC
  });
}

export function signDeliveryPartnerRefreshToken(
  payload: Omit<DeliveryPartnerRefreshPayload, 'iat' | 'exp' | 'tokenType' | 'role' | 'jti'>
): string {
  const now = Math.floor(Date.now() / 1000);
  return signPayload({
    ...payload,
    role: DELIVERY_PARTNER_ROLE,
    tokenType: 'DELIVERY_PARTNER_REFRESH',
    jti: crypto.randomUUID(),
    iat: now,
    exp: now + DELIVERY_PARTNER_REFRESH_TTL_SEC
  });
}

export function signDeliveryPartnerRegistrationToken(phone: string, tenantId: string): string {
  const now = Math.floor(Date.now() / 1000);
  return signPayload({
    phone,
    tenantId,
    purpose: 'REGISTER',
    tokenType: 'DELIVERY_PARTNER_REG',
    jti: crypto.randomUUID(),
    iat: now,
    exp: now + DELIVERY_PARTNER_REG_TTL_SEC
  });
}

export function verifyDeliveryPartnerAccessToken(
  token: string
): DeliveryPartnerTokenPayload | null {
  const decoded = verifyJwtRaw<DeliveryPartnerTokenPayload>(token);
  if (
    !decoded ||
    decoded.tokenType !== 'DELIVERY_PARTNER' ||
    decoded.role !== DELIVERY_PARTNER_ROLE ||
    !decoded.partnerId
  ) {
    return null;
  }
  return decoded;
}

export function verifyDeliveryPartnerRefreshToken(
  token: string
): DeliveryPartnerRefreshPayload | null {
  const decoded = verifyJwtRaw<DeliveryPartnerRefreshPayload>(token);
  if (
    !decoded ||
    decoded.tokenType !== 'DELIVERY_PARTNER_REFRESH' ||
    decoded.role !== DELIVERY_PARTNER_ROLE ||
    !decoded.partnerId ||
    !decoded.jti
  ) {
    return null;
  }
  return decoded;
}

export function verifyDeliveryPartnerRegistrationToken(
  token: string
): DeliveryPartnerRegistrationTokenPayload | null {
  const decoded = verifyJwtRaw<DeliveryPartnerRegistrationTokenPayload>(token);
  if (
    !decoded ||
    decoded.tokenType !== 'DELIVERY_PARTNER_REG' ||
    decoded.purpose !== 'REGISTER' ||
    !decoded.phone ||
    !decoded.jti
  ) {
    return null;
  }
  return decoded;
}

export function requireDeliveryPartner(authHeader?: string): DeliveryPartnerTokenPayload {
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    throw new UnauthorizedException('Delivery Partner authentication required.');
  }
  const token = authHeader.slice(7).trim();
  const decoded = verifyJwtRaw<Record<string, any>>(token);
  if (!decoded) {
    throw new UnauthorizedException('Session expired or invalid. Please login again.');
  }
  if (decoded.tokenType !== 'DELIVERY_PARTNER' || decoded.role !== DELIVERY_PARTNER_ROLE) {
    throw new ForbiddenException(
      'Access denied. Only Delivery Partner accounts are permitted on this endpoint.'
    );
  }
  return decoded as DeliveryPartnerTokenPayload;
}

export function normalizeDeliveryPartnerPhone(raw: unknown): string {
  if (typeof raw !== 'string') return '';
  let digits = raw.replace(/\D/g, '');
  if (digits.length > 10 && digits.startsWith('91')) {
    digits = digits.slice(2);
  }
  if (digits.length === 11 && digits.startsWith('0')) {
    digits = digits.slice(1);
  }
  return digits;
}

export function isValidIndianMobile(phone: string): boolean {
  return /^[6-9]\d{9}$/.test(phone);
}

export function isValidIndianPincode(pincode: string): boolean {
  return /^[1-9]\d{5}$/.test(pincode);
}

export function isValidEmailAddress(email: string): boolean {
  return /^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(email);
}

export function isDeliveryPartnerDevOtpMode(): boolean {
  if (process.env.STRICT_OTP_PROVIDERS === 'true') {
    return false;
  }
  const explicitMode = (
    process.env.DELIVERY_PARTNER_OTP_MODE ||
    process.env.CUSTOMER_OTP_MODE ||
    process.env.OTP_DELIVERY_MODE ||
    ''
  )
    .trim()
    .toUpperCase();
  if (explicitMode === 'DEV' || explicitMode === 'DUMMY') return true;
  if (explicitMode === 'SMS' || explicitMode === 'LIVE' || explicitMode === 'PROD') return false;
  return process.env.NODE_ENV !== 'production' && process.env.ALLOW_DEV_OTP_FALLBACK !== 'false';
}

export function generateDeliveryPartnerOtp(): string {
  if (isDeliveryPartnerDevOtpMode()) {
    return '123456';
  }
  return String(crypto.randomInt(100000, 1000000));
}

export function hashDeliveryPartnerOtp(
  phone: string,
  purpose: DeliveryPartnerOtpPurpose,
  otp: string,
  salt: string
): string {
  return crypto
    .createHmac('sha256', getSecret())
    .update(`dp:${purpose}:${phone}:${salt}:${otp}`)
    .digest('hex');
}
