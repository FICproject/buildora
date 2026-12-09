import {
  Controller,
  Get,
  Post,
  Put,
  Patch,
  Delete,
  Header,
  Body,
  Param,
  Query,
  Headers,
  BadRequestException,
  ConflictException,
  NotFoundException,
  UnauthorizedException,
  ForbiddenException,
  ServiceUnavailableException,
  HttpException,
  HttpStatus,
  UseInterceptors,
  UploadedFile,
  Res,
  Req,
  OnModuleInit
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Request, Response } from 'express';
import {
  VendorProfile,
  VendorProduct,
  VendorOrder,
  VendorSettlement,
  VendorNotification,
  VendorDashboardMetrics,
  BulkPriceTier,
  Product,
  VendorAccountStatus,
  VendorWarehouse,
  VendorKycDocument,
  VendorAuditLog,
  VendorRegistrationWizardData,
  VendorRole,
  VendorEmployee,
  VendorStockMovement,
  VendorReturnItem,
  VendorReturnRequest,
  VendorPromotion,
  VendorProductReview,
  VendorInvoice,
  VendorSupportTicket,
  ProductImageItem,
  ProductFaq
} from '@buildora/types';
import {
  MIN_PRODUCT_IMAGES,
  MAX_PRODUCT_IMAGES,
  MAX_PRODUCT_HIGHLIGHTS,
  MAX_HIGHLIGHT_LENGTH,
  MAX_PRODUCT_DESCRIPTION_CHARS,
  MAX_PRODUCT_FAQS,
  MAX_FAQ_QUESTION_LENGTH,
  MAX_FAQ_ANSWER_LENGTH,
  sanitizeRichTextHtml,
  stripHtmlToText,
  validateAndEnforceReturnPolicy,
  validateRewardPointsPerUnit,
} from '@buildora/validation';
import {
  SEED_PRODUCTS,
  MASTER_CATEGORIES,
  BENGALURU_WAREHOUSES,
  CATEGORY_ATTRIBUTE_TEMPLATES,
  getAttributeTemplatesForCategory,
  resolveCanonicalCategoryHierarchy,
} from '@buildora/constants';
import { normalizeProductPackaging } from '@buildora/utils';
import { dbStore } from '../../../database/store';
import { databaseService } from '../../../database/database.service';
import { vendorSecurityService } from '../services/vendor-security.service';
import { vendorNotificationService } from '../services/vendor-notification.service';
import { postalLookupService } from '../services/postal-lookup.service';
import { storageService } from '../services/storage.service';
import { vendorPersistenceService } from '../services/vendor-persistence.service';
import {
  PlatformProductModel,
  PlatformOrderModel,
  PlatformReturnModel,
  PlatformSettlementModel,
  PlatformStockMovementModel,
  PlatformWarehouseModel,
  PlatformSupportTicketModel,
  PlatformWalletTxnModel,
  PlatformPromotionModel,
  PlatformReviewModel,
  PlatformShipmentModel,
  VendorInvoiceModel,
  DispatchAssignmentModel,
  platformPersistenceService
} from '../../../database/platform-persistence.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import {
  companyAdminDataService,
  CompanyContentRecord,
} from '../../company-admin/services/company-admin-data.service';
import {
  companyAdminPersistenceService,
  CompanyContentModel,
} from '../../company-admin/services/company-admin-persistence.service';
import { orderSyncService } from '../../orders/services/order-sync.service';
import { rewardPointsService } from '../../rewards/reward-points.service';
import { gstInvoiceService } from '../../orders/services/gst-invoice.service';
import {
  fulfilmentLifecycleService,
  VEHICLE_CAPACITY_SPECS,
} from '../../orders/services/fulfilment-lifecycle.service';
import {
  AnalyticsGranularity,
  vendorAnalyticsService,
} from '../services/vendor-analytics.service';
import { taxonomyService } from '../../catalogue/services/taxonomy.service';
import { supportService } from '../../support/services/support.service';
import {
  validateName,
  validateBusinessName,
  validateLegalBusinessName,
  validateStoreName,
  validateBusinessType,
  validateBusinessRegistrationType,
  validateBusinessDescription,
  validateEmail,
  validateIndianMobile,
  validateIdentifier,
  validatePincode,
  validateCityOrState,
  validateGSTIN,
  validatePAN,
  validateBankName,
  validateBankAccount,
  validateBankAccountType,
  validateIFSC,
  validatePassword,
  validateConfirmPassword,
  validateAddress,
  validateYearOfEstablishment,
  validateWebsite,
  validateKycDocumentMetadata,
  validateAadhaar,
  validateUdyamNumber,
  validateApplicationReference,
  isTradeLicenseRequired,
  maskAadhaar,
  maskPan,
  maskBankAccount,
  validateVendorStep1,
  validateVendorRegistrationPayload,
  ALLOWED_GST_STATUSES,
  ALLOWED_MSME_STATUSES,
  ALLOWED_KYC_DOCUMENT_TYPES,
  MAX_LOGO_SIZE_BYTES,
  MAX_KYC_DOC_SIZE_BYTES,
  isApprovedVendorBannerCtaUrl,
} from '@buildora/validation';

// Initial Demo Vendor Profile
export const DEFAULT_VENDOR_ID = 'vnd-apex-01';
export const DEFAULT_TENANT_ID = 'tenant-buildora-blr';

export interface BackendVendorRecord extends VendorProfile {
  passwordHash: string;
  refreshToken?: string;
  failedLoginAttempts: number;
  lockedUntil: number;
}

// Pre-seeded hashed password for all demo accounts: "Vendor@123"
const SEED_PASSWORD_HASH = vendorSecurityService.hashPassword('Vendor@123');

// Multi-tenant Vendor In-Memory / Persisted Store
export const vendorRecords: Map<string, BackendVendorRecord> = new Map();

// Helper to determine route redirection based on vendor account status
export function getVendorRedirectUrl(status: VendorAccountStatus, applicationId?: string): string {
  switch (status) {
    case 'APPROVED':
    case 'ACTIVE':
      return '/dashboard';
    case 'DRAFT':
      return '/register';
    case 'SUBMITTED':
    case 'UNDER_REVIEW':
    case 'RESUBMISSION_REQUIRED':
    case 'REJECTED':
      return applicationId ? `/application-status/${applicationId}` : '/application-status';
    case 'SUSPENDED':
      return '/account-restricted';
    default:
      return applicationId ? `/application-status/${applicationId}` : '/application-status';
  }
}

// Initialize seed vendor accounts
function initSeedVendors() {
  // 1. APPROVED / ACTIVE Vendor: Supreme Materials BLR
  const apexVendor: BackendVendorRecord = {
    id: DEFAULT_VENDOR_ID,
    tenantId: DEFAULT_TENANT_ID,
    status: 'APPROVED',
    rating: 4.8,
    productCount: 12,
    orderCount: 48,
    createdAt: '2026-01-10T09:00:00.000Z',
    updatedAt: new Date().toISOString(),
    storeName: 'Supreme Materials BLR',
    name: 'Vikramaditya Rao',
    email: 'vendor@buildora.in',
    phone: '9845012345',
    passwordHash: SEED_PASSWORD_HASH,
    failedLoginAttempts: 0,
    lockedUntil: 0,
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 5,
    businessInfo: {
      businessName: 'Supreme Building Materials Private Limited',
      contactPerson: 'Vikramaditya Rao',
      phone: '9845012345',
      email: 'vendor@buildora.in',
      businessType: 'PRIVATE_LIMITED',
      description: 'Premier authorized distributor of tier-1 cement, plumbing fittings, and architectural hardware across Karnataka.',
      logo: 'https://images.unsplash.com/photo-1541888946425-d0fbb1861593?auto=format&fit=crop&w=300&q=80',
      gstin: '29AABCB9876F1Z2',
      pan: 'AABCB9876F',
      businessRegNumber: 'U45200KA2020PTC123456',
      address: {
        building: 'Shed 14, Peenya Industrial Area',
        street: '4th Phase, 2nd Cross Road',
        area: 'Peenya',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560058',
        country: 'India',
        lat: 13.0285,
        lng: 77.5195
      },
      bankDetails: {
        accountHolderName: 'Supreme Building Materials Private Limited',
        bankName: 'HDFC Bank',
        accountNumber: '50200049182341',
        ifsc: 'HDFC0000053',
        accountType: 'CURRENT',
        branch: 'Peenya Industrial Branch, Bengaluru',
        isVerified: true
      },
      categories: ['cement-concrete', 'tiling-tile-adhesives', 'cpvc-pipes-overhead-tanks', 'hinges-channels-handles'],
      storeName: 'Supreme Materials BLR',
      storeDescription: 'Direct plant certified building materials with guaranteed batch test certificates.',
      warehouseAddress: 'Plot 88, Peenya 2nd Stage, Bengaluru, Karnataka 560058',
      pickupPincode: '560058',
      assignedDarkStoreId: 'WH-BLR-04',
      dispatchCutoff: '18:00',
      preparationTimeMins: 30,
      documents: [
        { type: 'GST_CERTIFICATE', name: 'GST_Registration_Certificate.pdf', url: '/docs/gst.pdf', uploadedAt: '2026-01-10T10:00:00Z' },
        { type: 'PAN_CARD', name: 'Company_PAN_Card.pdf', url: '/docs/pan.pdf', uploadedAt: '2026-01-10T10:05:00Z' }
      ]
    },
    warehouses: [
      {
        id: 'wh-1',
        name: 'Peenya Central Dispatch Depot',
        address: 'Plot 88, Peenya 2nd Stage, Bengaluru, Karnataka',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560058',
        contactPerson: 'Ramesh Gowda',
        phone: '9845012348',
        isPrimary: true
      }
    ],
    kycDocuments: [
      {
        id: 'doc-1',
        type: 'GST_CERTIFICATE',
        title: 'GST REG-06 Certificate',
        fileName: 'GST_Certificate_Supreme.pdf',
        fileSize: 1024500,
        mimeType: 'application/pdf',
        fileUrl: '/secure/docs/gst-supreme.pdf',
        uploadedAt: '2026-01-10T10:00:00Z',
        verificationStatus: 'VERIFIED'
      },
      {
        id: 'doc-2',
        type: 'PAN_CARD',
        title: 'Company PAN Card',
        fileName: 'Company_PAN_AABCB9876F.pdf',
        fileSize: 524000,
        mimeType: 'application/pdf',
        fileUrl: '/secure/docs/pan-supreme.pdf',
        uploadedAt: '2026-01-10T10:05:00Z',
        verificationStatus: 'VERIFIED'
      }
    ],
    auditLogs: [
      {
        id: 'audit-1',
        action: 'VENDOR_APPROVED',
        performedBy: 'Compliance Admin (Priya Sundaram)',
        performedAt: '2026-01-12T11:00:00Z',
        details: 'KYC verified and compliance check completed. Activated for Peenya Dark Store fulfillment.',
        oldStatus: 'UNDER_REVIEW',
        newStatus: 'APPROVED'
      }
    ]
  };

  // 2. SUBMITTED / UNDER_REVIEW Vendor
  const reviewVendor: BackendVendorRecord = {
    id: 'vnd-review-02',
    tenantId: DEFAULT_TENANT_ID,
    status: 'UNDER_REVIEW',
    rating: 0,
    productCount: 0,
    orderCount: 0,
    createdAt: new Date(Date.now() - 18 * 3600 * 1000).toISOString(),
    updatedAt: new Date().toISOString(),
    storeName: 'Bangalore Steel & Hardware Mart',
    name: 'Karthik Somayaji',
    email: 'underreview@buildora.in',
    phone: '9845000003',
    passwordHash: SEED_PASSWORD_HASH,
    failedLoginAttempts: 0,
    lockedUntil: 0,
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 5,
    businessInfo: {
      businessName: 'Somayaji Steels & Building Supplies LLP',
      contactPerson: 'Karthik Somayaji',
      phone: '9845000003',
      email: 'underreview@buildora.in',
      businessType: 'LLP',
      description: 'Stockist and distributor of TMT reinforcement steel bars, structural channels, and binding wire.',
      address: {
        building: 'No. 44, New Timber Yard Layout',
        street: 'Mysore Road',
        area: 'Avalahalli',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560026'
      },
      bankDetails: {
        accountHolderName: 'Somayaji Steels LLP',
        bankName: 'ICICI Bank',
        accountNumber: '000205001294',
        ifsc: 'ICIC0000002',
        branch: 'M.G. Road, Bengaluru',
        isVerified: false
      },
      categories: ['civil-structural-steel', 'general-hardware-tools'],
      storeName: 'Bangalore Steel & Hardware Mart'
    },
    kycDocuments: [
      {
        id: 'doc-3',
        type: 'GST_CERTIFICATE',
        title: 'GST Certificate',
        fileName: 'Somayaji_GST.pdf',
        fileSize: 840000,
        mimeType: 'application/pdf',
        fileUrl: '/secure/docs/gst-somayaji.pdf',
        uploadedAt: new Date(Date.now() - 18 * 3600 * 1000).toISOString(),
        verificationStatus: 'PENDING'
      }
    ],
    auditLogs: [
      {
        id: 'audit-rev-1',
        action: 'APPLICATION_SUBMITTED',
        performedBy: 'Karthik Somayaji (Owner)',
        performedAt: new Date(Date.now() - 18 * 3600 * 1000).toISOString(),
        details: 'Initial registration application submitted for compliance review.',
        oldStatus: 'DRAFT',
        newStatus: 'SUBMITTED'
      },
      {
        id: 'audit-rev-2',
        action: 'STATUS_CHANGED',
        performedBy: 'Admin Verification System',
        performedAt: new Date(Date.now() - 12 * 3600 * 1000).toISOString(),
        details: 'Assigned to compliance verification queue.',
        oldStatus: 'SUBMITTED',
        newStatus: 'UNDER_REVIEW'
      }
    ]
  };

  // 3. DRAFT Vendor (Resume Registration)
  const draftVendor: BackendVendorRecord = {
    id: 'vnd-draft-03',
    tenantId: DEFAULT_TENANT_ID,
    status: 'DRAFT',
    rating: 0,
    productCount: 0,
    orderCount: 0,
    createdAt: new Date(Date.now() - 2 * 3600 * 1000).toISOString(),
    updatedAt: new Date().toISOString(),
    storeName: 'Karnataka Electrical Wholesale',
    name: 'Suresh Hegde',
    email: 'draft@buildora.in',
    phone: '9845000001',
    passwordHash: SEED_PASSWORD_HASH,
    failedLoginAttempts: 0,
    lockedUntil: 0,
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 3,
    businessInfo: {
      businessName: 'Karnataka Electrical Supplies & Fittings',
      contactPerson: 'Suresh Hegde',
      phone: '9845000001',
      email: 'draft@buildora.in',
      businessType: 'PROPRIETORSHIP',
      address: {
        building: 'Shop 12, BVK Iyengar Road',
        street: 'Chickpet',
        area: 'Chickpet',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560053'
      },
      bankDetails: {
        accountHolderName: '',
        bankName: '',
        accountNumber: '',
        ifsc: '',
        branch: '',
        isVerified: false
      },
      categories: ['electrical-lighting'],
      storeName: 'Karnataka Electrical Wholesale'
    }
  };

  // 4. REJECTED Vendor (Needs Resubmission)
  const rejectedVendor: BackendVendorRecord = {
    id: 'vnd-reject-04',
    tenantId: DEFAULT_TENANT_ID,
    status: 'REJECTED',
    rejectionReason: 'The uploaded GST Registration Certificate is blurred and illegible. Please upload a clear original color PDF scan of Form GST REG-06 showing principal place of business.',
    rating: 0,
    productCount: 0,
    orderCount: 0,
    createdAt: new Date(Date.now() - 48 * 3600 * 1000).toISOString(),
    updatedAt: new Date().toISOString(),
    storeName: 'Namma Pipes & Sanitary Depot',
    name: 'Manoj Kumar',
    email: 'rejected@buildora.in',
    phone: '9845000004',
    passwordHash: SEED_PASSWORD_HASH,
    failedLoginAttempts: 0,
    lockedUntil: 0,
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 4,
    businessInfo: {
      businessName: 'Namma Sanitary Ware & PVC Solutions',
      contactPerson: 'Manoj Kumar',
      phone: '9845000004',
      email: 'rejected@buildora.in',
      businessType: 'PARTNERSHIP',
      address: {
        building: 'Plot 10, Ring Road',
        street: 'Kengeri Satellite Town',
        area: 'Kengeri',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560060'
      },
      bankDetails: {
        accountHolderName: 'Namma Sanitary Ware',
        bankName: 'State Bank of India',
        accountNumber: '31092841920',
        ifsc: 'SBIN0001824',
        branch: 'Kengeri Branch',
        isVerified: false
      },
      categories: ['plumbing-sanitary-bath'],
      storeName: 'Namma Pipes & Sanitary Depot'
    },
    kycDocuments: [
      {
        id: 'doc-rej-1',
        type: 'GST_CERTIFICATE',
        title: 'GST Certificate (Rejected)',
        fileName: 'GST_scan_sample.jpg',
        fileSize: 180000,
        mimeType: 'image/jpeg',
        fileUrl: '/secure/docs/gst-scan-blurred.jpg',
        uploadedAt: new Date(Date.now() - 48 * 3600 * 1000).toISOString(),
        verificationStatus: 'REJECTED',
        rejectionReason: 'Document scan illegible / low resolution. Upload original PDF.'
      }
    ],
    auditLogs: [
      {
        id: 'audit-rej-1',
        action: 'APPLICATION_REJECTED',
        performedBy: 'Compliance Officer (Anand Kumar)',
        performedAt: new Date(Date.now() - 24 * 3600 * 1000).toISOString(),
        details: 'The uploaded GST Registration Certificate is blurred and illegible. Please upload a clear original color PDF scan of Form GST REG-06 showing principal place of business.',
        oldStatus: 'UNDER_REVIEW',
        newStatus: 'REJECTED'
      }
    ]
  };

  // 5. SUSPENDED Vendor
  const suspendedVendor: BackendVendorRecord = {
    id: 'vnd-suspend-05',
    tenantId: DEFAULT_TENANT_ID,
    status: 'SUSPENDED',
    rejectionReason: 'Account suspended due to material quality dispute: batch test certificates were not provided for delivery dispatched to Whitefield dark store.',
    rating: 3.2,
    productCount: 4,
    orderCount: 19,
    createdAt: new Date(Date.now() - 90 * 24 * 3600 * 1000).toISOString(),
    updatedAt: new Date().toISOString(),
    storeName: 'Metro Aggregates & Ready-Mix',
    name: 'Dilip Rathi',
    email: 'suspended@buildora.in',
    phone: '9845000005',
    passwordHash: SEED_PASSWORD_HASH,
    failedLoginAttempts: 0,
    lockedUntil: 0,
    isEmailVerified: true,
    isPhoneVerified: true,
    registrationStep: 5,
    businessInfo: {
      businessName: 'Metro Concrete Aggregates Pvt Ltd',
      contactPerson: 'Dilip Rathi',
      phone: '9845000005',
      email: 'suspended@buildora.in',
      businessType: 'PRIVATE_LIMITED',
      address: {
        building: 'Quarry Site 4',
        street: 'Bannerghatta Main Road',
        area: 'Jigani Industrial Area',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560105'
      },
      bankDetails: {
        accountHolderName: 'Metro Concrete Aggregates Pvt Ltd',
        bankName: 'Canara Bank',
        accountNumber: '0412101089241',
        ifsc: 'CNRB0000412',
        branch: 'Jigani Branch',
        isVerified: true
      },
      categories: ['cement-concrete'],
      storeName: 'Metro Aggregates & Ready-Mix'
    },
    auditLogs: [
      {
        id: 'audit-susp-1',
        action: 'ACCOUNT_SUSPENDED',
        performedBy: 'Quality Assurance Lead (Dr. S. Nair)',
        performedAt: new Date(Date.now() - 5 * 24 * 3600 * 1000).toISOString(),
        details: 'Account suspended due to material quality dispute: batch test certificates were not provided for delivery dispatched to Whitefield dark store.',
        oldStatus: 'ACTIVE',
        newStatus: 'SUSPENDED'
      }
    ]
  };

  vendorRecords.set(apexVendor.id, apexVendor);
  vendorRecords.set(reviewVendor.id, reviewVendor);
  vendorRecords.set(draftVendor.id, draftVendor);
  vendorRecords.set(rejectedVendor.id, rejectedVendor);
  vendorRecords.set(suspendedVendor.id, suspendedVendor);
}

// Initialize seed vendors
initSeedVendors();

// Export current primary vendor for backwards compatibility
let currentVendor: VendorProfile = vendorRecords.get(DEFAULT_VENDOR_ID)!;

// Helper to look up a vendor by email or 10-digit phone number
export function findVendorByIdentifier(identifier: string): BackendVendorRecord | undefined {
  if (!identifier) return undefined;
  const clean = identifier.trim().toLowerCase();
  const digitsOnly = clean.replace(/\D/g, '').slice(-10);

  for (const v of vendorRecords.values()) {
    if (v.email.toLowerCase() === clean) return v;
    if (v.businessInfo?.email?.toLowerCase() === clean) return v;
    if (v.phone.replace(/\D/g, '').slice(-10) === digitsOnly && digitsOnly.length === 10) return v;
    if (v.businessInfo?.phone?.replace(/\D/g, '').slice(-10) === digitsOnly && digitsOnly.length === 10) return v;
  }
  return undefined;
}

function findVendorKycDocumentById(vendor: any, docId: string): any | null {
  if (!vendor || !docId) return null;
  const candidateArrays = [
    vendor.kycDocuments,
    vendor.registrationData?.documents,
    vendor.businessInfo?.documents,
  ];
  for (const list of candidateArrays) {
    if (!Array.isArray(list)) continue;
    for (const d of list) {
      if (!d) continue;
      if (d.id === docId) return d;
      if (Array.isArray(d.previousVersions)) {
        const pv = d.previousVersions.find((x: any) => x && x.id === docId);
        if (pv) return pv;
      }
    }
  }
  return null;
}

function sendResolvedKycDocument(
  res: Response,
  resolved: { filePath: string; buffer?: Buffer; mimeType: string; fileSize: number; originalFileName: string },
  download: boolean
) {
  const safeName = resolved.originalFileName.replace(/["\\\r\n]/g, '_');
  const encodedName = encodeURIComponent(safeName);
  res.setHeader('Content-Type', resolved.mimeType);
  res.setHeader(
    'Content-Disposition',
    `${download ? 'attachment' : 'inline'}; filename="${safeName}"; filename*=UTF-8''${encodedName}`
  );
  res.setHeader('Content-Length', String(resolved.fileSize));
  res.setHeader('Cache-Control', 'no-store, private');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Access-Control-Expose-Headers', 'Content-Disposition, Content-Type');
  if (resolved.buffer) {
    return res.send(resolved.buffer);
  }
  return res.sendFile(resolved.filePath);
}

// Helper to resolve vendor from Authorization Header (verifies signed JWT first)
export function getVendorFromAuthHeader(authHeader?: string): BackendVendorRecord {
  const authenticated = getAuthenticatedVendor(authHeader);
  if (authenticated) {
    return authenticated;
  }
  return vendorRecords.get(DEFAULT_VENDOR_ID)!;
}

// Helper to strictly resolve authenticated vendor without falling back to default
export function getAuthenticatedVendor(authHeader?: string): BackendVendorRecord | null {
  if (!authHeader) return null;
  const token = authHeader.replace(/^Bearer\s+/i, '').trim();
  if (!token) return null;
  const verified = vendorSecurityService.verifyToken(token);
  if (verified?.vendorId && vendorRecords.has(verified.vendorId)) {
    return vendorRecords.get(verified.vendorId)!;
  }
  if (token.split('.').length === 3) {
    return null;
  }
  for (const v of vendorRecords.values()) {
    if (token.includes(v.id) || token.includes(v.email)) {
      return v;
    }
  }
  return null;
}

// Async strict resolver: checks in-memory map and hydrates from MongoDB on demand if needed
export async function resolveStrictAuthenticatedVendor(authHeader?: string): Promise<BackendVendorRecord> {
  if (!authHeader) {
    throw new UnauthorizedException('Authentication token is required.');
  }
  const token = authHeader.replace(/^Bearer\s+/i, '').trim();
  if (!token) {
    throw new UnauthorizedException('Invalid authorization token.');
  }
  const verified = vendorSecurityService.verifyToken(token);
  if (verified?.vendorId) {
    const cached = vendorRecords.get(verified.vendorId);
    if (cached) return cached;
    const fromDb = await vendorPersistenceService.loadVendorById(verified.vendorId, vendorRecords);
    if (fromDb) return fromDb as BackendVendorRecord;
    throw new UnauthorizedException('Authenticated vendor account not found. Please sign in again.');
  }
  const fallbackMatch = getAuthenticatedVendor(authHeader);
  if (fallbackMatch) return fallbackMatch;
  throw new UnauthorizedException('Session expired or invalid token. Please sign in again.');
}

function assertOperationalVendor(vendor: BackendVendorRecord): void {
  const effectiveStatus = String(
    vendor.status || (vendor as any).approvalStatus || ''
  )
    .trim()
    .toUpperCase();
  if (effectiveStatus === 'APPROVED' || effectiveStatus === 'ACTIVE') {
    return;
  }
  if (effectiveStatus === 'SUSPENDED' || effectiveStatus === 'DISABLED' || effectiveStatus === 'DEACTIVATED') {
    throw new ForbiddenException({
      code: 'ACCOUNT_SUSPENDED',
      message: 'This vendor account is suspended or deactivated. Access to business dashboard data is restricted.',
      status: effectiveStatus,
    });
  }
  throw new ForbiddenException({
    code: 'VENDOR_NOT_APPROVED',
    message: 'Your vendor KYC verification must be approved by BUILDORA Compliance before accessing dashboard business data.',
    status: effectiveStatus || 'DRAFT',
  });
}

function assertProfileEditableVendor(vendor: BackendVendorRecord): void {
  const effectiveStatus = String(
    vendor.status || (vendor as any).approvalStatus || ''
  )
    .trim()
    .toUpperCase();
  if (
    effectiveStatus === 'SUSPENDED' ||
    effectiveStatus === 'DISABLED' ||
    effectiveStatus === 'DEACTIVATED'
  ) {
    throw new ForbiddenException({
      code: 'ACCOUNT_SUSPENDED',
      message:
        'This vendor account is suspended or deactivated. Profile and security settings cannot be modified.',
      status: effectiveStatus,
    });
  }
}

function linkIdentificationNumbersToDocuments(
  docs: any[],
  ids: {
    aadhaarPlain?: string;
    panPlain?: string;
    gstStatus?: string;
    gstin?: string;
    gstApplicationNumber?: string;
    msmeStatus?: string;
    udyamNumber?: string;
    msmeApplicationNumber?: string;
    bankAccountPlain?: string;
  }
): VendorKycDocument[] {
  return (Array.isArray(docs) ? docs : []).map((doc: any) => {
    const type = String(doc?.type || '').toUpperCase();
    let identificationNumber = doc?.identificationNumber;
    let identificationNumberMasked = doc?.identificationNumberMasked;

    if ((type === 'AADHAAR_CARD' || type === 'AUTHORIZED_ID') && ids.aadhaarPlain) {
      identificationNumber = vendorSecurityService.encryptSensitive(ids.aadhaarPlain);
      identificationNumberMasked = maskAadhaar(ids.aadhaarPlain);
    } else if (type === 'PAN_CARD' && ids.panPlain) {
      identificationNumber = vendorSecurityService.encryptSensitive(ids.panPlain);
      identificationNumberMasked = maskPan(ids.panPlain);
    } else if (type === 'GST_CERTIFICATE' && ids.gstin) {
      identificationNumber = ids.gstin;
      identificationNumberMasked = ids.gstin;
    } else if (type === 'GST_ACKNOWLEDGEMENT' && ids.gstApplicationNumber) {
      identificationNumber = ids.gstApplicationNumber;
      identificationNumberMasked = ids.gstApplicationNumber;
    } else if ((type === 'UDYAM_CERTIFICATE' || type === 'MSME_CERTIFICATE') && ids.udyamNumber) {
      identificationNumber = ids.udyamNumber;
      identificationNumberMasked = ids.udyamNumber;
    } else if (type === 'MSME_ACKNOWLEDGEMENT' && ids.msmeApplicationNumber) {
      identificationNumber = ids.msmeApplicationNumber;
      identificationNumberMasked = ids.msmeApplicationNumber;
    } else if (type === 'CANCELLED_CHEQUE' && ids.bankAccountPlain) {
      identificationNumber = vendorSecurityService.encryptSensitive(ids.bankAccountPlain);
      identificationNumberMasked = maskBankAccount(ids.bankAccountPlain);
    }

    const prevCount = Array.isArray(doc?.previousVersions) ? doc.previousVersions.length : 0;
    const sanitized = { ...doc };
    // Avoid storing public URLs for sensitive documents when storageKey is present
    if (sanitized.storageKey) {
      delete sanitized.fileUrl;
    }

    return {
      ...sanitized,
      version: doc?.version || prevCount + 1,
      ...(identificationNumber ? { identificationNumber } : {}),
      ...(identificationNumberMasked ? { identificationNumberMasked } : {}),
      verificationStatus: doc?.verificationStatus || 'PENDING',
    };
  });
}

function sanitizeDocumentForClient(doc: any): VendorKycDocument {
  const clean = { ...doc };
  delete clean.identificationNumber;
  delete clean.fileUrl;
  if (Array.isArray(clean.previousVersions)) {
    clean.previousVersions = clean.previousVersions.map((pv: any) => {
      const cleanPv = { ...pv };
      delete cleanPv.identificationNumber;
      delete cleanPv.fileUrl;
      return cleanPv;
    });
  }
  return clean;
}

// Normalizes and merges registrationData + businessInfo + top-level fields without leaking secrets
export function serializeVendorProfile(vendor: BackendVendorRecord): VendorProfile {
  const reg = (vendor.registrationData || {}) as Partial<VendorRegistrationWizardData>;
  const biz = (vendor.businessInfo || {}) as any;
  const bizAddr = biz.address || {};
  const regBank = reg.bankDetails || ({} as any);
  const bizBank = biz.bankDetails || {};
  const isDraftOrEditable = vendor.status === 'DRAFT' || vendor.status === 'RESUBMISSION_REQUIRED';

  const rawAadhaar = vendorSecurityService.decryptSensitive(
    (vendor as any).aadhaarNumber || biz.aadhaarNumber || reg.aadhaarNumber || ''
  );
  const rawPan = vendorSecurityService.decryptSensitive(biz.pan || reg.pan || '');
  const rawBankAcc = vendorSecurityService.decryptSensitive(
    bizBank.accountNumber || regBank.accountNumber || ''
  );

  const aadhaarMasked = (vendor as any).aadhaarMasked || biz.aadhaarMasked || maskAadhaar(rawAadhaar);
  const panMasked = (vendor as any).panMasked || biz.panMasked || maskPan(rawPan);
  const accountNumberMasked = bizBank.accountNumberMasked || maskBankAccount(rawBankAcc);

  const rawGstin = String(biz.gstin || reg.gstin || '').trim().toUpperCase();
  const gstStatus =
    ((vendor as any).gstStatus || biz.gstStatus || reg.gstStatus || (rawGstin ? 'REGISTERED' : 'NOT_REGISTERED')) as any;
  const gstApplicationNumber =
    (vendor as any).gstApplicationNumber || biz.gstApplicationNumber || reg.gstApplicationNumber || '';
  const resolvedGstin = gstStatus === 'REGISTERED' ? rawGstin : '';

  const rawUdyam = String(
    (vendor as any).udyamNumber || biz.udyamNumber || reg.udyamNumber || ''
  )
    .trim()
    .toUpperCase();
  const msmeStatus =
    ((vendor as any).msmeStatus || biz.msmeStatus || reg.msmeStatus || (rawUdyam ? 'REGISTERED' : 'NOT_REGISTERED')) as any;
  const msmeApplicationNumber =
    (vendor as any).msmeApplicationNumber || biz.msmeApplicationNumber || reg.msmeApplicationNumber || '';
  const resolvedUdyam = msmeStatus === 'REGISTERED' ? rawUdyam : '';

  const resolvedArea = String(bizAddr.area || reg.area || '').trim();
  const rawStreet = String(bizAddr.street || '').trim();
  const resolvedAddress = {
    building: bizAddr.building || reg.completeAddress || '',
    street: rawStreet && rawStreet.toLowerCase() !== resolvedArea.toLowerCase() ? rawStreet : '',
    area: resolvedArea,
    district: (bizAddr as any).district || reg.district || '',
    city: bizAddr.city || reg.city || '',
    state: bizAddr.state || reg.state || '',
    pincode: bizAddr.pincode || reg.pincode || '',
    country: bizAddr.country || reg.country || 'India',
    lat: bizAddr.lat,
    lng: bizAddr.lng
  };

  const resolvedDocs = (
    (vendor.kycDocuments && vendor.kycDocuments.length > 0
      ? vendor.kycDocuments
      : reg.documents && reg.documents.length > 0
        ? reg.documents
        : biz.documents) || []
  ).map((d: any) => sanitizeDocumentForClient(d));

  const bankProofDoc = resolvedDocs.find((d: any) => d.type === 'CANCELLED_CHEQUE');
  const resolvedBank = {
    accountHolderName: bizBank.accountHolderName || regBank.accountHolderName || '',
    bankName: bizBank.bankName || regBank.bankName || '',
    accountNumber: isDraftOrEditable ? rawBankAcc : accountNumberMasked,
    accountNumberMasked,
    ifsc: bizBank.ifsc || regBank.ifsc || '',
    accountType: bizBank.accountType || regBank.accountType || 'CURRENT',
    branch: bizBank.branch || (bizBank.bankName ? `${bizBank.bankName} Branch` : ''),
    isVerified: Boolean(bizBank.isVerified ?? regBank.isVerified ?? false),
    verificationStatus:
      bizBank.verificationStatus ||
      regBank.verificationStatus ||
      (bizBank.isVerified ? 'VERIFIED' : 'PENDING'),
    rejectionReason: bizBank.rejectionReason || regBank.rejectionReason,
    reviewedAt: bizBank.reviewedAt || regBank.reviewedAt,
    reviewedBy: bizBank.reviewedBy || regBank.reviewedBy,
    proofDocumentId: bankProofDoc?.id || bizBank.proofDocumentId || regBank.proofDocumentId,
    proofFileName: bankProofDoc?.fileName || bizBank.proofFileName || regBank.proofFileName
  };

  const resolvedLogo = vendor.logoUrl || biz.logo || reg.logoUrl || undefined;
  const resolvedLogoMeta = vendor.logoMetadata || biz.logoMetadata || reg.logoMetadata || undefined;
  const resolvedWarehouses =
    (vendor.warehouses && vendor.warehouses.length > 0
      ? vendor.warehouses
      : reg.warehouses) || [];

  let normalizedSummary: any = {};
  try {
    normalizedSummary = companyAdminDataService.normalizeVendor({
      ...vendor,
      kycDocuments: resolvedDocs,
    });
  } catch {
    normalizedSummary = {};
  }

  return {
    id: vendor.id,
    tenantId: vendor.tenantId,
    storeName: vendor.storeName || biz.storeName || reg.storeName || '',
    name: vendor.name || biz.contactPerson || reg.ownerName || '',
    email: vendor.email || biz.email || reg.email || '',
    phone: vendor.phone || biz.phone || reg.phone || '',
    status: vendor.status,
    applicationId: vendor.applicationId,
    submittedAt: vendor.submittedAt,
    latestKycSubmittedAt: (vendor as any).latestKycSubmittedAt,
    lastDocumentUploadedAt: (vendor as any).lastDocumentUploadedAt,
    logoUrl: resolvedLogo,
    logoMetadata: resolvedLogoMeta,
    aadhaarMasked: aadhaarMasked || undefined,
    panMasked: panMasked || undefined,
    gstStatus,
    gstApplicationNumber: gstStatus === 'APPLIED' ? gstApplicationNumber || undefined : undefined,
    msmeStatus,
    udyamNumber: resolvedUdyam || undefined,
    msmeApplicationNumber: msmeStatus === 'APPLIED' ? msmeApplicationNumber || undefined : undefined,
    rating: vendor.rating || 0,
    productCount: vendor.productCount || 0,
    orderCount: vendor.orderCount || 0,
    categories: vendor.categories || biz.categories || reg.productCategories || [],
    isEmailVerified: vendor.isEmailVerified,
    isPhoneVerified: vendor.isPhoneVerified,
    rejectionReason: vendor.rejectionReason,
    resubmissionReason: vendor.resubmissionReason,
    suspendedReason: vendor.suspendedReason,
    approvedBy: vendor.approvedBy,
    approvedAt: vendor.approvedAt,
    rejectedBy: vendor.rejectedBy,
    rejectedAt: vendor.rejectedAt,
    suspendedAt: vendor.suspendedAt,
    registrationStep: vendor.registrationStep || 1,
    createdAt: vendor.createdAt,
    updatedAt: vendor.updatedAt,
    businessInfo: {
      ...biz,
      businessName: biz.businessName || reg.legalBusinessName || vendor.storeName || '',
      storeName: biz.storeName || vendor.storeName || reg.storeName || '',
      contactPerson: biz.contactPerson || vendor.name || reg.ownerName || '',
      email: biz.email || vendor.email || reg.email || '',
      phone: biz.phone || vendor.phone || reg.phone || '',
      businessType: biz.businessType || reg.businessType || 'PROPRIETORSHIP',
      businessRegistrationType: biz.businessRegistrationType || reg.businessRegistrationType || '',
      yearOfEstablishment: biz.yearOfEstablishment || reg.yearOfEstablishment || '',
      website: biz.website || reg.website || '',
      description: biz.description || reg.description || '',
      logo: resolvedLogo,
      logoMetadata: resolvedLogoMeta,
      gstStatus,
      gstin: resolvedGstin,
      gstApplicationNumber: gstStatus === 'APPLIED' ? gstApplicationNumber : undefined,
      pan: panMasked,
      panMasked,
      aadhaarNumber: aadhaarMasked,
      aadhaarMasked,
      msmeStatus,
      udyamNumber: resolvedUdyam,
      msmeApplicationNumber: msmeStatus === 'APPLIED' ? msmeApplicationNumber : undefined,
      categories: biz.categories || vendor.categories || reg.productCategories || [],
      address: resolvedAddress,
      bankDetails: resolvedBank
    },
    registrationData: {
      ...reg,
      ownerName: reg.ownerName || vendor.name || biz.contactPerson || '',
      email: reg.email || vendor.email || biz.email || '',
      phone: reg.phone || vendor.phone || biz.phone || '',
      legalBusinessName: reg.legalBusinessName || biz.businessName || '',
      storeName: reg.storeName || vendor.storeName || biz.storeName || '',
      businessType: (reg.businessType || biz.businessType || 'OTHER') as any,
      businessRegistrationType: reg.businessRegistrationType || biz.businessRegistrationType || '',
      yearOfEstablishment: reg.yearOfEstablishment || biz.yearOfEstablishment || '',
      website: reg.website || biz.website || '',
      description: reg.description || biz.description || '',
      logoUrl: resolvedLogo,
      logoMetadata: resolvedLogoMeta,
      country: resolvedAddress.country,
      state: resolvedAddress.state,
      city: resolvedAddress.city,
      pincode: resolvedAddress.pincode,
      completeAddress: reg.completeAddress || resolvedAddress.building || resolvedAddress.street || '',
      gstStatus,
      gstin: resolvedGstin,
      gstApplicationNumber: gstStatus === 'APPLIED' ? gstApplicationNumber : undefined,
      pan: isDraftOrEditable ? rawPan : panMasked,
      aadhaarNumber: isDraftOrEditable ? rawAadhaar : aadhaarMasked,
      msmeStatus,
      udyamNumber: resolvedUdyam,
      msmeApplicationNumber: msmeStatus === 'APPLIED' ? msmeApplicationNumber : undefined,
      documents: resolvedDocs as any,
      warehouses: resolvedWarehouses,
      bankDetails: {
        ...resolvedBank,
        accountType: resolvedBank.accountType as any
      }
    },
    warehouses: resolvedWarehouses,
    kycDocuments: (normalizedSummary?.documents || resolvedDocs) as any,
    kycDocumentRequests: (
      normalizedSummary?.additionalDocumentRequests ||
      (vendor as any).kycDocumentRequests ||
      []
    ).filter(
      (r: any) =>
        !r?.isCancelled &&
        !['CANCELLED', 'WITHDRAWN'].includes(String(r?.status || '').toUpperCase())
    ),
    additionalDocumentRequests: (
      normalizedSummary?.additionalDocumentRequests ||
      (vendor as any).kycDocumentRequests ||
      []
    ).filter(
      (r: any) =>
        !r?.isCancelled &&
        !['CANCELLED', 'WITHDRAWN'].includes(String(r?.status || '').toUpperCase())
    ),
    kycSummary: normalizedSummary?.kycSummary || undefined,
    auditLogs: vendor.auditLogs || []
  };
}

// Seed Vendor Products derived from SEED_PRODUCTS
export let vendorProducts: VendorProduct[] = SEED_PRODUCTS.map((p, idx) => ({
  id: `vp-${p.id}`,
  vendorId: DEFAULT_VENDOR_ID,
  tenantId: DEFAULT_TENANT_ID,
  name: p.name,
  slug: p.slug,
  sku: p.sku,
  brand: p.brand,
  brandSlug: p.brandSlug,
  category: p.category,
  categorySlug: p.categorySlug,
  subcategory: p.subcategory,
  subcategorySlug: p.subcategorySlug,
  description: p.description,
  shortDescription: p.shortDescription,
  images: p.images,
  price: p.price,
  mrp: p.mrp,
  discount: p.discount,
  unit: p.unit,
  packSize: p.packSize,
  gstRate: p.gstRate,
  rating: p.rating,
  reviewCount: p.reviewCount,
  inStock: p.inStock,
  stockCount: p.stockCount || 150,
  lowStockThreshold: 20,
  isBulkEligible: Boolean(p.isBulkEligible && Array.isArray(p.bulkPricing) && p.bulkPricing.length > 0),
  bulkPricing: p.isBulkEligible === false ? [] : (Array.isArray(p.bulkPricing) ? p.bulkPricing : []),
  attributes: p.attributes,
  variants: p.variants,
  specifications: p.specifications || {},
  deliverySpeedAvailable: p.deliverySpeedAvailable,
  approvalStatus: idx >= 50 ? 'PENDING_APPROVAL' : 'APPROVED',
  isActive: true,
  createdAt: '2026-01-15T10:00:00.000Z',
  updatedAt: new Date().toISOString()
}));

// Seed Vendor Orders
export let vendorOrders: VendorOrder[] = [
  {
    id: 'vo-101',
    orderNumber: 'BLD-2026-8941',
    customerOrderId: 'ord-101',
    vendorId: DEFAULT_VENDOR_ID,
    tenantId: DEFAULT_TENANT_ID,
    createdAt: new Date(Date.now() - 35 * 60 * 1000).toISOString(),
    status: 'READY_FOR_DISPATCH',
    items: [
      {
        productId: 'prod-cem-1',
        sku: 'CEM-ULT-PPC-50KG',
        name: 'UltraTech Super Cement (PPC)',
        image: 'https://images.unsplash.com/photo-1590069261209-f8e9b8642343?auto=format&fit=crop&w=400&q=80',
        unitPrice: 395,
        quantity: 10,
        gstAmount: 864,
        totalAmount: 3950,
        commissionRate: 5,
        commissionAmount: 197.5,
        netPayout: 3752.5
      }
    ],
    subtotal: 3950,
    gstTotal: 864,
    commissionTotal: 197.5,
    netPayout: 3752.5,
    deliveryAddress: {
      id: 'addr-1',
      type: 'CONSTRUCTION_SITE',
      recipientName: 'Arjun Verma (Site Engineer)',
      mobile: '9876543210',
      building: 'Plot 42, Green Horizon Enclave',
      street: '14th Cross, 4th Main Road',
      area: 'Indiranagar',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560038',
      isDefault: true
    },
    deliveryOption: 'ASAP_60',
    estimatedDispatchTime: 'Ready in 10 mins',
    timeline: [
      { status: 'NEW', title: 'Order Placed by Customer', timestamp: new Date(Date.now() - 35 * 60 * 1000).toISOString() },
      { status: 'ACCEPTED', title: 'Accepted by Vendor Depot', timestamp: new Date(Date.now() - 30 * 60 * 1000).toISOString() },
      { status: 'PROCESSING', title: 'Loading & Pallet Packing', timestamp: new Date(Date.now() - 20 * 60 * 1000).toISOString() },
      { status: 'READY_FOR_DISPATCH', title: 'Material Ready at Peenya Depot Gate', timestamp: new Date(Date.now() - 5 * 60 * 1000).toISOString() }
    ]
  },
  {
    id: 'vo-102',
    orderNumber: 'BLD-2026-8920',
    customerOrderId: 'ord-102',
    vendorId: DEFAULT_VENDOR_ID,
    tenantId: DEFAULT_TENANT_ID,
    createdAt: new Date(Date.now() - 180 * 60 * 1000).toISOString(),
    status: 'DELIVERED',
    items: [
      {
        productId: 'prod-tile-1',
        sku: 'TIL-KAJ-GVT-600',
        name: 'Kajaria Double Charge Glazed Vitrified Tiles (2x2 ft)',
        image: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=400&q=80',
        unitPrice: 880,
        quantity: 5,
        gstAmount: 792,
        totalAmount: 4400,
        commissionRate: 6,
        commissionAmount: 264,
        netPayout: 4136
      }
    ],
    subtotal: 4400,
    gstTotal: 792,
    commissionTotal: 264,
    netPayout: 4136,
    deliveryAddress: {
      id: 'addr-2',
      type: 'HOME',
      recipientName: 'Suresh Kumar',
      mobile: '9845099887',
      building: 'Villa 18, Palm Meadows',
      street: 'Nallurahalli Road',
      area: 'Whitefield',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560066',
      isDefault: true
    },
    deliveryOption: 'SCHEDULED',
    estimatedDispatchTime: 'Delivered',
    timeline: [
      { status: 'NEW', title: 'Order Placed', timestamp: new Date(Date.now() - 180 * 60 * 1000).toISOString() },
      { status: 'ACCEPTED', title: 'Accepted by Depot', timestamp: new Date(Date.now() - 170 * 60 * 1000).toISOString() },
      { status: 'DISPATCHED', title: 'Dispatched via EV Mini-Truck', timestamp: new Date(Date.now() - 120 * 60 * 1000).toISOString() },
      { status: 'DELIVERED', title: 'Delivered at Site Gate', timestamp: new Date(Date.now() - 60 * 60 * 1000).toISOString() }
    ]
  }
];

// Seed Settlements
export let vendorSettlements: VendorSettlement[] = [
  {
    id: 'stl-2026-04',
    settlementNumber: 'SETTL-BLD-09241',
    vendorId: DEFAULT_VENDOR_ID,
    period: '11 Nov 2026 - 17 Nov 2026',
    orderCount: 22,
    grossRevenue: 98500,
    platformCommission: 4925,
    taxDeductions: 985,
    netPayable: 92590,
    status: 'PAID',
    paidAt: '2026-11-18T14:30:00Z',
    paymentReference: 'NEFT-HDFC-9128491024',
    createdAt: '2026-11-18T14:30:00Z'
  },
  {
    id: 'stl-2026-05',
    settlementNumber: 'SETTL-BLD-09242',
    vendorId: DEFAULT_VENDOR_ID,
    period: '18 Nov 2026 - 24 Nov 2026',
    orderCount: 14,
    grossRevenue: 54200,
    platformCommission: 2710,
    taxDeductions: 542,
    netPayable: 50948,
    status: 'PENDING',
    createdAt: '2026-11-23T10:00:00Z'
  }
];

// Seed Stock Movements
export let vendorStockMovements: VendorStockMovement[] = [
  {
    id: 'sm-1',
    productId: 'vp-prod-cem-1',
    productName: 'UltraTech Super Cement (PPC)',
    sku: 'CEM-ULT-PPC-50KG',
    warehouseId: 'wh-1',
    warehouseName: 'Peenya Central Dispatch Depot',
    type: 'INWARD',
    quantityDelta: 200,
    quantityBefore: 50,
    quantityAfter: 250,
    reason: 'Direct plant consignment receipt from Rajashree Cement Works',
    referenceNumber: 'GRN-2026-0819',
    performedBy: 'Ramesh Gowda',
    createdAt: new Date(Date.now() - 48 * 3600 * 1000).toISOString()
  },
  {
    id: 'sm-2',
    productId: 'vp-prod-cem-1',
    productName: 'UltraTech Super Cement (PPC)',
    sku: 'CEM-ULT-PPC-50KG',
    warehouseId: 'wh-1',
    warehouseName: 'Peenya Central Dispatch Depot',
    type: 'DISPATCH',
    quantityDelta: -10,
    quantityBefore: 250,
    quantityAfter: 240,
    reason: '60-Min express site dispatch for Order #BLD-2026-8941',
    referenceNumber: 'DSP-2026-4410',
    performedBy: 'Mohan Reddy',
    createdAt: new Date(Date.now() - 35 * 60 * 1000).toISOString()
  },
  {
    id: 'sm-3',
    productId: 'vp-prod-ele-1',
    productName: 'Finolex Flame Retardant 2.5 sq mm PVC Insulated Copper Wire (90m)',
    sku: 'ELE-FIN-25-RED',
    warehouseId: 'wh-1',
    warehouseName: 'Peenya Central Dispatch Depot',
    type: 'RETURN',
    quantityDelta: 2,
    quantityBefore: 28,
    quantityAfter: 30,
    reason: 'Customer return #RET-2026-01 verified sealed and restocked',
    referenceNumber: 'RET-RESTOCK-01',
    performedBy: 'Priya Sundaram',
    createdAt: new Date(Date.now() - 12 * 3600 * 1000).toISOString()
  },
  {
    id: 'sm-4',
    productId: 'vp-prod-ply-1',
    productName: 'Greenply Marine 710 BWP Waterproof Plywood (18mm)',
    sku: 'PLY-GRN-BWP-18',
    warehouseId: 'wh-1',
    warehouseName: 'Peenya Central Dispatch Depot',
    type: 'DAMAGED',
    quantityDelta: -1,
    quantityBefore: 45,
    quantityAfter: 44,
    reason: 'Rain water edge ingress during heavy downpour unloading',
    referenceNumber: 'DMG-WRITEOFF-92',
    performedBy: 'Priya Sundaram',
    createdAt: new Date(Date.now() - 8 * 3600 * 1000).toISOString()
  },
  {
    id: 'sm-5',
    productId: 'vp-prod-plumb-1',
    productName: 'Astral CPVC PRO Class 1 Pipe (1 inch, 3m)',
    sku: 'PLM-AST-CPVC-1IN',
    warehouseId: 'wh-1',
    warehouseName: 'Peenya Central Dispatch Depot',
    type: 'ADJUSTMENT',
    quantityDelta: 5,
    quantityBefore: 65,
    quantityAfter: 70,
    reason: 'Physical cycle count audit surplus adjustment',
    referenceNumber: 'AUDIT-ADJ-44',
    performedBy: 'Vikramaditya Rao',
    createdAt: new Date(Date.now() - 24 * 3600 * 1000).toISOString()
  }
];

// Seed Warehouses
// wh-1 matches DEFAULT_VENDOR_ID ('vnd-apex-01'); remaining seed hubs without vendorId
// are preserved and flagged by syncAllVendorWarehousesIdempotent() as LEGACY_PLATFORM.
export let vendorWarehouses: VendorWarehouse[] = [
  {
    id: 'wh-1',
    vendorId: DEFAULT_VENDOR_ID,
    tenantId: DEFAULT_TENANT_ID,
    name: 'Peenya Central Dispatch Depot',
    warehouseName: 'Peenya Central Dispatch Depot',
    address: 'Plot 88, Peenya 2nd Stage, Industrial Area',
    addressSnapshot: 'Plot 88, Peenya 2nd Stage, Industrial Area, Bengaluru, Karnataka, 560058',
    locationSource: 'registeredBusinessAddress',
    ownershipType: 'VENDOR_OWNED',
    needsManualReview: false,
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560058',
    contactPerson: 'Ramesh Gowda',
    phone: '9845012348',
    isPrimary: true,
    isActive: true,
    status: 'ACTIVE'
  },
  {
    id: 'wh-blr-02',
    name: 'Whitefield Dark Store Hub',
    address: 'Survey No. 42, ITPL Main Road, Hoodi',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560066',
    contactPerson: 'Anand Murthy',
    phone: '9845099881',
    ownershipType: 'LEGACY_PLATFORM',
    needsManualReview: true,
    status: 'FLAGGED_UNMATCHED',
    isPrimary: false
  },
  {
    id: 'wh-blr-03',
    name: 'Electronic City Express Hub',
    address: 'Plot 19, Phase 1, Hosur Road',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560100',
    contactPerson: 'Kishore Kumar',
    phone: '9845099882',
    ownershipType: 'LEGACY_PLATFORM',
    needsManualReview: true,
    status: 'FLAGGED_UNMATCHED',
    isPrimary: false
  },
  {
    id: 'wh-blr-01',
    name: 'Hebbal North Logistics Center',
    address: 'Near Bellary Road Flyover, Hebbal',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560024',
    contactPerson: 'Manjunath Swamy',
    phone: '9845099883',
    ownershipType: 'LEGACY_PLATFORM',
    needsManualReview: true,
    status: 'FLAGGED_UNMATCHED',
    isPrimary: false
  },
  {
    id: 'wh-blr-05',
    name: 'Koramangala 60-Min Quick Hub',
    address: '80 Feet Road, 4th Block, Koramangala',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560034',
    contactPerson: 'Srinivas Rao',
    phone: '9845099884',
    ownershipType: 'LEGACY_PLATFORM',
    needsManualReview: true,
    status: 'FLAGGED_UNMATCHED',
    isPrimary: false
  }
];

export function extractVendorBusinessAddress(vendor: BackendVendorRecord) {
  const addr: any = vendor.businessInfo?.address || {};
  const reg: any = vendor.registrationData || {};
  const building = String(addr.building || reg.completeAddress || '').trim();
  const area = String(addr.area || reg.area || '').trim();
  const rawStreet = String(addr.street || '').trim();
  const street = rawStreet && rawStreet.toLowerCase() !== area.toLowerCase() ? rawStreet : area;
  const city = String(addr.city || reg.city || '').trim();
  const district = String(addr.district || reg.district || '').trim();
  const state = String(addr.state || reg.state || '').trim();
  const pincode = String(addr.pincode || reg.pincode || vendor.businessInfo?.pickupPincode || '').trim();
  const country = String(addr.country || reg.country || 'India').trim() || 'India';

  const seen = new Set<string>();
  const dedupJoin = (parts: string[]) => {
    const out: string[] = [];
    for (const raw of parts) {
      for (const seg of String(raw || '').split(',')) {
        const clean = seg.trim().replace(/\s+/g, ' ');
        if (!clean) continue;
        const key = clean.toLowerCase();
        if (seen.has(key)) continue;
        seen.add(key);
        out.push(clean);
      }
    }
    return out.join(', ');
  };

  const regionParts = [city, district && district.toLowerCase() !== city.toLowerCase() ? district : '', state, pincode].filter(Boolean);
  const regionKeys = new Set(regionParts.map((p) => p.toLowerCase().replace(/\s+/g, ' ')));
  const premiseSeen = new Set<string>();
  const premiseParts: string[] = [];
  for (const raw of [building, street]) {
    for (const seg of String(raw || '').split(',')) {
      const clean = seg.trim().replace(/\s+/g, ' ');
      if (!clean) continue;
      const key = clean.toLowerCase();
      if (premiseSeen.has(key) || regionKeys.has(key)) continue;
      premiseSeen.add(key);
      premiseParts.push(clean);
    }
  }
  const addressLine = dedupJoin([building, street]) || building || '';
  const fullSnapshot = [...premiseParts, ...regionParts].join(', ');
  return {
    building,
    street,
    addressLine,
    city,
    district,
    state,
    pincode,
    country,
    fullSnapshot,
  };
}

export async function syncVendorWarehousesForVendor(
  vendor: BackendVendorRecord,
  options: {
    incomingWarehouses?: any[];
    createDefaultIfEmpty?: boolean;
    pruneUnreferencedRemoved?: boolean;
    persist?: boolean;
  } = {}
): Promise<VendorWarehouse[]> {
  const nowIso = new Date().toISOString();
  const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
  const addrMeta = extractVendorBusinessAddress(vendor);

  const sourceList = Array.isArray(options.incomingWarehouses)
    ? options.incomingWarehouses
    : (vendor.warehouses && vendor.warehouses.length > 0
      ? vendor.warehouses
      : vendor.registrationData?.warehouses) || [];

  const deduped: VendorWarehouse[] = [];
  const seenKeys = new Set<string>();

  for (let i = 0; i < sourceList.length; i++) {
    const raw: any = sourceList[i];
    const cleanName = String(raw?.warehouseName || raw?.name || '').trim();
    if (!cleanName) continue;
    const normKey = cleanName.toLowerCase();
    if (seenKeys.has(normKey)) continue;
    seenKeys.add(normKey);

    const existing =
      (vendorWarehouses.find(
        (w: any) =>
          (raw?.id && w.id === raw.id && (!w.vendorId || w.vendorId === vendor.id)) ||
          (w.vendorId === vendor.id &&
            String(w.warehouseName || w.name || '').trim().toLowerCase() === normKey)
      ) as any) || null;

    const useVendorProvidedLocation =
      raw?.locationSource === 'vendorProvidedLocation' && Boolean(String(raw?.address || '').trim());

    const activeFlag =
      existing && typeof existing.isActive === 'boolean'
        ? existing.isActive
        : raw?.isActive !== false && raw?.status !== 'INACTIVE';

    const resolvedId =
      existing?.id ||
      (raw?.id && !vendorWarehouses.some((w: any) => w.id === raw.id && w.vendorId && w.vendorId !== vendor.id)
        ? String(raw.id)
        : `vwh-${vendor.id}-${Date.now()}-${i + 1}`);

    const resolvedAddress = useVendorProvidedLocation
      ? String(raw.address).trim()
      : addrMeta.addressLine || String(raw?.address || '').trim();
    const resolvedCity = useVendorProvidedLocation
      ? String(raw.city || addrMeta.city || '').trim()
      : addrMeta.city || String(raw?.city || '').trim();
    const resolvedDistrict = useVendorProvidedLocation
      ? String(raw.district || addrMeta.district || '').trim()
      : addrMeta.district || String(raw?.district || '').trim();
    const resolvedState = useVendorProvidedLocation
      ? String(raw.state || addrMeta.state || '').trim()
      : addrMeta.state || String(raw?.state || '').trim();
    const resolvedPincode = useVendorProvidedLocation
      ? String(raw.pincode || addrMeta.pincode || '').trim()
      : addrMeta.pincode || String(raw?.pincode || '').trim();
    const resolvedCountry = useVendorProvidedLocation
      ? String(raw.country || addrMeta.country || 'India').trim()
      : addrMeta.country || 'India';

    const snapshot =
      [resolvedAddress, resolvedCity, resolvedState, resolvedPincode].filter(Boolean).join(', ') ||
      addrMeta.fullSnapshot;

    const normalized: VendorWarehouse = {
      ...(existing || {}),
      ...raw,
      id: resolvedId,
      tenantId,
      vendorId: vendor.id,
      assignedVendorIds: undefined,
      name: cleanName,
      warehouseName: cleanName,
      locationSource: useVendorProvidedLocation
        ? 'vendorProvidedLocation'
        : 'registeredBusinessAddress',
      ownershipType: 'VENDOR_OWNED',
      needsManualReview: false,
      address: resolvedAddress,
      addressSnapshot: snapshot,
      city: resolvedCity,
      district: resolvedDistrict || undefined,
      state: resolvedState,
      pincode: resolvedPincode,
      country: resolvedCountry,
      isPrimary: Boolean(raw?.isPrimary ?? existing?.isPrimary ?? i === 0),
      isActive: activeFlag,
      status: activeFlag ? 'ACTIVE' : 'INACTIVE',
      createdAt:
        existing?.createdAt ||
        raw?.createdAt ||
        vendor.submittedAt ||
        vendor.createdAt ||
        nowIso,
      updatedAt: nowIso,
    };
    deduped.push(normalized);
  }

  // If vendor submitted with 0 custom warehouses, synthesize 1 clean default location
  // backed by their Registered Business Address unless vendor already has warehouses in store.
  if (deduped.length === 0 && options.createDefaultIfEmpty) {
    const existingStoreMine = vendorWarehouses.filter((w: any) => w.vendorId === vendor.id);
    if (existingStoreMine.length > 0) {
      deduped.push(...existingStoreMine);
    } else if (addrMeta.addressLine || addrMeta.city || addrMeta.pincode) {
      const defaultName = `${String(
        vendor.storeName || vendor.businessInfo?.businessName || vendor.name || 'Vendor'
      ).trim()} - Primary Dispatch`;
      deduped.push({
        id: `vwh-default-${vendor.id}`,
        tenantId,
        vendorId: vendor.id,
        name: defaultName,
        warehouseName: defaultName,
        locationSource: 'registeredBusinessAddress',
        ownershipType: 'VENDOR_OWNED',
        needsManualReview: false,
        address: addrMeta.addressLine,
        addressSnapshot: addrMeta.fullSnapshot,
        city: addrMeta.city,
        district: addrMeta.district || undefined,
        state: addrMeta.state,
        pincode: addrMeta.pincode,
        country: addrMeta.country,
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
        createdAt: vendor.submittedAt || vendor.createdAt || nowIso,
        updatedAt: nowIso,
      });
    }
  }

  if (deduped.length > 0 && !deduped.some((w) => w.isPrimary)) {
    deduped[0].isPrimary = true;
  }

  // Sync into global vendorWarehouses store idempotently
  const keptIds = new Set(deduped.map((w) => w.id));
  for (const wh of deduped) {
    const idx = vendorWarehouses.findIndex((existing: any) => existing.id === wh.id);
    if (idx >= 0) {
      Object.assign(vendorWarehouses[idx], wh);
    } else {
      vendorWarehouses.push(wh);
    }
    if (options.persist !== false) {
      await platformPersistenceService.upsert(PlatformWarehouseModel, idx >= 0 ? vendorWarehouses[idx] : wh);
    }
  }

  if (options.pruneUnreferencedRemoved) {
    const referencedIds = new Set<string>([
      ...dbStore.shipments.map((s: any) => s.pickupWarehouseId).filter(Boolean),
      ...vendorOrders.map((o: any) => o.pickupWarehouseId).filter(Boolean),
      ...vendorStockMovements.map((m: any) => m.warehouseId).filter(Boolean),
    ]);
    const removedForVendor = vendorWarehouses.filter(
      (w: any) => w.vendorId === vendor.id && !keptIds.has(w.id)
    );
    for (const rem of removedForVendor) {
      if (referencedIds.has(rem.id)) {
        rem.isActive = false;
        rem.status = 'INACTIVE';
        rem.updatedAt = nowIso;
        if (options.persist !== false) {
          await platformPersistenceService.upsert(PlatformWarehouseModel, rem);
        }
      } else {
        vendorWarehouses = vendorWarehouses.filter((w) => w.id !== rem.id);
        if (options.persist !== false) {
          await platformPersistenceService.remove(PlatformWarehouseModel, rem.id);
        }
      }
    }
  }

  vendor.warehouses = deduped;
  if (deduped.length > 0) {
    const primaryWh = deduped.find((w) => w.isPrimary) || deduped[0];
    vendor.businessInfo = vendor.businessInfo || ({} as any);
    vendor.businessInfo.warehouseAddress =
      primaryWh.addressSnapshot ||
      [primaryWh.address, primaryWh.city, primaryWh.state, primaryWh.pincode].filter(Boolean).join(', ');
    vendor.businessInfo.pickupPincode = primaryWh.pincode || addrMeta.pincode || vendor.businessInfo.pickupPincode;
  } else if (addrMeta.fullSnapshot) {
    vendor.businessInfo = vendor.businessInfo || ({} as any);
    vendor.businessInfo.warehouseAddress = addrMeta.fullSnapshot;
    vendor.businessInfo.pickupPincode = addrMeta.pincode || vendor.businessInfo.pickupPincode;
  }

  return deduped;
}

export async function syncAllVendorWarehousesIdempotent(options: { persist?: boolean } = {}) {
  for (const vendor of vendorRecords.values()) {
    const hasRegWarehouses =
      (Array.isArray(vendor.warehouses) && vendor.warehouses.length > 0) ||
      (Array.isArray(vendor.registrationData?.warehouses) &&
        vendor.registrationData!.warehouses.length > 0);
    const isSubmittedOrLater = vendor.status && vendor.status !== 'DRAFT';
    if (hasRegWarehouses || isSubmittedOrLater) {
      await syncVendorWarehousesForVendor(vendor, {
        createDefaultIfEmpty: Boolean(isSubmittedOrLater),
        persist: options.persist,
      });
    }
  }

  // Classify remaining legacy/unlinked records without deleting existing data or forging vendor ownership
  for (const wh of vendorWarehouses as any[]) {
    if (wh.vendorId && vendorRecords.has(wh.vendorId)) {
      wh.ownershipType = 'VENDOR_OWNED';
      wh.needsManualReview = false;
      wh.warehouseName = wh.warehouseName || wh.name;
      wh.status = wh.isActive === false || wh.status === 'INACTIVE' ? 'INACTIVE' : 'ACTIVE';
      wh.isActive = wh.status !== 'INACTIVE';
      continue;
    }

    // Check if exactly ONE vendor in vendorRecords explicitly owns this warehouse by ID or (name + pincode)
    const matchedVendors: BackendVendorRecord[] = [];
    const normWhName = String(wh.warehouseName || wh.name || '').trim().toLowerCase();
    for (const v of vendorRecords.values()) {
      const regList = v.warehouses || v.registrationData?.warehouses || [];
      const hit = regList.some(
        (rw: any) =>
          rw.id === wh.id ||
          (normWhName &&
            String(rw.warehouseName || rw.name || '').trim().toLowerCase() === normWhName &&
            String(rw.pincode || '') === String(wh.pincode || ''))
      );
      if (hit) matchedVendors.push(v);
    }

    if (matchedVendors.length === 1) {
      const owner = matchedVendors[0];
      wh.vendorId = owner.id;
      wh.tenantId = wh.tenantId || owner.tenantId || DEFAULT_TENANT_ID;
      wh.ownershipType = 'VENDOR_OWNED';
      wh.needsManualReview = false;
      wh.warehouseName = wh.warehouseName || wh.name;
      wh.locationSource = wh.locationSource || 'registeredBusinessAddress';
      wh.status = wh.isActive === false || wh.status === 'INACTIVE' ? 'INACTIVE' : 'ACTIVE';
      wh.isActive = wh.status !== 'INACTIVE';
    } else {
      wh.ownershipType = 'LEGACY_PLATFORM';
      wh.needsManualReview = true;
      wh.status = 'FLAGGED_UNMATCHED';
    }
  }
}

// Seed Return Requests
export let vendorReturns: VendorReturnRequest[] = [
  {
    id: 'ret-101',
    orderId: 'vo-100',
    orderNumber: 'BLD-2026-8940',
    vendorId: DEFAULT_VENDOR_ID,
    customerId: 'cust-8821',
    customerName: 'Suresh Kumar',
    customerPhone: '9845099887',
    items: [
      {
        productId: 'prod-ele-1',
        name: 'Finolex Flame Retardant 2.5 sq mm Copper Wire',
        sku: 'ELE-FIN-25-RED',
        quantity: 2,
        price: 1725,
        returnReason: 'Wrong wire gauge ordered by electrician (needed 4.0 sq mm)',
        productCondition: 'SEALED'
      }
    ],
    totalRefundAmount: 3450,
    status: 'REFUNDED',
    pickupAddress: 'Villa 18, Palm Meadows, Whitefield, Bengaluru 560066',
    requestedAt: new Date(Date.now() - 24 * 3600 * 1000).toISOString(),
    resolvedAt: new Date(Date.now() - 12 * 3600 * 1000).toISOString(),
    restockDecision: true
  },
  {
    id: 'ret-102',
    orderId: 'vo-99',
    orderNumber: 'BLD-2026-8938',
    vendorId: DEFAULT_VENDOR_ID,
    customerId: 'cust-7712',
    customerName: 'Raghavan Pillai',
    customerPhone: '9845044321',
    items: [
      {
        productId: 'prod-cem-1',
        name: 'UltraTech Super Cement (PPC)',
        sku: 'CEM-ULT-PPC-50KG',
        quantity: 2,
        price: 395,
        returnReason: 'Bags punctured in transit and hardened due to moisture',
        productCondition: 'DAMAGED'
      }
    ],
    totalRefundAmount: 790,
    status: 'REFUNDED',
    pickupAddress: 'Site 44, 1st Main, HSR Layout Sector 2, Bengaluru 560102',
    requestedAt: new Date(Date.now() - 48 * 3600 * 1000).toISOString(),
    resolvedAt: new Date(Date.now() - 36 * 3600 * 1000).toISOString(),
    restockDecision: false
  },
  {
    id: 'ret-103',
    orderId: 'vo-102',
    orderNumber: 'BLD-2026-8945',
    vendorId: DEFAULT_VENDOR_ID,
    customerId: 'cust-9941',
    customerName: 'Maheshwari Infra',
    customerPhone: '9845055667',
    items: [
      {
        productId: 'prod-plumb-1',
        name: 'Astral CPVC PRO Class 1 Pipe (1 inch, 3m)',
        sku: 'PLM-AST-CPVC-1IN',
        quantity: 3,
        price: 440,
        returnReason: 'Excess quantity ordered on site estimation',
        productCondition: 'SEALED'
      }
    ],
    totalRefundAmount: 1320,
    status: 'INSPECTION_PENDING',
    pickupAddress: 'Commercial Site, Outer Ring Road, Mahadevapura, Bengaluru 560048',
    requestedAt: new Date(Date.now() - 6 * 3600 * 1000).toISOString()
  }
];

// Seed Promotions & Deals
export let vendorPromotions: VendorPromotion[] = [
  {
    id: 'promo-01',
    vendorId: DEFAULT_VENDOR_ID,
    title: 'Monsoon Foundation & Structural Cement Sale',
    description: 'Flat 8% instant discount on orders above 25 bags of UltraTech & ACC Cement.',
    discountType: 'PERCENTAGE',
    discountValue: 8,
    startDate: '2026-11-01T00:00:00Z',
    endDate: '2026-11-30T23:59:59Z',
    applicableProductIds: ['vp-prod-cem-1'],
    status: 'ACTIVE',
    bannerText: 'EXTRA 8% OFF ON 25+ BAGS',
    usageCount: 42,
    salesGenerated: 184500
  },
  {
    id: 'promo-02',
    vendorId: DEFAULT_VENDOR_ID,
    title: 'Whole-House Wiring Coil Bundle Savings',
    description: 'Flat ₹500 off when ordering 10 or more coils of FR wire.',
    discountType: 'FLAT',
    discountValue: 500,
    startDate: '2026-11-15T00:00:00Z',
    endDate: '2026-12-15T23:59:59Z',
    applicableProductIds: ['vp-prod-ele-1'],
    status: 'ACTIVE',
    bannerText: 'FLAT ₹500 OFF ON 10+ COILS',
    usageCount: 19,
    salesGenerated: 98000
  },
  {
    id: 'promo-03',
    vendorId: DEFAULT_VENDOR_ID,
    title: 'Diwali Site Prep Clearance',
    description: 'Exclusive 12% discount on BWP marine plywood sheets.',
    discountType: 'PERCENTAGE',
    discountValue: 12,
    startDate: '2026-10-15T00:00:00Z',
    endDate: '2026-11-05T23:59:59Z',
    applicableProductIds: ['vp-prod-ply-1'],
    status: 'EXPIRED',
    bannerText: 'DIWALI CLEARANCE 12% OFF',
    usageCount: 68,
    salesGenerated: 320000
  }
];

// Seed Product Reviews
export let vendorReviews: VendorProductReview[] = [
  {
    id: 'rev-01',
    productId: 'vp-prod-cem-1',
    productName: 'UltraTech Super Cement (PPC)',
    sku: 'CEM-ULT-PPC-50KG',
    customerName: 'Arjun Sharma (Site Engineer)',
    rating: 5,
    title: 'Fresh mill stock delivered in under 45 minutes',
    comment: 'Cement bags arrived completely dry with zero clumps or moisture damage. Initial setting time test was exactly 42 minutes, ideal for our slab casting work. 60-minute site delivery was seamless.',
    verifiedPurchase: true,
    createdAt: new Date(Date.now() - 48 * 3600 * 1000).toISOString(),
    vendorReply: {
      message: 'Thank you Arjun! All our cement consignments are directly dispatched from authorized depot with mill test certificates.',
      repliedAt: new Date(Date.now() - 36 * 3600 * 1000).toISOString(),
      repliedBy: 'Vikramaditya Rao'
    }
  },
  {
    id: 'rev-02',
    productId: 'vp-prod-plumb-1',
    productName: 'Astral CPVC PRO Class 1 Pipe (1 inch, 3m)',
    sku: 'PLM-AST-CPVC-1IN',
    customerName: 'Naveen Contractors',
    rating: 5,
    title: 'Genuine Astral pipes with batch laser etching',
    comment: 'Uniform wall thickness and clean SDR 11 pressure rating. Zero defects on hydro testing at 18 bar pressure.',
    verifiedPurchase: true,
    createdAt: new Date(Date.now() - 5 * 24 * 3600 * 1000).toISOString(),
    vendorReply: {
      message: 'Great to hear Naveen! We are an authorized Astral Gold distributor for Bengaluru West.',
      repliedAt: new Date(Date.now() - 4 * 24 * 3600 * 1000).toISOString(),
      repliedBy: 'Vikramaditya Rao'
    }
  },
  {
    id: 'rev-03',
    productId: 'vp-prod-ele-1',
    productName: 'Finolex FR 2.5 sq mm PVC Insulated Copper Wire (90m)',
    sku: 'ELE-FIN-25-RED',
    customerName: 'Karthik Somayaji',
    rating: 4,
    title: 'Good quality original wire, fast dispatch',
    comment: 'Wire is flexible with genuine holographic seal. Packaging could have had additional bubble wrap for heavy site transport.',
    verifiedPurchase: true,
    createdAt: new Date(Date.now() - 7 * 24 * 3600 * 1000).toISOString()
  }
];

// Seed GST Invoices
export let vendorInvoices: VendorInvoice[] = [
  {
    id: 'inv-1001',
    invoiceNumber: 'INV-BLD-2026-1001',
    orderId: 'vo-101',
    orderNumber: 'BLD-2026-8941',
    vendorId: DEFAULT_VENDOR_ID,
    customerName: 'Arjun Sharma',
    customerGstin: '29AAFCS8291K1Z5',
    invoiceDate: new Date(Date.now() - 30 * 60 * 1000).toISOString(),
    subtotal: 3950,
    discount: 0,
    taxableAmount: 3950,
    cgstAmount: 355.5,
    sgstAmount: 355.5,
    igstAmount: 0,
    totalAmount: 4661,
    pdfUrl: '/api/v1/vendor/invoices/inv-1001/download',
    status: 'GENERATED'
  },
  {
    id: 'inv-1002',
    invoiceNumber: 'INV-BLD-2026-1002',
    orderId: 'vo-102',
    orderNumber: 'BLD-2026-8942',
    vendorId: DEFAULT_VENDOR_ID,
    customerName: 'Suresh Kumar',
    customerGstin: '29AAACH1289P1Z8',
    invoiceDate: new Date(Date.now() - 2 * 3600 * 1000).toISOString(),
    subtotal: 4400,
    discount: 220,
    taxableAmount: 4180,
    cgstAmount: 376.2,
    sgstAmount: 376.2,
    igstAmount: 0,
    totalAmount: 4932.4,
    pdfUrl: '/api/v1/vendor/invoices/inv-1002/download',
    status: 'PAID'
  }
];

// Seed Team & Employees (7 Roles)
let vendorEmployees: VendorEmployee[] = [
  {
    id: 'emp-01',
    vendorId: DEFAULT_VENDOR_ID,
    name: 'Vikramaditya Rao',
    email: 'vendor@buildora.in',
    phone: '9845012345',
    role: 'VENDOR_OWNER',
    status: 'ACTIVE',
    permissions: ['ALL_PERMISSIONS', 'FINANCE_FULL', 'TEAM_MANAGEMENT', 'STORE_SETTINGS'],
    invitedAt: '2026-01-10T09:00:00Z',
    lastLoginAt: new Date().toISOString()
  },
  {
    id: 'emp-02',
    vendorId: DEFAULT_VENDOR_ID,
    name: 'Ramesh Gowda',
    email: 'ramesh.gowda@supremebuild.com',
    phone: '9845012348',
    role: 'VENDOR_ADMIN',
    status: 'ACTIVE',
    permissions: ['CATALOG_EDIT', 'INVENTORY_MANAGE', 'ORDERS_MANAGE', 'WAREHOUSE_MANAGE'],
    invitedAt: '2026-01-12T10:00:00Z',
    lastLoginAt: new Date(Date.now() - 2 * 3600 * 1000).toISOString()
  },
  {
    id: 'emp-03',
    vendorId: DEFAULT_VENDOR_ID,
    name: 'Priya Sundaram',
    email: 'priya.s@supremebuild.com',
    phone: '9845012349',
    role: 'INVENTORY_MANAGER',
    status: 'ACTIVE',
    permissions: ['INVENTORY_MANAGE', 'STOCK_INWARD', 'CYCLE_COUNT', 'WAREHOUSE_VIEW'],
    invitedAt: '2026-01-15T11:00:00Z',
    lastLoginAt: new Date(Date.now() - 5 * 3600 * 1000).toISOString()
  },
  {
    id: 'emp-04',
    vendorId: DEFAULT_VENDOR_ID,
    name: 'Mohan Reddy',
    email: 'mohan.reddy@supremebuild.com',
    phone: '9845012350',
    role: 'ORDER_MANAGER',
    status: 'ACTIVE',
    permissions: ['ORDERS_MANAGE', 'DISPATCH_HANDOVER', 'PACKING_SLIPS', 'RETURNS_VIEW'],
    invitedAt: '2026-01-15T11:30:00Z',
    lastLoginAt: new Date(Date.now() - 1 * 3600 * 1000).toISOString()
  },
  {
    id: 'emp-05',
    vendorId: DEFAULT_VENDOR_ID,
    name: 'Kavita Nair',
    email: 'kavita.nair@supremebuild.com',
    phone: '9845012351',
    role: 'FINANCE_MANAGER',
    status: 'ACTIVE',
    permissions: ['FINANCE_FULL', 'SETTLEMENTS_VIEW', 'INVOICES_EXPORT', 'TAX_DOCS'],
    invitedAt: '2026-01-18T14:00:00Z',
    lastLoginAt: new Date(Date.now() - 18 * 3600 * 1000).toISOString()
  }
];

// Seed Support Tickets
export let vendorSupportTickets: VendorSupportTicket[] = [
  {
    id: 'tkt-01',
    ticketNumber: 'TKT-2026-891',
    vendorId: DEFAULT_VENDOR_ID,
    subject: 'Express dispatch bay access card for Whitefield Dark Store WH-BLR-02',
    category: 'DARK_STORE_LOGISTICS',
    priority: 'HIGH',
    description: 'Our EV mini-truck driver was delayed at gate 2 security check due to missing RFID delivery badge. Need authorized QR pass for priority 60-min intake.',
    status: 'IN_PROGRESS',
    createdAt: new Date(Date.now() - 24 * 3600 * 1000).toISOString(),
    updatedAt: new Date(Date.now() - 2 * 3600 * 1000).toISOString(),
    messages: [
      {
        id: 'msg-1',
        sender: 'Mohan Reddy',
        senderRole: 'VENDOR',
        text: 'Driver vehicle KA-04-MB-4819 needs fast-lane RFID tag for Whitefield depot intake.',
        timestamp: new Date(Date.now() - 24 * 3600 * 1000).toISOString()
      },
      {
        id: 'msg-2',
        sender: 'Sanjay Deshmukh',
        senderRole: 'SUPPORT_AGENT',
        text: 'Depot Operations manager has been informed. RFID sticker can be collected today from Gate 1 admin office.',
        timestamp: new Date(Date.now() - 2 * 3600 * 1000).toISOString()
      }
    ]
  },
  {
    id: 'tkt-02',
    ticketNumber: 'TKT-2026-842',
    vendorId: DEFAULT_VENDOR_ID,
    subject: 'GST ITC Invoice GSTR-1 matching discrepancy for October batch',
    category: 'PAYMENT_SETTLEMENT',
    priority: 'MEDIUM',
    description: 'Invoice INV-BLD-2026-0812 reflected in portal with 18% GST but credit note dated 28th October needs to be reconciled.',
    status: 'RESOLVED',
    createdAt: new Date(Date.now() - 5 * 24 * 3600 * 1000).toISOString(),
    updatedAt: new Date(Date.now() - 3 * 24 * 3600 * 1000).toISOString(),
    messages: [
      {
        id: 'msg-3',
        sender: 'Kavita Nair',
        senderRole: 'VENDOR',
        text: 'Please reconcile credit note CN-2026-094 with final settlement payout ledger.',
        timestamp: new Date(Date.now() - 5 * 24 * 3600 * 1000).toISOString()
      },
      {
        id: 'msg-4',
        sender: 'Anita Roy',
        senderRole: 'SUPPORT_AGENT',
        text: 'Credit note has been matched and updated in November statement. Ledger updated.',
        timestamp: new Date(Date.now() - 3 * 24 * 3600 * 1000).toISOString()
      }
    ]
  }
];

// Seed Notifications
export let vendorNotifications: VendorNotification[] = [
  {
    id: 'notif-1',
    vendorId: DEFAULT_VENDOR_ID,
    type: 'ORDER',
    title: 'New High-Value Order #BLD-2026-8941',
    message: 'Customer requested 60-min express dispatch for 10 bags of UltraTech PPC Cement.',
    read: false,
    actionUrl: '/orders',
    createdAt: new Date(Date.now() - 35 * 60 * 1000).toISOString()
  },
  {
    id: 'notif-2',
    vendorId: DEFAULT_VENDOR_ID,
    type: 'STOCK',
    title: 'Low Stock Alert: CPVC Hot & Cold Pipes',
    message: 'Current inventory has fallen below the safety threshold (12 units remaining).',
    read: false,
    actionUrl: '/inventory',
    createdAt: new Date(Date.now() - 4 * 3600 * 1000).toISOString()
  },
  {
    id: 'notif-3',
    vendorId: DEFAULT_VENDOR_ID,
    type: 'SETTLEMENT',
    title: 'Payout Processed: ₹92,590 Credited',
    message: 'Settlement SETTL-BLD-09241 has been credited to your verified HDFC Bank account.',
    read: true,
    actionUrl: '/earnings',
    createdAt: new Date(Date.now() - 5 * 24 * 3600 * 1000).toISOString()
  }
];

export function resolveVendorProductDisplayStatus(p: any): string {
  if (!p) return 'DRAFT';
  if (p.isSuspended === true) return 'SUSPENDED';
  if (p.approvalStatus === 'DRAFT') return 'DRAFT';
  if (p.approvalStatus === 'REJECTED') return 'REJECTED';
  if (p.approvalStatus === 'PENDING_APPROVAL') return 'PENDING_APPROVAL';
  if (p.isActive === false) return 'INACTIVE';
  const stockNum = Number(p.stockCount ?? p.stock ?? 0);
  if (stockNum <= 0 || p.inStock === false) return 'OUT_OF_STOCK';
  return 'ACTIVE';
}

export function syncVendorProductToCustomerCatalog(vp: VendorProduct) {
  const targetSku = vp.sku;
  const targetSlug = vp.slug;
  const targetId = vp.id.replace(/^vp-/, '');

  const vendor = vp.vendorId ? vendorRecords.get(vp.vendorId) : undefined;
  const vendorActive = !vendor || vendor.status === 'APPROVED' || (vendor.status as string) === 'ACTIVE';
  const anyVp = vp as any;
  const isApproved = vp.approvalStatus === 'APPROVED';
  const isPublic = isApproved && vp.isActive !== false && anyVp.isSuspended !== true && vendorActive;

  let custProd = dbStore.products.find(
    (p) => p.sku === targetSku || p.slug === targetSlug || p.id === targetId || p.id === vp.id
  ) as any;

  if (!isPublic) {
    if (custProd) {
      custProd.isActive = false;
      custProd.inStock = false;
      custProd.isSuspended = Boolean(anyVp.isSuspended);
      custProd.approvalStatus = vp.approvalStatus;
      custProd.stockCount = vp.stockCount;
    }
    return;
  }

  const effectiveAvailable = Math.max(0, Number(vp.stockCount || 0) - Number(anyVp.reservedStock || 0));
  const hierarchy = taxonomyService.resolveAndValidateProductTaxonomy(
    {
      mainCategoryId: anyVp.mainCategoryId || anyVp.mainCategorySlug,
      childCategoryId: anyVp.childCategoryId || anyVp.categoryId || vp.categorySlug || vp.category,
      productTypeId: anyVp.productTypeId || anyVp.subcategoryId || vp.subcategorySlug || vp.subcategory || anyVp.subCategory,
      brand: vp.brand,
      brandId: anyVp.brandId,
    },
    { strictChildMatch: false, tenantId: vp.tenantId }
  );
  const resolvedMainCategoryId = hierarchy.mainCategoryId || anyVp.mainCategoryId || '';
  const resolvedMainCategorySlug = hierarchy.mainCategorySlug || anyVp.mainCategorySlug || '';
  const resolvedMainCategoryName = hierarchy.mainCategoryName || anyVp.mainCategoryName || '';
  const resolvedCategoryId = hierarchy.childCategoryId || anyVp.childCategoryId || anyVp.categoryId || '';
  const resolvedCategoryName = hierarchy.childCategoryName || vp.category;
  const resolvedCategorySlug = hierarchy.childCategorySlug || vp.categorySlug;
  const resolvedSubcategoryId = hierarchy.productTypeId || anyVp.productTypeId || anyVp.subcategoryId || '';
  const resolvedSubcategoryName = hierarchy.productTypeName || vp.subcategory;
  const resolvedSubcategorySlug = hierarchy.productTypeSlug || vp.subcategorySlug;
  const resolvedBrandId = hierarchy.brandId || anyVp.brandId || '';

  const normalizedPkg = normalizeProductPackaging({
    unit: vp.unit,
    packSize: vp.packSize,
    size: vp.size,
    specifications: vp.specifications,
    categoryAttributes: anyVp.categoryAttributes,
  });

  if (custProd) {
    custProd.name = vp.name;
    custProd.description = vp.description;
    custProd.images = vp.images;
    custProd.price = vp.price;
    custProd.mrp = vp.mrp;
    custProd.discount = vp.discount;
    custProd.mainCategoryId = resolvedMainCategoryId;
    custProd.mainCategorySlug = resolvedMainCategorySlug;
    custProd.mainCategoryName = resolvedMainCategoryName;
    custProd.childCategoryId = resolvedCategoryId;
    custProd.childCategorySlug = resolvedCategorySlug;
    custProd.childCategoryName = resolvedCategoryName;
    custProd.productTypeId = resolvedSubcategoryId;
    custProd.productTypeSlug = resolvedSubcategorySlug;
    custProd.productTypeName = resolvedSubcategoryName;
    custProd.brandId = resolvedBrandId;
    custProd.categoryId = resolvedCategoryId;
    custProd.category = resolvedCategoryName;
    custProd.categorySlug = resolvedCategorySlug;
    custProd.subcategoryId = resolvedSubcategoryId;
    custProd.subcategory = resolvedSubcategoryName;
    custProd.subcategorySlug = resolvedSubcategorySlug;
    custProd.stockCount = vp.stockCount;
    custProd.reservedStock = anyVp.reservedStock || 0;
    custProd.moq = anyVp.moq ?? 1;
    custProd.categoryAttributes = anyVp.categoryAttributes || {};
    custProd.inStock = effectiveAvailable > 0;
    custProd.isActive = true;
    custProd.isSuspended = false;
    custProd.approvalStatus = 'APPROVED';
    custProd.vendorId = vp.vendorId;
    custProd.vendorName = vendor?.storeName || vendor?.businessInfo?.businessName || 'Buildora Verified Supplier';
    if (vp.brand) {
      custProd.brand = vp.brand;
      custProd.brandSlug = (vp.brandSlug || vp.brand).toLowerCase().replace(/\s+/g, '-');
    }
    if (normalizedPkg.unit) custProd.unit = normalizedPkg.unit;
    if (normalizedPkg.packSize) custProd.packSize = normalizedPkg.packSize;
    if (vp.isNewLaunch !== undefined) {
      custProd.isNewLaunch = vp.isNewLaunch;
    }
    if (anyVp.newLaunchCollectionId !== undefined) {
      custProd.newLaunchCollectionId = anyVp.newLaunchCollectionId || undefined;
      custProd.newLaunchCollectionSlug = anyVp.newLaunchCollectionSlug || undefined;
      custProd.newLaunchCollectionTitle = anyVp.newLaunchCollectionTitle || undefined;
      if (anyVp.newLaunchCollectionId) custProd.isNewLaunch = true;
    }
    if (normalizedPkg.specifications) {
      custProd.specifications = {
        ...custProd.specifications,
        ...normalizedPkg.specifications
      };
    }
    if (vp.productType) {
      custProd.specifications = {
        ...custProd.specifications,
        'Type': vp.productType,
        'Product Type': vp.productType
      };
      custProd.productType = vp.productType;
    }
    const syncedReward = Math.max(0, Math.floor(Number((anyVp.rewardPointsPerUnit ?? anyVp.rewardPoints ?? 0) || 0)));
    custProd.rewardPointsPerUnit = syncedReward;
    custProd.rewardPoints = syncedReward;
    if (normalizedPkg.size) {
      custProd.specifications = {
        ...custProd.specifications,
        'Size': normalizedPkg.size
      };
      custProd.size = normalizedPkg.size;
    }
    const finalPkg = normalizeProductPackaging(custProd);
    custProd.unit = finalPkg.unit;
    custProd.packSize = finalPkg.packSize;
    if (finalPkg.size !== undefined) custProd.size = finalPkg.size;
    custProd.specifications = finalPkg.specifications;
    if (vp.variants && vp.variants.length > 0) {
      custProd.variants = vp.variants;
    }
    if (vp.attributes && vp.attributes.length > 0) {
      custProd.attributes = vp.attributes;
    }
    if (vp.isBulkEligible === false) {
      custProd.bulkPricing = [];
      custProd.isBulkEligible = false;
    } else if (Array.isArray(vp.bulkPricing)) {
      const validTiers = vp.bulkPricing.filter(
        (t) => t && Number(t.minQuantity) > 0 && Number(t.unitPrice) > 0
      );
      custProd.bulkPricing = validTiers;
      custProd.isBulkEligible = Boolean(vp.isBulkEligible ?? validTiers.length > 0);
    }
  } else {
    const specs: Record<string, string> = { ...(normalizedPkg.specifications || {}) };
    if (vp.productType) {
      specs['Type'] = vp.productType;
      specs['Product Type'] = vp.productType;
    }
    if (normalizedPkg.size) {
      specs['Size'] = normalizedPkg.size;
    }
    const finalPkg = normalizeProductPackaging({
      unit: normalizedPkg.unit || vp.unit,
      packSize: normalizedPkg.packSize || vp.packSize || normalizedPkg.size,
      size: normalizedPkg.size,
      specifications: specs,
      categoryAttributes: anyVp.categoryAttributes,
    });
    const newCustomerProd: Product & Record<string, any> = {
      id: targetId,
      vendorId: vp.vendorId,
      vendorName: vendor?.storeName || vendor?.businessInfo?.businessName || 'Buildora Verified Supplier',
      approvalStatus: 'APPROVED',
      isActive: true,
      isSuspended: false,
      reservedStock: anyVp.reservedStock || 0,
      name: vp.name,
      slug: vp.slug,
      sku: vp.sku,
      brand: vp.brand,
      brandId: resolvedBrandId,
      brandSlug: vp.brandSlug,
      mainCategoryId: resolvedMainCategoryId,
      mainCategorySlug: resolvedMainCategorySlug,
      mainCategoryName: resolvedMainCategoryName,
      childCategoryId: resolvedCategoryId,
      childCategorySlug: resolvedCategorySlug,
      childCategoryName: resolvedCategoryName,
      productTypeId: resolvedSubcategoryId,
      productTypeSlug: resolvedSubcategorySlug,
      productTypeName: resolvedSubcategoryName,
      categoryId: resolvedCategoryId,
      category: resolvedCategoryName,
      categorySlug: resolvedCategorySlug,
      subcategoryId: resolvedSubcategoryId,
      subcategory: resolvedSubcategoryName,
      subcategorySlug: resolvedSubcategorySlug,
      description: vp.description,
      shortDescription: vp.shortDescription,
      images: vp.images,
      price: vp.price,
      mrp: vp.mrp,
      discount: vp.discount,
      unit: finalPkg.unit || vp.unit,
      packSize: finalPkg.packSize || vp.packSize || normalizedPkg.size,
      gstRate: vp.gstRate,
      rating: vp.rating,
      reviewCount: vp.reviewCount,
      inStock: effectiveAvailable > 0,
      stockCount: vp.stockCount,
      moq: anyVp.moq ?? 1,
      isBulkEligible: Boolean(
        vp.isBulkEligible && Array.isArray(vp.bulkPricing) && vp.bulkPricing.length > 0
      ),
      isNewLaunch: Boolean(vp.isNewLaunch || anyVp.newLaunchCollectionId),
      newLaunchCollectionId: anyVp.newLaunchCollectionId || undefined,
      newLaunchCollectionSlug: anyVp.newLaunchCollectionSlug || undefined,
      newLaunchCollectionTitle: anyVp.newLaunchCollectionTitle || undefined,
      rewardPointsPerUnit: Math.max(0, Math.floor(Number((anyVp.rewardPointsPerUnit ?? anyVp.rewardPoints ?? 0) || 0))),
      rewardPoints: Math.max(0, Math.floor(Number((anyVp.rewardPointsPerUnit ?? anyVp.rewardPoints ?? 0) || 0))),
      bulkPricing:
        vp.isBulkEligible === false || !Array.isArray(vp.bulkPricing)
          ? []
          : vp.bulkPricing.filter((t) => t && Number(t.minQuantity) > 0 && Number(t.unitPrice) > 0),
      variants: vp.variants,
      attributes: vp.attributes,
      categoryAttributes: anyVp.categoryAttributes || {},
      specifications: finalPkg.specifications || specs,
      deliverySpeedAvailable: vp.deliverySpeedAvailable,
      applications: [],
      installationTips: [],
      safetyInstructions: []
    };
    if (vp.productType) newCustomerProd.productType = vp.productType;
    if (finalPkg.size) newCustomerProd.size = finalPkg.size;
    dbStore.products.unshift(newCustomerProd);
  }
}

@Controller('api/v1/vendor')
export class VendorController implements OnModuleInit {
  async onModuleInit() {
    await databaseService.ensureConnected();
    await vendorPersistenceService.loadAllVendorsIntoMap(vendorRecords);

    const mergeById = <T extends { id: string }>(target: T[], loaded: T[]) => {
      if (!loaded.length) return;
      const seen = new Set(target.map((x) => x.id));
      for (const item of loaded) {
        if (!seen.has(item.id)) {
          target.unshift(item);
        } else {
          const idx = target.findIndex((x) => x.id === item.id);
          if (idx >= 0) target[idx] = { ...target[idx], ...item };
        }
      }
    };

    const [pProducts, pMovements, pWarehouses, pOrders, pReturns, pSettlements, pTickets, pPromotions, pReviews, pInvoices, pShipments] =
      await Promise.all([
        platformPersistenceService.loadAll<VendorProduct>(PlatformProductModel),
        platformPersistenceService.loadAll<VendorStockMovement>(PlatformStockMovementModel),
        platformPersistenceService.loadAll<VendorWarehouse>(PlatformWarehouseModel),
        platformPersistenceService.loadAll<VendorOrder>(PlatformOrderModel),
        platformPersistenceService.loadAll<VendorReturnRequest>(PlatformReturnModel),
        platformPersistenceService.loadAll<VendorSettlement>(PlatformSettlementModel),
        platformPersistenceService.loadAll<VendorSupportTicket>(PlatformSupportTicketModel),
        platformPersistenceService.loadAll<VendorPromotion>(PlatformPromotionModel),
        platformPersistenceService.loadAll<VendorProductReview>(PlatformReviewModel),
        platformPersistenceService.loadAll<VendorInvoice>(VendorInvoiceModel),
        platformPersistenceService.loadAll<any>(PlatformShipmentModel),
      ]);

    mergeById(vendorProducts, pProducts);
    mergeById(vendorStockMovements, pMovements);
    mergeById(vendorWarehouses, pWarehouses);
    mergeById(vendorOrders, pOrders.filter((o: any) => o.vendorId));
    const persistedParentOrders = pOrders.filter(
      (o: any) => !o.vendorId && o.orderNumber && Array.isArray(o.items)
    );
    mergeById(dbStore.orders as any[], persistedParentOrders);
    dbStore.orders.sort(
      (a: any, b: any) =>
        new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
    );
    mergeById(vendorReturns, pReturns);
    mergeById(vendorSettlements, pSettlements);
    mergeById(vendorSupportTickets, pTickets);
    mergeById(vendorPromotions, pPromotions);
    mergeById(vendorReviews, pReviews);
    mergeById(vendorInvoices, pInvoices);
    mergeById(dbStore.shipments, pShipments);

    gstInvoiceService.registerStores(
      (vendorId: string) => vendorRecords.get(vendorId),
      () => vendorInvoices
    );

    fulfilmentLifecycleService.registerStores({
      getVendorOrders: () => vendorOrders,
      getVendorProducts: () => vendorProducts,
      getVendorRecords: () => vendorRecords,
      getVendorWarehouses: () => vendorWarehouses,
      getVendorInvoices: () => vendorInvoices,
      releaseStockForVendorOrder: async (vo, reason) => {
        const custOrder = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber);
        await orderSyncService.releaseVendorOrderSplitStock(vo, custOrder, reason);
      },
      ensureFinancials: async (vo, masterOrder) => {
        await orderSyncService.ensureDeliveredFinancials(vo, masterOrder);
      },
    });

    taxonomyService.migrateLegacyCatalogRecords(vendorProducts);

    await syncAllVendorWarehousesIdempotent({ persist: false });

    for (const vp of vendorProducts) {
      syncVendorProductToCustomerCatalog(vp);
    }
  }

  // ==========================================
  // 1. AUTHENTICATION & SECURITY
  // ==========================================

  @Post('auth/send-otp')
  async sendOtp(
    @Body() body: { identifier: string; type: 'REGISTRATION_EMAIL' | 'REGISTRATION_MOBILE' | 'LOGIN' | 'PASSWORD_RESET' }
  ) {
    const { identifier, type } = body;
    if (!identifier || !type) {
      throw new BadRequestException('Identifier (email or mobile) and verification type are required.');
    }

    let normalized = String(identifier).trim();

    if (type === 'REGISTRATION_EMAIL') {
      const emailCheck = validateEmail(normalized);
      if (!emailCheck.isValid) {
        throw new BadRequestException({
          message: emailCheck.error || 'Please enter a valid business email address.',
          errors: { email: emailCheck.error || 'Please enter a valid business email address.' }
        });
      }
      normalized = emailCheck.normalized || normalized.toLowerCase();
    } else if (type === 'REGISTRATION_MOBILE') {
      const phoneCheck = validateIndianMobile(normalized);
      if (!phoneCheck.isValid) {
        throw new BadRequestException({
          message: phoneCheck.error || 'Enter a valid 10-digit mobile number starting with 6–9.',
          errors: { phone: phoneCheck.error || 'Enter a valid 10-digit mobile number starting with 6–9.' }
        });
      }
      normalized = phoneCheck.normalized || normalized;
    } else if (type === 'LOGIN' || type === 'PASSWORD_RESET') {
      const identCheck = validateIdentifier(normalized);
      if (!identCheck.isValid) {
        throw new BadRequestException(identCheck.error || 'Enter a valid business email or 10-digit mobile number.');
      }
      normalized = identCheck.normalized || normalized.toLowerCase();
    }

    const clean = normalized.toLowerCase();

    // For LOGIN or PASSWORD_RESET, verify that vendor exists
    if (type === 'LOGIN' || type === 'PASSWORD_RESET') {
      const vendor = findVendorByIdentifier(clean);
      if (!vendor) {
        throw new NotFoundException(`No registered vendor account found for "${identifier}".`);
      }
      if (vendor.status === 'SUSPENDED') {
        throw new HttpException(
          {
            success: false,
            message: 'This vendor account is suspended. Please contact Buildora Compliance Support.',
            status: 'SUSPENDED'
          },
          HttpStatus.FORBIDDEN
        );
      }
      vendorSecurityService.checkLoginLockout(clean);
    }

    // For registration email/phone, check if already in use
    if (type === 'REGISTRATION_EMAIL' || type === 'REGISTRATION_MOBILE') {
      const existing = findVendorByIdentifier(clean);
      if (existing && existing.status !== 'DRAFT') {
        throw new BadRequestException(
          `An account with this ${type === 'REGISTRATION_EMAIL' ? 'email' : 'mobile number'} already exists. Please sign in instead.`
        );
      }
    }

    const result = vendorSecurityService.generateAndStoreOtp(clean, type);

    let delivery: { delivered: boolean; provider: string; reason?: string } = {
      delivered: false,
      provider: 'DEV_CONSOLE'
    };

    if (type === 'REGISTRATION_EMAIL' || (type === 'PASSWORD_RESET' && clean.includes('@'))) {
      delivery = await vendorNotificationService.sendOtpEmail(clean, result.otpForDelivery);
    } else if (type === 'REGISTRATION_MOBILE' || (type === 'PASSWORD_RESET' && !clean.includes('@')) || type === 'LOGIN') {
      if (clean.includes('@')) {
        delivery = await vendorNotificationService.sendOtpEmail(clean, result.otpForDelivery);
      } else {
        delivery = await vendorNotificationService.sendOtpSms(clean, result.otpForDelivery);
      }
    }

    const devOtpHint =
      result.devOtpHint || (delivery.provider === 'DUMMY_OTP' ? result.otpForDelivery : undefined);

    return {
      success: true,
      message: result.message,
      cooldownSeconds: result.cooldownSeconds,
      deliveryProvider: delivery.provider,
      ...(devOtpHint ? { devOtpHint } : {})
    };
  }

  @Post('auth/verify-otp')
  verifyOtp(
    @Body() body: { identifier: string; type: 'REGISTRATION_EMAIL' | 'REGISTRATION_MOBILE' | 'LOGIN' | 'PASSWORD_RESET'; otp: string }
  ) {
    const { identifier, type, otp } = body;
    if (!identifier || !type || !otp) {
      throw new BadRequestException('Identifier, verification type, and OTP code are required.');
    }

    if (type === 'REGISTRATION_EMAIL') {
      const emailCheck = validateEmail(identifier);
      if (!emailCheck.isValid) {
        throw new BadRequestException(emailCheck.error || 'Enter a valid business email address.');
      }
    } else if (type === 'REGISTRATION_MOBILE') {
      const phoneCheck = validateIndianMobile(identifier);
      if (!phoneCheck.isValid) {
        throw new BadRequestException(phoneCheck.error || 'Enter a valid 10-digit mobile number starting with 6–9.');
      }
    }

    if (!/^\d{6}$/.test(String(otp).trim())) {
      throw new BadRequestException('Verification code must be exactly 6 digits.');
    }

    const isValid = vendorSecurityService.verifyOtp(identifier, type, otp);
    return {
      success: true,
      message: 'Verification code verified successfully.',
      isVerified: isValid
    };
  }

  private async resolveVendorForAuth(cleanIdentifier: string): Promise<BackendVendorRecord | undefined> {
    let vendor = findVendorByIdentifier(cleanIdentifier);
    if (vendor) return vendor;

    if (databaseService.isConfiguredAndUnreachable()) {
      await databaseService.ensureConnected();
      if (vendorPersistenceService.isDbConnected()) {
        await vendorPersistenceService.loadAllVendorsIntoMap(vendorRecords);
        vendor = findVendorByIdentifier(cleanIdentifier);
        if (vendor) return vendor;
      }
    }

    if (vendorPersistenceService.isDbConnected()) {
      const fromDb = await vendorPersistenceService.loadVendorByIdentifier(cleanIdentifier, vendorRecords);
      if (fromDb) return fromDb as BackendVendorRecord;
    }

    return undefined;
  }

  @Post('auth/login')
  async login(@Body() body: { identifier: string; password?: string; rememberMe?: boolean }) {
    const { identifier, password } = body;
    if (!identifier || !password) {
      throw new BadRequestException('Registered email/mobile and password are required.');
    }

    const identCheck = validateIdentifier(identifier);
    if (!identCheck.isValid) {
      throw new BadRequestException(identCheck.error || 'Please enter a valid registered email or 10-digit mobile number.');
    }

    const clean = identifier.trim().toLowerCase();

    // 1. Resolve vendor from memory or MongoDB (without counting DB/unregistered errors against lockout)
    const vendor = await this.resolveVendorForAuth(clean);
    if (!vendor) {
      if (databaseService.isConfiguredAndUnreachable()) {
        throw new ServiceUnavailableException({
          success: false,
          code: 'DATABASE_UNREACHABLE',
          message: 'Database connection failed while verifying your vendor account. Please retry shortly or contact support.',
        });
      }
      throw new UnauthorizedException({
        success: false,
        code: 'ACCOUNT_NOT_REGISTERED',
        message: 'No registered vendor account found for this email or mobile number. Please verify your email/mobile or register as a vendor partner.',
      });
    }

    // 2. Enforce account lockout (only for existing accounts, syncing persisted lockouts)
    vendorSecurityService.checkLoginLockout(clean, vendor);

    // 3. Require password setup if none exists
    if (!vendor.passwordHash) {
      throw new UnauthorizedException({
        success: false,
        code: 'PASSWORD_RESET_REQUIRED',
        message: 'Password setup is required for this vendor account. Please click Forgot Password to set a new password.',
      });
    }

    // 4. Verify password hash using PBKDF2
    const passwordMatch = vendorSecurityService.verifyPassword(password, vendor.passwordHash);
    if (!passwordMatch) {
      const lockResult = vendorSecurityService.recordFailedLogin(clean, vendor);
      await vendorPersistenceService.saveVendorRecord(vendor);
      if (lockResult.isLocked) {
        throw new HttpException(
          {
            success: false,
            code: 'ACCOUNT_LOCKED',
            isLocked: true,
            minutesRemaining: lockResult.minutesRemaining || 15,
            message: 'Account is temporarily locked due to 5 consecutive failed login attempts. Please try again after 15 minutes or reset your password.',
          },
          HttpStatus.TOO_MANY_REQUESTS
        );
      }
      throw new UnauthorizedException({
        success: false,
        code: 'INVALID_CREDENTIALS',
        remainingAttempts: lockResult.remainingAttempts,
        message: `Invalid password. ${lockResult.remainingAttempts} attempt(s) remaining before temporary 15-minute lockout.`,
      });
    }

    // 5. Successful login: clear failed attempts and persist cleared state
    vendorSecurityService.clearLoginAttempts(clean, vendor);

    // 6. Generate secure JWT tokens
    const tokens = vendorSecurityService.generateTokens(vendor.id, vendor.email);
    vendor.refreshToken = tokens.refreshToken;
    await vendorPersistenceService.saveVendorRecord(vendor);
    const redirectTo = getVendorRedirectUrl(vendor.status, vendor.applicationId);

    return {
      success: true,
      message: `Welcome back, ${vendor.storeName || vendor.name}!`,
      token: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
      status: vendor.status,
      redirectTo,
      vendor: serializeVendorProfile(vendor)
    };
  }

  @Post('auth/login-otp')
  async loginWithOtp(@Body() body: { identifier: string; otp: string }) {
    const { identifier, otp } = body;
    if (!identifier || !otp) {
      throw new BadRequestException('Identifier and OTP code are required.');
    }

    const identCheck = validateIdentifier(identifier);
    if (!identCheck.isValid) {
      throw new BadRequestException(identCheck.error || 'Please enter a valid registered email or 10-digit mobile number.');
    }

    if (!/^\d{6}$/.test(otp.trim())) {
      throw new BadRequestException('Verification code must be exactly 6 digits.');
    }

    const clean = identifier.trim().toLowerCase();
    const vendor = await this.resolveVendorForAuth(clean);
    if (!vendor) {
      if (databaseService.isConfiguredAndUnreachable()) {
        throw new ServiceUnavailableException({
          success: false,
          code: 'DATABASE_UNREACHABLE',
          message: 'Database connection failed while verifying your vendor account.',
        });
      }
      throw new NotFoundException(`No registered vendor account found for "${identifier}".`);
    }
    vendorSecurityService.checkLoginLockout(clean, vendor);

    // Verify OTP
    vendorSecurityService.verifyOtp(clean, 'LOGIN', otp);
    vendorSecurityService.consumeOtp(clean, 'LOGIN');
    vendorSecurityService.clearLoginAttempts(clean, vendor);

    const tokens = vendorSecurityService.generateTokens(vendor.id, vendor.email);
    vendor.refreshToken = tokens.refreshToken;
    await vendorPersistenceService.saveVendorRecord(vendor);
    const redirectTo = getVendorRedirectUrl(vendor.status, vendor.applicationId);

    return {
      success: true,
      message: `Signed in successfully with verified mobile code.`,
      token: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
      status: vendor.status,
      redirectTo,
      vendor: serializeVendorProfile(vendor)
    };
  }

  @Post('auth/forgot-password/send-otp')
  async forgotPasswordSendOtp(@Body() body: { identifier: string }) {
    const { identifier } = body;
    if (!identifier) {
      throw new BadRequestException('Registered business email or mobile number is required.');
    }

    const identCheck = validateIdentifier(identifier);
    if (!identCheck.isValid) {
      throw new BadRequestException(identCheck.error || 'Please enter a valid registered email or 10-digit mobile number.');
    }

    const clean = identifier.trim().toLowerCase();
    const vendor = await this.resolveVendorForAuth(clean);
    if (!vendor) {
      if (databaseService.isConfiguredAndUnreachable()) {
        throw new ServiceUnavailableException({
          success: false,
          code: 'DATABASE_UNREACHABLE',
          message: 'Database connection failed while looking up your vendor account.',
        });
      }
      throw new NotFoundException(`No registered vendor account found for "${identifier}".`);
    }

    const result = vendorSecurityService.generateAndStoreOtp(clean, 'PASSWORD_RESET');
    const providerStatus = vendorNotificationService.getOtpProviderStatus();
    const exposeDummy = !providerStatus.emailConfigured && !providerStatus.smsConfigured;
    const devOtpHint = result.devOtpHint || (exposeDummy ? result.otpForDelivery : undefined);
    return {
      ...result,
      ...(devOtpHint ? { devOtpHint } : {})
    };
  }

  @Post('auth/forgot-password/reset')
  async forgotPasswordReset(
    @Body() body: { identifier: string; otp: string; newPassword: string; confirmPassword: string }
  ) {
    const { identifier, otp, newPassword, confirmPassword } = body;
    if (!identifier || !otp || !newPassword || !confirmPassword) {
      throw new BadRequestException('Identifier, OTP code, new password, and confirmation are required.');
    }

    const identCheck = validateIdentifier(identifier);
    if (!identCheck.isValid) {
      throw new BadRequestException(identCheck.error || 'Please enter a valid registered email or 10-digit mobile number.');
    }

    if (!/^\d{6}$/.test(otp.trim())) {
      throw new BadRequestException('Verification code must be exactly 6 digits.');
    }

    const passCheck = validatePassword(newPassword);
    if (!passCheck.isValid) {
      throw new BadRequestException(passCheck.error || 'Password does not meet security requirements.');
    }

    const confirmCheck = validateConfirmPassword(newPassword, confirmPassword);
    if (!confirmCheck.isValid) {
      throw new BadRequestException(confirmCheck.error || 'New password and confirm password do not match.');
    }

    const clean = identifier.trim().toLowerCase();
    const vendor = await this.resolveVendorForAuth(clean);
    if (!vendor) {
      if (databaseService.isConfiguredAndUnreachable()) {
        throw new ServiceUnavailableException({
          success: false,
          code: 'DATABASE_UNREACHABLE',
          message: 'Database connection failed while resetting your password.',
        });
      }
      throw new NotFoundException(`Vendor account not found for "${identifier}".`);
    }

    // 1. Verify OTP code
    vendorSecurityService.verifyOtp(clean, 'PASSWORD_RESET', otp);

    // 2. Validate password complexity
    const strength = vendorSecurityService.validatePasswordStrength(newPassword);
    if (!strength.isValid) {
      throw new BadRequestException(strength.message);
    }

    // 3. Update password hash
    vendor.passwordHash = vendorSecurityService.hashPassword(newPassword);
    vendor.failedLoginAttempts = 0;
    vendor.lockedUntil = 0;
    vendor.updatedAt = new Date().toISOString();

    // 4. Invalidate single-use OTP & clear lockout
    vendorSecurityService.consumeOtp(clean, 'PASSWORD_RESET');
    vendorSecurityService.clearLoginAttempts(clean, vendor);

    // 5. Audit log & persist to MongoDB
    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: 'PASSWORD_RESET',
      performedBy: vendor.email,
      performedAt: new Date().toISOString(),
      details: 'Password was successfully reset using verified OTP code.'
    });

    await vendorPersistenceService.saveVendorRecord(vendor);

    vendorNotificationService.notify(
      vendor.id,
      'PASSWORD_RESET',
      'Password Reset Successful',
      'Your vendor portal password has been successfully reset. If you did not perform this action, please alert Buildora Security immediately.',
      '/login',
      { email: vendor.email, phone: vendor.phone }
    );

    return {
      success: true,
      message: 'Password reset successfully. You can now sign in with your new password.'
    };
  }

  @Get('auth/me')
  async getProfile(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    return {
      success: true,
      status: vendor.status,
      redirectTo: getVendorRedirectUrl(vendor.status, vendor.applicationId),
      vendor: serializeVendorProfile(vendor)
    };
  }

  @Post('auth/refresh')
  async refreshSession(
    @Body() body: { refreshToken?: string },
    @Headers('x-refresh-token') headerRefreshToken?: string
  ) {
    const incomingToken = (body?.refreshToken || headerRefreshToken || '').trim();
    if (!incomingToken) {
      throw new UnauthorizedException('Refresh token is required.');
    }

    let matched: BackendVendorRecord | undefined;
    for (const v of vendorRecords.values()) {
      if (v.refreshToken && v.refreshToken === incomingToken) {
        matched = v;
        break;
      }
    }

    if (!matched) {
      const fromDb = await vendorPersistenceService.loadVendorByRefreshToken(incomingToken, vendorRecords);
      if (fromDb) {
        matched = fromDb as BackendVendorRecord;
      }
    }

    if (!matched) {
      throw new UnauthorizedException('Invalid or expired refresh token. Please sign in again.');
    }

    const tokens = vendorSecurityService.generateTokens(matched.id, matched.email);
    matched.refreshToken = tokens.refreshToken;
    matched.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(matched);

    return {
      success: true,
      token: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
      status: matched.status,
      redirectTo: getVendorRedirectUrl(matched.status, matched.applicationId),
      vendor: serializeVendorProfile(matched)
    };
  }

  @Post('auth/logout')
  async logout(@Headers('authorization') authHeader?: string) {
    const vendor = getAuthenticatedVendor(authHeader);
    if (vendor) {
      vendor.refreshToken = undefined;
      await vendorPersistenceService.saveVendorRecord(vendor);
    }
    return {
      success: true,
      message: 'Vendor logged out successfully'
    };
  }

  // ==========================================
  // 2. VENDOR REGISTRATION WIZARD (STEPS 1 TO 5)
  // ==========================================

  @Post('registration/step1')
  async registrationStep1(
    @Body()
    body: {
      ownerName: string;
      email: string;
      phone: string;
      password: string;
      confirmPassword: string;
    }
  ) {
    const { ownerName, email, phone, password, confirmPassword } = body;

    const step1Check = validateVendorStep1({ ownerName, email, phone, password, confirmPassword });
    if (!step1Check.isValid) {
      const firstError = Object.values(step1Check.errors)[0] || 'Invalid account registration details.';
      throw new BadRequestException({
        message: firstError,
        errors: step1Check.errors
      });
    }

    const cleanEmail = email.trim().toLowerCase();
    const cleanPhone = phone.trim();

    // Check duplicate email or phone among active/submitted vendors
    const existingEmail = findVendorByIdentifier(cleanEmail);
    if (existingEmail && existingEmail.status !== 'DRAFT') {
      throw new BadRequestException({
        message: 'This business email is already registered with another vendor partner.',
        errors: { email: 'This business email is already registered with another vendor partner.' }
      });
    }

    const existingPhone = findVendorByIdentifier(cleanPhone);
    if (existingPhone && existingPhone.status !== 'DRAFT') {
      throw new BadRequestException({
        message: 'This mobile number is already registered with another vendor partner.',
        errors: { phone: 'This mobile number is already registered with another vendor partner.' }
      });
    }

    // Create or update DRAFT vendor record
    const draftId = existingEmail?.id || `vnd-reg-${Date.now()}`;
    const cleanOwnerName = ownerName.trim();
    const newDraft: BackendVendorRecord = {
      id: draftId,
      tenantId: DEFAULT_TENANT_ID,
      status: 'DRAFT',
      rating: 0,
      productCount: 0,
      orderCount: 0,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      storeName: '',
      name: cleanOwnerName,
      email: cleanEmail,
      phone: cleanPhone,
      passwordHash: vendorSecurityService.hashPassword(password),
      failedLoginAttempts: 0,
      lockedUntil: 0,
      isEmailVerified: true,
      isPhoneVerified: true,
      registrationStep: 2,
      businessInfo: {
        businessName: '',
        contactPerson: cleanOwnerName,
        phone: cleanPhone,
        email: cleanEmail,
        businessType: 'PROPRIETORSHIP',
        address: {
          building: '',
          street: '',
          area: '',
          city: '',
          state: '',
          pincode: '',
          country: 'India'
        },
        bankDetails: {
          accountHolderName: '',
          bankName: '',
          accountNumber: '',
          ifsc: '',
          branch: '',
          isVerified: false
        },
        categories: [],
        storeName: ''
      },
      warehouses: [],
      kycDocuments: [],
      auditLogs: [
        {
          id: `audit-${Date.now()}`,
          action: 'DRAFT_ACCOUNT_CREATED',
          performedBy: ownerName,
          performedAt: new Date().toISOString(),
          details: 'Account credentials and contact verification initiated.'
        }
      ]
    };

    const tokens = vendorSecurityService.generateTokens(newDraft.id, newDraft.email);
    newDraft.refreshToken = tokens.refreshToken;
    vendorRecords.set(draftId, newDraft);
    await vendorPersistenceService.saveVendorRecord(newDraft);

    return {
      success: true,
      message: 'Account credentials registered. Please proceed to Step 2: Business Information.',
      vendorId: newDraft.id,
      step: 2,
      token: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
      vendor: serializeVendorProfile(newDraft)
    };
  }

  @Put('registration/save-draft')
  async saveRegistrationDraft(
    @Body() body: { vendorId?: string; wizardData: Partial<VendorRegistrationWizardData>; currentStep: number },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = body.vendorId ? vendorRecords.get(body.vendorId) : getVendorFromAuthHeader(authHeader);
    if (!vendor) {
      throw new NotFoundException('Vendor registration session not found.');
    }

    const { wizardData, currentStep } = body;

    // Validate any populated fields before persisting draft to prevent malformed data in MongoDB
    if (wizardData) {
      const draftErrors: Record<string, string> = {};
      if (wizardData.ownerName) {
        const res = validateName(wizardData.ownerName, 'Owner / Authorized Person Full Name');
        if (!res.isValid && res.error) draftErrors.ownerName = res.error;
      }
      if (wizardData.email) {
        const res = validateEmail(wizardData.email);
        if (!res.isValid && res.error) draftErrors.email = res.error;
      }
      if (wizardData.phone) {
        const res = validateIndianMobile(wizardData.phone);
        if (!res.isValid && res.error) draftErrors.phone = res.error;
      }
      if (wizardData.legalBusinessName) {
        const res = validateLegalBusinessName(wizardData.legalBusinessName);
        if (!res.isValid && res.error) draftErrors.legalBusinessName = res.error;
      }
      if (wizardData.storeName) {
        const res = validateStoreName(wizardData.storeName);
        if (!res.isValid && res.error) draftErrors.storeName = res.error;
      }
      if (wizardData.businessType) {
        const res = validateBusinessType(wizardData.businessType);
        if (!res.isValid && res.error) draftErrors.businessType = res.error;
      }
      if (wizardData.businessRegistrationType) {
        const res = validateBusinessRegistrationType(wizardData.businessRegistrationType);
        if (!res.isValid && res.error) draftErrors.businessRegistrationType = res.error;
      }
      if (wizardData.yearOfEstablishment) {
        const res = validateYearOfEstablishment(wizardData.yearOfEstablishment);
        if (!res.isValid && res.error) draftErrors.yearOfEstablishment = res.error;
      }
      if (wizardData.website) {
        const res = validateWebsite(wizardData.website);
        if (!res.isValid && res.error) draftErrors.website = res.error;
      }
      if (wizardData.description) {
        const res = validateBusinessDescription(wizardData.description);
        if (!res.isValid && res.error) draftErrors.description = res.error;
      }
      if (wizardData.pincode) {
        const res = validatePincode(wizardData.pincode);
        if (!res.isValid && res.error) draftErrors.pincode = res.error;
      }
      if (wizardData.state) {
        const res = validateCityOrState(wizardData.state, 'State');
        if (!res.isValid && res.error) draftErrors.state = res.error;
      }
      if (wizardData.city) {
        const res = validateCityOrState(wizardData.city, 'City / Region');
        if (!res.isValid && res.error) draftErrors.city = res.error;
      }
      if (wizardData.completeAddress) {
        const res = validateAddress(wizardData.completeAddress);
        if (!res.isValid && res.error) draftErrors.completeAddress = res.error;
      }
      if (wizardData.aadhaarNumber) {
        const res = validateAadhaar(wizardData.aadhaarNumber);
        if (!res.isValid && res.error) draftErrors.aadhaarNumber = res.error;
      }
      if (wizardData.gstStatus) {
        const gs = String(wizardData.gstStatus).trim().toUpperCase();
        if (!ALLOWED_GST_STATUSES.includes(gs as any)) {
          draftErrors.gstStatus = 'Please select a valid GST Registration Status.';
        }
      }
      if (wizardData.gstin && (!wizardData.gstStatus || wizardData.gstStatus === 'REGISTERED')) {
        const res = validateGSTIN(wizardData.gstin);
        if (!res.isValid && res.error) draftErrors.gstin = res.error;
      }
      if (wizardData.gstStatus === 'APPLIED' && wizardData.gstApplicationNumber) {
        const res = validateApplicationReference(
          wizardData.gstApplicationNumber,
          'GST Application / ARN Reference Number'
        );
        if (!res.isValid && res.error) draftErrors.gstApplicationNumber = res.error;
      }
      if (wizardData.pan) {
        const res = validatePAN(wizardData.pan);
        if (!res.isValid && res.error) draftErrors.pan = res.error;
      }
      if (wizardData.msmeStatus) {
        const ms = String(wizardData.msmeStatus).trim().toUpperCase();
        if (!ALLOWED_MSME_STATUSES.includes(ms as any)) {
          draftErrors.msmeStatus = 'Please select a valid MSME Status.';
        }
      }
      if (wizardData.udyamNumber && wizardData.msmeStatus === 'REGISTERED') {
        const res = validateUdyamNumber(wizardData.udyamNumber);
        if (!res.isValid && res.error) draftErrors.udyamNumber = res.error;
      }
      if (wizardData.msmeStatus === 'APPLIED' && wizardData.msmeApplicationNumber) {
        const res = validateApplicationReference(
          wizardData.msmeApplicationNumber,
          'MSME Application Reference Number'
        );
        if (!res.isValid && res.error) draftErrors.msmeApplicationNumber = res.error;
      }
      if (wizardData.bankDetails) {
        if (wizardData.bankDetails.accountHolderName) {
          const res = validateName(wizardData.bankDetails.accountHolderName, 'Account Beneficiary Name');
          if (!res.isValid && res.error) draftErrors.accountHolderName = res.error;
        }
        if (wizardData.bankDetails.bankName) {
          const res = validateBankName(wizardData.bankDetails.bankName);
          if (!res.isValid && res.error) draftErrors.bankName = res.error;
        }
        if (wizardData.bankDetails.accountNumber) {
          const res = validateBankAccount(wizardData.bankDetails.accountNumber);
          if (!res.isValid && res.error) draftErrors.accountNumber = res.error;
        }
        if (wizardData.bankDetails.ifsc) {
          const res = validateIFSC(wizardData.bankDetails.ifsc);
          if (!res.isValid && res.error) draftErrors.ifsc = res.error;
        }
        if (wizardData.bankDetails.accountType) {
          const res = validateBankAccountType(wizardData.bankDetails.accountType);
          if (!res.isValid && res.error) draftErrors.accountType = res.error;
        }
      }

      if (Object.keys(draftErrors).length > 0) {
        const firstError = Object.values(draftErrors)[0];
        throw new BadRequestException({
          message: firstError,
          errors: draftErrors
        });
      }
    }

    vendor.registrationStep = currentStep || vendor.registrationStep || 2;
    vendor.updatedAt = new Date().toISOString();

    if (wizardData) {
      vendor.registrationData = {
        ...(vendor.registrationData || {}),
        ...wizardData
      };

      if (wizardData.legalBusinessName) vendor.businessInfo.businessName = wizardData.legalBusinessName;
      if (wizardData.ownerName) {
        vendor.name = wizardData.ownerName.trim();
        vendor.businessInfo.contactPerson = wizardData.ownerName.trim();
      }
      if (wizardData.storeName) {
        vendor.storeName = wizardData.storeName;
        vendor.businessInfo.storeName = wizardData.storeName;
      }
      if (wizardData.businessType) vendor.businessInfo.businessType = wizardData.businessType as any;
      if (wizardData.businessRegistrationType) {
        vendor.businessInfo.businessRegistrationType = wizardData.businessRegistrationType;
      }
      if (wizardData.yearOfEstablishment !== undefined) {
        vendor.businessInfo.yearOfEstablishment = wizardData.yearOfEstablishment;
      }
      if (wizardData.website !== undefined) {
        vendor.businessInfo.website = wizardData.website;
      }
      if (wizardData.description !== undefined) vendor.businessInfo.description = wizardData.description;
      if (wizardData.logoUrl !== undefined) {
        vendor.logoUrl = wizardData.logoUrl || undefined;
        vendor.businessInfo.logo = wizardData.logoUrl || undefined;
      }
      if (wizardData.logoMetadata !== undefined) {
        vendor.logoMetadata = wizardData.logoMetadata || undefined;
        vendor.businessInfo.logoMetadata = wizardData.logoMetadata || undefined;
      }
      const gstStatus = (
        wizardData.gstStatus ||
        (vendor as any).gstStatus ||
        (wizardData.gstin ? 'REGISTERED' : 'NOT_REGISTERED')
      ) as VendorRegistrationWizardData['gstStatus'];
      const cleanGstin =
        gstStatus === 'REGISTERED' && wizardData.gstin
          ? wizardData.gstin.trim().toUpperCase()
          : gstStatus === 'REGISTERED'
            ? vendor.businessInfo?.gstin || ''
            : '';
      const cleanGstAppNo =
        gstStatus === 'APPLIED' && wizardData.gstApplicationNumber
          ? wizardData.gstApplicationNumber.trim().toUpperCase()
          : gstStatus === 'APPLIED'
            ? (vendor as any).gstApplicationNumber || ''
            : '';

      const msmeStatus = (
        wizardData.msmeStatus ||
        (vendor as any).msmeStatus ||
        (wizardData.udyamNumber ? 'REGISTERED' : 'NOT_REGISTERED')
      ) as VendorRegistrationWizardData['msmeStatus'];
      const cleanUdyam =
        msmeStatus === 'REGISTERED' && wizardData.udyamNumber
          ? wizardData.udyamNumber.trim().toUpperCase()
          : msmeStatus === 'REGISTERED'
            ? (vendor as any).udyamNumber || ''
            : '';
      const cleanMsmeAppNo =
        msmeStatus === 'APPLIED' && wizardData.msmeApplicationNumber
          ? wizardData.msmeApplicationNumber.trim().toUpperCase()
          : msmeStatus === 'APPLIED'
            ? (vendor as any).msmeApplicationNumber || ''
            : '';

      const cleanAadhaar = wizardData.aadhaarNumber
        ? String(wizardData.aadhaarNumber).replace(/[\s-]+/g, '').trim()
        : vendorSecurityService.decryptSensitive((vendor as any).aadhaarNumber || '');
      const cleanPan = wizardData.pan
        ? wizardData.pan.trim().toUpperCase()
        : vendorSecurityService.decryptSensitive(vendor.businessInfo?.pan || '');

      (vendor as any).gstStatus = gstStatus;
      vendor.businessInfo.gstStatus = gstStatus;
      vendor.businessInfo.gstin = cleanGstin || undefined;
      (vendor as any).gstApplicationNumber = cleanGstAppNo || undefined;
      vendor.businessInfo.gstApplicationNumber = cleanGstAppNo || undefined;

      (vendor as any).msmeStatus = msmeStatus;
      vendor.businessInfo.msmeStatus = msmeStatus;
      (vendor as any).udyamNumber = cleanUdyam || undefined;
      vendor.businessInfo.udyamNumber = cleanUdyam || undefined;
      (vendor as any).msmeApplicationNumber = cleanMsmeAppNo || undefined;
      vendor.businessInfo.msmeApplicationNumber = cleanMsmeAppNo || undefined;

      if (cleanAadhaar) {
        const encAadhaar = vendorSecurityService.encryptSensitive(cleanAadhaar);
        const maskedAadhaarVal = maskAadhaar(cleanAadhaar);
        (vendor as any).aadhaarNumber = encAadhaar;
        (vendor as any).aadhaarMasked = maskedAadhaarVal;
        vendor.businessInfo.aadhaarNumber = encAadhaar;
        vendor.businessInfo.aadhaarMasked = maskedAadhaarVal;
      }
      if (cleanPan) {
        const encPan = vendorSecurityService.encryptSensitive(cleanPan);
        const maskedPanVal = maskPan(cleanPan);
        vendor.businessInfo.pan = encPan;
        vendor.businessInfo.panMasked = maskedPanVal;
        (vendor as any).panMasked = maskedPanVal;
      }

      if (vendor.registrationData) {
        vendor.registrationData.gstStatus = gstStatus;
        vendor.registrationData.gstin = cleanGstin || undefined;
        vendor.registrationData.gstApplicationNumber = cleanGstAppNo || undefined;
        vendor.registrationData.msmeStatus = msmeStatus;
        vendor.registrationData.udyamNumber = cleanUdyam || undefined;
        vendor.registrationData.msmeApplicationNumber = cleanMsmeAppNo || undefined;
        if (cleanAadhaar) {
          vendor.registrationData.aadhaarNumber = vendorSecurityService.encryptSensitive(cleanAadhaar);
        }
        if (cleanPan) {
          vendor.registrationData.pan = vendorSecurityService.encryptSensitive(cleanPan);
        }
      }

      if (
        wizardData.pincode ||
        wizardData.city ||
        wizardData.district ||
        wizardData.state ||
        wizardData.country ||
        wizardData.area ||
        wizardData.completeAddress
      ) {
        const nextArea = wizardData.area !== undefined ? String(wizardData.area).trim() : vendor.businessInfo.address?.area;
        const incomingStreet = (wizardData as any).street !== undefined ? String((wizardData as any).street).trim() : undefined;
        const existingStreet = String(vendor.businessInfo.address?.street || '').trim();
        const nextStreet =
          incomingStreet !== undefined
            ? incomingStreet
            : existingStreet && (!nextArea || existingStreet.toLowerCase() !== nextArea.toLowerCase())
              ? existingStreet
              : '';
        vendor.businessInfo.address = {
          ...vendor.businessInfo.address,
          ...(wizardData.completeAddress ? { building: String(wizardData.completeAddress).trim() } : {}),
          street: nextStreet,
          ...(nextArea ? { area: nextArea } : {}),
          ...(wizardData.district ? { district: String(wizardData.district).trim() } : {}),
          ...(wizardData.city ? { city: String(wizardData.city).trim() } : {}),
          ...(wizardData.state ? { state: String(wizardData.state).trim() } : {}),
          ...(wizardData.pincode ? { pincode: String(wizardData.pincode).trim() } : {}),
          country: wizardData.country || vendor.businessInfo.address?.country || 'India'
        };
      }
      const cleanBankAcc = wizardData.bankDetails?.accountNumber
        ? String(wizardData.bankDetails.accountNumber).replace(/\D/g, '')
        : vendorSecurityService.decryptSensitive(vendor.businessInfo?.bankDetails?.accountNumber || '');
      if (wizardData.bankDetails) {
        const encAcc = cleanBankAcc ? vendorSecurityService.encryptSensitive(cleanBankAcc) : '';
        const maskedAcc = cleanBankAcc ? maskBankAccount(cleanBankAcc) : '';
        vendor.businessInfo.bankDetails = {
          accountHolderName: wizardData.bankDetails.accountHolderName || '',
          bankName: wizardData.bankDetails.bankName || '',
          accountNumber: encAcc,
          accountNumberMasked: maskedAcc,
          ifsc: (wizardData.bankDetails.ifsc || '').trim().toUpperCase(),
          accountType: wizardData.bankDetails.accountType || 'CURRENT',
          branch: wizardData.bankDetails.bankName || 'Main Branch',
          isVerified: false,
          verificationStatus: 'PENDING'
        };
        if (vendor.registrationData?.bankDetails) {
          vendor.registrationData.bankDetails = {
            ...vendor.registrationData.bankDetails,
            accountNumber: encAcc,
            isVerified: false,
            verificationStatus: 'PENDING'
          };
        }
      }
      if (wizardData.productCategories) {
        vendor.businessInfo.categories = wizardData.productCategories;
        vendor.categories = wizardData.productCategories;
      }
      if (wizardData.warehouses) {
        await syncVendorWarehousesForVendor(vendor, {
          incomingWarehouses: wizardData.warehouses,
          createDefaultIfEmpty: false,
          pruneUnreferencedRemoved: true,
          persist: true,
        });
      }
      if (wizardData.documents) {
        const prevDocs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
        const mergedDocs = (wizardData.documents || []).map((incoming: any) => {
          const existingSameType = prevDocs.find(
            (d) => d.type === incoming.type && d.id !== incoming.id
          );
          const mergedPrevVersions = [
            ...(Array.isArray(incoming.previousVersions) ? incoming.previousVersions : []),
            ...(existingSameType
              ? [
                ...(Array.isArray(existingSameType.previousVersions)
                  ? existingSameType.previousVersions
                  : []),
                {
                  id: existingSameType.id,
                  version: existingSameType.version,
                  fileName: existingSameType.fileName,
                  fileSize: existingSameType.fileSize,
                  mimeType: existingSameType.mimeType,
                  storageKey: existingSameType.storageKey,
                  storageProvider: existingSameType.storageProvider,
                  identificationNumber: existingSameType.identificationNumber,
                  identificationNumberMasked: existingSameType.identificationNumberMasked,
                  uploadedAt: existingSameType.uploadedAt,
                  verificationStatus: existingSameType.verificationStatus || 'PENDING',
                  rejectionReason: existingSameType.rejectionReason,
                  reviewedAt: existingSameType.reviewedAt,
                  reviewedBy: existingSameType.reviewedBy,
                  replacedAt: new Date().toISOString(),
                },
              ]
              : []),
          ].filter((v, idx, arr) => arr.findIndex((x) => x.id === v.id) === idx);

          return {
            ...incoming,
            verificationStatus: incoming.verificationStatus || 'PENDING',
            ...(mergedPrevVersions.length > 0 ? { previousVersions: mergedPrevVersions } : {}),
          };
        });
        const linkedDocs = linkIdentificationNumbersToDocuments(mergedDocs, {
          aadhaarPlain: cleanAadhaar,
          panPlain: cleanPan,
          gstStatus,
          gstin: cleanGstin,
          gstApplicationNumber: cleanGstAppNo,
          msmeStatus,
          udyamNumber: cleanUdyam,
          msmeApplicationNumber: cleanMsmeAppNo,
          bankAccountPlain: cleanBankAcc,
        });
        vendor.kycDocuments = linkedDocs;
        if (vendor.registrationData) {
          vendor.registrationData.documents = linkedDocs;
        }
        const bankProof = linkedDocs.find((d) => d.type === 'CANCELLED_CHEQUE');
        if (bankProof && vendor.businessInfo?.bankDetails) {
          vendor.businessInfo.bankDetails.proofDocumentId = bankProof.id;
          vendor.businessInfo.bankDetails.proofFileName = bankProof.fileName;
        }
        const maxDocMs = linkedDocs.reduce(
          (max: number, d: any) => Math.max(max, new Date(d.uploadedAt || 0).getTime() || 0),
          0
        );
        if (maxDocMs > 0) {
          (vendor as any).lastDocumentUploadedAt = new Date(maxDocMs).toISOString();
        }
      }
      if ((wizardData as any).district && vendor.businessInfo?.address) {
        (vendor.businessInfo.address as any).district = (wizardData as any).district;
      }
      vendor.updatedAt = new Date().toISOString();
    }

    await vendorPersistenceService.saveVendorRecord(vendor);

    return {
      success: true,
      message: 'Registration progress saved successfully.',
      currentStep: vendor.registrationStep,
      vendor: serializeVendorProfile(vendor)
    };
  }

  @Post('registration/submit')
  async submitRegistration(
    @Body() body: { vendorId?: string; wizardData?: VendorRegistrationWizardData },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = body.vendorId ? vendorRecords.get(body.vendorId) : getVendorFromAuthHeader(authHeader);
    if (!vendor) {
      throw new NotFoundException('Vendor registration draft not found.');
    }

    // Check if already submitted (duplicate submission prevention)
    if (vendor.status === 'SUBMITTED' || vendor.status === 'UNDER_REVIEW') {
      const tokens = vendorSecurityService.generateTokens(vendor.id, vendor.email);
      vendor.refreshToken = tokens.refreshToken;
      return {
        success: true,
        message: 'Your application has already been submitted and is currently under review.',
        applicationId: vendor.applicationId || `APP-BLR-2026-${vendor.id.slice(-6)}`,
        status: vendor.status,
        token: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        expiresIn: tokens.expiresIn,
        redirectTo: `/application-status/${vendor.applicationId || `APP-BLR-2026-${vendor.id.slice(-6)}`}`,
        vendor: serializeVendorProfile(vendor)
      };
    }

    const data = body.wizardData || (vendor.registrationData as VendorRegistrationWizardData);
    if (!data) {
      throw new BadRequestException('Registration wizard data is required for submission.');
    }

    // Decrypt any previously encrypted draft fields if client didn't overwrite them
    const rawDraftAadhaar = data.aadhaarNumber
      ? vendorSecurityService.decryptSensitive(data.aadhaarNumber)
      : vendorSecurityService.decryptSensitive((vendor as any).aadhaarNumber || '');
    const rawDraftPan = data.pan
      ? vendorSecurityService.decryptSensitive(data.pan)
      : vendorSecurityService.decryptSensitive(vendor.businessInfo?.pan || '');
    const rawDraftAcc = data.bankDetails?.accountNumber
      ? vendorSecurityService.decryptSensitive(data.bankDetails.accountNumber)
      : vendorSecurityService.decryptSensitive(vendor.businessInfo?.bankDetails?.accountNumber || '');

    const gstStatus = (
      data.gstStatus ||
      (vendor as any).gstStatus ||
      (data.gstin ? 'REGISTERED' : 'NOT_REGISTERED')
    ) as VendorRegistrationWizardData['gstStatus'];
    const cleanGstin =
      gstStatus === 'REGISTERED' && data.gstin ? data.gstin.trim().toUpperCase() : '';
    const cleanGstAppNo =
      gstStatus === 'APPLIED' && data.gstApplicationNumber
        ? data.gstApplicationNumber.trim().toUpperCase()
        : '';

    const msmeStatus = (
      data.msmeStatus ||
      (vendor as any).msmeStatus ||
      (data.udyamNumber ? 'REGISTERED' : 'NOT_REGISTERED')
    ) as VendorRegistrationWizardData['msmeStatus'];
    const cleanUdyam =
      msmeStatus === 'REGISTERED' && data.udyamNumber ? data.udyamNumber.trim().toUpperCase() : '';
    const cleanMsmeAppNo =
      msmeStatus === 'APPLIED' && data.msmeApplicationNumber
        ? data.msmeApplicationNumber.trim().toUpperCase()
        : '';

    // Never trust client-only flags; validate every step's fields on the backend
    const mergedValidationData = {
      ...data,
      ownerName: data.ownerName ?? vendor.name,
      email: data.email ?? vendor.email,
      phone: data.phone ?? vendor.phone,
      country: data.country || 'India',
      aadhaarNumber: rawDraftAadhaar,
      pan: rawDraftPan,
      gstStatus,
      gstin: cleanGstin || undefined,
      gstApplicationNumber: cleanGstAppNo || undefined,
      msmeStatus,
      udyamNumber: cleanUdyam || undefined,
      msmeApplicationNumber: cleanMsmeAppNo || undefined,
      bankDetails: {
        ...data.bankDetails,
        accountNumber: rawDraftAcc,
        confirmAccountNumber:
          data.bankDetails?.confirmAccountNumber !== undefined
            ? vendorSecurityService.decryptSensitive(data.bankDetails.confirmAccountNumber)
            : rawDraftAcc,
      },
    };

    const fullCheck = validateVendorRegistrationPayload(mergedValidationData);
    if (!fullCheck.isValid) {
      const firstError = Object.values(fullCheck.errors)[0] || 'Invalid registration data submitted.';
      throw new BadRequestException({
        message: firstError,
        errors: fullCheck.errors
      });
    }

    const oldStatus = vendor.status;

    // Normalize and persist
    if (!vendor.applicationId) {
      vendor.applicationId = `APP-BLR-${new Date().getFullYear()}-${Math.floor(100000 + Math.random() * 900000)}`;
    }
    const submittedIso = new Date().toISOString();
    vendor.submittedAt = submittedIso;
    (vendor as any).latestKycSubmittedAt = submittedIso;
    vendor.status = 'SUBMITTED';
    vendor.rejectionReason = undefined;
    vendor.resubmissionReason = undefined;
    vendor.updatedAt = submittedIso;
    vendor.registrationStep = 5;

    const cleanAadhaar = rawDraftAadhaar.replace(/[\s-]+/g, '').trim();
    const cleanPan = rawDraftPan.trim().toUpperCase();
    const cleanBankAcc = rawDraftAcc.replace(/\D/g, '');
    const encAadhaar = vendorSecurityService.encryptSensitive(cleanAadhaar);
    const encPan = vendorSecurityService.encryptSensitive(cleanPan);
    const encBankAcc = vendorSecurityService.encryptSensitive(cleanBankAcc);
    const maskedAadhaarVal = maskAadhaar(cleanAadhaar);
    const maskedPanVal = maskPan(cleanPan);
    const maskedBankVal = maskBankAccount(cleanBankAcc);

    (vendor as any).aadhaarNumber = encAadhaar;
    (vendor as any).aadhaarMasked = maskedAadhaarVal;
    (vendor as any).panMasked = maskedPanVal;
    (vendor as any).gstStatus = gstStatus;
    (vendor as any).gstApplicationNumber = cleanGstAppNo || undefined;
    (vendor as any).msmeStatus = msmeStatus;
    (vendor as any).udyamNumber = cleanUdyam || undefined;
    (vendor as any).msmeApplicationNumber = cleanMsmeAppNo || undefined;

    if (mergedValidationData.ownerName) vendor.name = mergedValidationData.ownerName.trim();
    if (data.storeName) vendor.storeName = data.storeName.trim();
    if (mergedValidationData.phone) vendor.phone = mergedValidationData.phone.trim();
    if (mergedValidationData.email) vendor.email = mergedValidationData.email.trim().toLowerCase();
    if (data.logoUrl !== undefined) vendor.logoUrl = data.logoUrl || undefined;
    if (data.logoMetadata !== undefined) vendor.logoMetadata = data.logoMetadata || undefined;

    const existingDocs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
    const incomingDocs = Array.isArray(data.documents) && data.documents.length > 0 ? data.documents : existingDocs;
    const mergedDocs = incomingDocs.map((incoming: any) => {
      const oldDoc = existingDocs.find((d) => d.type === incoming.type && d.id !== incoming.id);
      const history = [
        ...(Array.isArray(incoming.previousVersions) ? incoming.previousVersions : []),
        ...(oldDoc
          ? [
            ...(Array.isArray(oldDoc.previousVersions) ? oldDoc.previousVersions : []),
            {
              id: oldDoc.id,
              version: oldDoc.version,
              fileName: oldDoc.fileName,
              fileSize: oldDoc.fileSize,
              mimeType: oldDoc.mimeType,
              storageKey: oldDoc.storageKey,
              storageProvider: oldDoc.storageProvider,
              identificationNumber: oldDoc.identificationNumber,
              identificationNumberMasked: oldDoc.identificationNumberMasked,
              uploadedAt: oldDoc.uploadedAt,
              verificationStatus: oldDoc.verificationStatus || 'PENDING',
              rejectionReason: oldDoc.rejectionReason,
              reviewedAt: oldDoc.reviewedAt,
              reviewedBy: oldDoc.reviewedBy,
              replacedAt: new Date().toISOString(),
            },
          ]
          : []),
      ].filter((v, idx, arr) => arr.findIndex((x) => x.id === v.id) === idx);
      return {
        ...incoming,
        verificationStatus: incoming.verificationStatus || 'PENDING',
        ...(history.length > 0 ? { previousVersions: history } : {}),
      };
    });

    vendor.kycDocuments = linkIdentificationNumbersToDocuments(mergedDocs, {
      aadhaarPlain: cleanAadhaar,
      panPlain: cleanPan,
      gstStatus,
      gstin: cleanGstin,
      gstApplicationNumber: cleanGstAppNo,
      msmeStatus,
      udyamNumber: cleanUdyam,
      msmeApplicationNumber: cleanMsmeAppNo,
      bankAccountPlain: cleanBankAcc,
    });
    const maxDocMs = vendor.kycDocuments.reduce(
      (max: number, d: any) => Math.max(max, new Date(d.uploadedAt || 0).getTime() || 0),
      0
    );
    if (maxDocMs > 0) {
      (vendor as any).lastDocumentUploadedAt = new Date(maxDocMs).toISOString();
    }

    const bankProofDoc = vendor.kycDocuments.find((d) => d.type === 'CANCELLED_CHEQUE');

    vendor.registrationData = {
      ...data,
      ownerName: mergedValidationData.ownerName.trim(),
      email: mergedValidationData.email.trim().toLowerCase(),
      phone: mergedValidationData.phone.trim(),
      legalBusinessName: data.legalBusinessName.trim(),
      storeName: data.storeName.trim(),
      pincode: data.pincode.trim(),
      state: data.state.trim(),
      city: data.city.trim(),
      completeAddress: data.completeAddress.trim(),
      gstStatus,
      gstin: cleanGstin || undefined,
      gstApplicationNumber: cleanGstAppNo || undefined,
      pan: encPan,
      aadhaarNumber: encAadhaar,
      msmeStatus,
      udyamNumber: cleanUdyam || undefined,
      msmeApplicationNumber: cleanMsmeAppNo || undefined,
      documents: vendor.kycDocuments,
      bankDetails: {
        ...data.bankDetails,
        accountHolderName: data.bankDetails.accountHolderName.trim(),
        bankName: data.bankDetails.bankName.trim(),
        accountNumber: encBankAcc,
        ifsc: data.bankDetails.ifsc.trim().toUpperCase(),
        isVerified: false,
        verificationStatus: 'PENDING',
        proofDocumentId: bankProofDoc?.id,
        proofFileName: bankProofDoc?.fileName,
      }
    };

    vendor.businessInfo = {
      ...vendor.businessInfo,
      businessName: data.legalBusinessName.trim(),
      storeName: data.storeName.trim(),
      contactPerson: data.ownerName?.trim() || vendor.name,
      phone: vendor.phone,
      email: vendor.email,
      businessType: (data.businessType || vendor.businessInfo?.businessType || 'PRIVATE_LIMITED') as any,
      businessRegistrationType: data.businessRegistrationType || vendor.businessInfo?.businessRegistrationType,
      yearOfEstablishment: data.yearOfEstablishment || vendor.businessInfo?.yearOfEstablishment,
      website: data.website || vendor.businessInfo?.website,
      description: data.description || vendor.businessInfo?.description,
      logo: data.logoUrl || vendor.logoUrl || vendor.businessInfo?.logo,
      logoMetadata: data.logoMetadata || vendor.logoMetadata || vendor.businessInfo?.logoMetadata,
      gstStatus,
      gstin: cleanGstin || undefined,
      gstApplicationNumber: cleanGstAppNo || undefined,
      pan: encPan,
      panMasked: maskedPanVal,
      aadhaarNumber: encAadhaar,
      aadhaarMasked: maskedAadhaarVal,
      msmeStatus,
      udyamNumber: cleanUdyam || undefined,
      msmeApplicationNumber: cleanMsmeAppNo || undefined,
      categories: data.productCategories || vendor.categories || [],
      address: (() => {
        const cleanArea = String(data.area || vendor.businessInfo?.address?.area || '').trim();
        const incomingStreet = String((data as any).street || '').trim();
        const existingStreet = String(vendor.businessInfo?.address?.street || '').trim();
        const cleanStreet =
          incomingStreet ||
          (existingStreet && existingStreet.toLowerCase() !== cleanArea.toLowerCase() ? existingStreet : '');
        return {
          building: data.completeAddress.trim(),
          street: cleanStreet,
          area: cleanArea,
          district: (data as any).district || (vendor.businessInfo?.address as any)?.district || '',
          city: data.city.trim(),
          state: data.state.trim(),
          pincode: data.pincode.trim(),
          country: data.country || 'India'
        };
      })(),
      bankDetails: {
        accountHolderName: data.bankDetails.accountHolderName.trim(),
        bankName: data.bankDetails.bankName.trim(),
        accountNumber: encBankAcc,
        accountNumberMasked: maskedBankVal,
        ifsc: data.bankDetails.ifsc.trim().toUpperCase(),
        accountType: data.bankDetails.accountType || 'CURRENT',
        branch: data.bankDetails.bankName ? `${data.bankDetails.bankName.trim()} Branch` : 'Main Branch',
        isVerified: false,
        verificationStatus: 'PENDING',
        proofDocumentId: bankProofDoc?.id,
        proofFileName: bankProofDoc?.fileName,
      }
    };

    await syncVendorWarehousesForVendor(vendor, {
      incomingWarehouses: Array.isArray(data.warehouses) ? data.warehouses : vendor.warehouses || [],
      createDefaultIfEmpty: true,
      pruneUnreferencedRemoved: true,
      persist: true,
    });
    vendor.registrationData.warehouses = vendor.warehouses;

    // Record audit log
    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: oldStatus === 'RESUBMISSION_REQUIRED' ? 'APPLICATION_RESUBMITTED' : 'APPLICATION_SUBMITTED',
      performedBy: vendor.name || 'Vendor Owner',
      performedAt: new Date().toISOString(),
      details: `Vendor submitted registration with application ID ${vendor.applicationId}. Application queued for Compliance & KYC review.`,
      oldStatus,
      newStatus: 'SUBMITTED'
    });

    // Persist to MongoDB
    await vendorPersistenceService.saveVendorRecord(vendor);

    // Send notifications
    vendorNotificationService.notify(
      vendor.id,
      'APPLICATION_SUBMITTED',
      'Supplier Application Submitted',
      `Thank you for applying to BUILDORA 60 Supplier Network. Your application ${vendor.applicationId} is under administrative compliance verification.`,
      `/application-status/${vendor.applicationId}`,
      { email: vendor.email, phone: vendor.phone }
    );

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    void platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'VENDOR_ONBOARDING',
      title: `New Vendor Application: ${vendor.storeName}`,
      message: `${vendor.businessInfo?.businessName || vendor.storeName} (${vendor.applicationId}) submitted onboarding & KYC for approval.`,
      severity: 'INFO',
      actionUrl: '/vendor-approvals',
      metadata: { vendorId: vendor.id, applicationId: vendor.applicationId },
    });
    realtimeBus.emitToAdmin(
      'vendor.application.submitted',
      {
        vendorId: vendor.id,
        applicationId: vendor.applicationId,
        storeName: vendor.storeName,
        status: vendor.status,
      },
      tenantId
    );

    // Issue JWT token immediately so vendor is authenticated without having to log in again
    const tokens = vendorSecurityService.generateTokens(vendor.id, vendor.email);
    vendor.refreshToken = tokens.refreshToken;

    const redirectTo = `/application-status/${vendor.applicationId}`;

    return {
      success: true,
      message: 'Your vendor application has been submitted successfully for administrative review.',
      applicationId: vendor.applicationId,
      status: vendor.status,
      token: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
      redirectTo,
      vendor: serializeVendorProfile(vendor)
    };
  }

  // ==========================================
  // SMART PINCODE LOOKUP ENDPOINT
  // ==========================================
  @Get('pincode-lookup/:pincode')
  async lookupPincode(@Param('pincode') pincode: string) {
    if (!pincode) {
      throw new BadRequestException('Pincode is required.');
    }
    const cleanPin = pincode.trim().replace(/\D/g, '');
    const pinCheck = validatePincode(cleanPin);
    if (!pinCheck.isValid) {
      throw new BadRequestException(pinCheck.error || 'Invalid 6-digit Indian Postal Pincode.');
    }
    return await postalLookupService.lookup(cleanPin);
  }

  @Get('registration/application/:applicationId')
  getApplicationDetails(
    @Param('applicationId') applicationId: string,
    @Headers('authorization') authHeader?: string
  ) {
    if (!applicationId) {
      throw new BadRequestException('Application ID is required.');
    }

    // 1. Find the application in vendor records
    let targetVendor: BackendVendorRecord | undefined;
    for (const v of vendorRecords.values()) {
      if (v.applicationId === applicationId || v.id === applicationId) {
        targetVendor = v;
        break;
      }
    }

    if (!targetVendor) {
      throw new NotFoundException(`Application "${applicationId}" was not found.`);
    }

    // 2. Security & Ownership check
    const caller = getAuthenticatedVendor(authHeader);
    if (!caller) {
      throw new UnauthorizedException('Authentication token is required to view application details.');
    }

    if (caller.id !== targetVendor.id && caller.applicationId !== targetVendor.applicationId) {
      throw new ForbiddenException('You are not authorized to view this vendor application.');
    }

    // 3. Mask sensitive information (Aadhaar, PAN, Bank account)
    const serialized = serializeVendorProfile(targetVendor);
    const maskedPan = serialized.panMasked || 'Not Provided';
    const maskedAadhaar = serialized.aadhaarMasked || 'Not Provided';
    const maskedBankAcc = serialized.businessInfo?.bankDetails?.accountNumberMasked || 'Not Provided';
    const regData = targetVendor.registrationData;

    return {
      success: true,
      application: {
        applicationId: targetVendor.applicationId || applicationId,
        vendorId: targetVendor.id,
        status: targetVendor.status,
        submittedAt: targetVendor.submittedAt || targetVendor.createdAt,
        updatedAt: targetVendor.updatedAt,
        approvedAt: targetVendor.approvedAt,
        rejectionReason: targetVendor.rejectionReason,
        resubmissionReason: targetVendor.resubmissionReason,
        suspendedReason: targetVendor.suspendedReason,
        logoUrl: targetVendor.logoUrl || targetVendor.businessInfo?.logo,
        logoMetadata: targetVendor.logoMetadata || targetVendor.businessInfo?.logoMetadata,
        storeName: targetVendor.storeName || regData?.storeName || 'N/A',
        businessName: targetVendor.businessInfo?.businessName || regData?.legalBusinessName || 'N/A',
        ownerName: targetVendor.name || regData?.ownerName || 'N/A',
        email: targetVendor.email,
        phone: targetVendor.phone,
        accountDetails: {
          ownerName: targetVendor.name || regData?.ownerName || '',
          email: targetVendor.email,
          phone: targetVendor.phone,
          isEmailVerified: !!targetVendor.isEmailVerified,
          isPhoneVerified: !!targetVendor.isPhoneVerified
        },
        businessDetails: {
          legalBusinessName: targetVendor.businessInfo?.businessName || regData?.legalBusinessName || '',
          storeName: targetVendor.storeName || regData?.storeName || '',
          businessType: targetVendor.businessInfo?.businessType || regData?.businessType || 'N/A',
          businessRegistrationType: regData?.businessRegistrationType || 'N/A',
          yearOfEstablishment: regData?.yearOfEstablishment || '',
          description: targetVendor.businessInfo?.description || regData?.description || '',
          categories: targetVendor.categories || regData?.productCategories || []
        },
        addressDetails: {
          completeAddress: regData?.completeAddress || targetVendor.businessInfo?.address?.building || '',
          city: regData?.city || targetVendor.businessInfo?.address?.city || '',
          state: regData?.state || targetVendor.businessInfo?.address?.state || '',
          district: regData?.district || '',
          pincode: regData?.pincode || targetVendor.businessInfo?.address?.pincode || '',
          dispatchAddress: regData?.dispatchAddress || ''
        },
        kycDetails: {
          gstStatus: serialized.gstStatus || 'NOT_REGISTERED',
          gstin: serialized.businessInfo?.gstin || 'Not Applicable',
          gstApplicationNumber: serialized.gstApplicationNumber,
          msmeStatus: serialized.msmeStatus || 'NOT_REGISTERED',
          udyamNumber: serialized.udyamNumber || 'Not Applicable',
          msmeApplicationNumber: serialized.msmeApplicationNumber,
          pan: maskedPan,
          aadhaar: maskedAadhaar
        },
        bankDetails: {
          accountHolderName: regData?.bankDetails?.accountHolderName || targetVendor.businessInfo?.bankDetails?.accountHolderName || '',
          bankName: regData?.bankDetails?.bankName || targetVendor.businessInfo?.bankDetails?.bankName || '',
          accountNumber: maskedBankAcc,
          ifsc: regData?.bankDetails?.ifsc || targetVendor.businessInfo?.bankDetails?.ifsc || '',
          accountType: regData?.bankDetails?.accountType || 'CURRENT',
          isVerified: Boolean(serialized.businessInfo?.bankDetails?.isVerified),
          verificationStatus: serialized.businessInfo?.bankDetails?.verificationStatus || 'PENDING'
        },
        documents: (serialized.kycDocuments || []).map((doc) => ({
          id: doc.id,
          type: doc.type,
          title: doc.title,
          fileName: doc.fileName,
          fileSize: doc.fileSize,
          mimeType: doc.mimeType,
          version: doc.version || 1,
          identificationNumberMasked: doc.identificationNumberMasked,
          uploadedAt: doc.uploadedAt,
          verificationStatus: doc.verificationStatus || 'PENDING'
        }))
      }
    };
  }

  @Post('registration/upload-doc')
  uploadDocument(
    @Body()
    body: {
      fileName: string;
      fileSize: number;
      mimeType: string;
      type: VendorKycDocument['type'];
      title: string;
    }
  ) {
    const { fileName, fileSize, mimeType, type, title } = body;
    if (!fileName || !type || !ALLOWED_KYC_DOCUMENT_TYPES.includes(type as any)) {
      throw new BadRequestException('Valid file name and KYC document type are required.');
    }

    const metaCheck = validateKycDocumentMetadata(mimeType, fileSize, fileName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(metaCheck.error);
    }

    const docId = `doc-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    const secureUrl = `/secure/vault/documents/${docId}_${encodeURIComponent(fileName)}`;

    const kycDoc: VendorKycDocument = {
      id: docId,
      type,
      title: title || fileName,
      fileName,
      fileSize,
      mimeType: mimeType || 'application/pdf',
      fileUrl: secureUrl,
      uploadedAt: new Date().toISOString(),
      verificationStatus: 'PENDING'
    };

    return {
      success: true,
      message: 'Document uploaded securely to vendor private vault.',
      document: kycDoc
    };
  }

  @Post('registration/upload-doc-file')
  @UseInterceptors(
    FileInterceptor('document', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  async uploadRegistrationDocFile(
    @UploadedFile() file: Express.Multer.File,
    @Body() body: { type?: VendorKycDocument['type']; title?: string; identificationNumber?: string },
    @Req() req?: Request
  ) {
    if (!file) {
      throw new BadRequestException('Please attach a valid KYC document (PDF, JPG, JPEG, or PNG up to 5 MB).');
    }

    const docType = (body?.type || 'OTHER') as VendorKycDocument['type'];
    const rawId = String(body?.identificationNumber || '').trim();
    let identification: { identificationNumber?: string; identificationNumberMasked?: string } | undefined;
    if (rawId) {
      if (docType === 'AADHAAR_CARD' || docType === 'AUTHORIZED_ID') {
        const cleanAadhaar = rawId.replace(/[\s-]+/g, '');
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanAadhaar),
          identificationNumberMasked: maskAadhaar(cleanAadhaar),
        };
      } else if (docType === 'PAN_CARD') {
        const cleanPan = rawId.toUpperCase();
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanPan),
          identificationNumberMasked: maskPan(cleanPan),
        };
      } else if (docType === 'CANCELLED_CHEQUE') {
        const cleanAcc = rawId.replace(/\D/g, '');
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanAcc),
          identificationNumberMasked: maskBankAccount(cleanAcc),
        };
      } else {
        const cleanVal = rawId.toUpperCase();
        identification = {
          identificationNumber: cleanVal,
          identificationNumberMasked: cleanVal,
        };
      }
    }

    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;

    const document = await storageService.uploadKycDocument(
      file.buffer,
      file.originalname,
      file.mimetype,
      docType,
      body?.title || file.originalname,
      baseUrl,
      identification
    );

    return {
      success: true,
      message: 'Document uploaded and verified securely.',
      document: sanitizeDocumentForClient(document)
    };
  }

  @Get('uploads/docs/:filename')
  async serveUploadedDocument(
    @Param('filename') filename: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string,
    @Query('token') token?: string,
    @Query('download') download?: string
  ) {
    // Enforce strict authentication & ownership/tenant isolation for private KYC files
    const cleanFilename = filename.split('?')[0];
    let authorized = false;

    const vendorMatchesFile = (v: any) => {
      const lists = [v?.kycDocuments, v?.registrationData?.documents, v?.businessInfo?.documents];
      return lists.some(
        (arr) =>
          Array.isArray(arr) &&
          arr.some(
            (d: any) =>
              d?.storageKey === cleanFilename ||
              String(d?.fileUrl || '').includes(cleanFilename) ||
              (Array.isArray(d?.previousVersions) &&
                d.previousVersions.some(
                  (pv: any) =>
                    pv?.storageKey === cleanFilename || String(pv?.fileUrl || '').includes(cleanFilename)
                ))
          )
      );
    };

    if (token) {
      const decoded = companyAdminSecurityService.verifyDocumentAccessToken(token);
      const ownerVendor =
        vendorRecords.get(decoded.vendorId) ||
        (await vendorPersistenceService.loadVendorById(decoded.vendorId, vendorRecords));
      if (!ownerVendor || (ownerVendor.tenantId || DEFAULT_TENANT_ID) !== decoded.tenantId) {
        throw new ForbiddenException('Access denied: Document tenant mismatch.');
      }
      const docs = ownerVendor.kycDocuments || [];
      const matchesDoc = docs.some(
        (d: any) =>
          (d.id === decoded.docId &&
            (d.storageKey === cleanFilename || String(d.fileUrl || '').includes(cleanFilename))) ||
          (Array.isArray(d.previousVersions) &&
            d.previousVersions.some(
              (pv: any) =>
                pv.id === decoded.docId &&
                (pv.storageKey === cleanFilename || String(pv.fileUrl || '').includes(cleanFilename))
            ))
      );
      if (!matchesDoc) {
        throw new ForbiddenException('Access denied: Signed token does not match requested file.');
      }
      authorized = true;
    } else if (authHeader) {
      let adminVerified = false;
      try {
        const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
        companyAdminSecurityService.assertPermission(admin, 'vendors:read');
        adminVerified = true;
        const matchingVendor = Array.from(vendorRecords.values()).find((v) => vendorMatchesFile(v));
        if (matchingVendor && (matchingVendor.tenantId || DEFAULT_TENANT_ID) !== admin.tenantId) {
          throw new ForbiddenException('Tenant isolation violation: Document belongs to another company.');
        }
        authorized = true;
      } catch (err) {
        if (adminVerified || err instanceof ForbiddenException) throw err;
        // Strict authenticated vendor ownership check (never silently falls back to DEFAULT_VENDOR_ID)
        const vendor = await resolveStrictAuthenticatedVendor(authHeader);
        if (!vendorMatchesFile(vendor)) {
          throw new ForbiddenException('Ownership violation: You cannot access another vendor’s KYC documents.');
        }
        authorized = true;
      }
    }

    if (!authorized) {
      throw new UnauthorizedException('Authentication or a valid signed access token is required to view KYC documents.');
    }

    const resolved = await storageService.getDocumentFileAsync(cleanFilename);
    return sendResolvedKycDocument(
      res,
      { ...resolved, originalFileName: cleanFilename },
      download === 'true' || download === '1'
    );
  }

  @Get('kyc-documents/:docId/file')
  async serveOwnKycDocument(
    @Param('docId') docId: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string,
    @Query('download') download?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const targetDoc = findVendorKycDocumentById(vendor, docId);
    if (!targetDoc) {
      const ownedByAnotherVendor = Array.from(vendorRecords.values()).some(
        (other) => other.id !== vendor.id && Boolean(findVendorKycDocumentById(other, docId))
      );
      if (ownedByAnotherVendor) {
        throw new ForbiddenException('Access denied: You are not authorized to access another vendor’s KYC document.');
      }
      throw new NotFoundException('KYC document not found in your vendor profile.');
    }

    const resolved = await storageService.resolveDocumentFileAsync(targetDoc);
    return sendResolvedKycDocument(res, resolved, download === 'true' || download === '1');
  }

  @Get('kyc-documents')
  async getOwnKycDocuments(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const serialized = serializeVendorProfile(vendor);
    return {
      success: true,
      documents: serialized.kycDocuments || [],
      kycDocumentRequests: serialized.kycDocumentRequests || [],
      additionalDocumentRequests: serialized.additionalDocumentRequests || [],
      kycSummary: serialized.kycSummary || null,
    };
  }

  @Get('kyc-documents/:docId/history')
  async getOwnKycDocumentHistory(
    @Param('docId') docId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const serialized = serializeVendorProfile(vendor);
    const doc = (serialized.kycDocuments || []).find(
      (d: any) => d.id === docId || d.requestId === docId
    );
    if (!doc) {
      throw new NotFoundException('KYC document not found in your vendor account.');
    }
    return {
      success: true,
      document: doc,
      previousVersions: doc.previousVersions || [],
      auditHistory: doc.auditHistory || [],
    };
  }

  @Post('kyc-documents/submit')
  @UseInterceptors(
    FileInterceptor('document', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  async submitVendorKycDocumentAlias(
    @UploadedFile() file: Express.Multer.File,
    @Body()
    body: {
      type?: VendorKycDocument['type'];
      title?: string;
      docId?: string;
      requestId?: string;
      identificationNumber?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Req() req?: Request
  ) {
    return this.replaceVendorKycDocument(file, body, authHeader, req);
  }

  @Post('profile/kyc-documents/replace')
  @UseInterceptors(
    FileInterceptor('document', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  async replaceVendorKycDocument(
    @UploadedFile() file: Express.Multer.File,
    @Body()
    body: {
      type?: VendorKycDocument['type'];
      title?: string;
      docId?: string;
      requestId?: string;
      identificationNumber?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    if (!file) {
      throw new BadRequestException('Please attach a valid KYC document (PDF, JPG, JPEG, PNG, or WEBP up to 5 MB).');
    }

    const requestId = String(body?.requestId || '').trim() || undefined;
    const requestedDocId = String(body?.docId || '').trim() || undefined;
    const rawIdInput = String(body?.identificationNumber || '').trim();
    const existingRequests: any[] = Array.isArray((vendor as any).kycDocumentRequests)
      ? (vendor as any).kycDocumentRequests
      : [];
    const targetRequest = requestId
      ? existingRequests.find((r: any) => r.id === requestId)
      : undefined;

    if (requestId && !targetRequest) {
      throw new NotFoundException('Requested KYC document requirement not found for your vendor account.');
    }
    if (
      targetRequest &&
      (Boolean(targetRequest.isCancelled) ||
        ['CANCELLED', 'WITHDRAWN'].includes(String(targetRequest.status || '').toUpperCase()))
    ) {
      throw new BadRequestException(
        'This additional document request was cancelled by Company Admin and is no longer required.'
      );
    }

    const docType = ((targetRequest ? 'OTHER' : body?.type) || 'OTHER') as VendorKycDocument['type'];
    if (!ALLOWED_KYC_DOCUMENT_TYPES.includes(docType as any)) {
      throw new BadRequestException('Invalid KYC document type.');
    }

    const existingDocs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
    const oldDoc =
      (requestedDocId && existingDocs.find((d) => d.id === requestedDocId)) ||
      (targetRequest &&
        existingDocs.find(
          (d) =>
            (targetRequest.latestDocumentId && d.id === targetRequest.latestDocumentId) ||
            d.requestId === targetRequest.id
        )) ||
      (!targetRequest ? existingDocs.find((d) => !d.isAdditionalDocument && !d.requestId && d.type === docType) : undefined);

    if (targetRequest?.documentNumberRequired && !rawIdInput && !oldDoc?.identificationNumberMasked) {
      throw new BadRequestException(
        `Document number is required for "${targetRequest.documentName}".`
      );
    }

    let identification: { identificationNumber?: string; identificationNumberMasked?: string } | undefined;
    if (rawIdInput) {
      if (docType === 'AADHAAR_CARD' || docType === 'AUTHORIZED_ID') {
        const cleanAadhaar = rawIdInput.replace(/[\s-]+/g, '');
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanAadhaar),
          identificationNumberMasked: maskAadhaar(cleanAadhaar),
        };
      } else if (docType === 'PAN_CARD') {
        const cleanPan = rawIdInput.toUpperCase();
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanPan),
          identificationNumberMasked: maskPan(cleanPan),
        };
      } else if (docType === 'CANCELLED_CHEQUE') {
        const cleanAcc = rawIdInput.replace(/\D/g, '');
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanAcc),
          identificationNumberMasked: maskBankAccount(cleanAcc),
        };
      } else {
        const cleanVal = rawIdInput.toUpperCase();
        const maskedCustom =
          cleanVal.length >= 8
            ? `${cleanVal.slice(0, 2)}${'•'.repeat(Math.max(2, cleanVal.length - 6))}${cleanVal.slice(-4)}`
            : cleanVal;
        identification = {
          identificationNumber: vendorSecurityService.encryptSensitive(cleanVal),
          identificationNumberMasked: maskedCustom,
        };
      }
    } else if (oldDoc?.identificationNumberMasked || oldDoc?.identificationNumber) {
      identification = {
        ...(oldDoc.identificationNumber ? { identificationNumber: oldDoc.identificationNumber } : {}),
        ...(oldDoc.identificationNumberMasked ? { identificationNumberMasked: oldDoc.identificationNumberMasked } : {}),
      };
    }

    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;
    const resolvedTitle =
      targetRequest?.documentName || body?.title || oldDoc?.title || file.originalname;
    const nextDoc = await storageService.uploadKycDocument(
      file.buffer,
      file.originalname,
      file.mimetype,
      docType,
      resolvedTitle,
      baseUrl,
      identification
    );

    const repIso = new Date().toISOString();
    const previousVersions = oldDoc
      ? [
        ...(Array.isArray(oldDoc.previousVersions) ? oldDoc.previousVersions : []),
        {
          id: oldDoc.id,
          version: oldDoc.version || (Array.isArray(oldDoc.previousVersions) ? oldDoc.previousVersions.length + 1 : 1),
          fileName: oldDoc.fileName,
          fileSize: oldDoc.fileSize,
          mimeType: oldDoc.mimeType,
          storageKey: oldDoc.storageKey,
          storageProvider: oldDoc.storageProvider,
          identificationNumber: oldDoc.identificationNumber,
          identificationNumberMasked: oldDoc.identificationNumberMasked,
          uploadedAt: oldDoc.uploadedAt,
          uploadedBy: oldDoc.uploadedBy,
          verificationStatus: oldDoc.verificationStatus || 'PENDING',
          rejectionReason: oldDoc.rejectionReason,
          additionalInstructions: oldDoc.additionalInstructions,
          reviewedAt: oldDoc.reviewedAt,
          reviewedBy: oldDoc.reviewedBy,
          rejectedAt: oldDoc.rejectedAt,
          rejectedBy: oldDoc.rejectedBy,
          replacedAt: repIso,
        },
      ]
      : [];

    const nextVersion = previousVersions.length + 1;
    const priorHistory = Array.isArray(oldDoc?.auditHistory) ? oldDoc.auditHistory : [];
    const newAuditEntry = {
      id: `hist-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      version: nextVersion,
      action: oldDoc
        ? 'REPLACEMENT_UPLOADED'
        : targetRequest
          ? 'ADDITIONAL_DOCUMENT_UPLOADED'
          : 'INITIAL_UPLOAD',
      actor: vendor.email || vendor.name || vendor.id,
      actorId: vendor.id,
      timestamp: repIso,
      status: 'SUBMITTED',
      fileName: file.originalname,
      notes: oldDoc
        ? `Replacement v${nextVersion} uploaded (${file.originalname})`
        : targetRequest
          ? `Additional requested document uploaded (${file.originalname})`
          : `Initial document uploaded (${file.originalname})`,
    };

    const docWithHistory: VendorKycDocument = {
      ...nextDoc,
      title: resolvedTitle,
      version: nextVersion,
      uploadedBy: vendor.id,
      verificationStatus: 'SUBMITTED',
      status: 'SUBMITTED',
      ...(oldDoc?.id ? { previousDocumentId: oldDoc.id } : {}),
      ...(targetRequest
        ? {
          requestId: targetRequest.id,
          isAdditionalDocument: true,
          isMandatory: targetRequest.isMandatory !== false,
        }
        : oldDoc?.requestId
          ? {
            requestId: oldDoc.requestId,
            isAdditionalDocument: Boolean(oldDoc.isAdditionalDocument),
            isMandatory: oldDoc.isMandatory !== false,
          }
          : {}),
      ...(previousVersions.length > 0 ? { previousVersions } : {}),
      auditHistory: [newAuditEntry, ...priorHistory],
    };

    const filteredDocs = existingDocs.filter((d) =>
      oldDoc ? d.id !== oldDoc.id : true
    );
    const updatedDocs = linkIdentificationNumbersToDocuments(
      [...filteredDocs, docWithHistory],
      {
        aadhaarPlain:
          docType === 'AADHAAR_CARD' && rawIdInput
            ? rawIdInput.replace(/[\s-]+/g, '')
            : vendorSecurityService.decryptSensitive(
              (vendor as any).aadhaarNumber || vendor.businessInfo?.aadhaarNumber || ''
            ),
        panPlain:
          docType === 'PAN_CARD' && rawIdInput
            ? rawIdInput.toUpperCase()
            : vendorSecurityService.decryptSensitive(
              vendor.businessInfo?.pan || vendor.registrationData?.pan || ''
            ),
        gstStatus: (vendor as any).gstStatus || vendor.businessInfo?.gstStatus,
        gstin: vendor.businessInfo?.gstin || vendor.registrationData?.gstin,
        gstApplicationNumber:
          (vendor as any).gstApplicationNumber || vendor.businessInfo?.gstApplicationNumber,
        msmeStatus: (vendor as any).msmeStatus || vendor.businessInfo?.msmeStatus,
        udyamNumber: (vendor as any).udyamNumber || vendor.businessInfo?.udyamNumber,
        msmeApplicationNumber:
          (vendor as any).msmeApplicationNumber || vendor.businessInfo?.msmeApplicationNumber,
        bankAccountPlain:
          docType === 'CANCELLED_CHEQUE' && rawIdInput
            ? rawIdInput.replace(/\D/g, '')
            : vendorSecurityService.decryptSensitive(
              vendor.businessInfo?.bankDetails?.accountNumber || ''
            ),
      }
    );
    vendor.kycDocuments = updatedDocs;
    const savedReplacement = updatedDocs.find((d) => d.id === docWithHistory.id) || docWithHistory;

    // Preserve explicit custom masked/encrypted ID if vendor supplied one for an additional or standard doc
    if (identification?.identificationNumberMasked && !savedReplacement.identificationNumberMasked) {
      savedReplacement.identificationNumberMasked = identification.identificationNumberMasked;
      savedReplacement.identificationNumber = identification.identificationNumber;
    }

    if (targetRequest || oldDoc?.requestId) {
      const reqMatchId = targetRequest?.id || oldDoc?.requestId;
      const reqMatch = existingRequests.find((r: any) => r.id === reqMatchId);
      if (reqMatch) {
        reqMatch.status = 'SUBMITTED';
        reqMatch.displayStatus = oldDoc ? 'RESUBMITTED' : 'SUBMITTED';
        reqMatch.latestDocumentId = savedReplacement.id;
        reqMatch.rejectionReason = undefined;
        reqMatch.additionalInstructions = undefined;
        reqMatch.updatedAt = repIso;
      }
    }

    if (docType === 'CANCELLED_CHEQUE' && !targetRequest && vendor.businessInfo?.bankDetails) {
      vendor.businessInfo.bankDetails.proofDocumentId = savedReplacement.id;
      vendor.businessInfo.bankDetails.proofFileName = savedReplacement.fileName;
      vendor.businessInfo.bankDetails.isVerified = false;
      vendor.businessInfo.bankDetails.verificationStatus = 'PENDING';
      vendor.businessInfo.bankDetails.rejectionReason = undefined;
    }
    if (vendor.registrationData) {
      vendor.registrationData.documents = vendor.kycDocuments;
    }
    const stillRejectedOtherDocs = updatedDocs.some(
      (d: any) => String(d.verificationStatus || d.status || '').toUpperCase() === 'REJECTED'
    );
    if (!stillRejectedOtherDocs && vendor.status === 'RESUBMISSION_REQUIRED') {
      vendor.status = 'SUBMITTED';
      vendor.resubmissionReason = undefined;
    }
    (vendor as any).lastDocumentUploadedAt = repIso;
    (vendor as any).latestKycSubmittedAt = repIso;
    (vendor as any).resubmittedAt = repIso;
    vendor.updatedAt = repIso;

    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: oldDoc
        ? 'DOCUMENT_REPLACED'
        : targetRequest
          ? 'ADDITIONAL_DOCUMENT_UPLOADED'
          : 'DOCUMENT_UPLOADED',
      performedBy: vendor.name || vendor.email,
      performedAt: vendor.updatedAt,
      details: `${oldDoc ? 'Replaced' : targetRequest ? 'Submitted requested document' : 'Uploaded'} ${resolvedTitle} v${nextVersion} (${file.originalname})${oldDoc ? ` replacing ${oldDoc.fileName}` : ''}.`,
    });

    await vendorPersistenceService.saveVendorRecord(vendor);

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: vendor.id,
      actorName: vendor.businessInfo?.businessName || vendor.name || vendor.email,
      actorRole: 'VENDOR',
      action: oldDoc
        ? 'VENDOR_DOCUMENT_REPLACED'
        : targetRequest
          ? 'VENDOR_ADDITIONAL_DOCUMENT_SUBMITTED'
          : 'VENDOR_DOCUMENT_UPLOADED',
      module: 'Vendors',
      entityType: 'VendorDocument',
      entityId: savedReplacement.id,
      details: `${vendor.storeName || vendor.name} ${oldDoc ? 'uploaded replacement' : 'submitted'} ${resolvedTitle} v${nextVersion} (${file.originalname}).`,
      ipAddress: (req as any)?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'VENDOR_ONBOARDING',
      title: `${targetRequest ? 'Additional KYC Document Submitted' : oldDoc ? 'Replacement KYC Document Submitted' : 'KYC Document Uploaded'}: ${vendor.storeName || vendor.name}`,
      message: `${savedReplacement.title} v${nextVersion} (${file.originalname}) is ready for Company Admin verification.`,
      severity: 'INFO',
      actionUrl: `/vendors?status=PENDING_VERIFICATION&vendorId=${encodeURIComponent(vendor.id)}`,
      metadata: {
        vendorId: vendor.id,
        docId: savedReplacement.id,
        requestId: targetRequest?.id || savedReplacement.requestId,
        type: docType,
        version: nextVersion,
      },
    });

    // Notify Vendor with submission confirmation
    vendorNotifications.unshift({
      id: `vnotif-${Date.now() + 1}`,
      vendorId: vendor.id,
      title: `Document Submitted: ${savedReplacement.title}`,
      message: `Your file "${file.originalname}" (v${nextVersion}) was submitted and is awaiting Admin verification.`,
      type: 'SYSTEM',
      read: false,
      createdAt: repIso,
    } as any);

    const sanitizedRespDoc = {
      ...sanitizeDocumentForClient(savedReplacement),
      displayStatus: oldDoc ? 'RESUBMITTED' : 'SUBMITTED',
    };

    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.document.uploaded',
      {
        vendorId: vendor.id,
        requestId: savedReplacement.requestId,
        document: sanitizedRespDoc,
      },
      tenantId
    );

    return {
      success: true,
      message: targetRequest
        ? 'Requested KYC document submitted for Admin verification.'
        : oldDoc
          ? 'Corrected KYC document uploaded and queued for Admin verification.'
          : 'KYC document uploaded successfully.',
      document: sanitizedRespDoc,
      vendor: serializeVendorProfile(vendor),
    };
  }

  @Post('registration/upload-logo')
  @UseInterceptors(
    FileInterceptor('logo', {
      limits: { fileSize: MAX_LOGO_SIZE_BYTES }
    })
  )
  async uploadRegistrationLogo(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    if (!file) {
      throw new BadRequestException('Please attach an image file (JPG, JPEG, PNG, or WEBP) under field "logo".');
    }

    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;

    const logoMetadata = await storageService.uploadVendorLogo(
      file.buffer,
      file.originalname,
      file.mimetype,
      baseUrl
    );

    vendor.logoUrl = logoMetadata.url;
    vendor.logoMetadata = logoMetadata;
    vendor.businessInfo = {
      ...vendor.businessInfo,
      logo: logoMetadata.url,
      logoMetadata
    };
    if (vendor.registrationData) {
      vendor.registrationData.logoUrl = logoMetadata.url;
      vendor.registrationData.logoMetadata = logoMetadata;
    }
    vendor.updatedAt = new Date().toISOString();
    void vendorPersistenceService.saveVendorRecord(vendor);

    return {
      success: true,
      message: 'Business logo uploaded securely.',
      logoUrl: logoMetadata.url,
      logoMetadata
    };
  }

  @Post('profile/upload-logo')
  @UseInterceptors(
    FileInterceptor('logo', {
      limits: { fileSize: MAX_LOGO_SIZE_BYTES }
    })
  )
  async uploadProfileLogo(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(vendor);
    if (!file) {
      throw new BadRequestException('Please attach an image file (JPG, JPEG, PNG, or WEBP).');
    }

    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;

    const logoMetadata = await storageService.uploadVendorLogo(
      file.buffer,
      file.originalname,
      file.mimetype,
      baseUrl
    );

    vendor.logoUrl = logoMetadata.url;
    vendor.logoMetadata = logoMetadata;
    vendor.businessInfo = {
      ...vendor.businessInfo,
      logo: logoMetadata.url,
      logoMetadata
    };
    if (vendor.registrationData) {
      vendor.registrationData = {
        ...vendor.registrationData,
        logoUrl: logoMetadata.url,
        logoMetadata
      };
    }
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    return {
      success: true,
      message: 'Business logo updated.',
      logoUrl: logoMetadata.url,
      logoMetadata,
      vendor: serializeVendorProfile(vendor)
    };
  }

  @Get('uploads/logos/:filename')
  serveUploadedLogo(@Param('filename') filename: string, @Res() res: Response) {
    const { filePath, mimeType } = storageService.getLogoFilePath(filename);
    res.setHeader('Content-Type', mimeType);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    return res.sendFile(filePath);
  }

  @Get('uploads/product-images/:filename')
  serveUploadedProductImage(@Param('filename') filename: string, @Res() res: Response) {
    const { filePath, mimeType } = storageService.getProductImageFilePath(filename);
    res.setHeader('Content-Type', mimeType);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    return res.sendFile(filePath);
  }

  @Get('registration/status')
  getRegistrationStatus(@Headers('authorization') authHeader?: string) {
    const vendor = getVendorFromAuthHeader(authHeader);
    const serialized = serializeVendorProfile(vendor);

    return {
      success: true,
      status: vendor.status,
      applicationId: vendor.applicationId || (vendor.status === 'SUBMITTED' ? `APP-BLR-2026-${vendor.id.slice(-6)}` : undefined),
      submittedAt: vendor.submittedAt || vendor.createdAt,
      rejectionReason: vendor.rejectionReason,
      resubmissionReason: vendor.resubmissionReason,
      suspendedReason: vendor.suspendedReason,
      approvedAt: vendor.approvedAt,
      registrationStep: vendor.registrationStep || 1,
      storeName: vendor.storeName,
      legalName: vendor.businessInfo?.businessName,
      email: vendor.email,
      phone: vendor.phone,
      logoUrl: vendor.logoUrl || vendor.businessInfo?.logo,
      logoMetadata: vendor.logoMetadata || vendor.businessInfo?.logoMetadata,
      maskedPan: serialized.panMasked,
      maskedAadhaar: serialized.aadhaarMasked,
      maskedBankAcc: serialized.businessInfo?.bankDetails?.accountNumberMasked,
      gstStatus: serialized.gstStatus,
      gstin: serialized.businessInfo?.gstin,
      gstApplicationNumber: serialized.gstApplicationNumber,
      msmeStatus: serialized.msmeStatus,
      udyamNumber: serialized.udyamNumber,
      msmeApplicationNumber: serialized.msmeApplicationNumber,
      bankVerificationStatus: serialized.businessInfo?.bankDetails?.verificationStatus || 'PENDING',
      kycDocuments: (serialized.kycDocuments || []).map((doc) => ({
        ...doc,
        verificationStatus: doc.verificationStatus || 'PENDING'
      })),
      kycDocumentRequests: serialized.kycDocumentRequests || [],
      additionalDocumentRequests: serialized.additionalDocumentRequests || [],
      kycSummary: serialized.kycSummary || undefined,
      auditLogs: vendor.auditLogs || [],
      updatedAt: vendor.updatedAt,
      redirectTo: getVendorRedirectUrl(vendor.status, vendor.applicationId)
    };
  }

  @Post('registration/resubmit')
  resubmitApplication(
    @Body() body: { notes?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = getVendorFromAuthHeader(authHeader);
    if (vendor.status !== 'REJECTED' && vendor.status !== 'RESUBMISSION_REQUIRED') {
      throw new BadRequestException(`Only rejected or resubmission-required applications can be resubmitted. Current status is ${vendor.status}.`);
    }

    const oldStatus = vendor.status;
    const nowIso = new Date().toISOString();
    vendor.status = 'SUBMITTED';
    (vendor as any).resubmittedAt = nowIso;
    (vendor as any).latestKycSubmittedAt = nowIso;
    vendor.rejectionReason = undefined;
    vendor.resubmissionReason = undefined;
    vendor.updatedAt = nowIso;

    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: 'APPLICATION_RESUBMITTED',
      performedBy: vendor.name,
      performedAt: new Date().toISOString(),
      details: body.notes ? `Application revised and resubmitted. Notes: ${body.notes}` : 'Application revised with updated details.',
      oldStatus,
      newStatus: 'SUBMITTED'
    });
    void vendorPersistenceService.saveVendorRecord(vendor);

    vendorNotificationService.notify(
      vendor.id,
      'APPLICATION_SUBMITTED',
      'Application Resubmitted',
      'Your revised application and documents have been sent to the compliance team for re-evaluation.',
      '/application-status',
      { email: vendor.email, phone: vendor.phone }
    );

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    void platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'VENDOR_ONBOARDING',
      title: `Vendor Application Resubmitted: ${vendor.storeName}`,
      message: body.notes || `${vendor.storeName} resubmitted corrected onboarding details for review.`,
      severity: 'INFO',
      actionUrl: '/vendor-approvals',
      metadata: { vendorId: vendor.id, applicationId: vendor.applicationId },
    });
    realtimeBus.emitToAdmin(
      'vendor.application.submitted',
      {
        vendorId: vendor.id,
        applicationId: vendor.applicationId,
        storeName: vendor.storeName,
        status: vendor.status,
        resubmitted: true,
      },
      tenantId
    );

    return {
      success: true,
      message: 'Application resubmitted successfully. Compliance team will review within 24-48 business hours.',
      status: vendor.status,
      redirectTo: '/application-status',
      vendor: serializeVendorProfile(vendor)
    };
  }

  // ==========================================
  // 3. ADMIN APPLICATION MANAGEMENT & APPROVALS (COMPANY ADMIN RBAC)
  // ==========================================

  @Get('admin/applications')
  getAdminApplications(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string
  ) {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    companyAdminSecurityService.assertPermission(admin, 'vendors:read');
    const list = Array.from(vendorRecords.values())
      .filter((v) => (v.tenantId || DEFAULT_TENANT_ID) === admin.tenantId)
      .map((v) => ({
        id: v.id,
        storeName: v.storeName,
        legalName: v.businessInfo?.businessName,
        contactPerson: v.name,
        email: v.email,
        phone: v.phone,
        businessType: v.businessInfo?.businessType,
        status: v.status,
        rejectionReason: v.rejectionReason,
        categories: v.categories || v.businessInfo?.categories || [],
        documentsCount: v.kycDocuments?.length || 0,
        createdAt: v.createdAt,
        updatedAt: v.updatedAt
      }));

    if (status) {
      return {
        success: true,
        data: list.filter((item) => item.status.toLowerCase() === status.toLowerCase())
      };
    }

    return {
      success: true,
      data: list
    };
  }

  @Get('admin/applications/:id')
  getAdminApplicationById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    companyAdminSecurityService.assertPermission(admin, 'vendors:read');
    const vendor = vendorRecords.get(id);
    if (!vendor) {
      throw new NotFoundException(`Vendor application #${id} not found.`);
    }
    companyAdminSecurityService.assertTenantAccess(admin, vendor.tenantId || DEFAULT_TENANT_ID);

    return {
      success: true,
      data: serializeVendorProfile(vendor)
    };
  }

  @Put('admin/applications/:id/status')
  async updateVendorApplicationStatus(
    @Param('id') id: string,
    @Body()
    body: {
      status: 'UNDER_REVIEW' | 'APPROVED' | 'REJECTED' | 'SUSPENDED' | 'ACTIVE';
      reason?: string;
      adminName?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    companyAdminSecurityService.assertPermission(admin, 'vendors:manage');

    const vendor = vendorRecords.get(id);
    if (!vendor) {
      throw new NotFoundException(`Vendor application #${id} not found.`);
    }
    const tenantId = companyAdminSecurityService.assertTenantAccess(
      admin,
      vendor.tenantId || DEFAULT_TENANT_ID
    );

    const { status, reason } = body;
    const adminName = admin.name || body.adminName || admin.email;
    const oldStatus = vendor.status;

    if (status === 'REJECTED' && !reason) {
      throw new BadRequestException('A specific rejection reason is mandatory when rejecting a vendor application.');
    }

    if (status === 'SUSPENDED' && !reason) {
      throw new BadRequestException('A specific reason is mandatory when suspending a vendor account.');
    }

    vendor.status = status;
    vendor.rejectionReason = status === 'REJECTED' ? reason : undefined;
    vendor.suspendedReason = status === 'SUSPENDED' ? reason : undefined;
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    for (const vp of vendorProducts) {
      if (vp.vendorId === vendor.id) {
        if (status === 'SUSPENDED' || status === 'REJECTED') {
          vp.isActive = false;
        } else if ((status === 'APPROVED' || status === 'ACTIVE') && vp.approvalStatus === 'APPROVED' && !(vp as any).isSuspended) {
          vp.isActive = true;
        }
        syncVendorProductToCustomerCatalog(vp);
      }
    }

    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: `STATUS_CHANGED_TO_${status}`,
      performedBy: adminName,
      performedAt: new Date().toISOString(),
      details: reason ? `Status changed to ${status}. Notes: ${reason}` : `Status changed to ${status}.`,
      oldStatus,
      newStatus: status
    });

    if (status === 'APPROVED' || status === 'ACTIVE') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'VENDOR_ONBOARDING',
        title: 'Vendor Partnership Approved!',
        message: 'Congratulations! Your vendor partner application has been approved.',
        severity: 'SUCCESS',
        actionUrl: '/overview',
        email: vendor.email,
        phone: vendor.phone,
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'vendor.application.approved', { vendor: serializeVendorProfile(vendor) }, tenantId);
    } else if (status === 'REJECTED' || status === 'SUSPENDED') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'VENDOR_ONBOARDING',
        title: status === 'SUSPENDED' ? 'Urgent: Vendor Account Suspended' : 'Action Required: Application Returned',
        message: reason || 'Please contact compliance support.',
        severity: status === 'SUSPENDED' ? 'CRITICAL' : 'WARNING',
        actionUrl: '/application-status',
        email: vendor.email,
        phone: vendor.phone,
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'vendor.application.rejected', { vendor: serializeVendorProfile(vendor), reason }, tenantId);
    }

    return {
      success: true,
      message: `Vendor #${vendor.id} status updated to ${status}.`,
      status: vendor.status,
      vendor: serializeVendorProfile(vendor)
    };
  }

  // ==========================================
  // 3. MASTER DASHBOARD METRICS & CHARTS (17 KPIs)
  // ==========================================
  @Get('dashboard/metrics')
  async getDashboardMetrics(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string
  ): Promise<{ success: boolean; data: any }> {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const myProducts = vendorProducts.filter((p) => p.vendorId === vendor.id);
    const myOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId);
    const mySettlements = vendorSettlements.filter((s) => s.vendorId === vendor.id);
    const myReturns = vendorReturns.filter((r) => r.vendorId === vendor.id);
    const myReviews = vendorReviews.filter((r: any) => !r.vendorId || r.vendorId === vendor.id);

    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);
    const periodOrders = myOrders.filter((o) =>
      this.matchesReportDateWindow(o.createdAt, win.startDay, win.endDay)
    );
    const prevOrders = win.isBounded
      ? myOrders.filter((o) =>
          this.matchesReportDateWindow(o.createdAt, win.prevStartDay, win.prevEndDay)
        )
      : [];

    const totalProducts = myProducts.length;
    const activeProducts = myProducts.filter((p) => p.isActive && p.approvalStatus === 'APPROVED').length;
    const approvedProducts = myProducts.filter((p) => p.approvalStatus === 'APPROVED').length;
    const pendingApprovalProducts = myProducts.filter(
      (p) => p.approvalStatus === 'PENDING_APPROVAL' || (p as any).revisionStatus === 'PENDING_APPROVAL'
    ).length;
    const rejectedProducts = myProducts.filter((p) => p.approvalStatus === 'REJECTED').length;
    const draftProducts = myProducts.filter((p) => (p.approvalStatus || 'DRAFT') === 'DRAFT').length;
    const lowStockCount = myProducts.filter((p) => {
      const avail = Math.max(0, Number(p.stockCount || 0) - Number((p as any).reservedStock || 0));
      return avail <= Number(p.lowStockThreshold ?? 10) && avail > 0;
    }).length;
    const outOfStockCount = myProducts.filter((p) => {
      const avail = Math.max(0, Number(p.stockCount || 0) - Number((p as any).reservedStock || 0));
      return avail === 0 || !p.inStock;
    }).length;

    const totalOrders = periodOrders.length;
    const bucketed = periodOrders.map((o) => this.enrichVendorOrder(o, vendor, tenantId));
    const newOrders = bucketed.filter((o) => o.statusBucket === 'NEW').length;
    const acceptedOrders = bucketed.filter((o) => o.statusBucket === 'ACCEPTED').length;
    const preparingOrders = bucketed.filter((o) => o.statusBucket === 'PREPARING').length;
    const readyForPickupOrders = bucketed.filter((o) => o.statusBucket === 'READY_FOR_PICKUP').length;
    const processingOrders = acceptedOrders + preparingOrders + readyForPickupOrders;
    const shippedOrders = bucketed.filter((o) =>
      ['PICKED_UP', 'OUT_FOR_DELIVERY'].includes(o.statusBucket)
    ).length;
    const deliveredOrders = bucketed.filter((o) => o.statusBucket === 'DELIVERED').length;
    const rejectedOrders = bucketed.filter((o) => String(o.status || '').toUpperCase() === 'REJECTED').length;
    const cancelledOrders = bucketed.filter((o) => o.statusBucket === 'REJECTED_CANCELLED').length;

    const validOrders = periodOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    const fin = this.computeAuthoritativeVendorFinance(vendor, tenantId, {
      period: win.financePeriod,
      dateFrom: win.startDay,
      dateTo: win.endDay,
    });
    const grossSales = fin.grossSales;
    const grossRevenue = fin.grossOrderValue;
    const netEarnings = fin.netEarnings;
    const eligibleEarnings = fin.totalEligibleEarnings;
    const pendingSettlement = fin.pendingPayout;
    const completedPayouts = fin.completedPayout;

    const returnRequests = myReturns.filter((r) =>
      ['REQUESTED', 'INSPECTION_PENDING', 'APPROVED'].includes(r.status)
    ).length;
    const customerRating =
      myReviews.length > 0
        ? Number((myReviews.reduce((s, r) => s + Number(r.rating || 5), 0) / myReviews.length).toFixed(1))
        : 0;
    const reviewCount = myReviews.length;

    const validPrevOrders = prevOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    const prevSales = Math.round(validPrevOrders.reduce((sum, o) => sum + Number(o.subtotal || 0), 0));
    const calcPct = (curr: number, prev: number) =>
      prev <= 0 ? (curr > 0 ? 100 : 0) : Number((((curr - prev) / prev) * 100).toFixed(1));

    return {
      success: true,
      data: {
        totalProducts,
        activeProducts,
        approvedProducts,
        pendingApprovalProducts,
        rejectedProducts,
        draftProducts,
        totalOrders,
        newOrders,
        acceptedOrders,
        preparingOrders,
        readyForPickupOrders,
        processingOrders,
        shippedOrders,
        dispatchedOrders: shippedOrders,
        deliveredOrders,
        cancelledOrders,
        rejectedOrders,
        grossSales,
        grossRevenue,
        netEarnings,
        eligibleEarnings,
        pendingSettlement,
        completedPayouts,
        lowStockCount,
        outOfStockCount,
        returnRequests,
        customerRating,
        reviewCount,
        ordersGrowthPct: win.isBounded ? calcPct(totalOrders, prevOrders.length) : null,
        salesGrowthPct: win.isBounded ? calcPct(grossSales, prevSales) : null,
        lastUpdated: new Date().toISOString(),
        periodApplied: win.periodKey,
      },
    };
  }

  @Get('dashboard/charts')
  async getDashboardCharts(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const myOrders = vendorOrders.filter((o) => o.vendorId === vendor.id);
    const myProducts = vendorProducts.filter((p) => p.vendorId === vendor.id);

    // Group real orders by day label
    const bucketMap = new Map<string, { revenue: number; orders: number }>();
    for (const o of myOrders) {
      const d = new Date(o.createdAt || Date.now());
      const label = period === 'today'
        ? `${String(d.getHours()).padStart(2, '0')}:00`
        : d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' });
      const prev = bucketMap.get(label) || { revenue: 0, orders: 0 };
      if (o.status !== 'CANCELLED' && o.status !== 'REJECTED') {
        prev.revenue += Number(o.subtotal || 0);
      }
      prev.orders += 1;
      bucketMap.set(label, prev);
    }

    const revenueTrends = Array.from(bucketMap.entries())
      .slice(-7)
      .map(([date, val]) => ({ date, revenue: Math.round(val.revenue), orders: val.orders }));

    const statusDistribution = [
      { status: 'NEW', label: 'New Orders', count: myOrders.filter((o) => o.status === 'NEW').length, color: '#FF7417' },
      { status: 'PROCESSING', label: 'Processing & Packed', count: myOrders.filter((o) => ['ACCEPTED', 'PROCESSING', 'PACKED', 'READY_FOR_DISPATCH'].includes(o.status)).length, color: '#F59E0B' },
      { status: 'DISPATCHED', label: 'Dispatched', count: myOrders.filter((o) => o.status === 'DISPATCHED').length, color: '#203D91' },
      { status: 'DELIVERED', label: 'Delivered to Site', count: myOrders.filter((o) => o.status === 'DELIVERED').length, color: '#10B981' },
      { status: 'CANCELLED', label: 'Cancelled / Rejected', count: myOrders.filter((o) => ['CANCELLED', 'REJECTED'].includes(o.status)).length, color: '#EF4444' },
    ];

    const salesByProduct = new Map<string, { id: string; name: string; sku: string; unitsSold: number; revenue: number; stock: number }>();
    for (const p of myProducts) {
      salesByProduct.set(p.id, {
        id: p.id,
        name: p.name,
        sku: p.sku,
        unitsSold: 0,
        revenue: 0,
        stock: p.stockCount,
      });
    }
    for (const o of myOrders) {
      if (o.status === 'CANCELLED' || o.status === 'REJECTED') continue;
      for (const it of (o.items as any[]) || []) {
        const entry = salesByProduct.get(it.productId) ||
          Array.from(salesByProduct.values()).find((x) => x.sku === it.sku || x.id.replace(/^vp-/, '') === it.productId);
        if (entry) {
          entry.unitsSold += Number(it.quantity || 0);
          entry.revenue += Number(it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 0));
        }
      }
    }

    const topProducts = Array.from(salesByProduct.values())
      .sort((a, b) => b.revenue - a.revenue || b.stock - a.stock)
      .slice(0, 5);

    return {
      success: true,
      revenueTrends,
      statusDistribution,
      topProducts,
      recentOrders: myOrders.slice(0, 5),
    };
  }

  @Get('analytics/overview')
  async getAnalyticsOverview(
    @Headers('authorization') authHeader?: string,
    @Query('ordersFilter') ordersFilter?: AnalyticsGranularity,
    @Query('salesFilter') salesFilter?: AnalyticsGranularity,
    @Query('ordersStartDate') ordersStartDate?: string,
    @Query('ordersEndDate') ordersEndDate?: string,
    @Query('salesStartDate') salesStartDate?: string,
    @Query('salesEndDate') salesEndDate?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const dataset = await vendorAnalyticsService.loadVendorDataset(
      vendor.id,
      vendorProducts,
      vendorOrders,
      vendorSettlements
    );
    const overview = vendorAnalyticsService.buildOverview(
      vendor.id,
      dataset.products,
      dataset.orders,
      dataset.settlements,
      {
        ordersFilter,
        salesFilter,
        ordersStartDate,
        ordersEndDate,
        salesStartDate,
        salesEndDate,
      }
    );

    return {
      success: true,
      data: overview,
    };
  }

  @Get('analytics/bucket-details')
  async getAnalyticsBucketDetails(
    @Headers('authorization') authHeader?: string,
    @Query('startIso') startIso?: string,
    @Query('endIso') endIso?: string,
    @Query('metric') metric: 'orders' | 'sales' = 'orders',
    @Query('page') page = '1',
    @Query('limit') limit = '10'
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    if (!startIso || !endIso) {
      throw new BadRequestException('startIso and endIso query parameters are required.');
    }
    const dataset = await vendorAnalyticsService.loadVendorDataset(
      vendor.id,
      vendorProducts,
      vendorOrders,
      vendorSettlements
    );
    const details = vendorAnalyticsService.getBucketOrders(
      dataset.orders,
      startIso,
      endIso,
      metric,
      Number(page) || 1,
      Number(limit) || 10
    );
    return {
      success: true,
      data: details,
    };
  }

  @Get('analytics/brands')
  async getAnalyticsBrands(
    @Headers('authorization') authHeader?: string,
    @Query('status') status: 'ALL' | 'ACTIVE' | 'INACTIVE' = 'ALL',
    @Query('period') period: AnalyticsGranularity = 'monthly',
    @Query('startDate') startDate?: string,
    @Query('endDate') endDate?: string,
    @Query('search') search?: string,
    @Query('page') page = '1',
    @Query('limit') limit = '10'
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    assertOperationalVendor(vendor);
    const dataset = await vendorAnalyticsService.loadVendorDataset(
      vendor.id,
      vendorProducts,
      vendorOrders,
      vendorSettlements
    );
    const overview = vendorAnalyticsService.buildOverview(
      vendor.id,
      dataset.products,
      dataset.orders,
      dataset.settlements,
      {
        salesFilter: period,
        salesStartDate: startDate,
        salesEndDate: endDate,
      }
    );

    let items = overview.allBrandsRanked;
    if (status === 'ACTIVE') items = items.filter((b) => b.isActive);
    else if (status === 'INACTIVE') items = items.filter((b) => !b.isActive);

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      items = items.filter((b) => b.brandName.toLowerCase().includes(q));
    }

    const safePage = Math.max(1, Number(page) || 1);
    const safeLimit = Math.min(50, Math.max(1, Number(limit) || 10));
    const offset = (safePage - 1) * safeLimit;

    return {
      success: true,
      data: {
        total: items.length,
        page: safePage,
        limit: safeLimit,
        totalPages: Math.max(1, Math.ceil(items.length / safeLimit)),
        summary: overview.productBrandOverview.brands,
        items: items.slice(offset, offset + safeLimit),
      },
    };
  }

  // ==========================================
  // 4. CATEGORY DYNAMIC SPECIFICATIONS HELPER
  // ==========================================
  @Get('categories/attributes')
  getCategoryDynamicAttributes(@Query('category') category?: string) {
    const attributeTemplates: Record<string, any[]> = {
      'cement-concrete': [
        { name: 'Cement Grade', uiType: 'pills', options: ['OPC 53 Grade', 'OPC 43 Grade', 'PPC (IS 1489 Part 1)', 'PSC Portland Slag', 'White Cement'] },
        { name: 'Packaging Type', uiType: 'dropdown', options: ['50 kg HDPE Bag', '50 kg Paper Bag', '1000 kg Jumbo Bag'] },
        { name: 'Setting Time', uiType: 'pills', options: ['Initial: 30 mins / Final: 600 mins', 'Rapid Hardening (Initial: 15 mins)'] },
        { name: 'IS Certification', uiType: 'pills', options: ['IS 12269:2013 (53 Grade)', 'IS 1489:2015 (PPC)', 'IS 269:2015'] }
      ],
      'electrical-lighting': [
        { name: 'Wire Conductor Size', uiType: 'cards', options: ['1.0 sq mm', '1.5 sq mm', '2.5 sq mm', '4.0 sq mm', '6.0 sq mm', '10.0 sq mm'] },
        { name: 'Coil Length', uiType: 'pills', options: ['90 meters', '180 meters', '270 meters'] },
        { name: 'Fire Retardant Grade', uiType: 'pills', options: ['FR (Flame Retardant)', 'FRLS (Low Smoke)', 'ZHFR (Zero Halogen)'] },
        { name: 'Voltage Rating', uiType: 'dropdown', options: ['1100V', '650V', '415V 3-Phase'] },
        { name: 'Insulation Colour', uiType: 'color_swatches', options: ['Red', 'Black', 'Blue', 'Yellow', 'Green (Earth)'] }
      ],
      'cpvc-pipes-overhead-tanks': [
        { name: 'Nominal Pipe Diameter', uiType: 'cards', options: ['1/2" (15mm)', '3/4" (20mm)', '1" (25mm)', '1-1/4" (32mm)', '1-1/2" (40mm)', '2" (50mm)'] },
        { name: 'Pressure Class', uiType: 'pills', options: ['SDR 11 (Class 1 - 28 bar)', 'SDR 13.5 (Class 2 - 22 bar)', 'SCH 40', 'SCH 80 Industrial'] },
        { name: 'Pipe Length', uiType: 'pills', options: ['3 meters (10 ft)', '5 meters (16.4 ft)'] },
        { name: 'Material Type', uiType: 'dropdown', options: ['CPVC Hot & Cold', 'UPVC Cold Water Plumbing', 'SWR Drainage'] }
      ],
      'plywood-boards': [
        { name: 'Sheet Thickness', uiType: 'cards', options: ['6mm', '9mm', '12mm', '16mm', '18mm', '19mm Calibrated', '25mm'] },
        { name: 'Plywood Grade', uiType: 'pills', options: ['BWP IS:710 Marine Grade', 'BWR Boiling Water Resistant', 'MR Commercial Moisture Resistant', 'Calibrated HDHMR'] },
        { name: 'Core Timber', uiType: 'pills', options: ['100% Gurjan Core', 'Hardwood Eucalyptus', 'Combi Pine/Poplar'] },
        { name: 'Standard Sheet Size', uiType: 'dropdown', options: ['8ft x 4ft (2440 x 1220 mm)', '7ft x 4ft', '8ft x 3ft'] }
      ],
      'hinges-channels-handles': [
        { name: 'Hardware Finish', uiType: 'pills', options: ['SS Matte Brushed', 'Antique Brass', 'Rose Gold PVD', 'Matt Black', 'Gloss Chrome'] },
        { name: 'Material Grade', uiType: 'pills', options: ['SS 304 Marine Grade Stainless', 'SS 202', 'High Density Zinc Alloy', 'Virgin Brass'] },
        { name: 'Size / Capacity', uiType: 'cards', options: ['4 Inch (100mm)', '5 Inch (125mm)', '12 Inch Channel (300mm)', '18 Inch Heavy Duty (450mm)'] }
      ],
      'paints-waterproofing': [
        { name: 'Paint Sheen / Finish', uiType: 'pills', options: ['Matt Finish', 'Soft Sheen', 'Silky Satin', 'High Gloss Exterior'] },
        { name: 'Pack Volume', uiType: 'cards', options: ['1 Litre', '4 Litres', '10 Litres', '20 Litres Site Drum'] },
        { name: 'Coverage Area', uiType: 'pills', options: ['120 - 140 sq ft/L (2 coats)', '55 - 65 sq ft/L (Exterior)'] }
      ]
    };

    if (category && attributeTemplates[category]) {
      return { success: true, category, attributes: attributeTemplates[category] };
    }
    return { success: true, templates: attributeTemplates };
  }

  @Get('categories/attribute-templates')
  getAllCategoryAttributeTemplates(
    @Query('category') category?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const activeTenant = tenantId || DEFAULT_TENANT_ID;
    const dynamicAttrs = companyAdminDataService.attributes.filter(
      (a) => !a.tenantId || a.tenantId === activeTenant
    );
    const merged: Record<string, any[]> = { ...CATEGORY_ATTRIBUTE_TEMPLATES };
    for (const attr of dynamicAttrs) {
      const catKey = (attr.categoryName || 'general').toLowerCase().replace(/[^a-z0-9]+/g, '-');
      const existing = merged[catKey] ? [...merged[catKey]] : [];
      if (!existing.some((item) => item.name?.toLowerCase() === attr.name.toLowerCase())) {
        existing.push({
          name: attr.name,
          code: attr.code,
          uiType: 'pills',
          options: attr.values || [],
          required: Boolean(attr.isRequired),
        });
      }
      merged[catKey] = existing;
    }
    if (category) {
      return {
        success: true,
        data: merged[category.toLowerCase()] || getAttributeTemplatesForCategory(category)
      };
    }
    return {
      success: true,
      data: merged
    };
  }

  // ==========================================
  // 5. PRODUCTS & VARIANTS MANAGEMENT
  // ==========================================
  // 5. PRODUCTS MANAGEMENT (VENDOR-SCOPED + VERSIONING + APPROVAL SYNC)
  // ==========================================
  @Get('taxonomy')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  async getVendorTaxonomy(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const pool = taxonomyService.getTenantPool(tenantId);
    const activeMains = pool.mainCategories.filter(
      (m) => m.isActive !== false && taxonomyService.isMainCategoryActiveForPortals(tenantId, m.id)
    );
    const activeMainIds = new Set(activeMains.map((m) => m.id));
    const activeChildren = pool.childCategories.filter(
      (c) => c.isActive !== false && activeMainIds.has(c.mainCategoryId)
    );
    const activeChildIds = new Set(activeChildren.map((c) => c.id));
    const activeTypes = pool.productTypes.filter(
      (pt) => pt.isActive !== false && activeChildIds.has(pt.childCategoryId)
    );
    const myWarehouses = vendorWarehouses.filter(
      (w: any) => w.vendorId === vendor.id && w.ownershipType !== 'LEGACY_PLATFORM'
    );
    const tenantCfg = companyAdminDataService.getTenantConfig(tenantId);
    const brands = (dbStore.brands as any[]).filter(
      (b: any) => (!b.tenantId || b.tenantId === tenantId) && b.isActive !== false
    );
    return {
      success: true,
      data: {
        mainCategories: activeMains,
        childCategories: activeChildren,
        productTypes: activeTypes,
        newLaunchCollections: taxonomyService.getNewLaunchCollections(tenantId, true),
        desktopNavigation: taxonomyService.getPublishedDesktopNavigation(tenantId, false),
        fieldSchemas: taxonomyService.getVendorCombinedCategoryFields(tenantId, undefined),
        filterConfigs: taxonomyService.getCategoryFilterConfigs(tenantId, {
          useDraft: false,
          showInVendor: true,
          includeInactive: false,
        }),
        publishMetadata: taxonomyService.getPublishMetadata(tenantId),
        filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
        warehouses: myWarehouses,
        brands,
        config: {
          gstSlabs: tenantCfg.taxConfig?.gstSlabs || [0, 5, 12, 18, 28],
          tdsRate: tenantCfg.taxConfig?.tdsRate ?? 0.01,
          supportedSpeeds: tenantCfg.deliveryConfig?.supportedSpeeds || ['60-min Express', 'Standard Same-Day'],
          expressEtaText: tenantCfg.deliveryConfig?.expressEtaText || '60 mins',
          standardEtaText: tenantCfg.deliveryConfig?.standardEtaText || 'Same-day',
          commissionRate: (vendor as any).commissionRate ?? tenantCfg.paymentConfig?.platformCommissionPercent ?? 6,
          freeShippingThreshold: tenantCfg.deliveryConfig?.freeShippingThreshold ?? 1000,
        },
      },
    };
  }

  @Get('taxonomy/fields/:childCategoryId')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  async getVendorCategoryFields(
    @Param('childCategoryId') childCategoryId: string,
    @Query('productTypeId') productTypeId?: string,
    @Query('newLaunchCollectionId') newLaunchCollectionId?: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const fields = taxonomyService.getVendorCombinedCategoryFields(
      tenantId,
      childCategoryId,
      productTypeId,
      newLaunchCollectionId
    );
    return {
      success: true,
      data: fields,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
    };
  }

  private normalizeAndValidateRichFields(
    body: Record<string, any>,
    existing: Record<string, any> | null,
    isDraft: boolean,
    isCreate: boolean
  ) {
    // 1. Images (3..8 required when creating live or submitting explicit images; deduplicated cleanly)
    const imagesProvided = body.imageItems !== undefined || body.images !== undefined;
    let imageItems: ProductImageItem[] = [];
    if (Array.isArray(body.imageItems)) {
      const seenUrl = new Set<string>();
      for (const raw of body.imageItems) {
        const url = String(raw?.url || '').trim();
        if (!url || seenUrl.has(url)) continue;
        if (/via\.placeholder|placeholder\.com|data:image\/svg/i.test(url)) {
          throw new BadRequestException('Placeholder image URLs are not permitted. Upload real product photos.');
        }
        seenUrl.add(url);
        imageItems.push({
          id: String(raw?.id || `pimg-${imageItems.length + 1}`),
          url,
          fileName: raw?.fileName ? String(raw.fileName) : undefined,
          mimeType: raw?.mimeType ? String(raw.mimeType) : undefined,
          fileSize: raw?.fileSize ? Number(raw.fileSize) : undefined,
          width: raw?.width ? Number(raw.width) : undefined,
          height: raw?.height ? Number(raw.height) : undefined,
          storageProvider: raw?.storageProvider,
          storageKey: raw?.storageKey,
          uploadedAt: raw?.uploadedAt,
          sortOrder: imageItems.length,
        });
      }
    } else if (Array.isArray(body.images)) {
      const existingByUrl = new Map<string, ProductImageItem>(
        (Array.isArray(existing?.imageItems) ? existing!.imageItems : []).map((it: ProductImageItem) => [it.url, it])
      );
      const seenUrl = new Set<string>();
      for (const rawUrl of body.images) {
        const url = String(rawUrl || '').trim();
        if (!url || seenUrl.has(url)) continue;
        if (/via\.placeholder|placeholder\.com|data:image\/svg/i.test(url)) {
          throw new BadRequestException('Placeholder image URLs are not permitted. Upload real product photos.');
        }
        seenUrl.add(url);
        const match = existingByUrl.get(url);
        imageItems.push(
          match
            ? { ...match, sortOrder: imageItems.length }
            : { id: `pimg-${imageItems.length + 1}`, url, sortOrder: imageItems.length }
        );
      }
    } else if (existing) {
      const exItems = Array.isArray(existing.imageItems)
        ? existing.imageItems
        : (Array.isArray(existing.images) ? existing.images : []).map((u: string, i: number) => ({
          id: `pimg-${i + 1}`,
          url: u,
          sortOrder: i,
        }));
      imageItems = exItems.map((it: ProductImageItem, i: number) => ({ ...it, sortOrder: i }));
    }

    if (imageItems.length > MAX_PRODUCT_IMAGES) {
      throw new BadRequestException(`Maximum ${MAX_PRODUCT_IMAGES} product images are allowed.`);
    }
    if (!isDraft && (isCreate || imagesProvided)) {
      if (imageItems.length < MIN_PRODUCT_IMAGES) {
        throw new BadRequestException(
          `Please upload at least ${MIN_PRODUCT_IMAGES} and up to ${MAX_PRODUCT_IMAGES} real product images.`
        );
      }
    }

    const reqPrimary = String(body.primaryImageId || existing?.primaryImageId || '').trim();
    const matchedPrimary =
      imageItems.find((i) => i.id === reqPrimary) ||
      imageItems.find((i) => i.isPrimary) ||
      imageItems[0];
    const primaryImageId = matchedPrimary?.id;
    imageItems = imageItems.map((item, idx) => ({
      ...item,
      isPrimary: item.id === primaryImageId,
      sortOrder: idx,
    }));
    const orderedImages = matchedPrimary
      ? [matchedPrimary.url, ...imageItems.filter((i) => i.id !== matchedPrimary.id).map((i) => i.url)]
      : imageItems.map((i) => i.url);

    // 2. Highlights
    let highlights: string[] | undefined = existing?.highlights;
    if (body.highlights !== undefined || isCreate) {
      const rawList = Array.isArray(body.highlights) ? body.highlights : [];
      const seenH = new Set<string>();
      const cleanedHighlights: string[] = [];
      for (const h of rawList) {
        const text = String(h || '').trim();
        if (!text) {
          throw new BadRequestException('Highlight entries cannot be empty.');
        }
        if (text.length > MAX_HIGHLIGHT_LENGTH) {
          throw new BadRequestException(`Each product highlight must not exceed ${MAX_HIGHLIGHT_LENGTH} characters.`);
        }
        if (!seenH.has(text.toLowerCase())) {
          seenH.add(text.toLowerCase());
          cleanedHighlights.push(text);
        }
      }
      if (cleanedHighlights.length > MAX_PRODUCT_HIGHLIGHTS) {
        throw new BadRequestException(`Maximum ${MAX_PRODUCT_HIGHLIGHTS} product highlights are allowed.`);
      }
      if (!isDraft && (isCreate || body.highlights !== undefined) && cleanedHighlights.length === 0) {
        throw new BadRequestException('Please add at least 1 Product Highlight before submitting.');
      }
      highlights = cleanedHighlights;
    }

    // 3. Rich Text Product Description (XSS sanitized)
    let descriptionHtml: string | undefined = existing?.descriptionHtml;
    let descriptionText: string = String(existing?.description || '');
    if (body.descriptionHtml !== undefined || body.description !== undefined || isCreate) {
      const rawHtmlInput = body.descriptionHtml !== undefined ? String(body.descriptionHtml) : '';
      const rawTextInput = body.description !== undefined ? String(body.description) : '';
      if (/<script\b|javascript:|on[a-z]+\s*=/i.test(rawHtmlInput || rawTextInput)) {
        const sanitizedCheck = sanitizeRichTextHtml(rawHtmlInput || rawTextInput);
        if (!stripHtmlToText(sanitizedCheck)) {
          throw new BadRequestException('Unsafe HTML or script tags detected in Product Description.');
        }
      }
      const sanitized = sanitizeRichTextHtml(rawHtmlInput || rawTextInput);
      const plain = rawTextInput && !rawHtmlInput ? stripHtmlToText(rawTextInput) : stripHtmlToText(sanitized);
      if (plain.length > MAX_PRODUCT_DESCRIPTION_CHARS) {
        throw new BadRequestException(
          `Product description must not exceed ${MAX_PRODUCT_DESCRIPTION_CHARS} characters.`
        );
      }
      if (!isDraft && (isCreate || body.descriptionHtml !== undefined || body.description !== undefined)) {
        if (!plain) {
          throw new BadRequestException('Product Description is required before submitting.');
        }
      }
      descriptionHtml = sanitized || undefined;
      descriptionText = plain;
    }

    // 4. Product FAQs (deduplicated & validated)
    let faqs: ProductFaq[] | undefined = existing?.faqs;
    if (body.faqs !== undefined || isCreate) {
      const rawFaqs = Array.isArray(body.faqs) ? body.faqs : [];
      if (rawFaqs.length > MAX_PRODUCT_FAQS) {
        throw new BadRequestException(`Maximum ${MAX_PRODUCT_FAQS} FAQs are allowed per product.`);
      }
      const seenQ = new Set<string>();
      const cleanedFaqs: ProductFaq[] = [];
      for (let i = 0; i < rawFaqs.length; i++) {
        const f = rawFaqs[i];
        const q = String(f?.question || '').trim();
        const a = String(f?.answer || '').trim();
        if (!q || !a) {
          throw new BadRequestException('Both Question and Answer are required for every FAQ entry.');
        }
        if (q.length > MAX_FAQ_QUESTION_LENGTH) {
          throw new BadRequestException(`FAQ question must not exceed ${MAX_FAQ_QUESTION_LENGTH} characters.`);
        }
        if (a.length > MAX_FAQ_ANSWER_LENGTH) {
          throw new BadRequestException(`FAQ answer must not exceed ${MAX_FAQ_ANSWER_LENGTH} characters.`);
        }
        const qKey = q.toLowerCase();
        if (seenQ.has(qKey)) continue;
        seenQ.add(qKey);
        cleanedFaqs.push({
          id: String(f?.id || `faq-${i + 1}`),
          question: q,
          answer: a,
          sortOrder: cleanedFaqs.length,
        });
      }
      faqs = cleanedFaqs;
    }

    // 5. Return & Exchange Policy + BUILDORA Platform Mandatory Floor Enforcement
    let returnExchangePolicy = existing?.returnExchangePolicy;
    let returnPolicyText: string | undefined = existing?.returnPolicy;
    if (body.returnExchangePolicy !== undefined || (isCreate && !isDraft)) {
      const policyCheck = validateAndEnforceReturnPolicy(body.returnExchangePolicy, {
        requireComplete: !isDraft,
      });
      if (!policyCheck.isValid) {
        throw new BadRequestException(policyCheck.error || 'Invalid Return & Exchange Policy.');
      }
      if (policyCheck.normalized) {
        returnExchangePolicy = policyCheck.normalized;
        const p = policyCheck.normalized;
        if (p.policyType === 'NO_RETURN_NO_EXCHANGE') {
          returnPolicyText = `No Return / No Exchange (${p.platformMandatoryNote})`;
        } else if (p.policyType === 'RETURN_ONLY') {
          returnPolicyText = `Return Only within ${p.returnWindowDays} days`;
        } else if (p.policyType === 'EXCHANGE_ONLY') {
          returnPolicyText = `Exchange Only within ${p.exchangeWindowDays} days`;
        } else {
          returnPolicyText = `Return (${p.returnWindowDays} days) & Exchange (${p.exchangeWindowDays} days) Available`;
        }
      }
    }

    return {
      images: orderedImages,
      imageItems,
      primaryImageId,
      highlights,
      description: descriptionText,
      descriptionHtml,
      faqs,
      returnExchangePolicy,
      returnPolicy: returnPolicyText,
    };
  }

  @Post('products/upload-image')
  @UseInterceptors(
    FileInterceptor('image', {
      limits: { fileSize: 5 * 1024 * 1024 },
    })
  )
  async uploadVendorProductImage(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    if (!file) {
      throw new BadRequestException('Please attach a valid image file (JPG, JPEG, PNG, or WEBP).');
    }
    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;
    const meta = await storageService.uploadProductImage(
      file.buffer,
      file.originalname,
      file.mimetype,
      baseUrl
    );
    return { success: true, data: meta };
  }

  @Get('products')
  async getProducts(
    @Headers('authorization') authHeader?: string,
    @Query('category') category?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    let prods = vendorProducts.filter((p) => p.vendorId === vendor.id);

    if (category) {
      const catLow = category.trim().toLowerCase();
      prods = prods.filter((p: any) =>
        [p.childCategoryId, p.childCategorySlug, p.childCategoryName, p.categoryId, p.categorySlug, p.category]
          .filter(Boolean)
          .some((val) => String(val).toLowerCase() === catLow)
      );
    }
    if (status === 'ACTIVE') {
      prods = prods.filter((p) => p.isActive && p.approvalStatus === 'APPROVED' && !(p as any).isSuspended);
    } else if (status === 'INACTIVE') {
      prods = prods.filter((p) => p.approvalStatus === 'APPROVED' && !p.isActive && !(p as any).isSuspended);
    } else if (status === 'DRAFT') {
      prods = prods.filter((p) => p.approvalStatus === 'DRAFT');
    } else if (status === 'PENDING_APPROVAL') {
      prods = prods.filter((p) => p.approvalStatus === 'PENDING_APPROVAL' || (p as any).revisionStatus === 'PENDING_APPROVAL');
    } else if (status === 'REJECTED') {
      prods = prods.filter((p) => p.approvalStatus === 'REJECTED');
    } else if (status === 'SUSPENDED') {
      prods = prods.filter((p) => (p as any).isSuspended === true);
    } else if (status === 'LOW_STOCK') {
      prods = prods.filter((p) => p.stockCount <= p.lowStockThreshold && p.stockCount > 0);
    } else if (status === 'OUT_OF_STOCK') {
      prods = prods.filter((p) => p.stockCount === 0 || !p.inStock);
    }

    if (search) {
      const q = search.toLowerCase();
      prods = prods.filter(
        (p) =>
          p.name.toLowerCase().includes(q) ||
          p.sku.toLowerCase().includes(q) ||
          p.brand.toLowerCase().includes(q)
      );
    }

    prods.sort((a: any, b: any) => {
      const timeA = new Date(a.lastSubmittedAt || a.submittedAt || a.updatedAt || a.createdAt || 0).getTime();
      const timeB = new Date(b.lastSubmittedAt || b.submittedAt || b.updatedAt || b.createdAt || 0).getTime();
      if (timeB !== timeA) return timeB - timeA;
      return String(b.id || '').localeCompare(String(a.id || ''));
    });

    const total = prods.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const safeLimit = hasPagination
      ? Math.max(1, Math.min(100, Number(limitParam || 20)))
      : total || 1;
    const totalPages = hasPagination ? Math.max(1, Math.ceil(total / safeLimit)) : 1;
    const safePage = hasPagination
      ? Math.min(Math.max(1, Number(pageParam || 1)), totalPages)
      : 1;
    const sliced = hasPagination
      ? prods.slice((safePage - 1) * safeLimit, safePage * safeLimit)
      : prods;

    return {
      success: true,
      total,
      ...(hasPagination ? { page: safePage, limit: safeLimit, totalPages } : {}),
      data: sliced.map((p) => ({
        ...p,
        submittedAt: (p as any).lastSubmittedAt || (p as any).submittedAt || p.createdAt,
        status: resolveVendorProductDisplayStatus(p),
        categoryHierarchyActive: taxonomyService.isProductCategoryHierarchyActive(
          p,
          vendor.tenantId || DEFAULT_TENANT_ID
        ),
      })),
    };
  }

  @Get('products/:id')
  async getProductById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const prod = vendorProducts.find((p) => (p.id === id || p.sku === id) && p.vendorId === vendor.id);
    if (!prod) {
      throw new NotFoundException(`Product ${id} not found in your vendor catalog.`);
    }
    return {
      success: true,
      data: {
        ...prod,
        status: resolveVendorProductDisplayStatus(prod),
        categoryHierarchyActive: taxonomyService.isProductCategoryHierarchyActive(
          prod,
          vendor.tenantId || DEFAULT_TENANT_ID
        ),
      },
    };
  }

  @Post('products')
  async createProduct(
    @Body() body: Partial<VendorProduct> & Record<string, any>,
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const effectiveStatus = String(vendor.status || (vendor as any).approvalStatus || '').trim().toUpperCase();
    if (effectiveStatus === 'SUSPENDED' || effectiveStatus === 'DISABLED' || effectiveStatus === 'DEACTIVATED') {
      throw new ForbiddenException({
        code: 'ACCOUNT_SUSPENDED',
        message: 'This vendor account is suspended or deactivated. Creating products is disabled.',
        status: effectiveStatus,
      });
    }
    const isDraft = body.isDraft === true || body.approvalStatus === 'DRAFT' || body.status === 'DRAFT';

    if (!isDraft && vendor.status !== 'APPROVED' && (vendor.status as string) !== 'ACTIVE') {
      throw new ForbiddenException(
        `Your vendor account status (${vendor.status}) does not permit submitting live products yet. Save as DRAFT or await Company Admin approval.`
      );
    }

    const trimmedName = String(body.name || '').trim();
    const trimmedSku = String(body.sku || '').trim();

    if (
      !trimmedName ||
      !trimmedSku ||
      (!body.childCategoryId &&
        !body.childCategorySlug &&
        !body.childCategoryName &&
        !body.categorySlug &&
        !body.category &&
        !body.categoryId) ||
      !body.price ||
      !body.mrp
    ) {
      throw new BadRequestException('Product name, SKU, category, price, and MRP are required.');
    }
    if (Number(body.price) > Number(body.mrp)) {
      throw new BadRequestException('Selling price cannot exceed MRP.');
    }
    const rewardRes = validateRewardPointsPerUnit(body.rewardPointsPerUnit ?? body.rewardPoints);
    if (!rewardRes.isValid) {
      throw new BadRequestException(rewardRes.error);
    }
    const createVariants = Array.isArray(body.variants)
      ? body.variants.map((v: any) => {
          if (v && (v.rewardPointsPerUnit !== undefined || v.rewardPoints !== undefined)) {
            const vr = validateRewardPointsPerUnit(v.rewardPointsPerUnit ?? v.rewardPoints);
            if (!vr.isValid) {
              throw new BadRequestException(`Variant "${v.name || v.sku || 'option'}": ${vr.error}`);
            }
            return { ...v, rewardPointsPerUnit: vr.value, rewardPoints: vr.value };
          }
          return v;
        })
      : [];

    const rawMainInput = body.mainCategoryId || body.mainCategorySlug || body.mainCategoryName;
    const rawCatInput = body.childCategoryId || body.categorySlug || body.categoryId || body.category;
    const rawSubInput = body.productTypeId || body.productTypeSlug || body.productTypeName || body.subcategorySlug || body.subcategoryId || body.subcategory || body.subCategory;
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;

    const idempotencyKey = String(idempotencyHeader || body.idempotencyKey || '').trim();
    if (idempotencyKey) {
      const existingIdempotent = vendorProducts.find(
        (p) =>
          p.vendorId === vendor.id &&
          (p.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          String((p as any).idempotencyKey || '') === idempotencyKey
      );
      if (existingIdempotent) {
        return {
          success: true,
          idempotent: true,
          message:
            existingIdempotent.approvalStatus === 'DRAFT'
              ? 'Product draft already saved.'
              : 'Product already submitted for Company Admin approval.',
          data: existingIdempotent,
        };
      }
    }

    const duplicateSkuProduct = vendorProducts.find(
      (p) =>
        p.vendorId === vendor.id &&
        (p.tenantId || DEFAULT_TENANT_ID) === tenantId &&
        String(p.sku || '').trim().toLowerCase() === trimmedSku.toLowerCase()
    );
    if (duplicateSkuProduct) {
      throw new ConflictException(
        `A product with SKU "${trimmedSku}" already exists in your catalog.`
      );
    }

    const hierarchy = taxonomyService.resolveAndValidateProductTaxonomy(
      {
        mainCategoryId: rawMainInput,
        childCategoryId: rawCatInput,
        productTypeId: rawSubInput,
        brand: body.brand,
        brandId: body.brandId,
      },
      { strictChildMatch: Boolean(rawMainInput), tenantId }
    );

    if (!hierarchy.mainCategoryId || !hierarchy.childCategoryId) {
      throw new BadRequestException(`Unknown category "${rawCatInput}". Vendors must choose from Admin-approved categories.`);
    }
    const activePool = taxonomyService.getTenantPool(tenantId);
    const matchedMain = activePool.mainCategories.find((m) => m.id === hierarchy.mainCategoryId);
    const matchedChild = activePool.childCategories.find((c) => c.id === hierarchy.childCategoryId);
    const matchedType = hierarchy.productTypeId
      ? activePool.productTypes.find((pt) => pt.id === hierarchy.productTypeId)
      : undefined;
    if (
      matchedMain?.isActive === false ||
      !taxonomyService.isMainCategoryActiveForPortals(tenantId, matchedMain?.id || hierarchy.mainCategoryId) ||
      matchedChild?.isActive === false ||
      matchedType?.isActive === false
    ) {
      throw new BadRequestException('This category is currently inactive and cannot be selected for new products.');
    }
    if (rawSubInput && !hierarchy.productTypeId) {
      throw new BadRequestException(
        `Product Type "${rawSubInput}" does not belong to "${hierarchy.childCategoryName}".`
      );
    }
    const defaultPoolType = activePool.productTypes.find(
      (pt) => pt.childCategoryId === hierarchy.childCategoryId && pt.isActive !== false
    );

    const requestedCollectionNeedle = String(
      body.newLaunchCollectionId || body.newLaunchCollectionSlug || ''
    ).trim();
    const matchedNewLaunchCollection = requestedCollectionNeedle
      ? taxonomyService.resolveNewLaunchCollectionScope(tenantId, requestedCollectionNeedle, false, true)
      : undefined;
    if (requestedCollectionNeedle && !matchedNewLaunchCollection) {
      throw new BadRequestException('Selected New Launches collection is currently inactive or unavailable.');
    }

    const shouldValidateDynamic = Boolean(
      !isDraft && (body.categoryAttributes !== undefined || body.enforceCategoryFields === true)
    );
    const fieldValidation = taxonomyService.validateAndNormalizeCategoryAttributes(
      tenantId,
      hierarchy.childCategoryId,
      body.categoryAttributes,
      {
        strictRequired: shouldValidateDynamic,
        productTypeId: hierarchy.productTypeId,
        newLaunchCollectionId: matchedNewLaunchCollection?.id,
      }
    );
    const mergedSpecifications = {
      ...fieldValidation.specificationEntries,
      ...(body.specifications || {}),
    };
    const resolvedPackSize = Array.isArray(fieldValidation.validatedAttributes.packSize)
      ? fieldValidation.validatedAttributes.packSize[0]
      : fieldValidation.validatedAttributes.packSize;
    const normalizedPkg = normalizeProductPackaging({
      unit: body.unit || 'Piece',
      packSize: body.packSize || resolvedPackSize || fieldValidation.specificationEntries['Pack Size'] || body.unit || '1 Unit',
      size: body.size || body.unit || '',
      specifications: mergedSpecifications,
      categoryAttributes: fieldValidation.validatedAttributes,
    });

    const richFields = this.normalizeAndValidateRichFields(body, null, isDraft, true);

    const id = `vp-prod-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    const slugBase = trimmedName.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
    const slug = `${slugBase}-${id.slice(-4)}`;
    const stockCount = Math.max(0, Number(body.stockCount ?? body.stock ?? 0));
    const approvalStatus = isDraft ? 'DRAFT' : 'PENDING_APPROVAL';
    const nowIso = new Date().toISOString();

    const newProd: VendorProduct & Record<string, any> = {
      id,
      vendorId: vendor.id,
      tenantId,
      name: trimmedName,
      slug,
      sku: trimmedSku,
      ...(idempotencyKey ? { idempotencyKey } : {}),
      brand: body.brand || vendor.storeName || 'Buildora Verified',
      brandId: hierarchy.brandId,
      brandSlug: (body.brand || vendor.storeName || 'buildora').toLowerCase().replace(/\s+/g, '-'),
      mainCategoryId: hierarchy.mainCategoryId,
      mainCategorySlug: hierarchy.mainCategorySlug,
      mainCategoryName: hierarchy.mainCategoryName,
      childCategoryId: hierarchy.childCategoryId,
      childCategorySlug: hierarchy.childCategorySlug,
      childCategoryName: hierarchy.childCategoryName,
      productTypeId: hierarchy.productTypeId || defaultPoolType?.id || '',
      productTypeSlug: hierarchy.productTypeSlug || defaultPoolType?.slug || '',
      productTypeName: hierarchy.productTypeName || defaultPoolType?.name || '',
      category: hierarchy.childCategoryName,
      categorySlug: hierarchy.childCategorySlug,
      categoryId: hierarchy.childCategoryId,
      categoryName: hierarchy.childCategoryName,
      subcategory: hierarchy.productTypeName || defaultPoolType?.name || '',
      subcategorySlug: hierarchy.productTypeSlug || defaultPoolType?.slug || '',
      subcategoryId: hierarchy.productTypeId || defaultPoolType?.id || '',
      description: richFields.description,
      descriptionHtml: richFields.descriptionHtml,
      shortDescription: body.shortDescription || '',
      highlights: richFields.highlights || [],
      images: richFields.images,
      imageItems: richFields.imageItems,
      primaryImageId: richFields.primaryImageId,
      faqs: richFields.faqs || [],
      returnExchangePolicy: richFields.returnExchangePolicy,
      returnPolicy: richFields.returnPolicy,
      price: Number(body.price),
      sellingPrice: Number(body.price),
      mrp: Number(body.mrp),
      discount: Math.round(((Number(body.mrp) - Number(body.price)) / Number(body.mrp)) * 100),
      unit: normalizedPkg.unit || body.unit || 'Piece',
      packSize: normalizedPkg.packSize || body.packSize || resolvedPackSize || fieldValidation.specificationEntries['Pack Size'] || body.unit || '1 Unit',
      gstRate: Number(body.gstRate) || 18,
      rating: 5.0,
      reviewCount: 0,
      inStock: stockCount > 0,
      stockCount,
      stock: stockCount,
      reservedStock: 0,
      moq: Math.max(1, Number(body.moq) || 1),
      warehouseId: body.warehouseId || undefined,
      warehouseLocation: body.warehouseLocation || 'WH-BLR-04 Peenya Hub',
      lowStockThreshold: Number(body.lowStockThreshold) || 10,
      isBulkEligible: Boolean(
        body.isBulkEligible !== false &&
          Array.isArray(body.bulkPricing) &&
          body.bulkPricing.some((t: any) => t && Number(t.minQuantity) > 0 && Number(t.unitPrice) > 0)
      ),
      isNewLaunch: Boolean(matchedNewLaunchCollection || body.isNewLaunch),
      newLaunchCollectionId: matchedNewLaunchCollection?.id || undefined,
      newLaunchCollectionSlug: matchedNewLaunchCollection?.slug || undefined,
      newLaunchCollectionTitle: matchedNewLaunchCollection?.title || undefined,
      productType: body.productType || '',
      size: normalizedPkg.size ?? (body.size || body.unit || ''),
      bulkPricing:
        body.isBulkEligible === false || !Array.isArray(body.bulkPricing)
          ? []
          : body.bulkPricing.filter(
              (t: any) => t && Number(t.minQuantity) > 0 && Number(t.unitPrice) > 0
            ),
      variants: createVariants,
      rewardPointsPerUnit: rewardRes.value,
      rewardPoints: rewardRes.value,
      attributes: body.attributes || [],
      categoryAttributes: fieldValidation.validatedAttributes,
      specifications: normalizedPkg.specifications || mergedSpecifications,
      applications: Array.isArray(body.applications) ? body.applications : [],
      deliverySpeedAvailable: body.deliverySpeedAvailable || ['ASAP_60', 'STANDARD'],
      approvalStatus,
      isActive: false,
      isSuspended: false,
      ...(isDraft ? {} : { submittedAt: nowIso, lastSubmittedAt: nowIso }),
      rejectionHistory: [],
      version: 1,
      versionHistory: [
        {
          version: 1,
          action: isDraft ? 'CREATED_DRAFT' : 'SUBMITTED_FOR_APPROVAL',
          actor: vendor.email,
          timestamp: nowIso,
          snapshot: {
            name: trimmedName,
            price: Number(body.price),
            mrp: Number(body.mrp),
            stockCount,
          },
        },
      ],
      auditLogs: [
        {
          id: `paud-${Date.now()}`,
          action: isDraft ? 'PRODUCT_DRAFT_CREATED' : 'PRODUCT_SUBMITTED',
          actor: vendor.email,
          timestamp: nowIso,
        },
      ],
      createdAt: nowIso,
      updatedAt: nowIso
    };

    vendorProducts.unshift(newProd);
    // Explicitly enforce non-publication for DRAFT / PENDING_APPROVAL
    syncVendorProductToCustomerCatalog(newProd);
    await platformPersistenceService.upsert(PlatformProductModel, newProd);

    if (stockCount > 0) {
      const vendorPrimaryWh = vendorWarehouses.find((w: any) => w.vendorId === vendor.id) || vendorWarehouses[0];
      const movement: VendorStockMovement = {
        id: `sm-${Date.now()}`,
        vendorId: vendor.id,
        productId: newProd.id,
        productName: newProd.name,
        sku: newProd.sku,
        warehouseId: vendorPrimaryWh?.id || 'wh-1',
        warehouseName: vendorPrimaryWh?.name || 'Primary Depot',
        type: 'INWARD',
        quantityDelta: stockCount,
        quantityBefore: 0,
        quantityAfter: stockCount,
        reason: 'Initial stock intake upon product catalog listing',
        performedBy: vendor.name || vendor.email,
        createdAt: new Date().toISOString()
      } as any;
      vendorStockMovements.unshift(movement);
      await platformPersistenceService.upsert(PlatformStockMovementModel, movement);
    }

    if (!isDraft) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'PRODUCT',
        title: `New Product Submitted: ${newProd.name}`,
        message: `${vendor.storeName} submitted SKU ${newProd.sku} for quality & catalog approval.`,
        severity: 'INFO',
        actionUrl: '/product-approvals',
        metadata: { productId: newProd.id, vendorId: vendor.id, sku: newProd.sku },
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'product.submitted', { product: newProd }, tenantId);
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: vendor.id,
      actorName: vendor.storeName || vendor.name,
      actorRole: 'VENDOR',
      action: isDraft ? 'PRODUCT_DRAFT_CREATED' : 'PRODUCT_CREATED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: newProd.id,
      referenceId: newProd.sku,
      details: `${vendor.storeName || vendor.name} ${isDraft ? 'saved draft for' : 'submitted'} product "${newProd.name}" (${newProd.sku}).`,
      ipAddress: '127.0.0.1',
    });

    return {
      success: true,
      message: isDraft
        ? 'Product saved as draft (hidden from customers).'
        : 'Product submitted for Company Admin approval.',
      data: {
        ...newProd,
        status: resolveVendorProductDisplayStatus(newProd),
      },
    };
  }

  @Put('products/:id')
  async updateProduct(
    @Param('id') id: string,
    @Body() body: Partial<VendorProduct> & Record<string, any>,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const idx = vendorProducts.findIndex((p) => p.id === id || p.sku === id);
    if (idx === -1) {
      throw new NotFoundException(`Product ${id} not found.`);
    }
    const existing = vendorProducts[idx] as VendorProduct & Record<string, any>;
    if (existing.vendorId !== vendor.id) {
      throw new ForbiddenException('Ownership violation: You cannot modify another vendor product.');
    }

    const nextPrice = body.price !== undefined ? Number(body.price) : existing.price;
    const nextMrp = body.mrp !== undefined ? Number(body.mrp) : existing.mrp;
    if (nextPrice > nextMrp) {
      throw new BadRequestException('Selling price cannot exceed MRP.');
    }
    let validatedUpdateReward: number | undefined;
    if (body.rewardPointsPerUnit !== undefined || body.rewardPoints !== undefined) {
      const rewardCheck = validateRewardPointsPerUnit(body.rewardPointsPerUnit ?? body.rewardPoints);
      if (!rewardCheck.isValid) {
        throw new BadRequestException(rewardCheck.error);
      }
      validatedUpdateReward = rewardCheck.value;
    }
    if (Array.isArray(body.variants)) {
      body.variants = body.variants.map((v: any) => {
        if (v && (v.rewardPointsPerUnit !== undefined || v.rewardPoints !== undefined)) {
          const vr = validateRewardPointsPerUnit(v.rewardPointsPerUnit ?? v.rewardPoints);
          if (!vr.isValid) {
            throw new BadRequestException(`Variant "${v.name || v.sku || 'option'}": ${vr.error}`);
          }
          return { ...v, rewardPointsPerUnit: vr.value, rewardPoints: vr.value };
        }
        return v;
      });
    }

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const categoryAssignmentInBody = [
      'mainCategoryId',
      'mainCategorySlug',
      'mainCategoryName',
      'childCategoryId',
      'categoryId',
      'categorySlug',
      'category',
      'productTypeId',
      'productTypeSlug',
      'subcategoryId',
      'subcategorySlug',
      'subcategory',
      'subCategory',
    ].some((k) => body[k] !== undefined);

    const requestedMain = body.mainCategoryId || body.mainCategorySlug || body.mainCategoryName;
    const requestedChild = body.childCategoryId || body.categorySlug || body.categoryId || body.category;
    const requestedType =
      body.productTypeId ||
      body.productTypeSlug ||
      body.subcategorySlug ||
      body.subcategoryId ||
      body.subcategory ||
      (body as any).subCategory;

    const categoryChanged =
      (requestedMain &&
        String(requestedMain) !== String(existing.mainCategoryId || '') &&
        String(requestedMain) !== String(existing.mainCategorySlug || '')) ||
      (requestedChild &&
        String(requestedChild) !== String(existing.childCategoryId || existing.categoryId || '') &&
        String(requestedChild) !== String(existing.childCategorySlug || existing.categorySlug || '')) ||
      (requestedType &&
        String(requestedType) !== String(existing.productTypeId || existing.subcategoryId || '') &&
        String(requestedType) !== String(existing.productTypeSlug || existing.subcategorySlug || ''));

    const isResubmittingForApproval =
      (existing.approvalStatus === 'DRAFT' || existing.approvalStatus === 'REJECTED') &&
      !body.isDraft &&
      body.submitForApproval !== false;

    if (categoryAssignmentInBody || isResubmittingForApproval) {
      const checkHierarchy = taxonomyService.resolveAndValidateProductTaxonomy(
        {
          mainCategoryId: requestedMain || existing.mainCategoryId,
          childCategoryId: requestedChild || existing.childCategoryId || existing.categorySlug,
          productTypeId: requestedType || existing.productTypeId || existing.subcategorySlug,
          brand: body.brand || existing.brand,
          brandId: body.brandId || existing.brandId,
        },
        { strictChildMatch: Boolean(requestedMain), tenantId }
      );
      const hierarchyActive = taxonomyService.isProductCategoryHierarchyActive(
        {
          mainCategoryId: checkHierarchy.mainCategoryId || existing.mainCategoryId,
          childCategoryId: checkHierarchy.childCategoryId || existing.childCategoryId,
          productTypeId: checkHierarchy.productTypeId || existing.productTypeId,
        },
        tenantId
      );
      if (!hierarchyActive && (categoryChanged || isResubmittingForApproval)) {
        throw new BadRequestException(
          'This category is currently inactive and cannot be selected for new products.'
        );
      }
    }

    const catalogFieldsChanged = [
      'name',
      'description',
      'descriptionHtml',
      'highlights',
      'faqs',
      'returnExchangePolicy',
      'price',
      'mrp',
      'images',
      'imageItems',
      'primaryImageId',
      'categoryAttributes',
      'specifications',
      'variants',
      'categorySlug',
      'bulkPricing',
      'newLaunchCollectionId',
      'isNewLaunch',
    ].some((k) => body[k] !== undefined);

    const richFields = catalogFieldsChanged || !body.isDraft
      ? this.normalizeAndValidateRichFields(body, existing, Boolean(body.isDraft), false)
      : null;

    const nextVersion = (Number(existing.version) || 1) + 1;
    if (!Array.isArray(existing.versionHistory)) existing.versionHistory = [];
    if (!Array.isArray(existing.auditLogs)) existing.auditLogs = [];

    // Stock/availability updates synchronize immediately without hiding approved SKU
    if (body.stockCount !== undefined) {
      const nextStock = Math.max(0, Number(body.stockCount));
      existing.stockCount = nextStock;
      existing.stock = nextStock;
      existing.inStock = nextStock > 0;
    }

    const updatedHierarchyPreview = taxonomyService.resolveAndValidateProductTaxonomy(
      {
        mainCategoryId: body.mainCategoryId || body.mainCategorySlug || existing.mainCategoryId,
        childCategoryId: body.childCategoryId || body.categorySlug || body.categoryId || body.category || existing.childCategoryId || existing.categorySlug,
        productTypeId: body.productTypeId || body.productTypeSlug || body.subcategorySlug || body.subcategoryId || body.subcategory || (body as any).subCategory || existing.productTypeId || existing.subcategorySlug,
        brand: body.brand || existing.brand,
        brandId: body.brandId || existing.brandId,
      },
      { strictChildMatch: Boolean(body.mainCategoryId), tenantId }
    );

    const requestedCollectionInUpdate =
      body.newLaunchCollectionId !== undefined
        ? String(body.newLaunchCollectionId || '').trim()
        : existing.newLaunchCollectionId || '';
    const matchedEditNewLaunchCol = requestedCollectionInUpdate
      ? taxonomyService.resolveNewLaunchCollectionScope(tenantId, requestedCollectionInUpdate, false, true)
      : undefined;
    if (
      body.newLaunchCollectionId !== undefined &&
      String(body.newLaunchCollectionId || '').trim() &&
      !matchedEditNewLaunchCol
    ) {
      throw new BadRequestException('Selected New Launches collection is currently inactive or unavailable.');
    }

    let validatedEditAttrs: { validatedAttributes: Record<string, any>; specificationEntries: Record<string, string> } | null = null;
    if (body.categoryAttributes !== undefined || body.enforceCategoryFields === true) {
      const targetChildId = updatedHierarchyPreview.childCategoryId || existing.childCategoryId || existing.categoryId || existing.categorySlug;
      validatedEditAttrs = taxonomyService.validateAndNormalizeCategoryAttributes(
        tenantId,
        targetChildId,
        body.categoryAttributes ?? existing.categoryAttributes,
        {
          strictRequired: !body.isDraft && (body.categoryAttributes !== undefined || body.enforceCategoryFields === true),
          productTypeId: updatedHierarchyPreview.productTypeId || existing.productTypeId,
          newLaunchCollectionId: matchedEditNewLaunchCol?.id,
          existingAttributes: existing.categoryAttributes,
        }
      );
    }

    if (existing.approvalStatus === 'APPROVED' && catalogFieldsChanged && body.requiresApproval !== false) {
      // Stage revision changes so public storefront keeps showing approved version until Admin approves
      const staged: Record<string, any> = {};
      for (const k of [
        'name',
        'description',
        'descriptionHtml',
        'shortDescription',
        'highlights',
        'faqs',
        'returnExchangePolicy',
        'returnPolicy',
        'price',
        'mrp',
        'images',
        'imageItems',
        'primaryImageId',
        'categoryAttributes',
        'specifications',
        'variants',
        'attributes',
        'bulkPricing',
        'moq',
        'warehouseId',
        'warehouseLocation',
        'applications',
        'categorySlug',
        'category',
        'subcategory',
        'unit',
        'packSize',
        'gstRate',
        'rewardPointsPerUnit',
        'rewardPoints',
        'deliverySpeedAvailable',
        'newLaunchCollectionId',
        'isNewLaunch',
      ]) {
        if (body[k] !== undefined) staged[k] = body[k];
      }
      if (richFields) {
        if (body.imageItems !== undefined || body.images !== undefined || body.primaryImageId !== undefined) {
          staged.images = richFields.images;
          staged.imageItems = richFields.imageItems;
          staged.primaryImageId = richFields.primaryImageId;
        }
        if (body.highlights !== undefined) staged.highlights = richFields.highlights;
        if (body.descriptionHtml !== undefined || body.description !== undefined) {
          staged.description = richFields.description;
          staged.descriptionHtml = richFields.descriptionHtml;
        }
        if (body.faqs !== undefined) staged.faqs = richFields.faqs;
        if (body.returnExchangePolicy !== undefined) {
          staged.returnExchangePolicy = richFields.returnExchangePolicy;
          staged.returnPolicy = richFields.returnPolicy;
        }
      }
      if (body.newLaunchCollectionId !== undefined) {
        staged.newLaunchCollectionId = matchedEditNewLaunchCol?.id || undefined;
        staged.newLaunchCollectionSlug = matchedEditNewLaunchCol?.slug || undefined;
        staged.newLaunchCollectionTitle = matchedEditNewLaunchCol?.title || undefined;
        if (matchedEditNewLaunchCol) staged.isNewLaunch = true;
      }
      if (validatedUpdateReward !== undefined) {
        staged.rewardPointsPerUnit = validatedUpdateReward;
        staged.rewardPoints = validatedUpdateReward;
      }
      if (validatedEditAttrs) {
        staged.categoryAttributes = validatedEditAttrs.validatedAttributes;
        staged.specifications = {
          ...(existing.specifications || {}),
          ...validatedEditAttrs.specificationEntries,
          ...(body.specifications || {}),
        };
      }
      const stagedPkg = normalizeProductPackaging({
        unit: staged.unit ?? existing.unit,
        packSize: staged.packSize ?? existing.packSize,
        size: (staged as any).size ?? (existing as any).size,
        specifications: staged.specifications ?? existing.specifications,
        categoryAttributes: staged.categoryAttributes ?? existing.categoryAttributes,
      });
      staged.unit = stagedPkg.unit;
      staged.packSize = stagedPkg.packSize;
      if (stagedPkg.size !== undefined) (staged as any).size = stagedPkg.size;
      if (stagedPkg.specifications) staged.specifications = stagedPkg.specifications;
      const revisionNowIso = new Date().toISOString();
      existing.pendingRevision = { ...(existing.pendingRevision || {}), ...staged };
      existing.revisionStatus = 'PENDING_APPROVAL';
      existing.hasPendingChanges = true;
      (existing as any).submittedAt = (existing as any).submittedAt || revisionNowIso;
      (existing as any).lastSubmittedAt = revisionNowIso;
      existing.version = nextVersion;
      existing.versionHistory.unshift({
        version: nextVersion,
        action: 'REVISION_PENDING_APPROVAL',
        actor: vendor.email,
        timestamp: revisionNowIso,
        snapshot: staged,
      });
      existing.auditLogs.unshift({
        id: `paud-${Date.now()}`,
        action: 'PRODUCT_REVISION_SUBMITTED',
        actor: vendor.email,
        timestamp: revisionNowIso,
      });
      existing.updatedAt = revisionNowIso;
      syncVendorProductToCustomerCatalog(existing);
      await platformPersistenceService.upsert(PlatformProductModel, existing);

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'PRODUCT',
        title: `Product Revision Pending Review: ${existing.name}`,
        message: `${vendor.storeName} updated SKU ${existing.sku}. Changes await approval before going live.`,
        severity: 'INFO',
        actionUrl: '/product-approvals',
        metadata: { productId: existing.id, vendorId: vendor.id },
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'product.submitted', { product: existing, isRevision: true }, tenantId);

      return {
        success: true,
        pendingApproval: true,
        message: 'Catalog changes submitted for Company Admin approval. Previous approved version stays live until approved.',
        data: existing
      };
    }

    // Apply direct update (e.g., DRAFT/REJECTED resubmission or stock-only update)
    const {
      vendorId: _ignoreVendor,
      approvalStatus: _ignoreApproval,
      isDraft,
      status: _ignoreStatus,
      isActive: requestedIsActive,
      isSuspended: _ignoreSuspended,
      pendingRevision: _ignoreRevision,
      approvedBy: _ignoreApprovedBy,
      approvedAt: _ignoreApprovedAt,
      rejectedBy: _ignoreRejectedBy,
      rejectedAt: _ignoreRejectedAt,
      ...safeBody
    } = body;
    Object.assign(existing, safeBody);
    if (richFields) {
      if (body.imageItems !== undefined || body.images !== undefined || body.primaryImageId !== undefined) {
        existing.images = richFields.images;
        existing.imageItems = richFields.imageItems;
        existing.primaryImageId = richFields.primaryImageId;
      }
      if (body.highlights !== undefined) existing.highlights = richFields.highlights;
      if (body.descriptionHtml !== undefined || body.description !== undefined) {
        existing.description = richFields.description;
        existing.descriptionHtml = richFields.descriptionHtml;
      }
      if (body.faqs !== undefined) existing.faqs = richFields.faqs;
      if (body.returnExchangePolicy !== undefined) {
        existing.returnExchangePolicy = richFields.returnExchangePolicy;
        existing.returnPolicy = richFields.returnPolicy;
      }
    }
    if (existing.approvalStatus === 'APPROVED' && !(existing as any).isSuspended) {
      existing.isActive =
        requestedIsActive !== undefined ? Boolean(requestedIsActive) : existing.isActive !== false;
    } else {
      existing.isActive = false;
    }
    const updatedHierarchy = taxonomyService.resolveAndValidateProductTaxonomy(
      {
        mainCategoryId: body.mainCategoryId || body.mainCategorySlug || existing.mainCategoryId,
        childCategoryId: body.childCategoryId || body.categorySlug || body.categoryId || body.category || existing.childCategoryId || existing.categorySlug,
        productTypeId: body.productTypeId || body.productTypeSlug || body.subcategorySlug || body.subcategoryId || body.subcategory || (body as any).subCategory || existing.productTypeId || existing.subcategorySlug,
        brand: body.brand || existing.brand,
        brandId: body.brandId || existing.brandId,
      },
      { strictChildMatch: Boolean(body.mainCategoryId), tenantId }
    );
    if (updatedHierarchy.mainCategoryId && updatedHierarchy.childCategoryId) {
      existing.mainCategoryId = updatedHierarchy.mainCategoryId;
      existing.mainCategorySlug = updatedHierarchy.mainCategorySlug;
      existing.mainCategoryName = updatedHierarchy.mainCategoryName;
      existing.childCategoryId = updatedHierarchy.childCategoryId;
      existing.childCategorySlug = updatedHierarchy.childCategorySlug;
      existing.childCategoryName = updatedHierarchy.childCategoryName;
      existing.productTypeId = updatedHierarchy.productTypeId;
      existing.productTypeSlug = updatedHierarchy.productTypeSlug;
      existing.productTypeName = updatedHierarchy.productTypeName;
      existing.brandId = updatedHierarchy.brandId;
      existing.categoryId = updatedHierarchy.childCategoryId;
      existing.category = updatedHierarchy.childCategoryName;
      existing.categorySlug = updatedHierarchy.childCategorySlug;
      if (updatedHierarchy.productTypeId) {
        existing.subcategoryId = updatedHierarchy.productTypeId;
        existing.subcategory = updatedHierarchy.productTypeName;
        existing.subcategorySlug = updatedHierarchy.productTypeSlug;
      }
    }
    if (validatedEditAttrs) {
      existing.categoryAttributes = validatedEditAttrs.validatedAttributes;
      existing.specifications = {
        ...(existing.specifications || {}),
        ...validatedEditAttrs.specificationEntries,
        ...(body.specifications || {}),
      };
    } else if (body.categoryAttributes !== undefined || body.enforceCategoryFields === true) {
      const targetChildId = existing.childCategoryId || existing.categoryId || existing.categorySlug;
      const fv = taxonomyService.validateAndNormalizeCategoryAttributes(
        tenantId,
        targetChildId,
        body.categoryAttributes ?? existing.categoryAttributes,
        {
          strictRequired: !isDraft && (body.categoryAttributes !== undefined || body.enforceCategoryFields === true),
          productTypeId: existing.productTypeId,
          newLaunchCollectionId: matchedEditNewLaunchCol?.id,
          existingAttributes: existing.categoryAttributes,
        }
      );
      existing.categoryAttributes = fv.validatedAttributes;
      existing.specifications = {
        ...(existing.specifications || {}),
        ...fv.specificationEntries,
        ...(body.specifications || {}),
      };
    }
    const existingPkg = normalizeProductPackaging({
      unit: existing.unit,
      packSize: existing.packSize,
      size: (existing as any).size,
      specifications: existing.specifications,
      categoryAttributes: existing.categoryAttributes,
    });
    existing.unit = existingPkg.unit || existing.unit;
    existing.packSize = existingPkg.packSize || existing.packSize;
    if (existingPkg.size !== undefined) (existing as any).size = existingPkg.size;
    existing.specifications = existingPkg.specifications || existing.specifications;
    if (body.newLaunchCollectionId !== undefined) {
      existing.newLaunchCollectionId = matchedEditNewLaunchCol?.id || undefined;
      existing.newLaunchCollectionSlug = matchedEditNewLaunchCol?.slug || undefined;
      existing.newLaunchCollectionTitle = matchedEditNewLaunchCol?.title || undefined;
      if (matchedEditNewLaunchCol) existing.isNewLaunch = true;
    }
    existing.vendorId = vendor.id;
    if (validatedUpdateReward !== undefined) {
      existing.rewardPointsPerUnit = validatedUpdateReward;
      existing.rewardPoints = validatedUpdateReward;
    } else if (existing.rewardPointsPerUnit === undefined) {
      const preserved = Math.max(0, Math.floor(Number(existing.rewardPoints ?? 0) || 0));
      existing.rewardPointsPerUnit = preserved;
      existing.rewardPoints = preserved;
    }
    existing.sellingPrice = Number(existing.price);
    existing.discount = existing.mrp > existing.price
      ? Math.round(((existing.mrp - existing.price) / existing.mrp) * 100)
      : 0;

    const nowIso = new Date().toISOString();
    const wasRejected = existing.approvalStatus === 'REJECTED';
    const isResubmitting =
      (existing.approvalStatus === 'DRAFT' || wasRejected) &&
      !isDraft &&
      body.submitForApproval !== false;

    if (isResubmitting) {
      if (wasRejected && existing.rejectionReason) {
        const hist = Array.isArray((existing as any).rejectionHistory)
          ? [...(existing as any).rejectionHistory]
          : [];
        const alreadyRecorded = hist.some(
          (entry: any) =>
            entry?.reason === existing.rejectionReason &&
            entry?.rejectedAt === ((existing as any).rejectedAt || existing.updatedAt)
        );
        if (!alreadyRecorded) {
          hist.unshift({
            reason: existing.rejectionReason,
            rejectedAt: (existing as any).rejectedAt || existing.updatedAt || nowIso,
            rejectedBy: (existing as any).rejectedBy || 'Company Admin',
            version: existing.version || 1,
          });
        }
        (existing as any).rejectionHistory = hist;
      }
      existing.approvalStatus = 'PENDING_APPROVAL';
      existing.isActive = false;
      existing.rejectionReason = undefined;
      (existing as any).submittedAt = (existing as any).submittedAt || nowIso;
      (existing as any).lastSubmittedAt = nowIso;
      if (wasRejected) {
        (existing as any).resubmittedAt = nowIso;
      }
    }

    existing.version = nextVersion;
    existing.versionHistory.unshift({
      version: nextVersion,
      action: isResubmitting
        ? wasRejected
          ? 'RESUBMITTED_FOR_APPROVAL'
          : 'SUBMITTED_FOR_APPROVAL'
        : 'UPDATED',
      actor: vendor.email,
      timestamp: nowIso,
      snapshot: { name: existing.name, price: existing.price, mrp: existing.mrp, stockCount: existing.stockCount },
    });
    existing.auditLogs.unshift({
      id: `paud-${Date.now()}`,
      action: isResubmitting
        ? wasRejected
          ? 'PRODUCT_RESUBMITTED'
          : 'PRODUCT_SUBMITTED'
        : 'PRODUCT_UPDATED',
      actor: vendor.email,
      timestamp: nowIso,
    });
    existing.updatedAt = nowIso;

    syncVendorProductToCustomerCatalog(existing);
    await platformPersistenceService.upsert(PlatformProductModel, existing);

    if (existing.approvalStatus === 'PENDING_APPROVAL') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'PRODUCT',
        title: `${wasRejected ? 'Product Resubmitted' : 'Product Submitted'} for Approval: ${existing.name}`,
        message: `${vendor.storeName} ${wasRejected ? 'resubmitted' : 'submitted'} SKU ${existing.sku} for review.`,
        severity: 'INFO',
        actionUrl: '/product-approvals',
        metadata: { productId: existing.id, vendorId: vendor.id },
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'product.submitted', { product: existing }, tenantId);
    } else if (existing.approvalStatus === 'APPROVED' && existing.isActive) {
      realtimeBus.emitPublic(
        'inventory.updated',
        { productId: existing.id, sku: existing.sku, stockCount: existing.stockCount, inStock: existing.inStock },
        tenantId
      );
    }

    return {
      success: true,
      message: existing.approvalStatus === 'PENDING_APPROVAL'
        ? 'Product updated and submitted for Company Admin approval.'
        : 'Product updated and synchronized.',
      data: existing
    };
  }

  @Delete('products/:id')
  async deleteProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const prod = vendorProducts.find((p) => p.id === id);
    if (!prod) {
      throw new NotFoundException(`Product ${id} not found.`);
    }
    if (prod.vendorId !== vendor.id) {
      throw new ForbiddenException('Ownership violation: Cannot delete another vendor product.');
    }

    const removeIdx = vendorProducts.findIndex((p) => p.id === id);
    if (removeIdx !== -1) {
      vendorProducts.splice(removeIdx, 1);
    }
    const custIdx = dbStore.products.findIndex((p) => p.sku === prod.sku || p.slug === prod.slug || p.id === prod.id);
    if (custIdx !== -1) {
      dbStore.products.splice(custIdx, 1);
    }
    await platformPersistenceService.remove(PlatformProductModel, prod.id);
    realtimeBus.emitPublic('product.suspended', { productId: prod.id, sku: prod.sku }, vendor.tenantId || DEFAULT_TENANT_ID);

    return {
      success: true,
      message: 'Product removed from vendor catalog and customer catalog.'
    };
  }

  @Post('products/bulk-import')
  async bulkImportProducts(
    @Body() body: { products: Partial<VendorProduct>[]; isDraft?: boolean },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    if (!body.products || !Array.isArray(body.products) || body.products.length === 0) {
      throw new BadRequestException('Array of products required for bulk import.');
    }

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const isDraft = Boolean(body.isDraft);
    const approvalStatus = isDraft ? 'DRAFT' : 'PENDING_APPROVAL';
    const imported: VendorProduct[] = [];

    for (const item of body.products) {
      if (!item.name || !item.sku || !item.price) continue;
      const id = `vp-prod-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
      const stockCount = Math.max(0, Number(item.stockCount ?? 50));
      const prod: VendorProduct & Record<string, any> = {
        id,
        vendorId: vendor.id,
        tenantId,
        name: item.name,
        slug: `${item.name.toLowerCase().replace(/[^a-z0-9]+/g, '-')}-${id.slice(-4)}`,
        sku: item.sku,
        brand: item.brand || vendor.storeName || 'Buildora Verified',
        brandSlug: (item.brand || vendor.storeName || 'buildora').toLowerCase().replace(/\s+/g, '-'),
        category: item.category || 'Civil & Interiors',
        categorySlug: item.categorySlug || 'civil-concrete',
        categoryId: item.categorySlug || 'civil-concrete',
        categoryName: item.category || 'Civil & Interiors',
        subcategory: item.subcategory || 'General',
        subcategorySlug: item.subcategorySlug || 'general',
        description: item.description || '',
        images: item.images && item.images.length > 0 ? item.images : ['https://images.unsplash.com/photo-1590069261209-f8e9b8642343?auto=format&fit=crop&w=400&q=80'],
        price: Number(item.price),
        sellingPrice: Number(item.price),
        mrp: Number(item.mrp || item.price),
        discount: item.mrp && item.price ? Math.round(((Number(item.mrp) - Number(item.price)) / Number(item.mrp)) * 100) : 0,
        unit: item.unit || 'Piece',
        packSize: item.packSize || '1 Unit',
        gstRate: Number(item.gstRate) || 18,
        rating: 5.0,
        reviewCount: 0,
        inStock: stockCount > 0,
        stockCount,
        stock: stockCount,
        reservedStock: 0,
        lowStockThreshold: 10,
        isBulkEligible: Boolean(item.isBulkEligible),
        isNewLaunch: Boolean(item.isNewLaunch),
        bulkPricing: item.bulkPricing || [],
        variants: item.variants || [],
        specifications: item.specifications || {},
        deliverySpeedAvailable: ['ASAP_60', 'STANDARD'],
        approvalStatus,
        isActive: false,
        version: 1,
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString()
      };

      vendorProducts.unshift(prod);
      syncVendorProductToCustomerCatalog(prod);
      await platformPersistenceService.upsert(PlatformProductModel, prod);
      imported.push(prod);
    }

    if (!isDraft && imported.length > 0) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'PRODUCT',
        title: `Bulk Import: ${imported.length} Products Awaiting Review`,
        message: `${vendor.storeName} imported ${imported.length} catalog SKUs pending admin approval.`,
        severity: 'INFO',
        actionUrl: '/products',
      });
    }

    return {
      success: true,
      importedCount: imported.length,
      data: imported
    };
  }

  @Get('products/export')
  async exportProducts(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const mine = vendorProducts.filter((p) => p.vendorId === vendor.id);
    return {
      success: true,
      count: mine.length,
      data: mine
    };
  }

  @Put('products/:id/variants')
  async updateProductVariants(
    @Param('id') id: string,
    @Body() body: { variants: any[]; attributes?: any[] },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const prod = vendorProducts.find(
      (p) => (p.id === id || p.id === `vp-${id}` || p.sku === id) && p.vendorId === vendor.id
    );
    if (!prod) throw new NotFoundException('Product not found');

    prod.variants = body.variants || [];
    if (body.attributes) prod.attributes = body.attributes;
    prod.updatedAt = new Date().toISOString();

    syncVendorProductToCustomerCatalog(prod);
    await platformPersistenceService.upsert(PlatformProductModel, prod);
    if (prod.approvalStatus === 'APPROVED' && prod.isActive) {
      realtimeBus.emitPublic('product.updated', { product: prod }, vendor.tenantId || DEFAULT_TENANT_ID);
    }

    return {
      success: true,
      message: 'Product variants updated successfully.',
      variants: prod.variants,
      attributes: prod.attributes
    };
  }

  // ==========================================
  // 6. BULK PRICING TIERS
  // ==========================================
  @Get('products/:id/bulk-pricing')
  async getBulkPricing(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const prod = vendorProducts.find((p) => p.id === id && p.vendorId === vendor.id);
    if (!prod) throw new NotFoundException('Product not found');
    return {
      success: true,
      productName: prod.name,
      basePrice: prod.price,
      bulkPricing: prod.bulkPricing || []
    };
  }

  @Put('products/:id/bulk-pricing')
  async updateBulkPricing(
    @Param('id') id: string,
    @Body() body: { bulkPricing: BulkPriceTier[]; isBulkEligible?: boolean },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyProd = vendorProducts.find((p) => p.id === id);
    if (anyProd && anyProd.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: product belongs to another vendor.');
    }
    const prod = vendorProducts.find((p) => p.id === id && p.vendorId === vendor.id);
    if (!prod) throw new NotFoundException('Product not found');

    for (const tier of body.bulkPricing || []) {
      if (tier.minQuantity < 2) {
        throw new BadRequestException('Minimum quantity must be 2 or greater.');
      }
      if (tier.unitPrice >= prod.price) {
        throw new BadRequestException(`Bulk unit price (₹${tier.unitPrice}) must be lower than base price (₹${prod.price}).`);
      }
    }

    prod.bulkPricing = body.bulkPricing;
    if (body.isBulkEligible !== undefined) {
      prod.isBulkEligible = body.isBulkEligible;
    }
    prod.updatedAt = new Date().toISOString();
    syncVendorProductToCustomerCatalog(prod);
    await platformPersistenceService.upsert(PlatformProductModel, prod);

    return {
      success: true,
      message: 'Bulk pricing tiers updated and synchronized.',
      data: prod.bulkPricing
    };
  }

  @Get('bulk-pricing/all')
  async getAllBulkPricing(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const bulkProducts = vendorProducts.filter(
      (p) => p.vendorId === vendor.id && p.isBulkEligible && p.bulkPricing && p.bulkPricing.length > 0
    );
    return {
      success: true,
      count: bulkProducts.length,
      data: bulkProducts.map((p) => ({
        id: p.id,
        name: p.name,
        sku: p.sku,
        category: p.category,
        basePrice: p.price,
        mrp: p.mrp,
        bulkPricing: p.bulkPricing
      }))
    };
  }

  private buildVendorWarehouseAllocations(
    product: any,
    myWarehouses: any[],
    fallbackWh?: any
  ) {
    const totalPhysical = Math.max(0, Number(product.stockCount ?? product.stock ?? 0));
    const totalReserved = Math.max(0, Math.min(totalPhysical, Number(product.reservedStock ?? 0)));
    const ownedWhMap = new Map(myWarehouses.map((w: any) => [w.id, w]));
    const rawStocks: Record<string, number> =
      product.warehouseStocks && typeof product.warehouseStocks === 'object'
        ? product.warehouseStocks
        : {};

    let entries = Object.entries(rawStocks)
      .filter(([whId]) => ownedWhMap.has(whId))
      .map(([whId, qty]) => ({
        warehouseId: whId,
        physicalQty: Math.max(0, Number(qty || 0)),
      }));

    if (entries.length === 0) {
      const assignedWh =
        (product.warehouseId && ownedWhMap.get(product.warehouseId)) ||
        myWarehouses.find((w: any) => w.isPrimary) ||
        myWarehouses[0] ||
        fallbackWh;
      if (assignedWh) {
        entries = [{ warehouseId: assignedWh.id, physicalQty: totalPhysical }];
      }
    } else {
      const sumWh = entries.reduce((s, e) => s + e.physicalQty, 0);
      if (sumWh !== totalPhysical && totalPhysical > sumWh) {
        entries[0].physicalQty += totalPhysical - sumWh;
      }
    }

    const explicitRes = (product.warehouseReservedStocks || {}) as Record<string, number>;
    const hasExplicitRes = Object.keys(explicitRes).length > 0;
    let remainingReserved = totalReserved;
    const threshold = Number(product.lowStockThreshold ?? 10);

    return entries.map((e) => {
      const wh = ownedWhMap.get(e.warehouseId) || fallbackWh;
      let reservedQty = 0;
      if (hasExplicitRes && explicitRes[e.warehouseId] !== undefined) {
        reservedQty = Math.max(0, Math.min(e.physicalQty, Number(explicitRes[e.warehouseId] || 0)));
        remainingReserved = Math.max(0, remainingReserved - reservedQty);
      } else if (remainingReserved > 0) {
        reservedQty = Math.min(e.physicalQty, remainingReserved);
        remainingReserved = Math.max(0, remainingReserved - reservedQty);
      }
      const availableQty = Math.max(0, e.physicalQty - reservedQty);
      return {
        warehouseId: e.warehouseId,
        warehouseName: wh?.warehouseName || wh?.name || product.warehouseLocation || 'Primary Dispatch Depot',
        city: wh?.city || '',
        pincode: wh?.pincode || '',
        isPrimary: Boolean(wh?.isPrimary),
        isActive: wh ? wh.isActive !== false : true,
        physicalQty: e.physicalQty,
        reservedQty,
        availableQty,
        status:
          availableQty === 0
            ? 'OUT_OF_STOCK'
            : availableQty <= threshold
              ? 'LOW_STOCK'
              : 'IN_STOCK',
      };
    });
  }

  // ==========================================
  // 7. INVENTORY, WAREHOUSES & ATOMIC MOVEMENTS
  // ==========================================
  @Get('inventory')
  async getInventory(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('category') category?: string,
    @Query('warehouseId') warehouseId?: string,
    @Query('search') search?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const mine = vendorProducts.filter((p) => p.vendorId === vendor.id);
    const myWarehouses = vendorWarehouses.filter((w: any) => w.vendorId === vendor.id);
    const vendorPrimaryWh =
      myWarehouses.find((w: any) => w.isPrimary && w.isActive !== false) ||
      myWarehouses.find((w: any) => w.isActive !== false) ||
      myWarehouses[0];
    const tenantWarehouses = companyAdminDataService.getTenantWarehouses(tenantId);
    const fallbackDarkStore =
      tenantWarehouses.find((w: any) => w.id === vendor.businessInfo?.assignedDarkStoreId) ||
      tenantWarehouses[0];

    const allItems = mine.map((p: any) => {
      const reserved = Math.max(0, Number(p.reservedStock || 0));
      const stockCount = Math.max(0, Number(p.stockCount || 0));
      const available = Math.max(0, stockCount - reserved);
      const threshold = Number(p.lowStockThreshold ?? 10);
      const allocations = this.buildVendorWarehouseAllocations(p, myWarehouses, fallbackDarkStore);
      const primaryWhId =
        allocations[0]?.warehouseId ||
        vendorPrimaryWh?.id ||
        fallbackDarkStore?.id ||
        '';
      const warehouseStocks: Record<string, number> = {};
      const warehouseReservedStocks: Record<string, number> = {};
      for (const alloc of allocations) {
        warehouseStocks[alloc.warehouseId] = alloc.physicalQty;
        warehouseReservedStocks[alloc.warehouseId] = alloc.reservedQty;
      }
      const thumb =
        (Array.isArray(p.imageItems) && p.imageItems[0]?.url) ||
        (Array.isArray(p.images) && p.images[0]) ||
        null;

      return {
        productId: p.id,
        id: p.id,
        name: p.name,
        sku: p.sku,
        category: p.childCategoryName || p.category || '',
        productType: p.productTypeName || p.subcategory || '',
        unit: p.unit || 'Unit',
        packSize: p.packSize || '',
        weightGrams: p.weightGrams ?? null,
        image: thumb,
        stockCount,
        reservedStock: reserved,
        availableStock: available,
        lowStockThreshold: threshold,
        status:
          available === 0
            ? 'OUT_OF_STOCK'
            : available <= threshold
              ? 'LOW_STOCK'
              : 'IN_STOCK',
        approvalStatus: p.approvalStatus || 'DRAFT',
        isActive: p.isActive !== false,
        warehouse:
          allocations[0]?.warehouseName ||
          vendorPrimaryWh?.name ||
          vendor.businessInfo?.warehouseAddress ||
          'Primary Depot',
        warehouseId: primaryWhId,
        warehouseStocks,
        warehouseReservedStocks,
        warehouseAllocations: allocations,
        updatedAt: p.updatedAt || p.createdAt,
      };
    });

    const summary = {
      totalProducts: allItems.length,
      totalStockUnits: allItems.reduce((s, i) => s + i.stockCount, 0),
      totalAvailableUnits: allItems.reduce((s, i) => s + i.availableStock, 0),
      totalReservedUnits: allItems.reduce((s, i) => s + i.reservedStock, 0),
      inStockCount: allItems.filter((i) => i.status === 'IN_STOCK').length,
      lowStockCount: allItems.filter((i) => i.status === 'LOW_STOCK').length,
      outOfStockCount: allItems.filter((i) => i.status === 'OUT_OF_STOCK').length,
      reservedProductsCount: allItems.filter((i) => i.reservedStock > 0).length,
    };

    let filtered = [...allItems];
    const normalizedStatus = String(status || '').trim().toUpperCase();
    if (normalizedStatus === 'IN_STOCK') {
      filtered = filtered.filter((i) => i.status === 'IN_STOCK');
    } else if (normalizedStatus === 'LOW_STOCK') {
      filtered = filtered.filter((i) => i.status === 'LOW_STOCK');
    } else if (normalizedStatus === 'OUT_OF_STOCK') {
      filtered = filtered.filter((i) => i.status === 'OUT_OF_STOCK');
    } else if (normalizedStatus === 'RESERVED') {
      filtered = filtered.filter((i) => i.reservedStock > 0);
    }

    if (category && category.trim()) {
      const catLow = category.trim().toLowerCase();
      filtered = filtered.filter((i) => String(i.category).toLowerCase() === catLow);
    }

    if (warehouseId && warehouseId.trim()) {
      const targetWh = warehouseId.trim();
      filtered = filtered.filter((i) =>
        i.warehouseAllocations.some((a) => a.warehouseId === targetWh)
      );
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      filtered = filtered.filter(
        (i) =>
          i.name.toLowerCase().includes(q) ||
          i.sku.toLowerCase().includes(q) ||
          i.category.toLowerCase().includes(q)
      );
    }

    const totalFiltered = filtered.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const safeLimit = hasPagination ? Math.max(1, Math.min(100, Number(limitParam || 20))) : totalFiltered || 1;
    const totalPages = hasPagination ? Math.max(1, Math.ceil(totalFiltered / safeLimit)) : 1;
    const safePage = hasPagination ? Math.min(Math.max(1, Number(pageParam || 1)), totalPages) : 1;
    const paged = hasPagination
      ? filtered.slice((safePage - 1) * safeLimit, safePage * safeLimit)
      : filtered;

    return {
      success: true,
      total: totalFiltered,
      summary,
      ...(hasPagination ? { page: safePage, limit: safeLimit, totalPages } : {}),
      data: paged,
    };
  }

  @Post('inventory/adjust')
  async adjustStock(
    @Body()
    body: {
      productId: string;
      adjustmentType: 'ADD' | 'SUBTRACT' | 'SET';
      quantity: number;
      reason: string;
      warehouseId?: string;
      movementType?: 'INWARD' | 'DISPATCH' | 'ADJUSTMENT' | 'RETURN' | 'DAMAGED';
      referenceNumber?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);

    const idempotencyKey = String(idempotencyHeader || (body as any)?.idempotencyKey || '').trim();
    if (idempotencyKey) {
      const replayMovement = vendorStockMovements.find(
        (m: any) => m.vendorId === vendor.id && String(m.idempotencyKey || '') === idempotencyKey
      ) as any;
      if (replayMovement) {
        const currentProd = vendorProducts.find(
          (p) => p.id === replayMovement.productId && p.vendorId === vendor.id
        ) as any;
        const currStock = Number(currentProd?.stockCount ?? replayMovement.quantityAfter ?? 0);
        const currRes = Math.max(0, Number(currentProd?.reservedStock ?? 0));
        return {
          success: true,
          idempotentReplay: true,
          message: `Duplicate adjustment ignored for ${replayMovement.productName}.`,
          data: {
            productId: replayMovement.productId,
            newStock: currStock,
            reservedStock: currRes,
            availableStock: Math.max(0, currStock - currRes),
            inStock: Math.max(0, currStock - currRes) > 0,
            warehouseId: replayMovement.warehouseId,
            movement: replayMovement,
          },
        };
      }
    }

    const prod = vendorProducts.find((p) => p.id === body.productId && p.vendorId === vendor.id) as any;
    if (!prod) throw new NotFoundException('Product not found in your vendor catalog');

    if (!['ADD', 'SUBTRACT', 'SET'].includes(String(body.adjustmentType || ''))) {
      throw new BadRequestException('Invalid adjustmentType. Allowed: ADD, SUBTRACT, SET.');
    }

    const qty = Number(body.quantity);
    if (!Number.isFinite(qty) || qty < 0) {
      throw new BadRequestException('Valid non-negative adjustment quantity is required.');
    }
    if (body.adjustmentType !== 'SET' && qty <= 0) {
      throw new BadRequestException('Adjustment quantity must be greater than zero.');
    }

    const cleanReason = String(body.reason || '').trim();
    if (cleanReason.length < 3) {
      throw new BadRequestException('Adjustment reason is required (min 3 characters).');
    }

    const myWarehouses = vendorWarehouses.filter((w: any) => w.vendorId === vendor.id);
    let targetWh: any = null;
    if (body.warehouseId) {
      const requestedId = String(body.warehouseId).trim();
      const anyMatch = vendorWarehouses.find((w: any) => w.id === requestedId) as any;
      if (!anyMatch) {
        throw new BadRequestException('Selected dispatch location does not exist.');
      }
      if (anyMatch.vendorId !== vendor.id) {
        throw new ForbiddenException('Ownership violation: You cannot adjust stock at another vendor dispatch location.');
      }
      targetWh = anyMatch;
    } else {
      targetWh =
        (prod.warehouseId && myWarehouses.find((w: any) => w.id === prod.warehouseId)) ||
        myWarehouses.find((w: any) => w.isPrimary) ||
        myWarehouses[0];
    }

    const resolvedWhId = targetWh?.id || 'wh-default';
    const resolvedWhName = targetWh?.warehouseName || targetWh?.name || 'Primary Dispatch Depot';

    const prevAllocations = this.buildVendorWarehouseAllocations(prod, myWarehouses, targetWh);
    const currentWhMap: Record<string, number> = {};
    const currentResMap: Record<string, number> = {};
    for (const a of prevAllocations) {
      currentWhMap[a.warehouseId] = a.physicalQty;
      currentResMap[a.warehouseId] = a.reservedQty;
    }
    if (currentWhMap[resolvedWhId] === undefined) currentWhMap[resolvedWhId] = 0;
    if (currentResMap[resolvedWhId] === undefined) currentResMap[resolvedWhId] = 0;

    const prevWhQty = currentWhMap[resolvedWhId];
    const prevWhRes = currentResMap[resolvedWhId];
    let nextWhQty = prevWhQty;

    if (body.adjustmentType === 'ADD') {
      nextWhQty = prevWhQty + qty;
    } else if (body.adjustmentType === 'SUBTRACT') {
      if (qty > prevWhQty) {
        throw new BadRequestException(
          `Cannot deduct ${qty} units from ${resolvedWhName} (current physical stock: ${prevWhQty}). Negative stock is not allowed.`
        );
      }
      nextWhQty = prevWhQty - qty;
    } else {
      nextWhQty = qty;
    }

    if (nextWhQty < prevWhRes) {
      throw new BadRequestException(
        `Cannot reduce stock at ${resolvedWhName} to ${nextWhQty} below reserved quantity (${prevWhRes}).`
      );
    }

    currentWhMap[resolvedWhId] = nextWhQty;
    const nextTotalStock = Object.values(currentWhMap).reduce((s, n) => s + Number(n || 0), 0);
    const reservedStock = Math.max(0, Number(prod.reservedStock || 0));

    if (nextTotalStock < reservedStock) {
      throw new BadRequestException(
        `Cannot reduce total stock to ${nextTotalStock} below reserved order quantity (${reservedStock}).`
      );
    }

    const delta = nextWhQty - prevWhQty;
    prod.warehouseStocks = currentWhMap;
    prod.warehouseReservedStocks = currentResMap;
    prod.stockCount = nextTotalStock;
    prod.stock = nextTotalStock;
    const availableAfter = Math.max(0, nextTotalStock - reservedStock);
    prod.inStock = availableAfter > 0;
    prod.updatedAt = new Date().toISOString();

    syncVendorProductToCustomerCatalog(prod);
    await platformPersistenceService.upsert(PlatformProductModel, prod);

    const updatedAllocations = this.buildVendorWarehouseAllocations(prod, myWarehouses, targetWh);
    const movement: VendorStockMovement & Record<string, any> = {
      id: `sm-${Date.now()}-${Math.floor(100 + Math.random() * 900)}`,
      vendorId: vendor.id,
      productId: prod.id,
      productName: prod.name,
      sku: prod.sku,
      warehouseId: resolvedWhId,
      warehouseName: resolvedWhName,
      type: body.movementType || (delta > 0 ? 'INWARD' : 'ADJUSTMENT'),
      quantityDelta: delta,
      quantityBefore: prevWhQty,
      quantityAfter: nextWhQty,
      reason: cleanReason,
      referenceNumber: body.referenceNumber || `ADJ-${Date.now()}`,
      performedBy: vendor.name || vendor.email,
      ...(idempotencyKey ? { idempotencyKey } : {}),
      createdAt: new Date().toISOString(),
    };
    vendorStockMovements.unshift(movement);
    await platformPersistenceService.upsert(PlatformStockMovementModel, movement);

    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    realtimeBus.emitPublic(
      'inventory.updated',
      {
        productId: prod.id,
        sku: prod.sku,
        stockCount: nextTotalStock,
        availableStock: availableAfter,
        inStock: prod.inStock,
      },
      tenantId
    );
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'inventory.updated',
      {
        productId: prod.id,
        sku: prod.sku,
        stockCount: nextTotalStock,
        availableStock: availableAfter,
        warehouseId: resolvedWhId,
        movement,
      },
      tenantId
    );

    const threshold = Number(prod.lowStockThreshold ?? 10);
    if (availableAfter <= threshold) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'STOCK',
        title: availableAfter === 0 ? `Out of Stock: ${prod.name}` : `Low Stock Alert: ${prod.name}`,
        message: `${prod.name} (${prod.sku}) now has ${availableAfter} available unit(s).`,
        severity: availableAfter === 0 ? 'CRITICAL' : 'WARNING',
        actionUrl: '/inventory',
        metadata: { productId: prod.id, availableStock: availableAfter, warehouseId: resolvedWhId },
      });
    }

    return {
      success: true,
      message: `Stock updated for ${prod.name} at ${resolvedWhName}. New total: ${prod.stockCount}.`,
      data: {
        productId: prod.id,
        newStock: prod.stockCount,
        reservedStock,
        availableStock: availableAfter,
        inStock: prod.inStock,
        warehouseId: resolvedWhId,
        warehouseAllocations: updatedAllocations,
        movement,
      },
    };
  }

  @Get('inventory/movements')
  async getStockMovements(
    @Headers('authorization') authHeader?: string,
    @Query('productId') productId?: string,
    @Query('warehouseId') warehouseId?: string,
    @Query('type') type?: string,
    @Query('from') fromDate?: string,
    @Query('to') toDate?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    let movements = vendorStockMovements.filter(
      (m: any) => m.vendorId === vendor.id
    );
    if (productId && productId.trim()) {
      movements = movements.filter((m) => m.productId === productId.trim());
    }
    if (warehouseId && warehouseId.trim()) {
      movements = movements.filter((m) => m.warehouseId === warehouseId.trim());
    }
    if (type && type.trim() && type.trim().toUpperCase() !== 'ALL') {
      const upper = type.trim().toUpperCase();
      movements = movements.filter((m) => String(m.type || '').toUpperCase() === upper);
    }
    if (fromDate) {
      const fromTs = new Date(fromDate).getTime();
      if (!Number.isNaN(fromTs)) {
        movements = movements.filter((m) => new Date(m.createdAt || 0).getTime() >= fromTs);
      }
    }
    if (toDate) {
      const toTs = new Date(toDate).getTime() + 86400000 - 1;
      if (!Number.isNaN(toTs)) {
        movements = movements.filter((m) => new Date(m.createdAt || 0).getTime() <= toTs);
      }
    }

    const total = movements.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const safeLimit = hasPagination ? Math.max(1, Math.min(100, Number(limitParam || 25))) : total || 1;
    const totalPages = hasPagination ? Math.max(1, Math.ceil(total / safeLimit)) : 1;
    const safePage = hasPagination ? Math.min(Math.max(1, Number(pageParam || 1)), totalPages) : 1;
    const sliced = hasPagination
      ? movements.slice((safePage - 1) * safeLimit, safePage * safeLimit)
      : movements;

    return {
      success: true,
      count: total,
      total,
      ...(hasPagination ? { page: safePage, limit: safeLimit, totalPages } : {}),
      data: sliced,
    };
  }

  @Get('warehouses')
  async getWarehouses(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const mine = vendorWarehouses.filter(
      (w: any) => w.vendorId === vendor.id && w.ownershipType !== 'LEGACY_PLATFORM'
    );
    const myProds = vendorProducts.filter((p) => p.vendorId === vendor.id) as any[];
    const primaryWh =
      mine.find((w: any) => w.isPrimary && w.isActive !== false) ||
      mine.find((w: any) => w.isActive !== false) ||
      mine[0];
    const registeredBusinessAddress = extractVendorBusinessAddress(vendor);

    const enrichedAll = mine.map((wh: any) => {
      let skuCount = 0;
      let totalUnits = 0;
      let reservedUnits = 0;
      for (const p of myProds) {
        const ws = p.warehouseStocks || (primaryWh ? { [primaryWh.id]: Number(p.stockCount || 0) } : {});
        const rs = p.warehouseReservedStocks || {};
        const units = Number(ws[wh.id] ?? 0);
        const res = Number(rs[wh.id] ?? 0);
        if (units > 0 || res > 0 || (primaryWh?.id === wh.id && Object.keys(ws).length === 0)) {
          skuCount += 1;
          totalUnits += units;
          reservedUnits += res;
        }
      }
      const isWhActive = wh.isActive !== false && wh.status !== 'INACTIVE';
      const verificationStatus = String(
        wh.verificationStatus ||
          (wh.needsManualReview ? 'PENDING_VERIFICATION' : 'APPROVED')
      ).toUpperCase();
      return {
        ...wh,
        warehouseName: wh.warehouseName || wh.name,
        status: isWhActive ? 'ACTIVE' : 'INACTIVE',
        isActive: isWhActive,
        verificationStatus,
        pickupAvailable: wh.pickupAvailable !== false,
        skuCount,
        totalUnits,
        reservedUnits,
      };
    });

    const defaultWh =
      enrichedAll.find((w: any) => w.isPrimary && w.isActive) ||
      enrichedAll.find((w: any) => w.isPrimary) ||
      null;

    const summary = {
      totalWarehouses: enrichedAll.length,
      activeWarehouses: enrichedAll.filter((w: any) => w.isActive).length,
      inactiveWarehouses: enrichedAll.filter((w: any) => !w.isActive).length,
      pendingVerification: enrichedAll.filter((w: any) => w.verificationStatus === 'PENDING_VERIFICATION').length,
      approvedLocations: enrichedAll.filter((w: any) => w.verificationStatus === 'APPROVED').length,
      rejectedLocations: enrichedAll.filter((w: any) => w.verificationStatus === 'REJECTED').length,
      defaultWarehouseId: defaultWh?.id || null,
      defaultWarehouseName: defaultWh?.warehouseName || registeredBusinessAddress.addressLine || null,
    };

    let filtered = [...enrichedAll];
    const normStatus = String(status || '').trim().toUpperCase();
    if (normStatus === 'ACTIVE') {
      filtered = filtered.filter((w: any) => w.isActive);
    } else if (normStatus === 'INACTIVE') {
      filtered = filtered.filter((w: any) => !w.isActive);
    } else if (['PENDING_VERIFICATION', 'APPROVED', 'REJECTED'].includes(normStatus)) {
      filtered = filtered.filter((w: any) => w.verificationStatus === normStatus);
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      filtered = filtered.filter((w: any) =>
        [w.warehouseName, w.name, w.address, w.addressLine2, w.landmark, w.city, w.state, w.pincode, w.contactPerson]
          .filter(Boolean)
          .some((val) => String(val).toLowerCase().includes(q))
      );
    }

    const total = filtered.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const safeLimit = hasPagination ? Math.max(1, Math.min(100, Number(limitParam || 20))) : total || 1;
    const totalPages = hasPagination ? Math.max(1, Math.ceil(total / safeLimit)) : 1;
    const safePage = hasPagination ? Math.min(Math.max(1, Number(pageParam || 1)), totalPages) : 1;
    const sliced = hasPagination
      ? filtered.slice((safePage - 1) * safeLimit, safePage * safeLimit)
      : filtered;

    const tenantDarkStores = companyAdminDataService.getTenantWarehouses(tenantId);
    return {
      success: true,
      total,
      summary,
      registeredBusinessAddress,
      ...(hasPagination ? { page: safePage, limit: safeLimit, totalPages } : {}),
      data: sliced,
      darkStores: tenantDarkStores.length > 0 ? tenantDarkStores : Object.values(BENGALURU_WAREHOUSES)
    };
  }

  @Post('warehouses')
  async createWarehouse(
    @Body() body: Partial<VendorWarehouse> & Record<string, any>,
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);

    const idempotencyKey = String(idempotencyHeader || body.idempotencyKey || '').trim();
    if (idempotencyKey) {
      const replayWh = vendorWarehouses.find(
        (w: any) => w.vendorId === vendor.id && String(w.idempotencyKey || '') === idempotencyKey
      ) as any;
      if (replayWh) {
        return {
          success: true,
          idempotentReplay: true,
          message: 'Warehouse already created.',
          data: replayWh,
        };
      }
    }

    const cleanName = String(body.warehouseName || body.name || '').trim();
    if (!cleanName || cleanName.length < 2) {
      throw new BadRequestException('Warehouse name is required (min 2 characters).');
    }

    const dup = vendorWarehouses.find(
      (w: any) =>
        w.vendorId === vendor.id &&
        String(w.warehouseName || w.name || '').trim().toLowerCase() === cleanName.toLowerCase()
    );
    if (dup) {
      throw new BadRequestException(`A warehouse named "${cleanName}" is already registered under your vendor account.`);
    }

    const addrMeta = extractVendorBusinessAddress(vendor);
    const useRegistered = body.locationSource === 'registeredBusinessAddress';
    const hasCustomAddr = !useRegistered && Boolean(String(body.address || '').trim() && String(body.pincode || '').trim());
    const resolvedAddress = hasCustomAddr ? String(body.address).trim() : addrMeta.addressLine;
    const resolvedCity = (hasCustomAddr ? String(body.city || '').trim() : addrMeta.city) || addrMeta.city;
    const resolvedDistrict = (hasCustomAddr ? String(body.district || '').trim() : addrMeta.district) || addrMeta.district;
    const resolvedState = (hasCustomAddr ? String(body.state || '').trim() : addrMeta.state) || addrMeta.state;
    const resolvedPincode = (hasCustomAddr ? String(body.pincode || '').trim() : addrMeta.pincode) || addrMeta.pincode;
    const resolvedCountry = (hasCustomAddr ? String(body.country || '').trim() : addrMeta.country) || 'India';
    const nowIso = new Date().toISOString();

    const newWh: VendorWarehouse & Record<string, any> = {
      id: `vwh-${vendor.id}-${Date.now()}`,
      vendorId: vendor.id,
      tenantId: vendor.tenantId || DEFAULT_TENANT_ID,
      name: cleanName,
      warehouseName: cleanName,
      locationType: body.locationType || 'DISPATCH_WAREHOUSE',
      locationSource: hasCustomAddr ? 'vendorProvidedLocation' : 'registeredBusinessAddress',
      ownershipType: 'VENDOR_OWNED',
      needsManualReview: false,
      verificationStatus: 'APPROVED',
      address: resolvedAddress,
      addressLine2: body.addressLine2 ? String(body.addressLine2).trim() : undefined,
      landmark: body.landmark ? String(body.landmark).trim() : undefined,
      addressSnapshot: [resolvedAddress, body.addressLine2, resolvedCity, resolvedState, resolvedPincode].filter(Boolean).join(', '),
      city: resolvedCity,
      district: resolvedDistrict || undefined,
      state: resolvedState,
      pincode: resolvedPincode,
      country: resolvedCountry,
      latitude: typeof body.latitude === 'number' ? body.latitude : undefined,
      longitude: typeof body.longitude === 'number' ? body.longitude : undefined,
      contactPerson: body.contactPerson ? String(body.contactPerson).trim() : undefined,
      phone: body.phone ? String(body.phone).trim() : undefined,
      email: body.email ? String(body.email).trim() : undefined,
      description: body.description ? String(body.description).trim() : undefined,
      operatingDays: Array.isArray(body.operatingDays) ? body.operatingDays : ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'],
      openingTime: body.openingTime ? String(body.openingTime).trim() : '08:00',
      closingTime: body.closingTime ? String(body.closingTime).trim() : '20:00',
      pickupAvailable: body.pickupAvailable !== false,
      loadingInstructions: body.loadingInstructions ? String(body.loadingInstructions).trim() : undefined,
      isPrimary: Boolean(body.isPrimary) || !vendorWarehouses.some((w: any) => w.vendorId === vendor.id),
      isActive: true,
      status: 'ACTIVE',
      ...(idempotencyKey ? { idempotencyKey } : {}),
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    if (newWh.isPrimary) {
      vendorWarehouses.forEach((w: any) => {
        if (w.vendorId === vendor.id) w.isPrimary = false;
      });
    }
    vendorWarehouses.push(newWh);
    await platformPersistenceService.upsert(PlatformWarehouseModel, newWh);
    await syncVendorWarehousesForVendor(vendor, {
      incomingWarehouses: vendorWarehouses.filter((w: any) => w.vendorId === vendor.id),
      createDefaultIfEmpty: false,
      persist: false,
    });
    await vendorPersistenceService.saveVendorRecord(vendor);
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'warehouse.updated',
      { action: 'CREATED', warehouse: newWh },
      vendor.tenantId || DEFAULT_TENANT_ID
    );
    await platformNotificationService.dispatch({
      tenantId: vendor.tenantId || DEFAULT_TENANT_ID,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'WAREHOUSE',
      title: `Warehouse Added: ${newWh.warehouseName}`,
      message: `Dispatch location ${newWh.warehouseName} (${newWh.city} ${newWh.pincode}) is registered (${newWh.verificationStatus}).`,
      severity: 'INFO',
      actionUrl: `/warehouses/${newWh.id}`,
      metadata: {
        warehouseId: newWh.id,
        warehouseName: newWh.warehouseName,
        verificationStatus: newWh.verificationStatus,
      },
    });

    return {
      success: true,
      message: 'Warehouse added successfully.',
      data: newWh
    };
  }

  @Put('warehouses/:id')
  async updateWarehouse(
    @Param('id') id: string,
    @Body() body: Partial<VendorWarehouse> & Record<string, any>,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyWh = vendorWarehouses.find((w: any) => w.id === id) as any;
    if (!anyWh) throw new NotFoundException('Warehouse not found');
    if (anyWh.vendorId !== vendor.id) {
      throw new ForbiddenException('Ownership violation: Cannot modify another vendor warehouse.');
    }

    const resultingActive = body.isActive !== undefined ? Boolean(body.isActive) : anyWh.isActive !== false;
    if (body.isPrimary === true && !resultingActive) {
      throw new BadRequestException('Activate this dispatch location before setting it as default.');
    }

    if (body.isActive === false && anyWh.isActive !== false) {
      const hasOpenOrders = vendorOrders.some(
        (o: any) =>
          o.vendorId === vendor.id &&
          (o as any).pickupWarehouseId === id &&
          !['DELIVERED', 'CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
      );
      if (hasOpenOrders) {
        throw new BadRequestException(
          'Cannot deactivate this warehouse while open or unfulfilled orders depend on it.'
        );
      }
      const hasReservedInventory = vendorProducts.some(
        (p: any) =>
          p.vendorId === vendor.id &&
          Number((p.warehouseReservedStocks || {})[id] || 0) > 0
      );
      if (hasReservedInventory) {
        throw new BadRequestException(
          'Cannot deactivate this warehouse while reserved stock is held here for pending orders.'
        );
      }
    }

    if (body.isPrimary === true) {
      vendorWarehouses.forEach((w: any) => {
        if (w.vendorId === vendor.id) w.isPrimary = false;
      });
    }

    const safeUpdates: Record<string, any> = {};
    for (const k of [
      'name',
      'warehouseName',
      'locationType',
      'address',
      'addressLine2',
      'landmark',
      'city',
      'district',
      'state',
      'pincode',
      'country',
      'latitude',
      'longitude',
      'contactPerson',
      'phone',
      'email',
      'description',
      'operatingDays',
      'openingTime',
      'closingTime',
      'pickupAvailable',
      'loadingInstructions',
      'isPrimary',
      'isActive',
      'locationSource',
    ]) {
      if ((body as any)[k] !== undefined) safeUpdates[k] = (body as any)[k];
    }
    if (safeUpdates.name || safeUpdates.warehouseName) {
      const nextName = String(safeUpdates.warehouseName || safeUpdates.name).trim();
      if (nextName.length < 2) throw new BadRequestException('Warehouse name must be at least 2 characters.');
      const dupName = vendorWarehouses.find(
        (w: any) =>
          w.id !== id &&
          w.vendorId === vendor.id &&
          String(w.warehouseName || w.name || '').trim().toLowerCase() === nextName.toLowerCase()
      );
      if (dupName) {
        throw new BadRequestException(`Another warehouse named "${nextName}" already exists under your account.`);
      }
      safeUpdates.name = nextName;
      safeUpdates.warehouseName = nextName;
    }
    if (safeUpdates.isActive !== undefined) {
      safeUpdates.status = safeUpdates.isActive ? 'ACTIVE' : 'INACTIVE';
      if (!safeUpdates.isActive && anyWh.isPrimary) {
        safeUpdates.isPrimary = false;
        const otherActive = vendorWarehouses.find(
          (w: any) => w.vendorId === vendor.id && w.id !== id && w.isActive !== false
        ) as any;
        if (otherActive) {
          otherActive.isPrimary = true;
          await platformPersistenceService.upsert(PlatformWarehouseModel, otherActive);
        }
      }
    }
    if (String(anyWh.verificationStatus || '').toUpperCase() === 'REJECTED') {
      safeUpdates.verificationStatus = 'PENDING_VERIFICATION';
      safeUpdates.rejectionReason = undefined;
    }

    Object.assign(anyWh, safeUpdates, {
      vendorId: vendor.id,
      tenantId: anyWh.tenantId || vendor.tenantId || DEFAULT_TENANT_ID,
      ownershipType: 'VENDOR_OWNED',
      updatedAt: new Date().toISOString(),
    });
    anyWh.addressSnapshot = [anyWh.address, anyWh.addressLine2, anyWh.city, anyWh.state, anyWh.pincode]
      .filter(Boolean)
      .join(', ');

    await platformPersistenceService.upsert(PlatformWarehouseModel, anyWh);
    await syncVendorWarehousesForVendor(vendor, {
      incomingWarehouses: vendorWarehouses.filter((w: any) => w.vendorId === vendor.id),
      createDefaultIfEmpty: false,
      persist: false,
    });
    await vendorPersistenceService.saveVendorRecord(vendor);
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'warehouse.updated',
      { action: 'UPDATED', warehouse: anyWh },
      vendor.tenantId || DEFAULT_TENANT_ID
    );
    await platformNotificationService.dispatch({
      tenantId: vendor.tenantId || DEFAULT_TENANT_ID,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'WAREHOUSE',
      title: `Warehouse Updated: ${anyWh.warehouseName || anyWh.name}`,
      message: `Dispatch hub is ${anyWh.isActive ? 'ACTIVE' : 'INACTIVE'} (${anyWh.verificationStatus || 'APPROVED'}).`,
      severity: anyWh.isActive ? 'INFO' : 'WARNING',
      actionUrl: `/warehouses/${anyWh.id}`,
      metadata: {
        warehouseId: anyWh.id,
        warehouseName: anyWh.warehouseName || anyWh.name,
        status: anyWh.isActive ? 'ACTIVE' : 'INACTIVE',
        verificationStatus: anyWh.verificationStatus,
      },
    });

    return {
      success: true,
      message: 'Warehouse updated successfully.',
      data: anyWh
    };
  }

  @Delete('warehouses/:id')
  async deleteWarehouse(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const target = vendorWarehouses.find((w: any) => w.id === id) as any;
    if (!target) throw new NotFoundException('Warehouse not found');
    if (target.vendorId !== vendor.id) {
      throw new ForbiddenException('Ownership violation: Cannot delete another vendor warehouse.');
    }

    const hasOpenOrders = vendorOrders.some(
      (o: any) =>
        o.vendorId === vendor.id &&
        (o as any).pickupWarehouseId === id &&
        !['DELIVERED', 'CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    if (hasOpenOrders) {
      throw new BadRequestException(
        'Cannot remove or deactivate a warehouse while open orders await pickup here.'
      );
    }

    const isReferencedInHistoryOrStock =
      dbStore.shipments.some((s: any) => s.pickupWarehouseId === id) ||
      vendorOrders.some((o: any) => (o as any).pickupWarehouseId === id) ||
      vendorProducts.some(
        (p: any) =>
          p.vendorId === vendor.id &&
          (p.warehouseId === id || Number((p.warehouseStocks || {})[id] || 0) > 0)
      );

    if (isReferencedInHistoryOrStock) {
      target.isActive = false;
      target.status = 'INACTIVE';
      target.isPrimary = false;
      target.updatedAt = new Date().toISOString();
      await platformPersistenceService.upsert(PlatformWarehouseModel, target);
      await syncVendorWarehousesForVendor(vendor, {
        incomingWarehouses: vendorWarehouses.filter((w: any) => w.vendorId === vendor.id),
        createDefaultIfEmpty: false,
        persist: false,
      });
      await vendorPersistenceService.saveVendorRecord(vendor);
      realtimeBus.emitVendorAndAdmin(
        vendor.id,
        'warehouse.updated',
        { action: 'DEACTIVATED', warehouse: target },
        vendor.tenantId || DEFAULT_TENANT_ID
      );
      return {
        success: true,
        deactivatedInstead: true,
        message: 'Warehouse has historical shipments or linked stock, so it was deactivated instead of deleted.',
      };
    }

    const removeIdx = vendorWarehouses.findIndex((w) => w.id === id);
    if (removeIdx !== -1) {
      vendorWarehouses.splice(removeIdx, 1);
    }
    await platformPersistenceService.remove(PlatformWarehouseModel, id);
    await syncVendorWarehousesForVendor(vendor, {
      incomingWarehouses: vendorWarehouses.filter((w: any) => w.vendorId === vendor.id),
      createDefaultIfEmpty: false,
      persist: false,
    });
    await vendorPersistenceService.saveVendorRecord(vendor);
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'warehouse.updated',
      { action: 'DELETED', warehouseId: id },
      vendor.tenantId || DEFAULT_TENANT_ID
    );
    return { success: true, message: 'Warehouse removed successfully.' };
  }

  // ==========================================
  // 8. VENDOR DIRECT FULFILMENT ORDERS WORKFLOW
  // ==========================================
  private normalizeVendorStatusBucket(status?: string): string {
    const st = String(status || 'NEW').toUpperCase();
    if (['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED', 'PAYMENT_PENDING'].includes(st)) return 'NEW';
    if (['VENDOR_ACCEPTED', 'ACCEPTED', 'CONFIRMED'].includes(st)) return 'ACCEPTED';
    if (['PREPARING', 'PICKING_IN_PROGRESS', 'PACKING_IN_PROGRESS', 'PROCESSING', 'PACKED'].includes(st)) return 'PREPARING';
    if (['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(st)) return 'READY_FOR_PICKUP';
    if (['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT'].includes(st)) return 'PICKED_UP';
    if (st === 'OUT_FOR_DELIVERY') return 'OUT_FOR_DELIVERY';
    if (['DELIVERED', 'COMPLETED'].includes(st)) return 'DELIVERED';
    if (['REJECTED', 'CANCELLED'].includes(st)) return 'REJECTED_CANCELLED';
    return st;
  }

  private extractIdempotencyKey(idempotencyHeader?: string, body?: any): string {
    return String(idempotencyHeader || body?.idempotencyKey || '').trim();
  }

  private findOrderIdempotencyReplay(
    vendor: any,
    tenantId: string,
    id: string,
    fieldName: string,
    idempotencyKey: string
  ) {
    if (!idempotencyKey) return null;
    return (
      (vendorOrders.find(
        (o) =>
          (o.id === id || o.orderNumber === id) &&
          o.vendorId === vendor.id &&
          (o.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          String((o as any)[fieldName] || '') === idempotencyKey
      ) as any) || null
    );
  }

  private async persistOrderIdempotencyKey(order: any, fieldName: string, idempotencyKey: string) {
    if (!idempotencyKey || !order) return;
    order[fieldName] = idempotencyKey;
    await platformPersistenceService.upsert(PlatformOrderModel, order);
  }

  private enrichVendorOrder(o: any, vendor: any, tenantId: string) {
    const master = dbStore.orders.find((m: any) => m.orderNumber === o.orderNumber) as any;
    const shipment = fulfilmentLifecycleService.getOrderShipments(o.orderNumber, o.id)[0] || null;
    const invoice = gstInvoiceService.getExistingVendorInvoice(o.id) || null;
    const myProds = vendorProducts.filter((p) => p.vendorId === vendor.id);
    const pickupCtx = fulfilmentLifecycleService.resolveVendorOrderPickupContext(
      vendor.id,
      o,
      o.pickupWarehouseId || shipment?.pickupWarehouseId
    );
    const activeWarehouses = vendorWarehouses
      .filter(
        (w: any) =>
          w.vendorId === vendor.id &&
          w.ownershipType !== 'LEGACY_PLATFORM' &&
          w.isActive !== false &&
          w.status !== 'INACTIVE'
      )
      .map((w: any) => ({
        id: w.id,
        name: w.warehouseName || w.name || 'Pickup Location',
        city: w.city || vendor?.businessInfo?.address?.city || 'Bengaluru',
        state: w.state || vendor?.businessInfo?.address?.state || 'Karnataka',
        pincode: w.pincode || vendor?.businessInfo?.address?.pincode || '560001',
        address: w.addressSnapshot || [w.address, w.city, w.state, w.pincode].filter(Boolean).join(', '),
        isPrimary: Boolean(w.isPrimary),
      }));

    const paymentMethod = String(master?.paymentMethod || o.paymentMethod || 'COD').toUpperCase();
    const paymentStatus = String(master?.paymentStatus || o.paymentStatus || (paymentMethod === 'COD' ? 'PENDING' : 'PAID')).toUpperCase();
    const bucket = this.normalizeVendorStatusBucket(o.status);

    const enrichedItems = (o.items || []).map((item: any) => {
      const vp = myProds.find(
        (p: any) =>
          p.id === item.productId ||
          p.id === `vp-${item.productId}` ||
          p.id.replace(/^vp-/, '') === item.productId ||
          (item.sku && p.sku === item.sku)
      ) as any;
      const cp = dbStore.products.find(
        (p: any) =>
          p.id === item.productId ||
          `vp-${p.id}` === item.productId ||
          (item.sku && p.sku === item.sku)
      ) as any;
      const primary = vp || cp;
      const qty = Math.max(1, Number(item.quantity || 1));
      const stockCount = Number(primary?.stockCount ?? primary?.stock ?? 0);
      const reservedStock = Number(primary?.reservedStock ?? 0);
      const availableStock = Math.max(0, stockCount - reservedStock);

      let stockReservationStatus: 'RESERVED' | 'DEDUCTED' | 'RELEASED' | 'INSUFFICIENT' | 'UNAVAILABLE' = 'UNAVAILABLE';
      if (!primary) {
        stockReservationStatus = 'UNAVAILABLE';
      } else if (o.stockReleased || master?.stockReleased || bucket === 'REJECTED_CANCELLED') {
        stockReservationStatus = 'RELEASED';
      } else if (master?.stockReservedOnly) {
        stockReservationStatus = reservedStock >= qty && stockCount >= qty ? 'RESERVED' : 'INSUFFICIENT';
      } else if (o.stockReservationConfirmed || ['ACCEPTED', 'PREPARING', 'READY_FOR_PICKUP', 'PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED'].includes(bucket)) {
        stockReservationStatus = 'RESERVED';
      } else if (paymentMethod === 'COD' && master) {
        stockReservationStatus = 'DEDUCTED';
      } else {
        stockReservationStatus = availableStock >= qty ? 'RESERVED' : 'INSUFFICIENT';
      }

      const gstRate = Number(item.gstRate ?? vp?.gstRate ?? cp?.gstRate ?? 18);
      const unitPrice = Number(item.unitPrice ?? item.price ?? 0);
      const lineTotal = Math.round(Number(item.totalAmount ?? item.totalPrice ?? unitPrice * qty));
      const gstAmount =
        typeof item.gstAmount === 'number'
          ? Number(item.gstAmount)
          : Math.round(lineTotal * (gstRate / (100 + gstRate)));
      const taxableAmount =
        typeof item.taxableAmount === 'number'
          ? Number(item.taxableAmount)
          : Math.max(0, lineTotal - gstAmount);

      const whStocks = vp?.warehouseStocks;
      const eligibleLocationIds =
        whStocks && typeof whStocks === 'object' && Object.keys(whStocks).length > 0
          ? Object.entries(whStocks)
              .filter(([, count]) => Number(count) >= qty)
              .map(([whId]) => whId)
          : pickupCtx.eligibleWarehouseIds;

      const itemSpecs = vp?.specifications || cp?.specifications || item.specifications;
      const itemWeightKg =
        typeof (item.weightKg ?? vp?.weightKg ?? cp?.weightKg) === 'number'
          ? Number(item.weightKg ?? vp?.weightKg ?? cp?.weightKg)
          : undefined;
      const itemDimensions =
        item.dimensions ||
        vp?.dimensions ||
        cp?.dimensions ||
        itemSpecs?.Dimensions ||
        itemSpecs?.dimensions ||
        undefined;
      const itemHandling =
        item.handlingInstructions ||
        vp?.handlingInstructions ||
        cp?.handlingInstructions ||
        itemSpecs?.['Handling Instructions'] ||
        itemSpecs?.handlingInstructions ||
        undefined;
      const itemLoading =
        item.loadingInstructions ||
        vp?.loadingInstructions ||
        cp?.loadingInstructions ||
        itemSpecs?.['Loading Instructions'] ||
        itemSpecs?.loadingInstructions ||
        undefined;
      const itemFragile =
        typeof (item.fragile ?? vp?.fragile ?? cp?.fragile) === 'boolean'
          ? Boolean(item.fragile ?? vp?.fragile ?? cp?.fragile)
          : undefined;

      return {
        ...item,
        brand: item.brand || vp?.brand || cp?.brand || 'Verified Brand',
        unit: item.unit || vp?.unit || cp?.unit || 'Unit',
        packSize: item.packSize || vp?.packSize || cp?.packSize || undefined,
        hsnCode: item.hsnCode || vp?.hsnCode || cp?.hsnCode || '—',
        gstRate,
        unitPrice,
        taxableAmount,
        gstAmount,
        totalAmount: lineTotal,
        image: item.image || vp?.images?.[0] || cp?.images?.[0] || '',
        weightKg: itemWeightKg,
        dimensions: itemDimensions,
        fragile: itemFragile,
        handlingInstructions: itemHandling,
        loadingInstructions: itemLoading,
        specifications: itemSpecs,
        stockCount,
        reservedStock,
        availableStock,
        stockReservationStatus,
        eligibleLocationIds,
      };
    });

    const computedSubtotal =
      Number(o.subtotal || 0) ||
      enrichedItems.reduce((s: number, it: any) => s + Number(it.taxableAmount || 0), 0);
    const computedGst =
      Number(o.gstAmount ?? o.gstTotal ?? 0) ||
      enrichedItems.reduce((s: number, it: any) => s + Number(it.gstAmount || 0), 0);
    const computedTotal =
      Number(o.totalAmount || 0) ||
      enrichedItems.reduce((s: number, it: any) => s + Number(it.totalAmount || 0), 0) ||
      computedSubtotal + computedGst;

    const readyOrBeyondStages = new Set([
      'READY_FOR_PICKUP',
      'READY_FOR_DISPATCH',
      'ASSIGNED',
      'PICKED_UP',
      'DISPATCHED',
      'IN_TRANSIT',
      'OUT_FOR_DELIVERY',
      'DELIVERED',
      'COMPLETED',
      'FAILED_ATTEMPT',
    ]);
    const statusUpper = String(o.status || '').toUpperCase();
    const dispatchAssign =
      (companyAdminDataService.dispatchAssignments.get(o.id) as any) ||
      (companyAdminDataService.dispatchAssignments.get(o.orderNumber) as any);
    const hasScopedAssign =
      Boolean(shipment?.partnerId) ||
      (readyOrBeyondStages.has(statusUpper) &&
        dispatchAssign &&
        (!dispatchAssign.vendorOrderId || dispatchAssign.vendorOrderId === o.id));
    const assignedPartnerName = shipment?.partnerName || dispatchAssign?.partnerName;
    const deliveryPartner =
      hasScopedAssign && (shipment?.driverName || dispatchAssign?.driverName || shipment?.partnerName)
        ? {
            partnerId: shipment?.partnerId || dispatchAssign?.partnerId,
            partnerName: assignedPartnerName || 'Delivery Partner Fleet',
            driverName: shipment?.driverName || dispatchAssign?.driverName,
            driverPhone: shipment?.driverPhone || dispatchAssign?.driverPhone,
            vehicleNumber: shipment?.vehicleNumber || dispatchAssign?.vehicleNumber,
            vehicleType: shipment?.vehicleType || dispatchAssign?.vehicleType,
            assignmentStatus: shipment?.status || dispatchAssign?.status || 'ASSIGNED',
            assignedAt: dispatchAssign?.assignedAt || shipment?.updatedAt,
            pickedUpAt: shipment?.dispatchedAt || o.pickedUpAt,
            deliveredAt: shipment?.deliveredAt || o.deliveredAt,
          }
        : null;

    const deliveryAddress = master?.deliveryAddress || o.deliveryAddress || {};
    const pickupLocation = {
      warehouseId: pickupCtx.pickupWarehouseId,
      warehouseName: pickupCtx.pickupWarehouseName,
      address: pickupCtx.pickupAddress,
      city: pickupCtx.city,
      state: pickupCtx.state,
      pincode: pickupCtx.pincode,
      locationStockMapped: pickupCtx.locationStockMapped,
      warning: pickupCtx.warning,
      eligibleWarehouseIds: pickupCtx.eligibleWarehouseIds,
      activeWarehouses,
    };

    const eligiblePartnersCount =
      (shipment as any)?.eligiblePartnersCount ??
      fulfilmentLifecycleService.matchEligibleDeliveryPartners(
        tenantId,
        pickupCtx.pincode,
        deliveryAddress?.pincode,
        Number(shipment?.totalWeightKg || 50)
      ).length;

    const parentVendorCount = new Set(
      vendorOrders
        .filter((x) => x.orderNumber === o.orderNumber)
        .map((x) => x.vendorId)
    ).size;

    const configuredWeightKg = Number(
      shipment?.totalWeightKg || o.packingDetails?.totalWeightKg || 0
    );
    const recommendedVehicle =
      shipment?.vehicleType ||
      (configuredWeightKg > 0
        ? VEHICLE_CAPACITY_SPECS.find((v) => v.maxWeightKg >= configuredWeightKg)?.label ||
          'Heavy Goods Vehicle'
        : undefined);

    const rawUpper = String(o.status || 'NEW').toUpperCase();
    const hasStockIssue = enrichedItems.some(
      (it: any) =>
        it.stockReservationStatus === 'INSUFFICIENT' ||
        it.stockReservationStatus === 'UNAVAILABLE'
    );
    const isPaymentBlocking =
      paymentMethod !== 'COD' && ['FAILED', 'CANCELLED', 'PENDING'].includes(paymentStatus);
    const cannotAcceptReason =
      rawUpper === 'CANCELLED'
        ? 'Cancelled orders cannot be accepted.'
        : rawUpper === 'REJECTED'
          ? 'Rejected orders cannot be accepted.'
          : !['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED'].includes(rawUpper) ||
              Boolean(o.stockReservationConfirmed)
            ? 'Order is already accepted or beyond acceptance stage.'
            : isPaymentBlocking
              ? `Online payment status is ${paymentStatus}. Acceptance is locked until payment succeeds.`
              : hasStockIssue
                ? 'Insufficient live stock for one or more ordered items.'
                : undefined;

    const allowedActions = {
      canAccept: !cannotAcceptReason,
      canReject: ['NEW', 'ACCEPTED', 'PREPARING', 'READY_FOR_PICKUP'].includes(bucket),
      canStartPreparing: ['VENDOR_ACCEPTED', 'ACCEPTED'].includes(rawUpper),
      canConfirmPicking: ['VENDOR_ACCEPTED', 'ACCEPTED', 'PREPARING', 'PICKING_IN_PROGRESS'].includes(rawUpper),
      canConfirmPacking: [
        'VENDOR_ACCEPTED',
        'ACCEPTED',
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PROCESSING',
        'PACKING_IN_PROGRESS',
        'PACKED',
      ].includes(rawUpper),
      canMarkReadyForPickup: [
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PACKING_IN_PROGRESS',
        'PROCESSING',
        'PACKED',
      ].includes(rawUpper),
      canViewPackingSlip: true,
      cannotAcceptReason,
    };

    return {
      ...o,
      statusBucket: bucket,
      subtotal: computedSubtotal,
      gstTotal: computedGst,
      gstAmount: computedGst,
      discountAmount: Number(o.discount || 0),
      shippingCharges: Number(o.shippingCharges || 0),
      totalAmount: computedTotal,
      parentOrderTotal: Number(master?.totalAmount ?? computedTotal),
      isMultiVendorOrder: parentVendorCount > 1,
      deliveryInstructions:
        master?.deliveryInstructions ||
        o.deliveryInstructions ||
        deliveryAddress?.instructions ||
        '',
      cancellationReason: master?.cancellationReason || o.cancellationReason,
      cancelledAt: master?.cancelledAt || o.cancelledAt,
      items: enrichedItems,
      packingDetails: o.packingDetails || null,
      pickingStartedAt: o.pickingStartedAt || null,
      pickingCompletedAt: o.pickingCompletedAt || null,
      packedAt: o.packedAt || o.packingDetails?.packedAt || null,
      hasShortage: Boolean(o.hasShortage),
      shortageReport: Array.isArray(o.shortageReport) ? o.shortageReport : [],
      recommendedVehicle,
      allowedActions,
      paymentMethod,
      paymentStatus,
      refundStatus: master?.refundStatus || o.refundStatus,
      deliverySpeed: master?.deliverySpeed || o.deliveryOption || 'ASAP_60',
      deliveryAddress,
      customerName: master?.customerName || o.customerName || deliveryAddress?.recipientName || 'Customer',
      customerPhone: master?.customerPhone || o.customerPhone || deliveryAddress?.mobile || '',
      buyerGstin: master?.gstin || o.buyerGstin,
      companyName: master?.companyName || o.companyName,
      pickupWarehouseId: pickupCtx.pickupWarehouseId,
      pickupWarehouseName: pickupCtx.pickupWarehouseName,
      pickupAddressSnapshot: pickupCtx.pickupAddress,
      pickupLocation,
      deliveryPartner,
      eligiblePartnersCount,
      shipment,
      invoice: invoice && String(invoice.status || '').toUpperCase() !== 'CANCELLED' ? invoice : null,
    };
  }

  @Get('orders')
  async getOrders(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('paymentStatus') paymentStatus?: string,
    @Query('paymentMethod') paymentMethod?: string,
    @Query('date') date?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('sort') sort?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;

    // Deduplicate vendor splits belonging strictly to this vendor + tenant
    const sortDir = String(sort || 'newest').trim().toLowerCase() === 'oldest' ? 1 : -1;
    const allEnriched = this.getDeduplicatedVendorOrders(vendor.id, tenantId)
      .map((o) => this.enrichVendorOrder(o, vendor, tenantId))
      .sort(
        (a, b) =>
          sortDir * String(a.createdAt || '').localeCompare(String(b.createdAt || ''))
      );

    // Compute live backend summary counts across all vendor orders before filtering
    const countOrderBuckets = (list: any[]) => ({
      totalOrders: list.length,
      newOrders: list.filter((o) => o.statusBucket === 'NEW').length,
      accepted: list.filter((o) => o.statusBucket === 'ACCEPTED').length,
      preparing: list.filter((o) => o.statusBucket === 'PREPARING').length,
      readyForPickup: list.filter((o) => o.statusBucket === 'READY_FOR_PICKUP').length,
      pickedUp: list.filter((o) => o.statusBucket === 'PICKED_UP').length,
      outForDelivery: list.filter((o) => o.statusBucket === 'OUT_FOR_DELIVERY').length,
      delivered: list.filter((o) => o.statusBucket === 'DELIVERED').length,
      rejectedCount: list.filter((o) => String(o.status || '').toUpperCase() === 'REJECTED').length,
      cancelledCount: list.filter((o) => String(o.status || '').toUpperCase() === 'CANCELLED').length,
      rejectedCancelled: list.filter((o) => o.statusBucket === 'REJECTED_CANCELLED').length,
    });

    const summaryCounts = countOrderBuckets(allEnriched);

    let dateFiltered = [...allEnriched];
    if (date && date.trim()) {
      const targetDay = date.trim().slice(0, 10);
      dateFiltered = dateFiltered.filter((o) => String(o.createdAt || '').slice(0, 10) === targetDay);
    } else if (dateFrom || dateTo) {
      dateFiltered = dateFiltered.filter((o) =>
        this.matchesReportDateWindow(o.createdAt, dateFrom, dateTo)
      );
    }
    const periodSummaryCounts = countOrderBuckets(dateFiltered);

    let orders = [...dateFiltered];
    if (status && status.toUpperCase() !== 'ALL') {
      const target = status.trim().toUpperCase();
      orders = orders.filter(
        (o) =>
          o.statusBucket === target ||
          String(o.status || '').toUpperCase() === target
      );
    }

    if (paymentStatus && paymentStatus.toUpperCase() !== 'ALL') {
      const ps = paymentStatus.trim().toUpperCase();
      orders = orders.filter((o) => String(o.paymentStatus || '').toUpperCase() === ps);
    }

    if (paymentMethod && paymentMethod.toUpperCase() !== 'ALL') {
      const pm = paymentMethod.trim().toUpperCase();
      orders = orders.filter((o) => String(o.paymentMethod || '').toUpperCase() === pm);
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      orders = orders.filter(
        (o) =>
          String(o.orderNumber || o.id).toLowerCase().includes(q) ||
          String(o.id || '').toLowerCase().includes(q) ||
          String(o.customerName || '').toLowerCase().includes(q) ||
          String(o.customerPhone || '').toLowerCase().includes(q) ||
          (o.items || []).some(
            (i: any) =>
              String(i.name || '').toLowerCase().includes(q) ||
              String(i.sku || '').toLowerCase().includes(q)
          )
      );
    }

    const total = orders.length;
    const limit = Math.max(1, Math.min(100, Number(limitParam || 50)));
    const page = Math.max(1, Number(pageParam || 1));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const startIdx = (Math.min(page, totalPages) - 1) * limit;
    const paginated = orders.slice(startIdx, startIdx + limit);

    return {
      success: true,
      total,
      page: Math.min(page, totalPages),
      limit,
      totalPages,
      summaryCounts,
      periodSummaryCounts,
      data: paginated,
    };
  }

  @Get('orders/:id')
  async getOrderById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const anyOrder = vendorOrders.find((o) => o.id === id || o.orderNumber === id) as any;
    const owned = vendorOrders.find(
      (o) =>
        (o.id === id || o.orderNumber === id) &&
        o.vendorId === vendor.id &&
        (o.tenantId || DEFAULT_TENANT_ID) === tenantId
    ) as any;
    if (!owned) {
      if (anyOrder) {
        throw new ForbiddenException('Access denied: this order belongs to another vendor or tenant.');
      }
      throw new NotFoundException('Order not found for your vendor account');
    }

    return {
      success: true,
      data: this.enrichVendorOrder(owned, vendor, tenantId),
    };
  }

  @Put('orders/:id/status')
  async updateOrderStatus(
    @Param('id') id: string,
    @Body() body: { status: VendorOrder['status']; note?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const anyOrder = vendorOrders.find((o) => o.id === id || o.orderNumber === id) as any;
    const order = vendorOrders.find(
      (o) =>
        (o.id === id || o.orderNumber === id) &&
        o.vendorId === vendor.id &&
        (o.tenantId || DEFAULT_TENANT_ID) === tenantId
    ) as any;
    if (!order) {
      if (anyOrder) {
        throw new ForbiddenException('Access denied: you cannot update another vendor order.');
      }
      throw new NotFoundException('Order not found for your vendor account');
    }

    const requestedStatus = String(body.status || '').toUpperCase();
    if (
      [
        'ASSIGNED',
        'PICKED_UP',
        'DISPATCHED',
        'IN_TRANSIT',
        'OUT_FOR_DELIVERY',
        'DELIVERED',
        'COMPLETED',
      ].includes(requestedStatus)
    ) {
      throw new ForbiddenException(
        'Vendors cannot assign or mark an order Picked Up, Out for Delivery, or Delivered. Delivery Partner confirmation is required.'
      );
    }

    await orderSyncService.syncVendorOrderStatusToCustomer(order, body.status, body.note);

    return {
      success: true,
      message: `Order status updated to ${body.status} and synchronized with customer`,
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Post('orders/:id/accept')
  async acceptOrder(
    @Param('id') id: string,
    @Body() body?: { note?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = String(idempotencyHeader || (body as any)?.idempotencyKey || '').trim();
    if (idempotencyKey) {
      const existing = vendorOrders.find(
        (o) =>
          (o.id === id || o.orderNumber === id) &&
          o.vendorId === vendor.id &&
          (o.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          String((o as any).acceptIdempotencyKey || '') === idempotencyKey
      ) as any;
      if (existing) {
        return {
          success: true,
          idempotentReplay: true,
          message: 'Order already accepted.',
          data: this.enrichVendorOrder(existing, vendor, tenantId),
        };
      }
    }

    const order = await fulfilmentLifecycleService.vendorAcceptOrder(
      vendor.id,
      id,
      vendor.name || vendor.storeName,
      body?.note
    ) as any;
    if (idempotencyKey) {
      order.acceptIdempotencyKey = idempotencyKey;
      await platformPersistenceService.upsert(PlatformOrderModel, order);
    }

    return {
      success: true,
      message: 'Order accepted and stock confirmed.',
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Post('orders/:id/reject')
  async rejectOrder(
    @Param('id') id: string,
    @Body() body: { reason: string },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = String(idempotencyHeader || (body as any)?.idempotencyKey || '').trim();
    if (idempotencyKey) {
      const existing = vendorOrders.find(
        (o) =>
          (o.id === id || o.orderNumber === id) &&
          o.vendorId === vendor.id &&
          (o.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          String((o as any).rejectIdempotencyKey || '') === idempotencyKey
      ) as any;
      if (existing) {
        return {
          success: true,
          idempotentReplay: true,
          message: 'Order already rejected.',
          data: this.enrichVendorOrder(existing, vendor, tenantId),
        };
      }
    }

    const order = await fulfilmentLifecycleService.vendorRejectOrder(
      vendor.id,
      id,
      body?.reason,
      vendor.name || vendor.storeName
    ) as any;
    if (idempotencyKey) {
      order.rejectIdempotencyKey = idempotencyKey;
      await platformPersistenceService.upsert(PlatformOrderModel, order);
    }

    return {
      success: true,
      message: 'Order rejected and stock reservation released.',
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Post('orders/:id/start-preparing')
  async startPreparingOrder(
    @Param('id') id: string,
    @Body() body?: { note?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = this.extractIdempotencyKey(idempotencyHeader, body);
    const replay = this.findOrderIdempotencyReplay(
      vendor,
      tenantId,
      id,
      'startPreparingIdempotencyKey',
      idempotencyKey
    );
    if (replay) {
      return {
        success: true,
        idempotentReplay: true,
        message: 'Order preparation already started.',
        data: this.enrichVendorOrder(replay, vendor, tenantId),
      };
    }

    const order = await fulfilmentLifecycleService.vendorStartPreparing(
      vendor.id,
      id,
      vendor.name || vendor.storeName,
      body?.note
    );
    await this.persistOrderIdempotencyKey(order, 'startPreparingIdempotencyKey', idempotencyKey);

    return {
      success: true,
      message: 'Order preparation started.',
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Get('orders/:id/packing-slip')
  async getOrderPackingSlip(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const order = vendorOrders.find(
      (o) =>
        (o.id === id || o.orderNumber === id) &&
        o.vendorId === vendor.id &&
        (o.tenantId || DEFAULT_TENANT_ID) === tenantId
    );
    if (!order) throw new NotFoundException('Order not found for your vendor account');

    const tenantStores = companyAdminDataService.getTenantWarehouses(tenantId);
    const darkStoreId = vendor.businessInfo?.assignedDarkStoreId || 'WH-BLR-04';
    return {
      success: true,
      slipNumber: `PS-${order.orderNumber}`,
      generatedAt: new Date().toISOString(),
      order: this.enrichVendorOrder(order, vendor, tenantId),
      vendor: vendor.businessInfo,
      assignedDarkStore:
        tenantStores.find((w: any) => w.id === darkStoreId) ||
        tenantStores[0] ||
        BENGALURU_WAREHOUSES[darkStoreId]
    };
  }

  // ==========================================
  // 9. RETURNS & REFUNDS WORKFLOW
  // ==========================================
  @Get('returns')
  async getReturns(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    let list = vendorReturns.filter((r) => r.vendorId === vendor.id);
    if (status) {
      list = list.filter((r) => r.status === status);
    }
    return {
      success: true,
      count: list.length,
      data: list
    };
  }

  @Get('returns/:id')
  async getReturnById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const ret = vendorReturns.find(
      (r) => (r.id === id || r.orderNumber === id) && r.vendorId === vendor.id
    );
    if (!ret) throw new NotFoundException('Return request not found');
    return { success: true, data: ret };
  }

  @Put('returns/:id/status')
  async updateReturnStatus(
    @Param('id') id: string,
    @Body() body: { status: VendorReturnRequest['status']; restockDecision?: boolean; rejectionReason?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyRet = vendorReturns.find((r) => r.id === id) as any;
    if (anyRet && anyRet.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: return request belongs to another vendor.');
    }
    const ret = vendorReturns.find((r) => r.id === id && r.vendorId === vendor.id) as any;
    if (!ret) throw new NotFoundException('Return request not found');

    ret.status = body.status;
    if (body.rejectionReason) ret.rejectionReason = body.rejectionReason;
    if (body.restockDecision !== undefined) ret.restockDecision = body.restockDecision;
    if (body.status === 'REFUNDED') ret.resolvedAt = new Date().toISOString();

    if (ret.status === 'REFUNDED') {
      if (ret.restockDecision) {
        for (const item of ret.items || []) {
          const prod = vendorProducts.find(
            (p) => (p.sku === item.sku || p.id === item.productId || p.id.replace(/^vp-/, '') === item.productId) && p.vendorId === vendor.id
          ) as any;
          if (prod) {
            const before = Number(prod.stockCount || 0);
            prod.stockCount = before + Number(item.quantity || 1);
            prod.stock = prod.stockCount;
            prod.inStock = true;
            syncVendorProductToCustomerCatalog(prod);
            await platformPersistenceService.upsert(PlatformProductModel, prod);

            const movement: any = {
              id: `sm-${Date.now()}`,
              vendorId: vendor.id,
              productId: prod.id,
              productName: prod.name,
              sku: prod.sku,
              warehouseId: 'wh-1',
              warehouseName: 'Primary Dispatch Depot',
              type: 'RETURN',
              quantityDelta: Number(item.quantity || 1),
              quantityBefore: before,
              quantityAfter: prod.stockCount,
              reason: `Return restocked from Request #${ret.id}`,
              referenceNumber: ret.orderNumber,
              performedBy: vendor.name || vendor.email,
              createdAt: new Date().toISOString()
            };
            vendorStockMovements.unshift(movement);
            await platformPersistenceService.upsert(PlatformStockMovementModel, movement);
            realtimeBus.emitPublic('inventory.updated', {
              productId: prod.id,
              sku: prod.sku,
              stockCount: prod.stockCount,
              inStock: true,
            });
          }
        }
      }

      // Credit refund to customer wallet & sync order status
      const custOrder = dbStore.orders.find(
        (o) => o.orderNumber === ret.orderNumber || o.id === ret.orderId
      ) as any;
      if (custOrder && !ret.refundCredited) {
        ret.refundCredited = true;
        custOrder.status = 'RETURNED';
        custOrder.paymentStatus = 'REFUNDED';
        custOrder.timeline.push({
          status: 'RETURNED',
          title: 'Return Completed & Refund Credited',
          description: `₹${ret.totalRefundAmount || 0} credited to customer wallet.`,
          timestamp: new Date().toISOString(),
          completed: true,
        });
        dbStore.walletBalance += Number(ret.totalRefundAmount || 0);
        const refundTx: any = {
          id: `tx-ret-${Date.now()}`,
          customerId: custOrder.customerId,
          referenceNumber: `WRF-${Date.now().toString().slice(-6)}`,
          type: 'CREDIT',
          amount: Number(ret.totalRefundAmount || 0),
          category: 'REFUND',
          status: 'COMPLETED',
          orderId: custOrder.orderNumber,
          description: `Return refund for Order #${custOrder.orderNumber}`,
          createdAt: new Date().toISOString(),
          balanceAfter: dbStore.walletBalance,
        };
        dbStore.walletTransactions.unshift(refundTx);
        await platformPersistenceService.upsert(PlatformWalletTxnModel, refundTx);
        await platformPersistenceService.upsert(PlatformOrderModel, custOrder);
        if (custOrder.customerId) {
          await platformNotificationService.dispatch({
            tenantId: vendor.tenantId || DEFAULT_TENANT_ID,
            recipientRole: 'CUSTOMER',
            recipientId: custOrder.customerId,
            type: 'PAYMENT',
            title: `Return Refunded for #${custOrder.orderNumber}`,
            message: `₹${ret.totalRefundAmount || 0} credited to your Buildora Wallet.`,
            severity: 'SUCCESS',
            actionUrl: `/orders/${custOrder.orderNumber}`,
          });
          realtimeBus.emitToCustomer(custOrder.customerId, 'order.status.updated', {
            orderNumber: custOrder.orderNumber,
            status: 'RETURNED',
            refundAmount: ret.totalRefundAmount,
          });
        }
      }
    }

    await platformPersistenceService.upsert(PlatformReturnModel, ret);
    await rewardPointsService.handleReturnOrRefundEvent({
      orderNumber: ret.orderNumber,
      vendorId: ret.vendorId,
      returnStatus: ret.status,
      reason: ret.rejectionReason,
    });
    realtimeBus.emitToAdmin('order.status.updated', { returnId: ret.id, status: ret.status });

    return {
      success: true,
      message: `Return request status updated to ${body.status}`,
      data: ret
    };
  }

  // ==========================================
  // 10. OFFERS, DEALS & PROMOTIONS
  // ==========================================
  @Get('promotions')
  async getPromotions(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const mine = vendorPromotions.filter((p) => p.vendorId === vendor.id);
    return {
      success: true,
      count: mine.length,
      data: mine
    };
  }

  @Post('promotions')
  async createPromotion(
    @Body() body: Partial<VendorPromotion>,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    if (!body.title || !body.discountValue || !body.startDate || !body.endDate) {
      throw new BadRequestException('Promotion title, discount value, start date, and end date are required.');
    }

    const promo: VendorPromotion & Record<string, any> = {
      id: `promo-${Date.now()}`,
      vendorId: vendor.id,
      tenantId: vendor.tenantId || DEFAULT_TENANT_ID,
      title: body.title,
      description: body.description || '',
      discountType: body.discountType || 'PERCENTAGE',
      discountValue: Number(body.discountValue),
      startDate: body.startDate,
      endDate: body.endDate,
      applicableProductIds: body.applicableProductIds || [],
      status: 'ACTIVE',
      bannerText: body.bannerText || `SAVE ${body.discountValue}% NOW`,
      usageCount: 0,
      salesGenerated: 0
    };

    vendorPromotions.unshift(promo);
    await platformPersistenceService.upsert(PlatformPromotionModel, promo);
    realtimeBus.emitPublic('pricing.updated', { source: 'vendor_promotion', promotion: promo }, vendor.tenantId || DEFAULT_TENANT_ID);

    return {
      success: true,
      message: 'Promotion created and published to customer deals section.',
      data: promo
    };
  }

  @Put('promotions/:id/status')
  async updatePromotionStatus(
    @Param('id') id: string,
    @Body() body: { status: VendorPromotion['status'] },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyPromo = vendorPromotions.find((p) => p.id === id);
    if (anyPromo && anyPromo.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: promotion belongs to another vendor.');
    }
    const promo = vendorPromotions.find((p) => p.id === id && p.vendorId === vendor.id);
    if (!promo) throw new NotFoundException('Promotion not found');
    promo.status = body.status;
    await platformPersistenceService.upsert(PlatformPromotionModel, promo);
    realtimeBus.emitPublic('pricing.updated', { source: 'vendor_promotion', promotion: promo }, vendor.tenantId || DEFAULT_TENANT_ID);
    return { success: true, message: `Promotion marked as ${body.status}`, data: promo };
  }

  // ==========================================
  // 11. NEW LAUNCHES SPOTLIGHT & SYNC
  // ==========================================
  @Get('new-launches')
  async getNewLaunches(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const list = vendorProducts.filter(
      (p) => p.vendorId === vendor.id && p.isNewLaunch
    );
    return {
      success: true,
      count: list.length,
      data: list
    };
  }

  @Post('new-launches/:id')
  async addNewLaunch(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyProd = vendorProducts.find((p) => p.id === id);
    if (anyProd && anyProd.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: product belongs to another vendor.');
    }
    const prod = vendorProducts.find(
      (p) => p.id === id && p.vendorId === vendor.id
    );
    if (!prod) throw new NotFoundException('Product not found');
    prod.isNewLaunch = true;
    prod.updatedAt = new Date().toISOString();
    syncVendorProductToCustomerCatalog(prod);
    await platformPersistenceService.upsert(PlatformProductModel, prod);

    return {
      success: true,
      message: `${prod.name} spotlighted in customer New Launches collection.`,
      data: prod
    };
  }

  @Delete('new-launches/:id')
  async removeNewLaunch(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyProd = vendorProducts.find((p) => p.id === id);
    if (anyProd && anyProd.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: product belongs to another vendor.');
    }
    const prod = vendorProducts.find(
      (p) => p.id === id && p.vendorId === vendor.id
    );
    if (!prod) throw new NotFoundException('Product not found');
    prod.isNewLaunch = false;
    prod.updatedAt = new Date().toISOString();
    syncVendorProductToCustomerCatalog(prod);
    await platformPersistenceService.upsert(PlatformProductModel, prod);

    return {
      success: true,
      message: `${prod.name} removed from New Launches spotlight.`
    };
  }

  // ==========================================
  // 12. CUSTOMER RATINGS & REVIEWS
  // ==========================================
  @Get('reviews')
  async getReviews(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const myProductIds = new Set(
      vendorProducts.filter((p) => p.vendorId === vendor.id).map((p) => p.id)
    );
    const mine = vendorReviews.filter(
      (r: any) => !r.vendorId ? myProductIds.has(r.productId) || vendor.id === DEFAULT_VENDOR_ID : r.vendorId === vendor.id
    );
    const totalReviews = mine.length;
    const avgRating = totalReviews > 0 ? Number((mine.reduce((sum, r) => sum + r.rating, 0) / totalReviews).toFixed(1)) : 5.0;

    return {
      success: true,
      averageRating: avgRating,
      totalCount: totalReviews,
      data: mine
    };
  }

  @Post('reviews/:id/reply')
  async replyToReview(
    @Param('id') id: string,
    @Body() body: { message: string },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const myProductIds = new Set(
      vendorProducts.filter((p) => p.vendorId === vendor.id).map((p) => p.id)
    );
    const rev = vendorReviews.find(
      (r: any) => r.id === id && (!r.vendorId ? myProductIds.has(r.productId) || vendor.id === DEFAULT_VENDOR_ID : r.vendorId === vendor.id)
    );
    if (!rev) throw new NotFoundException('Review not found');
    if (!body.message) throw new BadRequestException('Reply message cannot be empty');

    rev.vendorReply = {
      message: body.message,
      repliedAt: new Date().toISOString(),
      repliedBy: vendor.name || vendor.storeName || vendor.businessInfo?.businessName || 'Vendor Admin'
    };
    await platformPersistenceService.upsert(PlatformReviewModel, rev);

    return {
      success: true,
      message: 'Vendor reply posted successfully.',
      data: rev
    };
  }

  // ==========================================
  // 13. SETTLEMENTS & FINANCIAL LEDGER
  // ==========================================
  private getVendorFinancialRates(vendor: any, tenantId: string) {
    const tenantCfg = companyAdminDataService.getTenantConfig(tenantId);
    const commissionRatePercent = Number(
      vendor?.commissionRate ?? tenantCfg?.paymentConfig?.platformCommissionPercent ?? 6
    );
    const tdsRatePercent = Number(tenantCfg?.taxConfig?.tdsRate ?? 1);
    return { commissionRatePercent, tdsRatePercent };
  }

  private buildMaskedVendorBank(vendor: any) {
    const serializedBank = serializeVendorProfile(vendor).businessInfo?.bankDetails || ({} as any);
    return {
      accountHolderName: serializedBank.accountHolderName || '',
      bankName: serializedBank.bankName || '',
      accountNumberMasked: serializedBank.accountNumberMasked || '',
      ifsc: serializedBank.ifsc || '',
      accountType: serializedBank.accountType || 'CURRENT',
      branch: serializedBank.branch || '',
      isVerified: Boolean(serializedBank.isVerified),
      verificationStatus:
        serializedBank.verificationStatus ||
        (serializedBank.isVerified ? 'VERIFIED' : 'PENDING'),
      rejectionReason: serializedBank.rejectionReason,
      reviewedAt: serializedBank.reviewedAt,
      reviewedBy: serializedBank.reviewedBy,
    };
  }

  private enrichVendorSettlement(s: any, maskedBank: any) {
    const grossRevenue = Math.round(Number(s.grossRevenue ?? s.grossAmount ?? 0));
    const platformCommission = Math.round(
      Number(s.platformCommission ?? s.commissionAmount ?? s.commission ?? 0)
    );
    const taxDeductions = Math.round(
      Number(s.taxDeductions ?? s.tdsAmount ?? s.deductions ?? 0)
    );
    const refundDeductions = Math.round(Number(s.refundDeductions ?? 0));
    const netPayable = Math.round(
      Number(
        s.netPayable ??
          s.netAmount ??
          Math.max(0, grossRevenue - platformCommission - taxDeductions - refundDeductions)
      )
    );
    return {
      ...s,
      grossRevenue,
      grossAmount: grossRevenue,
      platformCommission,
      commissionAmount: platformCommission,
      commission: platformCommission,
      taxDeductions,
      tdsAmount: taxDeductions,
      deductions: taxDeductions + refundDeductions,
      refundDeductions,
      netPayable,
      netAmount: netPayable,
      paymentReference: s.paymentReference || s.utrNumber || s.utr || undefined,
      utr: s.utrNumber || s.utr || s.paymentReference || undefined,
      failureReason: s.failureReason || s.remarks || undefined,
      maskedDestinationBank: maskedBank.accountNumberMasked
        ? {
            bankName: maskedBank.bankName,
            accountNumberMasked: maskedBank.accountNumberMasked,
            ifsc: maskedBank.ifsc,
          }
        : undefined,
    };
  }

  private getDeduplicatedVendorOrders(vendorId: string, tenantId: string) {
    const dedupMap = new Map<string, any>();
    for (const o of vendorOrders) {
      if (o.vendorId !== vendorId) continue;
      if ((o.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const key = `${o.orderNumber}::${o.vendorId}`;
      const existing = dedupMap.get(key);
      if (
        !existing ||
        String(o.updatedAt || o.createdAt || '') >=
          String(existing.updatedAt || existing.createdAt || '')
      ) {
        dedupMap.set(key, o);
      }
    }
    return Array.from(dedupMap.values()).sort((a, b) =>
      String(b.createdAt || '').localeCompare(String(a.createdAt || ''))
    );
  }

  private resolveReportDateWindow(
    period?: string,
    dateFrom?: string,
    dateTo?: string
  ): {
    periodKey: string;
    label: string;
    isBounded: boolean;
    financePeriod: string;
    startDay?: string;
    endDay?: string;
    prevStartDay?: string;
    prevEndDay?: string;
  } {
    const toDay = (d: Date) => d.toISOString().slice(0, 10);
    const addDays = (d: Date, delta: number) =>
      new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() + delta));
    const now = new Date();
    const todayUtc = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
    const rawP = String(period || 'all').trim().toLowerCase();

    if ((rawP === 'custom' || dateFrom || dateTo) && (dateFrom || dateTo)) {
      const startDay = (dateFrom || dateTo || toDay(todayUtc)).slice(0, 10);
      const endDay = (dateTo || dateFrom || toDay(todayUtc)).slice(0, 10);
      const sDate = new Date(`${startDay}T00:00:00Z`);
      const eDate = new Date(`${endDay}T00:00:00Z`);
      const spanDays = Number.isFinite(sDate.getTime()) && Number.isFinite(eDate.getTime())
        ? Math.max(1, Math.round((eDate.getTime() - sDate.getTime()) / 86400000) + 1)
        : 7;
      return {
        periodKey: 'custom',
        label: `${startDay} to ${endDay}`,
        isBounded: true,
        financePeriod: 'custom',
        startDay,
        endDay,
        prevStartDay: toDay(addDays(sDate, -spanDays)),
        prevEndDay: toDay(addDays(sDate, -1)),
      };
    }

    if (rawP === 'today') {
      const today = toDay(todayUtc);
      const yest = toDay(addDays(todayUtc, -1));
      return {
        periodKey: 'today',
        label: 'Today',
        isBounded: true,
        financePeriod: 'custom',
        startDay: today,
        endDay: today,
        prevStartDay: yest,
        prevEndDay: yest,
      };
    }

    if (rawP === 'yesterday') {
      const yest = toDay(addDays(todayUtc, -1));
      const dayBefore = toDay(addDays(todayUtc, -2));
      return {
        periodKey: 'yesterday',
        label: 'Yesterday',
        isBounded: true,
        financePeriod: 'custom',
        startDay: yest,
        endDay: yest,
        prevStartDay: dayBefore,
        prevEndDay: dayBefore,
      };
    }

    if (rawP === '7d' || rawP === 'week' || rawP === 'last_7d') {
      return {
        periodKey: '7d',
        label: 'Last 7 Days',
        isBounded: true,
        financePeriod: 'custom',
        startDay: toDay(addDays(todayUtc, -6)),
        endDay: toDay(todayUtc),
        prevStartDay: toDay(addDays(todayUtc, -13)),
        prevEndDay: toDay(addDays(todayUtc, -7)),
      };
    }

    if (rawP === '30d' || rawP === 'last_30d') {
      return {
        periodKey: '30d',
        label: 'Last 30 Days',
        isBounded: true,
        financePeriod: 'custom',
        startDay: toDay(addDays(todayUtc, -29)),
        endDay: toDay(todayUtc),
        prevStartDay: toDay(addDays(todayUtc, -59)),
        prevEndDay: toDay(addDays(todayUtc, -30)),
      };
    }

    if (rawP === 'this_month' || rawP === 'month' || rawP === 'monthly') {
      const firstOfMonth = new Date(Date.UTC(todayUtc.getUTCFullYear(), todayUtc.getUTCMonth(), 1));
      const prevMonthEnd = addDays(firstOfMonth, -1);
      const prevMonthStart = new Date(
        Date.UTC(prevMonthEnd.getUTCFullYear(), prevMonthEnd.getUTCMonth(), 1)
      );
      return {
        periodKey: 'this_month',
        label: 'This Month',
        isBounded: true,
        financePeriod: 'custom',
        startDay: toDay(firstOfMonth),
        endDay: toDay(todayUtc),
        prevStartDay: toDay(prevMonthStart),
        prevEndDay: toDay(prevMonthEnd),
      };
    }

    if (rawP === 'prev_month' || rawP === 'last_month') {
      const firstOfMonth = new Date(Date.UTC(todayUtc.getUTCFullYear(), todayUtc.getUTCMonth(), 1));
      const prevMonthEnd = addDays(firstOfMonth, -1);
      const prevMonthStart = new Date(
        Date.UTC(prevMonthEnd.getUTCFullYear(), prevMonthEnd.getUTCMonth(), 1)
      );
      const prev2MonthEnd = addDays(prevMonthStart, -1);
      const prev2MonthStart = new Date(
        Date.UTC(prev2MonthEnd.getUTCFullYear(), prev2MonthEnd.getUTCMonth(), 1)
      );
      return {
        periodKey: 'prev_month',
        label: 'Previous Month',
        isBounded: true,
        financePeriod: 'custom',
        startDay: toDay(prevMonthStart),
        endDay: toDay(prevMonthEnd),
        prevStartDay: toDay(prev2MonthStart),
        prevEndDay: toDay(prev2MonthEnd),
      };
    }

    return {
      periodKey: 'all',
      label: 'All Time',
      isBounded: false,
      financePeriod: 'all',
    };
  }

  private matchesReportDateWindow(
    iso: string | undefined,
    startDay?: string,
    endDay?: string
  ): boolean {
    if (!startDay && !endDay) return true;
    const day = String(iso || '').slice(0, 10);
    if (!day) return false;
    if (startDay && day < startDay.slice(0, 10)) return false;
    if (endDay && day > endDay.slice(0, 10)) return false;
    return true;
  }

  private computeAuthoritativeVendorFinance(
    vendor: any,
    tenantId: string,
    filters?: { period?: string; dateFrom?: string; dateTo?: string }
  ) {
    const { commissionRatePercent, tdsRatePercent } = this.getVendorFinancialRates(
      vendor,
      tenantId
    );
    const maskedBank = this.buildMaskedVendorBank(vendor);

    const allVendorOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId);

    const mineSettlements = vendorSettlements
      .filter((s) => s.vendorId === vendor.id)
      .map((s) => this.enrichVendorSettlement(s, maskedBank))
      .sort((a, b) =>
        String(b.createdAt || '').localeCompare(String(a.createdAt || ''))
      );

    const mineReturns = vendorReturns.filter((r) => r.vendorId === vendor.id);
    const completedReturnDeductions = Math.round(
      mineReturns
        .filter((r) => ['APPROVED', 'COMPLETED', 'REFUNDED'].includes(String(r.status || '').toUpperCase()))
        .reduce((sum, r: any) => sum + Number(r.totalRefundAmount || 0), 0)
    );

    const now = new Date();
    const todayKey = now.toISOString().slice(0, 10);
    const monthKey = now.toISOString().slice(0, 7);
    const finWin = this.resolveReportDateWindow(
      filters?.period,
      filters?.dateFrom,
      filters?.dateTo
    );

    const activeOrdersAll = allVendorOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    const periodOrders = allVendorOrders.filter((o) =>
      this.matchesReportDateWindow(o.createdAt, finWin.startDay, finWin.endDay)
    );
    const activePeriodOrders = periodOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );

    const sumOrderFinancials = (orders: any[]) => {
      let sales = 0;
      let orderValue = 0;
      let commission = 0;
      let tds = 0;
      for (const o of orders) {
        const sub = Number(o.subtotal || 0);
        const tot = Number(o.totalAmount || sub + Number(o.gstAmount ?? o.gstTotal ?? 0));
        const comm = Number(
          o.platformFee ?? o.commissionTotal ?? Math.round((sub * commissionRatePercent) / 100)
        );
        const orderTds = Math.round((sub * tdsRatePercent) / 100);
        sales += sub;
        orderValue += tot;
        commission += comm;
        tds += orderTds;
      }
      const roundedSales = Math.round(sales);
      const roundedOrderValue = Math.round(orderValue);
      const roundedComm = Math.round(commission);
      const roundedTds = Math.round(tds);
      return {
        sales: roundedSales,
        orderValue: roundedOrderValue,
        commission: roundedComm,
        tds: roundedTds,
        net: Math.max(0, roundedSales - roundedComm - roundedTds),
      };
    };

    const periodAgg = sumOrderFinancials(activePeriodOrders);
    const todaySales = Math.round(
      activeOrdersAll
        .filter((o) => String(o.createdAt || '').slice(0, 10) === todayKey)
        .reduce((s, o) => s + Number(o.subtotal || 0), 0)
    );
    const thisMonthSales = Math.round(
      activeOrdersAll
        .filter((o) => String(o.createdAt || '').slice(0, 7) === monthKey)
        .reduce((s, o) => s + Number(o.subtotal || 0), 0)
    );

    const deliveredOrders = activeOrdersAll.filter((o) =>
      ['DELIVERED', 'COMPLETED'].includes(String(o.status || '').toUpperCase())
    );
    const deliveredAgg = sumOrderFinancials(deliveredOrders);
    const totalEligibleEarnings = Math.max(0, deliveredAgg.net - completedReturnDeductions);

    const holdingOrders = activeOrdersAll.filter(
      (o) => !['DELIVERED', 'COMPLETED'].includes(String(o.status || '').toUpperCase())
    );
    const holdingPendingDeliveryEarnings = sumOrderFinancials(holdingOrders).net;

    const pendingPayout = Math.round(
      mineSettlements
        .filter((s) => ['PENDING', 'PROCESSING'].includes(String(s.status || '').toUpperCase()))
        .reduce((s, x) => s + Number(x.netPayable || 0), 0)
    );
    const completedPayout = Math.round(
      mineSettlements
        .filter((s) => String(s.status || '').toUpperCase() === 'PAID')
        .reduce((s, x) => s + Number(x.netPayable || 0), 0)
    );
    const failedSettlements = mineSettlements.filter(
      (s) => String(s.status || '').toUpperCase() === 'FAILED'
    );
    const reversedSettlements = mineSettlements.filter(
      (s) => String(s.status || '').toUpperCase() === 'REVERSED'
    );

    const availableBalance = Math.max(
      0,
      totalEligibleEarnings - pendingPayout - completedPayout
    );
    const availableGrossEquiv =
      availableBalance > 0 && 100 - commissionRatePercent - tdsRatePercent > 0
        ? Math.round(
            (availableBalance * 100) / (100 - commissionRatePercent - tdsRatePercent)
          )
        : 0;

    const settledOrderNumbers = new Set<string>(
      mineSettlements
        .filter((s) => s.orderNumber && String(s.status || '').toUpperCase() === 'PAID')
        .map((s) => String(s.orderNumber))
    );
    const processingOrderNumbers = new Set<string>(
      mineSettlements
        .filter((s) =>
          s.orderNumber &&
          ['PENDING', 'PROCESSING'].includes(String(s.status || '').toUpperCase())
        )
        .map((s) => String(s.orderNumber))
    );

    const orderBreakdowns = periodOrders.map((o) => {
      const master = dbStore.orders.find((m: any) => m.orderNumber === o.orderNumber) as any;
      const parentVendorCount = new Set(
        vendorOrders.filter((x) => x.orderNumber === o.orderNumber).map((x) => x.vendorId)
      ).size;
      const stUpper = String(o.status || 'NEW').toUpperCase();
      const isNegative = stUpper === 'CANCELLED' || stUpper === 'REJECTED';
      const sub = Math.round(Number(o.subtotal || 0));
      const gst = Math.round(Number(o.gstAmount ?? o.gstTotal ?? 0));
      const shipping = Math.round(Number(o.shippingCharges ?? 0));
      const discount = Math.round(Number(o.discount ?? 0));
      const totalAmt = Math.round(Number(o.totalAmount || sub + gst + shipping - discount));
      const comm = isNegative
        ? 0
        : Math.round(
            Number(
              o.platformFee ??
                o.commissionTotal ??
                Math.round((sub * commissionRatePercent) / 100)
            )
          );
      const tdsAmt = isNegative ? 0 : Math.round((sub * tdsRatePercent) / 100);
      const matchedReturn = mineReturns.find((r) => r.orderNumber === o.orderNumber);
      const refundAmt = isNegative
        ? totalAmt
        : Number(matchedReturn?.totalRefundAmount || 0);
      const netEligible = isNegative
        ? 0
        : Math.max(0, sub - comm - tdsAmt - Number(matchedReturn?.totalRefundAmount || 0));

      const settlementStatus = isNegative
        ? 'CANCELLED_ADJUSTED'
        : settledOrderNumbers.has(o.orderNumber)
          ? 'SETTLED'
          : processingOrderNumbers.has(o.orderNumber)
            ? 'SETTLEMENT_PENDING'
            : ['DELIVERED', 'COMPLETED'].includes(stUpper)
              ? 'ELIGIBLE'
              : 'HELD_PENDING_DELIVERY';

      return {
        orderId: o.id,
        orderNumber: o.orderNumber,
        parentOrderId: o.parentOrderId || o.customerOrderId || o.orderNumber,
        isMultiVendorOrder: parentVendorCount > 1,
        parentOrderTotal: Math.round(Number(master?.totalAmount ?? totalAmt)),
        orderDate: o.createdAt,
        subtotal: sub,
        gstAmount: gst,
        shippingCharges: shipping,
        discountAmount: discount,
        grossTotal: totalAmt,
        commissionAmount: comm,
        tdsAmount: tdsAmt,
        refundAmount: refundAmt,
        netEligibleAmount: netEligible,
        paymentMethod: String(master?.paymentMethod || o.paymentMethod || 'COD').toUpperCase(),
        paymentStatus: String(master?.paymentStatus || o.paymentStatus || 'PENDING').toUpperCase(),
        refundStatus: master?.refundStatus || o.refundStatus || null,
        fulfilmentStatus: stUpper,
        settlementStatus,
        items: (o.items || []).map((it: any) => ({
          productId: it.productId,
          name: it.name,
          sku: it.sku || '',
          quantity: Number(it.quantity || 1),
          unit: it.unit || 'Unit',
          unitPrice: Number(it.unitPrice ?? it.price ?? 0),
          totalAmount: Number(it.totalAmount ?? it.totalPrice ?? 0),
        })),
      };
    });

    const refundAdjustments = [
      ...allVendorOrders
        .filter(
          (o) =>
            ['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase()) ||
            Boolean((o as any).refundStatus)
        )
        .map((o) => ({
          id: `adj-${o.id}`,
          orderId: o.id,
          orderNumber: o.orderNumber,
          type: String(o.status || '').toUpperCase() === 'REJECTED' ? 'VENDOR_REJECTION' : 'ORDER_CANCELLATION',
          amount: Math.round(Number(o.totalAmount || o.subtotal || 0)),
          reason:
            (o as any).rejectionReason ||
            (o as any).cancellationReason ||
            'Order cancelled/rejected prior to settlement',
          status: String((o as any).refundStatus || o.status || 'ADJUSTED'),
          timestamp: (o as any).rejectedAt || (o as any).cancelledAt || o.updatedAt || o.createdAt,
        })),
      ...mineReturns.map((r: any) => ({
        id: `ret-adj-${r.id}`,
        orderId: r.orderNumber,
        orderNumber: r.orderNumber,
        type: 'RETURN_REFUND',
        amount: Math.round(Number(r.totalRefundAmount || 0)),
        reason: r.reason || 'Customer return refund adjustment',
        status: String(r.status || 'REQUESTED'),
        timestamp: r.updatedAt || r.createdAt,
      })),
    ].sort((a, b) => String(b.timestamp || '').localeCompare(String(a.timestamp || '')));

    return {
      commissionRatePercent,
      tdsRatePercent,
      maskedBank,
      mineSettlements,
      todaySales,
      thisMonthSales,
      grossSales: periodAgg.sales,
      totalSales: periodAgg.sales,
      grossOrderValue: periodAgg.orderValue,
      platformCommission: periodAgg.commission,
      taxDeducted: periodAgg.tds,
      refundDeductions: completedReturnDeductions,
      totalDeductions: periodAgg.commission + periodAgg.tds + completedReturnDeductions,
      netEarnings: Math.max(0, periodAgg.net - completedReturnDeductions),
      totalEligibleEarnings,
      holdingPendingDeliveryEarnings,
      availableBalance,
      availableGrossEquiv,
      pendingPayout,
      completedPayout,
      failedPayoutCount: failedSettlements.length,
      failedPayoutAmount: failedSettlements.reduce((s, x) => s + Number(x.netPayable || 0), 0),
      reversedPayoutAmount: reversedSettlements.reduce((s, x) => s + Number(x.netPayable || 0), 0),
      payoutSchedule: 'Automated Weekly Cycle / On-Demand NEFT/RTGS',
      lastUpdated: new Date().toISOString(),
      walletCapability: {
        vendorWalletSupported: false,
        message:
          'Dedicated Vendor Wallet ledger service is not enabled on backend; balances are tracked from authoritative order and settlement records.',
      },
      orderBreakdowns,
      refundAdjustments,
    };
  }

  @Get('settlements')
  async getSettlements(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const maskedBank = this.buildMaskedVendorBank(vendor);
    let mine = vendorSettlements
      .filter((s) => s.vendorId === vendor.id)
      .map((s) => this.enrichVendorSettlement(s, maskedBank))
      .sort((a, b) =>
        String(b.createdAt || '').localeCompare(String(a.createdAt || ''))
      );

    if (status && status.toUpperCase() !== 'ALL') {
      const st = status.trim().toUpperCase();
      mine = mine.filter((s) => String(s.status || '').toUpperCase() === st);
    }
    if (dateFrom || dateTo) {
      mine = mine.filter((s) => {
        const day = String(s.createdAt || '').slice(0, 10);
        if (dateFrom && day < dateFrom.slice(0, 10)) return false;
        if (dateTo && day > dateTo.slice(0, 10)) return false;
        return true;
      });
    }
    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      mine = mine.filter(
        (s) =>
          String(s.settlementNumber || '').toLowerCase().includes(q) ||
          String(s.id || '').toLowerCase().includes(q) ||
          String(s.paymentReference || '').toLowerCase().includes(q) ||
          String(s.utr || '').toLowerCase().includes(q) ||
          String(s.orderNumber || '').toLowerCase().includes(q)
      );
    }

    const total = mine.length;
    const limit = Math.max(1, Math.min(100, Number(limitParam || 50)));
    const page = Math.max(1, Number(pageParam || 1));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const startIdx = (Math.min(page, totalPages) - 1) * limit;

    return {
      success: true,
      total,
      page: Math.min(page, totalPages),
      limit,
      totalPages,
      data: mine.slice(startIdx, startIdx + limit),
    };
  }

  @Get('settlements/summary')
  async getSettlementsSummary(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const fin = this.computeAuthoritativeVendorFinance(vendor, tenantId, {
      period,
      dateFrom,
      dateTo,
    });

    return {
      success: true,
      grossSales: fin.grossSales,
      totalSales: fin.totalSales,
      todaySales: fin.todaySales,
      thisMonthSales: fin.thisMonthSales,
      grossOrderValue: fin.grossOrderValue,
      platformCommission: fin.platformCommission,
      taxDeducted: fin.taxDeducted,
      refundDeductions: fin.refundDeductions,
      totalDeductions: fin.totalDeductions,
      netEarnings: fin.netEarnings,
      totalEligibleEarnings: fin.totalEligibleEarnings,
      holdingPendingDeliveryEarnings: fin.holdingPendingDeliveryEarnings,
      availableBalance: fin.availableBalance,
      pendingPayout: fin.pendingPayout,
      completedPayout: fin.completedPayout,
      failedPayoutCount: fin.failedPayoutCount,
      failedPayoutAmount: fin.failedPayoutAmount,
      reversedPayoutAmount: fin.reversedPayoutAmount,
      commissionRatePercent: fin.commissionRatePercent,
      tdsRatePercent: fin.tdsRatePercent,
      payoutSchedule: fin.payoutSchedule,
      lastUpdated: fin.lastUpdated,
      walletCapability: fin.walletCapability,
      bankAccount: fin.maskedBank,
      orderBreakdowns: fin.orderBreakdowns,
      refundAdjustments: fin.refundAdjustments,
    };
  }

  @Get('settlements/:id')
  async getSettlementById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const anyMatch = vendorSettlements.find(
      (s) => s.id === id || s.settlementNumber === id
    ) as any;
    if (!anyMatch) {
      throw new NotFoundException('Settlement record not found.');
    }
    if (anyMatch.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: you cannot view another vendor settlement.');
    }
    const maskedBank = this.buildMaskedVendorBank(vendor);
    return {
      success: true,
      data: this.enrichVendorSettlement(anyMatch, maskedBank),
    };
  }

  @Post('settlements/request-payout')
  async requestSettlementPayout(
    @Body() body: { amount?: number },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const maskedBank = this.buildMaskedVendorBank(vendor);

    const idempotencyKey = this.extractIdempotencyKey(idempotencyHeader, body);
    if (idempotencyKey) {
      const existing = vendorSettlements.find(
        (s: any) =>
          s.vendorId === vendor.id &&
          String(s.payoutIdempotencyKey || '') === idempotencyKey
      ) as any;
      if (existing) {
        return {
          success: true,
          idempotentReplay: true,
          message: 'Payout request already submitted.',
          data: this.enrichVendorSettlement(existing, maskedBank),
        };
      }
    }

    if (!maskedBank.accountNumberMasked || !maskedBank.ifsc) {
      throw new BadRequestException(
        'Register a valid bank account before requesting a settlement payout.'
      );
    }
    if (!maskedBank.isVerified) {
      throw new BadRequestException(
        'Your bank account must be verified by Company Admin before requesting payouts.'
      );
    }

    const fin = this.computeAuthoritativeVendorFinance(vendor, tenantId);
    if (fin.availableBalance <= 0) {
      throw new BadRequestException(
        'No eligible delivered balance available for payout request.'
      );
    }

    const requestedNet =
      typeof body?.amount === 'number' && Number.isFinite(body.amount)
        ? Math.round(body.amount)
        : fin.availableBalance;
    if (requestedNet <= 0) {
      throw new BadRequestException('Payout request amount must be greater than zero.');
    }
    if (requestedNet > fin.availableBalance) {
      throw new BadRequestException(
        `Requested amount (Rs ${requestedNet.toLocaleString('en-IN')}) exceeds eligible available balance (Rs ${fin.availableBalance.toLocaleString('en-IN')}).`
      );
    }

    const { commissionRatePercent, tdsRatePercent } = this.getVendorFinancialRates(
      vendor,
      tenantId
    );
    const netFactor = Math.max(0.01, (100 - commissionRatePercent - tdsRatePercent) / 100);
    const gross = Math.round(requestedNet / netFactor);
    const commission = Math.round((gross * commissionRatePercent) / 100);
    const tds = Math.max(0, gross - requestedNet - commission);

    const deliveredCount = fin.orderBreakdowns.filter((o) =>
      ['DELIVERED', 'COMPLETED'].includes(o.fulfilmentStatus)
    ).length;

    const newSettlement: VendorSettlement & Record<string, any> = {
      id: `stl-${Date.now()}`,
      settlementNumber: `SETTL-BLD-${Math.floor(10000 + Math.random() * 90000)}`,
      vendorId: vendor.id,
      period: 'On-Demand Settlement Request',
      orderCount: deliveredCount || 1,
      ordersCount: deliveredCount || 1,
      grossRevenue: gross,
      grossAmount: gross,
      platformCommission: commission,
      commissionAmount: commission,
      taxDeductions: tds,
      tdsAmount: tds,
      netPayable: requestedNet,
      netAmount: requestedNet,
      paymentMode: 'NEFT',
      status: 'PROCESSING',
      ...(idempotencyKey ? { payoutIdempotencyKey: idempotencyKey } : {}),
      createdAt: new Date().toISOString(),
    };

    vendorSettlements.unshift(newSettlement);
    await platformPersistenceService.upsert(PlatformSettlementModel, newSettlement);

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SETTLEMENT',
      title: `Payout Requested: ${newSettlement.settlementNumber}`,
      message: `${vendor.storeName} requested payout of ₹${requestedNet.toLocaleString('en-IN')}.`,
      severity: 'INFO',
      actionUrl: '/finance',
      metadata: { settlementId: newSettlement.id, vendorId: vendor.id },
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'settlement.status.updated',
      { settlement: newSettlement },
      tenantId
    );

    return {
      success: true,
      message: 'On-demand bank payout request submitted for NEFT/RTGS transfer.',
      data: this.enrichVendorSettlement(newSettlement, maskedBank),
    };
  }

  // ==========================================
  // 14. INVOICES & GST DOCUMENTS
  // ==========================================
  @Get('invoices')
  async getInvoices(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const mine = vendorInvoices.filter((i) => i.vendorId === vendor.id);
    return {
      success: true,
      count: mine.length,
      data: mine
    };
  }

  @Get('invoices/:id')
  async getInvoiceById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const anyInv = vendorInvoices.find((i) => i.id === id || i.invoiceNumber === id);
    if (anyInv && anyInv.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: cannot view another vendor tax invoice.');
    }
    if (!anyInv) throw new NotFoundException('Invoice not found');
    return { success: true, data: anyInv };
  }

  @Get('invoices/:id/pdf')
  async downloadVendorInvoicePdf(
    @Param('id') id: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const anyInv = vendorInvoices.find((i) => i.id === id || i.invoiceNumber === id);
    if (anyInv && anyInv.vendorId !== vendor.id) {
      throw new ForbiddenException('Access denied: cannot download another vendor tax invoice.');
    }
    if (!anyInv) throw new NotFoundException('Invoice not found');
    const pdfBuf = await gstInvoiceService.renderGstInvoicePdfBuffer(anyInv);
    res.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${anyInv.invoiceNumber}.pdf"`,
      'Content-Length': pdfBuf.length,
    });
    res.end(pdfBuf);
  }

  @Post('orders/:id/picking')
  async confirmOrderPicking(
    @Param('id') id: string,
    @Body() body: { pickedItems?: Array<{ productId: string; sku?: string; pickedQuantity: number; shortageReason?: string }>; notes?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = this.extractIdempotencyKey(idempotencyHeader, body);
    const replay = this.findOrderIdempotencyReplay(
      vendor,
      tenantId,
      id,
      'pickingIdempotencyKey',
      idempotencyKey
    );
    if (replay) {
      return {
        success: true,
        idempotentReplay: true,
        message: 'Material picking already recorded.',
        data: this.enrichVendorOrder(replay, vendor, tenantId),
      };
    }

    const order = await fulfilmentLifecycleService.vendorConfirmPicking(
      vendor.id,
      id,
      body || {},
      vendor.name || vendor.storeName
    );
    await this.persistOrderIdempotencyKey(order, 'pickingIdempotencyKey', idempotencyKey);
    return {
      success: true,
      message: 'Material picking recorded.',
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Post('orders/:id/packing')
  async confirmOrderPacking(
    @Param('id') id: string,
    @Body() body: any,
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = this.extractIdempotencyKey(idempotencyHeader, body);
    const replay = this.findOrderIdempotencyReplay(
      vendor,
      tenantId,
      id,
      'packingIdempotencyKey',
      idempotencyKey
    );
    if (replay) {
      return {
        success: true,
        idempotentReplay: true,
        message: 'Construction packing specifications already recorded.',
        data: this.enrichVendorOrder(replay, vendor, tenantId),
      };
    }

    const order = await fulfilmentLifecycleService.vendorConfirmPacking(
      vendor.id,
      id,
      body || {},
      vendor.name || vendor.storeName
    );
    await this.persistOrderIdempotencyKey(order, 'packingIdempotencyKey', idempotencyKey);
    return {
      success: true,
      message: body?.markPacked
        ? 'Order preparation completed and packed.'
        : 'Construction packing specifications recorded.',
      data: this.enrichVendorOrder(order, vendor, tenantId),
    };
  }

  @Post('orders/:id/ready-for-pickup')
  async markOrderReadyForPickup(
    @Param('id') id: string,
    @Body() body?: { warehouseId?: string; confirmItemsPrepared?: boolean; confirmQuantitiesVerified?: boolean; notes?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const idempotencyKey = this.extractIdempotencyKey(idempotencyHeader, body);
    const replay = this.findOrderIdempotencyReplay(
      vendor,
      tenantId,
      id,
      'readyForPickupIdempotencyKey',
      idempotencyKey
    );
    if (replay) {
      const existingShipment =
        fulfilmentLifecycleService.getOrderShipments(replay.orderNumber, replay.id)[0] || null;
      return {
        success: true,
        idempotentReplay: true,
        message: 'Order already marked Ready for Pickup.',
        data: {
          vendorOrder: this.enrichVendorOrder(replay, vendor, tenantId),
          shipment: existingShipment,
          eligiblePartnersCount: (existingShipment as any)?.eligiblePartnersCount ?? 0,
        },
      };
    }

    const resData = await fulfilmentLifecycleService.vendorMarkReadyForPickup(
      vendor.id,
      id,
      vendor.name || vendor.storeName,
      {
        warehouseId: body?.warehouseId,
        confirmItemsPrepared: body?.confirmItemsPrepared,
        confirmQuantitiesVerified: body?.confirmQuantitiesVerified,
        notes: body?.notes,
      }
    );
    await this.persistOrderIdempotencyKey(
      resData.vendorOrder,
      'readyForPickupIdempotencyKey',
      idempotencyKey
    );
    return {
      success: true,
      message: `Order marked Ready for Pickup (${resData.shipment.id}). ${resData.eligiblePartnersCount} eligible delivery partner(s) notified.`,
      data: {
        ...resData,
        vendorOrder: this.enrichVendorOrder(resData.vendorOrder, vendor, tenantId),
      },
    };
  }

  @Post('orders/:id/ready-for-dispatch')
  async markOrderReadyForDispatch(
    @Param('id') id: string,
    @Body() body?: { warehouseId?: string; confirmItemsPrepared?: boolean; confirmQuantitiesVerified?: boolean; notes?: string },
    @Headers('authorization') authHeader?: string
  ) {
    return this.markOrderReadyForPickup(id, body, authHeader);
  }

  @Post('orders/:id/handover')
  async handoverToDriver(
    @Param('id') _id: string,
    @Body() _body: { vehicleNumber?: string; driverName?: string; driverPhone?: string; handoverRef?: string; notes?: string },
    @Headers('authorization') authHeader?: string
  ) {
    await resolveStrictAuthenticatedVendor(authHeader);
    throw new ForbiddenException(
      'Vendors cannot manually mark an order as Picked Up or Dispatched. Delivery Partner confirmation is required.'
    );
  }

  // ==========================================
  // 15. BUSINESS REPORTS & ANALYTICS
  // ==========================================
  private buildVendorProductLookup(vendorId: string) {
    const myProducts = vendorProducts.filter((p) => p.vendorId === vendorId);
    const lookup = new Map<string, any>();
    for (const p of myProducts) {
      if (p.id) {
        lookup.set(p.id, p);
        if (String(p.id).startsWith('vp-')) {
          lookup.set(String(p.id).replace(/^vp-/, ''), p);
        }
      }
      if (p.sku) lookup.set(String(p.sku), p);
    }
    return { myProducts, lookup };
  }

  private aggregateVendorProductSales(
    validOrders: any[],
    myProducts: any[],
    prodLookup: Map<string, any>
  ) {
    const perfMap = new Map<
      string,
      {
        productId: string;
        name: string;
        sku: string;
        image: string;
        category: string;
        approvalStatus: string;
        isActive: boolean;
        status: string;
        unitsSold: number;
        orderIds: Set<string>;
        salesAmount: number;
      }
    >();

    for (const p of myProducts) {
      const thumb =
        (Array.isArray(p.imageItems) && p.imageItems[0]?.url) ||
        (Array.isArray(p.images) && p.images[0]) ||
        '';
      perfMap.set(p.id, {
        productId: p.id,
        name: p.name || '',
        sku: p.sku || '',
        image: thumb,
        category: p.childCategoryName || p.category || 'Uncategorized',
        approvalStatus: String(p.approvalStatus || 'DRAFT').toUpperCase(),
        isActive: p.isActive !== false && !(p as any).isSuspended,
        status: resolveVendorProductDisplayStatus(p),
        unitsSold: 0,
        orderIds: new Set<string>(),
        salesAmount: 0,
      });
    }

    for (const o of validOrders) {
      const items = Array.isArray(o.items) ? o.items : [];
      if (items.length === 0) continue;
      const orderSub = Number(o.subtotal || 0);
      const rawLineSum = items.reduce(
        (s: number, it: any) =>
          s + Number(it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)),
        0
      );

      for (const it of items) {
        const matchedProd =
          prodLookup.get(it.productId) ||
          prodLookup.get(String(it.productId || '').replace(/^vp-/, '')) ||
          prodLookup.get(it.sku);
        const pid = matchedProd?.id || it.productId || it.sku || it.name || `item-${items.indexOf(it)}`;
        const entry = perfMap.get(pid) || {
          productId: pid,
          name: matchedProd?.name || it.name || 'Catalog Item',
          sku: matchedProd?.sku || it.sku || '',
          image:
            it.image ||
            (Array.isArray(matchedProd?.imageItems) && matchedProd.imageItems[0]?.url) ||
            (Array.isArray(matchedProd?.images) && matchedProd.images[0]) ||
            '',
          category:
            matchedProd?.childCategoryName ||
            matchedProd?.category ||
            it.category ||
            'Uncategorized',
          approvalStatus: String(matchedProd?.approvalStatus || 'APPROVED').toUpperCase(),
          isActive: matchedProd ? matchedProd.isActive !== false : true,
          status: matchedProd ? resolveVendorProductDisplayStatus(matchedProd) : 'ACTIVE',
          unitsSold: 0,
          orderIds: new Set<string>(),
          salesAmount: 0,
        };
        const rawLine = Number(
          it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)
        );
        const allocatedRevenue =
          rawLineSum > 0 && orderSub > 0
            ? Math.round((rawLine / rawLineSum) * orderSub)
            : Math.round(rawLine);

        entry.unitsSold += Number(it.quantity || 1);
        entry.salesAmount += allocatedRevenue;
        if (o.orderNumber || o.id) entry.orderIds.add(String(o.orderNumber || o.id));
        perfMap.set(pid, entry);
      }
    }

    return Array.from(perfMap.values()).map((entry) => ({
      productId: entry.productId,
      name: entry.name,
      sku: entry.sku,
      image: entry.image,
      category: entry.category,
      approvalStatus: entry.approvalStatus,
      isActive: entry.isActive,
      status: entry.status,
      unitsSold: entry.unitsSold,
      orderCount: entry.orderIds.size,
      salesAmount: Math.round(entry.salesAmount),
    }));
  }

  @Get('reports/overview')
  async getReportsOverview(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);
    const allOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId);
    const periodOrders = allOrders
      .filter((o) => this.matchesReportDateWindow(o.createdAt, win.startDay, win.endDay))
      .map((o) => this.enrichVendorOrder(o, vendor, tenantId));

    const validPeriodOrders = periodOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    const fin = this.computeAuthoritativeVendorFinance(vendor, tenantId, {
      period: win.financePeriod,
      dateFrom: win.startDay,
      dateTo: win.endDay,
    });

    const { myProducts, lookup } = this.buildVendorProductLookup(vendor.id);
    const productStats = this.aggregateVendorProductSales(validPeriodOrders, myProducts, lookup);
    const bestPerformingProducts = productStats
      .filter((p) => p.salesAmount > 0 || p.unitsSold > 0)
      .sort((a, b) => b.salesAmount - a.salesAmount || b.unitsSold - a.unitsSold)
      .slice(0, 5);

    const lowStockProducts = myProducts
      .map((p: any) => {
        const stockCount = Math.max(0, Number(p.stockCount || 0));
        const reserved = Math.max(0, Number(p.reservedStock || 0));
        const available = Math.max(0, stockCount - reserved);
        const threshold = Number(p.lowStockThreshold ?? 10);
        return {
          productId: p.id,
          name: p.name || '',
          sku: p.sku || '',
          stockCount,
          reservedStock: reserved,
          availableStock: available,
          lowStockThreshold: threshold,
          status: available === 0 ? 'OUT_OF_STOCK' : available <= threshold ? 'LOW_STOCK' : 'IN_STOCK',
        };
      })
      .filter((p) => p.status !== 'IN_STOCK')
      .sort((a, b) => a.availableStock - b.availableStock)
      .slice(0, 8);

    const prevOrders = win.isBounded
      ? allOrders.filter((o) =>
          this.matchesReportDateWindow(o.createdAt, win.prevStartDay, win.prevEndDay)
        )
      : [];
    const validPrevOrders = prevOrders.filter(
      (o) => !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase())
    );
    const prevSales = Math.round(
      validPrevOrders.reduce((s, o) => s + Number(o.subtotal || 0), 0)
    );
    const calcPct = (curr: number, prev: number) =>
      prev <= 0 ? (curr > 0 ? 100 : 0) : Number((((curr - prev) / prev) * 100).toFixed(1));

    const newOrders = periodOrders.filter((o) => o.statusBucket === 'NEW').length;
    const acceptedOrders = periodOrders.filter((o) => o.statusBucket === 'ACCEPTED').length;
    const preparingOrders = periodOrders.filter((o) => o.statusBucket === 'PREPARING').length;
    const readyForPickupOrders = periodOrders.filter((o) => o.statusBucket === 'READY_FOR_PICKUP').length;
    const pickedUpOrders = periodOrders.filter((o) => o.statusBucket === 'PICKED_UP').length;
    const outForDeliveryOrders = periodOrders.filter((o) => o.statusBucket === 'OUT_FOR_DELIVERY').length;
    const completedOrders = periodOrders.filter((o) => o.statusBucket === 'DELIVERED').length;
    const rejectedOrders = periodOrders.filter(
      (o) => String(o.status || '').toUpperCase() === 'REJECTED'
    ).length;
    const cancelledOrders = periodOrders.filter(
      (o) => o.statusBucket === 'REJECTED_CANCELLED'
    ).length;
    const pendingOrders =
      newOrders + acceptedOrders + preparingOrders + readyForPickupOrders + pickedUpOrders + outForDeliveryOrders;

    // Customer order trends derived from vendor-scoped splits without exposing full personal phone PII
    const buyerCounts = new Map<string, { maskedPhone: string; orderCount: number; sales: number }>();
    for (const o of validPeriodOrders) {
      const rawPhone = String(o.customerPhone || '');
      const buyerKey = (rawPhone || o.customerName || 'buyer').toLowerCase();
      const maskedPhone = rawPhone.length >= 4 ? `•••• ${rawPhone.slice(-4)}` : 'Buyer';
      const prev = buyerCounts.get(buyerKey) || { maskedPhone, orderCount: 0, sales: 0 };
      prev.orderCount += 1;
      prev.sales += Math.round(Number(o.subtotal || 0));
      buyerCounts.set(buyerKey, prev);
    }
    const buyers = Array.from(buyerCounts.values());
    const repeatCustomers = buyers.filter((b) => b.orderCount > 1).length;

    return {
      success: true,
      data: {
        period: win.periodKey,
        periodLabel: win.label,
        dateFrom: win.startDay || null,
        dateTo: win.endDay || null,
        lastUpdated: new Date().toISOString(),
        totalSales: fin.totalSales,
        grossOrderValue: fin.grossOrderValue,
        grossRevenue: fin.grossOrderValue,
        eligibleVendorEarnings: fin.totalEligibleEarnings,
        holdingPendingDeliveryEarnings: fin.holdingPendingDeliveryEarnings,
        pendingSettlement: fin.pendingPayout,
        completedSettlements: fin.completedPayout,
        platformCommission: fin.platformCommission,
        taxDeducted: fin.taxDeducted,
        refundDeductions: fin.refundDeductions,
        availableBalance: fin.availableBalance,
        totalOrders: periodOrders.length,
        completedOrders,
        pendingOrders,
        cancelledOrders,
        rejectedOrders,
        newOrders,
        acceptedOrders,
        preparingOrders,
        readyForPickupOrders,
        pickedUpOrders,
        outForDeliveryOrders,
        activeProducts: myProducts.filter(
          (p) => p.isActive && p.approvalStatus === 'APPROVED' && !(p as any).isSuspended
        ).length,
        approvedProducts: myProducts.filter((p) => p.approvalStatus === 'APPROVED').length,
        pendingApprovalProducts: myProducts.filter(
          (p) => p.approvalStatus === 'PENDING_APPROVAL' || (p as any).revisionStatus === 'PENDING_APPROVAL'
        ).length,
        rejectedProducts: myProducts.filter((p) => p.approvalStatus === 'REJECTED').length,
        lowStockProductsCount: lowStockProducts.filter((p) => p.status === 'LOW_STOCK').length,
        outOfStockProductsCount: lowStockProducts.filter((p) => p.status === 'OUT_OF_STOCK').length,
        comparison: win.isBounded
          ? {
              supported: true,
              previousPeriodOrders: prevOrders.length,
              previousPeriodSales: prevSales,
              ordersGrowthPct: calcPct(periodOrders.length, prevOrders.length),
              salesGrowthPct: calcPct(fin.totalSales, prevSales),
            }
          : {
              supported: false,
              previousPeriodOrders: null,
              previousPeriodSales: null,
              ordersGrowthPct: null,
              salesGrowthPct: null,
            },
        bestPerformingProducts,
        lowStockProducts,
        customerTrends: {
          supported: true,
          uniqueCustomers: buyers.length,
          repeatCustomers,
          repeatOrderRatePercent:
            buyers.length > 0 ? Number(((repeatCustomers / buyers.length) * 100).toFixed(1)) : 0,
        },
        exportCapability: {
          csvSupported: true,
          pdfSupported: false,
          excelSupported: false,
          backendExportEndpointSupported: false,
          message:
            'CSV export is available using authenticated vendor sales data. Backend PDF and Excel multi-sheet export endpoints are not yet configured.',
        },
      },
    };
  }

  @Get('reports/sales')
  async getSalesReport(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('granularity') granularity: 'daily' | 'weekly' | 'monthly' = 'daily',
    @Query('category') category?: string,
    @Query('warehouseId') warehouseId?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);
    const { myProducts, lookup } = this.buildVendorProductLookup(vendor.id);

    const allOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId).map((o) =>
      this.enrichVendorOrder(o, vendor, tenantId)
    );
    let validOrders = allOrders.filter(
      (o) =>
        !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase()) &&
        this.matchesReportDateWindow(o.createdAt, win.startDay, win.endDay)
    );

    if (warehouseId && warehouseId.trim() && warehouseId.trim().toUpperCase() !== 'ALL') {
      const targetWh = warehouseId.trim();
      validOrders = validOrders.filter((o) => o.pickupWarehouseId === targetWh);
    }

    const catFilter = (category || '').trim().toLowerCase();
    const orderRevenueForFilter = (o: any): number => {
      if (!catFilter || catFilter === 'all') return Math.round(Number(o.subtotal || 0));
      const items = Array.isArray(o.items) ? o.items : [];
      const orderSub = Number(o.subtotal || 0);
      const rawLineSum = items.reduce(
        (s: number, it: any) =>
          s + Number(it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)),
        0
      );
      let matchedSum = 0;
      for (const it of items) {
        const prod =
          lookup.get(it.productId) ||
          lookup.get(String(it.productId || '').replace(/^vp-/, '')) ||
          lookup.get(it.sku);
        const itemCat = String(
          prod?.childCategoryName || prod?.category || it.category || ''
        ).toLowerCase();
        if (itemCat === catFilter) {
          const line = Number(
            it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)
          );
          matchedSum += rawLineSum > 0 && orderSub > 0 ? (line / rawLineSum) * orderSub : line;
        }
      }
      return Math.round(matchedSum);
    };

    if (catFilter && catFilter !== 'all') {
      validOrders = validOrders.filter((o) => orderRevenueForFilter(o) > 0);
    }

    const totalRevenue = Math.round(
      validOrders.reduce((s, o) => s + orderRevenueForFilter(o), 0)
    );
    const grossOrderValue = Math.round(
      validOrders.reduce((s, o) => s + Number(o.totalAmount || o.subtotal || 0), 0)
    );
    const totalOrders = validOrders.length;
    const averageOrderValue = totalOrders > 0 ? Math.round(totalRevenue / totalOrders) : 0;

    // Time-series grouping (daily / weekly / monthly)
    const bucketMap = new Map<
      string,
      { date: string; label: string; sales: number; grossOrderValue: number; orders: number }
    >();
    const safeGranularity = ['weekly', 'monthly'].includes(String(granularity || '').toLowerCase())
      ? String(granularity).toLowerCase()
      : 'daily';

    for (const o of validOrders) {
      const created = new Date(o.createdAt || Date.now());
      let key = String(o.createdAt || '').slice(0, 10) || created.toISOString().slice(0, 10);
      let label = created.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' });
      if (safeGranularity === 'weekly') {
        const day = created.getUTCDay();
        const monday = new Date(
          Date.UTC(created.getUTCFullYear(), created.getUTCMonth(), created.getUTCDate() - ((day + 6) % 7))
        );
        key = monday.toISOString().slice(0, 10);
        label = `Wk ${monday.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' })}`;
      } else if (safeGranularity === 'monthly') {
        key = `${created.getUTCFullYear()}-${String(created.getUTCMonth() + 1).padStart(2, '0')}`;
        label = created.toLocaleDateString('en-IN', { month: 'short', year: '2-digit' });
      }
      const prev = bucketMap.get(key) || {
        date: key,
        label,
        sales: 0,
        grossOrderValue: 0,
        orders: 0,
      };
      prev.sales += orderRevenueForFilter(o);
      prev.grossOrderValue += Math.round(Number(o.totalAmount || o.subtotal || 0));
      prev.orders += 1;
      bucketMap.set(key, prev);
    }
    const dailySummary = Array.from(bucketMap.values()).sort((a, b) =>
      a.date.localeCompare(b.date)
    );

    // Category aggregation
    const catMap = new Map<
      string,
      { name: string; revenue: number; orderIds: Set<string>; unitsSold: number }
    >();
    for (const o of validOrders) {
      const items = Array.isArray(o.items) ? o.items : [];
      const orderSub = Number(o.subtotal || 0);
      const rawLineSum = items.reduce(
        (s: number, it: any) =>
          s + Number(it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)),
        0
      );
      for (const it of items) {
        const prod =
          lookup.get(it.productId) ||
          lookup.get(String(it.productId || '').replace(/^vp-/, '')) ||
          lookup.get(it.sku);
        const catName = prod?.childCategoryName || prod?.category || it.category || 'Uncategorized';
        if (catFilter && catFilter !== 'all' && catName.toLowerCase() !== catFilter) continue;
        const line = Number(
          it.totalPrice ?? it.totalAmount ?? (it.unitPrice || 0) * (it.quantity || 1)
        );
        const allocated = rawLineSum > 0 && orderSub > 0 ? Math.round((line / rawLineSum) * orderSub) : Math.round(line);
        const prev = catMap.get(catName) || {
          name: catName,
          revenue: 0,
          orderIds: new Set<string>(),
          unitsSold: 0,
        };
        prev.revenue += allocated;
        prev.unitsSold += Number(it.quantity || 1);
        if (o.orderNumber || o.id) prev.orderIds.add(String(o.orderNumber || o.id));
        catMap.set(catName, prev);
      }
    }
    const catTotal = Array.from(catMap.values()).reduce((s, c) => s + c.revenue, 0) || 1;
    const topCategories = Array.from(catMap.values())
      .map((c) => ({
        name: c.name,
        revenue: Math.round(c.revenue),
        orderCount: c.orderIds.size,
        unitsSold: c.unitsSold,
        percentage: c.revenue > 0 ? Number(((c.revenue / catTotal) * 100).toFixed(1)) : 0,
      }))
      .sort((a, b) => b.revenue - a.revenue);

    // Warehouse sales attribution strictly from vendor order splits
    const whMap = new Map<
      string,
      { warehouseId: string; warehouseName: string; salesAmount: number; orderCount: number }
    >();
    for (const o of validOrders) {
      const whId = o.pickupWarehouseId || 'unassigned';
      const whName = o.pickupWarehouseName || 'Registered Primary Dispatch';
      const prev = whMap.get(whId) || {
        warehouseId: whId,
        warehouseName: whName,
        salesAmount: 0,
        orderCount: 0,
      };
      prev.salesAmount += orderRevenueForFilter(o);
      prev.orderCount += 1;
      whMap.set(whId, prev);
    }
    const salesByWarehouse = Array.from(whMap.values()).sort(
      (a, b) => b.salesAmount - a.salesAmount
    );

    const salesByProduct = this.aggregateVendorProductSales(validOrders, myProducts, lookup)
      .filter((p) => p.salesAmount > 0 || p.unitsSold > 0)
      .sort((a, b) => b.salesAmount - a.salesAmount || b.unitsSold - a.unitsSold);

    const safeLimit = Math.max(1, Math.min(100, Number(limitParam || 20)));
    const totalRecords = validOrders.length;
    const totalPages = Math.max(1, Math.ceil(totalRecords / safeLimit));
    const safePage = Math.min(Math.max(1, Number(pageParam || 1)), totalPages);
    const records = validOrders
      .slice((safePage - 1) * safeLimit, safePage * safeLimit)
      .map((o) => ({
        orderId: o.id,
        orderNumber: o.orderNumber,
        createdAt: o.createdAt,
        status: o.status,
        statusBucket: o.statusBucket,
        paymentMethod: o.paymentMethod,
        paymentStatus: o.paymentStatus,
        warehouseId: o.pickupWarehouseId || '',
        warehouseName: o.pickupWarehouseName || 'Primary Dispatch',
        subtotal: orderRevenueForFilter(o),
        gstAmount: Math.round(Number(o.gstAmount ?? o.gstTotal ?? 0)),
        totalAmount: Math.round(Number(o.totalAmount || o.subtotal || 0)),
        isMultiVendorOrder: Boolean(o.isMultiVendorOrder),
        itemCount: Array.isArray(o.items) ? o.items.length : 0,
      }));

    return {
      success: true,
      period: win.periodKey,
      periodLabel: win.label,
      granularity: safeGranularity,
      lastUpdated: new Date().toISOString(),
      totalRevenue,
      totalSales: totalRevenue,
      grossOrderValue,
      totalOrders,
      averageOrderValue,
      topCategories,
      dailySummary,
      salesByProduct,
      salesByWarehouse,
      page: safePage,
      limit: safeLimit,
      total: totalRecords,
      totalPages,
      records,
    };
  }

  @Get('reports/products')
  async getProductsPerformanceReport(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('category') category?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('sort') sort = 'sales',
    @Query('page') pageParam = '1',
    @Query('limit') limitParam = '20'
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);
    const { myProducts, lookup } = this.buildVendorProductLookup(vendor.id);

    const validOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId).filter(
      (o) =>
        !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase()) &&
        this.matchesReportDateWindow(o.createdAt, win.startDay, win.endDay)
    );

    const summary = {
      totalProducts: myProducts.length,
      activeProducts: myProducts.filter(
        (p) => p.isActive !== false && p.approvalStatus === 'APPROVED' && !(p as any).isSuspended
      ).length,
      approvedProducts: myProducts.filter((p) => p.approvalStatus === 'APPROVED').length,
      pendingApprovalProducts: myProducts.filter(
        (p) => p.approvalStatus === 'PENDING_APPROVAL' || (p as any).revisionStatus === 'PENDING_APPROVAL'
      ).length,
      rejectedProducts: myProducts.filter((p) => p.approvalStatus === 'REJECTED').length,
      draftProducts: myProducts.filter((p) => (p.approvalStatus || 'DRAFT') === 'DRAFT').length,
    };

    let rows = this.aggregateVendorProductSales(validOrders, myProducts, lookup);
    const categories = Array.from(new Set(rows.map((r) => r.category).filter(Boolean))).sort();

    if (category && category.trim() && category.trim().toUpperCase() !== 'ALL') {
      const catLow = category.trim().toLowerCase();
      rows = rows.filter((r) => r.category.toLowerCase() === catLow);
    }

    if (status && status.trim() && status.trim().toUpperCase() !== 'ALL') {
      const st = status.trim().toUpperCase();
      if (st === 'ACTIVE') rows = rows.filter((r) => r.isActive && r.approvalStatus === 'APPROVED');
      else if (st === 'APPROVED') rows = rows.filter((r) => r.approvalStatus === 'APPROVED');
      else rows = rows.filter((r) => r.approvalStatus === st || r.status === st);
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      rows = rows.filter(
        (r) =>
          r.name.toLowerCase().includes(q) ||
          r.sku.toLowerCase().includes(q) ||
          r.category.toLowerCase().includes(q)
      );
    }

    const sortKey = String(sort || 'sales').trim().toLowerCase();
    rows.sort((a, b) => {
      if (sortKey === 'units') return b.unitsSold - a.unitsSold || b.salesAmount - a.salesAmount;
      if (sortKey === 'orders') return b.orderCount - a.orderCount || b.salesAmount - a.salesAmount;
      return b.salesAmount - a.salesAmount || b.unitsSold - a.unitsSold;
    });

    const total = rows.length;
    const limit = Math.max(1, Math.min(100, Number(limitParam || 20)));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const page = Math.min(Math.max(1, Number(pageParam || 1)), totalPages);

    return {
      success: true,
      period: win.periodKey,
      lastUpdated: new Date().toISOString(),
      summary,
      categories,
      total,
      page,
      limit,
      totalPages,
      data: rows.slice((page - 1) * limit, page * limit),
    };
  }

  @Get('reports/warehouses')
  async getWarehousesReport(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('page') pageParam = '1',
    @Query('limit') limitParam = '20'
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);
    const mineWarehouses = vendorWarehouses.filter((w: any) => w.vendorId === vendor.id);
    const myProds = vendorProducts.filter((p) => p.vendorId === vendor.id) as any[];
    const tenantWarehouses = companyAdminDataService.getTenantWarehouses(tenantId);
    const fallbackDarkStore =
      tenantWarehouses.find((w: any) => w.id === vendor.businessInfo?.assignedDarkStoreId) ||
      tenantWarehouses[0];

    const validOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId)
      .map((o) => this.enrichVendorOrder(o, vendor, tenantId))
      .filter(
        (o) =>
          !['CANCELLED', 'REJECTED'].includes(String(o.status || '').toUpperCase()) &&
          this.matchesReportDateWindow(o.createdAt, win.startDay, win.endDay)
      );

    const whStats = mineWarehouses.map((wh: any) => {
      let totalProducts = 0;
      let totalStockQuantity = 0;
      let reservedQuantity = 0;
      let lowStockProducts = 0;
      let outOfStockProducts = 0;

      for (const p of myProds) {
        const allocs = this.buildVendorWarehouseAllocations(p, mineWarehouses, fallbackDarkStore);
        const alloc = allocs.find((a) => a.warehouseId === wh.id);
        if (!alloc) continue;
        const threshold = Number(p.lowStockThreshold ?? 10);
        totalProducts += 1;
        totalStockQuantity += alloc.physicalQty;
        reservedQuantity += alloc.reservedQty;
        if (alloc.availableQty === 0) outOfStockProducts += 1;
        else if (alloc.availableQty <= threshold) lowStockProducts += 1;
      }

      const whOrders = validOrders.filter((o) => o.pickupWarehouseId === wh.id);
      const salesAmount = Math.round(
        whOrders.reduce((s, o) => s + Number(o.subtotal || 0), 0)
      );

      const isActive = wh.isActive !== false && wh.status !== 'INACTIVE';
      return {
        warehouseId: wh.id,
        warehouseName: wh.warehouseName || wh.name,
        city: wh.city || '',
        state: wh.state || '',
        pincode: wh.pincode || '',
        address: wh.address || '',
        status: isActive ? 'ACTIVE' : 'INACTIVE',
        verificationStatus: String(
          wh.verificationStatus || (wh.needsManualReview ? 'PENDING_VERIFICATION' : 'APPROVED')
        ).toUpperCase(),
        pickupAvailable: wh.pickupAvailable !== false,
        isPrimary: Boolean(wh.isPrimary),
        totalProducts,
        totalStockQuantity,
        reservedQuantity,
        availableQuantity: Math.max(0, totalStockQuantity - reservedQuantity),
        lowStockProducts,
        outOfStockProducts,
        orderCount: whOrders.length,
        salesAmount,
      };
    });

    const summary = {
      totalWarehouses: whStats.length,
      activeWarehouses: whStats.filter((w) => w.status === 'ACTIVE').length,
      totalStockQuantity: whStats.reduce((s, w) => s + w.totalStockQuantity, 0),
      totalAvailableQuantity: whStats.reduce((s, w) => s + w.availableQuantity, 0),
      lowStockProducts: whStats.reduce((s, w) => s + w.lowStockProducts, 0),
      outOfStockProducts: whStats.reduce((s, w) => s + w.outOfStockProducts, 0),
    };

    let filtered = [...whStats];
    if (status && status.trim() && status.trim().toUpperCase() !== 'ALL') {
      const st = status.trim().toUpperCase();
      filtered = filtered.filter((w) => w.status === st || w.verificationStatus === st);
    }
    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      filtered = filtered.filter(
        (w) =>
          w.warehouseName.toLowerCase().includes(q) ||
          w.city.toLowerCase().includes(q) ||
          w.pincode.toLowerCase().includes(q)
      );
    }

    const total = filtered.length;
    const limit = Math.max(1, Math.min(100, Number(limitParam || 20)));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const page = Math.min(Math.max(1, Number(pageParam || 1)), totalPages);

    return {
      success: true,
      period: win.periodKey,
      lastUpdated: new Date().toISOString(),
      summary,
      total,
      page,
      limit,
      totalPages,
      data: filtered.slice((page - 1) * limit, page * limit),
    };
  }

  @Get('reports/cancellations-refunds')
  async getCancellationsRefundsReport(
    @Headers('authorization') authHeader?: string,
    @Query('period') period?: string,
    @Query('dateFrom') dateFrom?: string,
    @Query('dateTo') dateTo?: string,
    @Query('type') type?: string,
    @Query('refundStatus') refundStatus?: string,
    @Query('search') search?: string,
    @Query('page') pageParam = '1',
    @Query('limit') limitParam = '20'
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const win = this.resolveReportDateWindow(period, dateFrom, dateTo);

    const allEnrichedOrders = this.getDeduplicatedVendorOrders(vendor.id, tenantId).map((o) =>
      this.enrichVendorOrder(o, vendor, tenantId)
    );
    const negativeOrders = allEnrichedOrders.filter((o) => {
      const ts = o.rejectedAt || o.cancelledAt || o.updatedAt || o.createdAt;
      const stUpper = String(o.status || '').toUpperCase();
      const isCancelledOrRejected = stUpper === 'CANCELLED' || stUpper === 'REJECTED';
      const hasRefundLifecycle = Boolean(o.refundStatus);
      return (
        (isCancelledOrRejected || hasRefundLifecycle) &&
        this.matchesReportDateWindow(ts, win.startDay, win.endDay)
      );
    });

    const mineReturns = vendorReturns.filter(
      (r) =>
        r.vendorId === vendor.id &&
        this.matchesReportDateWindow(
          r.resolvedAt || r.requestedAt || (r as any).updatedAt || (r as any).createdAt,
          win.startDay,
          win.endDay
        )
    );

    const normalizeOrderRefundStatus = (o: any): string => {
      const explicit = String(o.refundStatus || '').trim().toUpperCase();
      if (['INITIATED', 'REQUESTED', 'PENDING'].includes(explicit)) return 'INITIATED';
      if (['PROCESSING', 'IN_PROGRESS'].includes(explicit)) return 'PROCESSING';
      if (['REFUNDED', 'COMPLETED', 'SUCCESS'].includes(explicit)) return 'COMPLETED';
      if (['FAILED', 'ERROR'].includes(explicit)) return 'FAILED';
      const payMethod = String(o.paymentMethod || 'COD').toUpperCase();
      const payStatus = String(o.paymentStatus || 'PENDING').toUpperCase();
      if (payMethod !== 'COD' && payStatus === 'PAID') return 'INITIATED';
      return 'NOT_APPLICABLE';
    };

    const normalizeReturnRefundStatus = (r: any): string => {
      const st = String(r.status || 'REQUESTED').toUpperCase();
      if (st === 'REFUNDED' || st === 'COMPLETED') return 'COMPLETED';
      if (st === 'APPROVED' || st === 'INSPECTION_PENDING') return 'PROCESSING';
      if (st === 'FAILED') return 'FAILED';
      if (st === 'REJECTED') return 'NOT_APPLICABLE';
      return 'INITIATED';
    };

    const records = [
      ...negativeOrders.map((o) => {
        const stUpper = String(o.status || '').toUpperCase();
        const recType = stUpper === 'REJECTED' ? 'REJECTION' : 'CANCELLATION';
        const normRefund = normalizeOrderRefundStatus(o);
        return {
          id: `cr-ord-${o.id}`,
          recordType: recType,
          orderId: o.id,
          orderNumber: o.orderNumber,
          orderStatus: stUpper,
          paymentMethod: o.paymentMethod || 'COD',
          paymentStatus: o.paymentStatus || 'PENDING',
          refundStatus: normRefund,
          refundAmount:
            normRefund === 'NOT_APPLICABLE'
              ? 0
              : Math.round(Number(o.totalAmount || o.subtotal || 0)),
          orderAmount: Math.round(Number(o.totalAmount || o.subtotal || 0)),
          reason:
            (o as any).rejectionReason ||
            o.cancellationReason ||
            'Cancelled prior to site delivery',
          timestamp: (o as any).rejectedAt || o.cancelledAt || o.updatedAt || o.createdAt,
        };
      }),
      ...mineReturns.map((r: any) => {
        const normRefund = normalizeReturnRefundStatus(r);
        return {
          id: `cr-ret-${r.id}`,
          recordType: 'RETURN',
          orderId: r.orderNumber,
          orderNumber: r.orderNumber,
          orderStatus: String(r.status || 'REQUESTED').toUpperCase(),
          paymentMethod: 'ORDER_RETURN',
          paymentStatus: r.status === 'REFUNDED' ? 'REFUNDED' : 'PENDING',
          refundStatus: normRefund,
          refundAmount:
            normRefund === 'NOT_APPLICABLE' ? 0 : Math.round(Number(r.totalRefundAmount || 0)),
          orderAmount: Math.round(Number(r.totalRefundAmount || 0)),
          reason: r.rejectionReason || r.reason || 'Customer return / inspection request',
          timestamp: r.resolvedAt || r.requestedAt || r.updatedAt || r.createdAt,
        };
      }),
    ].sort((a, b) => String(b.timestamp || '').localeCompare(String(a.timestamp || '')));

    const summary = {
      cancelledOrders: records.filter((r) => r.recordType === 'CANCELLATION').length,
      rejectedOrders: records.filter((r) => r.recordType === 'REJECTION').length,
      returnRequests: records.filter((r) => r.recordType === 'RETURN').length,
      refundInitiated: records.filter((r) => r.refundStatus === 'INITIATED').length,
      refundProcessing: records.filter((r) => r.refundStatus === 'PROCESSING').length,
      refundCompleted: records.filter((r) => r.refundStatus === 'COMPLETED').length,
      refundFailed: records.filter((r) => r.refundStatus === 'FAILED').length,
      totalRefundAmount: Math.round(
        records
          .filter((r) => r.refundStatus === 'COMPLETED' || r.refundStatus === 'PROCESSING' || r.refundStatus === 'INITIATED')
          .reduce((s, r) => s + r.refundAmount, 0)
      ),
      cancelledOrderValue: Math.round(
        records
          .filter((r) => r.recordType === 'CANCELLATION' || r.recordType === 'REJECTION')
          .reduce((s, r) => s + r.orderAmount, 0)
      ),
    };

    let filtered = [...records];
    if (type && type.trim() && type.trim().toUpperCase() !== 'ALL') {
      const t = type.trim().toUpperCase();
      filtered = filtered.filter((r) => r.recordType === t);
    }
    if (refundStatus && refundStatus.trim() && refundStatus.trim().toUpperCase() !== 'ALL') {
      const rs = refundStatus.trim().toUpperCase();
      filtered = filtered.filter((r) => r.refundStatus === rs);
    }
    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      filtered = filtered.filter(
        (r) =>
          String(r.orderNumber || '').toLowerCase().includes(q) ||
          String(r.reason || '').toLowerCase().includes(q)
      );
    }

    const total = filtered.length;
    const limit = Math.max(1, Math.min(100, Number(limitParam || 20)));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const page = Math.min(Math.max(1, Number(pageParam || 1)), totalPages);

    return {
      success: true,
      period: win.periodKey,
      lastUpdated: new Date().toISOString(),
      summary,
      total,
      page,
      limit,
      totalPages,
      data: filtered.slice((page - 1) * limit, page * limit),
    };
  }

  // ==========================================
  // 16. EMPLOYEE & TEAM MANAGEMENT (7 ROLES)
  // ==========================================
  @Get('team')
  getTeam() {
    return {
      success: true,
      count: vendorEmployees.length,
      data: vendorEmployees
    };
  }

  @Post('team/invite')
  inviteTeamMember(@Body() body: { name: string; email: string; phone: string; role: VendorRole; permissions: string[] }) {
    if (!body.name || !body.email || !body.role) {
      throw new BadRequestException('Employee name, email, and role are required.');
    }

    const newEmp: VendorEmployee = {
      id: `emp-${Date.now()}`,
      vendorId: DEFAULT_VENDOR_ID,
      name: body.name,
      email: body.email,
      phone: body.phone || '',
      role: body.role,
      status: 'INVITED',
      permissions: body.permissions || ['CATALOG_VIEW', 'ORDERS_VIEW'],
      invitedAt: new Date().toISOString()
    };

    vendorEmployees.push(newEmp);

    return {
      success: true,
      message: `Invitation email dispatched to ${body.email} with ${body.role} credentials.`,
      data: newEmp
    };
  }

  @Put('team/:id/role')
  updateTeamRole(@Param('id') id: string, @Body() body: { role: VendorRole; permissions?: string[] }) {
    const emp = vendorEmployees.find((e) => e.id === id);
    if (!emp) throw new NotFoundException('Team member not found');
    emp.role = body.role;
    if (body.permissions) emp.permissions = body.permissions;
    return { success: true, message: 'Member role updated successfully.', data: emp };
  }

  @Delete('team/:id')
  removeTeamMember(@Param('id') id: string) {
    vendorEmployees = vendorEmployees.filter((e) => e.id !== id);
    return { success: true, message: 'Team member removed from vendor organization.' };
  }

  @Get('team/audit-logs')
  getTeamAuditLogs() {
    return {
      success: true,
      data: currentVendor.auditLogs || []
    };
  }

  // ==========================================
  // 17. VENDOR SUPPORT TICKETS & HELPDESK
  // ==========================================
  @Get('support/categories')
  async getSupportCategories(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const categories = await supportService.getCategories('VENDOR', tenantId);
    return {
      success: true,
      data: {
        categories: categories.map((c) => ({
          id: c.id,
          code: c.code,
          name: c.name,
          label: c.name,
          description: c.description || '',
          issueTypes: (c.issueTypes || []).map((it) => ({
            ...it,
            label: it.name,
          })),
        })),
        priorities: [
          { code: 'LOW', label: 'Low' },
          { code: 'NORMAL', label: 'Normal' },
          { code: 'HIGH', label: 'High' },
          { code: 'URGENT', label: 'Urgent' },
        ],
        statuses: [
          'NEW',
          'OPEN',
          'ASSIGNED',
          'IN_PROGRESS',
          'WAITING_FOR_VENDOR',
          'ESCALATED',
          'RESOLVED',
          'CLOSED',
          'REOPENED',
        ],
      },
    };
  }

  @Get('support/tickets')
  async getSupportTickets(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('category') category?: string,
    @Query('issueType') issueType?: string,
    @Query('search') search?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const res = await supportService.listRequesterTickets({
      actorRole: 'VENDOR',
      actorId: vendor.id,
      status,
      category,
      issueType,
      search,
      page: page ? Number(page) : undefined,
      limit: limit ? Number(limit) : undefined,
    });
    return {
      success: true,
      count: res.meta.total,
      statusCounts: res.statusCounts,
      meta: res.meta,
      data: res.data,
    };
  }

  @Get('support/tickets/:id')
  async getSupportTicketById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tkt = await supportService.getRequesterTicketById('VENDOR', vendor.id, id);
    return {
      success: true,
      data: tkt,
    };
  }

  @Post('support/attachments')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  async uploadSupportAttachment(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    if (!file) {
      throw new BadRequestException('Please attach a valid PDF or image file (<= 5 MB).');
    }
    const stored = await storageService.uploadKycDocument(
      file.buffer,
      file.originalname,
      file.mimetype,
      'OTHER',
      `Support Attachment - ${file.originalname}`
    );
    return {
      success: true,
      data: {
        id: stored.id,
        vendorId: vendor.id,
        fileName: stored.fileName,
        mimeType: stored.mimeType,
        fileSize: stored.fileSize,
        storageKey: stored.storageKey,
        url: `/api/v1/vendor/support/attachments/${encodeURIComponent(stored.storageKey)}`,
        uploadedAt: stored.uploadedAt,
      },
    };
  }

  @Get('support/attachments/:storageKey')
  async getSupportAttachmentFile(
    @Param('storageKey') storageKey: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string
  ) {
    let isAdmin = false;
    try {
      companyAdminSecurityService.verifyAccessToken(authHeader);
      isAdmin = true;
    } catch {
      isAdmin = false;
    }

    if (!isAdmin) {
      const vendor = await resolveStrictAuthenticatedVendor(authHeader);
      const ownTickets = vendorSupportTickets.filter((t) => t.vendorId === vendor.id);
      const belongsToVendor = ownTickets.some((t: any) => {
        const topAttachments = Array.isArray(t.attachments) ? t.attachments : [];
        if (topAttachments.some((a: any) => a?.storageKey === storageKey)) return true;
        const msgs = Array.isArray(t.messages) ? t.messages : [];
        return msgs.some(
          (m: any) =>
            Array.isArray(m?.attachments) &&
            m.attachments.some((a: any) => a?.storageKey === storageKey)
        );
      });
      const ownedByAnyOtherVendor = vendorSupportTickets
        .filter((t) => t.vendorId !== vendor.id)
        .some((t: any) => {
          const topAttachments = Array.isArray(t.attachments) ? t.attachments : [];
          if (topAttachments.some((a: any) => a?.storageKey === storageKey)) return true;
          const msgs = Array.isArray(t.messages) ? t.messages : [];
          return msgs.some(
            (m: any) =>
              Array.isArray(m?.attachments) &&
              m.attachments.some((a: any) => a?.storageKey === storageKey)
          );
        });
      if (ownedByAnyOtherVendor && !belongsToVendor) {
        throw new ForbiddenException('Access denied: attachment belongs to another vendor.');
      }
    }
    const resolved = storageService.getDocumentFilePath(storageKey);
    res.setHeader('Content-Type', resolved.mimeType);
    res.setHeader('Content-Disposition', `inline; filename="${storageKey}"`);
    res.setHeader('Content-Length', String(resolved.fileSize));
    res.setHeader('Cache-Control', 'no-store, private');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    return res.sendFile(resolved.filePath);
  }

  @Post('support/tickets')
  async createSupportTicket(
    @Body()
    body: any,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tkt = await supportService.createVendorTicket(vendor, body || {});
    return {
      success: true,
      message: 'Support ticket submitted. Partner support team notified.',
      data: tkt,
    };
  }

  @Post('support/tickets/:id/messages')
  async addSupportTicketMessage(
    @Param('id') id: string,
    @Body()
    body: {
      text?: string;
      message?: string;
      attachments?: Array<{
        id?: string;
        fileName: string;
        mimeType?: string;
        fileSize?: number;
        storageKey: string;
        url?: string;
      }>;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const sanitizedAttachments = Array.isArray(body.attachments)
      ? body.attachments
          .filter((a) => a && typeof a.storageKey === 'string' && a.storageKey.trim())
          .slice(0, 5)
          .map((a) => ({
            id: a.id || `att-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
            fileName: String(a.fileName || a.storageKey).trim(),
            mimeType: String(a.mimeType || 'application/octet-stream'),
            fileSize: Number(a.fileSize || 0),
            storageKey: String(a.storageKey).trim(),
            url:
              a.url ||
              `/api/v1/vendor/support/attachments/${encodeURIComponent(String(a.storageKey).trim())}`,
          }))
      : [];

    const res = await supportService.addRequesterReply({
      idOrNumber: id,
      actorId: vendor.id,
      actorName: vendor.name || vendor.storeName || 'Vendor Partner',
      actorRole: 'VENDOR',
      message: String(body.text || body.message || ''),
      attachments: sanitizedAttachments,
    });

    return {
      success: true,
      message: 'Message sent.',
      data: res.messageRecord,
      ticket: res.ticket,
    };
  }

  // ==========================================
  // 18. VENDOR PROFILE, BANK & SETTINGS
  // ==========================================
  @Get('profile')
  async getVendorProfile(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const serialized = serializeVendorProfile(vendor);
    return {
      success: true,
      data: serialized,
      vendor: serialized
    };
  }

  @Put('profile')
  async updateVendorProfile(@Body() body: any, @Headers('authorization') authHeader?: string) {
    const target = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(target);
    const incomingInfo = body?.businessInfo || {};

    if (typeof body?.storeName === 'string' && body.storeName.trim()) {
      const storeCheck = validateStoreName(body.storeName.trim());
      if (!storeCheck.isValid) {
        throw new BadRequestException(storeCheck.error || 'Invalid store display name.');
      }
      target.storeName = body.storeName.trim();
    } else if (typeof incomingInfo.storeName === 'string' && incomingInfo.storeName.trim()) {
      const storeCheck = validateStoreName(incomingInfo.storeName.trim());
      if (!storeCheck.isValid) {
        throw new BadRequestException(storeCheck.error || 'Invalid store display name.');
      }
      target.storeName = incomingInfo.storeName.trim();
    }

    const updatedOwner =
      (typeof body?.name === 'string' && body.name.trim()) ||
      (typeof incomingInfo.contactPerson === 'string' && incomingInfo.contactPerson.trim()) ||
      undefined;
    if (updatedOwner) {
      const ownerCheck = validateName(updatedOwner, 'Owner / Authorized Contact Name');
      if (!ownerCheck.isValid) {
        throw new BadRequestException(ownerCheck.error || 'Invalid owner name.');
      }
      target.name = updatedOwner;
    }

    if (typeof incomingInfo.businessName === 'string' && incomingInfo.businessName.trim()) {
      const legalCheck = validateLegalBusinessName(incomingInfo.businessName.trim());
      if (!legalCheck.isValid) {
        throw new BadRequestException(legalCheck.error || 'Invalid legal business name.');
      }
    }
    if (
      typeof incomingInfo.yearOfEstablishment === 'string' &&
      incomingInfo.yearOfEstablishment.trim()
    ) {
      const yearCheck = validateYearOfEstablishment(incomingInfo.yearOfEstablishment.trim());
      if (!yearCheck.isValid) {
        throw new BadRequestException(yearCheck.error || 'Enter a valid 4-digit establishment year.');
      }
    }
    if (typeof incomingInfo.website === 'string' && incomingInfo.website.trim()) {
      const webCheck = validateWebsite(incomingInfo.website.trim());
      if (!webCheck.isValid) {
        throw new BadRequestException(webCheck.error || 'Enter a valid http:// or https:// website URL.');
      }
    }
    if (typeof incomingInfo.description === 'string' && incomingInfo.description.trim()) {
      const descCheck = validateBusinessDescription(incomingInfo.description.trim());
      if (!descCheck.isValid) {
        throw new BadRequestException(descCheck.error || 'Invalid business description.');
      }
    }

    const updatedEmail =
      (typeof body?.email === 'string' && body.email.trim().toLowerCase()) ||
      (typeof incomingInfo.email === 'string' && incomingInfo.email.trim().toLowerCase()) ||
      undefined;
    if (updatedEmail) {
      const emailCheck = validateEmail(updatedEmail);
      if (!emailCheck.isValid) {
        throw new BadRequestException(emailCheck.error || 'Invalid business email address.');
      }
      target.email = updatedEmail;
    }

    const updatedPhone =
      (typeof body?.phone === 'string' && body.phone.trim()) ||
      (typeof incomingInfo.phone === 'string' && incomingInfo.phone.trim()) ||
      undefined;
    if (updatedPhone) {
      const phoneCheck = validateIndianMobile(updatedPhone);
      if (!phoneCheck.isValid) {
        throw new BadRequestException(phoneCheck.error || 'Enter a valid 10-digit Indian mobile number.');
      }
      target.phone = phoneCheck.normalized || updatedPhone;
    }

    if (body?.logoUrl !== undefined) {
      target.logoUrl = body.logoUrl || undefined;
      target.businessInfo.logo = body.logoUrl || undefined;
    }
    if (body?.logoMetadata !== undefined) {
      target.logoMetadata = body.logoMetadata || undefined;
      target.businessInfo.logoMetadata = body.logoMetadata || undefined;
    }

    const existingAddr = target.businessInfo?.address || ({} as any);
    const incomingAddr = incomingInfo.address || {};
    const mergedAddress = {
      ...existingAddr,
      ...(incomingAddr.building !== undefined && incomingAddr.building !== '' ? { building: String(incomingAddr.building).trim() } : {}),
      ...(incomingAddr.street !== undefined && incomingAddr.street !== '' ? { street: String(incomingAddr.street).trim() } : {}),
      ...(incomingAddr.area !== undefined && incomingAddr.area !== '' ? { area: String(incomingAddr.area).trim() } : {}),
      ...(incomingAddr.city !== undefined && incomingAddr.city !== '' ? { city: String(incomingAddr.city).trim() } : {}),
      ...(incomingAddr.state !== undefined && incomingAddr.state !== '' ? { state: String(incomingAddr.state).trim() } : {}),
      ...(incomingAddr.pincode !== undefined && incomingAddr.pincode !== '' ? { pincode: String(incomingAddr.pincode).trim() } : {}),
      ...(incomingAddr.country !== undefined && incomingAddr.country !== '' ? { country: String(incomingAddr.country).trim() } : {})
    };

    if (mergedAddress.pincode) {
      const pinCheck = validatePincode(mergedAddress.pincode);
      if (!pinCheck.isValid) {
        throw new BadRequestException(pinCheck.error || 'Enter a valid 6-digit Indian pincode.');
      }
    }

    target.businessInfo = {
      ...target.businessInfo,
      ...(incomingInfo.businessName?.trim() ? { businessName: incomingInfo.businessName.trim() } : {}),
      storeName: target.storeName,
      contactPerson: target.name,
      email: target.email,
      phone: target.phone,
      ...(incomingInfo.businessType ? { businessType: incomingInfo.businessType } : {}),
      ...(incomingInfo.businessRegistrationType !== undefined ? { businessRegistrationType: incomingInfo.businessRegistrationType } : {}),
      ...(incomingInfo.yearOfEstablishment !== undefined ? { yearOfEstablishment: incomingInfo.yearOfEstablishment } : {}),
      ...(incomingInfo.website !== undefined ? { website: incomingInfo.website } : {}),
      ...(incomingInfo.description !== undefined ? { description: incomingInfo.description } : {}),
      address: mergedAddress
    };

    target.registrationData = {
      ...(target.registrationData || {}),
      ownerName: target.name,
      email: target.email,
      phone: target.phone,
      storeName: target.storeName,
      legalBusinessName: target.businessInfo.businessName,
      businessType: (target.businessInfo.businessType as any) || target.registrationData?.businessType,
      businessRegistrationType:
        target.businessInfo.businessRegistrationType || target.registrationData?.businessRegistrationType,
      yearOfEstablishment:
        target.businessInfo.yearOfEstablishment ?? target.registrationData?.yearOfEstablishment,
      website: target.businessInfo.website ?? target.registrationData?.website,
      description: target.businessInfo.description ?? target.registrationData?.description,
      logoUrl: target.logoUrl,
      logoMetadata: target.logoMetadata,
      country: mergedAddress.country || 'India',
      state: mergedAddress.state || target.registrationData?.state || '',
      city: mergedAddress.city || target.registrationData?.city || '',
      pincode: mergedAddress.pincode || target.registrationData?.pincode || '',
      completeAddress:
        mergedAddress.building || mergedAddress.street || target.registrationData?.completeAddress || ''
    };

    target.updatedAt = new Date().toISOString();
    if (!target.auditLogs) target.auditLogs = [];
    target.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: 'PROFILE_UPDATED',
      performedBy: target.email,
      performedAt: target.updatedAt,
      details: 'Business profile details updated by authenticated vendor.',
    });
    await syncVendorWarehousesForVendor(target, {
      incomingWarehouses:
        (target.warehouses && target.warehouses.length > 0)
          ? target.warehouses
          : vendorWarehouses.filter((w: any) => w.vendorId === target.id),
      createDefaultIfEmpty: target.status !== 'DRAFT',
      persist: true,
    });
    await vendorPersistenceService.saveVendorRecord(target);

    const serialized = serializeVendorProfile(target);
    return {
      success: true,
      message: 'Vendor business profile updated.',
      data: serialized,
      vendor: serialized
    };
  }

  @Put('profile/bank')
  async updateVendorBankDetails(@Body() body: any, @Headers('authorization') authHeader?: string) {
    const target = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(target);

    const holder = String(body?.accountHolderName || '').trim();
    const bankName = String(body?.bankName || '').trim();
    const rawAccInput = String(body?.accountNumber || '').trim();
    const isMaskedInput = /X|•|\*/i.test(rawAccInput);
    const existingPlainAcc = vendorSecurityService.decryptSensitive(
      target.businessInfo?.bankDetails?.accountNumber || ''
    );
    const accNo = isMaskedInput ? existingPlainAcc : rawAccInput.replace(/\D/g, '');
    const ifsc = String(body?.ifsc || '').trim().toUpperCase();
    const accType: 'CURRENT' | 'SAVINGS' = body?.accountType === 'SAVINGS' ? 'SAVINGS' : 'CURRENT';

    if (holder) {
      const nameCheck = validateName(holder, 'Account Beneficiary Name');
      if (!nameCheck.isValid) throw new BadRequestException(nameCheck.error);
    }
    if (bankName) {
      const bankCheck = validateBankName(bankName);
      if (!bankCheck.isValid) throw new BadRequestException(bankCheck.error);
    }
    if (accNo && !isMaskedInput) {
      const accCheck = validateBankAccount(accNo);
      if (!accCheck.isValid) throw new BadRequestException(accCheck.error);
    }
    if (ifsc) {
      const ifscCheck = validateIFSC(ifsc);
      if (!ifscCheck.isValid) throw new BadRequestException(ifscCheck.error);
    }

    const accountChanged =
      (Boolean(accNo) && !isMaskedInput && accNo !== existingPlainAcc) ||
      (Boolean(ifsc) && ifsc !== String(target.businessInfo?.bankDetails?.ifsc || '').toUpperCase());

    const encAcc = accNo ? vendorSecurityService.encryptSensitive(accNo) : target.businessInfo?.bankDetails?.accountNumber || '';
    const maskedAcc = accNo ? maskBankAccount(accNo) : target.businessInfo?.bankDetails?.accountNumberMasked || '';

    const updatedBank = {
      ...target.businessInfo?.bankDetails,
      ...(holder ? { accountHolderName: holder } : {}),
      ...(bankName ? { bankName } : {}),
      ...(encAcc ? { accountNumber: encAcc, accountNumberMasked: maskedAcc } : {}),
      ...(ifsc ? { ifsc } : {}),
      accountType: accType,
      branch: bankName ? `${bankName} Branch` : target.businessInfo?.bankDetails?.branch || 'Main Branch',
      isVerified: accountChanged ? false : Boolean(target.businessInfo?.bankDetails?.isVerified),
      verificationStatus: accountChanged
        ? ('PENDING' as const)
        : target.businessInfo?.bankDetails?.verificationStatus ||
        (target.businessInfo?.bankDetails?.isVerified ? ('VERIFIED' as const) : ('PENDING' as const)),
      ...(accountChanged ? { rejectionReason: undefined } : {}),
    };

    target.businessInfo = {
      ...target.businessInfo,
      bankDetails: updatedBank
    };

    if (target.registrationData) {
      target.registrationData = {
        ...target.registrationData,
        bankDetails: {
          ...(target.registrationData.bankDetails || ({} as any)),
          accountHolderName: updatedBank.accountHolderName,
          bankName: updatedBank.bankName,
          accountNumber: updatedBank.accountNumber,
          ifsc: updatedBank.ifsc,
          accountType: accType as any,
          isVerified: updatedBank.isVerified,
          verificationStatus: updatedBank.verificationStatus,
        }
      };
    }

    target.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(target);

    const serialized = serializeVendorProfile(target);
    return {
      success: true,
      message: 'Bank account details updated.',
      data: serialized.businessInfo.bankDetails,
      vendor: serialized
    };
  }

  @Get('settings')
  async getVendorSettings(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const anyBiz = vendor.businessInfo as any;
    const notifPrefs = anyBiz?.notificationPreferences || {
      newOrdersSms: true,
      newOrdersWhatsapp: true,
      lowStockEmail: true,
      payoutSummaryEmail: true,
    };
    return {
      success: true,
      data: {
        twoFactorEnabled: Boolean(anyBiz?.twoFactorEnabled),
        notificationPreferences: notifPrefs,
        deliverySettings: {
          warehouseAddress: vendor.businessInfo?.warehouseAddress || '',
          pickupPincode: vendor.businessInfo?.pickupPincode || '',
          assignedDarkStoreId: vendor.businessInfo?.assignedDarkStoreId || '',
          dispatchCutoff: vendor.businessInfo?.dispatchCutoff || '18:00',
          preparationTimeMins: vendor.businessInfo?.preparationTimeMins ?? 25,
        },
      },
    };
  }

  @Put('settings/security')
  async updateSecuritySettings(
    @Body() body: { currentPassword?: string; newPassword?: string; confirmPassword?: string; enable2FA?: boolean },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(vendor);
    if (body.newPassword) {
      if (!vendor.passwordHash) {
        throw new BadRequestException('No password is set on this account. Use Forgot Password to configure one.');
      }
      if (!body.currentPassword || !vendorSecurityService.verifyPassword(body.currentPassword, vendor.passwordHash)) {
        throw new BadRequestException('Current password is incorrect.');
      }
      if (body.confirmPassword !== undefined && body.newPassword !== body.confirmPassword) {
        throw new BadRequestException('New password and confirmation password do not match.');
      }
      if (body.currentPassword === body.newPassword) {
        throw new BadRequestException('New password must be different from your current password.');
      }
      const pwCheck = validatePassword(body.newPassword);
      if (!pwCheck.isValid) throw new BadRequestException(pwCheck.error);
      vendor.passwordHash = vendorSecurityService.hashPassword(body.newPassword);
    }
    if (typeof body.enable2FA === 'boolean') {
      (vendor.businessInfo as any).twoFactorEnabled = body.enable2FA;
    }
    vendor.updatedAt = new Date().toISOString();
    if (!vendor.auditLogs) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}`,
      action: body.newPassword ? 'PASSWORD_CHANGED' : 'SECURITY_SETTINGS_UPDATED',
      performedBy: vendor.email,
      performedAt: vendor.updatedAt,
      details: body.newPassword
        ? 'Account password updated from Security Settings.'
        : `Two-factor authentication set to ${Boolean((vendor.businessInfo as any)?.twoFactorEnabled)}.`,
    });
    await vendorPersistenceService.saveVendorRecord(vendor);
    return {
      success: true,
      message: body.newPassword ? 'Password changed successfully.' : 'Two-factor authentication preference saved.',
      twoFactorEnabled: Boolean((vendor.businessInfo as any)?.twoFactorEnabled)
    };
  }

  @Put('settings/notifications')
  async updateNotificationSettings(@Body() body: any, @Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(vendor);
    const updated = {
      ...((vendor.businessInfo as any)?.notificationPreferences || {}),
      ...(body || {}),
    };
    (vendor.businessInfo as any).notificationPreferences = updated;
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);
    return {
      success: true,
      message: 'Notification preferences updated.',
      data: updated
    };
  }

  @Get('delivery/settings')
  async getDeliverySettings(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const tenantStores = companyAdminDataService.getTenantWarehouses(tenantId);
    const darkStoreId = vendor.businessInfo?.assignedDarkStoreId || tenantStores[0]?.id || 'WH-BLR-04';
    const matchedStore = tenantStores.find((w: any) => w.id === darkStoreId) || BENGALURU_WAREHOUSES[darkStoreId];
    return {
      success: true,
      warehouseAddress: vendor.businessInfo?.warehouseAddress || '',
      pickupPincode: vendor.businessInfo?.pickupPincode || '',
      assignedDarkStoreId: darkStoreId,
      assignedWarehouseName: matchedStore?.name || 'Bengaluru Dark Store',
      dispatchCutoff: vendor.businessInfo?.dispatchCutoff || '18:00',
      preparationTimeMins: vendor.businessInfo?.preparationTimeMins ?? 25,
      tenantDarkStores: tenantStores,
    };
  }

  @Put('delivery/settings')
  async updateDeliverySettings(@Body() body: any, @Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertProfileEditableVendor(vendor);
    if (body?.pickupPincode !== undefined && String(body.pickupPincode).trim() !== '') {
      const pinCheck = validatePincode(String(body.pickupPincode).trim());
      if (!pinCheck.isValid) {
        throw new BadRequestException(pinCheck.error || 'Enter a valid 6-digit Indian pincode.');
      }
    }
    if (body?.dispatchCutoff !== undefined && String(body.dispatchCutoff).trim() !== '') {
      if (!/^\d{2}:\d{2}$/.test(String(body.dispatchCutoff).trim())) {
        throw new BadRequestException('Dispatch cutoff must use HH:mm format (e.g. 18:00).');
      }
    }
    if (body?.preparationTimeMins !== undefined) {
      const mins = Number(body.preparationTimeMins);
      if (!Number.isFinite(mins) || mins < 5 || mins > 1440) {
        throw new BadRequestException('Preparation time must be between 5 and 1440 minutes.');
      }
    }
    vendor.businessInfo = {
      ...vendor.businessInfo,
      ...(body?.warehouseAddress !== undefined ? { warehouseAddress: String(body.warehouseAddress).trim() } : {}),
      ...(body?.pickupPincode !== undefined ? { pickupPincode: String(body.pickupPincode).trim() } : {}),
      ...(body?.assignedDarkStoreId !== undefined ? { assignedDarkStoreId: String(body.assignedDarkStoreId).trim() } : {}),
      ...(body?.dispatchCutoff !== undefined ? { dispatchCutoff: String(body.dispatchCutoff).trim() } : {}),
      ...(body?.preparationTimeMins !== undefined ? { preparationTimeMins: Number(body.preparationTimeMins) } : {}),
    };
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);
    return {
      success: true,
      message: 'Delivery settings saved successfully',
      data: vendor.businessInfo
    };
  }

  @Put('onboarding')
  async updateOnboardingDraft(@Body() body: any, @Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    vendor.registrationData = {
      ...(vendor.registrationData || ({} as any)),
      ...(body || {}),
    };
    if (body?.legalBusinessName || body?.storeName) {
      vendor.storeName = body.storeName || vendor.storeName;
      vendor.businessInfo = {
        ...vendor.businessInfo,
        businessName: body.legalBusinessName || vendor.businessInfo?.businessName,
        storeName: body.storeName || vendor.businessInfo?.storeName,
      };
    }
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);
    return {
      success: true,
      message: 'Onboarding details saved.',
      data: serializeVendorProfile(vendor),
    };
  }

  @Get('customers')
  async getVendorCustomers(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const myOrders = vendorOrders.filter((o) => o.vendorId === vendor.id);
    const buyerMap = new Map<string, any>();

    for (const o of myOrders) {
      const key = String(o.customerPhone || o.customerName || 'buyer').toLowerCase();
      const existing = buyerMap.get(key) || {
        id: `cust-${key.replace(/[^a-z0-9]/g, '')}`,
        name: o.customerName,
        phone: o.customerPhone,
        address: o.deliveryAddress,
        totalOrders: 0,
        totalSpend: 0,
        lastOrderAt: o.createdAt,
        lastOrderNumber: o.orderNumber,
      };
      const orderStatus = String(o.status || '').toUpperCase();
      existing.totalOrders += 1;
      if (orderStatus === 'DELIVERED') {
        existing.totalSpend += Number(o.subtotal || 0);
      }
      if (String(o.createdAt || '') > String(existing.lastOrderAt || '')) {
        existing.lastOrderAt = o.createdAt;
        existing.lastOrderNumber = o.orderNumber;
      }
      buyerMap.set(key, existing);
    }

    for (const c of companyAdminDataService.customers.values()) {
      if ((c.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const key = String(c.phone || c.name || '').toLowerCase();
      if (buyerMap.has(key)) {
        const entry = buyerMap.get(key);
        entry.email = c.email;
        entry.gstin = c.gstin;
        entry.customerType = c.customerType;
      }
    }

    const list = Array.from(buyerMap.values()).sort((a, b) => b.totalSpend - a.totalSpend);
    return {
      success: true,
      count: list.length,
      data: list,
    };
  }

  @Get('dispatches')
  async getVendorDispatches(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const myOrders = vendorOrders.filter((o) => o.vendorId === vendor.id);
    const partners = Array.from(companyAdminDataService.deliveryPartners.values()).filter(
      (p) => (p.tenantId || DEFAULT_TENANT_ID) === tenantId
    );
    const darkStores = companyAdminDataService.getTenantWarehouses(tenantId);

    const dispatches = myOrders.map((o: any) => {
      const assignment = companyAdminDataService.dispatchAssignments.get(o.id);
      return {
        id: `disp-${o.id}`,
        orderId: o.id,
        orderNumber: o.orderNumber,
        customerName: o.customerName,
        customerPhone: o.customerPhone,
        deliveryAddress: o.deliveryAddress,
        deliverySpeed: o.deliverySpeed,
        status: assignment?.status || o.status,
        totalAmount: o.subtotal ?? 0,
        driverName: assignment?.driverName || o.deliveryPartnerName || '',
        driverPhone: assignment?.driverPhone || o.deliveryPartnerPhone || '',
        vehicleNumber: assignment?.vehicleNumber || o.vehicleNumber || '',
        partnerId: assignment?.partnerId || o.deliveryPartnerId || '',
        partnerName: assignment?.partnerName || '',
        eta: assignment?.eta || 'Within 60 mins',
        assignedAt: assignment?.assignedAt || null,
        createdAt: o.createdAt,
      };
    });

    return {
      success: true,
      count: dispatches.length,
      data: dispatches,
      deliveryPartners: partners,
      darkStores,
    };
  }

  @Post('orders/:id/assign-delivery')
  async assignDeliveryPartner(
    @Param('id') id: string,
    @Body() body: { partnerId?: string; driverName?: string; driverPhone?: string; vehicleNumber?: string; vehicleType?: string; eta?: string; reassignReason?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const order = vendorOrders.find((o) => (o.id === id || o.orderNumber === id) && o.vendorId === vendor.id) as any;
    if (!order) throw new NotFoundException('Order not found for your vendor account');

    const fallbackPartnerId = body.partnerId || Array.from(companyAdminDataService.deliveryPartners.values())[0]?.id || '';
    if (!fallbackPartnerId) {
      throw new BadRequestException('Delivery partner ID is required.');
    }

    const resData = await fulfilmentLifecycleService.assignDispatchVehicle(tenantId, {
      orderIdOrNumber: order.orderNumber,
      vendorOrderId: order.id,
      partnerId: fallbackPartnerId,
      driverName: body.driverName,
      driverPhone: body.driverPhone,
      vehicleNumber: body.vehicleNumber || 'KA-01-BLD-6060',
      vehicleType: body.vehicleType,
      reassignReason: body.reassignReason,
      actorName: vendor.storeName || vendor.name,
    });

    return {
      success: true,
      message: `Assigned ${resData.assignment.driverName} (${resData.assignment.vehicleType}) for order #${order.orderNumber}`,
      data: resData.assignment,
    };
  }

  // ==========================================
  // 19. NOTIFICATIONS (UNIFIED + REALTIME)
  // ==========================================
  private buildVendorNotificationFeed(tenantId: string, vendorId: string) {
    const unified = platformNotificationService.listForRecipient(tenantId, 'VENDOR', vendorId);
    const legacy = vendorNotifications.filter(
      (n) =>
        n.vendorId === vendorId &&
        !(n as any).isCleared &&
        !(n as any).archivedAt &&
        platformNotificationService.checkAccess(n.id, tenantId, 'VENDOR', vendorId) !==
          'OWNED_CLEARED'
    );
    const seen = new Set(unified.items.map((n) => n.id));
    const combined = [
      ...unified.items,
      ...legacy.filter((n) => !seen.has(n.id)),
    ]
      .filter((n: any) => !n.isCleared && !n.archivedAt)
      .sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')));

    const isItemRead = (n: any) => Boolean(n?.isRead ?? n?.read);
    const unreadCount = combined.filter((n) => !isItemRead(n)).length;
    const readCount = combined.length - unreadCount;
    return { combined, unreadCount, readCount, totalCount: combined.length, isItemRead };
  }

  private matchesVendorNotificationCategory(n: any, rawFilter?: string): boolean {
    const filter = String(rawFilter || 'ALL').trim().toUpperCase();
    if (!filter || filter === 'ALL') return true;
    const itemType = String(n?.type || '').trim().toUpperCase();
    if (filter === 'ORDER' || filter === 'ORDERS') {
      return itemType === 'ORDER' || itemType === 'ORDERS' || itemType === 'RETURN';
    }
    if (filter === 'STOCK' || filter === 'STOCK_ALERTS' || filter === 'INVENTORY') {
      return itemType === 'STOCK' || itemType === 'INVENTORY' || itemType === 'LOW_STOCK';
    }
    if (
      filter === 'SETTLEMENT' ||
      filter === 'SETTLEMENTS' ||
      filter === 'FINANCE' ||
      filter === 'PAYMENT'
    ) {
      return (
        itemType === 'SETTLEMENT' ||
        itemType === 'SETTLEMENTS' ||
        itemType === 'PAYMENT' ||
        itemType === 'PAYOUT' ||
        itemType === 'FINANCE'
      );
    }
    return itemType === filter;
  }

  @Get('notifications')
  async getNotifications(
    @Headers('authorization') authHeader?: string,
    @Query('type') type?: string,
    @Query('category') category?: string,
    @Query('readStatus') readStatus?: string,
    @Query('unreadOnly') unreadOnly?: string,
    @Query('search') search?: string,
    @Query('sortDir') sortDir?: string,
    @Query('page') pageStr?: string,
    @Query('limit') limitStr?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const { combined, unreadCount, readCount, totalCount, isItemRead } =
      this.buildVendorNotificationFeed(tenantId, vendor.id);

    const effectiveType = type || category || 'ALL';
    const effectiveRead =
      readStatus || (unreadOnly === 'true' || unreadOnly === '1' ? 'UNREAD' : 'ALL');
    const upperRead = String(effectiveRead).trim().toUpperCase();
    const cleanSearch = String(search || '').trim().toLowerCase();

    let filtered = combined.filter((n: any) =>
      this.matchesVendorNotificationCategory(n, effectiveType)
    );

    if (upperRead === 'UNREAD') {
      filtered = filtered.filter((n) => !isItemRead(n));
    } else if (upperRead === 'READ') {
      filtered = filtered.filter((n) => isItemRead(n));
    }

    if (cleanSearch) {
      filtered = filtered.filter((n: any) => {
        const metaStr = n?.metadata ? JSON.stringify(n.metadata) : '';
        return (
          String(n?.title || '').toLowerCase().includes(cleanSearch) ||
          String(n?.message || '').toLowerCase().includes(cleanSearch) ||
          String(n?.type || '').toLowerCase().includes(cleanSearch) ||
          metaStr.toLowerCase().includes(cleanSearch)
        );
      });
    }

    const dir = String(sortDir || 'desc').trim().toLowerCase() === 'asc' ? 1 : -1;
    filtered.sort((a: any, b: any) => {
      const aTs = String(a?.createdAt || '');
      const bTs = String(b?.createdAt || '');
      return aTs.localeCompare(bTs) * dir;
    });

    const filteredTotal = filtered.length;
    const rawPage = Number(pageStr);
    const rawLimit = Number(limitStr);
    const hasPagination =
      Number.isFinite(rawPage) && rawPage >= 1 && Number.isFinite(rawLimit) && rawLimit >= 1;
    const page = hasPagination ? Math.floor(rawPage) : 1;
    const limit = hasPagination ? Math.min(100, Math.floor(rawLimit)) : Math.max(1, filteredTotal);
    const data = hasPagination ? filtered.slice((page - 1) * limit, page * limit) : filtered;

    return {
      success: true,
      unreadCount,
      readCount,
      totalCount,
      filteredTotal,
      meta: {
        total: filteredTotal,
        page,
        limit: hasPagination ? limit : filteredTotal,
        totalPages: hasPagination ? Math.max(1, Math.ceil(filteredTotal / limit)) : 1,
      },
      data,
    };
  }

  @Patch('notifications/:id/read')
  @Put('notifications/:id/read')
  async markNotificationRead(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    await platformNotificationService.markRead(id, tenantId, 'VENDOR', vendor.id);
    const notif = vendorNotifications.find((n) => n.id === id && n.vendorId === vendor.id);
    if (notif) {
      notif.read = true;
      (notif as any).isRead = true;
    }
    const { unreadCount, readCount, totalCount } = this.buildVendorNotificationFeed(
      tenantId,
      vendor.id
    );
    return { success: true, unreadCount, readCount, totalCount };
  }

  @Patch('notifications/read-all')
  @Put('notifications/read-all')
  async markAllNotificationsRead(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const updatedCount = await platformNotificationService.markAllRead(
      tenantId,
      'VENDOR',
      vendor.id
    );
    let legacyUpdated = 0;
    vendorNotifications.forEach((n) => {
      if (n.vendorId === vendor.id && !n.read) {
        n.read = true;
        (n as any).isRead = true;
        legacyUpdated += 1;
      }
    });
    const { unreadCount, readCount, totalCount } = this.buildVendorNotificationFeed(
      tenantId,
      vendor.id
    );
    return {
      success: true,
      updatedCount: Number(updatedCount || 0) + legacyUpdated,
      unreadCount,
      readCount,
      totalCount,
    };
  }

  @Delete('notifications/clear-read')
  async clearReadNotifications(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const nowIso = new Date().toISOString();

    const unifiedCleared = await platformNotificationService.clearRead(
      tenantId,
      'VENDOR',
      vendor.id
    );

    let legacyCleared = 0;
    for (const n of vendorNotifications) {
      const anyN = n as any;
      const isRead = Boolean(anyN.isRead ?? n.read);
      if (n.vendorId === vendor.id && isRead && !anyN.isCleared && !anyN.archivedAt) {
        const accessBefore = platformNotificationService.checkAccess(
          n.id,
          tenantId,
          'VENDOR',
          vendor.id
        );
        anyN.isCleared = true;
        anyN.archivedAt = nowIso;
        anyN.clearedAt = nowIso;
        if (accessBefore === 'NOT_FOUND') {
          await platformNotificationService.ensureShadowRecord(
            {
              ...anyN,
              read: true,
              isRead: true,
              isCleared: true,
              archivedAt: nowIso,
            },
            tenantId
          );
          legacyCleared += 1;
        } else if (accessBefore === 'OWNED_ACTIVE') {
          const clearedShadow = await platformNotificationService.clearOne(
            n.id,
            tenantId,
            'VENDOR',
            vendor.id
          );
          if (clearedShadow) legacyCleared += 1;
        }
      }
    }

    const { unreadCount, readCount, totalCount } = this.buildVendorNotificationFeed(
      tenantId,
      vendor.id
    );
    return {
      success: true,
      clearedCount: Number(unifiedCleared || 0) + legacyCleared,
      unreadCount,
      readCount,
      totalCount,
    };
  }

  @Delete('notifications/clear-all')
  async clearAllNotifications(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const nowIso = new Date().toISOString();

    const unifiedCleared = await platformNotificationService.clearAll(
      tenantId,
      'VENDOR',
      vendor.id
    );

    let legacyCleared = 0;
    for (const n of vendorNotifications) {
      const anyN = n as any;
      if (n.vendorId === vendor.id && !anyN.isCleared && !anyN.archivedAt) {
        const accessBefore = platformNotificationService.checkAccess(
          n.id,
          tenantId,
          'VENDOR',
          vendor.id
        );
        anyN.isCleared = true;
        anyN.archivedAt = nowIso;
        anyN.clearedAt = nowIso;
        if (accessBefore === 'NOT_FOUND') {
          await platformNotificationService.ensureShadowRecord(
            {
              ...anyN,
              isCleared: true,
              archivedAt: nowIso,
            },
            tenantId
          );
          legacyCleared += 1;
        }
      }
    }

    const { unreadCount, readCount, totalCount } = this.buildVendorNotificationFeed(
      tenantId,
      vendor.id
    );
    return {
      success: true,
      clearedCount: Number(unifiedCleared || 0) + legacyCleared,
      unreadCount,
      readCount,
      totalCount,
    };
  }

  @Delete('notifications/:id')
  async clearNotification(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cleanId = String(id || '').trim();
    if (!cleanId) {
      throw new BadRequestException('Notification ID is required.');
    }
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;

    const access = platformNotificationService.checkAccess(
      cleanId,
      tenantId,
      'VENDOR',
      vendor.id
    );
    const legacyMatch = vendorNotifications.find((n) => n.id === cleanId);

    if (access === 'FORBIDDEN' || (legacyMatch && legacyMatch.vendorId !== vendor.id)) {
      throw new ForbiddenException('You do not have permission to clear this notification.');
    }

    const nowIso = new Date().toISOString();
    let clearedRecord = await platformNotificationService.clearOne(
      cleanId,
      tenantId,
      'VENDOR',
      vendor.id
    );

    if (legacyMatch && legacyMatch.vendorId === vendor.id) {
      const anyLegacy = legacyMatch as any;
      const wasLegacyCleared = Boolean(anyLegacy.isCleared || anyLegacy.archivedAt);
      anyLegacy.isCleared = true;
      anyLegacy.archivedAt = nowIso;
      anyLegacy.clearedAt = nowIso;
      if (!clearedRecord && !wasLegacyCleared && access === 'NOT_FOUND') {
        clearedRecord = await platformNotificationService.ensureShadowRecord(
          {
            ...anyLegacy,
            isCleared: true,
            archivedAt: nowIso,
          },
          tenantId
        );
      }
    }

    if (!clearedRecord) {
      throw new NotFoundException('Notification not found or has already been cleared.');
    }

    const { unreadCount, readCount, totalCount } = this.buildVendorNotificationFeed(
      tenantId,
      vendor.id
    );
    return {
      success: true,
      id: cleanId,
      data: clearedRecord,
      unreadCount,
      readCount,
      totalCount,
    };
  }

  // ==================== HERO BANNER PROPOSALS (VENDOR PORTAL) ====================

  @Post('content/banners/upload-image')
  @UseInterceptors(
    FileInterceptor('image', {
      limits: { fileSize: 2 * 1024 * 1024 },
    })
  )
  async uploadVendorHeroBannerImage(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Query('variant') queryVariant?: string,
    @Body('variant') bodyVariant?: string,
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    if (!file) {
      throw new BadRequestException('Please attach a banner image file (JPG, JPEG, PNG, or WEBP).');
    }
    const rawVariant = String(queryVariant || bodyVariant || 'DESKTOP').trim().toUpperCase();
    const variant = rawVariant === 'MOBILE' ? 'MOBILE' : 'DESKTOP';
    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;
    const meta = await storageService.uploadHeroBannerImage(
      file.buffer,
      file.originalname,
      file.mimetype,
      variant,
      baseUrl
    );
    return { success: true, data: meta };
  }

  @Get('content/banners')
  async listVendorHeroBanners(@Headers('authorization') authHeader?: string) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const list = Array.from(companyAdminDataService.contentItems.values())
      .filter(
        (c) =>
          c.tenantId === tenantId &&
          c.contentType === 'BANNER' &&
          c.vendorId === vendor.id
      )
      .map((c) => companyAdminDataService.normalizeContentRecord(c))
      .sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());
    return { success: true, data: list };
  }

  @Post('content/banners')
  async createVendorHeroBanner(
    @Headers('authorization') authHeader?: string,
    @Body()
    body?: {
      title?: string;
      subtitle?: string;
      badge?: string;
      ctaLabel?: string;
      ctaUrl?: string;
      desktopImageUrl?: string;
      mobileImageUrl?: string;
      imageUrl?: string;
      startDate?: string;
      endDate?: string;
      submitForReview?: boolean;
    },
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;

    const title = String(body?.title || '').trim();
    if (!title || title.length < 4 || title.length > 120) {
      throw new BadRequestException('Banner title must be between 4 and 120 characters.');
    }

    const ctaCheck = isApprovedVendorBannerCtaUrl(body?.ctaUrl);
    if (!ctaCheck.isValid) {
      throw new BadRequestException(ctaCheck.error || 'Invalid CTA destination URL.');
    }

    const desktopImageUrl = String(body?.desktopImageUrl || body?.imageUrl || '').trim();
    const mobileImageUrl = String(body?.mobileImageUrl || desktopImageUrl || '').trim();
    const submitForReview = body?.submitForReview !== false;

    if (submitForReview && !desktopImageUrl) {
      throw new BadRequestException('Desktop Hero Banner image is required before submitting for Admin review.');
    }
    if (submitForReview && !mobileImageUrl) {
      throw new BadRequestException('Mobile Hero Banner image is required before submitting for Admin review.');
    }

    const nowIso = new Date().toISOString();
    const vendorDisplayName = vendor.storeName || vendor.businessInfo?.businessName || vendor.email;
    const cleanCtaLabel = String(body?.ctaLabel || 'Explore Now').trim();
    const approvalStatus = submitForReview ? 'PENDING' : 'DRAFT';
    const nextPosition =
      Array.from(companyAdminDataService.contentItems.values()).filter(
        (c) => c.tenantId === tenantId && c.contentType === 'BANNER'
      ).length + 1;

    const draftPayload = {
      headline: title,
      subheadline: String(body?.subtitle || '').trim(),
      badge: String(body?.badge || '').trim(),
      ctaLabel: cleanCtaLabel,
      ctaUrl: ctaCheck.normalized,
      imageUrl: desktopImageUrl,
      desktopImageUrl,
      mobileImageUrl,
    };

    const record: CompanyContentRecord = {
      id: `cnt-vbn-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      tenantId,
      contentType: 'BANNER',
      title,
      subtitle: String(body?.subtitle || '').trim(),
      badge: String(body?.badge || '').trim(),
      ctaLabel: cleanCtaLabel,
      ctaUrl: ctaCheck.normalized,
      imageUrl: desktopImageUrl,
      desktopImageUrl: desktopImageUrl || undefined,
      mobileImageUrl: mobileImageUrl || undefined,
      position: nextPosition,
      // Strict server enforcement: vendor proposals are ALWAYS unpublished until Admin approves
      status: 'DRAFT',
      isActive: true,
      approvalStatus,
      vendorId: vendor.id,
      vendorName: vendorDisplayName,
      submittedByRole: 'VENDOR',
      submittedById: vendor.id,
      submittedAt: submitForReview ? nowIso : undefined,
      auditHistory: [
        {
          id: `aud-${Date.now()}`,
          action: submitForReview ? 'VENDOR_SUBMITTED_FOR_REVIEW' : 'VENDOR_DRAFT_SAVED',
          actorId: vendor.id,
          actorName: vendorDisplayName,
          actorRole: 'VENDOR',
          toApprovalStatus: approvalStatus,
          toStatus: 'DRAFT',
          notes: submitForReview
            ? 'Submitted hero banner proposal for Company Admin approval'
            : 'Saved vendor banner draft',
          timestamp: nowIso,
        },
      ],
      startDate: body?.startDate ? String(body.startDate).trim() : undefined,
      endDate: body?.endDate ? String(body.endDate).trim() : undefined,
      draftPayload,
      updatedBy: vendor.email,
      updatedAt: nowIso,
    };

    companyAdminDataService.contentItems.set(record.id, record);
    void companyAdminPersistenceService.upsert(CompanyContentModel, record);

    if (submitForReview) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'admin',
        type: 'SYSTEM',
        title: `New Vendor Hero Banner Proposal: ${record.title}`,
        message: `${vendorDisplayName} submitted a Hero Banner proposal for Admin review.`,
        severity: 'INFO',
        actionUrl: '/content',
        metadata: { bannerId: record.id, vendorId: vendor.id, vendorName: vendorDisplayName },
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'banner.submitted', { banner: record }, tenantId);
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: vendor.id,
      actorName: vendorDisplayName,
      actorRole: 'VENDOR',
      action: submitForReview ? 'VENDOR_BANNER_SUBMITTED' : 'VENDOR_BANNER_DRAFT_CREATED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: record.id,
      details: `${vendorDisplayName} ${submitForReview ? 'submitted' : 'saved draft'} hero banner "${record.title}".`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: companyAdminDataService.normalizeContentRecord(record) };
  }

  @Patch('content/banners/:id')
  async updateVendorHeroBanner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Body()
    body?: {
      title?: string;
      subtitle?: string;
      badge?: string;
      ctaLabel?: string;
      ctaUrl?: string;
      desktopImageUrl?: string;
      mobileImageUrl?: string;
      imageUrl?: string;
      startDate?: string;
      endDate?: string;
      submitForReview?: boolean;
    },
    @Req() req?: Request
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId || item.contentType !== 'BANNER') {
      throw new NotFoundException('Hero banner not found.');
    }
    if (item.vendorId !== vendor.id) {
      throw new ForbiddenException('You are not authorized to modify another vendor’s hero banner.');
    }

    if (body?.title !== undefined) {
      const cleanTitle = String(body.title).trim();
      if (!cleanTitle || cleanTitle.length < 4 || cleanTitle.length > 120) {
        throw new BadRequestException('Banner title must be between 4 and 120 characters.');
      }
      item.title = cleanTitle;
    }
    if (body?.subtitle !== undefined) item.subtitle = String(body.subtitle).trim();
    if (body?.badge !== undefined) item.badge = String(body.badge).trim();
    if (body?.ctaLabel !== undefined) item.ctaLabel = String(body.ctaLabel).trim();
    if (body?.ctaUrl !== undefined) {
      const ctaCheck = isApprovedVendorBannerCtaUrl(body.ctaUrl);
      if (!ctaCheck.isValid) {
        throw new BadRequestException(ctaCheck.error || 'Invalid CTA destination URL.');
      }
      item.ctaUrl = ctaCheck.normalized;
    }
    if (body?.desktopImageUrl !== undefined) {
      item.desktopImageUrl = String(body.desktopImageUrl).trim() || undefined;
      item.imageUrl = item.desktopImageUrl || '';
    }
    if (body?.mobileImageUrl !== undefined) {
      item.mobileImageUrl = String(body.mobileImageUrl).trim() || undefined;
    }
    if (body?.imageUrl !== undefined && body?.desktopImageUrl === undefined) {
      item.imageUrl = String(body.imageUrl).trim();
      item.desktopImageUrl = item.imageUrl || undefined;
    }
    if (body?.startDate !== undefined) {
      item.startDate = body.startDate ? String(body.startDate).trim() : undefined;
    }
    if (body?.endDate !== undefined) {
      item.endDate = body.endDate ? String(body.endDate).trim() : undefined;
    }

    const wasLiveOrApproved = item.status === 'PUBLISHED' || item.approvalStatus === 'APPROVED';
    const prevApproval = item.approvalStatus;
    const prevStatus = item.status;
    const submitForReview = body?.submitForReview !== false;

    if (submitForReview && !item.desktopImageUrl) {
      throw new BadRequestException('Desktop Hero Banner image is required before submitting for review.');
    }
    if (submitForReview && !item.mobileImageUrl) {
      throw new BadRequestException('Mobile Hero Banner image is required before submitting for review.');
    }

    // Security invariant: Vendor edits NEVER self-approve; editing live/approved content resets to PENDING/DRAFT
    const nowIso = new Date().toISOString();
    item.status = 'DRAFT';
    item.publishedAt = undefined;
    item.publishedPayload = undefined;
    item.approvalStatus = submitForReview ? 'PENDING' : 'DRAFT';
    if (submitForReview) {
      item.submittedAt = nowIso;
    }
    item.rejectionReason = undefined;
    item.changeRequestNotes = undefined;
    item.draftPayload = {
      ...(item.draftPayload || {}),
      headline: item.title,
      subheadline: item.subtitle,
      badge: item.badge,
      ctaLabel: item.ctaLabel,
      ctaUrl: item.ctaUrl,
      imageUrl: item.desktopImageUrl || item.imageUrl || '',
      desktopImageUrl: item.desktopImageUrl || item.imageUrl || '',
      mobileImageUrl: item.mobileImageUrl || item.desktopImageUrl || item.imageUrl || '',
    };

    const vendorDisplayName = vendor.storeName || vendor.businessInfo?.businessName || vendor.email;
    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: wasLiveOrApproved
        ? 'REAPPROVAL_REQUIRED_ON_VENDOR_EDIT'
        : submitForReview
          ? 'VENDOR_RESUBMITTED_FOR_REVIEW'
          : 'VENDOR_UPDATED_DRAFT',
      actorId: vendor.id,
      actorName: vendorDisplayName,
      actorRole: 'VENDOR',
      fromApprovalStatus: prevApproval,
      toApprovalStatus: item.approvalStatus,
      fromStatus: prevStatus,
      toStatus: 'DRAFT',
      notes: wasLiveOrApproved
        ? 'Vendor edited previously approved/live banner; reset to PENDING for Admin re-approval.'
        : undefined,
      timestamp: nowIso,
    });
    item.updatedBy = vendor.email;
    item.updatedAt = nowIso;
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    if (prevStatus === 'PUBLISHED') {
      realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'DRAFT' }, tenantId);
    }
    if (item.approvalStatus === 'PENDING') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'admin',
        type: 'SYSTEM',
        title: `Vendor Hero Banner Resubmitted: ${item.title}`,
        message: `${vendorDisplayName} updated and resubmitted a Hero Banner proposal for Admin review.`,
        severity: 'INFO',
        actionUrl: '/content',
        metadata: { bannerId: item.id, vendorId: vendor.id },
      });
      realtimeBus.emitVendorAndAdmin(vendor.id, 'banner.submitted', { banner: item }, tenantId);
    }

    return { success: true, data: companyAdminDataService.normalizeContentRecord(item) };
  }

  @Post('content/banners/:id/submit')
  async submitVendorHeroBanner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId || item.contentType !== 'BANNER') {
      throw new NotFoundException('Hero banner not found.');
    }
    if (item.vendorId !== vendor.id) {
      throw new ForbiddenException('You are not authorized to submit another vendor’s hero banner.');
    }
    if (!item.desktopImageUrl || !item.mobileImageUrl) {
      throw new BadRequestException('Both Desktop and Mobile Hero Banner images are required before submission.');
    }

    const nowIso = new Date().toISOString();
    const prevApproval = item.approvalStatus;
    item.approvalStatus = 'PENDING';
    item.status = 'DRAFT';
    item.submittedAt = nowIso;
    item.updatedBy = vendor.email;
    item.updatedAt = nowIso;

    const vendorDisplayName = vendor.storeName || vendor.businessInfo?.businessName || vendor.email;
    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: 'VENDOR_SUBMITTED_FOR_REVIEW',
      actorId: vendor.id,
      actorName: vendorDisplayName,
      actorRole: 'VENDOR',
      fromApprovalStatus: prevApproval,
      toApprovalStatus: 'PENDING',
      timestamp: nowIso,
    });
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'admin',
      type: 'SYSTEM',
      title: `Vendor Hero Banner Review Requested: ${item.title}`,
      message: `${vendorDisplayName} submitted "${item.title}" for Admin approval.`,
      severity: 'INFO',
      actionUrl: '/content',
      metadata: { bannerId: item.id, vendorId: vendor.id },
    });
    realtimeBus.emitVendorAndAdmin(vendor.id, 'banner.submitted', { banner: item }, tenantId);

    return { success: true, data: companyAdminDataService.normalizeContentRecord(item) };
  }

  @Delete('content/banners/:id')
  async deleteVendorHeroBanner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const vendor = await resolveStrictAuthenticatedVendor(authHeader);
    assertOperationalVendor(vendor);
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId || item.contentType !== 'BANNER') {
      throw new NotFoundException('Hero banner not found.');
    }
    if (item.vendorId !== vendor.id) {
      throw new ForbiddenException('You are not authorized to delete another vendor’s hero banner.');
    }
    if (item.status === 'PUBLISHED') {
      throw new BadRequestException('Live published banners cannot be deleted directly by a vendor. Please contact Admin to unpublish.');
    }

    companyAdminDataService.contentItems.delete(id);
    await companyAdminPersistenceService.remove(CompanyContentModel, id);
    return { success: true, data: { id, deleted: true } };
  }
}
