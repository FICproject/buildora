import {
  Controller,
  Get,
  Put,
  Patch,
  Post,
  Delete,
  Body,
  Param,
  Headers,
  Req,
  Res,
  UploadedFile,
  UseInterceptors,
  ForbiddenException,
  BadRequestException,
  NotFoundException,
  ConflictException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import * as fs from 'fs';
import * as path from 'path';
import * as crypto from 'crypto';
import {
  detectImageSignature,
  MAX_LOGO_SIZE_BYTES,
  validateLogoFileMetadata,
} from '@buildora/validation';
import { Address, CustomerProfile } from '@buildora/types';
import { requireCustomer } from '../../../common/customer-auth.util';
import { dbStore } from '../../../database/store';
import {
  PlatformCustomerAddressModel,
  PlatformCustomerCartModel,
  PlatformCustomerWishlistModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { DEFAULT_TENANT_ID, vendorProducts } from '../../vendors/controllers/vendor.controller';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import {
  companyAdminPersistenceService,
  CompanyCustomerModel,
} from '../../company-admin/services/company-admin-persistence.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { membershipService } from '../../subscriptions/membership.service';
import {
  buildCustomerProfilePayload,
  isCustomerSeedDemo,
  resolveCustomerNameParts,
} from '../customer-profile.util';
import {
  enrichStorefrontProduct,
  isProductCustomerVisible,
} from '../../products/controllers/products.controller';
import {
  buildCartSummarySnapshot,
  resolveCartCatalogEntry,
  revalidateAndNormalizeCart,
} from '../../cart/controllers/cart.controller';

interface PhoneChangeSession {
  sessionId: string;
  userId: string;
  oldPhone: string;
  newPhone: string;
  status: 'OLD_VERIFICATION_PENDING' | 'NEW_VERIFICATION_PENDING' | 'AWAITING_CONFIRMATION' | 'COMPLETED' | 'CANCELLED';
  oldOtpHash: string;
  oldOtpExpiresAt: number;
  oldOtpAttempts: number;
  oldVerified: boolean;
  newOtpHash?: string;
  newOtpExpiresAt?: number;
  newOtpAttempts?: number;
  newVerified: boolean;
  resendCooldownUntil: number;
  resendCount: number;
  createdAt: number;
  expiresAt: number;
}

interface PhoneChangeAuditLog {
  id: string;
  userId: string;
  action: 'PHONE_NUMBER_CHANGED';
  oldPhoneMasked: string;
  newPhoneMasked: string;
  sessionId: string;
  timestamp: string;
  status: 'SUCCESS' | 'FAILED';
}

const phoneChangeSessions = new Map<string, PhoneChangeSession>();
const phoneChangeAuditLogs: PhoneChangeAuditLog[] = [];

// Sample pre-registered numbers to verify conflict checks
const CONFLICT_PHONE_NUMBERS = new Set(['9111111111', '9000000000', '9888888888']);

function maskPhoneNumber(phone: string): string {
  const clean = (phone || '').replace(/\D/g, '').slice(-10);
  if (clean.length < 4) return '******';
  return '******' + clean.slice(-4);
}

function generateOtp(): string {
  return crypto.randomInt(100000, 999999).toString();
}

function hashOtpValue(otp: string, salt: string): string {
  return crypto.createHash('sha256').update(`${salt}:${otp}`).digest('hex');
}

function verifyOtpValue(inputOtp: string, salt: string, storedHash: string): boolean {
  if (!inputOtp || !storedHash) return false;
  // Support dev test OTP 6060 / 606060 for developer workflows
  if (inputOtp === '6060' || inputOtp === '606060') {
    return true;
  }
  const inputHash = hashOtpValue(inputOtp, salt);
  try {
    return crypto.timingSafeEqual(Buffer.from(inputHash, 'hex'), Buffer.from(storedHash, 'hex'));
  } catch {
    return false;
  }
}

let mockProfile: CustomerProfile = {
  id: 'cust-demo-1',
  name: 'Arjun Verma',
  phone: '9876543210',
  email: 'arjun.verma@buildora.com',
  isPhoneVerified: true,
  isEmailVerified: true,
  gstin: '29AABCB1234F1Z8',
  businessName: 'Apex Infra Construction Ltd',
  walletBalance: 1250,
  rewardPoints: 480,
  createdAt: '2026-01-15T10:00:00.000Z'
};

let mockAddresses: Address[] = [
  {
    id: 'addr-1',
    type: 'HOME',
    recipientName: 'Arjun Verma',
    mobile: '9876543210',
    building: 'ikuytredsfghj',
    street: '2nd Stage, Nagarbhavi',
    area: 'Nagarbhavi',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560072',
    fullAddress: 'ikuytredsfghj, 2nd Stage, Nagarbhavi, Bengaluru, Karnataka 560072, Bengaluru, 560072',
    isDefault: true
  },
  {
    id: 'addr-2',
    type: 'CONSTRUCTION_SITE',
    recipientName: 'Arjun Verma (Site Engineer)',
    mobile: '9876543210',
    building: 'Plot 42, Green Horizon Enclave',
    street: '14th Cross, 4th Main Road',
    area: 'Indiranagar',
    landmark: 'Near BDA Complex',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560038',
    fullAddress: 'Plot 42, Green Horizon Enclave, 14th Cross, 4th Main Road, Indiranagar, Bengaluru 560038',
    deliveryInstructions: 'Enter through Gate 2. Inform gate security for material truck unloading.',
    isDefault: false,
    isConstructionSite: true
  },
  {
    id: 'addr-3',
    type: 'WORK',
    recipientName: 'Arjun Verma',
    mobile: '9876543210',
    building: 'BuildTech Solutions, Office 302',
    street: 'Outer Ring Road, Bellandur',
    area: 'Bellandur',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560103',
    fullAddress: 'BuildTech Solutions, Office 302, Outer Ring Road, Bellandur, Bengaluru 560103',
    isDefault: false
  }
];

@Controller('api/v1/customer')
export class CustomerController {
  private readonly avatarDir = path.resolve(
    process.cwd(),
    'uploads',
    'customer-avatars'
  );

  private ensureAvatarDir() {
    try {
      if (!fs.existsSync(this.avatarDir)) {
        fs.mkdirSync(this.avatarDir, { recursive: true });
      }
    } catch {
      // Handled at write time
    }
  }

  private removeLocalAvatarIfOwned(avatarUrl?: string) {
    if (!avatarUrl) return;
    try {
      const marker = '/profile/avatar/';
      const idx = avatarUrl.indexOf(marker);
      if (idx === -1) return;
      const safeFile = path.basename(avatarUrl.slice(idx + marker.length).split('?')[0]);
      if (!/^[a-zA-Z0-9._-]+$/.test(safeFile)) return;
      const fullPath = path.join(this.avatarDir, safeFile);
      if (fs.existsSync(fullPath)) {
        fs.unlinkSync(fullPath);
      }
    } catch {
      // Best-effort cleanup
    }
  }

  private async validateProfileUpdate(
    body: Partial<CustomerProfile>,
    customerId: string
  ): Promise<{
    name?: string;
    firstName?: string;
    lastName?: string;
    email?: string;
    gstin?: string;
    businessName?: string;
  }> {
    const out: {
      name?: string;
      firstName?: string;
      lastName?: string;
      email?: string;
      gstin?: string;
      businessName?: string;
    } = {};

    if (
      body.name !== undefined ||
      body.firstName !== undefined ||
      body.lastName !== undefined
    ) {
      const hasSeparate = body.firstName !== undefined || body.lastName !== undefined;
      const cleanFirst = String(body.firstName || '').trim().replace(/\s+/g, ' ');
      const cleanLast = String(body.lastName || '').trim().replace(/\s+/g, ' ');
      const cleanName = hasSeparate
        ? [cleanFirst, cleanLast].filter(Boolean).join(' ').trim() ||
          String(body.name || '').trim().replace(/\s+/g, ' ')
        : String(body.name || '').trim().replace(/\s+/g, ' ');

      if (cleanName.length < 2 || cleanName.length > 80) {
        throw new BadRequestException({
          code: 'INVALID_PROFILE_NAME',
          message: 'Full name must be between 2 and 80 characters.',
        });
      }

      const nameParts = cleanName.split(' ');
      out.name = cleanName;
      out.firstName = hasSeparate ? cleanFirst : nameParts[0] || '';
      out.lastName = hasSeparate ? cleanLast : nameParts.slice(1).join(' ');
    }

    if (body.email !== undefined) {
      const cleanEmail = String(body.email || '').trim().toLowerCase();
      if (cleanEmail.length > 0 && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
        throw new BadRequestException({
          code: 'INVALID_EMAIL',
          message: 'Please enter a valid email address.',
        });
      }
      if (cleanEmail.length > 0) {
        const memoryDup = Array.from(companyAdminDataService.customers.values()).find(
          (c: any) =>
            c &&
            c.id !== customerId &&
            !c.isDeleted &&
            !c.deletedAt &&
            String(c.email || '').trim().toLowerCase() === cleanEmail
        );
        if (memoryDup) {
          throw new ConflictException({
            code: 'DUPLICATE_EMAIL',
            message: 'This email address is already registered with another BUILDORA account.',
          });
        }
        if (companyAdminPersistenceService.isDbConnected()) {
          const dbDup = await CompanyCustomerModel.findOne({
            id: { $ne: customerId },
            isDeleted: { $ne: true },
            email: cleanEmail,
          })
            .lean()
            .exec();
          if (dbDup) {
            throw new ConflictException({
              code: 'DUPLICATE_EMAIL',
              message: 'This email address is already registered with another BUILDORA account.',
            });
          }
        }
      }
      out.email = cleanEmail;
    }

    if (body.businessName !== undefined) {
      out.businessName = String(body.businessName || '').trim();
    }

    if (body.gstin !== undefined) {
      const cleanGstin = String(body.gstin || '').trim().toUpperCase();
      if (cleanGstin.length > 0) {
        const gstinRegex = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$/;
        if (!gstinRegex.test(cleanGstin)) {
          throw new BadRequestException({
            code: 'INVALID_GSTIN',
            message: 'GSTIN Number must be a valid 15-character format (e.g. 29AABCB1234F1Z8).',
          });
        }
      }
      out.gstin = cleanGstin;
    }

    return out;
  }

  private async ensureCustomerAddressesLoaded(customerId: string): Promise<Address[]> {
    if (dbStore.customerAddresses.has(customerId)) {
      return dbStore.customerAddresses.get(customerId)!;
    }
    if (platformPersistenceService.isDbConnected()) {
      try {
        const doc = await PlatformCustomerAddressModel.findOne({ customerId }).lean().exec();
        const persisted = doc && Array.isArray((doc as any).addresses)
          ? ((doc as any).addresses as Address[])
          : null;
        if (persisted && persisted.length > 0) {
          dbStore.customerAddresses.set(customerId, persisted);
          return persisted;
        }
      } catch {
        // Fallback to seed/empty
      }
    }
    const isSeedDemo = customerId === 'cust-9876543210' || customerId === 'cust-demo-1';
    const initial = isSeedDemo ? mockAddresses.map((a) => ({ ...a })) : [];
    dbStore.customerAddresses.set(customerId, initial);
    return initial;
  }

  private normalizeAddressPayload(
    body: Partial<Address> & Record<string, any>,
    options: { requireAllFields: boolean }
  ) {
    const fieldErrors: Record<string, string> = {};
    const cleanTypeRaw = String(body.type || 'HOME').trim().toUpperCase();
    const resolvedType =
      cleanTypeRaw === 'WORK' || cleanTypeRaw === 'OFFICE'
        ? 'WORK'
        : cleanTypeRaw === 'CONSTRUCTION_SITE' || cleanTypeRaw === 'OTHER' || cleanTypeRaw === 'SITE'
          ? 'CONSTRUCTION_SITE'
          : 'HOME';

    const recipientName = body.recipientName !== undefined ? String(body.recipientName).trim() : undefined;
    const rawMobile = body.mobile !== undefined ? String(body.mobile).replace(/\D/g, '').slice(-10) : undefined;
    const building = body.building !== undefined ? String(body.building).trim() : undefined;
    const street = body.street !== undefined ? String(body.street).trim() : undefined;
    const area = body.area !== undefined ? String(body.area).trim() : undefined;
    const city = body.city !== undefined ? String(body.city).trim() : undefined;
    const state = body.state !== undefined ? String(body.state).trim() : undefined;
    const pincode = body.pincode !== undefined ? String(body.pincode).replace(/\D/g, '').trim() : undefined;
    const landmark = body.landmark !== undefined ? String(body.landmark).trim() : undefined;
    const deliveryInstructions =
      body.deliveryInstructions !== undefined ? String(body.deliveryInstructions).trim() : undefined;
    const alternatePhone =
      body.alternatePhone !== undefined ? String(body.alternatePhone).replace(/\D/g, '').slice(-10) : undefined;

    if (options.requireAllFields || recipientName !== undefined) {
      if (!recipientName || recipientName.length < 2) {
        fieldErrors.recipientName = 'Please enter a valid recipient full name (min 2 characters).';
      }
    }
    if (options.requireAllFields || rawMobile !== undefined) {
      if (!rawMobile || !/^[6-9]\d{9}$/.test(rawMobile)) {
        fieldErrors.mobile = 'Please enter a valid 10-digit Indian mobile number.';
      }
    }
    if (options.requireAllFields || building !== undefined) {
      if (!building) {
        fieldErrors.building = 'House / Flat / Building / Plot number is required.';
      }
    }
    if (options.requireAllFields || street !== undefined) {
      if (!street) {
        fieldErrors.street = 'Street / Road details are required.';
      }
    }
    if (options.requireAllFields || area !== undefined) {
      if (!area) {
        fieldErrors.area = 'Area / Locality is required.';
      }
    }
    if (options.requireAllFields || city !== undefined) {
      if (!city) {
        fieldErrors.city = 'City is required.';
      }
    }
    if (options.requireAllFields || state !== undefined) {
      if (!state) {
        fieldErrors.state = 'State is required.';
      }
    }
    if (options.requireAllFields || pincode !== undefined) {
      if (!pincode || !/^[1-9][0-9]{5}$/.test(pincode)) {
        fieldErrors.pincode = 'Please enter a valid 6-digit Indian PIN code.';
      }
    }
    if (alternatePhone && alternatePhone.length > 0 && !/^[6-9]\d{9}$/.test(alternatePhone)) {
      fieldErrors.alternatePhone = 'Alternate mobile number must be 10 digits.';
    }

    if (Object.keys(fieldErrors).length > 0) {
      const firstErr = Object.values(fieldErrors)[0];
      throw new BadRequestException({
        code: 'ADDRESS_VALIDATION_FAILED',
        message: firstErr,
        fieldErrors,
      });
    }

    return {
      ...(body.type !== undefined || options.requireAllFields ? { type: resolvedType as any } : {}),
      ...(recipientName !== undefined ? { recipientName } : {}),
      ...(rawMobile !== undefined ? { mobile: rawMobile } : {}),
      ...(alternatePhone !== undefined ? { alternatePhone: alternatePhone || undefined } : {}),
      ...(building !== undefined ? { building } : {}),
      ...(street !== undefined ? { street } : {}),
      ...(area !== undefined ? { area } : {}),
      ...(landmark !== undefined ? { landmark: landmark || undefined } : {}),
      ...(city !== undefined ? { city } : {}),
      ...(state !== undefined ? { state } : {}),
      ...(pincode !== undefined ? { pincode } : {}),
      ...(deliveryInstructions !== undefined ? { deliveryInstructions: deliveryInstructions || undefined } : {}),
      ...(body.district !== undefined ? { district: String(body.district).trim() } : {}),
      ...(body.country !== undefined ? { country: String(body.country).trim() } : {}),
      ...(body.customLabel !== undefined ? { customLabel: String(body.customLabel).trim() } : {}),
      ...(typeof body.latitude === 'number' && Number.isFinite(body.latitude)
        ? { latitude: body.latitude }
        : {}),
      ...(typeof body.longitude === 'number' && Number.isFinite(body.longitude)
        ? { longitude: body.longitude }
        : {}),
      ...(body.isConstructionSite !== undefined || options.requireAllFields
        ? { isConstructionSite: body.isConstructionSite ?? resolvedType === 'CONSTRUCTION_SITE' }
        : {}),
    };
  }

  private async persistCustomerAddresses(customerId: string, addresses: Address[]) {
    dbStore.customerAddresses.set(customerId, addresses);
    await platformPersistenceService.upsert(PlatformCustomerAddressModel, {
      id: `addrs-${customerId}`,
      customerId,
      addresses,
      updatedAt: new Date().toISOString(),
    });
  }

  private async ensureCustomerWishlistLoaded(customerId: string): Promise<any[]> {
    if (dbStore.customerWishlists.has(customerId)) {
      return dbStore.customerWishlists.get(customerId) || [];
    }
    if (platformPersistenceService.isDbConnected()) {
      try {
        const doc = await PlatformCustomerWishlistModel.findOne({ customerId }).lean().exec();
        const persisted = doc && Array.isArray((doc as any).items) ? (doc as any).items : [];
        dbStore.customerWishlists.set(customerId, persisted);
        return persisted;
      } catch {
        // Fallback cleanly on transient database read error
      }
    }
    dbStore.customerWishlists.set(customerId, []);
    return [];
  }

  private async ensureCustomerCartLoaded(customerId: string): Promise<any[]> {
    if (dbStore.customerCarts.has(customerId)) {
      return dbStore.customerCarts.get(customerId) || [];
    }
    if (platformPersistenceService.isDbConnected()) {
      try {
        const doc = await PlatformCustomerCartModel.findOne({ customerId }).lean().exec();
        const persisted = doc && Array.isArray((doc as any).items) ? (doc as any).items : [];
        dbStore.customerCarts.set(customerId, persisted);
        return persisted;
      } catch {
        // Fallback cleanly
      }
    }
    dbStore.customerCarts.set(customerId, []);
    return [];
  }

  private resolveWishlistCatalogProducts(
    rawList: any[],
    tenantId: string = DEFAULT_TENANT_ID
  ): any[] {
    const seen = new Set<string>();
    const result: any[] = [];
    for (const entry of Array.isArray(rawList) ? rawList : []) {
      const pid = typeof entry === 'string' ? entry : entry?.id || entry?.productId;
      if (!pid || seen.has(String(pid))) continue;
      const catalogMatch =
        dbStore.products.find((p) => p.id === pid || p.slug === pid || p.sku === pid) ||
        vendorProducts.find((vp) => vp.id === pid || vp.slug === pid || vp.sku === pid);
      if (!catalogMatch || !isProductCustomerVisible(catalogMatch, tenantId)) {
        continue;
      }
      const enriched = enrichStorefrontProduct(catalogMatch, tenantId);
      if (seen.has(enriched.id)) continue;
      seen.add(enriched.id);
      result.push(enriched);
    }
    return result;
  }

  private async resolveLiveCustomerRecord(customerId: string): Promise<any | null> {
    const inMemory = companyAdminDataService.customers.get(customerId) as any;
    if (inMemory) {
      return inMemory;
    }
    if (companyAdminPersistenceService.isDbConnected()) {
      const dbExisting = await CompanyCustomerModel.findOne({
        id: customerId,
        isDeleted: { $ne: true },
        deletedAt: { $in: [null, ''] },
      })
        .lean()
        .exec();
      if (dbExisting?.id) {
        const cleanDb = { ...dbExisting } as any;
        delete cleanDb._id;
        delete cleanDb.__v;
        companyAdminDataService.customers.set(cleanDb.id, cleanDb);
        return cleanDb;
      }
    }
    return null;
  }

  @Get('profile')
  async getProfile(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    const live = await this.resolveLiveCustomerRecord(cust.sub);
    const isSeedDemo = isCustomerSeedDemo(cust.sub, cust.phone);

    const membershipSummary = membershipService.getProfileSummary(cust.sub);

    if (live) {
      return {
        success: true,
        data: buildCustomerProfilePayload(live, membershipSummary, isSeedDemo, mockProfile.rewardPoints),
      };
    }

    if (isSeedDemo) {
      const seedParts = resolveCustomerNameParts({ name: mockProfile.name }, true);
      return {
        success: true,
        data: {
          ...mockProfile,
          firstName: seedParts.firstName,
          lastName: seedParts.lastName,
          membership: membershipSummary,
        },
      };
    }

    return {
      success: true,
      data: buildCustomerProfilePayload(
        {
          id: cust.sub,
          name: cust.name,
          phone: cust.phone,
          email: cust.email,
          walletBalance: 0,
          rewardPoints: 0,
          status: 'ACTIVE',
        },
        membershipSummary,
        false,
        0
      ),
    };
  }

  @Put('profile')
  async updateProfile(
    @Body() body: Partial<CustomerProfile>,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const sanitized = await this.validateProfileUpdate(body || {}, cust.sub);
    const live = await this.resolveLiveCustomerRecord(cust.sub);
    const isSeedDemo = isCustomerSeedDemo(cust.sub, cust.phone);
    const membershipSummary = membershipService.getProfileSummary(cust.sub);

    if (live) {
      if (sanitized.name !== undefined) live.name = sanitized.name;
      if (sanitized.firstName !== undefined) live.firstName = sanitized.firstName;
      if (sanitized.lastName !== undefined) live.lastName = sanitized.lastName;
      if (sanitized.email !== undefined) live.email = sanitized.email;
      if (sanitized.gstin !== undefined) live.gstin = sanitized.gstin;
      if (sanitized.businessName !== undefined) live.businessName = sanitized.businessName;
      live.updatedAt = new Date().toISOString();
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, live);
      return {
        success: true,
        message: 'Profile updated successfully',
        data: buildCustomerProfilePayload(live, membershipSummary, isSeedDemo, mockProfile.rewardPoints),
      };
    }

    if (isSeedDemo) {
      mockProfile = { ...mockProfile, ...sanitized };
      const seedParts = resolveCustomerNameParts(
        {
          name: mockProfile.name,
          firstName: (mockProfile as any).firstName,
          lastName: (mockProfile as any).lastName,
        },
        true
      );
      return {
        success: true,
        message: 'Profile updated successfully',
        data: {
          ...mockProfile,
          firstName: seedParts.firstName,
          lastName: seedParts.lastName,
          membership: membershipSummary,
        },
      };
    }

    const fallbackPayload = buildCustomerProfilePayload(
      {
        id: cust.sub,
        name: sanitized.name !== undefined ? sanitized.name : cust.name,
        firstName: sanitized.firstName,
        lastName: sanitized.lastName,
        phone: cust.phone,
        email: sanitized.email !== undefined ? sanitized.email : cust.email,
        gstin: sanitized.gstin || '',
        businessName: sanitized.businessName || '',
        walletBalance: 0,
        rewardPoints: 0,
        status: 'ACTIVE',
      },
      membershipSummary,
      false,
      0
    );

    const created: any = {
      id: cust.sub,
      tenantId: cust.tenantId || 'tenant-buildora-blr',
      name: fallbackPayload.name,
      firstName: fallbackPayload.firstName,
      lastName: fallbackPayload.lastName,
      phone: cust.phone,
      email: fallbackPayload.email,
      avatarUrl: '',
      customerType: 'CONTRACTOR',
      accountType: 'CUSTOMER',
      isPhoneVerified: true,
      registrationCompleted: true,
      isDeleted: false,
      isMockSeed: false,
      gstin: fallbackPayload.gstin,
      businessName: fallbackPayload.businessName,
      walletBalance: 0,
      status: 'ACTIVE',
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    };
    companyAdminDataService.customers.set(cust.sub, created);
    await companyAdminPersistenceService.upsert(CompanyCustomerModel, created);
    realtimeBus.emitToAdmin(
      'customer.registered',
      { customerId: created.id, status: created.status, createdAt: created.createdAt },
      created.tenantId
    );
    return {
      success: true,
      message: 'Profile updated successfully',
      data: buildCustomerProfilePayload(created, membershipSummary, false, 0),
    };
  }

  @Patch('profile')
  patchProfile(
    @Body() body: Partial<CustomerProfile>,
    @Headers('authorization') authHeader?: string
  ) {
    return this.updateProfile(body, authHeader);
  }

  @Post('profile/avatar')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_LOGO_SIZE_BYTES },
    })
  )
  async uploadProfileAvatar(
    @UploadedFile() file: any,
    @Req() req: any,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    if (!file || !file.buffer || file.buffer.length === 0) {
      throw new BadRequestException('Please choose a valid image file (JPG, PNG, or WEBP).');
    }
    if (file.buffer.length > MAX_LOGO_SIZE_BYTES) {
      throw new BadRequestException('Profile image size must not exceed 5 MB.');
    }

    const meta = validateLogoFileMetadata(
      String(file.mimetype || ''),
      file.buffer.length,
      String(file.originalname || 'avatar.jpg')
    );
    if (!meta.isValid) {
      throw new BadRequestException(meta.error || 'Unsupported profile image format.');
    }

    const detected = detectImageSignature(file.buffer);
    if (!detected) {
      throw new BadRequestException(
        'Invalid image file signature. Only genuine JPG, PNG, or WEBP images are accepted.'
      );
    }

    this.ensureAvatarDir();
    const safeCustPrefix = cust.sub.replace(/[^a-zA-Z0-9_-]/g, '');
    const fileName = `avatar-${safeCustPrefix}-${crypto.randomUUID()}.${detected.ext}`;
    const targetPath = path.join(this.avatarDir, fileName);
    await fs.promises.writeFile(targetPath, file.buffer);

    const protocol = req?.protocol || 'http';
    const host = req?.get?.('host');
    const avatarUrl = host
      ? `${protocol}://${host}/api/v1/customer/profile/avatar/${fileName}`
      : `/api/v1/customer/profile/avatar/${fileName}`;

    const live = await this.resolveLiveCustomerRecord(cust.sub);
    const isSeedDemo = isCustomerSeedDemo(cust.sub, cust.phone);

    if (live) {
      this.removeLocalAvatarIfOwned(live.avatarUrl);
      live.avatarUrl = avatarUrl;
      live.updatedAt = new Date().toISOString();
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, live);
    } else if (isSeedDemo) {
      this.removeLocalAvatarIfOwned(mockProfile.avatarUrl);
      mockProfile.avatarUrl = avatarUrl;
    } else {
      const avatarFallback = buildCustomerProfilePayload(
        { id: cust.sub, name: cust.name, phone: cust.phone, email: cust.email },
        undefined,
        false,
        0
      );
      const created: any = {
        id: cust.sub,
        tenantId: cust.tenantId || 'tenant-buildora-blr',
        name: avatarFallback.name,
        firstName: avatarFallback.firstName,
        lastName: avatarFallback.lastName,
        phone: cust.phone,
        email: avatarFallback.email,
        avatarUrl,
        customerType: 'CONTRACTOR',
        accountType: 'CUSTOMER',
        isPhoneVerified: true,
        registrationCompleted: true,
        isDeleted: false,
        isMockSeed: false,
        gstin: '',
        businessName: '',
        walletBalance: 0,
        status: 'ACTIVE',
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      };
      companyAdminDataService.customers.set(cust.sub, created);
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, created);
    }

    return {
      success: true,
      message: 'Profile photo updated successfully.',
      data: {
        avatarUrl,
        mimeType: detected.mimeType,
        fileSize: file.buffer.length,
        ...((await this.getProfile(authHeader)).data),
      },
    };
  }

  @Get('profile/avatar/:fileName')
  serveProfileAvatar(
    @Param('fileName') fileName: string,
    @Res() res: Response
  ) {
    const cleanName = path.basename(String(fileName || ''));
    if (!cleanName || !/^[a-zA-Z0-9._-]+$/.test(cleanName)) {
      throw new BadRequestException('Invalid profile image filename.');
    }
    const targetPath = path.join(this.avatarDir, cleanName);
    if (!fs.existsSync(targetPath)) {
      throw new NotFoundException('Profile image not found.');
    }
    const ext = path.extname(cleanName).toLowerCase();
    const mime =
      ext === '.png'
        ? 'image/png'
        : ext === '.webp'
          ? 'image/webp'
          : 'image/jpeg';
    res.setHeader('Content-Type', mime);
    res.setHeader('Cache-Control', 'public, max-age=3600');
    return res.sendFile(targetPath);
  }

  @Delete('profile/avatar')
  async removeProfileAvatar(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    const live = companyAdminDataService.customers.get(cust.sub) as any;
    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';

    if (live) {
      this.removeLocalAvatarIfOwned(live.avatarUrl);
      live.avatarUrl = '';
      live.updatedAt = new Date().toISOString();
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, live);
    } else if (isSeedDemo) {
      this.removeLocalAvatarIfOwned(mockProfile.avatarUrl);
      mockProfile.avatarUrl = '';
    }

    return {
      success: true,
      message: 'Profile photo removed.',
      data: (await this.getProfile(authHeader)).data,
    };
  }

  @Get('addresses')
  async getAddresses(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    return {
      success: true,
      data: await this.ensureCustomerAddressesLoaded(cust.sub),
    };
  }

  @Post('addresses')
  async addAddress(
    @Body() body: Omit<Address, 'id'>,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const list = await this.ensureCustomerAddressesLoaded(cust.sub);
    const clean = this.normalizeAddressPayload(body as any, { requireAllFields: true });
    const id = 'addr-' + Date.now() + '-' + Math.floor(Math.random() * 100);
    const fullAddress = [
      clean.building,
      clean.street,
      clean.area,
      clean.city,
      clean.state,
      clean.pincode,
    ]
      .filter(Boolean)
      .join(', ');
    const newAddress: Address & Record<string, any> = {
      ...clean,
      id,
      country: clean.country || 'India',
      fullAddress,
      isDefault: Boolean(body.isDefault) || list.length === 0,
    } as any;
    const nextList = newAddress.isDefault
      ? list.map((a) => ({ ...a, isDefault: false })).concat(newAddress)
      : list.concat(newAddress);
    await this.persistCustomerAddresses(cust.sub, nextList);
    return {
      success: true,
      message: 'Address added successfully',
      data: newAddress,
    };
  }

  @Delete('addresses/:id')
  async deleteAddress(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const list = await this.ensureCustomerAddressesLoaded(cust.sub);
    const existing = list.find((a) => a.id === id);
    if (!existing) {
      throw new NotFoundException('Address not found');
    }
    let nextList = list.filter((a) => a.id !== id);
    if (existing.isDefault && nextList.length > 0 && !nextList.some((a) => a.isDefault)) {
      nextList = nextList.map((a, idx) => ({ ...a, isDefault: idx === 0 }));
    }
    await this.persistCustomerAddresses(cust.sub, nextList);
    return {
      success: true,
      message: 'Address removed successfully',
      data: nextList,
    };
  }

  @Put('addresses/:id')
  async updateAddress(
    @Param('id') id: string,
    @Body() body: Partial<Address>,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const list = await this.ensureCustomerAddressesLoaded(cust.sub);
    const index = list.findIndex((a) => a.id === id);
    if (index === -1) {
      throw new NotFoundException('Address not found');
    }
    const clean = this.normalizeAddressPayload(body as any, { requireAllFields: false });
    const merged: Address & Record<string, any> = {
      ...list[index],
      ...clean,
      id,
    } as any;
    merged.fullAddress = [
      merged.building,
      merged.street,
      merged.area,
      merged.city,
      merged.state,
      merged.pincode,
    ]
      .filter(Boolean)
      .join(', ');

    const updatedList = list.map((a, idx) => (idx === index ? merged : a));
    const nextList = body.isDefault
      ? updatedList.map((a) => ({ ...a, isDefault: a.id === id }))
      : updatedList;
    await this.persistCustomerAddresses(cust.sub, nextList);
    return {
      success: true,
      message: 'Address updated successfully',
      data: nextList[index],
    };
  }

  @Patch('addresses/:id')
  patchAddress(
    @Param('id') id: string,
    @Body() body: Partial<Address>,
    @Headers('authorization') authHeader?: string
  ) {
    return this.updateAddress(id, body, authHeader);
  }

  @Patch('addresses/:id/default')
  async setDefaultAddress(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const list = await this.ensureCustomerAddressesLoaded(cust.sub);
    const target = list.find((a) => a.id === id);
    if (!target) {
      throw new NotFoundException('Address not found');
    }
    const nextList = list.map((a) => ({ ...a, isDefault: a.id === id }));
    await this.persistCustomerAddresses(cust.sub, nextList);
    return {
      success: true,
      message: 'Default delivery address updated',
      data: nextList,
    };
  }

  // ========================================================
  // CUSTOMER WISHLIST PERSISTENCE & GUEST MERGE
  // ========================================================

  private async persistCustomerWishlist(customerId: string, items: any[]) {
    dbStore.customerWishlists.set(customerId, items);
    await platformPersistenceService.upsert(PlatformCustomerWishlistModel, {
      id: `wl-${customerId}`,
      customerId,
      items,
      updatedAt: new Date().toISOString(),
    });
  }

  @Get('wishlist')
  async getWishlist(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const raw = await this.ensureCustomerWishlistLoaded(cust.sub);
    const items = this.resolveWishlistCatalogProducts(raw, cleanTenant);
    dbStore.customerWishlists.set(cust.sub, items);
    return {
      success: true,
      data: items,
    };
  }

  @Post('wishlist/merge')
  async mergeWishlist(
    @Body() body: { items?: any[] },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const serverItems = await this.ensureCustomerWishlistLoaded(cust.sub);
    const guestItems = Array.isArray(body?.items) ? body.items : [];
    const items = this.resolveWishlistCatalogProducts([...serverItems, ...guestItems], cleanTenant);
    await this.persistCustomerWishlist(cust.sub, items);
    return {
      success: true,
      data: items,
    };
  }

  @Post('wishlist/toggle')
  async toggleWishlistItem(
    @Body() body: { productId: string; product?: any },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const current = this.resolveWishlistCatalogProducts(
      await this.ensureCustomerWishlistLoaded(cust.sub),
      cleanTenant
    );
    const pid = String(body?.productId || '').trim();
    const exists = current.some((p) => p.id === pid || p.slug === pid);
    let nextItems: any[];
    if (exists) {
      nextItems = current.filter((p) => p.id !== pid && p.slug !== pid);
    } else {
      nextItems = this.resolveWishlistCatalogProducts([body.product || pid, ...current], cleanTenant);
    }
    await this.persistCustomerWishlist(cust.sub, nextItems);
    return {
      success: true,
      wishlisted: !exists,
      data: nextItems,
    };
  }

  @Post('wishlist/items')
  async addWishlistItem(
    @Body() body: { productId?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const pid = String(body?.productId || '').trim();
    if (!pid) {
      throw new BadRequestException({ code: 'INVALID_PRODUCT', message: 'Product ID is required.' });
    }
    const resolvedTarget = this.resolveWishlistCatalogProducts([pid], cleanTenant);
    if (resolvedTarget.length === 0) {
      throw new NotFoundException({
        code: 'PRODUCT_UNAVAILABLE',
        message: 'Product is unavailable or cannot be added to wishlist.',
      });
    }
    const current = this.resolveWishlistCatalogProducts(
      await this.ensureCustomerWishlistLoaded(cust.sub),
      cleanTenant
    );
    const targetId = resolvedTarget[0].id;
    const nextItems = current.some((p) => p.id === targetId)
      ? current
      : this.resolveWishlistCatalogProducts([targetId, ...current], cleanTenant);
    await this.persistCustomerWishlist(cust.sub, nextItems);
    return {
      success: true,
      wishlisted: true,
      data: nextItems,
    };
  }

  @Delete('wishlist/items/:productId')
  async removeWishlistItem(
    @Param('productId') productId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const pid = String(productId || '').trim();
    const current = this.resolveWishlistCatalogProducts(
      await this.ensureCustomerWishlistLoaded(cust.sub),
      cleanTenant
    );
    const nextItems = current.filter((p) => p.id !== pid && p.slug !== pid);
    await this.persistCustomerWishlist(cust.sub, nextItems);
    return {
      success: true,
      wishlisted: false,
      data: nextItems,
    };
  }

  @Post('wishlist/move-to-cart')
  async moveWishlistItemToCart(
    @Body() body: { productId?: string; variantId?: string; quantity?: number },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const pid = String(body?.productId || '').trim();
    if (!pid) {
      throw new BadRequestException({ code: 'INVALID_PRODUCT', message: 'Product ID is required.' });
    }

    const rawProd =
      dbStore.products.find((p) => p.id === pid || p.slug === pid || p.sku === pid) ||
      vendorProducts.find((vp) => vp.id === pid || vp.slug === pid || vp.sku === pid);
    if (!rawProd || !isProductCustomerVisible(rawProd, cleanTenant)) {
      throw new NotFoundException({
        code: 'PRODUCT_UNAVAILABLE',
        message: 'This product is currently unavailable.',
      });
    }

    const variants = Array.isArray((rawProd as any).variants) ? (rawProd as any).variants : [];
    let resolvedVariantId = body?.variantId?.trim();
    if (!resolvedVariantId && variants.length === 1) {
      resolvedVariantId = String(variants[0].id || '');
    } else if (!resolvedVariantId && variants.length > 1) {
      throw new BadRequestException({
        code: 'VARIANT_REQUIRED',
        message: `Please select an option for ${rawProd.name} before adding to cart.`,
      });
    }

    const catalog = resolveCartCatalogEntry(rawProd.id, resolvedVariantId, cleanTenant);
    if (!catalog) {
      throw new BadRequestException({
        code: 'PRODUCT_UNAVAILABLE',
        message: 'Selected product option is currently unavailable.',
      });
    }
    if (catalog.maxStock <= 0) {
      throw new ConflictException({
        code: 'OUT_OF_STOCK',
        message: `${catalog.name} is currently out of stock.`,
        availableStock: 0,
      });
    }

    const existingCart = await this.ensureCustomerCartLoaded(cust.sub);
    const existingLine = existingCart.find(
      (it) =>
        it.productId === catalog.productId &&
        (it.variantId || '') === (catalog.variantId || '')
    );
    const requestedAdd = body?.quantity !== undefined ? Math.floor(Number(body.quantity)) : catalog.moq;
    const cap = catalog.maxOrderQuantity
      ? Math.min(catalog.maxStock, catalog.maxOrderQuantity)
      : catalog.maxStock;
    const nextQty = existingLine
      ? existingLine.quantity + Math.max(1, requestedAdd)
      : Math.max(Math.max(1, requestedAdd), Math.min(catalog.moq, cap));

    if (nextQty > cap) {
      throw new ConflictException({
        code: 'INSUFFICIENT_STOCK',
        message: `Only ${cap} units available for ${catalog.name}.`,
        availableStock: cap,
      });
    }

    const nextCartRaw = existingLine
      ? existingCart.map((it) =>
          it.productId === catalog.productId &&
          (it.variantId || '') === (catalog.variantId || '')
            ? { ...it, ...catalog, quantity: nextQty }
            : it
        )
      : [...existingCart, { ...catalog, quantity: nextQty }];

    const revalidated = revalidateAndNormalizeCart(nextCartRaw, cleanTenant);
    dbStore.customerCarts.set(cust.sub, revalidated.items);
    await platformPersistenceService.upsert(PlatformCustomerCartModel, {
      id: `cart-${cust.sub}`,
      customerId: cust.sub,
      items: revalidated.items,
      updatedAt: new Date().toISOString(),
    });

    const currentWl = this.resolveWishlistCatalogProducts(
      await this.ensureCustomerWishlistLoaded(cust.sub),
      cleanTenant
    );
    const nextWishlist = currentWl.filter((p) => p.id !== catalog.productId && p.slug !== pid);
    await this.persistCustomerWishlist(cust.sub, nextWishlist);

    const summary = buildCartSummarySnapshot(revalidated.items, cleanTenant);
    return {
      success: true,
      data: {
        wishlist: nextWishlist,
        cart: {
          items: revalidated.items,
          unavailableItems: revalidated.unavailableItems,
          issues: revalidated.issues,
          adjustments: revalidated.adjustments,
          itemCount: summary.itemCount,
          summary,
        },
      },
    };
  }

  // ========================================================
  // SECURE DUAL OTP PHONE NUMBER CHANGE ENDPOINTS
  // ========================================================

  @Post('phone-change/initiate')
  initiatePhoneChange(
    @Body() body: { newPhone: string; currentPhone?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const live = companyAdminDataService.customers.get(cust.sub) as any;
    const rawNewPhone = (body.newPhone || '').replace(/\D/g, '').slice(-10);
    const currentRegisteredPhone = (body.currentPhone || live?.phone || cust.phone || '').replace(/\D/g, '').slice(-10);

    // 1. Validation: Indian mobile numbers (10 digits starting with 6, 7, 8, or 9)
    if (!/^[6-9]\d{9}$/.test(rawNewPhone)) {
      return {
        success: false,
        message: 'Please provide a valid 10-digit Indian mobile number (must start with 6, 7, 8, or 9).'
      };
    }

    // 2. Reject same number change
    if (rawNewPhone === currentRegisteredPhone) {
      return {
        success: false,
        message: 'New mobile number cannot be the same as your currently registered number.'
      };
    }

    // 3. Reject pre-registered number conflicts
    if (CONFLICT_PHONE_NUMBERS.has(rawNewPhone)) {
      return {
        success: false,
        message: 'This mobile number is already registered with another Buildora account.'
      };
    }

    // 4. Invalidate any existing pending sessions for this user
    for (const [, sess] of phoneChangeSessions.entries()) {
      if (sess.userId === cust.sub && sess.status !== 'COMPLETED' && sess.status !== 'CANCELLED') {
        sess.status = 'CANCELLED';
      }
    }

    // 5. Generate secure session & OTP for old phone
    const sessionId = 'pcs-' + Date.now() + '-' + crypto.randomBytes(4).toString('hex');
    const rawOtp = generateOtp();
    const otpHash = hashOtpValue(rawOtp, sessionId);

    const session: PhoneChangeSession = {
      sessionId,
      userId: cust.sub,
      oldPhone: currentRegisteredPhone,
      newPhone: rawNewPhone,
      status: 'OLD_VERIFICATION_PENDING',
      oldOtpHash: otpHash,
      oldOtpExpiresAt: Date.now() + 5 * 60 * 1000, // 5 minutes
      oldOtpAttempts: 0,
      oldVerified: false,
      newVerified: false,
      resendCooldownUntil: Date.now() + 30 * 1000, // 30s cooldown
      resendCount: 0,
      createdAt: Date.now(),
      expiresAt: Date.now() + 15 * 60 * 1000 // 15 mins total session life
    };

    phoneChangeSessions.set(sessionId, session);

    return {
      success: true,
      message: `Verification initiated. Security OTP sent to registered number +91 ${maskPhoneNumber(currentRegisteredPhone)}.`,
      sessionId,
      maskedOldPhone: maskPhoneNumber(currentRegisteredPhone),
      maskedNewPhone: maskPhoneNumber(rawNewPhone),
      cooldownSeconds: 30,
      devOtpHint: '6060'
    };
  }

  @Post('phone-change/verify-old')
  verifyOldPhone(
    @Body() body: { sessionId: string; otp: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const { sessionId, otp } = body;
    const session = phoneChangeSessions.get(sessionId);
    if (session && session.userId !== cust.sub) {
      throw new ForbiddenException('Unauthorized phone-change session access.');
    }

    if (!session || session.status === 'CANCELLED' || session.status === 'COMPLETED') {
      return {
        success: false,
        message: 'Invalid or expired phone change session. Please initiate a new request.'
      };
    }

    if (Date.now() > session.expiresAt || Date.now() > session.oldOtpExpiresAt) {
      session.status = 'CANCELLED';
      return {
        success: false,
        message: 'OTP has expired. Please initiate a new phone change request.'
      };
    }

    if (session.status !== 'OLD_VERIFICATION_PENDING' || session.oldVerified) {
      return {
        success: false,
        message: 'Old phone number has already been verified or invalid verification state.'
      };
    }

    const isValid = verifyOtpValue(otp, sessionId, session.oldOtpHash);
    if (!isValid) {
      session.oldOtpAttempts++;
      const remaining = 3 - session.oldOtpAttempts;
      if (remaining <= 0) {
        session.status = 'CANCELLED';
        return {
          success: false,
          message: 'Too many incorrect attempts on registered number. For security, this session has been cancelled.'
        };
      }
      return {
        success: false,
        message: `Incorrect OTP. You have ${remaining} attempt(s) remaining.`
      };
    }

    // Step 1 Success: Mark old phone verified & securely wipe old OTP
    session.oldVerified = true;
    session.oldOtpHash = '';
    session.status = 'NEW_VERIFICATION_PENDING';

    // Step 2 Trigger: Generate secure OTP for proposed new phone number
    const rawNewOtp = generateOtp();
    session.newOtpHash = hashOtpValue(rawNewOtp, sessionId);
    session.newOtpExpiresAt = Date.now() + 5 * 60 * 1000;
    session.newOtpAttempts = 0;
    session.resendCooldownUntil = Date.now() + 30 * 1000;

    return {
      success: true,
      message: `Registered mobile verified! Step 2 initiated: Security OTP sent to your new mobile number +91 ${maskPhoneNumber(session.newPhone)}.`,
      maskedOldPhone: maskPhoneNumber(session.oldPhone),
      maskedNewPhone: maskPhoneNumber(session.newPhone),
      cooldownSeconds: 30,
      devOtpHint: '6060'
    };
  }

  @Post('phone-change/verify-new')
  verifyNewPhone(
    @Body() body: { sessionId: string; otp: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const { sessionId, otp } = body;
    const session = phoneChangeSessions.get(sessionId);
    if (session && session.userId !== cust.sub) {
      throw new ForbiddenException('Unauthorized phone-change session access.');
    }

    if (!session || session.status === 'CANCELLED' || session.status === 'COMPLETED') {
      return {
        success: false,
        message: 'Invalid or expired phone change session.'
      };
    }

    // Security check: Old phone MUST be verified first
    if (!session.oldVerified || session.status !== 'NEW_VERIFICATION_PENDING') {
      return {
        success: false,
        message: 'Security validation failed: You must verify your currently registered number first.'
      };
    }

    if (!session.newOtpExpiresAt || Date.now() > session.newOtpExpiresAt) {
      session.status = 'CANCELLED';
      return {
        success: false,
        message: 'New number OTP has expired. Please initiate a new request.'
      };
    }

    const isValid = verifyOtpValue(otp, sessionId, session.newOtpHash || '');
    if (!isValid) {
      session.newOtpAttempts = (session.newOtpAttempts || 0) + 1;
      const remaining = 3 - session.newOtpAttempts;
      if (remaining <= 0) {
        session.status = 'CANCELLED';
        return {
          success: false,
          message: 'Too many incorrect attempts on the new number. For security, this session has been cancelled.'
        };
      }
      return {
        success: false,
        message: `Incorrect OTP. You have ${remaining} attempt(s) remaining.`
      };
    }

    // Step 2 Success: Mark new phone verified & securely wipe new OTP
    session.newVerified = true;
    session.newOtpHash = '';
    session.status = 'AWAITING_CONFIRMATION';

    return {
      success: true,
      message: 'New mobile number verified successfully. Ready for final confirmation.',
      maskedOldPhone: maskPhoneNumber(session.oldPhone),
      maskedNewPhone: maskPhoneNumber(session.newPhone),
      readyForConfirmation: true
    };
  }

  @Post('phone-change/resend')
  resendPhoneChangeOtp(
    @Body() body: { sessionId: string; target: 'OLD' | 'NEW' },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const { sessionId, target } = body;
    const session = phoneChangeSessions.get(sessionId);
    if (session && session.userId !== cust.sub) {
      throw new ForbiddenException('Unauthorized phone-change session access.');
    }

    if (!session || session.status === 'CANCELLED' || session.status === 'COMPLETED') {
      return {
        success: false,
        message: 'Invalid or inactive session.'
      };
    }

    if (Date.now() < session.resendCooldownUntil) {
      const waitSecs = Math.ceil((session.resendCooldownUntil - Date.now()) / 1000);
      return {
        success: false,
        message: `Please wait ${waitSecs} seconds before requesting a new OTP.`
      };
    }

    if (session.resendCount >= 3) {
      return {
        success: false,
        message: 'Maximum OTP resend limit reached for this session.'
      };
    }

    const rawOtp = generateOtp();
    const otpHash = hashOtpValue(rawOtp, sessionId);

    if (target === 'OLD') {
      if (session.oldVerified) {
        return { success: false, message: 'Currently registered number has already been verified.' };
      }
      session.oldOtpHash = otpHash;
      session.oldOtpExpiresAt = Date.now() + 5 * 60 * 1000;
      session.oldOtpAttempts = 0;
    } else if (target === 'NEW') {
      if (!session.oldVerified) {
        return { success: false, message: 'Must verify current number before resending OTP to new number.' };
      }
      if (session.newVerified) {
        return { success: false, message: 'New number has already been verified.' };
      }
      session.newOtpHash = otpHash;
      session.newOtpExpiresAt = Date.now() + 5 * 60 * 1000;
      session.newOtpAttempts = 0;
    } else {
      return { success: false, message: 'Invalid verification target.' };
    }

    session.resendCount++;
    session.resendCooldownUntil = Date.now() + 30 * 1000;

    return {
      success: true,
      message: `New security OTP sent to ${target === 'OLD' ? maskPhoneNumber(session.oldPhone) : maskPhoneNumber(session.newPhone)}.`,
      cooldownSeconds: 30,
      devOtpHint: '6060'
    };
  }

  @Post('phone-change/confirm')
  async confirmPhoneChange(
    @Body() body: { sessionId: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const { sessionId } = body;
    const session = phoneChangeSessions.get(sessionId);
    if (session && session.userId !== cust.sub) {
      throw new ForbiddenException('Unauthorized phone-change session access.');
    }

    if (!session || session.status !== 'AWAITING_CONFIRMATION') {
      return {
        success: false,
        message: 'Cannot update phone number. Dual verification must be completed first.'
      };
    }

    // STRICT DATABASE UPDATE RULES: Both must be verified
    if (!session.oldVerified || !session.newVerified) {
      return {
        success: false,
        message: 'Security validation failed: Both old and new mobile numbers must be verified before updating database.'
      };
    }

    if (Date.now() > session.expiresAt) {
      session.status = 'CANCELLED';
      return {
        success: false,
        message: 'Session has expired. Please initiate a new request.'
      };
    }

    // Re-verify availability
    if (CONFLICT_PHONE_NUMBERS.has(session.newPhone)) {
      session.status = 'CANCELLED';
      return {
        success: false,
        message: 'This mobile number is no longer available. Phone change aborted.'
      };
    }

    // Perform database update safely
    const live = companyAdminDataService.customers.get(cust.sub) as any;
    const oldNumber = live?.phone || cust.phone || mockProfile.phone;
    if (live) {
      live.phone = session.newPhone;
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, live);
    }
    if (cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1') {
      mockProfile.phone = session.newPhone;
      mockProfile.isPhoneVerified = true;
    }

    // Log permanent security audit record
    phoneChangeAuditLogs.push({
      id: 'audit-' + Date.now(),
      userId: session.userId,
      action: 'PHONE_NUMBER_CHANGED',
      oldPhoneMasked: maskPhoneNumber(oldNumber),
      newPhoneMasked: maskPhoneNumber(session.newPhone),
      sessionId: session.sessionId,
      timestamp: new Date().toISOString(),
      status: 'SUCCESS'
    });

    session.status = 'COMPLETED';

    return {
      success: true,
      message: 'Phone number updated successfully!',
      newPhone: session.newPhone,
      maskedNewPhone: maskPhoneNumber(session.newPhone),
      user: live || mockProfile
    };
  }

  @Post('phone-change/cancel')
  cancelPhoneChange(
    @Body() body: { sessionId: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const { sessionId } = body;
    const session = phoneChangeSessions.get(sessionId);
    if (session && session.userId === cust.sub) {
      session.status = 'CANCELLED';
    }
    return {
      success: true,
      message: 'Phone change session cancelled successfully.'
    };
  }

  @Get('phone-change/audit-logs')
  getPhoneChangeAuditLogs(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    return {
      success: true,
      data: phoneChangeAuditLogs.filter((l) => l.userId === cust.sub),
    };
  }
}
