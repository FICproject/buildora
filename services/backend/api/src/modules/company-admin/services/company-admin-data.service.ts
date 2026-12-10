import { Injectable, Logger, NotFoundException, OnModuleInit } from '@nestjs/common';
import * as crypto from 'crypto';
import { checkBengaluruServiceability } from '@buildora/constants';
import { normalizeProductPackaging } from '@buildora/utils';
import {
  isTradeLicenseRequired,
  maskAadhaar as sharedMaskAadhaar,
  maskBankAccount as sharedMaskBankAccount,
  maskPan as sharedMaskPan,
} from '@buildora/validation';
import { vendorSecurityService } from '../../vendors/services/vendor-security.service';
import { databaseService } from '../../../database/database.service';
import { dbStore } from '../../../database/store';
import {
  platformPersistenceService,
  CatalogBrandModel,
  CatalogAttributeModel,
  PlatformCouponModel,
  PlatformPromotionModel,
  KnowledgeArticleModel,
  FaqModel,
  ServiceableZoneModel,
  NotificationTemplateModel,
  DispatchAssignmentModel,
  VendorInvoiceModel,
  CompanySystemAlertModel,
  PlatformOrderModel,
} from '../../../database/platform-persistence.service';
import { isCustomerSeedDemo, sanitizeCustomerName } from '../../customer/customer-profile.util';
import { taxonomyService } from '../../catalogue/services/taxonomy.service';
import {
  DEFAULT_TENANT_ID,
  DEFAULT_VENDOR_ID,
  vendorRecords,
  vendorProducts,
  vendorOrders,
  vendorSettlements,
  vendorStockMovements,
  vendorWarehouses,
  vendorReturns,
  vendorPromotions,
  vendorReviews,
  vendorInvoices,
  vendorSupportTickets,
  vendorNotifications,
} from '../../vendors/controllers/vendor.controller';
import {
  CompanyAdminRole,
  COMPANY_ADMIN_PERMISSION_MATRIX,
  companyAdminSecurityService,
} from './company-admin-security.service';
import {
  companyAdminPersistenceService,
  CompanyTenantModel,
  CompanyAdminUserModel,
  CompanyQuotationModel,
  CompanyContentModel,
  CompanyAuditLogModel,
  CompanyDeliveryPartnerModel,
  CompanyCustomerModel,
} from './company-admin-persistence.service';

export interface CompanyTenantRecord {
  id: string;
  name: string;
  legalName: string;
  slug: string;
  city: string;
  state: string;
  gstin: string;
  pan: string;
  supportEmail: string;
  supportPhone: string;
  logoUrl: string;
  websiteUrl: string;
  status: 'ACTIVE' | 'SUSPENDED';
  bankDetails: {
    bankName: string;
    accountHolderName: string;
    accountNumber: string;
    ifscCode: string;
    branch: string;
  };
  paymentConfig: {
    razorpayEnabled: boolean;
    codEnabled: boolean;
    codMaxOrderValue: number;
    settlementCycleDays: number;
    platformCommissionPercent: number;
  };
  deliveryConfig: {
    defaultShippingCharge: number;
    freeShippingThreshold: number;
    expressDeliveryFee: number;
    estimatedDeliveryDays: number;
    baseUnloadingFee?: number;
    expressEtaText?: string;
    standardEtaText?: string;
    supportedSpeeds?: string[];
  };
  taxConfig: {
    defaultGstRate: number;
    gstStateCode: string;
    autoInvoicePrefix: string;
    tdsRate?: number;
    gstSlabs?: number[];
  };
  vendorApprovalConfig?: {
    requireGstDoc: boolean;
    requirePanDoc: boolean;
    requireBankProof: boolean;
    autoApproveVerifiedGst: boolean;
    defaultCommissionPercent: number;
  };
  notificationPrefs: {
    emailAlerts: boolean;
    smsAlerts: boolean;
    lowStockThreshold: number;
    dailyDigestTime: string;
  };
  securitySettings: {
    enforce2FA: boolean;
    sessionTimeoutMinutes: number;
    maxFailedLogins: number;
  };
  updatedAt: string;
}

export interface CompanyAdminUserRecord {
  id: string;
  tenantId: string;
  name: string;
  email: string;
  phone: string;
  role: CompanyAdminRole;
  permissions: string[];
  passwordHash: string;
  status: 'ACTIVE' | 'INVITED' | 'SUSPENDED';
  department: string;
  lastLoginAt?: string;
  createdAt: string;
}

export interface CompanyQuotationRecord {
  id: string;
  tenantId: string;
  quoteNumber: string;
  customerId: string;
  customerName: string;
  customerPhone: string;
  customerEmail: string;
  projectName: string;
  siteAddress: string;
  pincode: string;
  status:
  | 'INCOMING'
  | 'VENDOR_ASSIGNED'
  | 'QUOTES_RECEIVED'
  | 'UNDER_NEGOTIATION'
  | 'APPROVED'
  | 'CONVERTED_TO_ORDER'
  | 'REJECTED';
  items: Array<{
    productId: string;
    sku: string;
    name: string;
    unit: string;
    quantity: number;
    targetPrice: number;
  }>;
  assignedVendorIds: string[];
  vendorQuotes: Array<{
    vendorId: string;
    vendorName: string;
    totalQuotedAmount: number;
    deliveryDays: number;
    notes: string;
    status: 'PENDING' | 'SUBMITTED' | 'SELECTED' | 'DECLINED';
    submittedAt?: string;
  }>;
  selectedVendorId?: string;
  finalApprovedAmount?: number;
  convertedOrderId?: string;
  negotiationHistory: Array<{
    id: string;
    actor: string;
    role: string;
    message: string;
    proposedTotal?: number;
    createdAt: string;
  }>;
  createdAt: string;
  updatedAt: string;
}

export interface ContentAuditHistoryEntry {
  id: string;
  action: string;
  actorId: string;
  actorName: string;
  actorRole: 'ADMIN' | 'VENDOR' | 'SYSTEM';
  fromApprovalStatus?: string;
  toApprovalStatus?: string;
  fromStatus?: string;
  toStatus?: string;
  notes?: string;
  timestamp: string;
}

export interface CompanyContentRecord {
  id: string;
  tenantId: string;
  contentType:
  | 'BANNER'
  | 'HOMEPAGE_SECTION'
  | 'ANNOUNCEMENT'
  | 'DEAL'
  | 'NEW_LAUNCH'
  | 'CATEGORY_NAV';
  title: string;
  subtitle: string;
  badge?: string;
  ctaLabel?: string;
  ctaUrl?: string;
  imageUrl?: string;
  desktopImageUrl?: string;
  mobileImageUrl?: string;
  position: number;
  status: 'DRAFT' | 'PUBLISHED' | 'UNPUBLISHED';
  isActive?: boolean;
  approvalStatus?: 'DRAFT' | 'PENDING' | 'APPROVED' | 'REJECTED' | 'CHANGES_REQUESTED';
  vendorId?: string;
  vendorName?: string;
  submittedByRole?: 'ADMIN' | 'VENDOR';
  submittedById?: string;
  submittedAt?: string;
  reviewedBy?: string;
  reviewedById?: string;
  reviewedAt?: string;
  rejectionReason?: string;
  changeRequestNotes?: string;
  auditHistory?: ContentAuditHistoryEntry[];
  draftPayload: Record<string, any>;
  publishedPayload?: Record<string, any>;
  startDate?: string;
  endDate?: string;
  updatedBy: string;
  updatedAt: string;
  publishedAt?: string;
}

export interface CompanyDeliveryPartnerRecord {
  id: string;
  tenantId: string;
  name: string;
  code: string;
  contactPerson: string;
  phone: string;
  vehicleTypes: string[];
  servicePincodes: string[];
  activeDeliveries: number;
  completedDeliveries: number;
  onTimeRate: number;
  status: 'ACTIVE' | 'INACTIVE' | 'SUSPENDED';
  baseCharge: number;
  perKmCharge: number;
  createdAt: string;
}

export interface CompanyCustomerRecord {
  id: string;
  tenantId: string;
  name: string;
  email: string;
  phone: string;
  customerType: 'HOMEOWNER' | 'CONTRACTOR' | 'BUILDER' | 'ARCHITECT';
  city: string;
  pincode: string;
  gstin?: string;
  status: 'ACTIVE' | 'INACTIVE' | 'BLOCKED' | 'SUSPENDED' | 'DELETED';
  totalOrders: number;
  totalSpent: number;
  walletBalance: number;
  lastOrderAt?: string;
  createdAt: string;
  recentActivity: string[];
  isPhoneVerified?: boolean;
  registrationCompleted?: boolean;
  accountType?: string;
  role?: string;
  isGuest?: boolean;
  isMockSeed?: boolean;
  isDeleted?: boolean;
  deletedAt?: string;
}

export interface CompanyAuditLogRecord {
  id: string;
  activityId?: string;
  tenantId: string;
  actorId?: string;
  actorName?: string;
  actorRole?: string;
  action: string;
  module: string;
  entityType: string;
  entityId: string;
  referenceId?: string;
  performedBy?: string;
  performedByRole?: string;
  severity?: 'SUCCESS' | 'WARNING' | 'FAILED';
  status?: 'SUCCESS' | 'WARNING' | 'FAILED';
  details?: string;
  description?: string;
  reason?: string;
  previousValues?: Record<string, any> | null;
  updatedValues?: Record<string, any> | null;
  metadata?: Record<string, any>;
  dedupKey?: string;
  ipAddress?: string;
  userAgent?: string;
  createdAt: string;
}

export interface ProductAttributeRecord {
  id: string;
  tenantId: string;
  name: string;
  code: string;
  categoryName: string;
  values: string[];
  isRequired: boolean;
  isFilterable: boolean;
}

export interface NotificationTemplateRecord {
  id: string;
  tenantId: string;
  name: string;
  channel: 'EMAIL' | 'SMS' | 'WHATSAPP' | 'IN_APP';
  eventKey: string;
  subject: string;
  body: string;
  isActive: boolean;
  updatedAt: string;
}

export const HYD_TENANT_ID = 'tenant-buildora-hyd';

@Injectable()
export class CompanyAdminDataService implements OnModuleInit {
  private readonly logger = new Logger(CompanyAdminDataService.name);

  readonly tenants: Map<string, CompanyTenantRecord> = new Map();
  readonly adminUsers: Map<string, CompanyAdminUserRecord> = new Map();
  readonly quotations: Map<string, CompanyQuotationRecord> = new Map();
  readonly contentItems: Map<string, CompanyContentRecord> = new Map();
  readonly deliveryPartners: Map<string, CompanyDeliveryPartnerRecord> = new Map();
  readonly customers: Map<string, CompanyCustomerRecord> = new Map();
  readonly auditLogs: CompanyAuditLogRecord[] = [];
  readonly attributes: ProductAttributeRecord[] = [];
  readonly notificationTemplates: NotificationTemplateRecord[] = [];
  readonly dispatchAssignments: Map<
    string,
    {
      orderId: string;
      orderNumber?: string;
      vendorOrderId?: string;
      tenantId: string;
      partnerId: string;
      partnerName: string;
      vehicleNumber: string;
      driverName: string;
      driverPhone: string;
      status: 'ASSIGNED' | 'PICKED_UP' | 'IN_TRANSIT' | 'DELIVERED' | 'FAILED' | 'CANCELLED';
      assignedAt: string;
      updatedAt: string;
      eta: string;
      proofOfDeliveryUrl?: string;
    }
  > = new Map();

  readonly tenantOrders: Array<any> = [];
  readonly notificationAlerts: Array<{
    id: string;
    tenantId: string;
    title: string;
    message: string;
    type: 'ORDER' | 'VENDOR' | 'INVENTORY' | 'FINANCE' | 'SYSTEM' | 'SUPPORT' | 'SUPPORT_ESCALATION';
    severity: 'INFO' | 'WARNING' | 'CRITICAL';
    isRead: boolean;
    createdAt: string;
    link?: string;
    actionUrl?: string;
    ticketId?: string;
    ticketNumber?: string;
    sourceType?: string;
  }> = [];

  constructor() {
    this.seedInitialData();
  }

  async onModuleInit(): Promise<void> {
    await this.hydrateFromMongo();
    await this.backfillHistoricalOrderCustomerNames().catch((err) =>
      this.logger.warn(`Historical order customer name backfill skipped: ${err?.message || err}`)
    );
  }

  private seedInitialData(): void {
    const nowIso = new Date().toISOString();
    const defaultPwdHash = companyAdminSecurityService.hashPassword('Admin@123');

    this.tenants.set(DEFAULT_TENANT_ID, {
      id: DEFAULT_TENANT_ID,
      name: 'Buildora Bengaluru Enterprise',
      legalName: 'Buildora 60 Building Materials Pvt Ltd',
      slug: 'buildora-blr',
      city: 'Bengaluru',
      state: 'Karnataka',
      gstin: '29AABCB6012H1Z8',
      pan: 'AABCB6012H',
      supportEmail: 'company-support@buildora.in',
      supportPhone: '+91 80 4123 6060',
      logoUrl: '/logo-buildora.svg',
      websiteUrl: 'https://buildora.in',
      status: 'ACTIVE',
      bankDetails: {
        bankName: 'HDFC Bank Ltd',
        accountHolderName: 'Buildora 60 Building Materials Pvt Ltd',
        accountNumber: '50200048192837',
        ifscCode: 'HDFC0000142',
        branch: 'Koramangala 4th Block, Bengaluru',
      },
      paymentConfig: {
        razorpayEnabled: true,
        codEnabled: true,
        codMaxOrderValue: 50000,
        settlementCycleDays: 7,
        platformCommissionPercent: 6,
      },
      deliveryConfig: {
        defaultShippingCharge: 199,
        freeShippingThreshold: 1000,
        expressDeliveryFee: 499,
        estimatedDeliveryDays: 1,
        baseUnloadingFee: 199,
        expressEtaText: 'Delivery in 60 mins',
        standardEtaText: 'Standard Next-Day Delivery',
        supportedSpeeds: ['ASAP_60', 'EXPRESS_90', 'STANDARD'],
      },
      taxConfig: {
        defaultGstRate: 18,
        gstStateCode: '29',
        autoInvoicePrefix: 'BLR-INV-',
        tdsRate: 1,
        gstSlabs: [0, 5, 12, 18, 28],
      },
      vendorApprovalConfig: {
        requireGstDoc: true,
        requirePanDoc: true,
        requireBankProof: true,
        autoApproveVerifiedGst: false,
        defaultCommissionPercent: 6,
      },
      notificationPrefs: {
        emailAlerts: true,
        smsAlerts: true,
        lowStockThreshold: 25,
        dailyDigestTime: '09:00',
      },
      securitySettings: {
        enforce2FA: false,
        sessionTimeoutMinutes: 480,
        maxFailedLogins: 5,
      },
      updatedAt: nowIso,
    });

    this.tenants.set(HYD_TENANT_ID, {
      id: HYD_TENANT_ID,
      name: 'Buildora Hyderabad Operations',
      legalName: 'Buildora Hyderabad Infra Supply Pvt Ltd',
      slug: 'buildora-hyd',
      city: 'Hyderabad',
      state: 'Telangana',
      gstin: '36AAHCB9911D1Z2',
      pan: 'AAHCB9911D',
      supportEmail: 'hyd-support@buildora.in',
      supportPhone: '+91 40 4455 7070',
      logoUrl: '/logo-buildora.svg',
      websiteUrl: 'https://hyd.buildora.in',
      status: 'ACTIVE',
      bankDetails: {
        bankName: 'ICICI Bank',
        accountHolderName: 'Buildora Hyderabad Infra Supply Pvt Ltd',
        accountNumber: '004205008821',
        ifscCode: 'ICIC0000042',
        branch: 'Gachibowli, Hyderabad',
      },
      paymentConfig: {
        razorpayEnabled: true,
        codEnabled: false,
        codMaxOrderValue: 0,
        settlementCycleDays: 14,
        platformCommissionPercent: 7,
      },
      deliveryConfig: {
        defaultShippingCharge: 249,
        freeShippingThreshold: 10000,
        expressDeliveryFee: 599,
        estimatedDeliveryDays: 2,
        baseUnloadingFee: 249,
        expressEtaText: 'Delivery in 90 mins',
        standardEtaText: '2-Day Regional Dispatch',
        supportedSpeeds: ['EXPRESS_90', 'STANDARD'],
      },
      taxConfig: {
        defaultGstRate: 18,
        gstStateCode: '36',
        autoInvoicePrefix: 'HYD-INV-',
        tdsRate: 1,
        gstSlabs: [0, 5, 12, 18, 28],
      },
      vendorApprovalConfig: {
        requireGstDoc: true,
        requirePanDoc: true,
        requireBankProof: true,
        autoApproveVerifiedGst: false,
        defaultCommissionPercent: 7,
      },
      notificationPrefs: {
        emailAlerts: true,
        smsAlerts: false,
        lowStockThreshold: 30,
        dailyDigestTime: '08:30',
      },
      securitySettings: {
        enforce2FA: true,
        sessionTimeoutMinutes: 240,
        maxFailedLogins: 5,
      },
      updatedAt: nowIso,
    });

    const seededAdmins: Array<Omit<CompanyAdminUserRecord, 'passwordHash' | 'permissions'>> = [
      {
        id: 'ca-usr-owner-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Vikramaditya Rao',
        email: 'admin@buildora.in',
        phone: '+91 98450 60001',
        role: 'COMPANY_OWNER',
        status: 'ACTIVE',
        department: 'Executive Management',
        lastLoginAt: nowIso,
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-ops-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Ananya Deshmukh',
        email: 'ops@buildora.in',
        phone: '+91 98450 60002',
        role: 'OPERATIONS_MANAGER',
        status: 'ACTIVE',
        department: 'Supply Chain & Logistics',
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-cat-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Karthik Subramanian',
        email: 'catalog@buildora.in',
        phone: '+91 98450 60003',
        role: 'CATALOG_MANAGER',
        status: 'ACTIVE',
        department: 'Merchandising & Catalog',
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-inv-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Meghana Kulkarni',
        email: 'inventory@buildora.in',
        phone: '+91 98450 60004',
        role: 'INVENTORY_MANAGER',
        status: 'ACTIVE',
        department: 'Warehouse & Stock Control',
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-fin-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Suresh Pai',
        email: 'finance@buildora.in',
        phone: '+91 98450 60005',
        role: 'FINANCE_MANAGER',
        status: 'ACTIVE',
        department: 'Finance & Settlements',
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-sup-1',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Divya Menon',
        email: 'support@buildora.in',
        phone: '+91 98450 60006',
        role: 'SUPPORT_MANAGER',
        status: 'ACTIVE',
        department: 'Customer Care',
        createdAt: nowIso,
      },
      {
        id: 'ca-usr-hyd-owner',
        tenantId: HYD_TENANT_ID,
        name: 'Raghavendra Reddy',
        email: 'hyd-admin@buildora.in',
        phone: '+91 98490 70001',
        role: 'COMPANY_OWNER',
        status: 'ACTIVE',
        department: 'Hyderabad Executive',
        createdAt: nowIso,
      },
    ];

    for (const u of seededAdmins) {
      this.adminUsers.set(u.id, {
        ...u,
        passwordHash: defaultPwdHash,
        permissions: [...COMPANY_ADMIN_PERMISSION_MATRIX[u.role]],
      });
    }

    if (!vendorRecords.has('vnd-hyd-01')) {
      vendorRecords.set('vnd-hyd-01', {
        id: 'vnd-hyd-01',
        tenantId: HYD_TENANT_ID,
        status: 'PENDING_VERIFICATION',
        storeName: 'Deccan Steel & Cement Co',
        name: 'Deccan Steel & Cement Co',
        email: 'vendor@deccansteel.in',
        phone: '+91 98490 11223',
        rating: 4.5,
        productCount: 1,
        orderCount: 14,
        businessInfo: {
          businessName: 'Deccan Steel & Cement Private Limited',
          storeName: 'Deccan Steel & Cement Co',
          contactPerson: 'Muralidhar Rao',
          email: 'vendor@deccansteel.in',
          phone: '+91 98490 11223',
          businessType: 'PRIVATE_LIMITED',
          gstin: '36AABCD1122E1Z5',
          pan: 'AABCD1122E',
          address: {
            building: 'Plot 88',
            street: 'Financial District',
            area: 'Gachibowli',
            city: 'Hyderabad',
            state: 'Telangana',
            pincode: '500032',
          },
          bankDetails: {
            accountHolderName: 'Deccan Steel & Cement Co',
            bankName: 'SBI',
            accountNumber: 'XXXXXX3311',
            ifsc: 'SBIN0020111',
            branch: 'Gachibowli',
            isVerified: true,
          },
          categories: ['cement', 'tmt-steel'],
        },
        kycDocuments: [],
        fulfillmentRate: 92,
        onTimeDispatchRate: 90,
        commissionRate: 6,
        createdAt: nowIso,
        updatedAt: nowIso,
      } as any);
    }

    if (!vendorRecords.has('vnd-blr-pending-01')) {
      vendorRecords.set('vnd-blr-pending-01', {
        id: 'vnd-blr-pending-01',
        tenantId: DEFAULT_TENANT_ID,
        status: 'PENDING_VERIFICATION',
        storeName: 'Nandi Eco Bricks & Blocks',
        name: 'Nandi Eco Bricks & Blocks',
        email: 'accounts@nandiecobricks.in',
        phone: '+91 99001 44556',
        rating: 0,
        productCount: 0,
        orderCount: 0,
        businessInfo: {
          businessName: 'Nandi Eco Building Solutions LLP',
          storeName: 'Nandi Eco Bricks & Blocks',
          contactPerson: 'Suresh Gowda',
          email: 'accounts@nandiecobricks.in',
          phone: '+91 99001 44556',
          businessType: 'LLP',
          gstin: '29AABFN8821K1Z4',
          pan: 'AABFN8821K',
          address: {
            building: 'Sy No 42',
            street: 'Yelahanka Industrial Area',
            area: 'Yelahanka',
            city: 'Bengaluru',
            state: 'Karnataka',
            pincode: '560064',
          },
          bankDetails: {
            accountHolderName: 'Nandi Eco Building Solutions LLP',
            bankName: 'HDFC Bank',
            accountNumber: '502000778811',
            ifsc: 'HDFC0001822',
            branch: 'Yelahanka',
            isVerified: false,
          },
          categories: ['bricks-blocks', 'aggregates-sand'],
        },
        kycDocuments: [
          {
            id: 'doc-nandi-gst',
            type: 'GST_CERTIFICATE',
            title: 'GST Registration Certificate',
            fileName: 'nandi_gst_2026.pdf',
            fileSize: 245000,
            mimeType: 'application/pdf',
            fileUrl: '/uploads/nandi_gst_2026.pdf',
            uploadedAt: nowIso,
            verificationStatus: 'PENDING',
          },
          {
            id: 'doc-nandi-pan',
            type: 'PAN_CARD',
            title: 'Company PAN Card',
            fileName: 'nandi_pan.pdf',
            fileSize: 180000,
            mimeType: 'application/pdf',
            fileUrl: '/uploads/nandi_pan.pdf',
            uploadedAt: nowIso,
            verificationStatus: 'PENDING',
          },
          {
            id: 'doc-nandi-bank',
            type: 'CANCELLED_CHEQUE',
            title: 'Cancelled Bank Cheque',
            fileName: 'nandi_hdfc_cheque.jpg',
            fileSize: 310000,
            mimeType: 'image/jpeg',
            fileUrl: '/uploads/nandi_hdfc_cheque.jpg',
            uploadedAt: nowIso,
            verificationStatus: 'PENDING',
          },
        ],
        fulfillmentRate: 100,
        onTimeDispatchRate: 100,
        commissionRate: 5.5,
        createdAt: nowIso,
        updatedAt: nowIso,
      } as any);
    }

    if (!vendorProducts.some((p) => p.id === 'vprod-pending-aac-01')) {
      vendorProducts.push({
        id: 'vprod-pending-aac-01',
        vendorId: DEFAULT_VENDOR_ID,
        tenantId: DEFAULT_TENANT_ID,
        name: 'Biltech AAC Light Weight Block 600x200x150mm',
        slug: 'biltech-aac-block-150mm',
        sku: 'BLD-AAC-150-PEND',
        brand: 'Biltech',
        categoryId: 'cat-bricks',
        categoryName: 'Bricks & Blocks',
        unit: 'Block',
        packSize: '1 Block (150mm)',
        mrp: 78,
        sellingPrice: 69,
        gstRate: 18,
        hsnCode: '68101190',
        stock: 2400,
        reservedStock: 0,
        lowStockThreshold: 200,
        minOrderQty: 50,
        maxOrderQty: 5000,
        isActive: true,
        approvalStatus: 'PENDING_APPROVAL',
        description:
          'Autoclaved Aerated Concrete blocks with superior thermal insulation and faster masonry speed.',
        images: [
          'https://images.unsplash.com/photo-1590069261209-f8e9b8642343?auto=format&fit=crop&w=600&q=80',
        ],
        specifications: {
          Dimensions: '600 x 200 x 150 mm',
          CompressiveStrength: '3.5 - 4.0 N/mm2',
          DryDensity: '550 - 650 kg/m3',
        },
        bulkPricing: [
          { minQuantity: 200, discountPercentage: 4, unitPrice: 66 },
          { minQuantity: 1000, discountPercentage: 10, unitPrice: 62 },
        ],
        variants: [],
        createdAt: nowIso,
        updatedAt: nowIso,
      } as any);
    }

    if (!vendorProducts.some((p) => p.id === 'vprod-hyd-01')) {
      vendorProducts.push({
        id: 'vprod-hyd-01',
        vendorId: 'vnd-hyd-01',
        tenantId: HYD_TENANT_ID,
        name: 'Deccan 550D TMT Steel Bar 12mm',
        slug: 'deccan-tmt-12mm-hyd',
        sku: 'HYD-TMT-12',
        brand: 'Deccan Steel',
        categoryId: 'cat-steel',
        categoryName: 'TMT Steel Bars',
        unit: 'Rod',
        packSize: '12 Meter Rod',
        mrp: 690,
        sellingPrice: 645,
        gstRate: 18,
        hsnCode: '72142090',
        stock: 950,
        reservedStock: 40,
        lowStockThreshold: 100,
        minOrderQty: 10,
        maxOrderQty: 2000,
        isActive: true,
        approvalStatus: 'APPROVED',
        description: 'High tensile Fe550D steel rebar for Hyderabad projects.',
        images: [],
        specifications: { Grade: 'Fe 550D' },
        bulkPricing: [],
        variants: [],
        createdAt: nowIso,
        updatedAt: nowIso,
      } as any);
    }

    const quoteSeeds: CompanyQuotationRecord[] = [
      {
        id: 'quote-blr-001',
        tenantId: DEFAULT_TENANT_ID,
        quoteNumber: 'RFQ-BLR-2026-041',
        customerId: 'cust-blr-02',
        customerName: 'Prestige Civil Contractors LLP',
        customerPhone: '+91 98451 22019',
        customerEmail: 'procurement@prestigecivil.in',
        projectName: 'Whitefield G+4 Commercial Shell',
        siteAddress: 'ITPL Main Road, Whitefield, Bengaluru 560066',
        pincode: '560066',
        status: 'QUOTES_RECEIVED',
        items: [
          {
            productId: 'p-1',
            sku: 'BLD-CEM-UT53',
            name: 'UltraTech OPC 53 Grade Cement (50kg)',
            unit: 'Bag',
            quantity: 500,
            targetPrice: 375,
          },
          {
            productId: 'p-2',
            sku: 'BLD-TMT-12',
            name: 'JSW Neosteel Fe550D 12mm TMT Bar',
            unit: 'Rod',
            quantity: 400,
            targetPrice: 635,
          },
        ],
        assignedVendorIds: [DEFAULT_VENDOR_ID],
        vendorQuotes: [
          {
            vendorId: DEFAULT_VENDOR_ID,
            vendorName: 'Apex Building Supplies',
            totalQuotedAmount: 438500,
            deliveryDays: 2,
            notes: 'Unloading crane support included at Whitefield site.',
            status: 'SUBMITTED',
            submittedAt: nowIso,
          },
        ],
        negotiationHistory: [
          {
            id: 'neg-1',
            actor: 'Prestige Civil Contractors LLP',
            role: 'CUSTOMER',
            message: 'Requesting competitive bulk pricing for 500 bags cement & 400 rods.',
            proposedTotal: 441500,
            createdAt: nowIso,
          },
          {
            id: 'neg-2',
            actor: 'Apex Building Supplies',
            role: 'VENDOR',
            message: 'Submitted best bulk rate Rs 4,38,500 inclusive of GST & unloading.',
            proposedTotal: 438500,
            createdAt: nowIso,
          },
        ],
        createdAt: nowIso,
        updatedAt: nowIso,
      },
      {
        id: 'quote-blr-002',
        tenantId: DEFAULT_TENANT_ID,
        quoteNumber: 'RFQ-BLR-2026-042',
        customerId: 'cust-blr-03',
        customerName: 'Sobha Modular Builders',
        customerPhone: '+91 98802 33110',
        customerEmail: 'materials@sobhamodular.in',
        projectName: 'Sarjapur Villa Phase 2',
        siteAddress: 'Sarjapur Road, Bengaluru 560102',
        pincode: '560102',
        status: 'INCOMING',
        items: [
          {
            productId: 'vprod-pending-aac-01',
            sku: 'BLD-AAC-150-PEND',
            name: 'Biltech AAC Block 150mm',
            unit: 'Block',
            quantity: 2000,
            targetPrice: 62,
          },
        ],
        assignedVendorIds: [],
        vendorQuotes: [],
        negotiationHistory: [
          {
            id: 'neg-3',
            actor: 'Sobha Modular Builders',
            role: 'CUSTOMER',
            message: 'Need staggered delivery over 5 days starting Monday.',
            proposedTotal: 124000,
            createdAt: nowIso,
          },
        ],
        createdAt: nowIso,
        updatedAt: nowIso,
      },
      {
        id: 'quote-hyd-001',
        tenantId: HYD_TENANT_ID,
        quoteNumber: 'RFQ-HYD-2026-011',
        customerId: 'cust-hyd-01',
        customerName: 'Cyberabad Infra Builders',
        customerPhone: '+91 98492 99001',
        customerEmail: 'rfq@cyberabadinfra.in',
        projectName: 'Madhapur Tech Park Annex',
        siteAddress: 'HITEC City, Hyderabad 500081',
        pincode: '500081',
        status: 'INCOMING',
        items: [
          {
            productId: 'vprod-hyd-01',
            sku: 'HYD-TMT-12',
            name: 'Deccan 550D TMT Steel Bar 12mm',
            unit: 'Rod',
            quantity: 600,
            targetPrice: 620,
          },
        ],
        assignedVendorIds: [],
        vendorQuotes: [],
        negotiationHistory: [],
        createdAt: nowIso,
        updatedAt: nowIso,
      },
    ];
    for (const q of quoteSeeds) this.quotations.set(q.id, q);

    const contentSeeds: CompanyContentRecord[] = [
      {
        id: 'cnt-banner-1',
        tenantId: DEFAULT_TENANT_ID,
        contentType: 'BANNER',
        title: '60-Minute Site Delivery Across Bengaluru',
        subtitle:
          'Cement, TMT Steel, Electricals & Plumbing dispatched direct from verified warehouses.',
        badge: 'EXPRESS 60-MIN',
        ctaLabel: 'Order Materials Now',
        ctaUrl: '/products',
        imageUrl:
          'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1200&q=80',
        desktopImageUrl:
          'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1280&q=80',
        mobileImageUrl:
          'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1080&q=80',
        position: 1,
        status: 'PUBLISHED',
        isActive: true,
        approvalStatus: 'APPROVED',
        submittedByRole: 'ADMIN',
        submittedById: 'admin@buildora.in',
        submittedAt: nowIso,
        reviewedBy: 'admin@buildora.in',
        reviewedAt: nowIso,
        draftPayload: {
          headline: '60-Minute Site Delivery Across Bengaluru',
          subheadline:
            'Cement, TMT Steel, Electricals & Plumbing dispatched direct from verified warehouses.',
          themeColor: '#23438F',
          desktopImageUrl:
            'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1280&q=80',
          mobileImageUrl:
            'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1080&q=80',
        },
        publishedPayload: {
          headline: '60-Minute Site Delivery Across Bengaluru',
          subheadline:
            'Cement, TMT Steel, Electricals & Plumbing dispatched direct from verified warehouses.',
          themeColor: '#23438F',
          desktopImageUrl:
            'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1280&q=80',
          mobileImageUrl:
            'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=1080&q=80',
        },
        updatedBy: 'admin@buildora.in',
        updatedAt: nowIso,
        publishedAt: nowIso,
      },
      {
        id: 'cnt-announce-1',
        tenantId: DEFAULT_TENANT_ID,
        contentType: 'ANNOUNCEMENT',
        title: 'Monsoon Protection Offer: Zero Delivery Fee on Cement Orders Above Rs 15,000',
        subtitle: 'Valid across all Bengaluru South & East zones with promo code BUILD60PRO.',
        badge: 'LIVE PROMO',
        ctaLabel: 'Apply BUILD60PRO',
        ctaUrl: '/deals',
        position: 1,
        status: 'PUBLISHED',
        draftPayload: { couponCode: 'BUILD60PRO', bannerType: 'TOP_BAR' },
        publishedPayload: { couponCode: 'BUILD60PRO', bannerType: 'TOP_BAR' },
        updatedBy: 'catalog@buildora.in',
        updatedAt: nowIso,
        publishedAt: nowIso,
      },
      {
        id: 'cnt-deal-1',
        tenantId: DEFAULT_TENANT_ID,
        contentType: 'DEAL',
        title: 'Steel & Cement Contractor Super Saver',
        subtitle: 'Up to 12% extra volume discount on combined Cement + TMT Steel dispatches.',
        badge: 'SAVE 12%',
        ctaLabel: 'View Bulk Deals',
        ctaUrl: '/bulk-quote',
        position: 2,
        status: 'DRAFT',
        draftPayload: { discountPercent: 12, minOrderValue: 75000 },
        updatedBy: 'catalog@buildora.in',
        updatedAt: nowIso,
      },
      {
        id: 'cnt-hyd-1',
        tenantId: HYD_TENANT_ID,
        contentType: 'BANNER',
        title: 'Hyderabad Express Construction Supply',
        subtitle: 'Dedicated Gachibowli & HITEC City fulfillment.',
        badge: 'HYD LIVE',
        ctaLabel: 'Browse Catalog',
        ctaUrl: '/products',
        position: 1,
        status: 'PUBLISHED',
        isActive: true,
        approvalStatus: 'APPROVED',
        submittedByRole: 'ADMIN',
        submittedById: 'hyd-admin@buildora.in',
        submittedAt: nowIso,
        reviewedBy: 'hyd-admin@buildora.in',
        reviewedAt: nowIso,
        draftPayload: { headline: 'Hyderabad Express Construction Supply' },
        publishedPayload: { headline: 'Hyderabad Express Construction Supply' },
        updatedBy: 'hyd-admin@buildora.in',
        updatedAt: nowIso,
        publishedAt: nowIso,
      },
    ];
    for (const c of contentSeeds) this.contentItems.set(c.id, c);

    const partnerSeeds: CompanyDeliveryPartnerRecord[] = [
      {
        id: 'dp-blr-01',
        tenantId: DEFAULT_TENANT_ID,
        name: 'SwiftHaul Heavy Logistics',
        code: 'SWIFTHAUL',
        contactPerson: 'Mahesh Gowda',
        phone: '+91 98860 55112',
        vehicleTypes: ['Tata Ace', 'Eicher 14ft', 'Flatbed 10T'],
        servicePincodes: ['560001', '560034', '560038', '560066', '560102'],
        activeDeliveries: 6,
        completedDeliveries: 412,
        onTimeRate: 96.4,
        status: 'ACTIVE',
        baseCharge: 199,
        perKmCharge: 18,
        createdAt: nowIso,
      },
      {
        id: 'dp-blr-02',
        tenantId: DEFAULT_TENANT_ID,
        name: 'MetroBuild 60-Min Fleet',
        code: 'METRO60',
        contactPerson: 'Prakash Shetty',
        phone: '+91 99020 77889',
        vehicleTypes: ['EV 3-Wheeler', 'Bolero Pickup'],
        servicePincodes: ['560034', '560064', '560092', '560103'],
        activeDeliveries: 4,
        completedDeliveries: 289,
        onTimeRate: 98.1,
        status: 'ACTIVE',
        baseCharge: 149,
        perKmCharge: 15,
        createdAt: nowIso,
      },
      {
        id: 'dp-hyd-01',
        tenantId: HYD_TENANT_ID,
        name: 'Telangana Freight Carriers',
        code: 'TFC-HYD',
        contactPerson: 'Srinivas Rao',
        phone: '+91 98490 55441',
        vehicleTypes: ['14ft Truck'],
        servicePincodes: ['500032', '500081'],
        activeDeliveries: 2,
        completedDeliveries: 98,
        onTimeRate: 94.0,
        status: 'ACTIVE',
        baseCharge: 249,
        perKmCharge: 20,
        createdAt: nowIso,
      },
    ];
    for (const dp of partnerSeeds) this.deliveryPartners.set(dp.id, dp);

    const customerSeeds: CompanyCustomerRecord[] = [
      {
        id: 'cust-blr-01',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Arjun Constructions (Rajesh Sharma)',
        email: 'rajesh@arjunconstructions.in',
        phone: '+91 98450 12345',
        customerType: 'CONTRACTOR',
        city: 'Bengaluru',
        pincode: '560034',
        gstin: '29AABCA4412M1Z1',
        status: 'ACTIVE',
        totalOrders: 18,
        totalSpent: 482500,
        walletBalance: 15000,
        lastOrderAt: nowIso,
        createdAt: nowIso,
        recentActivity: [
          'Placed Cement & Steel order ORD-BLR-9012',
          'Topped up Buildora Wallet by Rs 10,000',
        ],
      },
      {
        id: 'cust-blr-02',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Prestige Civil Contractors LLP',
        email: 'procurement@prestigecivil.in',
        phone: '+91 98451 22019',
        customerType: 'BUILDER',
        city: 'Bengaluru',
        pincode: '560066',
        gstin: '29AABCP7781N1Z9',
        status: 'ACTIVE',
        totalOrders: 34,
        totalSpent: 1945000,
        walletBalance: 42500,
        lastOrderAt: nowIso,
        createdAt: nowIso,
        recentActivity: ['Submitted Bulk RFQ RFQ-BLR-2026-041'],
      },
      {
        id: 'cust-blr-03',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Sobha Modular Builders',
        email: 'materials@sobhamodular.in',
        phone: '+91 98802 33110',
        customerType: 'ARCHITECT',
        city: 'Bengaluru',
        pincode: '560102',
        status: 'ACTIVE',
        totalOrders: 9,
        totalSpent: 268000,
        walletBalance: 5000,
        lastOrderAt: nowIso,
        createdAt: nowIso,
        recentActivity: ['Requested AAC blocks bulk quotation'],
      },
      {
        id: 'cust-hyd-01',
        tenantId: HYD_TENANT_ID,
        name: 'Cyberabad Infra Builders',
        email: 'rfq@cyberabadinfra.in',
        phone: '+91 98492 99001',
        customerType: 'BUILDER',
        city: 'Hyderabad',
        pincode: '500081',
        gstin: '36AABCC1122K1Z3',
        status: 'ACTIVE',
        totalOrders: 6,
        totalSpent: 390000,
        walletBalance: 8000,
        lastOrderAt: nowIso,
        createdAt: nowIso,
        recentActivity: ['Submitted Hyderabad steel RFQ'],
      },
    ];
    for (const c of customerSeeds) this.customers.set(c.id, { ...c, isMockSeed: true });

    this.tenantOrders.push({
      id: 'ord-hyd-001',
      orderNumber: 'ORD-HYD-8001',
      tenantId: HYD_TENANT_ID,
      vendorId: 'vnd-hyd-01',
      customerId: 'cust-hyd-01',
      customerName: 'Cyberabad Infra Builders',
      customerPhone: '+91 98492 99001',
      status: 'PROCESSING',
      paymentStatus: 'PAID',
      paymentMethod: 'RAZORPAY',
      totalAmount: 193500,
      deliveryAddress: 'HITEC City, Hyderabad 500081',
      items: [
        {
          productId: 'vprod-hyd-01',
          sku: 'HYD-TMT-12',
          name: 'Deccan 550D TMT Steel Bar 12mm',
          quantity: 300,
          price: 645,
        },
      ],
      createdAt: nowIso,
      updatedAt: nowIso,
    });

    this.attributes.push(
      {
        id: 'attr-grade',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Strength Grade',
        code: 'grade',
        categoryName: 'Cement & Concrete',
        values: ['OPC 53', 'OPC 43', 'PPC', 'PSC'],
        isRequired: true,
        isFilterable: true,
      },
      {
        id: 'attr-diameter',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Bar Diameter',
        code: 'diameter',
        categoryName: 'TMT Steel Bars',
        values: ['8mm', '10mm', '12mm', '16mm', '20mm', '25mm'],
        isRequired: true,
        isFilterable: true,
      },
      {
        id: 'attr-warranty',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Manufacturer Warranty',
        code: 'warranty',
        categoryName: 'Electricals & Wires',
        values: ['1 Year', '2 Years', '5 Years', '10 Years'],
        isRequired: false,
        isFilterable: true,
      }
    );

    this.notificationTemplates.push(
      {
        id: 'tpl-vendor-approved',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Vendor Application Approved',
        channel: 'EMAIL',
        eventKey: 'VENDOR_APPROVED',
        subject: 'Welcome to Buildora 60 — Your Vendor Account is Live',
        body: 'Congratulations {{businessName}}, your KYC and GST verification is complete. You can now publish SKUs and receive orders.',
        isActive: true,
        updatedAt: nowIso,
      },
      {
        id: 'tpl-order-dispatched',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Customer Dispatch Alert',
        channel: 'SMS',
        eventKey: 'ORDER_DISPATCHED',
        subject: 'Order Dispatched',
        body: 'Your Buildora order {{orderNumber}} is out for 60-min delivery with {{partnerName}}. Track live in your portal.',
        isActive: true,
        updatedAt: nowIso,
      },
      {
        id: 'tpl-settlement-paid',
        tenantId: DEFAULT_TENANT_ID,
        name: 'Vendor Settlement UTR Confirmation',
        channel: 'EMAIL',
        eventKey: 'SETTLEMENT_PAID',
        subject: 'Payout Processed — UTR {{utr}}',
        body: 'Net payout of Rs {{netAmount}} has been transferred via NEFT/IMPS (Ref: {{utr}}).',
        isActive: true,
        updatedAt: nowIso,
      }
    );

    this.notificationAlerts.push(
      {
        id: 'alt-1',
        tenantId: DEFAULT_TENANT_ID,
        title: '1 New Vendor Application Pending Verification',
        message: 'Nandi Eco Bricks & Blocks submitted GST, PAN & bank proof for review.',
        type: 'VENDOR',
        severity: 'WARNING',
        isRead: false,
        createdAt: nowIso,
        link: '/vendors?status=PENDING_VERIFICATION',
      },
      {
        id: 'alt-2',
        tenantId: DEFAULT_TENANT_ID,
        title: '1 Product Pending Catalog Approval',
        message: 'Biltech AAC Block 600x200x150mm is awaiting quality & GST verification.',
        type: 'VENDOR',
        severity: 'INFO',
        isRead: false,
        createdAt: nowIso,
        link: '/products/pending',
      }
    );

    this.auditLogs.push({
      id: 'audit-seed-1',
      tenantId: DEFAULT_TENANT_ID,
      actorId: 'system',
      actorName: 'System Bootstrap',
      actorRole: 'SYSTEM',
      action: 'PORTAL_INITIALIZED',
      module: 'Security',
      entityType: 'CompanyTenant',
      entityId: DEFAULT_TENANT_ID,
      details:
        'Company Admin workspace initialized with multi-tenant RBAC and shared backend stores.',
      ipAddress: '127.0.0.1',
      createdAt: nowIso,
    });
  }

  private async hydrateFromMongo(): Promise<void> {
    await databaseService.ensureConnected();
    if (!companyAdminPersistenceService.isDbConnected()) return;
    try {
      const [
        tenants,
        users,
        quotes,
        contents,
        logs,
        partners,
        custs,
        dbBrands,
        dbAttrs,
        dbCoupons,
        dbPromos,
        dbArticles,
        dbFaqs,
        dbZones,
        dbTemplates,
        dbDispatches,
        dbInvoices,
        dbAlerts,
      ] = await Promise.all([
        companyAdminPersistenceService.loadCollection<CompanyTenantRecord>(CompanyTenantModel),
        companyAdminPersistenceService.loadCollection<CompanyAdminUserRecord>(CompanyAdminUserModel),
        companyAdminPersistenceService.loadCollection<CompanyQuotationRecord>(CompanyQuotationModel),
        companyAdminPersistenceService.loadCollection<CompanyContentRecord>(CompanyContentModel),
        companyAdminPersistenceService.loadCollection<CompanyAuditLogRecord>(CompanyAuditLogModel),
        companyAdminPersistenceService.loadCollection<CompanyDeliveryPartnerRecord>(
          CompanyDeliveryPartnerModel
        ),
        companyAdminPersistenceService.loadCollection<CompanyCustomerRecord>(CompanyCustomerModel),
        platformPersistenceService.loadAll<any>(CatalogBrandModel),
        platformPersistenceService.loadAll<ProductAttributeRecord>(CatalogAttributeModel),
        platformPersistenceService.loadAll<any>(PlatformCouponModel),
        platformPersistenceService.loadAll<any>(PlatformPromotionModel),
        platformPersistenceService.loadAll<any>(KnowledgeArticleModel),
        platformPersistenceService.loadAll<any>(FaqModel),
        platformPersistenceService.loadAll<any>(ServiceableZoneModel),
        platformPersistenceService.loadAll<NotificationTemplateRecord>(NotificationTemplateModel),
        platformPersistenceService.loadAll<any>(DispatchAssignmentModel),
        platformPersistenceService.loadAll<any>(VendorInvoiceModel),
        platformPersistenceService.loadAll<any>(CompanySystemAlertModel),
      ]);

      for (const t of tenants) this.tenants.set(t.id, t);
      for (const u of users) this.adminUsers.set(u.id, u);
      for (const q of quotes) this.quotations.set(q.id, q);
      for (const c of contents) {
        this.contentItems.set(c.id, this.normalizeContentRecord(c));
      }
      for (const dp of partners) this.deliveryPartners.set(dp.id, dp);
      // Replace offline placeholder customer seeds with real MongoDB registered customer records
      for (const [custId, existingCust] of Array.from(this.customers.entries())) {
        if (existingCust?.isMockSeed) {
          this.customers.delete(custId);
        }
      }
      for (const c of custs) {
        if (c?.id && !c.isDeleted && !c.deletedAt) {
          this.customers.set(c.id, c);
        }
      }
      if (logs.length > 0) {
        const sortedLogs = [...logs].sort(
          (a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
        );
        this.auditLogs.splice(0, this.auditLogs.length, ...sortedLogs.slice(0, 3000));
      } else if (companyAdminPersistenceService.isDbConnected()) {
        // Keep empty if connected MongoDB truly has zero logs rather than surfacing offline seed
        this.auditLogs.splice(0, this.auditLogs.length);
      }
      if (dbBrands.length > 0) dbStore.brands.splice(0, dbStore.brands.length, ...dbBrands);
      if (dbAttrs.length > 0) this.attributes.splice(0, this.attributes.length, ...dbAttrs);
      if (dbCoupons.length > 0) dbStore.coupons.splice(0, dbStore.coupons.length, ...dbCoupons);
      if (dbPromos.length > 0) vendorPromotions.splice(0, vendorPromotions.length, ...dbPromos);
      if (dbArticles.length > 0) dbStore.knowledgeArticles.splice(0, dbStore.knowledgeArticles.length, ...dbArticles);
      if (dbFaqs.length > 0) dbStore.faqs.splice(0, dbFaqs.length, ...dbFaqs);
      for (const z of dbZones as any[]) {
        if (z?.pincode) (dbStore.pincodes as Record<string, any>)[z.pincode] = z;
      }
      if (dbTemplates.length > 0) this.notificationTemplates.splice(0, this.notificationTemplates.length, ...dbTemplates);
      for (const d of dbDispatches) if (d?.orderId) this.dispatchAssignments.set(d.orderId, d);
      if (dbInvoices.length > 0) vendorInvoices.splice(0, vendorInvoices.length, ...dbInvoices);
      if (dbAlerts.length > 0) {
        const byId = new Map<string, any>();
        for (const a of dbAlerts) {
          if (a?.id) byId.set(a.id, a);
        }
        for (const existing of this.notificationAlerts) {
          if (existing?.id && !byId.has(existing.id)) {
            byId.set(existing.id, existing);
            void platformPersistenceService.upsert(CompanySystemAlertModel, existing);
          }
        }
        this.notificationAlerts.splice(
          0,
          this.notificationAlerts.length,
          ...Array.from(byId.values()).sort(
            (a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
          )
        );
      } else {
        for (const a of this.notificationAlerts) {
          void platformPersistenceService.upsert(CompanySystemAlertModel, a);
        }
      }
      this.logger.log('Company Admin & Platform configuration collections hydrated from MongoDB.');
    } catch (err: any) {
      this.logger.warn(`Mongo hydration skipped: ${err.message}`);
    }
  }

  private maskPan(pan?: string): string {
    return sharedMaskPan(vendorSecurityService.decryptSensitive(pan));
  }

  private maskAadhaar(aadhaar?: string): string {
    return sharedMaskAadhaar(vendorSecurityService.decryptSensitive(aadhaar));
  }

  private maskAccountNumber(acc?: string): string {
    return sharedMaskBankAccount(vendorSecurityService.decryptSensitive(acc));
  }

  matchesVendorSearch(
    rawVendor: any,
    normalized: any,
    searchQuery: string,
    includeSensitiveIds = false
  ): boolean {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;
    const biz = rawVendor?.businessInfo || rawVendor?.business || {};
    const reg = rawVendor?.registrationData || {};
    const addr = biz.address || {};

    const publicFields = [
      normalized.businessName,
      normalized.storeName,
      normalized.contactPerson,
      normalized.email,
      normalized.phone,
      normalized.gstin,
      normalized.udyamNumber,
      normalized.fullAddress,
      normalized.city,
      normalized.district,
      normalized.state,
      normalized.pincode,
      addr.building,
      addr.street,
      addr.area,
    ];
    if (publicFields.some((val) => val && String(val).toLowerCase().includes(q))) {
      return true;
    }

    if (includeSensitiveIds) {
      const sensitiveFields = [
        vendorSecurityService.decryptSensitive(biz.pan),
        vendorSecurityService.decryptSensitive(rawVendor?.pan),
        vendorSecurityService.decryptSensitive(reg.pan),
        vendorSecurityService.decryptSensitive(rawVendor?.aadhaarNumber),
        vendorSecurityService.decryptSensitive(biz.aadhaarNumber),
        vendorSecurityService.decryptSensitive(reg.aadhaarNumber),
      ];
      const cleanDigitsQ = q.replace(/\s+/g, '');
      if (
        sensitiveFields.some((val) => {
          if (!val) return false;
          const low = String(val).toLowerCase();
          return low.includes(q) || low.replace(/\s+/g, '').includes(cleanDigitsQ);
        })
      ) {
        return true;
      }
    }

    return false;
  }

  normalizeVendor(v: any) {
    const biz = v.businessInfo || v.business || {};
    const reg = v.registrationData || {};
    const addr = biz.address || {};
    const status = String(v.status || v.approvalStatus || 'PENDING_VERIFICATION').toUpperCase();
    const rawDocs = Array.isArray(v.kycDocuments)
      ? v.kycDocuments
      : Array.isArray(v.documents)
        ? v.documents
        : [];

    const rawPan = vendorSecurityService.decryptSensitive(biz.pan || v.pan || reg.pan || '');
    const rawAadhaar = vendorSecurityService.decryptSensitive(
      v.aadhaarNumber || biz.aadhaarNumber || reg.aadhaarNumber || ''
    );
    const panMasked = v.panMasked || biz.panMasked || this.maskPan(rawPan);
    const aadhaarMasked = v.aadhaarMasked || biz.aadhaarMasked || this.maskAadhaar(rawAadhaar);

    const rawGstin = String(biz.gstin || v.gstin || reg.gstin || '').trim().toUpperCase();
    const explicitGstStatus = String(
      v.gstStatus || biz.gstStatus || reg.gstStatus || ''
    )
      .trim()
      .toUpperCase();
    const gstStatus: 'REGISTERED' | 'NOT_REGISTERED' | 'APPLIED' =
      explicitGstStatus === 'REGISTERED' ||
        explicitGstStatus === 'NOT_REGISTERED' ||
        explicitGstStatus === 'APPLIED'
        ? (explicitGstStatus as any)
        : rawGstin
          ? 'REGISTERED'
          : 'NOT_REGISTERED';
    const gstApplicationNumber = String(
      v.gstApplicationNumber || biz.gstApplicationNumber || reg.gstApplicationNumber || ''
    ).trim();
    const resolvedGstin = gstStatus === 'REGISTERED' ? rawGstin : '';

    const rawUdyam = String(
      v.udyamNumber || biz.udyamNumber || reg.udyamNumber || ''
    )
      .trim()
      .toUpperCase();
    const explicitMsmeStatus = String(
      v.msmeStatus || biz.msmeStatus || reg.msmeStatus || ''
    )
      .trim()
      .toUpperCase();
    const msmeStatus: 'REGISTERED' | 'NOT_REGISTERED' | 'APPLIED' =
      explicitMsmeStatus === 'REGISTERED' ||
        explicitMsmeStatus === 'NOT_REGISTERED' ||
        explicitMsmeStatus === 'APPLIED'
        ? (explicitMsmeStatus as any)
        : rawUdyam
          ? 'REGISTERED'
          : 'NOT_REGISTERED';
    const msmeApplicationNumber = String(
      v.msmeApplicationNumber || biz.msmeApplicationNumber || reg.msmeApplicationNumber || ''
    ).trim();
    const resolvedUdyam = msmeStatus === 'REGISTERED' ? rawUdyam : '';

    const normalizedDocs = rawDocs.map((d: any) => {
      const rawVer = String(d.verificationStatus || d.status || 'PENDING').toUpperCase();
      const hasPrev = Array.isArray(d.previousVersions) && d.previousVersions.length > 0;
      const isPendingLike = rawVer === 'PENDING' || rawVer === 'SUBMITTED';
      const effectiveStatus =
        isPendingLike && hasPrev
          ? 'RESUBMITTED'
          : rawVer === 'PENDING'
            ? status === 'DRAFT'
              ? 'UPLOADED'
              : 'SUBMITTED'
            : rawVer;

      // Link identification number masked for display without ever leaking sensitive full Aadhaar/PAN/Account
      let identificationNumberMasked = d.identificationNumberMasked || '';
      if (!identificationNumberMasked) {
        if (d.type === 'AADHAAR_CARD' || d.type === 'AUTHORIZED_ID') {
          identificationNumberMasked = aadhaarMasked;
        } else if (d.type === 'PAN_CARD') {
          identificationNumberMasked = panMasked;
        } else if (d.type === 'GST_CERTIFICATE') {
          identificationNumberMasked = resolvedGstin;
        } else if (d.type === 'GST_ACKNOWLEDGEMENT') {
          identificationNumberMasked = gstApplicationNumber;
        } else if (d.type === 'UDYAM_CERTIFICATE' || d.type === 'MSME_CERTIFICATE') {
          identificationNumberMasked = resolvedUdyam;
        } else if (d.type === 'MSME_ACKNOWLEDGEMENT') {
          identificationNumberMasked = msmeApplicationNumber;
        }
      }

      const sanitizedPrevVersions = Array.isArray(d.previousVersions)
        ? d.previousVersions.map((pv: any) => ({
          id: pv.id,
          version: pv.version,
          fileName: pv.fileName,
          fileSize: pv.fileSize,
          mimeType: pv.mimeType,
          identificationNumberMasked: pv.identificationNumberMasked || identificationNumberMasked,
          uploadedAt: pv.uploadedAt,
          uploadedBy: pv.uploadedBy,
          verificationStatus: pv.verificationStatus || 'PENDING',
          rejectionReason: pv.rejectionReason,
          additionalInstructions: pv.additionalInstructions,
          reviewedAt: pv.reviewedAt,
          reviewedBy: pv.reviewedBy,
          rejectedAt: pv.rejectedAt || (pv.verificationStatus === 'REJECTED' ? pv.reviewedAt : undefined),
          rejectedBy: pv.rejectedBy || (pv.verificationStatus === 'REJECTED' ? pv.reviewedBy : undefined),
          replacedAt: pv.replacedAt,
        }))
        : [];

      return {
        id: d.id,
        type: d.type,
        title: d.title,
        fileName: d.fileName,
        fileSize: d.fileSize,
        mimeType: d.mimeType,
        version: d.version || sanitizedPrevVersions.length + 1,
        identificationNumberMasked: identificationNumberMasked || undefined,
        uploadedAt: d.uploadedAt,
        uploadedBy: d.uploadedBy,
        verificationStatus: rawVer,
        status: rawVer,
        displayStatus: effectiveStatus,
        rejectionReason: d.rejectionReason,
        additionalInstructions: d.additionalInstructions,
        reviewedAt: d.reviewedAt,
        reviewedBy: d.reviewedBy,
        rejectedAt: d.rejectedAt || (rawVer === 'REJECTED' ? d.reviewedAt : undefined),
        rejectedBy: d.rejectedBy || (rawVer === 'REJECTED' ? d.reviewedBy : undefined),
        previousDocumentId: d.previousDocumentId,
        requestId: d.requestId,
        isAdditionalDocument: Boolean(d.isAdditionalDocument || d.requestId),
        isMandatory: d.isMandatory !== false,
        previousVersions: sanitizedPrevVersions,
        auditHistory: Array.isArray(d.auditHistory) ? d.auditHistory : [],
        hasStoredFile: Boolean(
          d.storageKey || (typeof d.fileUrl === 'string' && d.fileUrl.includes('/uploads/docs/'))
        ),
      };
    });

    const rawRequests = Array.isArray(v.kycDocumentRequests) ? v.kycDocumentRequests : [];
    const cancelledRequestIds = new Set<string>();
    const normalizedRequests = rawRequests.map((req: any) => {
      const linkedDoc = normalizedDocs.find(
        (d: any) =>
          (req.latestDocumentId && d.id === req.latestDocumentId) ||
          (d.requestId && d.requestId === req.id)
      );
      const isCancelled =
        Boolean(req.isCancelled) ||
        ['CANCELLED', 'WITHDRAWN'].includes(String(req.status || '').toUpperCase());
      if (isCancelled && req.id) cancelledRequestIds.add(req.id);

      const reqRawStatus = isCancelled
        ? 'CANCELLED'
        : linkedDoc
          ? String(linkedDoc.verificationStatus || 'SUBMITTED').toUpperCase()
          : String(req.status || 'NOT_UPLOADED').toUpperCase();
      const reqDisplayStatus = isCancelled
        ? 'CANCELLED'
        : linkedDoc
          ? linkedDoc.displayStatus || reqRawStatus
          : reqRawStatus;

      return {
        id: req.id,
        vendorId: v.id,
        tenantId: v.tenantId || DEFAULT_TENANT_ID,
        documentName: req.documentName || req.title || 'Additional Document',
        description: req.description || undefined,
        reasonForRequest: req.reasonForRequest || undefined,
        documentNumberRequired: Boolean(req.documentNumberRequired),
        isMandatory: req.isMandatory !== false,
        instructions: req.instructions || undefined,
        dueDate: req.dueDate || undefined,
        status: reqRawStatus,
        displayStatus: reqDisplayStatus,
        isCancelled,
        cancelledAt: req.cancelledAt || undefined,
        cancelledBy: req.cancelledBy || undefined,
        cancelledByName: req.cancelledByName || undefined,
        cancellationReason: req.cancellationReason || undefined,
        requestedBy: req.requestedBy || 'admin',
        requestedByName: req.requestedByName || req.requestedBy || 'Company Admin',
        requestedAt: req.requestedAt || req.createdAt || v.updatedAt,
        updatedAt: req.cancelledAt || linkedDoc?.reviewedAt || linkedDoc?.uploadedAt || req.updatedAt || req.requestedAt,
        latestDocumentId: linkedDoc?.id || req.latestDocumentId || undefined,
        rejectionReason: linkedDoc?.rejectionReason || req.rejectionReason || undefined,
        additionalInstructions: linkedDoc?.additionalInstructions || req.additionalInstructions || undefined,
        reviewedBy: linkedDoc?.reviewedBy || req.reviewedBy || undefined,
        reviewedAt: linkedDoc?.reviewedAt || req.reviewedAt || undefined,
        document: linkedDoc || null,
      };
    });

    for (const d of normalizedDocs) {
      if (d.requestId && cancelledRequestIds.has(d.requestId)) {
        (d as any).isRequestCancelled = true;
      }
    }
    const activeNormalizedRequests = normalizedRequests.filter((r: any) => !r.isCancelled);

    const findDocByTypes = (types: string[]) =>
      normalizedDocs.find(
        (d: any) =>
          !d.isAdditionalDocument &&
          !d.requestId &&
          types.includes(String(d.type || '').toUpperCase())
      );

    const tradeLicenseNeeded = isTradeLicenseRequired(
      biz.businessRegistrationType || reg.businessRegistrationType
    );

    const aadhaarDoc = findDocByTypes(['AADHAAR_CARD', 'AUTHORIZED_ID']);
    const panDoc = findDocByTypes(['PAN_CARD']);
    const gstDoc =
      gstStatus === 'REGISTERED'
        ? findDocByTypes(['GST_CERTIFICATE'])
        : gstStatus === 'APPLIED'
          ? findDocByTypes(['GST_ACKNOWLEDGEMENT', 'GST_CERTIFICATE'])
          : undefined;
    const msmeDoc =
      msmeStatus === 'REGISTERED'
        ? findDocByTypes(['UDYAM_CERTIFICATE', 'MSME_CERTIFICATE'])
        : msmeStatus === 'APPLIED'
          ? findDocByTypes(['MSME_ACKNOWLEDGEMENT', 'UDYAM_CERTIFICATE', 'MSME_CERTIFICATE'])
          : undefined;
    const tradeDoc = findDocByTypes(['BUSINESS_REGISTRATION']);
    const bankProofDoc = findDocByTypes(['CANCELLED_CHEQUE']);

    const gstApplicable =
      gstStatus === 'REGISTERED' || (gstStatus === 'APPLIED' && Boolean(gstDoc));
    const msmeApplicable =
      msmeStatus === 'REGISTERED' || (msmeStatus === 'APPLIED' && Boolean(msmeDoc));
    const tradeApplicable = tradeLicenseNeeded || Boolean(tradeDoc);

    const rawBank = biz.bankDetails || v.bankAccount || null;
    const bankAccountNumberMasked = rawBank
      ? rawBank.accountNumberMasked || this.maskAccountNumber(rawBank.accountNumber)
      : '';
    const bankStatusRaw = rawBank
      ? String(
        rawBank.verificationStatus || (rawBank.isVerified ? 'VERIFIED' : 'PENDING')
      ).toUpperCase()
      : 'PENDING';

    // Link masked bank account number to bank proof document if present
    if (bankProofDoc && !bankProofDoc.identificationNumberMasked && bankAccountNumberMasked) {
      bankProofDoc.identificationNumberMasked = bankAccountNumberMasked;
    }

    const slotDefinitions = [
      {
        type: 'AADHAAR_CARD',
        title: 'Aadhaar Card',
        applicable: true,
        doc: aadhaarDoc,
        identificationMasked: aadhaarMasked || null,
      },
      {
        type: 'PAN_CARD',
        title: 'PAN Card',
        applicable: true,
        doc: panDoc,
        identificationMasked: panMasked || null,
      },
      {
        type: gstStatus === 'APPLIED' ? 'GST_ACKNOWLEDGEMENT' : 'GST_CERTIFICATE',
        title:
          gstStatus === 'APPLIED'
            ? 'GST Application Acknowledgement'
            : 'GST Registration Certificate (REG-06)',
        applicable: gstApplicable,
        doc: gstDoc,
        identificationMasked:
          gstStatus === 'REGISTERED'
            ? resolvedGstin || null
            : gstStatus === 'APPLIED'
              ? gstApplicationNumber || null
              : null,
      },
      {
        type: msmeStatus === 'APPLIED' ? 'MSME_ACKNOWLEDGEMENT' : 'UDYAM_CERTIFICATE',
        title:
          msmeStatus === 'APPLIED'
            ? 'MSME / Udyam Application Acknowledgement'
            : 'MSME / Udyam Certificate',
        applicable: msmeApplicable,
        doc: msmeDoc,
        identificationMasked:
          msmeStatus === 'REGISTERED'
            ? resolvedUdyam || null
            : msmeStatus === 'APPLIED'
              ? msmeApplicationNumber || null
              : null,
      },
      {
        type: 'BUSINESS_REGISTRATION',
        title: 'Trade License / Incorporation Certificate',
        applicable: tradeApplicable,
        doc: tradeDoc,
        identificationMasked: null,
      },
      {
        type: 'CANCELLED_CHEQUE',
        title: 'Bank Passbook / Cancelled Cheque',
        applicable: true,
        doc: bankProofDoc,
        identificationMasked: bankAccountNumberMasked || null,
      },
    ];

    const slots = [
      ...slotDefinitions.map((slot) => {
        if (!slot.applicable) {
          return {
            type: slot.type,
            title: slot.title,
            applicable: false,
            isAdditionalDocument: false,
            isMandatory: false,
            status: 'NOT_APPLICABLE',
            verificationStatus: 'NOT_APPLICABLE',
            fileName: null,
            fileSize: null,
            mimeType: null,
            uploadedAt: null,
            docId: null,
            identificationMasked: slot.identificationMasked,
          };
        }
        return {
          type: slot.type,
          title: slot.title,
          applicable: true,
          isAdditionalDocument: false,
          isMandatory: true,
          status: slot.doc ? slot.doc.displayStatus : 'NOT_UPLOADED',
          verificationStatus: slot.doc ? slot.doc.verificationStatus : 'NOT_UPLOADED',
          fileName: slot.doc?.fileName || null,
          fileSize: slot.doc?.fileSize || null,
          mimeType: slot.doc?.mimeType || null,
          uploadedAt: slot.doc?.uploadedAt || null,
          docId: slot.doc?.id || null,
          identificationMasked: slot.identificationMasked,
        };
      }),
      ...activeNormalizedRequests.map((req: any) => ({
        type: `ADDITIONAL_${req.id}`,
        requestId: req.id,
        title: req.documentName,
        applicable: req.isMandatory !== false,
        isAdditionalDocument: true,
        isMandatory: req.isMandatory !== false,
        status: req.document ? req.displayStatus : 'NOT_UPLOADED',
        verificationStatus: req.document ? req.status : 'NOT_UPLOADED',
        fileName: req.document?.fileName || null,
        fileSize: req.document?.fileSize || null,
        mimeType: req.document?.mimeType || null,
        uploadedAt: req.document?.uploadedAt || null,
        docId: req.document?.id || null,
        identificationMasked: req.document?.identificationNumberMasked || null,
      })),
    ];

    const applicableSlots = slots.filter((s) => s.applicable);
    const verifiedRequiredCount = applicableSlots.filter(
      (s) => s.verificationStatus === 'VERIFIED'
    ).length;
    const uploadedRequiredCount = applicableSlots.filter(
      (s) => s.status !== 'NOT_UPLOADED'
    ).length;
    const pendingDocCount = applicableSlots.filter((s) =>
      ['PENDING', 'SUBMITTED', 'UNDER_REVIEW'].includes(String(s.verificationStatus || '').toUpperCase())
    ).length;
    const rejectedDocCount = applicableSlots.filter((s) =>
      ['REJECTED', 'RESUBMISSION_REQUIRED'].includes(String(s.verificationStatus || '').toUpperCase())
    ).length;
    const notUploadedCount = applicableSlots.filter(
      (s) => s.status === 'NOT_UPLOADED'
    ).length;
    const notApplicableCount = slots.filter((s) => !s.applicable && !s.isAdditionalDocument).length;
    const optionalRequestedCount = activeNormalizedRequests.filter((r: any) => r.isMandatory === false).length;
    const isFullyVerified =
      applicableSlots.length > 0 &&
      verifiedRequiredCount >= applicableSlots.length &&
      pendingDocCount === 0 &&
      rejectedDocCount === 0 &&
      notUploadedCount === 0;

    const maxDocUploadedMs = normalizedDocs.reduce(
      (max: number, d: any) => Math.max(max, new Date(d.uploadedAt || 0).getTime() || 0),
      0
    );
    const maxDocReviewedMs = normalizedDocs.reduce(
      (max: number, d: any) => Math.max(max, new Date(d.reviewedAt || 0).getTime() || 0),
      0
    );

    const lastDocumentUploadedAt =
      v.lastDocumentUploadedAt || (maxDocUploadedMs > 0 ? new Date(maxDocUploadedMs).toISOString() : null);
    const applicationSubmittedAt =
      v.latestKycSubmittedAt || v.submittedAt || v.resubmittedAt || null;
    const lastKycUpdatedMs = Math.max(
      maxDocUploadedMs,
      maxDocReviewedMs,
      applicationSubmittedAt ? new Date(applicationSubmittedAt).getTime() || 0 : 0,
      v.updatedAt ? new Date(v.updatedAt).getTime() || 0 : 0,
      v.createdAt ? new Date(v.createdAt).getTime() || 0 : 0
    );
    const lastKycUpdatedAt =
      lastKycUpdatedMs > 0 ? new Date(lastKycUpdatedMs).toISOString() : v.updatedAt || v.createdAt;

    const building = String(addr.building || reg.completeAddress || '').trim();
    const area = String(addr.area || reg.area || '').trim();
    const rawStreet = String(addr.street || '').trim();
    const street =
      rawStreet && (!area || rawStreet.toLowerCase() !== area.toLowerCase()) ? rawStreet : '';
    const district = String(addr.district || reg.district || '').trim();
    const city = String(addr.city || reg.city || v.city || '').trim();
    const state = String(addr.state || reg.state || v.state || '').trim();
    const pincode = String(addr.pincode || reg.pincode || '').trim();
    const country = String(addr.country || reg.country || 'India').trim() || 'India';

    const regionSeen = new Set<string>();
    const regionParts: string[] = [];
    for (const part of [city, district, state, pincode]) {
      const clean = String(part || '').trim().replace(/\s+/g, ' ');
      if (!clean) continue;
      const key = clean.toLowerCase();
      if (regionSeen.has(key)) continue;
      regionSeen.add(key);
      regionParts.push(clean);
    }

    const premiseSeen = new Set<string>();
    const premiseParts: string[] = [];
    for (const rawField of [building, street, area]) {
      for (const piece of String(rawField || '').split(',')) {
        const clean = piece.trim().replace(/\s+/g, ' ');
        if (!clean) continue;
        const key = clean.toLowerCase();
        if (premiseSeen.has(key) || regionSeen.has(key)) continue;
        premiseSeen.add(key);
        premiseParts.push(clean);
      }
    }

    const fullAddress = [...premiseParts, ...regionParts].join(', ');

    const bankAccount = rawBank
      ? {
        accountHolderName: rawBank.accountHolderName || '',
        bankName: rawBank.bankName || '',
        ifsc: rawBank.ifsc || rawBank.ifscCode || '',
        ifscCode: rawBank.ifscCode || rawBank.ifsc || '',
        accountType: rawBank.accountType || 'CURRENT',
        branch: rawBank.branch || '',
        isVerified: bankStatusRaw === 'VERIFIED',
        verificationStatus: bankStatusRaw,
        rejectionReason: rawBank.rejectionReason || undefined,
        reviewedAt: rawBank.reviewedAt || undefined,
        reviewedBy: rawBank.reviewedBy || undefined,
        accountNumberMasked: bankAccountNumberMasked,
        proofDocumentId: bankProofDoc?.id || rawBank.proofDocumentId || null,
        proofFileName: bankProofDoc?.fileName || rawBank.proofFileName || null,
        proofStatus: bankProofDoc?.displayStatus || (bankProofDoc ? bankProofDoc.verificationStatus : 'NOT_UPLOADED'),
      }
      : null;

    return {
      id: v.id,
      tenantId: v.tenantId || DEFAULT_TENANT_ID,
      applicationId: v.applicationId || '',
      businessName: biz.businessName || v.storeName || v.name || 'Vendor',
      storeName: v.storeName || biz.storeName || biz.businessName || v.name || 'Vendor',
      contactPerson: biz.contactPerson || v.name || '',
      name: v.name || biz.contactPerson || '',
      email: v.email || biz.email || '',
      phone: v.phone || biz.phone || '',
      gstStatus,
      gstin: resolvedGstin,
      gstApplicationNumber: gstStatus === 'APPLIED' ? gstApplicationNumber : '',
      msmeStatus,
      udyamNumber: resolvedUdyam,
      msmeApplicationNumber: msmeStatus === 'APPLIED' ? msmeApplicationNumber : '',
      panMasked,
      aadhaarMasked,
      identificationSummary: {
        panMasked: panMasked || null,
        panDocStatus: panDoc?.displayStatus || 'NOT_UPLOADED',
        aadhaarMasked: aadhaarMasked || null,
        aadhaarDocStatus: aadhaarDoc?.displayStatus || 'NOT_UPLOADED',
        gstStatus,
        gstin: resolvedGstin || null,
        gstApplicationNumber: gstStatus === 'APPLIED' ? gstApplicationNumber || null : null,
        gstDocStatus:
          gstStatus === 'NOT_REGISTERED'
            ? 'NOT_APPLICABLE'
            : gstDoc?.displayStatus || (gstStatus === 'APPLIED' ? 'NOT_APPLICABLE' : 'NOT_UPLOADED'),
        msmeStatus,
        udyamNumber: resolvedUdyam || null,
        msmeApplicationNumber: msmeStatus === 'APPLIED' ? msmeApplicationNumber || null : null,
        msmeDocStatus:
          msmeStatus === 'NOT_REGISTERED'
            ? 'NOT_APPLICABLE'
            : msmeDoc?.displayStatus || (msmeStatus === 'APPLIED' ? 'NOT_APPLICABLE' : 'NOT_UPLOADED'),
      },
      vendorType: biz.businessType || 'DISTRIBUTOR',
      businessRegistrationType: biz.businessRegistrationType || reg.businessRegistrationType || '',
      fullAddress,
      address: {
        building,
        street,
        area,
        city,
        district,
        state,
        pincode,
        country,
      },
      city,
      district,
      state,
      pincode,
      approvalStatus: status,
      status,
      isActive: status === 'APPROVED' || status === 'ACTIVE',
      isNewApplication: status === 'SUBMITTED',
      rejectionReason: v.rejectionReason,
      resubmissionReason: v.resubmissionReason,
      suspendedReason: v.suspendedReason,
      createdAt: v.createdAt,
      updatedAt: v.updatedAt,
      submittedAt: v.submittedAt || null,
      latestKycSubmittedAt: applicationSubmittedAt,
      applicationSubmittedAt,
      lastDocumentUploadedAt,
      lastKycUpdatedAt,
      kycSummary: {
        verifiedCount: verifiedRequiredCount,
        totalRequired: applicableSlots.length,
        totalApplicable: applicableSlots.length,
        uploadedCount: uploadedRequiredCount,
        pendingCount: pendingDocCount,
        rejectedCount: rejectedDocCount,
        notUploadedCount,
        notApplicableCount,
        optionalRequestedCount,
        isFullyVerified,
        slots,
      },
      documents: normalizedDocs,
      kycDocumentRequests: normalizedRequests,
      additionalDocumentRequests: normalizedRequests,
      bankAccount,
      fulfillmentRate: v.fulfillmentRate ?? 96,
      onTimeDispatchRate: v.onTimeDispatchRate ?? 95,
      commissionRate: v.commissionRate ?? 6,
      rating: v.rating ?? 4.5,
      approvedAt: v.approvedAt || null,
      approvedBy: v.approvedBy || null,
      auditLogs: Array.isArray(v.auditLogs) ? v.auditLogs : [],
    };
  }

  private sanitizeSensitiveValue(key: string, val: any, depth = 0): any {
    if (val === null || val === undefined) return val;
    if (depth > 5) return '[TRUNCATED]';
    const lowerKey = String(key || '').toLowerCase();
    if (/(password|passwd|secret|token|jwt|otp|pin|cvv|apikey|privatekey|authorization|signature|hash)/.test(lowerKey)) {
      return '[REDACTED]';
    }
    if (typeof val === 'string') {
      if (/(aadhaar|aadhar|pan|accountnumber|bankaccount|cardnumber|upi|mobile|phone)/.test(lowerKey)) {
        const clean = val.trim();
        if (clean.length <= 4) return 'XXXX';
        return `${'X'.repeat(Math.min(8, Math.max(2, clean.length - 4)))}${clean.slice(-4)}`;
      }
      // Redact inline Bearer tokens or OTP codes
      if (/^eyJ[a-zA-Z0-9_-]+\./.test(val.trim())) return '[REDACTED_JWT]';
      return val;
    }
    if (Array.isArray(val)) {
      return val.slice(0, 50).map((item, idx) => this.sanitizeSensitiveValue(String(idx), item, depth + 1));
    }
    if (typeof val === 'object') {
      const out: Record<string, any> = {};
      for (const [k, v] of Object.entries(val)) {
        out[k] = this.sanitizeSensitiveValue(k, v, depth + 1);
      }
      return out;
    }
    return val;
  }

  private inferLogSeverity(action: string, details = '', statusStr = ''): 'SUCCESS' | 'WARNING' | 'FAILED' {
    const a = String(action || '').toUpperCase();
    const s = String(statusStr || '').toUpperCase();
    const d = String(details || '').toLowerCase();
    if (
      s === 'FAILED' ||
      s === 'ERROR' ||
      a.includes('FAIL') ||
      a.includes('REJECT') ||
      a.includes('ERROR') ||
      a.includes('LOCKED') ||
      a.includes('BREACH')
    ) {
      return 'FAILED';
    }
    if (
      s === 'WARNING' ||
      a.includes('DEACTIVAT') ||
      a.includes('SUSPEND') ||
      a.includes('CANCEL') ||
      a.includes('LOW_STOCK') ||
      a.includes('OUT_OF_STOCK') ||
      a.includes('DELETE') ||
      a.includes('RESERV') ||
      d.includes('warning') ||
      d.includes('locked')
    ) {
      return 'WARNING';
    }
    return 'SUCCESS';
  }

  recordAuditLog(entry: Omit<CompanyAuditLogRecord, 'id' | 'createdAt'>): CompanyAuditLogRecord {
    const dedupKey = entry.dedupKey ? String(entry.dedupKey) : '';
    if (dedupKey) {
      const cutoff = Date.now() - 5 * 60 * 1000;
      const existing = this.auditLogs.find(
        (l) =>
          l.tenantId === entry.tenantId &&
          l.dedupKey === dedupKey &&
          new Date(l.createdAt || 0).getTime() >= cutoff
      );
      if (existing) return existing;
    }

    const cleanDetails = entry.details || entry.description || '';
    const severity = entry.severity || this.inferLogSeverity(entry.action, cleanDetails, entry.status || '');
    const recordId = `audit-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`;
    const record: CompanyAuditLogRecord = {
      id: recordId,
      activityId: entry.activityId || recordId,
      createdAt: new Date().toISOString(),
      ...entry,
      actorId: entry.actorId || entry.performedBy || 'system',
      actorName: entry.actorName || entry.performedBy || 'System',
      actorRole: entry.actorRole || entry.performedByRole || 'SYSTEM',
      ipAddress: entry.ipAddress || '127.0.0.1',
      details: cleanDetails,
      referenceId: entry.referenceId || entry.entityId,
      performedBy: entry.performedBy || entry.actorName || 'system',
      performedByRole: entry.performedByRole || entry.actorRole || 'SYSTEM',
      severity,
      status: entry.status || severity,
      reason: entry.reason || cleanDetails,
      previousValues: entry.previousValues ? this.sanitizeSensitiveValue('previousValues', entry.previousValues) : null,
      updatedValues: entry.updatedValues ? this.sanitizeSensitiveValue('updatedValues', entry.updatedValues) : null,
      metadata: entry.metadata ? this.sanitizeSensitiveValue('metadata', entry.metadata) : undefined,
    };
    this.auditLogs.unshift(record);
    if (this.auditLogs.length > 3000) this.auditLogs.length = 3000;
    void companyAdminPersistenceService.upsert(CompanyAuditLogModel, record);
    return record;
  }

  getTenantVendors(tenantId: string) {
    return Array.from(vendorRecords.values())
      .filter((v) => (v.tenantId || DEFAULT_TENANT_ID) === tenantId)
      .map((v) => this.normalizeVendor(v));
  }

  getTenantProducts(tenantId: string) {
    const tenantVendors = this.getTenantVendors(tenantId);
    const tenantVendorIds = new Set(tenantVendors.map((v) => v.id));
    const vendorMap = new Map(tenantVendors.map((v) => [v.id, v]));
    const vendorNameMap = new Map(tenantVendors.map((v) => [v.id, v.businessName]));
    const merged: any[] = [];
    const seenIds = new Set<string>();

    for (const vp of vendorProducts) {
      const anyVp = vp as any;
      const vpTenant = anyVp.tenantId || DEFAULT_TENANT_ID;
      if (vpTenant === tenantId || tenantVendorIds.has(vp.vendorId)) {
        const custProd = dbStore.products.find((cp) => cp.id === vp.id || cp.sku === vp.sku) as any;
        const totalStock = Math.max(0, Number(anyVp.stockCount ?? anyVp.stock ?? 0));
        const reservedStock = Math.max(0, Number(anyVp.reservedStock ?? 0));
        const availableStock = Math.max(0, totalStock - reservedStock);
        const lowStockThreshold = Number(vp.lowStockThreshold ?? 25);
        const stockHealth =
          availableStock <= 0
            ? 'OUT_OF_STOCK'
            : availableStock <= lowStockThreshold
              ? 'LOW_STOCK'
              : 'HEALTHY';
        const normalizedPrice = Number(anyVp.sellingPrice ?? vp.price ?? 0);
        const mrpNum = Number(anyVp.mrp ?? normalizedPrice);
        const vendorObj = vendorMap.get(vp.vendorId);
        const vendorActive =
          !vendorObj ||
          vendorObj.approvalStatus === 'APPROVED' ||
          (vendorObj.approvalStatus as string) === 'ACTIVE';
        const isSuspended = Boolean(anyVp.isSuspended);
        const approvalStatus = vp.approvalStatus || 'APPROVED';
        const categoryHierarchyActive = taxonomyService.isProductCategoryHierarchyActive(vp, vpTenant);
        const storefrontVisible =
          approvalStatus === 'APPROVED' &&
          vp.isActive !== false &&
          !isSuspended &&
          vendorActive &&
          categoryHierarchyActive;
        const submittedAt =
          anyVp.lastSubmittedAt || anyVp.submittedAt || vp.createdAt || vp.updatedAt;
        const hasPendingRevision =
          anyVp.revisionStatus === 'PENDING_APPROVAL' || Boolean(anyVp.hasPendingChanges);

        merged.push({
          ...vp,
          approvalStatus,
          stock: totalStock,
          stockCount: totalStock,
          totalStock,
          reservedStock,
          availableStock,
          stockHealth,
          mrp: mrpNum,
          sellingPrice: normalizedPrice,
          price: normalizedPrice,
          discount:
            anyVp.discount ??
            (mrpNum > normalizedPrice && mrpNum > 0
              ? Math.round(((mrpNum - normalizedPrice) / mrpNum) * 100)
              : 0),
          lowStockThreshold,
          tenantId: vpTenant,
          vendorName: vendorObj?.businessName || vendorObj?.storeName || vendorNameMap.get(vp.vendorId) || 'Apex Building Supplies',
          vendorBusinessName: vendorObj?.businessName || vendorObj?.storeName || vendorNameMap.get(vp.vendorId) || 'Apex Building Supplies',
          vendorStatus: vendorObj?.approvalStatus || 'APPROVED',
          submittedAt,
          lastSubmittedAt: anyVp.lastSubmittedAt || submittedAt,
          hasPendingRevision,
          revisionStatus: anyVp.revisionStatus,
          categoryHierarchyActive,
          rejectionHistory: Array.isArray(anyVp.rejectionHistory) ? anyVp.rejectionHistory : [],
          isSuspended,
          storefrontVisible,
          isVisibleOnStorefront: custProd
            ? storefrontVisible && availableStock > 0 && custProd.inStock !== false
            : false,
        });
        seenIds.add(vp.id);
      }
    }

    if (tenantId === DEFAULT_TENANT_ID) {
      for (const cp of dbStore.products) {
        const anyCp = cp as any;
        if (seenIds.has(cp.id) || merged.some((m) => m.sku === cp.sku)) continue;
        const totalStock = Math.max(0, Number(cp.stockCount ?? 0));
        const reservedStock = Math.max(0, Number(anyCp.reservedStock ?? 0));
        const availableStock = Math.max(0, totalStock - reservedStock);
        const lowStockThreshold = Number(anyCp.lowStockThreshold ?? 25);
        const stockHealth =
          availableStock <= 0
            ? 'OUT_OF_STOCK'
            : availableStock <= lowStockThreshold
              ? 'LOW_STOCK'
              : 'HEALTHY';
        const isSuspended = Boolean(anyCp.isSuspended);
        const approvalStatus = anyCp.approvalStatus || 'APPROVED';
        const categoryHierarchyActive = taxonomyService.isProductCategoryHierarchyActive(anyCp, tenantId);
        const storefrontVisible =
          approvalStatus === 'APPROVED' &&
          anyCp.isActive !== false &&
          !isSuspended &&
          categoryHierarchyActive;

        merged.push({
          id: cp.id,
          vendorId: anyCp.vendorId || DEFAULT_VENDOR_ID,
          tenantId: DEFAULT_TENANT_ID,
          vendorName: anyCp.vendorName || 'Apex Building Supplies',
          vendorStatus: 'APPROVED',
          name: cp.name,
          slug: cp.slug,
          sku: cp.sku,
          brand: cp.brand || 'Buildora',
          description: anyCp.description || '',
          categoryId: cp.categorySlug || 'cat-cement',
          categoryName: cp.category || 'Building Materials',
          mainCategoryName: anyCp.mainCategoryName,
          childCategoryName: anyCp.childCategoryName || cp.category,
          productTypeName: anyCp.productTypeName || cp.subcategory,
          unit: cp.unit || 'Unit',
          packSize: cp.packSize || 'Standard',
          mrp: cp.mrp,
          sellingPrice: cp.price,
          price: cp.price,
          discount: cp.discount ?? 0,
          gstRate: cp.gstRate || 18,
          stock: totalStock,
          stockCount: totalStock,
          totalStock,
          reservedStock,
          availableStock,
          stockHealth,
          lowStockThreshold,
          isActive: anyCp.isActive !== false && cp.inStock !== false,
          isSuspended,
          approvalStatus,
          storefrontVisible,
          isVisibleOnStorefront: storefrontVisible && availableStock > 0 && cp.inStock !== false,
          images: cp.images || [],
          specifications: cp.specifications || {},
          attributes: anyCp.attributes || [],
          bulkPricing: cp.bulkPricing || [],
          variants: cp.variants || [],
          createdAt: anyCp.createdAt || new Date().toISOString(),
          updatedAt: anyCp.updatedAt || new Date().toISOString(),
        });
      }
    }

    return merged;
  }

  getTenantProductDetail(tenantId: string, productId: string) {
    const allProducts = this.getTenantProducts(tenantId);
    const product = allProducts.find((p) => p.id === productId || p.sku === productId);
    if (!product) return null;

    const vendors = this.getTenantVendors(tenantId);
    const vendor = vendors.find((v) => v.id === product.vendorId) || null;
    const warehouses = this.getTenantWarehouses(tenantId);
    const whMap = new Map(warehouses.map((w: any) => [w.id, w]));
    const allocations = this.resolveProductWarehouseAllocations(product, warehouses);

    const warehouseBreakdown = allocations.map((alloc) => {
      const wh = whMap.get(alloc.warehouseId);
      return {
        warehouseId: alloc.warehouseId,
        warehouseCode: wh?.code || alloc.warehouseId.toUpperCase(),
        warehouseName:
          alloc.warehouseId === 'unassigned'
            ? 'Unassigned / In Transit'
            : wh?.name || alloc.warehouseId,
        city: wh?.city || '',
        pincode: wh?.pincode || '',
        isActive: wh ? wh.isActive !== false : true,
        quantity: alloc.physicalQty,
        reservedStock: alloc.reservedQty,
        availableStock: alloc.availableQty,
      };
    });

    const vendorBreakdown = allProducts
      .filter((p) => p.sku === product.sku || p.id === product.id)
      .map((p) => ({
        productId: p.id,
        vendorId: p.vendorId,
        vendorName: p.vendorName,
        vendorStatus: p.vendorStatus || 'APPROVED',
        totalStock: p.totalStock,
        reservedStock: p.reservedStock,
        availableStock: p.availableStock,
        sellingPrice: p.sellingPrice,
        approvalStatus: p.approvalStatus,
      }));

    const movements = this.getTenantStockMovements(tenantId).filter(
      (m: any) => m.productId === product.id || m.sku === product.sku
    );

    const approvalHistory: Array<{
      action: string;
      status: string;
      timestamp?: string;
      actor?: string;
      remarks?: string;
    }> = [];

    if (Array.isArray(product.versionHistory) && product.versionHistory.length > 0) {
      for (const vh of product.versionHistory) {
        approvalHistory.push({
          action: vh.action || 'UPDATED',
          status: vh.status || vh.action || product.approvalStatus,
          timestamp: vh.timestamp,
          actor: vh.actor,
          remarks: vh.notes || vh.reason,
        });
      }
      if (
        product.isSuspended &&
        approvalHistory[approvalHistory.length - 1]?.status !== 'SUSPENDED'
      ) {
        approvalHistory.push({
          action: 'SUSPENDED',
          status: 'SUSPENDED',
          timestamp: product.suspendedAt || product.updatedAt,
          actor: product.suspendedBy,
          remarks: product.suspendedReason || product.suspensionReason || 'Suspended by Company Admin',
        });
      }
    } else {
      if (product.createdAt) {
        approvalHistory.push({
          action: 'SUBMITTED',
          status: 'PENDING_APPROVAL',
          timestamp: product.createdAt,
          actor: product.vendorName,
        });
      }
      if (product.approvedAt) {
        approvalHistory.push({
          action: 'APPROVED',
          status: 'APPROVED',
          timestamp: product.approvedAt,
          actor: product.approvedBy,
          remarks: 'Approved for Customer Storefront',
        });
      }
      if (product.rejectedAt || product.rejectionReason) {
        approvalHistory.push({
          action: 'REJECTED',
          status: 'REJECTED',
          timestamp: product.rejectedAt || product.updatedAt,
          actor: product.rejectedBy,
          remarks: product.rejectionReason,
        });
      }
      if (product.resubmissionReason) {
        approvalHistory.push({
          action: 'CORRECTION_REQUESTED',
          status: 'RESUBMISSION_REQUIRED',
          timestamp: product.updatedAt,
          remarks: product.resubmissionReason,
        });
      }
      if (product.isSuspended || product.suspendedAt || product.suspendedReason || product.suspensionReason) {
        approvalHistory.push({
          action: 'SUSPENDED',
          status: 'SUSPENDED',
          timestamp: product.suspendedAt || product.updatedAt,
          actor: product.suspendedBy,
          remarks: product.suspendedReason || product.suspensionReason || 'Suspended by Company Admin',
        });
      }
    }

    return {
      product,
      vendor: vendor
        ? {
          id: vendor.id,
          businessName: vendor.businessName,
          storeName: vendor.storeName || vendor.businessName,
          email: vendor.email,
          phone: vendor.phone,
          city: vendor.city,
          state: vendor.state,
          approvalStatus: vendor.approvalStatus,
          isActive: vendor.isActive,
        }
        : {
          id: product.vendorId,
          businessName: product.vendorName,
          approvalStatus: product.vendorStatus || 'APPROVED',
        },
      stockOverview: {
        totalStock: product.totalStock,
        availableStock: product.availableStock,
        reservedStock: product.reservedStock,
        lowStockThreshold: product.lowStockThreshold,
        unit: product.unit,
        packSize: product.packSize,
        warehouseBreakdown,
        vendorBreakdown,
      },
      movements,
      approvalHistory,
    };
  }

  private isGenericPlaceholderCustomerName(rawName: any, customerId?: string, phone?: string): boolean {
    const trimmed = String(rawName || '').trim();
    if (!trimmed) return true;
    const lower = trimmed.toLowerCase().replace(/\s+/g, ' ');
    if (lower === 'customer' || lower === 'site customer' || lower === 'verified customer') {
      return true;
    }
    return !sanitizeCustomerName(trimmed, isCustomerSeedDemo(customerId, phone));
  }

  resolveOrderCustomerDisplayName(ord: any): string {
    const seedDemo = isCustomerSeedDemo(ord?.customerId, ord?.customerPhone);
    const directClean = sanitizeCustomerName(ord?.customerName, seedDemo);
    if (directClean && !this.isGenericPlaceholderCustomerName(directClean, ord?.customerId, ord?.customerPhone)) {
      return directClean;
    }
    if (ord?.customerId) {
      const cust = this.customers.get(String(ord.customerId));
      const profileClean = sanitizeCustomerName(cust?.name, seedDemo);
      if (profileClean) {
        return profileClean;
      }
    }
    const addrName = sanitizeCustomerName(ord?.deliveryAddress?.recipientName, seedDemo);
    return addrName || 'Customer';
  }

  async backfillHistoricalOrderCustomerNames(): Promise<{
    updatedOrders: number;
    updatedVendorOrders: number;
    unmappedOrderIds: string[];
  }> {
    let updatedOrders = 0;
    let updatedVendorOrders = 0;
    const unmappedOrderIds: string[] = [];

    const resolveFromProfileOnly = (ord: any): string | null => {
      if (!ord?.customerId) return null;
      const cust = this.customers.get(String(ord.customerId));
      if (!cust) return null;
      const seedDemo = isCustomerSeedDemo(cust.id, cust.phone);
      const profileName = sanitizeCustomerName(cust.name, seedDemo);
      return profileName || null;
    };

    for (const ord of dbStore.orders) {
      const anyOrd = ord as any;
      if (!this.isGenericPlaceholderCustomerName(anyOrd.customerName, anyOrd.customerId, anyOrd.customerPhone)) {
        continue;
      }
      const realName = resolveFromProfileOnly(anyOrd);
      if (realName) {
        anyOrd.customerName = realName;
        updatedOrders += 1;
        await platformPersistenceService.upsert(PlatformOrderModel, anyOrd, 'id', {
          throwOnError: false,
          retries: 1,
        });
      } else {
        unmappedOrderIds.push(anyOrd.orderNumber || anyOrd.id);
      }
    }

    for (const vo of vendorOrders) {
      const anyVo = vo as any;
      if (!this.isGenericPlaceholderCustomerName(anyVo.customerName, anyVo.customerId, anyVo.customerPhone)) {
        continue;
      }
      const realName = resolveFromProfileOnly(anyVo);
      if (realName) {
        anyVo.customerName = realName;
        updatedVendorOrders += 1;
      }
    }

    for (const extra of this.tenantOrders) {
      if (!this.isGenericPlaceholderCustomerName(extra.customerName, extra.customerId, extra.customerPhone)) {
        continue;
      }
      const realName = resolveFromProfileOnly(extra);
      if (realName) {
        extra.customerName = realName;
        updatedOrders += 1;
      } else {
        unmappedOrderIds.push(extra.orderNumber || extra.id);
      }
    }

    if (updatedOrders > 0 || updatedVendorOrders > 0) {
      this.logger.log(
        `Backfilled customerName on ${updatedOrders} orders and ${updatedVendorOrders} vendor orders (unmapped: ${unmappedOrderIds.length})`
      );
    }

    return { updatedOrders, updatedVendorOrders, unmappedOrderIds };
  }

  getTenantOrders(tenantId: string) {
    const results: any[] = [];
    const seen = new Set<string>();

    if (tenantId === DEFAULT_TENANT_ID) {
      for (const ord of dbStore.orders) {
        const anyOrd = ord as any;
        const addr = ord.deliveryAddress as any;
        const assignment = this.dispatchAssignments.get(ord.id);
        const mapped = {
          ...ord,
          tenantId: DEFAULT_TENANT_ID,
          totalAmount: anyOrd.totalAmount ?? ord.grandTotal ?? 0,
          customerName: this.resolveOrderCustomerDisplayName(anyOrd),
          customerPhone: anyOrd.customerPhone || addr?.mobile || '',
          deliveryAddress:
            typeof addr === 'string'
              ? addr
              : [addr?.building, addr?.street, addr?.area, addr?.city, addr?.pincode]
                .filter(Boolean)
                .join(', '),
          dispatchInfo: assignment || null,
        };
        results.push(mapped);
        seen.add(ord.id);
      }

      for (const vo of vendorOrders) {
        if (seen.has(vo.id) || results.some((r) => r.orderNumber === vo.orderNumber)) continue;
        const anyVo = vo as any;
        const addr = anyVo.deliveryAddress as any;
        const assignment = this.dispatchAssignments.get(vo.id);
        const computedTotal =
          anyVo.totalAmount ??
          anyVo.grandTotal ??
          (Number(anyVo.subtotal || 0) + Number(anyVo.gstTotal || 0));
        results.push({
          ...vo,
          tenantId: DEFAULT_TENANT_ID,
          totalAmount: Number(computedTotal || 0),
          customerName: this.resolveOrderCustomerDisplayName(anyVo),
          customerPhone: anyVo.customerPhone || addr?.mobile || '',
          paymentStatus: anyVo.paymentStatus || 'PAID',
          dispatchInfo: assignment || null,
        });
        seen.add(vo.id);
      }
    }

    for (const extra of this.tenantOrders) {
      if (extra.tenantId === tenantId && !seen.has(extra.id)) {
        results.push({
          ...extra,
          customerName: this.resolveOrderCustomerDisplayName(extra),
          dispatchInfo: this.dispatchAssignments.get(extra.id) || null,
        });
      }
    }

    return results.sort(
      (a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
    );
  }

  getTenantSettlements(tenantId: string) {
    const vendors = this.getTenantVendors(tenantId);
    const tenantVendorIds = new Set(vendors.map((v) => v.id));
    const vendorMap = new Map(vendors.map((v) => [v.id, v.businessName]));
    return vendorSettlements
      .filter((s) => tenantVendorIds.has(s.vendorId))
      .map((s) => {
        const anyS = s as any;
        return {
          ...s,
          tenantId,
          vendorName: vendorMap.get(s.vendorId) || 'Vendor',
          netAmount: Number(anyS.netAmount ?? anyS.netPayable ?? 0),
          grossRevenue: Number(anyS.grossRevenue ?? anyS.grossSales ?? 0),
        };
      });
  }

  getTenantReturns(tenantId: string) {
    const vendors = this.getTenantVendors(tenantId);
    const tenantVendorIds = new Set(vendors.map((v) => v.id));
    const vendorMap = new Map(vendors.map((v) => [v.id, v.businessName]));
    return vendorReturns
      .filter((r) => tenantVendorIds.has(r.vendorId))
      .map((r) => ({
        ...r,
        tenantId,
        vendorName: vendorMap.get(r.vendorId) || 'Vendor',
      }));
  }

  getTenantWarehouses(tenantId: string) {
    const vendors = this.getTenantVendors(tenantId);
    const tenantVendorIds = new Set(vendors.map((v) => v.id));
    return vendorWarehouses
      .filter((w: any) => {
        const wTenant = w.tenantId || DEFAULT_TENANT_ID;
        if (wTenant !== tenantId) return false;
        const explicitList = Array.isArray(w.assignedVendorIds) ? w.assignedVendorIds : [];
        if (explicitList.length > 0) {
          return explicitList.some((vid: string) => tenantVendorIds.has(vid)) || wTenant === tenantId;
        }
        return !w.vendorId || tenantVendorIds.has(w.vendorId) || wTenant === tenantId;
      })
      .map((w: any) => {
        const rawIds: string[] = Array.isArray(w.assignedVendorIds)
          ? w.assignedVendorIds
          : [w.vendorId || DEFAULT_VENDOR_ID];
        const assignedVendorIds = Array.from(
          new Set(rawIds.filter((vid) => Boolean(vid) && tenantVendorIds.has(vid)))
        );
        return {
          ...w,
          tenantId: w.tenantId || DEFAULT_TENANT_ID,
          code: w.code || String(w.id || '').toUpperCase(),
          country: w.country || 'India',
          district: w.district || w.city || 'Bengaluru',
          vendorId: assignedVendorIds[0] || w.vendorId || DEFAULT_VENDOR_ID,
          assignedVendorIds,
        };
      });
  }

  resolveProductWarehouseAllocations(product: any, tenantWarehouses: any[]) {
    const totalPhysical = Math.max(0, Number(product.totalStock ?? product.stockCount ?? product.stock ?? 0));
    const totalReserved = Math.max(0, Math.min(totalPhysical, Number(product.reservedStock ?? 0)));
    const whMap = new Map(tenantWarehouses.map((w: any) => [w.id, w]));

    const rawStocks: Record<string, number> =
      product.warehouseStocks && Object.keys(product.warehouseStocks).length > 0
        ? product.warehouseStocks
        : {};

    let entries = Object.entries(rawStocks)
      .map(([whId, qty]) => ({ warehouseId: whId, physicalQty: Math.max(0, Number(qty || 0)) }))
      .filter((e) => whMap.has(e.warehouseId) || e.physicalQty > 0);

    if (entries.length === 0) {
      const vendorWhs = tenantWarehouses.filter(
        (w: any) =>
          (Array.isArray(w.assignedVendorIds) && w.assignedVendorIds.includes(product.vendorId)) ||
          w.vendorId === product.vendorId
      );
      const primaryWh = vendorWhs.find((w: any) => w.isPrimary) || vendorWhs[0];
      entries = [{ warehouseId: primaryWh?.id || 'unassigned', physicalQty: totalPhysical }];
    } else {
      const sumWh = entries.reduce((s, e) => s + e.physicalQty, 0);
      if (sumWh !== totalPhysical && sumWh >= 0) {
        const diff = totalPhysical - sumWh;
        if (diff > 0) {
          entries[0].physicalQty += diff;
        }
      }
    }

    const explicitRes = (product.warehouseReservedStocks || {}) as Record<string, number>;
    const hasExplicitRes = Object.keys(explicitRes).length > 0;
    let remainingReserved = totalReserved;

    return entries.map((e, idx) => {
      let reservedQty = 0;
      if (hasExplicitRes && explicitRes[e.warehouseId] !== undefined) {
        reservedQty = Math.max(0, Math.min(e.physicalQty, Number(explicitRes[e.warehouseId] || 0)));
        remainingReserved = Math.max(0, remainingReserved - reservedQty);
      } else if (remainingReserved > 0) {
        reservedQty = idx === entries.length - 1
          ? Math.min(e.physicalQty, remainingReserved)
          : Math.min(e.physicalQty, remainingReserved);
        remainingReserved = Math.max(0, remainingReserved - reservedQty);
      }
      return {
        warehouseId: e.warehouseId,
        physicalQty: e.physicalQty,
        reservedQty,
        availableQty: Math.max(0, e.physicalQty - reservedQty),
      };
    });
  }

  getWarehouseDirectory(
    tenantId: string,
    filters?: {
      search?: string;
      vendorId?: string;
      city?: string;
      state?: string;
      status?: string;
      includeLegacy?: boolean;
    }
  ) {
    const warehouses = this.getTenantWarehouses(tenantId);
    const vendors = this.getTenantVendors(tenantId);
    const vendorMap = new Map(vendors.map((v) => [v.id, v]));

    const formatAddressParts = (w: any, rawV?: any, normV?: any) => {
      const vAddr = rawV?.businessInfo?.address || normV?.address || {};
      const reg = rawV?.registrationData || {};
      const streetLine =
        String(w.address || vAddr.building || vAddr.street || reg.completeAddress || '').trim();
      const areaLine = String(vAddr.area || vAddr.street || reg.area || '').trim();
      const city = String(w.city || vAddr.city || reg.city || '').trim();
      const district = String(w.district || vAddr.district || reg.district || '').trim();
      const state = String(w.state || vAddr.state || reg.state || '').trim();
      const pincode = String(w.pincode || vAddr.pincode || reg.pincode || '').trim();
      const country = String(w.country || vAddr.country || reg.country || 'India').trim() || 'India';
      const vendorBizFull = [
        vAddr.building || reg.completeAddress,
        vAddr.area || vAddr.street || reg.area,
        vAddr.city || reg.city,
        vAddr.state || reg.state,
        vAddr.pincode || reg.pincode,
      ]
        .filter(Boolean)
        .join(', ');
      const snapshot =
        String(w.addressSnapshot || '').trim() ||
        [streetLine, areaLine && areaLine !== streetLine ? areaLine : '', city, state, pincode]
          .filter(Boolean)
          .join(', ') ||
        vendorBizFull;

      return {
        address: streetLine || vendorBizFull || '—',
        addressSnapshot: snapshot || vendorBizFull || '—',
        city,
        district,
        state,
        pincode,
        country,
        vendorBusinessAddress: vendorBizFull || snapshot || '—',
      };
    };

    const vendorOwnedEntries: any[] = [];
    const flaggedLegacyWarehouses: any[] = [];

    for (const w of warehouses as any[]) {
      const ownerId = w.vendorId || (Array.isArray(w.assignedVendorIds) && w.assignedVendorIds.length === 1 ? w.assignedVendorIds[0] : '');
      const normV = ownerId ? vendorMap.get(ownerId) : undefined;
      const rawV = ownerId ? vendorRecords.get(ownerId) : undefined;
      const isVendorOwned =
        !w.needsManualReview &&
        w.ownershipType !== 'LEGACY_PLATFORM' &&
        Boolean(ownerId && (normV || rawV));

      if (!isVendorOwned) {
        flaggedLegacyWarehouses.push({
          id: w.id,
          code: w.code,
          name: w.warehouseName || w.name,
          city: w.city || '',
          state: w.state || '',
          pincode: w.pincode || '',
          ownershipType: 'LEGACY_PLATFORM',
          needsManualReview: true,
          status: 'FLAGGED_UNMATCHED',
          isActive: w.isActive !== false,
        });
        // Include broken vendorId relationships immediately so Admin can spot flagged records;
        // exclude unlinked platform seed hubs unless includeLegacy is explicitly enabled.
        if (ownerId === '' && !filters?.includeLegacy) continue;
      }

      const loc = formatAddressParts(w, rawV, normV);
      const isActive = w.isActive !== false && w.status !== 'INACTIVE';
      const warehouseName = String(w.warehouseName || w.name || '').trim() || 'Vendor Dispatch Hub';
      const vendorName = isVendorOwned
        ? rawV?.businessInfo?.businessName ||
        normV?.businessName ||
        rawV?.storeName ||
        normV?.storeName ||
        'Vendor information unavailable'
        : 'Vendor information unavailable';

      vendorOwnedEntries.push({
        ...w,
        id: w.id,
        warehouseId: w.id,
        tenantId: w.tenantId || tenantId,
        vendorId: ownerId || undefined,
        name: warehouseName,
        warehouseName,
        vendorName,
        vendorStoreName: isVendorOwned ? rawV?.storeName || normV?.storeName || '' : '',
        vendorApplicationId: isVendorOwned ? rawV?.applicationId || (normV as any)?.applicationId || '' : '',
        vendorStatus: isVendorOwned ? rawV?.status || normV?.approvalStatus || '' : 'UNLINKED',
        vendorEmail: isVendorOwned ? rawV?.email || normV?.email || '' : '',
        vendorPhone: isVendorOwned ? rawV?.phone || normV?.phone || '' : '',
        vendorContactName: isVendorOwned
          ? rawV?.name || rawV?.businessInfo?.contactPerson || normV?.contactPerson || ''
          : '',
        vendorBusinessAddress: isVendorOwned ? loc.vendorBusinessAddress : 'Vendor information unavailable',
        locationSource: w.locationSource || 'registeredBusinessAddress',
        ownershipType: isVendorOwned ? 'VENDOR_OWNED' : 'LEGACY_PLATFORM',
        ownershipMissing: !isVendorOwned,
        needsManualReview: !isVendorOwned,
        flagReason: !isVendorOwned
          ? ownerId
            ? `Referenced vendorId "${ownerId}" was not found in vendor records — flagged for data review`
            : 'Missing vendorId ownership relationship — flagged for data review'
          : undefined,
        address: loc.address,
        addressSnapshot: loc.addressSnapshot,
        city: loc.city,
        district: loc.district || undefined,
        state: loc.state,
        pincode: loc.pincode,
        country: loc.country,
        latitude: w.latitude ?? w.lat ?? rawV?.businessInfo?.address?.lat ?? (rawV?.businessInfo?.address as any)?.latitude,
        longitude: w.longitude ?? w.lng ?? rawV?.businessInfo?.address?.lng ?? (rawV?.businessInfo?.address as any)?.longitude,
        registrationDate: w.createdAt || rawV?.submittedAt || rawV?.createdAt || w.updatedAt || null,
        createdAt: w.createdAt || rawV?.submittedAt || rawV?.createdAt || null,
        updatedAt: w.updatedAt || null,
        isPrimary: Boolean(w.isPrimary),
        isActive,
        status: !isVendorOwned ? 'FLAGGED_UNMATCHED' : isActive ? 'ACTIVE' : 'INACTIVE',
        assignedVendors: ownerId && (normV || rawV) ? [{ id: ownerId, businessName: vendorName, email: rawV?.email || normV?.email || '', phone: rawV?.phone || normV?.phone || '', approvalStatus: rawV?.status || 'APPROVED' }] : [],
        assignedVendorCount: ownerId && (normV || rawV) ? 1 : 0,
      });
    }

    // Compute per-vendor total warehouse counts across all tenant warehouses
    const vendorTotalsMap = new Map<string, { total: number; active: number; inactive: number }>();
    for (const entry of vendorOwnedEntries) {
      if (!entry.vendorId || entry.ownershipMissing) continue;
      const cur = vendorTotalsMap.get(entry.vendorId) || { total: 0, active: 0, inactive: 0 };
      cur.total += 1;
      if (entry.isActive !== false) cur.active += 1;
      else cur.inactive += 1;
      vendorTotalsMap.set(entry.vendorId, cur);
    }
    for (const entry of vendorOwnedEntries) {
      const counts = entry.vendorId ? vendorTotalsMap.get(entry.vendorId) : undefined;
      entry.vendorTotalWarehouses = counts?.total ?? 0;
    }

    const cities = Array.from(new Set(vendorOwnedEntries.map((w) => w.city).filter(Boolean))).sort();
    const states = Array.from(new Set(vendorOwnedEntries.map((w) => w.state).filter(Boolean))).sort();
    const directoryVendors = Array.from(
      new Map(
        vendorOwnedEntries
          .filter((w) => w.vendorId && !w.ownershipMissing)
          .map((w) => [
            w.vendorId,
            {
              id: w.vendorId,
              businessName: w.vendorName,
              storeName: w.vendorStoreName,
              applicationId: w.vendorApplicationId,
              warehouseCount: vendorTotalsMap.get(w.vendorId)?.total ?? 1,
            },
          ])
      ).values()
    ).sort((a, b) => String(a.businessName).localeCompare(String(b.businessName)));

    const overallTotalWarehouses = vendorOwnedEntries.length;
    const overallActiveWarehouses = vendorOwnedEntries.filter((w) => w.isActive !== false).length;
    const overallInactiveWarehouses = overallTotalWarehouses - overallActiveWarehouses;
    const overallTotalVendors = directoryVendors.length;

    let enriched = [...vendorOwnedEntries];
    const vendorAssignedCount = filters?.vendorId && filters.vendorId !== 'ALL'
      ? enriched.filter((w) => w.vendorId === filters.vendorId).length
      : enriched.length;

    if (filters?.search && filters.search.trim()) {
      const q = filters.search.trim().toLowerCase();
      enriched = enriched.filter(
        (w) =>
          String(w.warehouseName || w.name || '').toLowerCase().includes(q) ||
          String(w.vendorName || '').toLowerCase().includes(q) ||
          String(w.vendorStoreName || '').toLowerCase().includes(q) ||
          String(w.vendorId || '').toLowerCase().includes(q) ||
          String(w.vendorApplicationId || '').toLowerCase().includes(q) ||
          String(w.vendorEmail || '').toLowerCase().includes(q) ||
          String(w.vendorPhone || '').toLowerCase().includes(q) ||
          String(w.code || '').toLowerCase().includes(q) ||
          String(w.id || '').toLowerCase().includes(q) ||
          String(w.city || '').toLowerCase().includes(q) ||
          String(w.state || '').toLowerCase().includes(q) ||
          String(w.pincode || '').toLowerCase().includes(q) ||
          String(w.addressSnapshot || w.address || '').toLowerCase().includes(q)
      );
    }
    if (filters?.vendorId && filters.vendorId !== 'ALL') {
      enriched = enriched.filter((w) => w.vendorId === filters.vendorId);
    }
    if (filters?.city && filters.city !== 'ALL') {
      enriched = enriched.filter((w) => String(w.city || '').toLowerCase() === filters.city!.toLowerCase());
    }
    if (filters?.state && filters.state !== 'ALL') {
      enriched = enriched.filter((w) => String(w.state || '').toLowerCase() === filters.state!.toLowerCase());
    }
    if (filters?.status && filters.status !== 'ALL') {
      const wantActive = filters.status === 'ACTIVE';
      enriched = enriched.filter((w) => (w.isActive !== false) === wantActive);
    }

    // Matching summary counts update dynamically when search or filters are applied
    const matchingActive = enriched.filter((w) => w.isActive !== false).length;
    const matchingInactive = enriched.length - matchingActive;
    const matchingVendorsSet = new Set(
      enriched.filter((w) => w.vendorId && !w.ownershipMissing).map((w) => w.vendorId)
    );
    const matchingFlagged = enriched.filter((w) => w.needsManualReview).length;

    // Build vendor-grouped view payload from matched records without duplicating items
    const groupMap = new Map<string, any>();
    for (const w of enriched) {
      const gKey = w.vendorId && !w.ownershipMissing ? w.vendorId : '__UNLINKED__';
      let grp = groupMap.get(gKey);
      if (!grp) {
        grp = {
          vendorId: w.vendorId || null,
          vendorName: w.vendorName,
          vendorEmail: w.vendorEmail || '',
          vendorPhone: w.vendorPhone || '',
          ownershipMissing: Boolean(w.ownershipMissing),
          totalWarehouses: 0,
          activeWarehouses: 0,
          inactiveWarehouses: 0,
          warehouses: [],
        };
        groupMap.set(gKey, grp);
      }
      grp.totalWarehouses += 1;
      if (w.isActive !== false) grp.activeWarehouses += 1;
      else grp.inactiveWarehouses += 1;
      grp.warehouses.push(w);
    }
    const vendorGroups = Array.from(groupMap.values()).sort((a, b) =>
      String(a.vendorName).localeCompare(String(b.vendorName))
    );

    return {
      warehouses: enriched,
      vendorGroups,
      cities,
      states,
      vendors: directoryVendors,
      vendorAssignedCount,
      flaggedLegacyCount: matchingFlagged,
      flaggedLegacyWarehouses,
      summary: {
        totalWarehouses: enriched.length,
        activeWarehouses: matchingActive,
        inactiveWarehouses: matchingInactive,
        totalVendorsRepresented: matchingVendorsSet.size,
        matchingFlaggedCount: matchingFlagged,
        flaggedLegacyCount: flaggedLegacyWarehouses.length,
        overallTotalWarehouses,
        overallActiveWarehouses,
        overallInactiveWarehouses,
        overallTotalVendors,
      },
    };
  }

  getWarehouseDetail(
    tenantId: string,
    warehouseId: string,
    filters?: { filter?: string; search?: string; vendorId?: string }
  ) {
    const dir = this.getWarehouseDirectory(tenantId, { includeLegacy: true });
    const warehouse = dir.warehouses.find(
      (w: any) => w.id === warehouseId || String(w.code || '').toLowerCase() === warehouseId.toLowerCase()
    );
    if (!warehouse) return null;

    const allProducts = this.getTenantProducts(tenantId);
    const tenantWarehouses = this.getTenantWarehouses(tenantId);
    const vendors = this.getTenantVendors(tenantId);
    const vendorMap = new Map(vendors.map((v) => [v.id, v]));

    const rawWarehouseItems: any[] = [];
    for (const p of allProducts) {
      const allocations = this.resolveProductWarehouseAllocations(p, tenantWarehouses);
      const match = allocations.find((a) => a.warehouseId === warehouse.id);
      if (!match) continue;
      const health =
        match.availableQty <= 0
          ? 'OUT_OF_STOCK'
          : match.availableQty <= Number(p.lowStockThreshold || 25)
            ? 'LOW_STOCK'
            : 'HEALTHY';
      rawWarehouseItems.push({
        id: p.id,
        productId: p.id,
        name: p.name,
        sku: p.sku,
        brand: p.brand,
        vendorId: p.vendorId,
        vendorName: p.vendorName,
        unit: p.unit,
        packSize: p.packSize,
        sellingPrice: p.sellingPrice,
        lowStockThreshold: p.lowStockThreshold,
        totalStock: match.physicalQty,
        availableStock: match.availableQty,
        reservedStock: match.reservedQty,
        valuation: match.availableQty * Number(p.sellingPrice || 0),
        stockHealth: health,
        approvalStatus: p.approvalStatus,
      });
    }

    const kpis = {
      totalSkus: rawWarehouseItems.length,
      totalPhysicalUnits: rawWarehouseItems.reduce((s, i) => s + i.totalStock, 0),
      totalAvailableUnits: rawWarehouseItems.reduce((s, i) => s + i.availableStock, 0),
      reservedUnits: rawWarehouseItems.reduce((s, i) => s + i.reservedStock, 0),
      lowStockProducts: rawWarehouseItems.filter((i) => i.stockHealth === 'LOW_STOCK').length,
      outOfStockProducts: rawWarehouseItems.filter((i) => i.stockHealth === 'OUT_OF_STOCK').length,
      totalValuation: rawWarehouseItems.reduce((s, i) => s + i.valuation, 0),
    };

    const assignedVendors = (warehouse.assignedVendors || []).map((av: any) => {
      const v = vendorMap.get(av.id);
      const vItems = rawWarehouseItems.filter((i) => i.vendorId === av.id);
      return {
        id: av.id,
        businessName: v?.businessName || av.businessName || av.id,
        email: v?.email || av.email || '',
        phone: v?.phone || av.phone || '',
        gstin: v?.gstin || '',
        approvalStatus: v?.approvalStatus || av.approvalStatus || 'APPROVED',
        productCount: vItems.length,
        availableStock: vItems.reduce((s, i) => s + i.availableStock, 0),
        reservedStock: vItems.reduce((s, i) => s + i.reservedStock, 0),
      };
    });

    let items = [...rawWarehouseItems];
    if (filters?.filter === 'LOW_STOCK') {
      items = items.filter((i) => i.stockHealth === 'LOW_STOCK');
    } else if (filters?.filter === 'OUT_OF_STOCK') {
      items = items.filter((i) => i.stockHealth === 'OUT_OF_STOCK');
    } else if (filters?.filter === 'RESERVED') {
      items = items.filter((i) => i.reservedStock > 0);
    }
    if (filters?.vendorId && filters.vendorId !== 'ALL') {
      items = items.filter((i) => i.vendorId === filters.vendorId);
    }
    if (filters?.search && filters.search.trim()) {
      const q = filters.search.trim().toLowerCase();
      items = items.filter(
        (i) =>
          String(i.name || '').toLowerCase().includes(q) ||
          String(i.sku || '').toLowerCase().includes(q) ||
          String(i.vendorName || '').toLowerCase().includes(q)
      );
    }

    return {
      warehouse,
      vendorDetails: {
        id: warehouse.vendorId || null,
        businessName: warehouse.vendorName,
        storeName: warehouse.vendorStoreName,
        applicationId: warehouse.vendorApplicationId,
        registrationStatus: warehouse.vendorStatus,
        contactPerson: warehouse.vendorContactName,
        email: warehouse.vendorEmail,
        phone: warehouse.vendorPhone,
        registeredBusinessAddress: warehouse.vendorBusinessAddress,
      },
      pickupLocation: {
        address: warehouse.address,
        addressSnapshot: warehouse.addressSnapshot,
        pincode: warehouse.pincode,
        city: warehouse.city,
        district: warehouse.district,
        state: warehouse.state,
        country: warehouse.country || 'India',
        latitude: warehouse.latitude,
        longitude: warehouse.longitude,
        locationSource: warehouse.locationSource || 'registeredBusinessAddress',
      },
      ownershipNotice:
        warehouse.ownershipType === 'LEGACY_PLATFORM'
          ? 'Unmatched legacy platform hub preserved for manual audit. No vendor ownership claimed.'
          : 'This warehouse is registered and operated by the vendor. BUILDORA 60 does not own or manage inventory at this location.',
      assignedVendors,
      kpis,
      items,
      tabCounts: {
        ALL: rawWarehouseItems.length,
        LOW_STOCK: kpis.lowStockProducts,
        OUT_OF_STOCK: kpis.outOfStockProducts,
        RESERVED: rawWarehouseItems.filter((i) => i.reservedStock > 0).length,
      },
    };
  }

  private mapMovementToUnified(m: any): {
    module: string;
    category: string;
    action: string;
    activityType: string;
    severity: 'SUCCESS' | 'WARNING' | 'FAILED';
  } {
    const t = String(m.type || 'ADJUSTMENT').toUpperCase();
    const reason = String(m.reason || '').toLowerCase();
    const qtyDelta = Number(m.quantityDelta || 0);
    if (t === 'TRANSFER' || reason.includes('transfer')) {
      return {
        module: 'WAREHOUSE',
        category: 'STOCK_TRANSFERS',
        action: 'STOCK_TRANSFER',
        activityType: `Stock Transferred — ${m.productName || m.sku || 'Product'} (${qtyDelta > 0 ? `+${qtyDelta}` : qtyDelta} units)`,
        severity: 'SUCCESS',
      };
    }
    if (reason.includes('reserved')) {
      return {
        module: 'INVENTORY',
        category: 'STOCK_RESERVATIONS',
        action: reason.includes('release') ? 'STOCK_RELEASED' : 'STOCK_RESERVED',
        activityType: `${reason.includes('release') ? 'Reservation Released' : 'Stock Reserved'} — ${m.productName || m.sku || 'Product'}`,
        severity: reason.includes('release') ? 'SUCCESS' : 'WARNING',
      };
    }
    if (reason.includes('committed') || reason.includes('payment verification')) {
      return {
        module: 'PAYMENTS',
        category: 'PAYMENT_COMMITMENTS',
        action: 'PAYMENT_STOCK_COMMITTED',
        activityType: `Payment Verified Stock Commitment — ${m.productName || m.sku || 'Product'}`,
        severity: 'SUCCESS',
      };
    }
    if (t === 'RETURN' || reason.includes('cancel') || reason.includes('restock') || reason.includes('return')) {
      return {
        module: 'ORDERS',
        category: 'RETURNS_RESTOCKING',
        action: 'ORDER_RETURN_RESTOCKED',
        activityType: `Return / Cancellation Restock — ${m.productName || m.sku || 'Product'} (+${Math.abs(qtyDelta)} units)`,
        severity: 'SUCCESS',
      };
    }
    if (t === 'DISPATCH' || (t === 'OUTWARD' && (reason.includes('order #') || reason.includes('dispatch')))) {
      return {
        module: 'DELIVERY',
        category: 'ORDER_DISPATCH_DEDUCTIONS',
        action: 'ORDER_DISPATCH_DEDUCTION',
        activityType: `Order Dispatch Deduction — ${m.productName || m.sku || 'Product'} (${qtyDelta} units)`,
        severity: 'SUCCESS',
      };
    }
    const labelPrefix = qtyDelta > 0 ? 'Stock Added' : qtyDelta < 0 ? 'Stock Reduced' : 'Stock Adjusted';
    return {
      module: 'INVENTORY',
      category: 'INVENTORY_ADJUSTMENTS',
      action: qtyDelta > 0 ? 'STOCK_ADDED' : qtyDelta < 0 ? 'STOCK_REDUCED' : 'STOCK_ADJUSTED',
      activityType: `${labelPrefix} — ${m.productName || m.sku || 'Product'} (${qtyDelta > 0 ? `+${qtyDelta}` : qtyDelta} units)`,
      severity: Number(m.quantityAfter || 0) <= 0 ? 'WARNING' : 'SUCCESS',
    };
  }

  private mapAuditToUnified(l: CompanyAuditLogRecord): {
    module: string;
    category: string;
    activityType: string;
    actorType: 'ADMIN' | 'SYSTEM' | 'VENDOR' | 'DELIVERY' | 'CUSTOMER';
    severity: 'SUCCESS' | 'WARNING' | 'FAILED';
  } {
    const action = String(l.action || '').toUpperCase();
    const rawMod = String(l.module || '').toUpperCase();
    const role = String(l.performedByRole || l.actorRole || '').toUpperCase();

    let actorType: 'ADMIN' | 'SYSTEM' | 'VENDOR' | 'DELIVERY' | 'CUSTOMER' = 'ADMIN';
    if (role === 'SYSTEM' || l.actorId === 'system') actorType = 'SYSTEM';
    else if (role === 'VENDOR') actorType = 'VENDOR';
    else if (role === 'DELIVERY' || role === 'DELIVERY_PARTNER') actorType = 'DELIVERY';
    else if (role === 'CUSTOMER') actorType = 'CUSTOMER';

    const severity = l.severity || this.inferLogSeverity(l.action, l.details, l.status || '');
    const readableAction = action
      .split('_')
      .map((w) => (w ? w[0] + w.slice(1).toLowerCase() : ''))
      .join(' ');

    if (action.includes('WAREHOUSE') || rawMod === 'WAREHOUSES') {
      return { module: 'WAREHOUSE', category: 'WAREHOUSE_ACTIVITIES', activityType: readableAction, actorType, severity };
    }
    if (action.includes('TRANSFER')) {
      return { module: 'WAREHOUSE', category: 'STOCK_TRANSFERS', activityType: readableAction, actorType, severity };
    }
    if (action.includes('KYC') || action.includes('DOCUMENT') || action.includes('BANK_VERIF') || rawMod === 'VENDORS' || action.includes('VENDOR')) {
      return {
        module: 'VENDORS',
        category: action.includes('KYC') || action.includes('DOCUMENT') || action.includes('BANK') ? 'KYC_ACTIVITIES' : 'VENDOR_ACTIVITIES',
        activityType: readableAction,
        actorType,
        severity,
      };
    }
    if (rawMod === 'ORDERS' || action.includes('ORDER') || action.includes('QUOTATION') || action.includes('RETURN')) {
      return { module: 'ORDERS', category: 'ORDER_DISPATCH_DEDUCTIONS', activityType: readableAction, actorType, severity };
    }
    if (rawMod === 'DELIVERY' || action.includes('DISPATCH') || action.includes('SHIPMENT')) {
      return { module: 'DELIVERY', category: 'ORDER_DISPATCH_DEDUCTIONS', activityType: readableAction, actorType, severity };
    }
    if (rawMod === 'FINANCE' || rawMod === 'PAYMENTS' || action.includes('PAYMENT') || action.includes('REFUND') || action.includes('SETTLEMENT')) {
      return { module: 'PAYMENTS', category: 'PAYMENT_COMMITMENTS', activityType: readableAction, actorType, severity };
    }
    if (rawMod === 'CUSTOMERS' || action.includes('CUSTOMER')) {
      return { module: 'CUSTOMERS', category: 'ADMIN_ACTIONS', activityType: readableAction, actorType, severity };
    }
    if (rawMod === 'INVENTORY' || action.includes('STOCK')) {
      return { module: 'INVENTORY', category: 'INVENTORY_ADJUSTMENTS', activityType: readableAction, actorType, severity };
    }
    if (
      rawMod === 'CATALOG' ||
      rawMod === 'PRODUCTS' ||
      rawMod === 'PRICING' ||
      action.includes('PRODUCT') ||
      action.includes('CATEGORY') ||
      action.includes('NAVIGATION') ||
      action.includes('FILTER') ||
      action.includes('LAUNCH') ||
      action.includes('COUPON') ||
      action.includes('PROMOTION')
    ) {
      return {
        module: 'PRODUCTS',
        category: action.includes('APPROVED') || action.includes('REJECTED') ? 'PRODUCT_APPROVALS' : 'PRODUCT_ACTIVITIES',
        activityType: readableAction,
        actorType,
        severity,
      };
    }
    if (actorType === 'SYSTEM' || rawMod === 'SYSTEM') {
      return { module: 'SYSTEM', category: 'OTHER_OPERATIONS', activityType: readableAction, actorType: 'SYSTEM', severity };
    }
    return { module: 'ADMINISTRATION', category: 'ADMIN_ACTIONS', activityType: readableAction, actorType, severity };
  }

  getGlobalLogs(
    tenantId: string,
    filters?: {
      module?: string;
      category?: string;
      activityType?: string;
      warehouseId?: string;
      vendorId?: string;
      productSearch?: string;
      performedBy?: string;
      severity?: string;
      status?: string;
      from?: string;
      to?: string;
      search?: string;
      sortBy?: string;
      sortDir?: 'asc' | 'desc';
      page?: number;
      limit?: number;
    }
  ) {
    const vendors = this.getTenantVendors(tenantId);
    const vendorMap = new Map(vendors.map((v) => [v.id, v.businessName]));
    const tenantVendorIds = new Set(vendors.map((v) => v.id));
    const warehouses = this.getTenantWarehouses(tenantId);
    const whMap = new Map(warehouses.map((w: any) => [w.id, w.name]));
    const products = this.getTenantProducts(tenantId);
    const prodMap = new Map(products.map((p) => [p.id, p]));

    const entries: any[] = [];
    const movements = this.getTenantStockMovements(tenantId);

    // 1. Stock & Warehouse Movements
    for (const m of movements) {
      const mapped = this.mapMovementToUnified(m);
      const refStr = String(m.referenceNumber || m.id || '');
      const orderId =
        m.orderNumber ||
        m.orderId ||
        (/^(BLD|ORD)-/i.test(refStr) ? refStr : undefined);
      const perf = m.performedBy || 'Inventory Engine';
      const isSystemActor = /engine|system|sync|checkout|gateway|auto/i.test(perf);
      entries.push({
        id: `mov-${m.id}`,
        activityId: `mov-${m.id}`,
        tenantId,
        source: 'STOCK_MOVEMENT',
        module: mapped.module,
        category: mapped.category,
        action: mapped.action,
        activityType: mapped.activityType,
        description: m.reason || mapped.activityType,
        reason: m.reason || '',
        entityType: mapped.module === 'WAREHOUSE' ? 'Warehouse' : 'Product',
        entityId: m.productId || m.warehouseId || refStr,
        entityLabel: m.productName || m.sku || m.warehouseName || refStr,
        productId: m.productId || null,
        productName: m.productName || null,
        sku: m.sku || null,
        referenceId: refStr,
        orderId: orderId || null,
        warehouseId: m.warehouseId || null,
        warehouseName: m.warehouseName || (m.warehouseId ? whMap.get(m.warehouseId) : null) || '—',
        vendorId: m.vendorId || null,
        vendorName: m.vendorName || (m.vendorId ? vendorMap.get(m.vendorId) : null) || '—',
        previousValues: m.quantityBefore !== undefined && m.quantityBefore !== null ? { stock: m.quantityBefore } : null,
        updatedValues: m.quantityAfter !== undefined && m.quantityAfter !== null ? { stock: m.quantityAfter, delta: m.quantityDelta } : null,
        previousQuantity: m.quantityBefore ?? null,
        quantityDelta: m.quantityDelta ?? null,
        updatedQuantity: m.quantityAfter ?? null,
        performedBy: perf,
        performedByRole: isSystemActor ? 'SYSTEM' : perf.includes('@') ? 'ADMIN' : 'VENDOR',
        actorType: isSystemActor ? 'SYSTEM' : perf.includes('@') ? 'ADMIN' : 'VENDOR',
        severity: mapped.severity,
        status: mapped.severity,
        ipAddress: null,
        createdAt: m.createdAt,
        metadata: this.sanitizeSensitiveValue('movement', m),
      });
    }

    // Track admin order overrides so timeline entries do not duplicate them
    const adminOrderOverrideKeys = new Set<string>();

    // 2. Company Admin Audit Logs (Products, Catalog Config, Vendors, KYC, Warehouses, Customers, Pricing, Auth, Team/Settings)
    for (const l of this.auditLogs.filter((a) => a.tenantId === tenantId)) {
      if (l.action === 'STOCK_ADJUSTED') continue;
      if (l.action === 'ORDER_STATUS_UPDATED') {
        adminOrderOverrideKeys.add(`${l.entityId}:${String(l.createdAt || '').slice(0, 16)}`);
      }
      const mapped = this.mapAuditToUnified(l);
      const isWh = l.entityType === 'Warehouse';
      const isVendor = l.entityType === 'Vendor';
      const isProd = l.entityType === 'Product';
      const isOrder = l.entityType === 'Order';
      const prod = isProd ? prodMap.get(l.entityId) : undefined;
      const relatedVendor = isVendor ? vendorMap.get(l.entityId) : prod?.vendorName;
      const entityLabel =
        prod?.name ||
        (isWh ? whMap.get(l.entityId) || l.entityId : null) ||
        (isVendor ? vendorMap.get(l.entityId) || l.entityId : null) ||
        (l.entityId || l.entityType);

      const actorDisplay = l.performedBy || l.actorName || 'Admin';
      const roleDisplay = l.performedByRole || l.actorRole || 'ADMIN';

      entries.push({
        id: `aud-${l.id}`,
        activityId: l.activityId || `aud-${l.id}`,
        tenantId,
        source: 'AUDIT_LOG',
        module: mapped.module,
        category: mapped.category,
        action: l.action,
        activityType: `${mapped.activityType}${entityLabel && entityLabel !== l.entityType ? ` — ${entityLabel}` : ''}`,
        description: l.details,
        reason: l.reason || l.details,
        entityType: l.entityType,
        entityId: l.entityId,
        entityLabel,
        productId: isProd ? l.entityId : null,
        productName: prod?.name || null,
        sku: prod?.sku || null,
        referenceId: l.referenceId || l.entityId || l.id,
        orderId: isOrder ? l.entityId : null,
        warehouseId: isWh ? l.entityId : null,
        warehouseName: isWh ? whMap.get(l.entityId) || l.entityId : '—',
        vendorId: isVendor ? l.entityId : prod?.vendorId || null,
        vendorName: relatedVendor || '—',
        previousValues: l.previousValues ? this.sanitizeSensitiveValue('previousValues', l.previousValues) : null,
        updatedValues: l.updatedValues ? this.sanitizeSensitiveValue('updatedValues', l.updatedValues) : null,
        previousQuantity: null,
        quantityDelta: null,
        updatedQuantity: null,
        performedBy: actorDisplay,
        performedByRole: roleDisplay,
        actorType: mapped.actorType,
        severity: mapped.severity,
        status: mapped.severity,
        ipAddress: l.ipAddress || null,
        userAgent: l.userAgent || null,
        createdAt: l.createdAt,
        metadata: this.sanitizeSensitiveValue('audit', l),
      });
    }

    // 3. Orders & Fulfilment Timeline Events (from real platform_orders + vendorOrders)
    const seenOrderEvents = new Set<string>();
    const allOrderSources: any[] = [];
    for (const o of dbStore.orders as any[]) {
      if ((o.tenantId || DEFAULT_TENANT_ID) === tenantId) allOrderSources.push({ src: 'ORDER', obj: o });
    }
    for (const vo of vendorOrders as any[]) {
      if ((vo.tenantId || DEFAULT_TENANT_ID) === tenantId || tenantVendorIds.has(vo.vendorId)) {
        allOrderSources.push({ src: 'VENDOR_ORDER', obj: vo });
      }
    }

    for (const { src, obj } of allOrderSources) {
      const timeline = Array.isArray(obj.timeline) ? obj.timeline : [];
      const ordNo = obj.orderNumber || obj.id;
      const vid = obj.vendorId || obj.items?.[0]?.vendorId || null;
      const vName = obj.vendorName || (vid ? vendorMap.get(vid) : null) || '—';

      for (let idx = 0; idx < timeline.length; idx++) {
        const ev = timeline[idx];
        const title = String(ev.title || ev.status || 'Order Update');
        if (title.startsWith('Admin updated:') || title.startsWith('Admin override:')) continue;
        const ts = ev.timestamp || obj.createdAt || new Date(0).toISOString();
        const dedupSig = `${ordNo}:${String(ev.status || '').toUpperCase()}:${title}:${String(ts).slice(0, 16)}`;
        if (seenOrderEvents.has(dedupSig)) continue;
        if (adminOrderOverrideKeys.has(`${obj.id}:${String(ts).slice(0, 16)}`)) continue;
        seenOrderEvents.add(dedupSig);

        const st = String(ev.status || obj.status || 'UPDATED').toUpperCase();
        const isDelivery = ['DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY', 'DELIVERED', 'READY_FOR_DISPATCH'].includes(st) || title.toLowerCase().includes('driver') || title.toLowerCase().includes('delivery');
        const mod = isDelivery ? 'DELIVERY' : 'ORDERS';
        const sev: 'SUCCESS' | 'WARNING' | 'FAILED' =
          st.includes('FAIL') || st === 'REJECTED'
            ? 'FAILED'
            : st === 'CANCELLED'
              ? 'WARNING'
              : 'SUCCESS';

        const prevStatus = idx > 0 ? timeline[idx - 1]?.status : null;
        const actor =
          ev.actor ||
          (src === 'VENDOR_ORDER' && vName !== '—' ? vName : st === 'NEW' ? 'Checkout Engine' : 'Order Sync Engine');
        const actorRole = /engine|system|gateway/i.test(actor) ? 'SYSTEM' : src === 'VENDOR_ORDER' ? 'VENDOR' : 'CUSTOMER';

        entries.push({
          id: `ord-${ordNo}-${st}-${idx}`,
          activityId: `ord-${ordNo}-${st}-${idx}`,
          tenantId,
          source: 'ORDER_TIMELINE',
          module: mod,
          category: isDelivery ? 'ORDER_DISPATCH_DEDUCTIONS' : 'OTHER_OPERATIONS',
          action: `ORDER_${st}`,
          activityType: `${title} — Order #${ordNo}`,
          description: ev.description || `${title} for order #${ordNo}`,
          reason: ev.description || title,
          entityType: 'Order',
          entityId: obj.id,
          entityLabel: `Order #${ordNo}`,
          productId: null,
          productName: null,
          sku: null,
          referenceId: ordNo,
          orderId: ordNo,
          warehouseId: obj.warehouseId || null,
          warehouseName: obj.warehouseId ? whMap.get(obj.warehouseId) || obj.warehouseId : '—',
          vendorId: vid,
          vendorName: vName,
          previousValues: prevStatus ? { status: prevStatus } : null,
          updatedValues: { status: st },
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: actor,
          performedByRole: actorRole,
          actorType: actorRole === 'SYSTEM' ? 'SYSTEM' : actorRole === 'VENDOR' ? 'VENDOR' : 'CUSTOMER',
          severity: sev,
          status: sev,
          ipAddress: null,
          createdAt: ts,
          metadata: this.sanitizeSensitiveValue('orderEvent', {
            orderId: obj.id,
            orderNumber: ordNo,
            status: st,
            title,
            description: ev.description,
            grandTotal: obj.grandTotal,
            paymentMethod: obj.paymentMethod,
          }),
        });
      }
    }

    // 4. Payments & Refunds (from real platform_payments)
    for (const p of (dbStore.payments as any[])) {
      if ((p.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const ordNo = p.orderNumber || p.orderId || p.receipt || p.id;
      const refId = p.razorpayPaymentId || p.razorpayOrderId || p.id;
      const methodLabel = p.paymentChannelDetails || p.paymentMethod || 'ONLINE';

      // Initiated entry
      if (p.createdAt) {
        entries.push({
          id: `pay-init-${p.id}`,
          activityId: `pay-init-${p.id}`,
          tenantId,
          source: 'PAYMENT',
          module: 'PAYMENTS',
          category: 'PAYMENT_COMMITMENTS',
          action: 'PAYMENT_INITIATED',
          activityType: `Payment Initiated — ${ordNo} (₹${Number(p.amount || 0).toLocaleString('en-IN')})`,
          description: `${methodLabel} payment initiated (${refId})`,
          reason: `${methodLabel} checkout order created`,
          entityType: 'Payment',
          entityId: p.id,
          entityLabel: `Payment ${refId}`,
          productId: null,
          productName: null,
          sku: null,
          referenceId: refId,
          orderId: p.orderNumber || p.orderId || null,
          warehouseId: null,
          warehouseName: '—',
          vendorId: null,
          vendorName: '—',
          previousValues: null,
          updatedValues: { status: 'INITIATED', amount: p.amount, method: p.paymentMethod },
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: 'Razorpay Gateway',
          performedByRole: 'SYSTEM',
          actorType: 'SYSTEM',
          severity: 'SUCCESS',
          status: 'SUCCESS',
          ipAddress: null,
          createdAt: p.createdAt,
          metadata: this.sanitizeSensitiveValue('payment', p),
        });
      }

      const st = String(p.status || '').toUpperCase();
      if (st === 'SUCCESS' || st === 'PAID' || p.verifiedAt || p.paidAt) {
        const payTs = p.verifiedAt || p.paidAt || p.updatedAt || p.createdAt;
        entries.push({
          id: `pay-ok-${p.id}`,
          activityId: `pay-ok-${p.id}`,
          tenantId,
          source: 'PAYMENT',
          module: 'PAYMENTS',
          category: 'PAYMENT_COMMITMENTS',
          action: p.razorpaySignatureVerified ? 'PAYMENT_VERIFIED' : 'PAYMENT_COMPLETED',
          activityType: `Payment Verified — ${refId} (₹${Number(p.amount || 0).toLocaleString('en-IN')})`,
          description: `${methodLabel} payment verified for Order #${ordNo}`,
          reason: p.razorpaySignatureVerified ? 'Razorpay signature & gateway status verified' : 'Payment completed',
          entityType: 'Payment',
          entityId: p.id,
          entityLabel: `Payment ${refId}`,
          productId: null,
          productName: null,
          sku: null,
          referenceId: refId,
          orderId: p.orderNumber || p.orderId || null,
          warehouseId: null,
          warehouseName: '—',
          vendorId: null,
          vendorName: '—',
          previousValues: { status: 'INITIATED' },
          updatedValues: { status: 'SUCCESS', amount: p.amount, channel: methodLabel },
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: 'Razorpay Gateway',
          performedByRole: 'SYSTEM',
          actorType: 'SYSTEM',
          severity: 'SUCCESS',
          status: 'SUCCESS',
          ipAddress: null,
          createdAt: payTs,
          metadata: this.sanitizeSensitiveValue('payment', p),
        });
      } else if (st === 'FAILED' || st === 'CANCELLED') {
        entries.push({
          id: `pay-fail-${p.id}`,
          activityId: `pay-fail-${p.id}`,
          tenantId,
          source: 'PAYMENT',
          module: 'PAYMENTS',
          category: 'PAYMENT_COMMITMENTS',
          action: st === 'CANCELLED' ? 'PAYMENT_CANCELLED' : 'PAYMENT_FAILED',
          activityType: `${st === 'CANCELLED' ? 'Payment Cancelled' : 'Payment Failed'} — ${refId}`,
          description: p.failureReason || `Payment ${st.toLowerCase()} for Order #${ordNo}`,
          reason: p.failureReason || `Gateway status ${st}`,
          entityType: 'Payment',
          entityId: p.id,
          entityLabel: `Payment ${refId}`,
          productId: null,
          productName: null,
          sku: null,
          referenceId: refId,
          orderId: p.orderNumber || p.orderId || null,
          warehouseId: null,
          warehouseName: '—',
          vendorId: null,
          vendorName: '—',
          previousValues: { status: 'INITIATED' },
          updatedValues: { status: st },
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: 'Razorpay Gateway',
          performedByRole: 'SYSTEM',
          actorType: 'SYSTEM',
          severity: st === 'CANCELLED' ? 'WARNING' : 'FAILED',
          status: st === 'CANCELLED' ? 'WARNING' : 'FAILED',
          ipAddress: null,
          createdAt: p.updatedAt || p.createdAt,
          metadata: this.sanitizeSensitiveValue('payment', p),
        });
      }

      if (st === 'REFUNDED' || p.refundedAt) {
        entries.push({
          id: `pay-ref-${p.id}`,
          activityId: `pay-ref-${p.id}`,
          tenantId,
          source: 'PAYMENT',
          module: 'PAYMENTS',
          category: 'RETURNS_RESTOCKING',
          action: 'REFUND_PROCESSED',
          activityType: `Refund Processed — ${refId} (₹${Number(p.refundAmount || p.amount || 0).toLocaleString('en-IN')})`,
          description: `Refund issued for Order #${ordNo}`,
          reason: p.refundReason || 'Order return/cancellation refund processed',
          entityType: 'Payment',
          entityId: p.id,
          entityLabel: `Refund ${refId}`,
          productId: null,
          productName: null,
          sku: null,
          referenceId: refId,
          orderId: p.orderNumber || p.orderId || null,
          warehouseId: null,
          warehouseName: '—',
          vendorId: null,
          vendorName: '—',
          previousValues: { status: 'SUCCESS' },
          updatedValues: { status: 'REFUNDED', refundAmount: p.refundAmount || p.amount },
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: 'Finance & Refund Engine',
          performedByRole: 'SYSTEM',
          actorType: 'SYSTEM',
          severity: 'WARNING',
          status: 'WARNING',
          ipAddress: null,
          createdAt: p.refundedAt || p.updatedAt || p.createdAt,
          metadata: this.sanitizeSensitiveValue('payment', p),
        });
      }
    }

    // 5. Customer Returns & Refunds
    for (const r of (this.getTenantReturns(tenantId) as any[])) {
      if ((r.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const st = String(r.status || 'REQUESTED').toUpperCase();
      entries.push({
        id: `ret-${r.id}`,
        activityId: `ret-${r.id}`,
        tenantId,
        source: 'RETURN',
        module: 'ORDERS',
        category: 'RETURNS_RESTOCKING',
        action: `RETURN_${st}`,
        activityType: `Return ${st.replace(/_/g, ' ')} — Order #${r.orderNumber || r.orderId}`,
        description: r.reason || `Return request ${r.id} is ${st}`,
        reason: r.reason || st,
        entityType: 'Return',
        entityId: r.id,
        entityLabel: `Return ${r.id}`,
        productId: r.productId || null,
        productName: r.productName || null,
        sku: r.sku || null,
        referenceId: r.id,
        orderId: r.orderNumber || r.orderId || null,
        warehouseId: null,
        warehouseName: '—',
        vendorId: r.vendorId || null,
        vendorName: r.vendorId ? vendorMap.get(r.vendorId) || r.vendorId : '—',
        previousValues: null,
        updatedValues: { status: st, refundAmount: r.refundAmount },
        previousQuantity: null,
        quantityDelta: r.quantity ?? null,
        updatedQuantity: null,
        performedBy: r.reviewedBy || r.customerName || 'Returns Engine',
        performedByRole: r.reviewedBy ? 'ADMIN' : 'CUSTOMER',
        actorType: r.reviewedBy ? 'ADMIN' : 'CUSTOMER',
        severity: st.includes('REJECT') ? 'FAILED' : 'WARNING',
        status: st.includes('REJECT') ? 'FAILED' : 'WARNING',
        ipAddress: null,
        createdAt: r.updatedAt || r.createdAt,
        metadata: this.sanitizeSensitiveValue('return', r),
      });
    }

    // 6. Vendor Settlements
    for (const s of (this.getTenantSettlements(tenantId) as any[])) {
      if ((s.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const vid = s.vendorId || null;
      const st = String(s.status || 'PENDING').toUpperCase();
      entries.push({
        id: `settle-${s.id}`,
        activityId: `settle-${s.id}`,
        tenantId,
        source: 'SETTLEMENT',
        module: 'PAYMENTS',
        category: 'PAYMENT_COMMITMENTS',
        action: `SETTLEMENT_${st}`,
        activityType: `Vendor Settlement ${st} — ${s.batchNumber || s.id}`,
        description: `Settlement ₹${Number(s.netPayable || s.amount || 0).toLocaleString('en-IN')} (${vendorMap.get(vid) || vid || 'Vendor'})`,
        reason: s.notes || `Settlement batch ${st}`,
        entityType: 'Settlement',
        entityId: s.id,
        entityLabel: s.batchNumber || s.id,
        productId: null,
        productName: null,
        sku: null,
        referenceId: s.batchNumber || s.id,
        orderId: null,
        warehouseId: null,
        warehouseName: '—',
        vendorId: vid,
        vendorName: vid ? vendorMap.get(vid) || vid : '—',
        previousValues: null,
        updatedValues: { status: st, netPayable: s.netPayable || s.amount },
        previousQuantity: null,
        quantityDelta: null,
        updatedQuantity: null,
        performedBy: s.processedBy || 'Settlement Engine',
        performedByRole: s.processedBy ? 'ADMIN' : 'SYSTEM',
        actorType: s.processedBy ? 'ADMIN' : 'SYSTEM',
        severity: st === 'FAILED' ? 'FAILED' : st === 'PAID' || st === 'SETTLED' ? 'SUCCESS' : 'WARNING',
        status: st === 'FAILED' ? 'FAILED' : st === 'PAID' || st === 'SETTLED' ? 'SUCCESS' : 'WARNING',
        ipAddress: null,
        createdAt: s.settledAt || s.updatedAt || s.createdAt,
        metadata: this.sanitizeSensitiveValue('settlement', s),
      });
    }

    // 7. Vendor Registration & KYC Onboarding Audit Logs (inside vendors collection, deduped against company_audit_logs)
    const auditSigSet = new Set(
      entries
        .filter((e) => e.source === 'AUDIT_LOG')
        .map((e) => `${e.vendorId || e.entityId}:${e.action}:${String(e.createdAt || '').slice(0, 16)}`)
    );
    for (const v of vendors) {
      const vLogs = Array.isArray((v as any).auditLogs) ? (v as any).auditLogs : [];
      for (const vl of vLogs) {
        const ts = vl.performedAt || vl.createdAt || (v as any).createdAt;
        const act = String(vl.action || 'VENDOR_UPDATED').toUpperCase();
        const sig = `${v.id}:${act}:${String(ts || '').slice(0, 16)}`;
        if (auditSigSet.has(sig)) continue;
        entries.push({
          id: `vaud-${v.id}-${vl.id || ts}`,
          activityId: `vaud-${vl.id || ts}`,
          tenantId,
          source: 'VENDOR_ONBOARDING',
          module: 'VENDORS',
          category: act.includes('KYC') || act.includes('DOCUMENT') ? 'KYC_ACTIVITIES' : 'VENDOR_ACTIVITIES',
          action: act,
          activityType: `${act.replace(/_/g, ' ')} — ${v.businessName}`,
          description: vl.details || `${v.businessName}: ${act}`,
          reason: vl.details || act,
          entityType: 'Vendor',
          entityId: v.id,
          entityLabel: v.businessName,
          productId: null,
          productName: null,
          sku: null,
          referenceId: v.id,
          orderId: null,
          warehouseId: null,
          warehouseName: '—',
          vendorId: v.id,
          vendorName: v.businessName,
          previousValues: vl.oldStatus ? { status: vl.oldStatus } : null,
          updatedValues: vl.newStatus ? { status: vl.newStatus } : null,
          previousQuantity: null,
          quantityDelta: null,
          updatedQuantity: null,
          performedBy: vl.performedBy || v.businessName,
          performedByRole: String(vl.performedBy || '').includes('@') ? 'ADMIN' : 'VENDOR',
          actorType: String(vl.performedBy || '').includes('@') ? 'ADMIN' : 'VENDOR',
          severity: this.inferLogSeverity(act, vl.details || '', vl.newStatus || ''),
          status: this.inferLogSeverity(act, vl.details || '', vl.newStatus || ''),
          ipAddress: null,
          createdAt: ts,
          metadata: this.sanitizeSensitiveValue('vendorAudit', vl),
        });
      }
    }

    // 8. Support Tickets
    for (const t of (this.getTenantSupportTickets(tenantId) as any[])) {
      if ((t.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      const st = String(t.status || 'OPEN').toUpperCase();
      entries.push({
        id: `tkt-${t.id}`,
        activityId: `tkt-${t.id}`,
        tenantId,
        source: 'SUPPORT_TICKET',
        module: 'ADMINISTRATION',
        category: 'ADMIN_ACTIONS',
        action: `SUPPORT_TICKET_${st}`,
        activityType: `Support Ticket ${st} — ${t.subject || t.id}`,
        description: t.description || t.subject || `Support ticket ${t.id}`,
        reason: t.resolutionNote || t.subject || st,
        entityType: 'SupportTicket',
        entityId: t.id,
        entityLabel: t.subject || t.id,
        productId: null,
        productName: null,
        sku: null,
        referenceId: t.id,
        orderId: t.orderNumber || t.orderId || null,
        warehouseId: null,
        warehouseName: '—',
        vendorId: t.vendorId || null,
        vendorName: t.vendorId ? vendorMap.get(t.vendorId) || t.vendorId : '—',
        previousValues: null,
        updatedValues: { status: st, priority: t.priority },
        previousQuantity: null,
        quantityDelta: null,
        updatedQuantity: null,
        performedBy: t.assignedTo || t.customerName || 'Support Desk',
        performedByRole: t.assignedTo ? 'ADMIN' : 'CUSTOMER',
        actorType: t.assignedTo ? 'ADMIN' : 'CUSTOMER',
        severity: st === 'ESCALATED' ? 'WARNING' : 'SUCCESS',
        status: st === 'ESCALATED' ? 'WARNING' : 'SUCCESS',
        ipAddress: null,
        createdAt: t.updatedAt || t.createdAt,
        metadata: this.sanitizeSensitiveValue('ticket', t),
      });
    }

    // Summary KPIs across all real tenant records (UTC date or today check)
    const todayPrefix = new Date().toISOString().slice(0, 10);
    const localTodayStr = new Date().toDateString();
    const summary = {
      totalLogs: entries.length,
      todaysActivities: entries.filter((e) => {
        if (!e.createdAt) return false;
        const d = new Date(e.createdAt);
        return String(e.createdAt).startsWith(todayPrefix) || d.toDateString() === localTodayStr;
      }).length,
      adminActions: entries.filter((e) => e.actorType === 'ADMIN').length,
      systemActivities: entries.filter((e) => e.actorType === 'SYSTEM').length,
      failedOrWarning: entries.filter((e) => e.severity === 'FAILED' || e.severity === 'WARNING').length,
    };

    const filterOptions = {
      modules: [
        'ALL',
        'PRODUCTS',
        'VENDORS',
        'ORDERS',
        'INVENTORY',
        'WAREHOUSE',
        'PAYMENTS',
        'DELIVERY',
        'CUSTOMERS',
        'ADMINISTRATION',
        'SYSTEM',
      ],
      activityTypes: Array.from(new Set(entries.map((e) => String(e.action || '')).filter(Boolean))).sort(),
      actors: Array.from(new Set(entries.map((e) => String(e.performedBy || '')).filter(Boolean))).sort(),
      severities: ['ALL', 'SUCCESS', 'WARNING', 'FAILED'],
    };

    const sortDir = filters?.sortDir === 'asc' ? 1 : -1;
    entries.sort((a, b) => (new Date(a.createdAt || 0).getTime() - new Date(b.createdAt || 0).getTime()) * sortDir);

    let filtered = entries;
    if (filters?.module && filters.module !== 'ALL') {
      filtered = filtered.filter((e) => e.module === filters.module.toUpperCase());
    }
    if (filters?.category && filters.category !== 'ALL') {
      filtered = filtered.filter((e) => e.category === filters.category);
    }
    if (filters?.activityType && filters.activityType !== 'ALL') {
      const targetAct = filters.activityType.trim().toUpperCase();
      filtered = filtered.filter((e) => String(e.action || '').toUpperCase() === targetAct);
    }
    const sevFilter = (filters?.severity || filters?.status || 'ALL').toUpperCase();
    if (sevFilter && sevFilter !== 'ALL') {
      filtered = filtered.filter((e) => String(e.severity || '').toUpperCase() === sevFilter);
    }
    if (filters?.warehouseId && filters.warehouseId !== 'ALL') {
      filtered = filtered.filter((e) => e.warehouseId === filters.warehouseId);
    }
    if (filters?.vendorId && filters.vendorId !== 'ALL') {
      filtered = filtered.filter((e) => e.vendorId === filters.vendorId);
    }
    if (filters?.productSearch && filters.productSearch.trim()) {
      const pq = filters.productSearch.trim().toLowerCase();
      filtered = filtered.filter(
        (e) =>
          String(e.productName || '').toLowerCase().includes(pq) ||
          String(e.sku || '').toLowerCase().includes(pq) ||
          String(e.referenceId || '').toLowerCase().includes(pq)
      );
    }
    if (filters?.performedBy && filters.performedBy !== 'ALL' && filters.performedBy.trim()) {
      const aq = filters.performedBy.trim().toLowerCase();
      filtered = filtered.filter((e) => String(e.performedBy || '').toLowerCase().includes(aq));
    }
    if (filters?.from) {
      const fromTs = new Date(filters.from).getTime();
      if (!Number.isNaN(fromTs)) {
        filtered = filtered.filter((e) => new Date(e.createdAt || 0).getTime() >= fromTs);
      }
    }
    if (filters?.to) {
      const toTs = new Date(filters.to).getTime() + 86400000 - 1;
      if (!Number.isNaN(toTs)) {
        filtered = filtered.filter((e) => new Date(e.createdAt || 0).getTime() <= toTs);
      }
    }
    if (filters?.search && filters.search.trim()) {
      const q = filters.search.trim().toLowerCase();
      filtered = filtered.filter(
        (e) =>
          String(e.activityType || '').toLowerCase().includes(q) ||
          String(e.action || '').toLowerCase().includes(q) ||
          String(e.description || '').toLowerCase().includes(q) ||
          String(e.entityLabel || '').toLowerCase().includes(q) ||
          String(e.productName || '').toLowerCase().includes(q) ||
          String(e.sku || '').toLowerCase().includes(q) ||
          String(e.referenceId || '').toLowerCase().includes(q) ||
          String(e.orderId || '').toLowerCase().includes(q) ||
          String(e.warehouseName || '').toLowerCase().includes(q) ||
          String(e.vendorName || '').toLowerCase().includes(q) ||
          String(e.performedBy || '').toLowerCase().includes(q) ||
          String(e.reason || '').toLowerCase().includes(q)
      );
    }

    const total = filtered.length;
    const page = Math.max(1, Number(filters?.page || 1));
    const limit = Math.min(100, Math.max(1, Number(filters?.limit || 25)));
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const safePage = Math.min(page, totalPages);
    const items = filtered.slice((safePage - 1) * limit, safePage * limit);

    return {
      items,
      meta: { total, page: safePage, limit, totalPages },
      summary,
      filterOptions,
      moduleCounts: entries.reduce((acc: Record<string, number>, e) => {
        acc[e.module] = (acc[e.module] || 0) + 1;
        return acc;
      }, {}),
      categoryCounts: entries.reduce((acc: Record<string, number>, e) => {
        acc[e.category] = (acc[e.category] || 0) + 1;
        return acc;
      }, {}),
    };
  }

  getTenantStockMovements(tenantId: string) {
    const vendors = this.getTenantVendors(tenantId);
    const tenantVendorIds = new Set(vendors.map((v) => v.id));
    const vendorNameMap = new Map(vendors.map((v) => [v.id, v.businessName]));
    return vendorStockMovements
      .map((m: any) => {
        const vendorId = m.vendorId || DEFAULT_VENDOR_ID;
        return {
          ...m,
          vendorId,
          vendorName: m.vendorName || vendorNameMap.get(vendorId) || 'Verified Vendor',
        };
      })
      .filter((m) => tenantVendorIds.has(m.vendorId))
      .sort((a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime());
  }

  getTenantInvoices(tenantId: string) {
    const tenantVendorIds = new Set(this.getTenantVendors(tenantId).map((v) => v.id));
    return vendorInvoices.filter((inv) => tenantVendorIds.has(inv.vendorId));
  }

  getTenantReviews(tenantId: string) {
    const tenantVendorIds = new Set(this.getTenantVendors(tenantId).map((v) => v.id));
    return vendorReviews
      .map((r: any) => ({ ...r, vendorId: r.vendorId || DEFAULT_VENDOR_ID }))
      .filter((r) => tenantVendorIds.has(r.vendorId));
  }

  getTenantSupportTickets(tenantId: string) {
    const list: any[] = [];
    const vendors = this.getTenantVendors(tenantId);
    const vendorMap = new Map(vendors.map((v) => [v.id, v.businessName]));
    for (const t of dbStore.tickets as any[]) {
      const tTenant = t.tenantId || DEFAULT_TENANT_ID;
      if (tTenant !== tenantId) continue;
      list.push({ ...t, source: t.source || 'CUSTOMER', tenantId: tTenant });
    }
    if (tenantId === DEFAULT_TENANT_ID) {
      for (const vt of vendorSupportTickets) {
        list.push({
          ...vt,
          source: 'VENDOR',
          tenantId,
          vendorName: vendorMap.get(vt.vendorId) || 'Vendor',
        });
      }
    }
    return list.sort(
      (a, b) =>
        new Date(b.updatedAt || b.createdAt || 0).getTime() -
        new Date(a.updatedAt || a.createdAt || 0).getTime()
    );
  }

  getTenantPromotions(tenantId: string) {
    const tenantVendorIds = new Set(this.getTenantVendors(tenantId).map((v) => v.id));
    return {
      coupons: tenantId === DEFAULT_TENANT_ID ? dbStore.coupons : [],
      promotions: vendorPromotions.filter((p) => tenantVendorIds.has(p.vendorId)),
    };
  }

  getTenantConfig(tenantId: string): CompanyTenantRecord {
    return (
      this.tenants.get(tenantId) ||
      this.tenants.get(DEFAULT_TENANT_ID) ||
      Array.from(this.tenants.values())[0]
    );
  }

  getActiveCoupons(tenantId: string) {
    const now = Date.now();
    return dbStore.coupons.filter((c: any) => {
      if (c.tenantId && c.tenantId !== tenantId) return false;
      if (c.isActive === false) return false;
      if (c.expiryDate) {
        const exp = new Date(c.expiryDate).getTime();
        if (!Number.isNaN(exp) && exp < now) return false;
      }
      return true;
    });
  }

  checkTenantPincodeServiceability(tenantId: string, rawPincode: string) {
    const clean = (rawPincode || '').trim();
    const tenant = this.getTenantConfig(tenantId);
    const rawTenantThreshold = tenant?.deliveryConfig?.freeShippingThreshold;
    const tenantFreeThreshold =
      rawTenantThreshold !== undefined &&
      rawTenantThreshold !== null &&
      Number.isFinite(Number(rawTenantThreshold))
        ? Number(rawTenantThreshold)
        : null;
    const rawTenantFee = tenant?.deliveryConfig?.defaultShippingCharge;
    const stdFee =
      rawTenantFee !== undefined &&
      rawTenantFee !== null &&
      Number.isFinite(Number(rawTenantFee))
        ? Number(rawTenantFee)
        : null;

    // 1. Check DB/Admin-configured ServiceablePincode entries first
    const dbZone = (dbStore.pincodes as Record<string, any>)[clean];
    if (dbZone && (!dbZone.tenantId || dbZone.tenantId === tenantId)) {
      const isActive = dbZone.isActive !== false && dbZone.isServiceable !== false;
      const whMatch = this.getTenantWarehouses(tenantId).find(
        (w: any) => w.id === dbZone.warehouseId || w.name === dbZone.assignedWarehouse
      );
      const zoneThreshold =
        dbZone.freeDeliveryThreshold !== undefined &&
        dbZone.freeDeliveryThreshold !== null &&
        Number.isFinite(Number(dbZone.freeDeliveryThreshold))
          ? Number(dbZone.freeDeliveryThreshold)
          : tenantFreeThreshold;
      const zoneDeliveryCharge =
        dbZone.deliveryCharge !== undefined &&
        dbZone.deliveryCharge !== null &&
        Number.isFinite(Number(dbZone.deliveryCharge))
          ? Number(dbZone.deliveryCharge)
          : stdFee;
      return {
        pincode: clean,
        isServiceable: isActive,
        city: dbZone.city || tenant.city || 'Bengaluru',
        state: dbZone.state || tenant.state || 'Karnataka',
        locality: dbZone.locality || dbZone.area || 'Serviceable Zone',
        area: dbZone.locality || dbZone.area || 'Serviceable Zone',
        zone: dbZone.zone || 'CENTRAL',
        assignedWarehouse: whMatch?.name || dbZone.assignedWarehouse || 'Primary Warehouse Hub',
        warehouseId: whMatch?.id || dbZone.warehouseId || 'WH-BLR-01',
        etaMinutes: Number(dbZone.etaMinutes || 60),
        etaText:
          dbZone.etaText ||
          (Number(dbZone.etaMinutes || 60) <= 60
            ? tenant?.deliveryConfig?.expressEtaText || 'Delivery in 60 mins'
            : tenant?.deliveryConfig?.standardEtaText || `Delivery in ${dbZone.etaMinutes} mins`),
        expressAvailable: dbZone.expressAvailable !== false,
        freeDeliveryThreshold: zoneThreshold,
        deliveryCharge: zoneDeliveryCharge,
        message: isActive
          ? `Express construction supply delivery available in ${dbZone.city || tenant.city}`
          : `Pincode ${clean} is currently disabled for delivery.`,
      };
    }

    // 2. Fallback to static regional lookup enriched cleanly with tenant rules
    const fallback = checkBengaluruServiceability(clean);
    return {
      ...fallback,
      assignedWarehouse: fallback.warehouseName || fallback.warehouse || null,
      freeDeliveryThreshold: tenantFreeThreshold,
      deliveryCharge: stdFee,
      etaText:
        fallback.isServiceable && fallback.etaMinutes <= 60
          ? tenant?.deliveryConfig?.expressEtaText || fallback.etaText
          : fallback.etaText,
    };
  }

  getPublicStoreConfig(tenantId: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const tenant = this.getTenantConfig(cleanTenant);
    const content = this.getPublishedStorefrontContent(cleanTenant);
    const activeWarehouses = this.getTenantWarehouses(cleanTenant).filter((w: any) => w.isActive !== false);

    return {
      tenantId: cleanTenant,
      storeName: tenant.name,
      legalName: tenant.legalName,
      city: tenant.city,
      state: tenant.state,
      supportEmail: tenant.supportEmail,
      supportPhone: tenant.supportPhone,
      logoUrl: tenant.logoUrl,
      websiteUrl: tenant.websiteUrl,
      paymentConfig: {
        razorpayEnabled: tenant.paymentConfig.razorpayEnabled,
        codEnabled: tenant.paymentConfig.codEnabled,
        codMaxOrderValue: tenant.paymentConfig.codMaxOrderValue,
      },
      deliveryConfig: {
        defaultShippingCharge: tenant.deliveryConfig.defaultShippingCharge,
        freeShippingThreshold: tenant.deliveryConfig.freeShippingThreshold,
        expressDeliveryFee: tenant.deliveryConfig.expressDeliveryFee,
        estimatedDeliveryDays: tenant.deliveryConfig.estimatedDeliveryDays,
        baseUnloadingFee: tenant.deliveryConfig.baseUnloadingFee ?? 199,
        expressEtaText: tenant.deliveryConfig.expressEtaText || 'Delivery in 60 mins',
        standardEtaText: tenant.deliveryConfig.standardEtaText || 'Standard Next-Day Delivery',
        supportedSpeeds: tenant.deliveryConfig.supportedSpeeds || ['ASAP_60', 'EXPRESS_90', 'STANDARD'],
      },
      taxConfig: {
        defaultGstRate: tenant.taxConfig.defaultGstRate,
        gstStateCode: tenant.taxConfig.gstStateCode,
        gstSlabs: tenant.taxConfig.gstSlabs || [0, 5, 12, 18, 28],
      },
      vendorApprovalConfig: tenant.vendorApprovalConfig || {
        requireGstDoc: true,
        requirePanDoc: true,
        requireBankProof: true,
        autoApproveVerifiedGst: false,
        defaultCommissionPercent: tenant.paymentConfig.platformCommissionPercent || 6,
      },
      coupons: this.getActiveCoupons(cleanTenant),
      warehouses: activeWarehouses,
      content,
      serviceablePincodesCount: Object.values(dbStore.pincodes as Record<string, any>).filter(
        (z: any) => z && (z.isActive !== false && z.isServiceable !== false) && (!z.tenantId || z.tenantId === cleanTenant)
      ).length,
      updatedAt: tenant.updatedAt,
    };
  }

  buildDashboardCharts(tenantId: string, orders: any[], products: any[]) {
    const statusMap = new Map<string, number>();
    const dayMap = new Map<string, { revenue: number; orders: number }>();

    for (const o of orders) {
      const st = String(o.status || 'NEW');
      statusMap.set(st, (statusMap.get(st) || 0) + 1);
      const day = String(o.createdAt || new Date().toISOString()).slice(0, 10);
      const cur = dayMap.get(day) || { revenue: 0, orders: 0 };
      if (!['CANCELLED', 'REFUNDED'].includes(st)) {
        cur.revenue += Number(o.totalAmount ?? o.grandTotal ?? 0);
      }
      cur.orders += 1;
      dayMap.set(day, cur);
    }

    const catRevMap = new Map<string, { category: string; productCount: number; stockValue: number }>();
    for (const p of products) {
      const catName = p.childCategoryName || p.categoryName || p.category || 'Uncategorized';
      const cur = catRevMap.get(catName) || { category: catName, productCount: 0, stockValue: 0 };
      cur.productCount += 1;
      cur.stockValue += Number(p.sellingPrice || p.price || 0) * Math.max(0, Number(p.stock ?? p.stockCount ?? 0));
      catRevMap.set(catName, cur);
    }

    const revenueTrend = Array.from(dayMap.entries())
      .sort(([a], [b]) => a.localeCompare(b))
      .slice(-14)
      .map(([date, stats]) => ({ date, revenue: Math.round(stats.revenue), orders: stats.orders }));
    const orderStatusBreakdown = Array.from(statusMap.entries()).map(([status, count]) => ({ status, count }));
    const topCategories = Array.from(catRevMap.values())
      .sort((a, b) => b.stockValue - a.stockValue)
      .slice(0, 8)
      .map((c) => ({ category: c.category, skuCount: c.productCount, productCount: c.productCount, stockValue: Math.round(c.stockValue) }));

    return {
      tenantId,
      revenueTrend,
      orderStatusBreakdown,
      topCategories,
      revenueByDay: revenueTrend,
      ordersByStatus: orderStatusBreakdown,
      categoryBreakdown: topCategories,
    };
  }

  normalizeContentRecord(raw: CompanyContentRecord): CompanyContentRecord {
    const isVendorSubmission = Boolean(raw.vendorId) || raw.submittedByRole === 'VENDOR';
    const desktopImg = String(
      raw.desktopImageUrl || raw.imageUrl || raw.publishedPayload?.desktopImageUrl || raw.draftPayload?.desktopImageUrl || ''
    ).trim();
    const mobileImg = String(
      raw.mobileImageUrl || raw.publishedPayload?.mobileImageUrl || raw.draftPayload?.mobileImageUrl || desktopImg || ''
    ).trim();
    const defaultApproval: CompanyContentRecord['approvalStatus'] = isVendorSubmission
      ? raw.approvalStatus || (raw.status === 'PUBLISHED' ? 'APPROVED' : 'PENDING')
      : raw.approvalStatus || 'APPROVED';

    return {
      ...raw,
      isActive: raw.isActive !== false,
      desktopImageUrl: desktopImg || undefined,
      mobileImageUrl: mobileImg || undefined,
      imageUrl: desktopImg || raw.imageUrl || '',
      submittedByRole: raw.submittedByRole || (isVendorSubmission ? 'VENDOR' : 'ADMIN'),
      approvalStatus: defaultApproval,
      auditHistory: Array.isArray(raw.auditHistory) ? raw.auditHistory : [],
    };
  }

  getPublishedStorefrontContent(tenantId: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const now = Date.now();
    const parseDateBoundary = (raw: string, endOfDay: boolean) => {
      const clean = String(raw || '').trim();
      if (/^\d{4}-\d{2}-\d{2}$/.test(clean)) {
        return new Date(`${clean}${endOfDay ? 'T23:59:59.999Z' : 'T00:00:00.000Z'}`).getTime();
      }
      return new Date(clean).getTime();
    };
    const items = Array.from(this.contentItems.values())
      .map((raw) => this.normalizeContentRecord(raw))
      .filter((c) => c.tenantId === cleanTenant && c.status === 'PUBLISHED' && c.isActive !== false)
      .filter((c) => {
        if (c.contentType === 'BANNER') {
          // Strict gate: never surface unapproved vendor or pending/rejected/changes_requested banners
          if (c.approvalStatus !== 'APPROVED') return false;
        }
        if (c.startDate) {
          const s = parseDateBoundary(c.startDate, false);
          if (!Number.isNaN(s) && now < s) return false;
        }
        if (c.endDate) {
          const e = parseDateBoundary(c.endDate, true);
          if (!Number.isNaN(e) && now > e) return false;
        }
        return true;
      })
      .sort((a, b) => Number(a.position ?? 999) - Number(b.position ?? 999));

    const publishedBanners = items
      .filter((i) => i.contentType === 'BANNER')
      .map((b) => {
        const desktop = b.desktopImageUrl || b.imageUrl || b.publishedPayload?.desktopImageUrl || '';
        const mobile = b.mobileImageUrl || b.publishedPayload?.mobileImageUrl || desktop || '';
        return {
          ...b,
          imageUrl: desktop,
          desktopImageUrl: desktop,
          mobileImageUrl: mobile,
          publishedPayload: {
            ...(b.publishedPayload || {}),
            imageUrl: desktop,
            desktopImageUrl: desktop,
            mobileImageUrl: mobile,
          },
        };
      });

    return {
      tenantId: cleanTenant,
      banners: publishedBanners,
      announcements: items.filter((i) => i.contentType === 'ANNOUNCEMENT'),
      // Deprecated Website Content types (removed from Admin WebsiteContentPage CMS) are excluded
      // so orphaned DB blocks never resurface on storefront clients.
      sections: [],
      deals: [],
      newLaunches: [],
      categoryNav: [],
      updatedAt: new Date().toISOString(),
    };
  }

  syncCustomerPortalProduct(vp: any): void {
    const cleanId = String(vp.id || '').replace(/^vp-/, '');
    const idx = dbStore.products.findIndex(
      (p) => p.id === vp.id || p.id === cleanId || p.sku === vp.sku
    );
    const vendor = vp.vendorId ? vendorRecords.get(vp.vendorId) : undefined;
    const vendorActive = !vendor || vendor.status === 'APPROVED' || (vendor.status as string) === 'ACTIVE';
    const shouldShow =
      vp.approvalStatus === 'APPROVED' &&
      vp.isActive !== false &&
      vp.isSuspended !== true &&
      vendorActive;

    if (!shouldShow) {
      if (idx >= 0) {
        const existing = dbStore.products[idx] as any;
        existing.inStock = false;
        existing.isActive = false;
        existing.isSuspended = Boolean(vp.isSuspended);
        existing.approvalStatus = vp.approvalStatus || 'PENDING_APPROVAL';
      }
      return;
    }

    const sellingPrice = vp.sellingPrice ?? vp.price ?? 0;
    const stockCount = vp.stock ?? vp.stockCount ?? 0;
    const reservedStock = vp.reservedStock ?? 0;
    const mrp = vp.mrp || sellingPrice;
    const tax = taxonomyService.resolveAndValidateProductTaxonomy(vp, {
      strictChildMatch: false,
      tenantId: vp.tenantId,
    });

    const pkgNormalized = normalizeProductPackaging({
      unit: vp.unit || 'Unit',
      packSize: vp.packSize || vp.unit || 'Standard',
      size: vp.size || vp.packSize || vp.unit || '',
      specifications: vp.specifications || {},
      categoryAttributes: vp.categoryAttributes || {},
    });

    const mapped: any = {
      id: idx >= 0 ? dbStore.products[idx].id : cleanId || vp.id,
      tenantId: vp.tenantId || 'tenant-buildora-blr',
      name: vp.name,
      sku: vp.sku,
      slug: vp.slug || vp.name.toLowerCase().replace(/[^a-z0-9]+/g, '-'),
      brand: vp.brand || 'Buildora Verified',
      brandId: tax.brandId || vp.brandId,
      brandSlug: (vp.brand || 'buildora').toLowerCase().replace(/[^a-z0-9]+/g, '-'),
      mainCategoryId: tax.mainCategoryId || vp.mainCategoryId,
      mainCategorySlug: tax.mainCategorySlug || vp.mainCategorySlug,
      mainCategoryName: tax.mainCategoryName || vp.mainCategoryName,
      childCategoryId: tax.childCategoryId || vp.childCategoryId,
      childCategorySlug: tax.childCategorySlug || vp.childCategorySlug,
      childCategoryName: tax.childCategoryName || vp.childCategoryName,
      productTypeId: tax.productTypeId || vp.productTypeId,
      productTypeSlug: tax.productTypeSlug || vp.productTypeSlug,
      productTypeName: tax.productTypeName || vp.productTypeName,
      categoryId: tax.childCategoryId || vp.categoryId,
      category: tax.childCategoryName || vp.category || vp.categoryName || 'Cement & Concrete',
      categorySlug: tax.childCategorySlug || vp.categorySlug || vp.categoryId || 'cement-concrete',
      subcategoryId: tax.productTypeId || vp.subcategoryId,
      subcategory: tax.productTypeName || vp.subcategory || vp.categoryName || 'General',
      subcategorySlug: tax.productTypeSlug || vp.subcategorySlug || vp.categoryId || 'general',
      productType: vp.productType || tax.productTypeName || vp.productTypeName || vp.subcategory || '',
      size: pkgNormalized.size || vp.size || pkgNormalized.packSize || pkgNormalized.unit || '',
      description: vp.description || '',
      descriptionHtml: vp.descriptionHtml || undefined,
      shortDescription: vp.shortDescription || '',
      highlights: Array.isArray(vp.highlights) ? vp.highlights : [],
      faqs: Array.isArray(vp.faqs) ? vp.faqs : [],
      returnPolicy: vp.returnPolicy || undefined,
      returnExchangePolicy: vp.returnExchangePolicy || undefined,
      unit: pkgNormalized.unit || 'Unit',
      packSize: pkgNormalized.packSize || 'Standard',
      mrp,
      price: sellingPrice,
      discount: mrp > sellingPrice ? Math.round(((mrp - sellingPrice) / mrp) * 100) : 0,
      gstRate: vp.gstRate ?? 18,
      stockCount,
      reservedStock,
      moq: vp.moq ?? 1,
      rewardPointsPerUnit: Math.max(0, Math.floor(Number(vp.rewardPointsPerUnit ?? vp.rewardPoints ?? 0) || 0)),
      rewardPoints: Math.max(0, Math.floor(Number(vp.rewardPointsPerUnit ?? vp.rewardPoints ?? 0) || 0)),
      inStock: Math.max(0, stockCount - reservedStock) > 0,
      rating: vp.rating ?? 4.6,
      reviewCount: vp.reviewCount ?? 0,
      isBulkEligible: vp.isBulkEligible ?? (Array.isArray(vp.bulkPricing) && vp.bulkPricing.length > 0),
      isNewLaunch: Boolean(vp.isNewLaunch || vp.newLaunchCollectionId),
      newLaunchCollectionId: vp.newLaunchCollectionId || undefined,
      newLaunchCollectionSlug: vp.newLaunchCollectionSlug || undefined,
      newLaunchCollectionTitle: vp.newLaunchCollectionTitle || undefined,
      vendorId: vp.vendorId,
      vendorName: vendor?.storeName || vendor?.businessInfo?.businessName || 'Buildora Verified Supplier',
      isActive: true,
      isSuspended: false,
      approvalStatus: 'APPROVED',
      images: vp.images || [],
      imageItems: Array.isArray(vp.imageItems) ? vp.imageItems : undefined,
      primaryImageId: vp.primaryImageId || undefined,
      categoryAttributes: vp.categoryAttributes || {},
      specifications: pkgNormalized.specifications || vp.specifications || {},
      attributes: vp.attributes || [],
      bulkPricing: vp.bulkPricing || [],
      variants: vp.variants || [],
      applications: vp.applications || [],
      deliverySpeedAvailable: vp.deliverySpeedAvailable || ['ASAP_60', 'EXPRESS_90', 'SCHEDULED'],
      updatedAt: new Date().toISOString(),
    };

    if (idx >= 0) {
      dbStore.products[idx] = { ...dbStore.products[idx], ...mapped };
    } else {
      dbStore.products.push(mapped);
    }
  }

  normalizeCustomerPhone(phone?: string): string {
    const digits = String(phone || '').replace(/\D/g, '');
    return digits.length >= 10 ? digits.slice(-10) : digits;
  }

  private isEligibleCustomerDoc(c: any, includeMockSeeds = false): boolean {
    if (!c || !c.id) return false;
    const id = String(c.id);
    if (!includeMockSeeds && c.isMockSeed) return false;
    if (c.isDeleted || (c.deletedAt !== undefined && c.deletedAt !== null && c.deletedAt !== '')) {
      return false;
    }
    if (c.isGuest || id === 'cust-guest' || /^guest/i.test(id)) return false;
    if (c.registrationCompleted === false || c.isPhoneVerified === false) return false;
    const accountType = String(c.accountType || '').toUpperCase();
    const role = String(c.role || '').toUpperCase();
    const nonCustomerRoles = new Set([
      'VENDOR',
      'ADMIN',
      'COMPANY_ADMIN',
      'SUPER_ADMIN',
      'COMPANY_OWNER',
      'OPS_MANAGER',
      'CATALOG_MANAGER',
      'FINANCE_MANAGER',
      'DELIVERY_MANAGER',
      'SUPPORT_AGENT',
    ]);
    if (nonCustomerRoles.has(accountType) || nonCustomerRoles.has(role)) return false;
    const status = String(c.status || 'ACTIVE').toUpperCase();
    if (status === 'DELETED' || status === 'REMOVED') return false;
    const cleanPhone = this.normalizeCustomerPhone(c.phone);
    return /^[6-9]\d{9}$/.test(cleanPhone);
  }

  private buildMongoCustomerMatch(tenantId: string): Record<string, any> {
    return {
      tenantId,
      isDeleted: { $ne: true },
      deletedAt: { $in: [null, ''] },
      isMockSeed: { $ne: true },
      isGuest: { $ne: true },
      registrationCompleted: { $ne: false },
      isPhoneVerified: { $ne: false },
      id: { $exists: true, $nin: ['cust-guest', 'guest'], $not: /^guest/i },
      accountType: { $nin: ['VENDOR', 'ADMIN', 'COMPANY_ADMIN', 'SUPER_ADMIN'] },
      role: {
        $nin: [
          'VENDOR',
          'ADMIN',
          'COMPANY_ADMIN',
          'SUPER_ADMIN',
          'COMPANY_OWNER',
          'OPS_MANAGER',
          'CATALOG_MANAGER',
          'FINANCE_MANAGER',
          'DELIVERY_MANAGER',
          'SUPPORT_AGENT',
        ],
      },
      status: { $nin: ['DELETED', 'REMOVED'] },
      phone: { $type: 'string', $ne: '' },
    };
  }

  async getCustomerStats(tenantId: string): Promise<{
    totalCustomers: number;
    activeCustomers: number;
    inactiveCustomers: number;
  }> {
    await databaseService.ensureConnected();
    if (companyAdminPersistenceService.isDbConnected()) {
      const [agg] = await CompanyCustomerModel.aggregate([
        { $match: this.buildMongoCustomerMatch(tenantId) },
        {
          $addFields: {
            digits: {
              $reduce: {
                input: { $regexFindAll: { input: { $ifNull: ['$phone', ''] }, regex: '[0-9]+' } },
                initialValue: '',
                in: { $concat: ['$$value', '$$this.match'] },
              },
            },
            normalizedStatus: { $toUpper: { $ifNull: ['$status', 'ACTIVE'] } },
          },
        },
        {
          $addFields: {
            normalizedPhone: {
              $let: {
                vars: { len: { $strLenCP: '$digits' } },
                in: {
                  $cond: [
                    { $gte: ['$$len', 10] },
                    { $substrCP: ['$digits', { $subtract: ['$$len', 10] }, 10] },
                    '$digits',
                  ],
                },
              },
            },
          },
        },
        { $match: { normalizedPhone: { $regex: '^[6-9][0-9]{9}$' } } },
        { $sort: { updatedAt: -1, createdAt: -1, _id: -1 } },
        {
          $group: {
            _id: '$normalizedPhone',
            status: { $first: '$normalizedStatus' },
          },
        },
        {
          $group: {
            _id: null,
            totalCustomers: { $sum: 1 },
            activeCustomers: {
              $sum: { $cond: [{ $eq: ['$status', 'ACTIVE'] }, 1, 0] },
            },
            inactiveCustomers: {
              $sum: { $cond: [{ $ne: ['$status', 'ACTIVE'] }, 1, 0] },
            },
          },
        },
      ]).exec();

      return {
        totalCustomers: Number(agg?.totalCustomers || 0),
        activeCustomers: Number(agg?.activeCustomers || 0),
        inactiveCustomers: Number(agg?.inactiveCustomers || 0),
      };
    }

    const fallbackList = await this.listTenantCustomers(tenantId);
    const activeCustomers = fallbackList.filter(
      (c) => String(c.status || 'ACTIVE').toUpperCase() === 'ACTIVE'
    ).length;
    const totalCustomers = fallbackList.length;
    return {
      totalCustomers,
      activeCustomers,
      inactiveCustomers: totalCustomers - activeCustomers,
    };
  }

  async listTenantCustomers(tenantId: string): Promise<CompanyCustomerRecord[]> {
    await databaseService.ensureConnected();
    const dbConnected = companyAdminPersistenceService.isDbConnected();
    let sourceRecords: CompanyCustomerRecord[];

    if (dbConnected) {
      const docs = await CompanyCustomerModel.find(this.buildMongoCustomerMatch(tenantId))
        .sort({ updatedAt: -1, createdAt: -1 })
        .lean()
        .exec();

      sourceRecords = docs.map((d: any) => {
        const clean = { ...d };
        delete clean._id;
        delete clean.__v;
        return clean as CompanyCustomerRecord;
      });

      // Keep in-memory customer map aligned with live MongoDB tenant customers
      for (const [custId, existingCust] of Array.from(this.customers.entries())) {
        if (existingCust?.tenantId === tenantId && (existingCust.isMockSeed || !existingCust.isDeleted)) {
          this.customers.delete(custId);
        }
      }
      for (const rec of sourceRecords) {
        if (rec?.id) {
          this.customers.set(rec.id, rec);
        }
      }
    } else {
      sourceRecords = Array.from(this.customers.values()).filter((c) => c.tenantId === tenantId);
    }

    // Deduplicate by normalized 10-digit mobile phone (latest wins)
    const deduped = new Map<string, CompanyCustomerRecord>();
    for (const c of sourceRecords) {
      if (!this.isEligibleCustomerDoc(c, !dbConnected)) continue;
      const phoneKey = this.normalizeCustomerPhone(c.phone);
      if (!deduped.has(phoneKey)) {
        deduped.set(phoneKey, c);
      }
    }

    const customers = Array.from(deduped.values()).sort((a, b) =>
      String(b.createdAt || '').localeCompare(String(a.createdAt || ''))
    );

    return this.attachCustomerOrderMetrics(tenantId, customers);
  }

  private getParentOrderKey(order: any): string {
    return String(
      order?.parentOrderId || order?.customerOrderId || order?.orderNumber || order?.id || ''
    ).trim();
  }

  private isCountableCustomerOrder(order: any): boolean {
    const status = String(order?.status || '').toUpperCase();
    const paymentStatus = String(order?.paymentStatus || '').toUpperCase();
    if (
      status === 'CANCELLED' ||
      status === 'FAILED' ||
      status === 'PAYMENT_FAILED' ||
      paymentStatus === 'FAILED' ||
      paymentStatus === 'PAYMENT_FAILED'
    ) {
      return false;
    }
    return true;
  }

  private getDedupedParentOrders(tenantId: string): any[] {
    const rawOrders = this.getTenantOrders(tenantId);
    const byParent = new Map<string, any>();
    for (const o of rawOrders) {
      const key = this.getParentOrderKey(o);
      if (!key) continue;
      if (!byParent.has(key)) {
        byParent.set(key, o);
      }
    }
    return Array.from(byParent.values());
  }

  getCustomerOrders(tenantId: string, customer: CompanyCustomerRecord): any[] {
    const custId = String(customer?.id || '').trim();
    const custUserId = String((customer as any)?.userId || (customer as any)?.customerId || '').trim();
    const custPhone = this.normalizeCustomerPhone(customer?.phone);
    const custEmail = String(customer?.email || '').trim().toLowerCase();

    return this.getDedupedParentOrders(tenantId).filter((o) => {
      const oCustId = String(o?.customerId || '').trim();
      const oPhone = this.normalizeCustomerPhone(o?.customerPhone || o?.deliveryAddress?.mobile);
      const oEmail = String(o?.customerEmail || '').trim().toLowerCase();

      if (oCustId && (oCustId === custId || (custUserId && oCustId === custUserId))) {
        return true;
      }
      if (custPhone && oPhone && oPhone === custPhone) {
        return true;
      }
      if (custEmail && oEmail && oEmail === custEmail) {
        return true;
      }
      return false;
    });
  }

  attachCustomerOrderMetrics(
    tenantId: string,
    customers: CompanyCustomerRecord[]
  ): CompanyCustomerRecord[] {
    const parentOrders = this.getDedupedParentOrders(tenantId);

    return customers.map((c) => {
      const custId = String(c?.id || '').trim();
      const custUserId = String((c as any)?.userId || (c as any)?.customerId || '').trim();
      const custPhone = this.normalizeCustomerPhone(c?.phone);
      const custEmail = String(c?.email || '').trim().toLowerCase();

      const matched = parentOrders.filter((o) => {
        if (!this.isCountableCustomerOrder(o)) return false;
        const oCustId = String(o?.customerId || '').trim();
        const oPhone = this.normalizeCustomerPhone(o?.customerPhone || o?.deliveryAddress?.mobile);
        const oEmail = String(o?.customerEmail || '').trim().toLowerCase();

        if (oCustId && (oCustId === custId || (custUserId && oCustId === custUserId))) {
          return true;
        }
        if (custPhone && oPhone && oPhone === custPhone) {
          return true;
        }
        if (custEmail && oEmail && oEmail === custEmail) {
          return true;
        }
        return false;
      });

      const computedOrders = matched.length;
      const computedSpend = matched.reduce(
        (sum, o) => sum + Number(o?.totalAmount ?? o?.grandTotal ?? 0),
        0
      );

      if ((c as any).isMockSeed && computedOrders === 0) {
        return c;
      }

      return {
        ...c,
        totalOrders: computedOrders,
        totalSpend: computedSpend,
      };
    });
  }

  private async syncAlertsFromMongoIfConnected(tenantId?: string): Promise<void> {
    try {
      await databaseService.ensureConnected();
    } catch {
      return;
    }
    if (!platformPersistenceService.isDbConnected()) return;
    try {
      const query = tenantId ? { tenantId } : {};
      const dbAlerts = await CompanySystemAlertModel.find(query).lean().exec();
      if (!Array.isArray(dbAlerts) || dbAlerts.length === 0) return;

      const dbById = new Map<string, any>();
      for (const dbDoc of dbAlerts) {
        if (!dbDoc?.id) continue;
        const clean = { ...dbDoc };
        delete (clean as any)._id;
        delete (clean as any).__v;
        dbById.set(clean.id, clean);
      }

      // Merge DB truth into in-memory notificationAlerts without losing alerts created while offline
      for (let i = 0; i < this.notificationAlerts.length; i++) {
        const cur = this.notificationAlerts[i];
        const persisted = dbById.get(cur.id);
        if (persisted) {
          this.notificationAlerts[i] = {
            ...cur,
            ...persisted,
            isRead: Boolean(persisted.isRead),
          };
          dbById.delete(cur.id);
        }
      }
      for (const extra of dbById.values()) {
        this.notificationAlerts.push({
          ...extra,
          isRead: Boolean(extra.isRead),
        });
      }
      this.notificationAlerts.sort(
        (a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      );
    } catch (err: any) {
      this.logger.warn(`Failed syncing system alerts from MongoDB: ${err.message}`);
    }
  }

  getTenantAlerts(tenantId: string) {
    return this.notificationAlerts.filter((a) => a.tenantId === tenantId);
  }

  async getTenantAlertsAsync(tenantId: string) {
    await this.syncAlertsFromMongoIfConnected(tenantId);
    return this.getTenantAlerts(tenantId);
  }

  getUnreadAlertCount(tenantId: string): number {
    return this.getTenantAlerts(tenantId).filter((a) => !a.isRead).length;
  }

  async getUnreadAlertCountAsync(tenantId: string): Promise<number> {
    const alerts = await this.getTenantAlertsAsync(tenantId);
    return alerts.filter((a) => !a.isRead).length;
  }

  async markSystemAlertRead(
    tenantId: string,
    alertId: string,
    actor?: { id?: string; sub?: string; name?: string }
  ) {
    await this.syncAlertsFromMongoIfConnected(tenantId);
    let alert = this.notificationAlerts.find(
      (a) => a.id === alertId && a.tenantId === tenantId
    );
    if (!alert) {
      throw new NotFoundException(`System alert "${alertId}" not found.`);
    }

    if (!alert.isRead) {
      const nowIso = new Date().toISOString();
      alert.isRead = true;
      (alert as any).readAt = nowIso;
      if (actor?.sub || actor?.id) {
        (alert as any).readBy = actor.sub || actor.id;
      }
      if (actor?.name) {
        (alert as any).readByName = actor.name;
      }
      await databaseService.ensureConnected().catch(() => {});
      await platformPersistenceService.upsert(CompanySystemAlertModel, alert, 'id', {
        throwOnError: platformPersistenceService.isDbConnected(),
        retries: 2,
      });
    }

    return {
      alert,
      unreadCount: this.getUnreadAlertCount(tenantId),
    };
  }

  async markAllSystemAlertsRead(
    tenantId: string,
    actor?: { id?: string; sub?: string; name?: string }
  ) {
    await this.syncAlertsFromMongoIfConnected(tenantId);
    const nowIso = new Date().toISOString();
    let updatedCount = 0;
    await databaseService.ensureConnected().catch(() => {});
    for (const a of this.notificationAlerts) {
      if (a.tenantId === tenantId && !a.isRead) {
        a.isRead = true;
        (a as any).readAt = nowIso;
        if (actor?.sub || actor?.id) {
          (a as any).readBy = actor.sub || actor.id;
        }
        if (actor?.name) {
          (a as any).readByName = actor.name;
        }
        updatedCount += 1;
        await platformPersistenceService.upsert(CompanySystemAlertModel, a, 'id', {
          throwOnError: platformPersistenceService.isDbConnected(),
          retries: 2,
        });
      }
    }
    return {
      updatedCount,
      unreadCount: this.getUnreadAlertCount(tenantId),
    };
  }
}

export const companyAdminDataService = new CompanyAdminDataService();
