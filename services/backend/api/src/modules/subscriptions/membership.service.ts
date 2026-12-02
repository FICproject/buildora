import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from '@nestjs/common';
import * as crypto from 'crypto';
import {
  CustomerMembershipModel,
  MembershipPlanModel,
  MembershipTransactionModel,
  platformPersistenceService,
} from '../../database/platform-persistence.service';
import { companyAdminDataService } from '../company-admin/services/company-admin-data.service';
import {
  CompanyCustomerModel,
  companyAdminPersistenceService,
} from '../company-admin/services/company-admin-persistence.service';
import { platformNotificationService } from '../notifications/platform-notification.service';
import {
  PaymentRecord,
  findPaymentRecord,
  savePaymentRecord,
} from '../payments/payment-ledger.service';
import {
  createUpstreamRazorpayOrder,
  fetchUpstreamRazorpayOrderPayments,
  fetchUpstreamRazorpayPayment,
  formatChannelDetails,
  getRazorpayCredentials,
  timingSafeHexEqual,
} from '../payments/razorpay.util';
import { realtimeBus } from '../realtime/realtime-bus';
import { DEFAULT_TENANT_ID } from '../vendors/controllers/vendor.controller';

export type MembershipTierCode = 'SILVER' | 'GOLD' | 'DIAMOND';
export type MembershipRecordStatus =
  | 'ACTIVE'
  | 'EXPIRED'
  | 'PENDING'
  | 'SUSPENDED'
  | 'CANCELLED';

export interface MembershipBenefitItem {
  id: string;
  category:
    | 'PRODUCT_BENEFIT'
    | 'SERVICE_BENEFIT'
    | 'MEMBER_DEALS'
    | 'PROMOTIONS'
    | 'REFERRAL'
    | 'PRIVILEGE';
  title: string;
  description: string;
  restrictionNote?: string;
}

export interface MembershipPlanRecord {
  id: string;
  tenantId: string;
  code: MembershipTierCode;
  name: string;
  tagline: string;
  tierRank: number;
  price: number;
  renewalPrice: number;
  validityDays: number;
  currency: string;
  isActive: boolean;
  displayOrder: number;
  badgeText?: string;
  benefits: MembershipBenefitItem[];
  announcements: string[];
  updatedAt: string;
}

export interface CustomerMembershipRecord {
  id: string;
  customerId: string;
  tenantId: string;
  planCode: MembershipTierCode;
  planName: string;
  status: MembershipRecordStatus;
  startedAt: string;
  expiresAt: string;
  lastTransactionId?: string;
  updatedAt: string;
}

export interface MembershipTransactionRecord {
  id: string;
  referenceNumber: string;
  customerId: string;
  tenantId: string;
  action: 'PURCHASE' | 'RENEWAL' | 'UPGRADE';
  planCode: MembershipTierCode;
  planName: string;
  fromPlanCode?: MembershipTierCode;
  amount: number;
  currency: string;
  paymentStatus: 'CREATED' | 'PENDING' | 'PAID' | 'FAILED' | 'CANCELLED' | 'REFUNDED';
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
  paymentMethod?: string;
  paymentChannelDetails?: string;
  validityStartAt?: string;
  validityEndAt?: string;
  failureReason?: string;
  verifiedBy?: 'CALLBACK_SIGNATURE' | 'WEBHOOK' | 'RECONCILIATION';
  createdAt: string;
  updatedAt: string;
}

const DEFAULT_MEMBERSHIP_PLANS: MembershipPlanRecord[] = [
  {
    id: 'plan-silver-blr',
    tenantId: DEFAULT_TENANT_ID,
    code: 'SILVER',
    name: 'Buildora Silver',
    tagline: 'Essential member deals and priority customer support for active homeowners & petty contractors.',
    tierRank: 1,
    price: 499,
    renewalPrice: 399,
    validityDays: 90,
    currency: 'INR',
    isActive: true,
    displayOrder: 1,
    badgeText: 'STARTER TIER',
    benefits: [
      {
        id: 'sil-ben-1',
        category: 'MEMBER_DEALS',
        title: 'Access to Silver-Tier Deals & Coupons',
        description: 'Unlock member-gated seasonal coupons configured by Buildora Admin.',
        restrictionNote: 'Subject to minimum cart value and offer expiry dates.',
      },
      {
        id: 'sil-ben-2',
        category: 'PRIVILEGE',
        title: 'Priority Support Queue',
        description: 'Faster resolution handling for order delivery & return queries.',
      },
    ],
    announcements: [
      'Silver members qualify for member-restricted coupon codes where tagged SILVER.',
    ],
    updatedAt: '2026-12-01T00:00:00.000Z',
  },
  {
    id: 'plan-gold-blr',
    tenantId: DEFAULT_TENANT_ID,
    code: 'GOLD',
    name: 'Buildora Gold',
    tagline: 'Built for multi-site contractors seeking priority dispatch windows and exclusive promotional tiers.',
    tierRank: 2,
    price: 1299,
    renewalPrice: 999,
    validityDays: 180,
    currency: 'INR',
    isActive: true,
    displayOrder: 2,
    badgeText: 'MOST POPULAR',
    benefits: [
      {
        id: 'gold-ben-1',
        category: 'MEMBER_DEALS',
        title: 'Silver + Gold Exclusive Deals & Promos',
        description: 'Eligible for all SILVER and GOLD tier promotional offers across approved suppliers.',
        restrictionNote: 'Valid on active approved catalogue items only.',
      },
      {
        id: 'gold-ben-2',
        category: 'SERVICE_BENEFIT',
        title: 'Priority Dispatch Slot Allocation',
        description: 'Requests prioritized dispatch routing during peak daytime site windows.',
        restrictionNote: 'Subject to pincode fleet availability.',
      },
      {
        id: 'gold-ben-3',
        category: 'PRODUCT_BENEFIT',
        title: 'Early Access to New Launch Collections',
        description: 'Receive immediate launch updates and collection notifications for newly approved construction lines.',
      },
    ],
    announcements: [
      'Upgrade from Silver at any time by paying only the server-prorated tier difference.',
    ],
    updatedAt: '2026-12-01T00:00:00.000Z',
  },
  {
    id: 'plan-diamond-blr',
    tenantId: DEFAULT_TENANT_ID,
    code: 'DIAMOND',
    name: 'Buildora Diamond',
    tagline: 'Enterprise & commercial builder membership with full-catalogue deal access and dedicated site coordination.',
    tierRank: 3,
    price: 2999,
    renewalPrice: 2499,
    validityDays: 365,
    currency: 'INR',
    isActive: true,
    displayOrder: 3,
    badgeText: 'PRO BUILDERS',
    benefits: [
      {
        id: 'dia-ben-1',
        category: 'MEMBER_DEALS',
        title: 'All-Tier Exclusive Deals (Silver, Gold & Diamond)',
        description: 'Unlocks every membership-gated offer and coupon published on Buildora.',
        restrictionNote: 'Individual offer terms and minimum order thresholds still apply.',
      },
      {
        id: 'dia-ben-2',
        category: 'SERVICE_BENEFIT',
        title: 'Dedicated Site Dispatch & B2B Desk',
        description: 'Priority coordination for bulk multi-vendor orders and GST documentation.',
      },
      {
        id: 'dia-ben-3',
        category: 'PROMOTIONS',
        title: 'Commercial Bulk Promotion Eligibility',
        description: 'Eligible for enterprise-only campaign promotions when active in your city.',
      },
      {
        id: 'dia-ben-4',
        category: 'REFERRAL',
        title: 'Partner Contractor Onboarding Support',
        description: 'Dedicated team assistance when onboarding linked project engineers.',
      },
    ],
    announcements: [
      'Annual 365-day validity with renewal pricing locked per current plan configuration.',
    ],
    updatedAt: '2026-12-01T00:00:00.000Z',
  },
];

const TIER_RANK: Record<string, number> = {
  SILVER: 1,
  GOLD: 2,
  DIAMOND: 3,
};

@Injectable()
export class MembershipService implements OnModuleInit {
  private readonly logger = new Logger(MembershipService.name);
  public readonly plans: MembershipPlanRecord[] = DEFAULT_MEMBERSHIP_PLANS.map((p) => ({
    ...p,
    benefits: [...p.benefits],
    announcements: [...p.announcements],
  }));
  public readonly customerMemberships = new Map<string, CustomerMembershipRecord>();
  public readonly transactions: MembershipTransactionRecord[] = [];
  private readonly idempotencyPurchaseCache = new Map<string, any>();
  private readonly activeMembershipLocks = new Set<string>();

  async onModuleInit() {
    try {
      const [pPlans, pMemberships, pTxns] = await Promise.all([
        platformPersistenceService.loadAll<MembershipPlanRecord>(MembershipPlanModel),
        platformPersistenceService.loadAll<CustomerMembershipRecord>(CustomerMembershipModel),
        platformPersistenceService.loadAll<MembershipTransactionRecord>(MembershipTransactionModel),
      ]);

      for (const plan of pPlans) {
        const idx = this.plans.findIndex((p) => p.id === plan.id);
        if (idx >= 0) this.plans[idx] = { ...this.plans[idx], ...plan };
        else this.plans.push(plan);
      }

      // Seed default plans into MongoDB on first run if missing
      if (pPlans.length === 0 && platformPersistenceService.isDbConnected()) {
        for (const seedPlan of this.plans) {
          await platformPersistenceService.upsert(MembershipPlanModel, seedPlan);
        }
      }

      for (const m of pMemberships) {
        if (m.customerId) this.customerMemberships.set(m.customerId, m);
      }

      const seenTx = new Set(this.transactions.map((t) => t.id));
      for (const tx of pTxns) {
        if (!seenTx.has(tx.id)) this.transactions.push(tx);
      }
      this.transactions.sort(
        (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
      );
    } catch (err: any) {
      this.logger.warn(`Failed to hydrate membership data from MongoDB: ${err.message}`);
    }
  }

  public getTenantPlans(tenantId?: string): MembershipPlanRecord[] {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const tenantMatched = this.plans.filter(
      (p) => p.isActive && (!p.tenantId || p.tenantId === cleanTenant)
    );
    return [...tenantMatched].sort((a, b) => a.displayOrder - b.displayOrder);
  }

  public getCustomerMembership(customerId?: string): CustomerMembershipRecord | null {
    if (!customerId) return null;
    const rec = this.customerMemberships.get(customerId);
    if (!rec) return null;

    if (
      rec.status === 'ACTIVE' &&
      rec.expiresAt &&
      new Date(rec.expiresAt).getTime() <= Date.now()
    ) {
      rec.status = 'EXPIRED';
      rec.updatedAt = new Date().toISOString();
      void platformPersistenceService.upsert(CustomerMembershipModel, rec);
    }
    return rec;
  }

  public isCustomerEligibleForTier(
    customerId: string | undefined,
    requiredTier?: string
  ): { eligible: boolean; currentTier?: MembershipTierCode | null; reason?: string } {
    const cleanReq = String(requiredTier || '').trim().toUpperCase();
    if (!cleanReq || cleanReq === 'ALL' || cleanReq === 'NONE') {
      return { eligible: true, currentTier: this.getCustomerMembership(customerId)?.planCode ?? null };
    }
    const reqRank = TIER_RANK[cleanReq];
    if (!reqRank) return { eligible: true, currentTier: null };

    if (!customerId) {
      return {
        eligible: false,
        currentTier: null,
        reason: `Requires active Buildora ${cleanReq} Membership (sign in required).`,
      };
    }

    const mem = this.getCustomerMembership(customerId);
    if (!mem || mem.status !== 'ACTIVE') {
      return {
        eligible: false,
        currentTier: mem?.planCode ?? null,
        reason: `Requires an active Buildora ${cleanReq} (or higher) Membership.`,
      };
    }

    const custRank = TIER_RANK[mem.planCode] || 0;
    if (custRank < reqRank) {
      return {
        eligible: false,
        currentTier: mem.planCode,
        reason: `Exclusive to Buildora ${cleanReq} & higher members. Your current plan is ${mem.planName}.`,
      };
    }
    return { eligible: true, currentTier: mem.planCode };
  }

  public getProfileSummary(customerId?: string) {
    const mem = this.getCustomerMembership(customerId);
    if (!mem) {
      return {
        hasMembership: false,
        tier: null,
        planName: null,
        status: 'NONE',
        startedAt: null,
        expiresAt: null,
        daysRemaining: 0,
      };
    }
    const msLeft = Math.max(0, new Date(mem.expiresAt).getTime() - Date.now());
    const daysRemaining = mem.status === 'ACTIVE' ? Math.ceil(msLeft / (24 * 60 * 60 * 1000)) : 0;
    return {
      hasMembership: mem.status === 'ACTIVE',
      tier: mem.planCode,
      planName: mem.planName,
      status: mem.status,
      startedAt: mem.startedAt,
      expiresAt: mem.expiresAt,
      daysRemaining,
    };
  }

  public getStatusPayload(customerId: string, tenantId?: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const activePlans = this.getTenantPlans(cleanTenant);
    const current = this.getCustomerMembership(customerId);
    const currentPlan = current
      ? activePlans.find((p) => p.code === current.planCode) ||
        this.plans.find((p) => p.code === current.planCode) ||
        null
      : null;

    const nowMs = Date.now();
    const daysRemaining =
      current && current.status === 'ACTIVE'
        ? Math.max(0, Math.ceil((new Date(current.expiresAt).getTime() - nowMs) / 86400000))
        : 0;

    const canRenew = Boolean(
      current &&
        current.status !== 'SUSPENDED' &&
        (current.status === 'EXPIRED' || (current.status === 'ACTIVE' && daysRemaining <= 30))
    );

    const upgradePlan =
      current && current.status === 'ACTIVE'
        ? activePlans.find((p) => p.tierRank > (currentPlan?.tierRank ?? 0))
        : null;

    const pendingTx = this.transactions.find(
      (t) =>
        t.customerId === customerId &&
        (t.paymentStatus === 'CREATED' || t.paymentStatus === 'PENDING')
    );

    const announcements = currentPlan?.announcements?.length
      ? currentPlan.announcements
      : activePlans.flatMap((p) => p.announcements).slice(0, 2);

    return {
      hasMembership: Boolean(current && current.status === 'ACTIVE'),
      status: current?.status || (pendingTx ? 'PENDING' : 'NONE'),
      planCode: current?.planCode || null,
      planName: current?.planName || currentPlan?.name || null,
      startedAt: current?.startedAt || null,
      expiresAt: current?.expiresAt || null,
      daysRemaining,
      canRenew,
      canUpgrade: Boolean(upgradePlan),
      nextUpgradePlanCode: upgradePlan?.code || null,
      activeBenefits: current && current.status === 'ACTIVE' ? currentPlan?.benefits || [] : [],
      announcements,
      pendingTransactionId: pendingTx?.id || null,
    };
  }

  private computeServerPayable(params: {
    targetPlan: MembershipPlanRecord;
    current: CustomerMembershipRecord | null;
    currentPlan: MembershipPlanRecord | null;
    action: 'PURCHASE' | 'RENEWAL' | 'UPGRADE';
  }): { eligible: boolean; amount: number; reason?: string } {
    const { targetPlan, current, currentPlan, action } = params;

    if (current?.status === 'SUSPENDED') {
      return {
        eligible: false,
        amount: targetPlan.price,
        reason: 'Your membership is currently suspended. Please contact support.',
      };
    }

    if (action === 'PURCHASE') {
      if (current?.status === 'ACTIVE') {
        return {
          eligible: false,
          amount: targetPlan.price,
          reason:
            current.planCode === targetPlan.code
              ? `You already hold an active ${targetPlan.name} plan.`
              : `Please use Upgrade or wait until your active ${current.planName} expires.`,
        };
      }
      return { eligible: true, amount: targetPlan.price };
    }

    if (action === 'RENEWAL') {
      if (!current || current.planCode !== targetPlan.code) {
        return {
          eligible: false,
          amount: targetPlan.renewalPrice,
          reason: `Renewal applies only to your current ${targetPlan.name} membership.`,
        };
      }
      const daysLeft = Math.max(
        0,
        Math.ceil((new Date(current.expiresAt).getTime() - Date.now()) / 86400000)
      );
      if (current.status === 'ACTIVE' && daysLeft > 30) {
        return {
          eligible: false,
          amount: targetPlan.renewalPrice,
          reason: `Renewal opens within 30 days of expiry (${daysLeft} days remaining).`,
        };
      }
      return { eligible: true, amount: targetPlan.renewalPrice };
    }

    // UPGRADE
    if (!current || current.status !== 'ACTIVE' || !currentPlan) {
      return {
        eligible: false,
        amount: targetPlan.price,
        reason: 'Upgrade requires an active membership.',
      };
    }
    if (targetPlan.tierRank <= currentPlan.tierRank) {
      return {
        eligible: false,
        amount: targetPlan.price,
        reason: `${targetPlan.name} is not a higher tier than your active ${currentPlan.name}.`,
      };
    }

    const totalMs = Math.max(1, currentPlan.validityDays * 86400000);
    const remainingMs = Math.max(0, new Date(current.expiresAt).getTime() - Date.now());
    const remainingRatio = Math.min(1, remainingMs / totalMs);
    const unusedCredit = Math.round(currentPlan.price * remainingRatio);
    const prorated = Math.max(100, Math.round(targetPlan.price - unusedCredit));
    return { eligible: true, amount: prorated };
  }

  public getPlansWithEligibility(customerId?: string, tenantId?: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const plans = this.getTenantPlans(cleanTenant);
    const current = this.getCustomerMembership(customerId);
    const currentPlan = current
      ? plans.find((p) => p.code === current.planCode) ||
        this.plans.find((p) => p.code === current.planCode) ||
        null
      : null;

    return plans.map((plan) => {
      const isCurrentPlan = Boolean(current && current.planCode === plan.code);
      const purchaseCheck = this.computeServerPayable({
        targetPlan: plan,
        current,
        currentPlan,
        action: 'PURCHASE',
      });
      const renewCheck = this.computeServerPayable({
        targetPlan: plan,
        current,
        currentPlan,
        action: 'RENEWAL',
      });
      const upgradeCheck = this.computeServerPayable({
        targetPlan: plan,
        current,
        currentPlan,
        action: 'UPGRADE',
      });

      const recommendedAction = renewCheck.eligible
        ? 'RENEWAL'
        : upgradeCheck.eligible
          ? 'UPGRADE'
          : purchaseCheck.eligible
            ? 'PURCHASE'
            : null;

      return {
        ...plan,
        isCurrentPlan,
        currentStatus: isCurrentPlan ? current?.status : null,
        canPurchase: purchaseCheck.eligible,
        canRenew: renewCheck.eligible,
        canUpgrade: upgradeCheck.eligible,
        recommendedAction,
        effectivePayableAmount: upgradeCheck.eligible
          ? upgradeCheck.amount
          : renewCheck.eligible
            ? renewCheck.amount
            : plan.price,
        upgradePayableAmount: upgradeCheck.eligible ? upgradeCheck.amount : null,
        ineligibleReason: !recommendedAction
          ? purchaseCheck.reason || upgradeCheck.reason || renewCheck.reason || null
          : null,
      };
    });
  }

  public async createPurchaseOrder(params: {
    customer: { sub: string; name?: string; phone?: string; email?: string; tenantId?: string };
    planCode: string;
    action?: string;
    idempotencyKey?: string;
    tenantId?: string;
  }) {
    const { customer } = params;
    const tenantId = params.tenantId || customer.tenantId || DEFAULT_TENANT_ID;
    const cleanCode = String(params.planCode || '').trim().toUpperCase() as MembershipTierCode;
    const requestedAction = String(params.action || 'PURCHASE')
      .trim()
      .toUpperCase() as 'PURCHASE' | 'RENEWAL' | 'UPGRADE';

    if (!['PURCHASE', 'RENEWAL', 'UPGRADE'].includes(requestedAction)) {
      throw new BadRequestException('Invalid membership action.');
    }

    const plans = this.getTenantPlans(tenantId);
    const targetPlan = plans.find((p) => p.code === cleanCode);
    if (!targetPlan) {
      throw new NotFoundException(`Membership plan '${cleanCode}' is not available.`);
    }

    const idemKey = params.idempotencyKey
      ? `${customer.sub}::${cleanCode}::${requestedAction}::${params.idempotencyKey.trim()}`
      : '';
    if (idemKey && this.idempotencyPurchaseCache.has(idemKey)) {
      return {
        ...this.idempotencyPurchaseCache.get(idemKey),
        duplicatePrevented: true,
      };
    }

    // Prevent concurrent duplicate active/pending initiation for same customer
    const openPending = this.transactions.find(
      (t) =>
        t.customerId === customer.sub &&
        t.planCode === cleanCode &&
        t.action === requestedAction &&
        (t.paymentStatus === 'CREATED' || t.paymentStatus === 'PENDING') &&
        Date.now() - new Date(t.createdAt).getTime() < 5 * 60 * 1000 &&
        Boolean(t.razorpayOrderId)
    );
    if (openPending) {
      const creds = getRazorpayCredentials();
      const custRecord = companyAdminDataService.customers.get(customer.sub);
      const reuse = {
        transactionId: openPending.id,
        referenceNumber: openPending.referenceNumber,
        razorpayOrderId: openPending.razorpayOrderId!,
        amount: openPending.amount,
        amountInPaise: Math.round(openPending.amount * 100),
        currency: openPending.currency,
        keyId: creds.keyId,
        mode: creds.mode,
        planCode: openPending.planCode,
        planName: openPending.planName,
        action: openPending.action,
        customer: {
          name: custRecord?.name || customer.name || 'Buildora Member',
          email: custRecord?.email || customer.email || '',
          contact: custRecord?.phone || customer.phone || '',
        },
        duplicatePrevented: true,
      };
      return reuse;
    }

    const current = this.getCustomerMembership(customer.sub);
    const currentPlan = current
      ? this.plans.find((p) => p.code === current.planCode) || null
      : null;

    const evalRes = this.computeServerPayable({
      targetPlan,
      current,
      currentPlan,
      action: requestedAction,
    });
    if (!evalRes.eligible) {
      throw new ConflictException(evalRes.reason || 'You are not eligible for this membership action.');
    }

    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException({
        code: 'RAZORPAY_CONFIG_INVALID',
        message: 'Razorpay credentials are not configured on backend.',
      });
    }

    const amountInPaise = Math.round(evalRes.amount * 100);
    const nowIso = new Date().toISOString();
    const txId = `mtx_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`;
    const refNo = `MEM-${Date.now().toString().slice(-6)}`;

    const upstream = await createUpstreamRazorpayOrder({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      amountInPaise,
      currency: targetPlan.currency || 'INR',
      receipt: `rcpt_${refNo}`,
      notes: {
        purpose: 'MEMBERSHIP_PURCHASE',
        membershipTransactionId: txId,
        customerId: customer.sub,
        planCode: targetPlan.code,
        action: requestedAction,
        tenantId,
      },
    });
    if (!upstream?.id) {
      throw new BadRequestException(
        'Unable to initiate Razorpay payment order for membership.'
      );
    }

    const txRecord: MembershipTransactionRecord = {
      id: txId,
      referenceNumber: refNo,
      customerId: customer.sub,
      tenantId,
      action: requestedAction,
      planCode: targetPlan.code,
      planName: targetPlan.name,
      fromPlanCode: current?.planCode,
      amount: evalRes.amount,
      currency: targetPlan.currency || 'INR',
      paymentStatus: 'CREATED',
      razorpayOrderId: upstream.id,
      createdAt: nowIso,
      updatedAt: nowIso,
    };
    this.transactions.unshift(txRecord);
    await platformPersistenceService.upsert(MembershipTransactionModel, txRecord);

    const payRec: PaymentRecord = {
      id: `pay_mem_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
      tenantId,
      customerId: customer.sub,
      purpose: 'MEMBERSHIP_PURCHASE' as any,
      orderId: txId,
      orderNumber: refNo,
      paymentMethod: 'RAZORPAY',
      status: 'CREATED',
      amount: evalRes.amount,
      amountInPaise,
      currency: targetPlan.currency || 'INR',
      receipt: `rcpt_${refNo}`,
      razorpayOrderId: upstream.id,
      processedWebhookEventIds: [],
      createdAt: nowIso,
      updatedAt: nowIso,
    };
    await savePaymentRecord(payRec);

    const custRecord = companyAdminDataService.customers.get(customer.sub);
    const responseData = {
      transactionId: txRecord.id,
      referenceNumber: txRecord.referenceNumber,
      razorpayOrderId: upstream.id,
      amount: evalRes.amount,
      amountInPaise,
      currency: txRecord.currency,
      keyId: creds.keyId,
      mode: creds.mode,
      planCode: targetPlan.code,
      planName: targetPlan.name,
      action: requestedAction,
      customer: {
        name: custRecord?.name || customer.name || 'Buildora Member',
        email: custRecord?.email || customer.email || '',
        contact: custRecord?.phone || customer.phone || '',
      },
    };

    if (idemKey) {
      this.idempotencyPurchaseCache.set(idemKey, responseData);
    }
    return responseData;
  }

  public findTransaction(query: {
    transactionId?: string;
    razorpayOrderId?: string;
  }): MembershipTransactionRecord | undefined {
    return this.transactions.find((t) => {
      if (query.transactionId && t.id === query.transactionId) return true;
      if (query.razorpayOrderId && t.razorpayOrderId === query.razorpayOrderId) return true;
      return false;
    });
  }

  public async verifyAndActivatePayment(params: {
    customerId: string;
    transactionId: string;
    razorpayOrderId: string;
    razorpayPaymentId: string;
    razorpaySignature: string;
  }) {
    const tx = this.findTransaction({
      transactionId: params.transactionId,
      razorpayOrderId: params.razorpayOrderId,
    });
    if (!tx) throw new NotFoundException('Membership transaction not found.');
    if (tx.customerId !== params.customerId) {
      throw new ForbiddenException('You do not own this membership transaction.');
    }

    if (tx.paymentStatus === 'PAID') {
      return {
        verified: true,
        alreadyActivated: true,
        status: 'ACTIVE',
        transaction: tx,
        membership: this.getStatusPayload(tx.customerId, tx.tenantId),
      };
    }

    if (!params.razorpayOrderId || !params.razorpayPaymentId || !params.razorpaySignature) {
      throw new BadRequestException('Incomplete Razorpay signature verification fields.');
    }

    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException('Razorpay credentials are not configured on backend.');
    }

    const expectedSig = crypto
      .createHmac('sha256', creds.keySecret)
      .update(`${params.razorpayOrderId}|${params.razorpayPaymentId}`)
      .digest('hex');

    if (!timingSafeHexEqual(expectedSig, params.razorpaySignature)) {
      throw new BadRequestException('Razorpay payment signature verification failed.');
    }

    const upstream = await fetchUpstreamRazorpayPayment({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      paymentId: params.razorpayPaymentId,
    });

    const gatewayStatus = String(upstream.entity?.status || '').toLowerCase();
    if (!upstream.ok || !upstream.entity) {
      throw new BadRequestException('Unable to confirm payment status with Razorpay.');
    }

    if (gatewayStatus === 'created' || gatewayStatus === 'authorized') {
      tx.paymentStatus = 'PENDING';
      tx.razorpayPaymentId = params.razorpayPaymentId;
      tx.updatedAt = new Date().toISOString();
      await platformPersistenceService.upsert(MembershipTransactionModel, tx);
      return {
        verified: false,
        pending: true,
        status: 'PENDING',
        message: 'Payment authorized and awaiting capture from bank/UPI.',
        transaction: tx,
        membership: this.getStatusPayload(tx.customerId, tx.tenantId),
      };
    }

    if (gatewayStatus !== 'captured') {
      await this.failOrCancelTransaction({
        tx,
        cancelled: false,
        reason: upstream.entity.error_description || `Gateway payment status: ${gatewayStatus}`,
        razorpayPaymentId: params.razorpayPaymentId,
      });
      throw new BadRequestException('Membership payment was not captured.');
    }

    return this.finalizeMembershipActivation({
      tx,
      razorpayOrderId: params.razorpayOrderId,
      razorpayPaymentId: params.razorpayPaymentId,
      verifiedBy: 'CALLBACK_SIGNATURE',
      paymentMethod: upstream.entity.method,
      paymentChannelDetails: formatChannelDetails(upstream.entity),
    });
  }

  public async finalizeMembershipActivation(params: {
    tx: MembershipTransactionRecord;
    razorpayOrderId: string;
    razorpayPaymentId: string;
    verifiedBy: 'CALLBACK_SIGNATURE' | 'WEBHOOK' | 'RECONCILIATION';
    paymentMethod?: string;
    paymentChannelDetails?: string;
  }) {
    const { tx } = params;
    if (this.activeMembershipLocks.has(tx.id) || tx.paymentStatus === 'PAID') {
      return {
        verified: true,
        alreadyActivated: true,
        status: 'ACTIVE',
        transaction: tx,
        membership: this.getStatusPayload(tx.customerId, tx.tenantId),
      };
    }

    this.activeMembershipLocks.add(tx.id);
    try {
      const plan =
        this.plans.find((p) => p.code === tx.planCode) || DEFAULT_MEMBERSHIP_PLANS[0];
      const now = new Date();
      const nowIso = now.toISOString();
      const existing = this.getCustomerMembership(tx.customerId);

      let startMs = now.getTime();
      if (
        tx.action === 'RENEWAL' &&
        existing?.status === 'ACTIVE' &&
        existing.expiresAt &&
        new Date(existing.expiresAt).getTime() > now.getTime()
      ) {
        startMs = new Date(existing.expiresAt).getTime();
      }
      const expiresAtIso = new Date(
        startMs + plan.validityDays * 86400000
      ).toISOString();

      tx.paymentStatus = 'PAID';
      tx.razorpayOrderId = params.razorpayOrderId || tx.razorpayOrderId;
      tx.razorpayPaymentId = params.razorpayPaymentId;
      tx.paymentMethod = params.paymentMethod?.toUpperCase() || 'RAZORPAY';
      tx.paymentChannelDetails = params.paymentChannelDetails;
      tx.verifiedBy = params.verifiedBy;
      tx.validityStartAt = existing?.startedAt && tx.action === 'RENEWAL' ? existing.startedAt : nowIso;
      tx.validityEndAt = expiresAtIso;
      tx.failureReason = undefined;
      tx.updatedAt = nowIso;
      await platformPersistenceService.upsert(MembershipTransactionModel, tx);

      const payRec = findPaymentRecord({
        razorpayOrderId: tx.razorpayOrderId,
        orderId: tx.id,
      });
      if (payRec) {
        payRec.status = 'SUCCESS';
        payRec.razorpayPaymentId = params.razorpayPaymentId;
        payRec.razorpaySignatureVerified = true;
        payRec.verifiedGatewayMethod = params.paymentMethod;
        payRec.paymentChannelDetails = params.paymentChannelDetails;
        payRec.verifiedAt = nowIso;
        payRec.paidAt = nowIso;
        payRec.updatedAt = nowIso;
        await savePaymentRecord(payRec);
      }

      const memRecord: CustomerMembershipRecord = {
        id: existing?.id || `mem_${tx.customerId}`,
        customerId: tx.customerId,
        tenantId: tx.tenantId,
        planCode: plan.code,
        planName: plan.name,
        status: 'ACTIVE',
        startedAt: tx.validityStartAt,
        expiresAt: expiresAtIso,
        lastTransactionId: tx.id,
        updatedAt: nowIso,
      };
      this.customerMemberships.set(tx.customerId, memRecord);
      await platformPersistenceService.upsert(CustomerMembershipModel, memRecord);

      const custRec = companyAdminDataService.customers.get(tx.customerId) as any;
      if (custRec) {
        custRec.membershipTier = plan.code;
        custRec.membershipStatus = 'ACTIVE';
        custRec.membershipExpiry = expiresAtIso;
        await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
      }

      await platformNotificationService.dispatch({
        tenantId: tx.tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: tx.customerId,
        type: 'PAYMENT',
        title: `${plan.name} Activated`,
        message: `Your ${plan.name} membership is active until ${expiresAtIso.slice(0, 10)}.`,
        severity: 'SUCCESS',
        actionUrl: '/membership',
        metadata: { planCode: plan.code, transactionId: tx.id },
      });

      realtimeBus.emitToCustomer(
        tx.customerId,
        'membership.updated',
        { planCode: plan.code, status: 'ACTIVE', expiresAt: expiresAtIso },
        tx.tenantId
      );

      return {
        verified: true,
        alreadyActivated: false,
        status: 'ACTIVE',
        transaction: tx,
        membership: this.getStatusPayload(tx.customerId, tx.tenantId),
      };
    } finally {
      this.activeMembershipLocks.delete(tx.id);
    }
  }

  public async failOrCancelTransaction(params: {
    tx: MembershipTransactionRecord;
    cancelled: boolean;
    reason?: string;
    razorpayPaymentId?: string;
  }) {
    const { tx } = params;
    if (tx.paymentStatus === 'PAID') return tx;
    tx.paymentStatus = params.cancelled ? 'CANCELLED' : 'FAILED';
    tx.failureReason =
      params.reason ||
      (params.cancelled ? 'Cancelled by customer.' : 'Payment failed.');
    if (params.razorpayPaymentId) tx.razorpayPaymentId = params.razorpayPaymentId;
    tx.updatedAt = new Date().toISOString();
    await platformPersistenceService.upsert(MembershipTransactionModel, tx);

    const payRec = findPaymentRecord({
      razorpayOrderId: tx.razorpayOrderId,
      orderId: tx.id,
    });
    if (payRec && payRec.status !== 'SUCCESS') {
      payRec.status = tx.paymentStatus;
      payRec.failureReason = tx.failureReason;
      payRec.updatedAt = tx.updatedAt;
      await savePaymentRecord(payRec);
    }
    return tx;
  }

  public async reconcileTransaction(customerId: string, transactionId: string) {
    const tx = this.findTransaction({ transactionId });
    if (!tx) throw new NotFoundException('Membership transaction not found.');
    if (tx.customerId !== customerId) {
      throw new ForbiddenException('You do not own this membership transaction.');
    }

    if (tx.paymentStatus === 'PAID') {
      return {
        verified: true,
        alreadyActivated: true,
        status: 'ACTIVE',
        transaction: tx,
        membership: this.getStatusPayload(customerId, tx.tenantId),
      };
    }

    const creds = getRazorpayCredentials();
    if (!creds.configured || !tx.razorpayOrderId) {
      return {
        verified: false,
        status: tx.paymentStatus,
        transaction: tx,
        membership: this.getStatusPayload(customerId, tx.tenantId),
      };
    }

    const lookup = await fetchUpstreamRazorpayOrderPayments({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      razorpayOrderId: tx.razorpayOrderId,
    });
    if (!lookup.ok) {
      return {
        verified: false,
        status: tx.paymentStatus,
        transaction: tx,
        membership: this.getStatusPayload(customerId, tx.tenantId),
      };
    }

    const captured = lookup.items.find(
      (p: any) => String(p.status).toLowerCase() === 'captured'
    );
    if (captured) {
      return this.finalizeMembershipActivation({
        tx,
        razorpayOrderId: tx.razorpayOrderId,
        razorpayPaymentId: captured.id,
        verifiedBy: 'RECONCILIATION',
        paymentMethod: captured.method,
        paymentChannelDetails: formatChannelDetails(captured),
      });
    }

    const pendingItem = lookup.items.find((p: any) =>
      ['created', 'authorized'].includes(String(p.status).toLowerCase())
    );
    if (pendingItem) {
      tx.paymentStatus = 'PENDING';
      tx.razorpayPaymentId = pendingItem.id || tx.razorpayPaymentId;
      tx.updatedAt = new Date().toISOString();
      await platformPersistenceService.upsert(MembershipTransactionModel, tx);
      return {
        verified: false,
        pending: true,
        status: 'PENDING',
        transaction: tx,
        membership: this.getStatusPayload(customerId, tx.tenantId),
      };
    }

    return {
      verified: false,
      status: tx.paymentStatus,
      transaction: tx,
      membership: this.getStatusPayload(customerId, tx.tenantId),
    };
  }

  public getCustomerHistory(params: {
    customerId: string;
    page?: number;
    limit?: number;
  }) {
    const all = this.transactions
      .filter((t) => t.customerId === params.customerId)
      .sort(
        (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
      );
    const total = all.length;
    const page = Math.max(1, Number(params.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(params.limit) || 20));
    const start = (page - 1) * limit;
    const slice = all.slice(start, start + limit);

    return {
      items: slice,
      meta: {
        total,
        page,
        limit,
        totalPages: Math.max(1, Math.ceil(total / limit)),
        hasMore: start + slice.length < total,
      },
    };
  }
}

export const membershipService = new MembershipService();
