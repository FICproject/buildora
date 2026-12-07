import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import * as path from 'path';
import { dbStore } from '../../../database/store';
import {
  CompanySystemAlertModel,
  PlatformSupportCategoryModel,
  PlatformSupportSlaConfigModel,
  PlatformSupportTicketModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { membershipService } from '../../subscriptions/membership.service';

export type SupportSourceType = 'CUSTOMER' | 'VENDOR' | 'DELIVERY_PARTNER';

export type SupportTicketStatus =
  | 'NEW'
  | 'OPEN'
  | 'ASSIGNED'
  | 'IN_PROGRESS'
  | 'WAITING_FOR_CUSTOMER'
  | 'WAITING_FOR_VENDOR'
  | 'ESCALATED'
  | 'RESOLVED'
  | 'CLOSED'
  | 'REOPENED';

export type SupportTicketPriority = 'LOW' | 'NORMAL' | 'MEDIUM' | 'HIGH' | 'URGENT';

export interface SupportIssueTypeDef {
  id: string;
  code: string;
  name: string;
  requiresOrder?: boolean;
  isRefundRelated?: boolean;
  isActive: boolean;
  displayOrder: number;
}

export interface SupportCategoryConfigRecord {
  id: string;
  tenantId: string;
  code: string;
  name: string;
  description?: string;
  sourceType: 'CUSTOMER' | 'VENDOR';
  issueTypes: SupportIssueTypeDef[];
  isActive: boolean;
  displayOrder: number;
  updatedAt: string;
}

export interface SupportSlaConfigRecord {
  id: string;
  tenantId: string;
  categoryId?: string;
  categoryName?: string;
  priority: SupportTicketPriority;
  targetMinutes: number;
  escalationMinutes: number;
  isActive: boolean;
  updatedAt: string;
}

export interface SupportMessageAttachment {
  id: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  url?: string;
  uploadedAt?: string;
}

export interface UnifiedSupportMessage {
  id: string;
  ticketId: string;
  senderId: string;
  senderName: string;
  senderRole: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'SUPPORT_AGENT' | 'SYSTEM' | 'DELIVERY_PARTNER';
  sender?: string;
  message: string;
  text?: string;
  attachments?: SupportMessageAttachment[];
  visibility: 'EXTERNAL' | 'INTERNAL' | 'SYSTEM';
  readByAdmin?: boolean;
  readByRequester?: boolean;
  createdAt: string;
  timestamp: string;
}

export interface UnifiedSupportTicket extends Record<string, any> {
  id: string;
  ticketNumber: string;
  tenantId: string;
  sourceType: SupportSourceType;
  source?: SupportSourceType;
  customerId?: string;
  customerName?: string;
  customerEmail?: string;
  customerPhone?: string;
  vendorId?: string;
  vendorBusinessName?: string;
  vendorName?: string;
  partnerId?: string;
  createdBy: string;
  categoryId?: string;
  category: string;
  categoryName?: string;
  issueTypeId?: string;
  issueTypeName?: string;
  subject: string;
  description: string;
  relatedOrderId?: string;
  orderId?: string;
  relatedSubOrderId?: string;
  relatedProductId?: string;
  relatedProductName?: string;
  relatedProductImage?: string;
  orderedQuantity?: number;
  affectedQuantity?: number;
  relatedWarehouseId?: string;
  relatedWarehouseName?: string;
  relatedSettlementId?: string;
  paymentId?: string;
  membershipTransactionId?: string;
  preferredContactMethod?: 'IN_APP' | 'PHONE' | 'EMAIL';
  isRefundRequest?: boolean;
  priority: SupportTicketPriority;
  status: SupportTicketStatus;
  assignedTo?: string;
  assignedToName?: string;
  assignedAt?: string;
  isViewedByAdmin?: boolean;
  escalatedAt?: string;
  escalationReason?: string;
  resolutionNote?: string;
  attachments?: SupportMessageAttachment[];
  messages: UnifiedSupportMessage[];
  slaTargetMinutes?: number;
  slaDueAt?: string;
  createdAt: string;
  updatedAt: string;
  resolvedAt?: string;
  closedAt?: string;
}

const DEFAULT_TENANT_ID = 'tenant-buildora-blr';

const ALLOWED_STATUS_TRANSITIONS: Record<SupportTicketStatus, SupportTicketStatus[]> = {
  NEW: ['OPEN', 'ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  OPEN: ['ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  ASSIGNED: ['IN_PROGRESS', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  IN_PROGRESS: ['ASSIGNED', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  WAITING_FOR_CUSTOMER: ['IN_PROGRESS', 'ASSIGNED', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  WAITING_FOR_VENDOR: ['IN_PROGRESS', 'ASSIGNED', 'ESCALATED', 'RESOLVED', 'CLOSED'],
  ESCALATED: ['ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'RESOLVED', 'CLOSED'],
  RESOLVED: ['CLOSED', 'REOPENED', 'IN_PROGRESS'],
  CLOSED: ['REOPENED'],
  REOPENED: ['OPEN', 'ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_CUSTOMER', 'WAITING_FOR_VENDOR', 'ESCALATED', 'RESOLVED', 'CLOSED'],
};

const PRIORITY_ALIASES: Record<string, SupportTicketPriority> = {
  LOW: 'LOW',
  NORMAL: 'NORMAL',
  MEDIUM: 'NORMAL',
  HIGH: 'HIGH',
  URGENT: 'URGENT',
};

const SEED_CUSTOMER_CATEGORIES: Array<Omit<SupportCategoryConfigRecord, 'tenantId' | 'updatedAt'>> = [
  {
    id: 'scat-cust-order',
    code: 'ORDER',
    name: 'Order Related',
    description: 'Order confirmation, cancellation, modification, or incomplete items.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 1,
    issueTypes: [
      { id: 'sit-c-ord-not-conf', code: 'ORDER_NOT_CONFIRMED', name: 'Order Not Confirmed', requiresOrder: true, isActive: true, displayOrder: 1 },
      { id: 'sit-c-ord-cancel', code: 'ORDER_CANCELLATION', name: 'Order Cancellation', requiresOrder: true, isActive: true, displayOrder: 2 },
      { id: 'sit-c-ord-mod', code: 'ORDER_MODIFICATION', name: 'Order Modification', requiresOrder: true, isActive: true, displayOrder: 3 },
      { id: 'sit-c-ord-det', code: 'INCORRECT_ORDER_DETAILS', name: 'Incorrect Order Details', requiresOrder: true, isActive: true, displayOrder: 4 },
      { id: 'sit-c-ord-part', code: 'PARTIAL_ORDER_RECEIVED', name: 'Partial Order Received', requiresOrder: true, isActive: true, displayOrder: 5 },
      { id: 'sit-c-ord-not-rec', code: 'ORDER_NOT_RECEIVED', name: 'Order Not Received', requiresOrder: true, isActive: true, displayOrder: 6 },
      { id: 'sit-c-ord-stat', code: 'ORDER_STATUS_ISSUE', name: 'Order Status Issue', requiresOrder: true, isActive: true, displayOrder: 7 },
    ],
  },
  {
    id: 'scat-cust-product',
    code: 'PRODUCT',
    name: 'Product Related',
    description: 'Damaged, defective, missing, wrong material, or replacement queries.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 2,
    issueTypes: [
      { id: 'sit-c-prod-dmg', code: 'DAMAGED_PRODUCT', name: 'Damaged Product', requiresOrder: true, isActive: true, displayOrder: 1 },
      { id: 'sit-c-prod-def', code: 'DEFECTIVE_PRODUCT', name: 'Defective Product', requiresOrder: true, isActive: true, displayOrder: 2 },
      { id: 'sit-c-prod-wrong', code: 'WRONG_PRODUCT_DELIVERED', name: 'Wrong Product Delivered', requiresOrder: true, isActive: true, displayOrder: 3 },
      { id: 'sit-c-prod-miss', code: 'MISSING_PRODUCT', name: 'Missing Product', requiresOrder: true, isActive: true, displayOrder: 4 },
      { id: 'sit-c-prod-qual', code: 'PRODUCT_QUALITY_ISSUE', name: 'Product Quality Issue', requiresOrder: true, isActive: true, displayOrder: 5 },
      { id: 'sit-c-prod-spec', code: 'PRODUCT_SPECIFICATION_MISMATCH', name: 'Product Specification Mismatch', requiresOrder: true, isActive: true, displayOrder: 6 },
      { id: 'sit-c-prod-desc', code: 'PRODUCT_NOT_AS_DESCRIBED', name: 'Product Not as Described', requiresOrder: true, isActive: true, displayOrder: 7 },
      { id: 'sit-c-prod-repl', code: 'PRODUCT_REPLACEMENT_REQUEST', name: 'Product Replacement Request', requiresOrder: true, isActive: true, displayOrder: 8 },
      { id: 'sit-c-prod-ret', code: 'PRODUCT_RETURN_REQUEST', name: 'Product Return Request', requiresOrder: true, isRefundRelated: true, isActive: true, displayOrder: 9 },
    ],
  },
  {
    id: 'scat-cust-refund',
    code: 'REFUND',
    name: 'Refund & Payment',
    description: 'Refund requests, payment failures, duplicate charges, or GST invoice queries.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 3,
    issueTypes: [
      { id: 'sit-c-ref-req', code: 'REFUND_REQUEST', name: 'Refund Request', requiresOrder: true, isRefundRelated: true, isActive: true, displayOrder: 1 },
      { id: 'sit-c-ref-not-rec', code: 'REFUND_NOT_RECEIVED', name: 'Refund Not Received', requiresOrder: true, isRefundRelated: true, isActive: true, displayOrder: 2 },
      { id: 'sit-c-pay-ded', code: 'PAYMENT_DEDUCTED_ORDER_NOT_CONFIRMED', name: 'Payment Deducted but Order Not Confirmed', isActive: true, displayOrder: 3 },
      { id: 'sit-c-pay-dup', code: 'DUPLICATE_PAYMENT', name: 'Duplicate Payment', isRefundRelated: true, isActive: true, displayOrder: 4 },
      { id: 'sit-c-pay-fail', code: 'PAYMENT_FAILURE', name: 'Payment Failure', isActive: true, displayOrder: 5 },
      { id: 'sit-c-pay-amt', code: 'INCORRECT_AMOUNT_CHARGED', name: 'Incorrect Amount Charged', requiresOrder: true, isActive: true, displayOrder: 6 },
      { id: 'sit-c-pay-inv', code: 'INVOICE_GST_ISSUE', name: 'Invoice / GST Invoice Issue', requiresOrder: true, isActive: true, displayOrder: 7 },
    ],
  },
  {
    id: 'scat-cust-delivery',
    code: 'DELIVERY',
    name: 'Delivery Related',
    description: 'Delivery delays, vehicle access, offloading, or transit issues.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 4,
    issueTypes: [
      { id: 'sit-c-del-delay', code: 'DELIVERY_DELAY', name: 'Delivery Delay', requiresOrder: true, isActive: true, displayOrder: 1 },
      { id: 'sit-c-del-part', code: 'DELIVERY_PARTNER_ISSUE', name: 'Delivery Partner Issue', requiresOrder: true, isActive: true, displayOrder: 2 },
      { id: 'sit-c-del-loc', code: 'WRONG_DELIVERY_LOCATION', name: 'Wrong Delivery Location', requiresOrder: true, isActive: true, displayOrder: 3 },
      { id: 'sit-c-del-att', code: 'DELIVERY_ATTEMPT_ISSUE', name: 'Delivery Attempt Issue', requiresOrder: true, isActive: true, displayOrder: 4 },
      { id: 'sit-c-del-pkg', code: 'MISSING_PACKAGES', name: 'Missing Packages', requiresOrder: true, isActive: true, displayOrder: 5 },
      { id: 'sit-c-del-dmg', code: 'DAMAGED_DURING_DELIVERY', name: 'Damaged During Delivery', requiresOrder: true, isActive: true, displayOrder: 6 },
      { id: 'sit-c-del-chg', code: 'DELIVERY_CHARGES_ISSUE', name: 'Delivery Charges Issue', requiresOrder: true, isActive: true, displayOrder: 7 },
    ],
  },
  {
    id: 'scat-cust-account',
    code: 'ACCOUNT',
    name: 'Account & Membership',
    description: 'Login/OTP access, profile updates, wallet balance, membership, or coupon queries.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 5,
    issueTypes: [
      { id: 'sit-c-acc-otp', code: 'LOGIN_OTP_ISSUE', name: 'Login / OTP Issue', isActive: true, displayOrder: 1 },
      { id: 'sit-c-acc-access', code: 'ACCOUNT_ACCESS_ISSUE', name: 'Account Access Issue', isActive: true, displayOrder: 2 },
      { id: 'sit-c-acc-prof', code: 'PROFILE_UPDATE_ISSUE', name: 'Profile Update Issue', isActive: true, displayOrder: 3 },
      { id: 'sit-c-acc-mem', code: 'MEMBERSHIP_ISSUE', name: 'Membership Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-c-acc-wal', code: 'WALLET_ISSUE', name: 'Wallet Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-c-acc-cpn', code: 'COUPON_OFFER_ISSUE', name: 'Coupon / Offer Issue', isActive: true, displayOrder: 6 },
    ],
  },
  {
    id: 'scat-cust-other',
    code: 'OTHER',
    name: 'Other',
    description: 'General enquiry, technical website issue, or feedback.',
    sourceType: 'CUSTOMER',
    isActive: true,
    displayOrder: 6,
    issueTypes: [
      { id: 'sit-c-oth-gen', code: 'GENERAL_ENQUIRY', name: 'General Enquiry', isActive: true, displayOrder: 1 },
      { id: 'sit-c-oth-tech', code: 'WEBSITE_TECHNICAL_ISSUE', name: 'Website Technical Issue', isActive: true, displayOrder: 2 },
      { id: 'sit-c-oth-fb', code: 'FEEDBACK', name: 'Feedback', isActive: true, displayOrder: 3 },
      { id: 'sit-c-oth-other', code: 'OTHER_ISSUE', name: 'Other Issue', isActive: true, displayOrder: 4 },
    ],
  },
];

const SEED_VENDOR_CATEGORIES: Array<Omit<SupportCategoryConfigRecord, 'tenantId' | 'updatedAt'>> = [
  {
    id: 'scat-vnd-kyc',
    code: 'KYC_COMPLIANCE',
    name: 'Vendor Account & KYC',
    description: 'Registration, login/OTP, KYC verification, business documents, or account restrictions.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 1,
    issueTypes: [
      { id: 'sit-v-reg', code: 'REGISTRATION_ISSUE', name: 'Registration Issue', isActive: true, displayOrder: 1 },
      { id: 'sit-v-otp', code: 'LOGIN_OTP_ISSUE', name: 'Login / OTP Issue', isActive: true, displayOrder: 2 },
      { id: 'sit-v-kyc', code: 'KYC_VERIFICATION_ISSUE', name: 'KYC Verification Issue', isActive: true, displayOrder: 3 },
      { id: 'sit-v-doc', code: 'BUSINESS_DOCUMENT_ISSUE', name: 'Business Document Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-app', code: 'ACCOUNT_APPROVAL_ISSUE', name: 'Account Approval Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-rest', code: 'ACCOUNT_RESTRICTION_ISSUE', name: 'Account Restriction Issue', isActive: true, displayOrder: 6 },
    ],
  },
  {
    id: 'scat-vnd-catalog',
    code: 'CATALOG',
    name: 'Product Management',
    description: 'Product creation, approvals, rejections, images, or specifications.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 2,
    issueTypes: [
      { id: 'sit-v-p-cre', code: 'PRODUCT_CREATION_ISSUE', name: 'Product Creation Issue', isActive: true, displayOrder: 1 },
      { id: 'sit-v-p-pend', code: 'PRODUCT_APPROVAL_PENDING', name: 'Product Approval Pending', isActive: true, displayOrder: 2 },
      { id: 'sit-v-p-rej', code: 'PRODUCT_REJECTED', name: 'Product Rejected', isActive: true, displayOrder: 3 },
      { id: 'sit-v-p-edit', code: 'PRODUCT_EDITING_ISSUE', name: 'Product Editing Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-p-img', code: 'PRODUCT_IMAGE_UPLOAD_ISSUE', name: 'Product Image Upload Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-p-spec', code: 'PRODUCT_SPECIFICATION_ISSUE', name: 'Product Specification Issue', isActive: true, displayOrder: 6 },
      { id: 'sit-v-p-cat', code: 'PRODUCT_CATALOGUE_ISSUE', name: 'Product Catalogue Issue', isActive: true, displayOrder: 7 },
    ],
  },
  {
    id: 'scat-vnd-inventory',
    code: 'DARK_STORE_LOGISTICS',
    name: 'Inventory & Warehouse',
    description: 'Stock updates, warehouse registration, dispatch location mapping, and availability.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 3,
    issueTypes: [
      { id: 'sit-v-inv-upd', code: 'INVENTORY_UPDATE_ISSUE', name: 'Inventory Update Issue', isActive: true, displayOrder: 1 },
      { id: 'sit-v-inv-mis', code: 'STOCK_MISMATCH', name: 'Stock Mismatch', isActive: true, displayOrder: 2 },
      { id: 'sit-v-wh-reg', code: 'WAREHOUSE_REGISTRATION_ISSUE', name: 'Warehouse Registration Issue', isActive: true, displayOrder: 3 },
      { id: 'sit-v-wh-loc', code: 'DISPATCH_LOCATION_ISSUE', name: 'Dispatch Location Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-wh-map', code: 'LOCATION_MAPPING_ISSUE', name: 'Location Mapping Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-inv-avail', code: 'PRODUCT_AVAILABILITY_ISSUE', name: 'Product Availability Issue', isActive: true, displayOrder: 6 },
    ],
  },
  {
    id: 'scat-vnd-orders',
    code: 'ORDERS',
    name: 'Orders & Fulfilment',
    description: 'Incoming orders, acceptance, pickup readiness, dispatch riders, or cancellations.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 4,
    issueTypes: [
      { id: 'sit-v-o-new', code: 'NEW_ORDER_NOT_RECEIVED', name: 'New Order Not Received', isActive: true, displayOrder: 1 },
      { id: 'sit-v-o-acc', code: 'ORDER_ACCEPTANCE_ISSUE', name: 'Order Acceptance Issue', isActive: true, displayOrder: 2 },
      { id: 'sit-v-o-rej', code: 'ORDER_REJECTION_ISSUE', name: 'Order Rejection Issue', isActive: true, displayOrder: 3 },
      { id: 'sit-v-o-prep', code: 'ORDER_PREPARATION_ISSUE', name: 'Order Preparation Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-o-rdy', code: 'READY_FOR_PICKUP_ISSUE', name: 'Ready for Pickup Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-o-del', code: 'DELIVERY_PARTNER_ASSIGNMENT_ISSUE', name: 'Delivery Partner Assignment Issue', isActive: true, displayOrder: 6 },
      { id: 'sit-v-o-can', code: 'ORDER_CANCELLATION_ISSUE', name: 'Order Cancellation Issue', isActive: true, displayOrder: 7 },
      { id: 'sit-v-o-part', code: 'PARTIAL_FULFILMENT_ISSUE', name: 'Partial Fulfilment Issue', isActive: true, displayOrder: 8 },
    ],
  },
  {
    id: 'scat-vnd-finance',
    code: 'PAYMENT_SETTLEMENT',
    name: 'Payments & Settlements',
    description: 'Payout settlements, ledger mismatches, commissions, and GST payout invoices.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 5,
    issueTypes: [
      { id: 'sit-v-f-pay', code: 'VENDOR_PAYMENT_ISSUE', name: 'Vendor Payment Issue', isActive: true, displayOrder: 1 },
      { id: 'sit-v-f-pend', code: 'SETTLEMENT_PENDING', name: 'Settlement Pending', isActive: true, displayOrder: 2 },
      { id: 'sit-v-f-mis', code: 'SETTLEMENT_MISMATCH', name: 'Settlement Mismatch', isActive: true, displayOrder: 3 },
      { id: 'sit-v-f-com', code: 'COMMISSION_DEDUCTION_ISSUE', name: 'Commission Deduction Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-f-inv', code: 'INVOICE_ISSUE', name: 'Invoice Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-f-txn', code: 'TRANSACTION_HISTORY_ISSUE', name: 'Transaction History Issue', isActive: true, displayOrder: 6 },
    ],
  },
  {
    id: 'scat-vnd-tech',
    code: 'TECHNICAL',
    name: 'Platform & Technical',
    description: 'Website/app errors, API timeouts, notification delivery, or performance issues.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 6,
    issueTypes: [
      { id: 'sit-v-t-web', code: 'WEBSITE_ERROR', name: 'Website Error', isActive: true, displayOrder: 1 },
      { id: 'sit-v-t-app', code: 'APP_ERROR', name: 'App Error', isActive: true, displayOrder: 2 },
      { id: 'sit-v-t-api', code: 'API_LOADING_ISSUE', name: 'API / Loading Issue', isActive: true, displayOrder: 3 },
      { id: 'sit-v-t-not', code: 'NOTIFICATION_ISSUE', name: 'Notification Issue', isActive: true, displayOrder: 4 },
      { id: 'sit-v-t-perf', code: 'PERFORMANCE_ISSUE', name: 'Performance Issue', isActive: true, displayOrder: 5 },
      { id: 'sit-v-t-oth', code: 'OTHER_TECHNICAL_ISSUE', name: 'Other Technical Issue', isActive: true, displayOrder: 6 },
    ],
  },
  {
    id: 'scat-vnd-general',
    code: 'GENERAL',
    name: 'General',
    description: 'Business enquiries, policy clarification, or general partner feedback.',
    sourceType: 'VENDOR',
    isActive: true,
    displayOrder: 7,
    issueTypes: [
      { id: 'sit-v-g-enq', code: 'BUSINESS_ENQUIRY', name: 'Business Enquiry', isActive: true, displayOrder: 1 },
      { id: 'sit-v-g-pol', code: 'POLICY_CLARIFICATION', name: 'Policy Clarification', isActive: true, displayOrder: 2 },
      { id: 'sit-v-g-fb', code: 'FEEDBACK', name: 'Feedback', isActive: true, displayOrder: 3 },
      { id: 'sit-v-g-oth', code: 'OTHER_ISSUE', name: 'Other Issue', isActive: true, displayOrder: 4 },
    ],
  },
];

const SEED_SLA_CONFIGS: Array<Omit<SupportSlaConfigRecord, 'tenantId' | 'updatedAt'>> = [
  { id: 'sla-def-urgent', priority: 'URGENT', targetMinutes: 60, escalationMinutes: 45, isActive: true },
  { id: 'sla-def-high', priority: 'HIGH', targetMinutes: 240, escalationMinutes: 180, isActive: true },
  { id: 'sla-def-normal', priority: 'NORMAL', targetMinutes: 720, escalationMinutes: 540, isActive: true },
  { id: 'sla-def-low', priority: 'LOW', targetMinutes: 1440, escalationMinutes: 1080, isActive: true },
];

class SupportService {
  private readonly categories = new Map<string, SupportCategoryConfigRecord>();
  private readonly slaConfigs = new Map<string, SupportSlaConfigRecord>();
  private readonly attachmentOwners = new Map<string, { ownerId: string; role: string }>();
  private readonly idempotencyCache = new Map<string, UnifiedSupportTicket>();
  private initialized = false;

  private getVendorExports(): {
    vendorSupportTickets: any[];
    vendorRecords: Map<string, any>;
    vendorProducts: any[];
    vendorOrders: any[];
    vendorWarehouses: any[];
  } {
    // Lazy require avoids circular top-level imports with vendor.controller.ts
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    return require('../../vendors/controllers/vendor.controller');
  }

  async ensureInitialized(): Promise<void> {
    if (this.initialized) return;
    this.initialized = true;
    const nowIso = new Date().toISOString();

    for (const row of [...SEED_CUSTOMER_CATEGORIES, ...SEED_VENDOR_CATEGORIES]) {
      this.categories.set(row.id, {
        ...row,
        tenantId: DEFAULT_TENANT_ID,
        updatedAt: nowIso,
      });
    }
    for (const sla of SEED_SLA_CONFIGS) {
      this.slaConfigs.set(sla.id, {
        ...sla,
        tenantId: DEFAULT_TENANT_ID,
        updatedAt: nowIso,
      });
    }

    try {
      const [persistedCats, persistedSlas, persistedTickets] = await Promise.all([
        platformPersistenceService.loadAll<SupportCategoryConfigRecord>(PlatformSupportCategoryModel),
        platformPersistenceService.loadAll<SupportSlaConfigRecord>(PlatformSupportSlaConfigModel),
        platformPersistenceService.loadAll<any>(PlatformSupportTicketModel),
      ]);

      for (const cat of persistedCats) {
        if (cat?.id) this.categories.set(cat.id, cat);
      }
      for (const sla of persistedSlas) {
        if (sla?.id) this.slaConfigs.set(sla.id, sla);
      }
      if (persistedTickets.length > 0) {
        const { vendorSupportTickets } = this.getVendorExports();
        for (const raw of persistedTickets) {
          if (!raw?.id) continue;
          const normalized = this.normalizeTicketRecord(raw);
          if (normalized.sourceType === 'VENDOR' || (normalized.vendorId && !normalized.customerId && normalized.source !== 'DELIVERY_PARTNER')) {
            const vIdx = vendorSupportTickets.findIndex((t) => t.id === normalized.id);
            if (vIdx >= 0) vendorSupportTickets[vIdx] = { ...vendorSupportTickets[vIdx], ...normalized };
            else vendorSupportTickets.push(normalized);
          } else {
            const custTickets = dbStore.tickets as any[];
            const cIdx = custTickets.findIndex((t: any) => t.id === normalized.id);
            if (cIdx >= 0) custTickets[cIdx] = { ...custTickets[cIdx], ...normalized };
            else custTickets.push(normalized);
          }
        }
      }
    } catch {
      // Fall back gracefully to in-memory seed state
    }
  }

  registerAttachmentOwner(storageKey: string, ownerId: string, role: string): void {
    this.attachmentOwners.set(storageKey, { ownerId, role });
  }

  getAttachmentOwner(storageKey: string) {
    return this.attachmentOwners.get(storageKey);
  }

  normalizePriority(raw?: string): SupportTicketPriority {
    const up = String(raw || 'NORMAL').trim().toUpperCase();
    return PRIORITY_ALIASES[up] || 'NORMAL';
  }

  normalizeTicketRecord(raw: any): UnifiedSupportTicket {
    const sourceType: SupportSourceType =
      raw.sourceType ||
      raw.source ||
      (raw.partnerId ? 'DELIVERY_PARTNER' : raw.vendorId && !raw.customerId ? 'VENDOR' : 'CUSTOMER');

    const messages: UnifiedSupportMessage[] = Array.isArray(raw.messages)
      ? raw.messages.map((m: any, idx: number) => ({
          id: String(m.id || `msg-${raw.id}-${idx + 1}`),
          ticketId: String(raw.id),
          senderId: String(m.senderId || raw.customerId || raw.vendorId || 'system'),
          senderName: String(m.senderName || m.sender || m.senderRole || 'User'),
          senderRole: (m.senderRole || m.sender || 'CUSTOMER').toUpperCase(),
          sender: m.sender || m.senderName || m.senderRole,
          message: String(m.message || m.text || ''),
          text: String(m.text || m.message || ''),
          attachments: Array.isArray(m.attachments) ? m.attachments : undefined,
          visibility:
            m.visibility === 'INTERNAL' || m.visibility === 'SYSTEM'
              ? m.visibility
              : 'EXTERNAL',
          readByAdmin: Boolean(m.readByAdmin),
          readByRequester: Boolean(m.readByRequester),
          createdAt: String(m.createdAt || m.timestamp || raw.createdAt || new Date().toISOString()),
          timestamp: String(m.timestamp || m.createdAt || raw.createdAt || new Date().toISOString()),
        }))
      : [];

    const cleanStatus = String(raw.status || 'NEW').trim().toUpperCase() as SupportTicketStatus;
    const priority = this.normalizePriority(raw.priority);
    const isRefundReq = Boolean(raw.isRefundRequest ?? raw.refundRequested);
    const refundStat = isRefundReq ? (raw.refundStatus || 'PENDING_REVIEW') : undefined;

    return {
      ...raw,
      tenantId: raw.tenantId || DEFAULT_TENANT_ID,
      sourceType,
      source: sourceType,
      createdBy: String(raw.createdBy || raw.customerId || raw.vendorId || raw.partnerId || 'system'),
      relatedOrderId: raw.relatedOrderId || raw.orderId,
      orderId: raw.orderId || raw.relatedOrderId,
      categoryLabel: raw.categoryLabel || raw.categoryName,
      issueTypeLabel: raw.issueTypeLabel || raw.issueTypeName,
      isRefundRequest: isRefundReq,
      refundRequested: isRefundReq,
      refundStatus: refundStat,
      assignedToId: raw.assignedToId || raw.assignedTo,
      resolutionSummary: raw.resolutionSummary || raw.resolutionNote,
      priority,
      status: cleanStatus,
      messages,
      isViewedByAdmin: raw.isViewedByAdmin !== undefined ? Boolean(raw.isViewedByAdmin) : cleanStatus !== 'NEW',
    };
  }

  /**
   * Strips all INTERNAL Admin notes & admin-only metadata before returning to Customer or Vendor.
   */
  sanitizeTicketForRequester(rawTicket: any): UnifiedSupportTicket {
    const t = this.normalizeTicketRecord(rawTicket);
    const externalMessages = t.messages.filter((m) => m.visibility !== 'INTERNAL');
    const copy: any = {
      ...t,
      messages: externalMessages,
    };
    delete copy.internalNotes;
    delete copy.isViewedByAdmin;
    delete copy.escalationReason;
    return copy;
  }

  private getAllTicketsRaw(tenantId: string): UnifiedSupportTicket[] {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const { vendorSupportTickets, vendorRecords } = this.getVendorExports();
    const tenantVendors = companyAdminDataService.getTenantVendors(cleanTenant);
    const vendorNameMap = new Map(tenantVendors.map((v) => [v.id, v.businessName]));

    const seen = new Set<string>();
    const combined: UnifiedSupportTicket[] = [];

    for (const t of dbStore.tickets as any[]) {
      if (!t?.id || seen.has(t.id)) continue;
      if ((t.tenantId || DEFAULT_TENANT_ID) !== cleanTenant) continue;
      seen.add(t.id);
      combined.push(this.normalizeTicketRecord(t));
    }

    for (const vt of vendorSupportTickets as any[]) {
      if (!vt?.id || seen.has(vt.id)) continue;
      if ((vt.tenantId || DEFAULT_TENANT_ID) !== cleanTenant) continue;
      seen.add(vt.id);
      const vRec = vt.vendorId ? vendorRecords.get(vt.vendorId) : undefined;
      const resolvedVendorName =
        vt.vendorBusinessName ||
        vt.vendorName ||
        vendorNameMap.get(vt.vendorId) ||
        vRec?.storeName ||
        vRec?.name ||
        'Vendor';
      combined.push(
        this.normalizeTicketRecord({
          ...vt,
          sourceType: 'VENDOR',
          source: 'VENDOR',
          vendorBusinessName: resolvedVendorName,
          vendorName: resolvedVendorName,
        })
      );
    }

    return combined.sort(
      (a, b) =>
        new Date(b.updatedAt || b.createdAt || 0).getTime() -
        new Date(a.updatedAt || a.createdAt || 0).getTime()
    );
  }

  private findTicketLocation(idOrNumber: string): {
    ticket: UnifiedSupportTicket;
    bucket: 'CUSTOMER_OR_PARTNER' | 'VENDOR';
    index: number;
  } | null {
    const { vendorSupportTickets } = this.getVendorExports();
    const cleanNeedle = String(idOrNumber || '').trim();
    const cIdx = dbStore.tickets.findIndex(
      (t: any) => t.id === cleanNeedle || t.ticketNumber === cleanNeedle
    );
    if (cIdx >= 0) {
      return {
        ticket: this.normalizeTicketRecord(dbStore.tickets[cIdx]),
        bucket: 'CUSTOMER_OR_PARTNER',
        index: cIdx,
      };
    }
    const vIdx = vendorSupportTickets.findIndex(
      (t: any) => t.id === cleanNeedle || t.ticketNumber === cleanNeedle
    );
    if (vIdx >= 0) {
      return {
        ticket: this.normalizeTicketRecord({
          ...vendorSupportTickets[vIdx],
          sourceType: 'VENDOR',
          source: 'VENDOR',
        }),
        bucket: 'VENDOR',
        index: vIdx,
      };
    }
    return null;
  }

  private async saveTicket(
    ticket: UnifiedSupportTicket,
    bucket: 'CUSTOMER_OR_PARTNER' | 'VENDOR',
    index?: number
  ): Promise<UnifiedSupportTicket> {
    if (bucket === 'VENDOR') {
      const { vendorSupportTickets } = this.getVendorExports();
      if (index !== undefined && index >= 0) {
        vendorSupportTickets[index] = ticket;
      } else {
        const existingIdx = vendorSupportTickets.findIndex((t) => t.id === ticket.id);
        if (existingIdx >= 0) vendorSupportTickets[existingIdx] = ticket;
        else vendorSupportTickets.unshift(ticket);
      }
    } else {
      if (index !== undefined && index >= 0) {
        dbStore.tickets[index] = ticket as any;
      } else {
        const existingIdx = dbStore.tickets.findIndex((t: any) => t.id === ticket.id);
        if (existingIdx >= 0) dbStore.tickets[existingIdx] = ticket as any;
        else dbStore.tickets.unshift(ticket as any);
      }
    }
    await platformPersistenceService.upsert(PlatformSupportTicketModel, ticket);
    return ticket;
  }

  computeSlaMetrics(ticket: UnifiedSupportTicket) {
    const tenantId = ticket.tenantId || DEFAULT_TENANT_ID;
    const priority = this.normalizePriority(ticket.priority);
    const activeSlas = Array.from(this.slaConfigs.values()).filter(
      (s) => s.tenantId === tenantId && s.isActive
    );
    const matched =
      activeSlas.find(
        (s) =>
          s.categoryId &&
          ticket.categoryId &&
          s.categoryId === ticket.categoryId &&
          s.priority === priority
      ) ||
      activeSlas.find((s) => !s.categoryId && s.priority === priority) ||
      SEED_SLA_CONFIGS.find((s) => s.priority === priority) ||
      SEED_SLA_CONFIGS[2];

    const targetMinutes = Number(ticket.slaTargetMinutes || matched.targetMinutes || 720);
    const createdMs = new Date(ticket.createdAt || Date.now()).getTime();
    const dueMs = createdMs + targetMinutes * 60_000;
    const endReferenceMs =
      ticket.status === 'RESOLVED' || ticket.status === 'CLOSED'
        ? new Date(ticket.resolvedAt || ticket.closedAt || ticket.updatedAt || Date.now()).getTime()
        : Date.now();
    const elapsedMinutes = Math.max(0, Math.floor((endReferenceMs - createdMs) / 60_000));
    const remainingMinutes = Math.floor((dueMs - endReferenceMs) / 60_000);
    const isTerminal = ticket.status === 'RESOLVED' || ticket.status === 'CLOSED';
    const isOverdue = !isTerminal && remainingMinutes < 0;

    return {
      slaTargetMinutes: targetMinutes,
      slaDueAt: new Date(dueMs).toISOString(),
      elapsedMinutes,
      remainingMinutes,
      isOverdue,
    };
  }

  async getCategories(
    sourceType?: 'CUSTOMER' | 'VENDOR',
    tenantId = DEFAULT_TENANT_ID,
    includeInactive = false
  ) {
    await this.ensureInitialized();
    return Array.from(this.categories.values())
      .filter((c) => c.tenantId === tenantId)
      .filter((c) => (!sourceType ? true : c.sourceType === sourceType))
      .filter((c) => (includeInactive ? true : c.isActive))
      .sort((a, b) => a.displayOrder - b.displayOrder)
      .map((c) => ({
        ...c,
        issueTypes: (c.issueTypes || [])
          .filter((it) => (includeInactive ? true : it.isActive))
          .sort((a, b) => a.displayOrder - b.displayOrder),
      }));
  }

  async upsertCategory(
    tenantId: string,
    payload: Partial<SupportCategoryConfigRecord> & { id?: string }
  ): Promise<SupportCategoryConfigRecord> {
    await this.ensureInitialized();
    const cleanName = String(payload.name || '').trim();
    const cleanSource = payload.sourceType === 'VENDOR' ? 'VENDOR' : 'CUSTOMER';
    if (!cleanName) throw new BadRequestException('Category name is required.');

    const id = payload.id || `scat-${cleanSource.toLowerCase()}-${Date.now()}`;
    const existing = this.categories.get(id);
    const code = String(payload.code || existing?.code || cleanName.toUpperCase().replace(/[^A-Z0-9]+/g, '_')).trim();
    const rawIssues = Array.isArray(payload.issueTypes) ? payload.issueTypes : existing?.issueTypes || [];
    const issueTypes: SupportIssueTypeDef[] = rawIssues.map((it, idx) => ({
      id: it.id || `sit-${Date.now()}-${idx}`,
      code: String(it.code || it.name || '').trim().toUpperCase().replace(/[^A-Z0-9]+/g, '_'),
      name: String(it.name || '').trim(),
      requiresOrder: Boolean(it.requiresOrder),
      isRefundRelated: Boolean(it.isRefundRelated),
      isActive: it.isActive !== false,
      displayOrder: Number(it.displayOrder ?? idx + 1),
    })).filter((it) => it.name.length > 0);

    const record: SupportCategoryConfigRecord = {
      id,
      tenantId: tenantId || DEFAULT_TENANT_ID,
      code,
      name: cleanName,
      description: String(payload.description ?? existing?.description ?? '').trim(),
      sourceType: existing?.sourceType || cleanSource,
      issueTypes,
      isActive: payload.isActive !== undefined ? Boolean(payload.isActive) : (existing?.isActive ?? true),
      displayOrder: Number(payload.displayOrder ?? existing?.displayOrder ?? this.categories.size + 1),
      updatedAt: new Date().toISOString(),
    };

    this.categories.set(record.id, record);
    await platformPersistenceService.upsert(PlatformSupportCategoryModel, record);
    return record;
  }

  async getSlaConfigs(tenantId = DEFAULT_TENANT_ID) {
    await this.ensureInitialized();
    return Array.from(this.slaConfigs.values())
      .filter((s) => s.tenantId === tenantId)
      .sort((a, b) => a.targetMinutes - b.targetMinutes);
  }

  async upsertSlaConfig(
    tenantId: string,
    payload: { id?: string; categoryId?: string; priority: string; targetMinutes: number; escalationMinutes?: number; isActive?: boolean }
  ): Promise<SupportSlaConfigRecord> {
    await this.ensureInitialized();
    const priority = this.normalizePriority(payload.priority);
    const targetMinutes = Math.max(15, Number(payload.targetMinutes) || 240);
    const escalationMinutes = Math.max(10, Number(payload.escalationMinutes) || Math.floor(targetMinutes * 0.75));
    const cat = payload.categoryId ? this.categories.get(payload.categoryId) : undefined;
    const id = payload.id || `sla-${payload.categoryId || 'def'}-${priority.toLowerCase()}`;
    const record: SupportSlaConfigRecord = {
      id,
      tenantId: tenantId || DEFAULT_TENANT_ID,
      categoryId: payload.categoryId || undefined,
      categoryName: cat?.name,
      priority,
      targetMinutes,
      escalationMinutes,
      isActive: payload.isActive !== false,
      updatedAt: new Date().toISOString(),
    };
    this.slaConfigs.set(id, record);
    await platformPersistenceService.upsert(PlatformSupportSlaConfigModel, record);
    return record;
  }

  private resolveCategoryAndIssueType(
    sourceType: 'CUSTOMER' | 'VENDOR',
    tenantId: string,
    categoryInput?: string,
    issueTypeInput?: string
  ) {
    const pool = Array.from(this.categories.values()).filter(
      (c) => c.tenantId === tenantId && c.sourceType === sourceType && c.isActive
    );
    const catNeedle = String(categoryInput || '').trim().toLowerCase();
    const matchedCat =
      pool.find(
        (c) =>
          c.id.toLowerCase() === catNeedle ||
          c.code.toLowerCase() === catNeedle ||
          c.name.toLowerCase() === catNeedle
      ) || pool[pool.length - 1];

    const issueNeedle = String(issueTypeInput || '').trim().toLowerCase();
    const matchedIssue = matchedCat?.issueTypes.find(
      (it) =>
        it.isActive &&
        (it.id.toLowerCase() === issueNeedle ||
          it.code.toLowerCase() === issueNeedle ||
          it.name.toLowerCase() === issueNeedle)
    );

    return {
      categoryId: matchedCat?.id,
      categoryCode: matchedCat?.code || String(categoryInput || 'OTHER').trim().toUpperCase(),
      categoryName: matchedCat?.name || String(categoryInput || 'General'),
      issueTypeId: matchedIssue?.id || (issueTypeInput ? String(issueTypeInput).trim() : undefined),
      issueTypeCode: matchedIssue?.code,
      issueTypeName: matchedIssue?.name || (issueTypeInput ? String(issueTypeInput).trim() : undefined),
      isRefundRelated: Boolean(
        matchedIssue?.isRefundRelated ||
          matchedCat?.code === 'REFUND' ||
          issueNeedle.includes('refund') ||
          issueNeedle.includes('return')
      ),
    };
  }

  private pushAdminBellAlert(params: {
    tenantId: string;
    ticket: UnifiedSupportTicket;
    title: string;
    message: string;
    severity: 'INFO' | 'WARNING';
  }) {
    const nowIso = new Date().toISOString();
    const alertId = `alt-tkt-${params.ticket.id}-${Date.now()}`;
    const targetLink = `/support/tickets/${encodeURIComponent(params.ticket.id)}`;
    const alertRecord = {
      id: alertId,
      tenantId: params.tenantId,
      type: 'SUPPORT' as const,
      title: params.title,
      message: params.message,
      severity: params.severity,
      isRead: false,
      createdAt: nowIso,
      link: targetLink,
      actionUrl: targetLink,
      ticketId: params.ticket.id,
      ticketNumber: params.ticket.ticketNumber,
      sourceType: params.ticket.sourceType,
    };
    companyAdminDataService.notificationAlerts.unshift(alertRecord);
    if (companyAdminDataService.notificationAlerts.length > 200) {
      companyAdminDataService.notificationAlerts.length = 200;
    }
    void platformPersistenceService
      .upsert(CompanySystemAlertModel, alertRecord)
      .catch(() => {});
  }

  async createCustomerTicket(
    customer: { sub: string; name?: string; email?: string; phone?: string; tenantId?: string },
    body: any,
    sanitizeAttachmentsFn: (raw: any, ownerId: string) => SupportMessageAttachment[],
    idempotencyKey?: string
  ): Promise<{ duplicatePrevented: boolean; ticket: UnifiedSupportTicket }> {
    await this.ensureInitialized();
    const tenantId = customer.tenantId || DEFAULT_TENANT_ID;
    const subject = String(body?.subject || '').trim();
    const description = String(body?.description || '').trim();
    if (subject.length < 3 || subject.length > 200) {
      throw new BadRequestException('Subject must be between 3 and 200 characters.');
    }
    if (description.length < 5 || description.length > 4000) {
      throw new BadRequestException('Description must be between 5 and 4000 characters.');
    }

    const idemKey = idempotencyKey ? `${customer.sub}:${idempotencyKey}` : '';
    if (idemKey && this.idempotencyCache.has(idemKey)) {
      return {
        duplicatePrevented: true,
        ticket: this.sanitizeTicketForRequester(this.idempotencyCache.get(idemKey)!),
      };
    }

    const resolvedCat = this.resolveCategoryAndIssueType(
      'CUSTOMER',
      tenantId,
      body?.categoryId || body?.category,
      body?.issueTypeId || body?.issueType
    );
    const priority = this.normalizePriority(body?.priority);

    const recentDup = dbStore.tickets.find((t: any) => {
      if (t.customerId !== customer.sub) return false;
      const ageMs = Date.now() - new Date(t.createdAt || 0).getTime();
      return (
        ageMs >= 0 &&
        ageMs < 15000 &&
        String(t.subject || '').trim() === subject &&
        String(t.description || '').trim() === description
      );
    });
    if (recentDup) {
      return {
        duplicatePrevented: true,
        ticket: this.sanitizeTicketForRequester(recentDup),
      };
    }

    let cleanOrderId = body?.relatedOrderId || body?.orderId ? String(body.relatedOrderId || body.orderId).trim() : undefined;
    let relatedProductId = body?.relatedProductId || body?.productId ? String(body.relatedProductId || body.productId).trim() : undefined;
    let relatedProductName: string | undefined;
    let relatedProductImage: string | undefined;
    let orderedQuantity: number | undefined;
    let affectedQuantity: number | undefined;
    let relatedVendorId: string | undefined;
    let relatedSubOrderId: string | undefined;

    if (cleanOrderId) {
      const matchedOrder = dbStore.orders.find(
        (o: any) => o.id === cleanOrderId || o.orderNumber === cleanOrderId
      ) as any;
      if (!matchedOrder) {
        throw new BadRequestException(`Order '${cleanOrderId}' was not found for your account.`);
      }
      const isSeedCustomer = customer.sub === 'cust-9876543210' || customer.sub === 'cust-demo-1';
      const ownsOrder = matchedOrder.customerId ? matchedOrder.customerId === customer.sub : isSeedCustomer;
      if (!ownsOrder) {
        throw new ForbiddenException('You cannot create a support ticket for another customer’s order.');
      }
      cleanOrderId = matchedOrder.orderNumber || matchedOrder.id;

      if (relatedProductId) {
        const orderItems: any[] = Array.isArray(matchedOrder.items) ? matchedOrder.items : [];
        const matchedItem = orderItems.find(
          (it: any) => it.productId === relatedProductId || it.id === relatedProductId || it.sku === relatedProductId
        );
        if (!matchedItem) {
          throw new BadRequestException('Selected product does not belong to the specified order.');
        }
        relatedProductId = matchedItem.productId || matchedItem.id;
        relatedProductName = matchedItem.name;
        relatedProductImage = matchedItem.image || undefined;
        orderedQuantity = Math.max(1, Number(matchedItem.quantity || 1));
        relatedVendorId = matchedItem.vendorId || matchedOrder.vendorId;

        if (body?.affectedQuantity !== undefined && body?.affectedQuantity !== null && body?.affectedQuantity !== '') {
          const parsedAffected = Number(body.affectedQuantity);
          if (!Number.isFinite(parsedAffected) || parsedAffected < 1 || parsedAffected > orderedQuantity) {
            throw new BadRequestException(`Affected quantity must be between 1 and ${orderedQuantity}.`);
          }
          affectedQuantity = Math.floor(parsedAffected);
        }

        const splits: any[] = Array.isArray(matchedOrder.vendorSplits) ? matchedOrder.vendorSplits : [];
        const matchedSplit = splits.find(
          (sp: any) =>
            (relatedVendorId && sp.vendorId === relatedVendorId) ||
            (Array.isArray(sp.items) && sp.items.some((i: any) => i.productId === relatedProductId))
        );
        if (matchedSplit) {
          relatedSubOrderId = matchedSplit.vendorOrderId || matchedSplit.id;
          relatedVendorId = matchedSplit.vendorId || relatedVendorId;
        }
      }
    } else if (relatedProductId) {
      const { vendorProducts } = this.getVendorExports();
      const prod: any =
        vendorProducts.find((p: any) => p.id === relatedProductId || p.slug === relatedProductId) ||
        dbStore.products.find((p) => p.id === relatedProductId || p.slug === relatedProductId);
      if (prod) {
        relatedProductId = prod.id;
        relatedProductName = prod.name;
        relatedProductImage = prod.images?.[0];
        relatedVendorId = prod.vendorId;
      }
    }

    const membershipTxId = body?.membershipTransactionId
      ? String(body.membershipTransactionId).trim()
      : undefined;
    if (membershipTxId) {
      const mTx = membershipService.findTransaction({ transactionId: membershipTxId });
      if (mTx && mTx.customerId !== customer.sub) {
        throw new ForbiddenException('You cannot reference another customer’s membership transaction.');
      }
    }

    const attachments = sanitizeAttachmentsFn(body?.attachments, customer.sub);
    const id = `tkt-${Date.now()}`;
    const ticketNumber = `TKT-${new Date().getFullYear()}-${Math.floor(1000 + Math.random() * 9000)}`;
    const nowIso = new Date().toISOString();
    const customerName = customer.name || String(body?.customerName || 'Customer').trim();

    const slaTemp = this.computeSlaMetrics({
      tenantId,
      categoryId: resolvedCat.categoryId,
      priority,
      createdAt: nowIso,
      status: 'NEW',
    } as UnifiedSupportTicket);

    const ticket: UnifiedSupportTicket = {
      id,
      ticketNumber,
      tenantId,
      sourceType: 'CUSTOMER',
      source: 'CUSTOMER',
      customerId: customer.sub,
      customerName,
      customerEmail: customer.email,
      customerPhone: customer.phone,
      vendorId: relatedVendorId,
      createdBy: customer.sub,
      categoryId: resolvedCat.categoryId,
      category: resolvedCat.categoryCode,
      categoryName: resolvedCat.categoryName,
      issueTypeId: resolvedCat.issueTypeId,
      issueTypeName: resolvedCat.issueTypeName,
      subject,
      description,
      relatedOrderId: cleanOrderId,
      orderId: cleanOrderId,
      relatedSubOrderId,
      relatedProductId,
      relatedProductName,
      relatedProductImage,
      orderedQuantity,
      affectedQuantity,
      paymentId: body?.paymentId ? String(body.paymentId).trim() : undefined,
      membershipTransactionId: membershipTxId,
      preferredContactMethod: ['IN_APP', 'PHONE', 'EMAIL', 'WHATSAPP'].includes(String(body?.preferredContactMethod || '').toUpperCase())
        ? (String(body.preferredContactMethod).toUpperCase() as any)
        : 'IN_APP',
      isRefundRequest: resolvedCat.isRefundRelated,
      priority,
      status: 'NEW',
      isViewedByAdmin: false,
      attachments,
      slaTargetMinutes: slaTemp.slaTargetMinutes,
      slaDueAt: slaTemp.slaDueAt,
      createdAt: nowIso,
      updatedAt: nowIso,
      messages: [
        {
          id: `msg-${Date.now()}-1`,
          ticketId: id,
          senderId: customer.sub,
          senderName: customerName,
          senderRole: 'CUSTOMER',
          sender: 'CUSTOMER',
          message: description,
          text: description,
          attachments: attachments.length > 0 ? attachments : undefined,
          visibility: 'EXTERNAL',
          readByAdmin: false,
          readByRequester: true,
          createdAt: nowIso,
          timestamp: nowIso,
        },
      ],
    };

    await this.saveTicket(ticket, 'CUSTOMER_OR_PARTNER');
    if (idemKey) this.idempotencyCache.set(idemKey, ticket);

    const issueSummary = resolvedCat.issueTypeName || resolvedCat.categoryName;
    const alertTitle = `New Customer Support Ticket • ${ticketNumber}`;
    const alertMessage = `${customerName} • ${issueSummary}${cleanOrderId ? ` • Order ${cleanOrderId}` : ''}`;

    this.pushAdminBellAlert({
      tenantId,
      ticket,
      title: alertTitle,
      message: alertMessage,
      severity: priority === 'HIGH' || priority === 'URGENT' ? 'WARNING' : 'INFO',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SUPPORT',
      title: alertTitle,
      message: alertMessage,
      severity: priority === 'HIGH' || priority === 'URGENT' ? 'WARNING' : 'INFO',
      actionUrl: `/support/tickets?ticketId=${encodeURIComponent(ticket.id)}`,
      metadata: {
        dedupKey: `new-ticket-admin-${ticket.id}`,
        ticketId: ticket.id,
        ticketNumber,
        sourceType: 'CUSTOMER',
        orderId: cleanOrderId,
      },
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'CUSTOMER',
      recipientId: customer.sub,
      type: 'SUPPORT',
      title: `Ticket ${ticketNumber} Received`,
      message: `We have received your request "${subject}" and our support team will respond shortly.`,
      severity: 'INFO',
      actionUrl: `/support/${encodeURIComponent(ticket.id)}`,
      metadata: {
        dedupKey: `new-ticket-cust-${ticket.id}`,
        ticketId: ticket.id,
        ticketNumber,
      },
    });

    realtimeBus.emitToAdmin('support.ticket.created', { ticket: { ...ticket, ...this.computeSlaMetrics(ticket) } }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: customer.sub,
      actorName: customerName,
      actorRole: 'CUSTOMER',
      action: 'SUPPORT_TICKET_CREATED',
      module: 'Support',
      entityType: 'SupportTicket',
      entityId: ticket.id,
      details: `Customer created ticket ${ticketNumber} (${issueSummary}).`,
    });

    return { duplicatePrevented: false, ticket: this.sanitizeTicketForRequester(ticket) };
  }

  async createVendorTicket(
    vendor: { id: string; storeName?: string; name?: string; tenantId?: string },
    body: any
  ): Promise<UnifiedSupportTicket> {
    await this.ensureInitialized();
    const tenantId = vendor.tenantId || DEFAULT_TENANT_ID;
    const cleanSubject = String(body?.subject || '').trim();
    const cleanDescription = String(body?.description || '').trim();
    if (cleanSubject.length < 3 || cleanSubject.length > 200) {
      throw new BadRequestException('Ticket subject must be between 3 and 200 characters.');
    }
    if (cleanDescription.length < 5 || cleanDescription.length > 4000) {
      throw new BadRequestException('Ticket description must be between 5 and 4000 characters.');
    }

    const { vendorSupportTickets, vendorProducts, vendorOrders, vendorWarehouses } = this.getVendorExports();
    const resolvedCat = this.resolveCategoryAndIssueType(
      'VENDOR',
      tenantId,
      body?.categoryId || body?.category,
      body?.issueTypeId || body?.issueType
    );
    const priority = this.normalizePriority(body?.priority);

    const nowMs = Date.now();
    const recentDuplicate = vendorSupportTickets.find((t) => {
      if (t.vendorId !== vendor.id) return false;
      const ageMs = nowMs - new Date(t.createdAt || 0).getTime();
      return (
        ageMs >= 0 &&
        ageMs <= 120000 &&
        String(t.subject || '').trim().toLowerCase() === cleanSubject.toLowerCase() &&
        String(t.category || '').trim().toUpperCase() === resolvedCat.categoryCode
      );
    });
    if (recentDuplicate) {
      throw new ConflictException(
        `A similar support ticket (${recentDuplicate.ticketNumber}) was just submitted. Please reply inside it instead.`
      );
    }

    let relatedOrderId = body?.relatedOrderId ? String(body.relatedOrderId).trim() : undefined;
    if (relatedOrderId) {
      const ownsOrder =
        vendorOrders.some((o: any) => (o.id === relatedOrderId || o.orderNumber === relatedOrderId) && o.vendorId === vendor.id) ||
        dbStore.orders.some(
          (o: any) =>
            (o.id === relatedOrderId || o.orderNumber === relatedOrderId) &&
            (o.vendorId === vendor.id ||
              (Array.isArray(o.vendorSplits) && o.vendorSplits.some((sp: any) => sp.vendorId === vendor.id)))
        );
      if (!ownsOrder) {
        throw new ForbiddenException('You can only link orders associated with your vendor account.');
      }
    }

    let relatedProductId = body?.relatedProductId ? String(body.relatedProductId).trim() : undefined;
    let relatedProductName: string | undefined;
    if (relatedProductId) {
      const vp = vendorProducts.find(
        (p: any) => (p.id === relatedProductId || p.sku === relatedProductId) && p.vendorId === vendor.id
      );
      if (!vp) {
        throw new ForbiddenException('You can only link products belonging to your vendor catalogue.');
      }
      relatedProductId = vp.id;
      relatedProductName = vp.name;
    }

    let relatedWarehouseId = body?.relatedWarehouseId ? String(body.relatedWarehouseId).trim() : undefined;
    let relatedWarehouseName: string | undefined;
    if (relatedWarehouseId) {
      const wh = vendorWarehouses.find(
        (w: any) => w.id === relatedWarehouseId && (!w.vendorId || w.vendorId === vendor.id)
      );
      if (wh) {
        relatedWarehouseName = wh.name || wh.city;
      }
    }

    const attachments: SupportMessageAttachment[] = Array.isArray(body?.attachments)
      ? body.attachments
          .filter((a: any) => a && typeof a.storageKey === 'string' && a.storageKey.trim())
          .slice(0, 5)
          .map((a: any) => ({
            id: a.id || `att-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
            fileName: String(a.fileName || a.storageKey).trim(),
            mimeType: String(a.mimeType || 'application/octet-stream'),
            fileSize: Number(a.fileSize || 0),
            storageKey: path.basename(String(a.storageKey).trim()),
            url:
              a.url ||
              `/api/v1/vendor/support/attachments/${encodeURIComponent(path.basename(String(a.storageKey).trim()))}`,
          }))
      : [];

    const nowIso = new Date().toISOString();
    const id = `tkt-${Date.now()}`;
    const ticketNumber = `TKT-${new Date().getFullYear()}-${Math.floor(1000 + Math.random() * 9000)}`;
    const vendorName = vendor.storeName || vendor.name || 'Vendor Partner';

    const slaTemp = this.computeSlaMetrics({
      tenantId,
      categoryId: resolvedCat.categoryId,
      priority,
      createdAt: nowIso,
      status: 'NEW',
    } as UnifiedSupportTicket);

    const ticket: UnifiedSupportTicket = {
      id,
      ticketNumber,
      tenantId,
      sourceType: 'VENDOR',
      source: 'VENDOR',
      vendorId: vendor.id,
      vendorBusinessName: vendorName,
      vendorName,
      createdBy: vendor.id,
      categoryId: resolvedCat.categoryId,
      category: resolvedCat.categoryCode,
      categoryName: resolvedCat.categoryName,
      issueTypeId: resolvedCat.issueTypeId,
      issueTypeName: resolvedCat.issueTypeName,
      subject: cleanSubject,
      description: cleanDescription,
      relatedOrderId,
      orderId: relatedOrderId,
      relatedProductId,
      relatedProductName,
      relatedWarehouseId,
      relatedWarehouseName,
      relatedSettlementId: body?.relatedSettlementId ? String(body.relatedSettlementId).trim() : undefined,
      priority,
      status: 'NEW',
      isViewedByAdmin: false,
      attachments: attachments.length > 0 ? attachments : undefined,
      slaTargetMinutes: slaTemp.slaTargetMinutes,
      slaDueAt: slaTemp.slaDueAt,
      createdAt: nowIso,
      updatedAt: nowIso,
      messages: [
        {
          id: `msg-${Date.now()}-1`,
          ticketId: id,
          senderId: vendor.id,
          senderName: vendorName,
          senderRole: 'VENDOR',
          sender: vendorName,
          message: cleanDescription,
          text: cleanDescription,
          attachments: attachments.length > 0 ? attachments : undefined,
          visibility: 'EXTERNAL',
          readByAdmin: false,
          readByRequester: true,
          createdAt: nowIso,
          timestamp: nowIso,
        },
      ],
    };

    await this.saveTicket(ticket, 'VENDOR');

    const issueSummary = resolvedCat.issueTypeName || resolvedCat.categoryName;
    const alertTitle = `New Vendor Support Ticket • ${ticketNumber}`;
    const alertMessage = `${vendorName} • ${issueSummary} — ${cleanSubject}`;

    this.pushAdminBellAlert({
      tenantId,
      ticket,
      title: alertTitle,
      message: alertMessage,
      severity: priority === 'HIGH' || priority === 'URGENT' ? 'WARNING' : 'INFO',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SUPPORT',
      title: alertTitle,
      message: alertMessage,
      severity: priority === 'HIGH' || priority === 'URGENT' ? 'WARNING' : 'INFO',
      actionUrl: `/support/tickets?ticketId=${encodeURIComponent(ticket.id)}`,
      metadata: {
        dedupKey: `new-ticket-admin-${ticket.id}`,
        ticketId: ticket.id,
        ticketNumber,
        sourceType: 'VENDOR',
        vendorId: vendor.id,
      },
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'SUPPORT',
      title: `Ticket ${ticketNumber} Created`,
      message: `${cleanSubject} has been received by BUILDORA Partner Support.`,
      severity: 'INFO',
      actionUrl: `/support?ticketId=${encodeURIComponent(ticket.id)}`,
      metadata: {
        dedupKey: `new-ticket-vendor-${ticket.id}`,
        ticketId: ticket.id,
        ticketNumber,
      },
    });

    realtimeBus.emitToAdmin('support.ticket.created', { ticket: { ...ticket, ...this.computeSlaMetrics(ticket) } }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: vendor.id,
      actorName: vendorName,
      actorRole: 'VENDOR',
      action: 'SUPPORT_TICKET_CREATED',
      module: 'Support',
      entityType: 'SupportTicket',
      entityId: ticket.id,
      details: `Vendor created ticket ${ticketNumber} (${issueSummary}).`,
    });

    return this.sanitizeTicketForRequester(ticket);
  }

  async addRequesterReply(params: {
    idOrNumber: string;
    actorId: string;
    actorName: string;
    actorRole: 'CUSTOMER' | 'VENDOR';
    message: string;
    attachments?: SupportMessageAttachment[];
  }): Promise<{ messageRecord: UnifiedSupportMessage; ticket: UnifiedSupportTicket }> {
    await this.ensureInitialized();
    const loc = this.findTicketLocation(params.idOrNumber);
    if (!loc) throw new NotFoundException('Support ticket not found.');

    const { ticket, bucket, index } = loc;
    if (params.actorRole === 'CUSTOMER') {
      const isSeedCust = params.actorId === 'cust-9876543210' || params.actorId === 'cust-demo-1';
      const owns = ticket.customerId ? ticket.customerId === params.actorId : isSeedCust;
      if (!owns) throw new ForbiddenException('You do not have permission to post to this ticket.');
    } else if (ticket.vendorId !== params.actorId) {
      throw new ForbiddenException('Access denied: support ticket belongs to another vendor.');
    }

    if (ticket.status === 'CLOSED') {
      throw new BadRequestException('This support ticket is closed. Please create a new ticket or request reopening.');
    }

    const cleanMessage = String(params.message || '').trim();
    const attachments = Array.isArray(params.attachments) ? params.attachments : [];
    if (!cleanMessage && attachments.length === 0) {
      throw new BadRequestException('Please enter a reply message or attach a file.');
    }

    const nowIso = new Date().toISOString();
    const msg: UnifiedSupportMessage = {
      id: `msg-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      ticketId: ticket.id,
      senderId: params.actorId,
      senderName: params.actorName,
      senderRole: params.actorRole,
      sender: params.actorName,
      message: cleanMessage || 'Attached file(s)',
      text: cleanMessage || 'Attached file(s)',
      attachments: attachments.length > 0 ? attachments : undefined,
      visibility: 'EXTERNAL',
      readByAdmin: false,
      readByRequester: true,
      createdAt: nowIso,
      timestamp: nowIso,
    };

    ticket.messages.push(msg);
    if (ticket.status === 'WAITING_FOR_CUSTOMER' || ticket.status === 'WAITING_FOR_VENDOR') {
      ticket.status = 'IN_PROGRESS';
    } else if (ticket.status === 'RESOLVED') {
      ticket.status = 'REOPENED';
    }
    ticket.isViewedByAdmin = false;
    ticket.updatedAt = nowIso;

    await this.saveTicket(ticket, bucket, index);

    const tenantId = ticket.tenantId || DEFAULT_TENANT_ID;
    this.pushAdminBellAlert({
      tenantId,
      ticket,
      title: `Ticket Reply • ${ticket.ticketNumber}`,
      message: `${params.actorName} replied: ${msg.message.slice(0, 100)}`,
      severity: 'INFO',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SUPPORT',
      title: `New Reply on ${ticket.ticketNumber}`,
      message: `${params.actorName}: ${msg.message.slice(0, 120)}`,
      severity: 'INFO',
      actionUrl: `/support/tickets?ticketId=${encodeURIComponent(ticket.id)}`,
      metadata: {
        dedupKey: `reply-admin-${ticket.id}-${msg.id}`,
        ticketId: ticket.id,
        ticketNumber: ticket.ticketNumber,
        replyFrom: params.actorRole,
      },
    });

    realtimeBus.emitToAdmin('support.ticket.updated', { ticketId: ticket.id, ticketNumber: ticket.ticketNumber, replyFrom: params.actorRole }, tenantId);

    return {
      messageRecord: msg,
      ticket: this.sanitizeTicketForRequester(ticket),
    };
  }

  async listRequesterTickets(params: {
    actorRole: 'CUSTOMER' | 'VENDOR';
    actorId: string;
    status?: string;
    category?: string;
    issueType?: string;
    search?: string;
    page?: number;
    limit?: number;
  }) {
    await this.ensureInitialized();
    const { vendorSupportTickets } = this.getVendorExports();
    const pool =
      params.actorRole === 'VENDOR'
        ? vendorSupportTickets.filter((t) => t.vendorId === params.actorId)
        : dbStore.tickets.filter((t: any) => {
            const isSeedCust = params.actorId === 'cust-9876543210' || params.actorId === 'cust-demo-1';
            return t.customerId ? t.customerId === params.actorId : isSeedCust;
          });

    const sanitizedPool = pool
      .map((t) => this.sanitizeTicketForRequester(t))
      .sort(
        (a, b) =>
          new Date(b.updatedAt || b.createdAt || 0).getTime() -
          new Date(a.updatedAt || a.createdAt || 0).getTime()
      );

    const statusCounts = {
      all: sanitizedPool.length,
      open: sanitizedPool.filter((t) => ['NEW', 'OPEN', 'ASSIGNED', 'REOPENED'].includes(t.status)).length,
      inProgress: sanitizedPool.filter((t) => ['IN_PROGRESS', 'ESCALATED'].includes(t.status)).length,
      waitingAdmin: sanitizedPool.filter((t) => ['NEW', 'OPEN', 'ASSIGNED', 'IN_PROGRESS', 'REOPENED'].includes(t.status)).length,
      waitingCustomer: sanitizedPool.filter((t) => t.status === 'WAITING_FOR_CUSTOMER' || t.status === 'WAITING_FOR_VENDOR').length,
      resolved: sanitizedPool.filter((t) => t.status === 'RESOLVED').length,
      closed: sanitizedPool.filter((t) => t.status === 'CLOSED').length,
    };

    let filtered = [...sanitizedPool];
    const st = String(params.status || 'ALL').trim().toUpperCase();
    if (st && st !== 'ALL') {
      if (st === 'OPEN_ALL') {
        filtered = filtered.filter((t) => ['NEW', 'OPEN', 'ASSIGNED', 'REOPENED'].includes(t.status));
      } else if (st === 'WAITING_ON_ME') {
        filtered = filtered.filter((t) => t.status === 'WAITING_FOR_CUSTOMER' || t.status === 'WAITING_FOR_VENDOR');
      } else {
        filtered = filtered.filter((t) => t.status === st);
      }
    }

    const cat = String(params.category || 'ALL').trim().toUpperCase();
    if (cat && cat !== 'ALL') {
      filtered = filtered.filter(
        (t) =>
          String(t.category || '').toUpperCase() === cat ||
          String(t.categoryId || '').toUpperCase() === cat
      );
    }

    const itNeedle = String(params.issueType || 'ALL').trim().toUpperCase();
    if (itNeedle && itNeedle !== 'ALL') {
      filtered = filtered.filter(
        (t) =>
          String(t.issueTypeId || '').toUpperCase() === itNeedle ||
          String(t.issueTypeName || '').toUpperCase() === itNeedle
      );
    }

    const q = String(params.search || '').trim().toLowerCase();
    if (q) {
      filtered = filtered.filter(
        (t) =>
          String(t.ticketNumber || '').toLowerCase().includes(q) ||
          String(t.id || '').toLowerCase().includes(q) ||
          String(t.subject || '').toLowerCase().includes(q) ||
          String(t.description || '').toLowerCase().includes(q) ||
          String(t.relatedOrderId || '').toLowerCase().includes(q) ||
          String(t.relatedProductName || '').toLowerCase().includes(q)
      );
    }

    const total = filtered.length;
    const hasPagination = Number.isFinite(params.page) && Number.isFinite(params.limit) && (params.page || 0) >= 1 && (params.limit || 0) >= 1;
    const page = hasPagination ? Math.floor(params.page!) : 1;
    const limit = hasPagination ? Math.min(50, Math.floor(params.limit!)) : Math.max(1, total);
    const data = hasPagination ? filtered.slice((page - 1) * limit, page * limit) : filtered;

    return {
      data,
      statusCounts,
      meta: {
        total,
        page,
        limit: hasPagination ? limit : total,
        totalPages: hasPagination ? Math.max(1, Math.ceil(total / limit)) : 1,
        hasMore: hasPagination ? page * limit < total : false,
      },
    };
  }

  async getRequesterTicketById(
    actorRole: 'CUSTOMER' | 'VENDOR',
    actorId: string,
    idOrNumber: string
  ): Promise<UnifiedSupportTicket> {
    await this.ensureInitialized();
    const loc = this.findTicketLocation(idOrNumber);
    if (!loc) throw new NotFoundException('Support ticket not found.');
    const { ticket, bucket, index } = loc;

    if (actorRole === 'CUSTOMER') {
      const isSeedCust = actorId === 'cust-9876543210' || actorId === 'cust-demo-1';
      const owns = ticket.customerId ? ticket.customerId === actorId : isSeedCust;
      if (!owns) throw new ForbiddenException('You do not have permission to view this ticket.');
    } else if (ticket.vendorId !== actorId) {
      throw new ForbiddenException('Access denied: support ticket belongs to another vendor.');
    }

    let changed = false;
    for (const m of ticket.messages) {
      if (m.visibility !== 'INTERNAL' && !m.readByRequester) {
        m.readByRequester = true;
        changed = true;
      }
    }
    if (changed) {
      await this.saveTicket(ticket, bucket, index);
    }

    return this.sanitizeTicketForRequester(ticket);
  }

  // ==================== COMPANY ADMIN OPERATIONS ====================

  async listAdminTickets(
    tenantId: string,
    query: {
      sourceType?: string;
      ticketId?: string;
      categoryId?: string;
      issueTypeId?: string;
      priority?: string;
      status?: string;
      assignedTo?: string;
      createdDate?: string;
      updatedDate?: string;
      relatedOrderId?: string;
      relatedProduct?: string;
      vendorName?: string;
      overdueOnly?: string;
      search?: string;
      page?: string;
      limit?: string;
    }
  ) {
    await this.ensureInitialized();
    const allWithSla = this.getAllTicketsRaw(tenantId).map((t) => ({
      ...t,
      ...this.computeSlaMetrics(t),
    }));

    const waitingCustomerCount = allWithSla.filter((t) => t.status === 'WAITING_FOR_CUSTOMER').length;
    const waitingVendorCount = allWithSla.filter((t) => t.status === 'WAITING_FOR_VENDOR').length;
    const kpis = {
      total: allWithSla.length,
      newCount: allWithSla.filter((t) => t.status === 'NEW' || !t.isViewedByAdmin).length,
      openCount: allWithSla.filter((t) => t.status === 'OPEN' || t.status === 'ASSIGNED' || t.status === 'REOPENED').length,
      inProgressCount: allWithSla.filter((t) => t.status === 'IN_PROGRESS').length,
      waitingCustomerCount,
      waitingForCustomerCount: waitingCustomerCount,
      waitingVendorCount,
      waitingForVendorCount: waitingVendorCount,
      escalatedCount: allWithSla.filter((t) => t.status === 'ESCALATED').length,
      resolvedCount: allWithSla.filter((t) => t.status === 'RESOLVED').length,
      closedCount: allWithSla.filter((t) => t.status === 'CLOSED').length,
      overdueCount: allWithSla.filter((t) => t.isOverdue).length,
    };

    let filtered = [...allWithSla];
    const src = String(query.sourceType || 'ALL').trim().toUpperCase();
    if (src && src !== 'ALL') {
      filtered = filtered.filter((t) => t.sourceType === src);
    }
    if (query.ticketId?.trim()) {
      const n = query.ticketId.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.id).toLowerCase().includes(n) ||
          String(t.ticketNumber).toLowerCase().includes(n)
      );
    }
    if (query.categoryId && query.categoryId !== 'ALL') {
      const c = query.categoryId.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.categoryId || '').toLowerCase() === c ||
          String(t.category || '').toLowerCase() === c
      );
    }
    if (query.issueTypeId && query.issueTypeId !== 'ALL') {
      const it = query.issueTypeId.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.issueTypeId || '').toLowerCase() === it ||
          String(t.issueTypeName || '').toLowerCase() === it
      );
    }
    if (query.priority && query.priority !== 'ALL') {
      const p = this.normalizePriority(query.priority);
      filtered = filtered.filter((t) => t.priority === p);
    }
    if (query.status && query.status !== 'ALL') {
      const st = query.status.trim().toUpperCase();
      if (st === 'OVERDUE') {
        filtered = filtered.filter((t) => t.isOverdue);
      } else {
        filtered = filtered.filter((t) => t.status === st);
      }
    }
    if (query.overdueOnly === 'true' || query.overdueOnly === '1') {
      filtered = filtered.filter((t) => t.isOverdue);
    }
    if (query.assignedTo && query.assignedTo !== 'ALL') {
      if (query.assignedTo === 'UNASSIGNED') {
        filtered = filtered.filter((t) => !t.assignedTo);
      } else {
        filtered = filtered.filter((t) => t.assignedTo === query.assignedTo);
      }
    }
    if (query.createdDate) {
      filtered = filtered.filter((t) => String(t.createdAt || '').startsWith(query.createdDate!));
    }
    if (query.updatedDate) {
      filtered = filtered.filter((t) => String(t.updatedAt || '').startsWith(query.updatedDate!));
    }
    if (query.relatedOrderId?.trim()) {
      const oq = query.relatedOrderId.trim().toLowerCase();
      filtered = filtered.filter((t) => String(t.relatedOrderId || '').toLowerCase().includes(oq));
    }
    if (query.relatedProduct?.trim()) {
      const pq = query.relatedProduct.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.relatedProductId || '').toLowerCase().includes(pq) ||
          String(t.relatedProductName || '').toLowerCase().includes(pq)
      );
    }
    if (query.vendorName?.trim()) {
      const vq = query.vendorName.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.vendorBusinessName || t.vendorName || '').toLowerCase().includes(vq) ||
          String(t.vendorId || '').toLowerCase().includes(vq)
      );
    }
    if (query.search?.trim()) {
      const q = query.search.trim().toLowerCase();
      filtered = filtered.filter(
        (t) =>
          String(t.ticketNumber || '').toLowerCase().includes(q) ||
          String(t.id || '').toLowerCase().includes(q) ||
          String(t.subject || '').toLowerCase().includes(q) ||
          String(t.customerName || '').toLowerCase().includes(q) ||
          String(t.vendorBusinessName || t.vendorName || '').toLowerCase().includes(q) ||
          String(t.relatedOrderId || '').toLowerCase().includes(q) ||
          String(t.relatedProductName || '').toLowerCase().includes(q)
      );
    }

    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(query.limit) || 20));
    const total = filtered.length;
    const totalPages = Math.max(1, Math.ceil(total / limit));
    const items = filtered.slice((page - 1) * limit, page * limit);

    const agents = Array.from(companyAdminDataService.adminUsers.values())
      .filter((u) => u.tenantId === tenantId && u.status === 'ACTIVE')
      .map((u) => ({ id: u.id, name: u.name, email: u.email, role: u.role }));

    return {
      items,
      kpis,
      agents,
      meta: { total, page, limit, totalPages },
    };
  }

  async getAdminTicketDetail(tenantId: string, idOrNumber: string) {
    await this.ensureInitialized();
    const loc = this.findTicketLocation(idOrNumber);
    if (!loc) throw new NotFoundException('Support ticket not found.');
    const { ticket, bucket, index } = loc;
    if ((ticket.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Cross-tenant support ticket access denied.');
    }

    let modified = false;
    if (!ticket.isViewedByAdmin) {
      ticket.isViewedByAdmin = true;
      if (ticket.status === 'NEW') {
        ticket.status = 'OPEN';
      }
      modified = true;
    }
    for (const m of ticket.messages) {
      if (!m.readByAdmin) {
        m.readByAdmin = true;
        modified = true;
      }
    }
    if (modified) {
      await this.saveTicket(ticket, bucket, index);
    }

    const { vendorRecords, vendorProducts } = this.getVendorExports();
    const customer = ticket.customerId
      ? companyAdminDataService.customers.get(ticket.customerId)
      : undefined;
    const vendor = ticket.vendorId ? vendorRecords.get(ticket.vendorId) : undefined;
    const relatedOrder = ticket.relatedOrderId
      ? (dbStore.orders.find(
          (o: any) => o.id === ticket.relatedOrderId || o.orderNumber === ticket.relatedOrderId
        ) as any)
      : undefined;
    const relatedSubOrder =
      relatedOrder && Array.isArray(relatedOrder.vendorSplits)
        ? relatedOrder.vendorSplits.find(
            (sp: any) =>
              (ticket.relatedSubOrderId && (sp.vendorOrderId === ticket.relatedSubOrderId || sp.id === ticket.relatedSubOrderId)) ||
              (ticket.vendorId && sp.vendorId === ticket.vendorId)
          )
        : undefined;
    const relatedProduct = ticket.relatedProductId
      ? vendorProducts.find((p: any) => p.id === ticket.relatedProductId) ||
        dbStore.products.find((p) => p.id === ticket.relatedProductId)
      : undefined;

    return {
      ticket: {
        ...ticket,
        ...this.computeSlaMetrics(ticket),
      },
      customerInfo:
        ticket.sourceType === 'CUSTOMER'
          ? {
              id: ticket.customerId,
              name: ticket.customerName || customer?.name || 'Customer',
              email: ticket.customerEmail || customer?.email,
              phone: ticket.customerPhone || customer?.phone,
              companyName: (customer as any)?.companyName,
            }
          : null,
      vendorInfo: ticket.vendorId
        ? {
            id: ticket.vendorId,
            businessName:
              ticket.vendorBusinessName ||
              vendor?.storeName ||
              vendor?.name ||
              ticket.vendorName ||
              'Vendor',
            email: vendor?.email,
            phone: vendor?.phone,
            city: vendor?.businessInfo?.city || vendor?.city,
            status: vendor?.status,
          }
        : null,
      orderInfo: relatedOrder
        ? {
            orderId: relatedOrder.id,
            orderNumber: relatedOrder.orderNumber,
            status: relatedOrder.status,
            paymentStatus: relatedOrder.paymentStatus,
            paymentMethod: relatedOrder.paymentMethod,
            grandTotal: relatedOrder.grandTotal ?? relatedOrder.totalAmount,
            createdAt: relatedOrder.createdAt,
            deliveryAddress: relatedOrder.deliveryAddress,
            estimatedDeliveryTime: relatedOrder.estimatedDeliveryTime,
            subOrder: relatedSubOrder || null,
            items: relatedOrder.items || [],
          }
        : null,
      productInfo: ticket.relatedProductId
        ? {
            id: ticket.relatedProductId,
            name: ticket.relatedProductName || relatedProduct?.name,
            sku: relatedProduct?.sku,
            image: ticket.relatedProductImage || relatedProduct?.images?.[0],
            vendorId: ticket.vendorId || relatedProduct?.vendorId,
            orderedQuantity: ticket.orderedQuantity,
            affectedQuantity: ticket.affectedQuantity,
          }
        : null,
    };
  }

  async adminUpdateTicket(
    tenantId: string,
    admin: { sub: string; name: string; role: string },
    idOrNumber: string,
    patch: {
      status?: string;
      priority?: string;
      assignedTo?: string;
      resolutionNote?: string;
      resolutionSummary?: string;
      escalationReason?: string;
    },
    ipAddress = '127.0.0.1'
  ) {
    if (patch.resolutionSummary !== undefined && patch.resolutionNote === undefined) {
      patch.resolutionNote = patch.resolutionSummary;
    }
    await this.ensureInitialized();
    const loc = this.findTicketLocation(idOrNumber);
    if (!loc) throw new NotFoundException('Support ticket not found.');
    const { ticket, bucket, index } = loc;
    if ((ticket.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Cross-tenant support ticket access denied.');
    }

    const nowIso = new Date().toISOString();
    const previousStatus = ticket.status;
    let notifyRequesterMessage = '';
    let assignedAgentChanged = false;

    if (patch.assignedTo !== undefined) {
      const cleanAgentId = String(patch.assignedTo || '').trim();
      if (!cleanAgentId) {
        ticket.assignedTo = undefined;
        ticket.assignedToName = undefined;
      } else {
        const agent = companyAdminDataService.adminUsers.get(cleanAgentId);
        if (!agent || agent.tenantId !== tenantId || agent.status !== 'ACTIVE') {
          throw new BadRequestException('Selected support agent is inactive or not in this company.');
        }
        assignedAgentChanged = ticket.assignedTo !== agent.id;
        ticket.assignedTo = agent.id;
        ticket.assignedToName = agent.name;
        ticket.assignedAt = nowIso;
        if (ticket.status === 'NEW' || ticket.status === 'OPEN') {
          ticket.status = 'ASSIGNED';
        }
        ticket.messages.push({
          id: `msg-${Date.now()}-sys-assign`,
          ticketId: ticket.id,
          senderId: 'SYSTEM',
          senderName: 'System',
          senderRole: 'SYSTEM',
          sender: 'System',
          message: `Ticket assigned to ${agent.name} (${agent.role.replace(/_/g, ' ')}).`,
          text: `Ticket assigned to ${agent.name}.`,
          visibility: 'SYSTEM',
          readByAdmin: true,
          readByRequester: false,
          createdAt: nowIso,
          timestamp: nowIso,
        });
      }
    }

    if (patch.priority !== undefined) {
      ticket.priority = this.normalizePriority(patch.priority);
      const sla = this.computeSlaMetrics(ticket);
      ticket.slaTargetMinutes = sla.slaTargetMinutes;
      ticket.slaDueAt = sla.slaDueAt;
    }

    if (patch.status !== undefined) {
      const nextStatus = String(patch.status).trim().toUpperCase() as SupportTicketStatus;
      if (!ALLOWED_STATUS_TRANSITIONS[nextStatus]) {
        throw new BadRequestException(`Unsupported ticket status: ${nextStatus}`);
      }
      if (nextStatus === 'WAITING_FOR_CUSTOMER' && ticket.sourceType !== 'CUSTOMER') {
        throw new BadRequestException('WAITING_FOR_CUSTOMER status applies only to Customer tickets.');
      }
      if (nextStatus === 'WAITING_FOR_VENDOR' && ticket.sourceType !== 'VENDOR') {
        throw new BadRequestException('WAITING_FOR_VENDOR status applies only to Vendor tickets.');
      }
      if (nextStatus !== ticket.status) {
        const allowedNext = ALLOWED_STATUS_TRANSITIONS[ticket.status] || [];
        if (!allowedNext.includes(nextStatus)) {
          throw new BadRequestException(`Invalid status transition from ${ticket.status} to ${nextStatus}.`);
        }
        ticket.status = nextStatus;
        if (nextStatus === 'RESOLVED') ticket.resolvedAt = nowIso;
        if (nextStatus === 'CLOSED') ticket.closedAt = nowIso;
        if (nextStatus === 'ESCALATED') {
          ticket.escalatedAt = nowIso;
          ticket.escalationReason = patch.escalationReason || 'Escalated for supervisor review';
        }
        const statusMsg = `Ticket status updated from ${previousStatus} to ${nextStatus}.`;
        ticket.messages.push({
          id: `msg-${Date.now()}-sys-st`,
          ticketId: ticket.id,
          senderId: 'SYSTEM',
          senderName: 'System',
          senderRole: 'SYSTEM',
          sender: 'System',
          message: statusMsg,
          text: statusMsg,
          visibility: 'SYSTEM',
          readByAdmin: true,
          readByRequester: false,
          createdAt: nowIso,
          timestamp: nowIso,
        });
        notifyRequesterMessage = patch.resolutionNote?.trim() || statusMsg;
      }
    }

    if (patch.resolutionNote && patch.resolutionNote.trim()) {
      const cleanNote = patch.resolutionNote.trim();
      ticket.resolutionNote = cleanNote;
      ticket.messages.push({
        id: `msg-${Date.now()}-ext`,
        ticketId: ticket.id,
        senderId: admin.sub,
        senderName: admin.name || 'Support Team',
        senderRole: 'ADMIN',
        sender: admin.name || 'Support Team',
        message: cleanNote,
        text: cleanNote,
        visibility: 'EXTERNAL',
        readByAdmin: true,
        readByRequester: false,
        createdAt: nowIso,
        timestamp: nowIso,
      });
      notifyRequesterMessage = cleanNote;
    }

    ticket.isViewedByAdmin = true;
    ticket.updatedAt = nowIso;
    await this.saveTicket(ticket, bucket, index);

    if (assignedAgentChanged && ticket.assignedTo) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: ticket.assignedTo,
        type: 'SUPPORT',
        title: `Assigned Ticket ${ticket.ticketNumber}`,
        message: `You were assigned ticket ${ticket.ticketNumber}: ${ticket.subject}`,
        severity: 'INFO',
        actionUrl: `/support/tickets?ticketId=${encodeURIComponent(ticket.id)}`,
        metadata: { dedupKey: `assign-${ticket.id}-${ticket.assignedTo}-${nowIso}`, ticketId: ticket.id },
      });
    }

    if (notifyRequesterMessage || ticket.status !== previousStatus) {
      await this.dispatchExternalTicketUpdateNotification(
        ticket,
        `Support Ticket ${ticket.ticketNumber}: ${ticket.status}`,
        notifyRequesterMessage || `Status updated to ${ticket.status}.`
      );
    }

    realtimeBus.emitToAdmin('support.ticket.updated', { ticketId: ticket.id, status: ticket.status }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'SUPPORT_TICKET_UPDATED',
      module: 'Support',
      entityType: 'SupportTicket',
      entityId: ticket.id,
      details: `Ticket ${ticket.ticketNumber} updated (status: ${ticket.status}, priority: ${ticket.priority}, assigned: ${ticket.assignedToName || 'Unassigned'}).`,
      ipAddress,
    });

    return {
      ...ticket,
      ...this.computeSlaMetrics(ticket),
    };
  }

  async adminAddReply(
    tenantId: string,
    admin: { sub: string; name: string; role: string },
    idOrNumber: string,
    body: {
      message?: string;
      text?: string;
      visibility?: 'EXTERNAL' | 'INTERNAL';
      nextStatus?: SupportTicketStatus;
      attachments?: SupportMessageAttachment[];
    },
    ipAddress = '127.0.0.1'
  ) {
    await this.ensureInitialized();
    const loc = this.findTicketLocation(idOrNumber);
    if (!loc) throw new NotFoundException('Support ticket not found.');
    const { ticket, bucket, index } = loc;
    if ((ticket.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Cross-tenant support ticket access denied.');
    }

    const cleanMessage = String(body?.message || body?.text || '').trim();
    const attachments = Array.isArray(body?.attachments) ? body.attachments : [];
    if (!cleanMessage && attachments.length === 0) {
      throw new BadRequestException('Reply message or attachment is required.');
    }

    const visibility = body?.visibility === 'INTERNAL' ? 'INTERNAL' : 'EXTERNAL';
    const nowIso = new Date().toISOString();
    const msg: UnifiedSupportMessage = {
      id: `msg-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      ticketId: ticket.id,
      senderId: admin.sub,
      senderName: admin.name || 'Support Team',
      senderRole: 'ADMIN',
      sender: admin.name || 'Support Team',
      message: cleanMessage || 'Attached file(s)',
      text: cleanMessage || 'Attached file(s)',
      attachments: attachments.length > 0 ? attachments : undefined,
      visibility,
      readByAdmin: true,
      readByRequester: visibility === 'INTERNAL',
      createdAt: nowIso,
      timestamp: nowIso,
    };

    ticket.messages.push(msg);

    if (visibility === 'EXTERNAL') {
      if (body?.nextStatus) {
        const candidate = String(body.nextStatus).toUpperCase() as SupportTicketStatus;
        if (
          ALLOWED_STATUS_TRANSITIONS[ticket.status]?.includes(candidate) &&
          !(candidate === 'WAITING_FOR_CUSTOMER' && ticket.sourceType !== 'CUSTOMER') &&
          !(candidate === 'WAITING_FOR_VENDOR' && ticket.sourceType !== 'VENDOR')
        ) {
          ticket.status = candidate;
          if (candidate === 'RESOLVED') ticket.resolvedAt = nowIso;
          if (candidate === 'CLOSED') ticket.closedAt = nowIso;
        }
      } else if (ticket.status === 'NEW' || ticket.status === 'OPEN' || ticket.status === 'ASSIGNED') {
        ticket.status = 'IN_PROGRESS';
      }
    }

    ticket.isViewedByAdmin = true;
    ticket.updatedAt = nowIso;
    await this.saveTicket(ticket, bucket, index);

    if (visibility === 'EXTERNAL') {
      await this.dispatchExternalTicketUpdateNotification(
        ticket,
        `New Reply on Ticket ${ticket.ticketNumber}`,
        `${admin.name || 'Support Team'}: ${msg.message.slice(0, 140)}`
      );
    }

    realtimeBus.emitToAdmin('support.ticket.updated', { ticketId: ticket.id, status: ticket.status }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: visibility === 'INTERNAL' ? 'SUPPORT_INTERNAL_NOTE_ADDED' : 'SUPPORT_REPLY_SENT',
      module: 'Support',
      entityType: 'SupportTicket',
      entityId: ticket.id,
      details: `${visibility} message posted on ticket ${ticket.ticketNumber}.`,
      ipAddress,
    });

    return {
      messageRecord: msg,
      ticket: { ...ticket, ...this.computeSlaMetrics(ticket) },
    };
  }

  private async dispatchExternalTicketUpdateNotification(
    ticket: UnifiedSupportTicket,
    title: string,
    message: string
  ) {
    const tenantId = ticket.tenantId || DEFAULT_TENANT_ID;
    const sanitized = this.sanitizeTicketForRequester(ticket);
    if (ticket.sourceType === 'VENDOR' && ticket.vendorId) {
      realtimeBus.emitToVendor(
        ticket.vendorId,
        'support.ticket.updated',
        { ticketId: ticket.id, ticketNumber: ticket.ticketNumber, status: ticket.status, ticket: sanitized },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: ticket.vendorId,
        type: 'SUPPORT',
        title,
        message,
        severity: 'INFO',
        actionUrl: `/support?ticketId=${encodeURIComponent(ticket.id)}`,
        metadata: {
          dedupKey: `ext-upd-vnd-${ticket.id}-${ticket.status}-${Date.now()}`,
          ticketId: ticket.id,
          status: ticket.status,
        },
      });
    } else if (ticket.sourceType === 'DELIVERY_PARTNER' && ticket.partnerId) {
      realtimeBus.emitToDeliveryPartner(
        ticket.partnerId,
        'support.ticket.updated',
        { ticketId: ticket.id, ticketNumber: ticket.ticketNumber, status: ticket.status },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'DELIVERY_PARTNER',
        recipientId: ticket.partnerId,
        type: 'SUPPORT',
        title,
        message,
        severity: 'INFO',
        actionUrl: `/support/tickets/${encodeURIComponent(ticket.id)}`,
        metadata: { ticketId: ticket.id, status: ticket.status },
      });
    } else if (ticket.customerId) {
      realtimeBus.emitToCustomer(
        ticket.customerId,
        'support.ticket.updated',
        { ticketId: ticket.id, ticketNumber: ticket.ticketNumber, status: ticket.status, ticket: sanitized },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: ticket.customerId,
        type: 'SUPPORT',
        title,
        message,
        severity: 'INFO',
        actionUrl: `/support/${encodeURIComponent(ticket.id)}`,
        metadata: {
          dedupKey: `ext-upd-cust-${ticket.id}-${ticket.status}-${Date.now()}`,
          ticketId: ticket.id,
          status: ticket.status,
        },
      });
    }
  }

  getUnreadAdminAlertsCount(tenantId: string): number {
    return companyAdminDataService.notificationAlerts.filter(
      (a) => a.tenantId === tenantId && !a.isRead
    ).length;
  }
}

export const supportService = new SupportService();
