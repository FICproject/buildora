import {
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import * as crypto from 'crypto';
import {
  OrderRewardItemBreakdown,
  OrderRewardSummary,
  RewardCreditRecord,
  WalletTransaction,
} from '@buildora/types';
import { dbStore } from '../../database/store';
import {
  PlatformOrderModel,
  PlatformRewardCreditModel,
  platformPersistenceService,
} from '../../database/platform-persistence.service';
import { companyAdminDataService } from '../company-admin/services/company-admin-data.service';
import {
  CompanyCustomerModel,
  companyAdminPersistenceService,
} from '../company-admin/services/company-admin-persistence.service';
import { platformNotificationService } from '../notifications/platform-notification.service';
import { realtimeBus } from '../realtime/realtime-bus';

export const REWARD_WAITING_PERIOD_DAYS = 3;
export const REWARD_WAITING_PERIOD_MS =
  REWARD_WAITING_PERIOD_DAYS * 24 * 60 * 60 * 1000;
/** Matches legacy Buildora Rewards valuation (1 Reward Point = ₹1 Wallet Credit). */
export const REWARD_POINT_INR_VALUE = 1;
const REWARD_SWEEPER_INTERVAL_MS = 60 * 1000;
const FALLBACK_TENANT_ID = 'tenant-buildora-blr';

function getVendorCollections(): {
  vendorOrders: any[];
  vendorReturns: any[];
} {
  // Lazy lookup prevents circular ESM/CJS initialization TDZ with vendor.controller
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  const mod = require('../vendors/controllers/vendor.controller');
  return {
    vendorOrders: Array.isArray(mod.vendorOrders) ? mod.vendorOrders : [],
    vendorReturns: Array.isArray(mod.vendorReturns) ? mod.vendorReturns : [],
  };
}

function getPaymentHelpers(): {
  getAuthoritativeWalletBalance: (customerId?: string) => number;
  isWalletSeedDemoCustomer: (customerId?: string) => boolean;
  saveWalletTransaction: (tx: WalletTransaction) => Promise<WalletTransaction>;
} {
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  return require('../payments/payment-ledger.service');
}

export const rewardCredits: RewardCreditRecord[] = [];
const activeRewardProcessLocks = new Set<string>();

const OPEN_RETURN_STATUSES = new Set([
  'REQUESTED',
  'APPROVED',
  'PICKUP_SCHEDULED',
  'PICKUP_COMPLETED',
]);

function normalizeInt(raw: unknown): number {
  const num = Number(raw);
  if (!Number.isFinite(num) || num <= 0) return 0;
  return Math.floor(num);
}

@Injectable()
export class RewardPointsService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(RewardPointsService.name);
  private sweeperTimer: NodeJS.Timeout | null = null;

  async onModuleInit() {
    try {
      const persisted =
        await platformPersistenceService.loadAll<RewardCreditRecord>(
          PlatformRewardCreditModel
        );
      if (persisted.length > 0) {
        const seen = new Set(rewardCredits.map((r) => r.id));
        for (const rec of persisted) {
          if (rec?.id && !seen.has(rec.id)) {
            rewardCredits.push(rec);
            seen.add(rec.id);
          }
        }
      }
      await this.sweepDueRewards(Date.now());
    } catch (err: any) {
      this.logger.warn(
        `Failed to initialize persisted reward credits: ${err?.message || err}`
      );
    }

    if (!this.sweeperTimer) {
      this.sweeperTimer = setInterval(() => {
        void this.sweepDueRewards(Date.now()).catch((err: any) => {
          this.logger.warn(
            `Reward sweeper cycle warning: ${err?.message || err}`
          );
        });
      }, REWARD_SWEEPER_INTERVAL_MS);
      if (typeof this.sweeperTimer.unref === 'function') {
        this.sweeperTimer.unref();
      }
    }
  }

  onModuleDestroy() {
    if (this.sweeperTimer) {
      clearInterval(this.sweeperTimer);
      this.sweeperTimer = null;
    }
  }

  private async upsertRewardRecord(record: RewardCreditRecord): Promise<void> {
    const idx = rewardCredits.findIndex((r) => r.id === record.id);
    if (idx >= 0) {
      rewardCredits[idx] = record;
    } else {
      rewardCredits.unshift(record);
    }
    await platformPersistenceService.upsert(PlatformRewardCreditModel, record);
  }

  private buildCreditItems(items: any[]): RewardCreditRecord['items'] {
    const rows: RewardCreditRecord['items'] = [];
    for (const it of items || []) {
      const quantity = Math.max(1, normalizeInt(it.quantity || 1));
      const perUnit = normalizeInt(
        it.rewardPointsPerUnit ?? it.rewardPoints ?? 0
      );
      const totalEstimated = normalizeInt(
        it.totalEstimatedRewardPoints ?? perUnit * quantity
      );
      if (perUnit <= 0 && totalEstimated <= 0) continue;
      const effectivePerUnit =
        perUnit > 0 ? perUnit : Math.floor(totalEstimated / quantity);
      rows.push({
        productId: String(it.productId || ''),
        variantId: it.variantId ? String(it.variantId) : undefined,
        sku: String(it.sku || ''),
        productName: String(it.name || it.productName || 'Construction Material'),
        quantity,
        rewardPointsPerUnit: effectivePerUnit,
        estimatedRewardPoints: effectivePerUnit * quantity,
      });
    }
    return rows;
  }

  /**
   * Starts the 3-day waiting period upon confirmed handover/delivery of a
   * vendor fulfillment split. Idempotent per vendorOrderId.
   */
  async scheduleRewardsForDeliveredVendorOrder(params: {
    vendorOrder: any;
    masterOrder?: any;
    deliveredAtIso?: string;
  }): Promise<RewardCreditRecord | null> {
    const vo = params.vendorOrder;
    const masterOrder =
      params.masterOrder ||
      dbStore.orders.find(
        (o) => o.orderNumber === vo?.orderNumber || o.id === vo?.customerOrderId
      );
    if (!vo) return null;

    const recordId = `rew-${vo.id || `${vo.orderNumber}-${vo.vendorId || 'default'}`}`;
    const existing =
      rewardCredits.find(
        (r) =>
          r.id === recordId ||
          (vo.id && r.vendorOrderId === vo.id) ||
          (r.orderNumber === vo.orderNumber && r.vendorId === vo.vendorId)
      ) || null;
    if (existing) {
      return existing;
    }

    const itemRows = this.buildCreditItems(vo.items || []);
    const eligibleRewardPoints = itemRows.reduce(
      (sum, row) => sum + Number(row.estimatedRewardPoints || 0),
      0
    );
    if (eligibleRewardPoints <= 0) {
      return null;
    }

    const deliveredIso =
      params.deliveredAtIso ||
      vo.deliveredAt ||
      masterOrder?.deliveredAt ||
      new Date().toISOString();
    const deliveredMs = Date.parse(deliveredIso);
    const baseMs = Number.isFinite(deliveredMs) ? deliveredMs : Date.now();
    const eligibleAtIso = new Date(baseMs + REWARD_WAITING_PERIOD_MS).toISOString();
    const nowIso = new Date().toISOString();
    const customerId = String(
      vo.customerId || masterOrder?.customerId || 'cust-guest'
    );

    const record: RewardCreditRecord = {
      id: recordId,
      tenantId: String(
        vo.tenantId || masterOrder?.tenantId || FALLBACK_TENANT_ID
      ),
      customerId,
      orderId: String(masterOrder?.id || vo.customerOrderId || vo.id),
      orderNumber: String(vo.orderNumber || masterOrder?.orderNumber || ''),
      vendorOrderId: String(vo.id || ''),
      vendorId: String(vo.vendorId || ''),
      fulfillmentRef: String(vo.id || vo.orderNumber || ''),
      items: itemRows,
      eligibleRewardPoints,
      conversionRateInrPerPoint: REWARD_POINT_INR_VALUE,
      walletCreditAmountInr: eligibleRewardPoints * REWARD_POINT_INR_VALUE,
      deliveredAt: new Date(baseMs).toISOString(),
      creditEligibleAt: eligibleAtIso,
      status: 'PENDING',
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    await this.upsertRewardRecord(record);
    await this.syncOrderRewardTotals(record.orderNumber);
    return record;
  }

  /**
   * Cancels pending/suspended rewards when an order or vendor split is cancelled or rejected.
   */
  async handleOrderCancelledOrRejected(params: {
    orderNumber: string;
    vendorOrderId?: string;
    vendorId?: string;
    reason?: string;
  }): Promise<void> {
    const nowIso = new Date().toISOString();
    const targets = rewardCredits.filter(
      (r) =>
        r.orderNumber === params.orderNumber &&
        (!params.vendorOrderId || r.vendorOrderId === params.vendorOrderId) &&
        (!params.vendorId || r.vendorId === params.vendorId) &&
        (r.status === 'PENDING' || r.status === 'SUSPENDED' || r.status === 'ELIGIBLE')
    );

    for (const rec of targets) {
      rec.status = 'CANCELLED';
      rec.cancellationReason =
        params.reason || 'Order was cancelled before reward credit clearance.';
      rec.cancelledAt = nowIso;
      rec.eligibleRewardPoints = 0;
      rec.walletCreditAmountInr = 0;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
    }

    if (targets.length > 0) {
      await this.syncOrderRewardTotals(params.orderNumber);
    }
  }

  /**
   * Suspends or recalculates reward points whenever a return request or refund occurs.
   */
  async handleReturnOrRefundEvent(params: {
    orderNumber: string;
    vendorId?: string;
    returnStatus: string;
    reason?: string;
  }): Promise<void> {
    const nowIso = new Date().toISOString();
    const upper = String(params.returnStatus || '').toUpperCase();
    const matching = rewardCredits.filter(
      (r) =>
        r.orderNumber === params.orderNumber &&
        (!params.vendorId || r.vendorId === params.vendorId) &&
        (r.status === 'PENDING' || r.status === 'SUSPENDED' || r.status === 'ELIGIBLE')
    );

    for (const rec of matching) {
      if (OPEN_RETURN_STATUSES.has(upper)) {
        rec.status = 'SUSPENDED';
        rec.suspensionReason =
          params.reason || `Return (${upper}) is under inspection.`;
        rec.updatedAt = nowIso;
        await this.upsertRewardRecord(rec);
      } else if (upper === 'REFUNDED' || upper === 'REJECTED') {
        await this.recomputeEligibilityForRecord(rec, Date.now());
      }
    }
    await this.syncOrderRewardTotals(params.orderNumber);
  }

  /**
   * Places a hold on pending rewards when a delivery dispute or failed handover is logged.
   */
  async handleDeliveryDisputeEvent(params: {
    orderNumber: string;
    vendorOrderId?: string;
    reason?: string;
  }): Promise<void> {
    const nowIso = new Date().toISOString();
    const matching = rewardCredits.filter(
      (r) =>
        r.orderNumber === params.orderNumber &&
        (!params.vendorOrderId || r.vendorOrderId === params.vendorOrderId) &&
        (r.status === 'PENDING' || r.status === 'ELIGIBLE')
    );
    for (const rec of matching) {
      rec.status = 'SUSPENDED';
      rec.suspensionReason =
        params.reason || 'Held pending delivery dispute resolution.';
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
    }
  }

  private computeRemainingPointsAfterReturns(
    rec: RewardCreditRecord,
    vo: any
  ): number {
    const baseItems =
      Array.isArray(vo?.items) && vo.items.length > 0 ? vo.items : rec.items || [];

    const { vendorReturns } = getVendorCollections();
    const refundedReturns = vendorReturns.filter(
      (rt: any) =>
        (rt.orderNumber === rec.orderNumber || rt.orderId === rec.orderId) &&
        (!rec.vendorId || rt.vendorId === rec.vendorId) &&
        String(rt.status || '').toUpperCase() === 'REFUNDED'
    );

    const returnedByKey = new Map<string, number>();
    for (const rt of refundedReturns) {
      for (const item of rt.items || []) {
        const key = String(item.sku || item.productId || '').trim();
        if (!key) continue;
        returnedByKey.set(
          key,
          (returnedByKey.get(key) || 0) + normalizeInt(item.quantity || 1)
        );
      }
    }

    let remainingPoints = 0;
    for (const it of baseItems) {
      const qty = Math.max(1, normalizeInt(it.quantity || 1));
      const keySku = String(it.sku || '').trim();
      const keyProd = String(it.productId || '').trim();
      const returned = Math.min(
        qty,
        (keySku ? returnedByKey.get(keySku) || 0 : 0) ||
          (keyProd ? returnedByKey.get(keyProd) || 0 : 0)
      );
      const perUnit = normalizeInt(
        it.rewardPointsPerUnit ??
          (it.totalEstimatedRewardPoints
            ? Math.floor(Number(it.totalEstimatedRewardPoints) / qty)
            : it.estimatedRewardPoints
              ? Math.floor(Number(it.estimatedRewardPoints) / qty)
              : 0)
      );
      const keptQty = Math.max(0, qty - returned);
      remainingPoints += perUnit * keptQty;
    }

    return remainingPoints;
  }

  private hasActiveDispute(rec: RewardCreditRecord): string | null {
    const openTicket = (dbStore.tickets as any[]).find((t) => {
      if (!t) return false;
      const st = String(t.status || '').toUpperCase();
      if (st === 'RESOLVED' || st === 'CLOSED') return false;
      const matchesOrder =
        (rec.vendorOrderId && t.vendorOrderId === rec.vendorOrderId) ||
        t.orderNumber === rec.orderNumber ||
        t.orderId === rec.orderId;
      if (!matchesOrder) return false;
      const cat = String(t.category || t.deliveryIssueCategory || '').toUpperCase();
      const subj = String(t.subject || '').toLowerCase();
      return (
        t.source === 'DELIVERY_PARTNER' ||
        Boolean(t.deliveryIssueCategory) ||
        cat.includes('DELIVER') ||
        cat.includes('DAMAG') ||
        cat.includes('DISPUTE') ||
        subj.includes('dispute') ||
        subj.includes('damage')
      );
    });
    if (!openTicket) return null;
    return `Delivery / support dispute open (#${openTicket.ticketNumber || openTicket.id}).`;
  }

  /**
   * Re-validates order, payment, return/refund, and dispute checks before crediting.
   */
  private async recomputeEligibilityForRecord(
    rec: RewardCreditRecord,
    nowMs: number
  ): Promise<'SKIPPED' | 'CREDITED' | 'UPDATED'> {
    if (rec.status === 'CREDITED' || rec.status === 'CANCELLED') {
      return 'SKIPPED';
    }
    const nowIso = new Date().toISOString();
    const { vendorOrders, vendorReturns } = getVendorCollections();
    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === rec.orderNumber || o.id === rec.orderId
    ) as any;
    const vo = vendorOrders.find(
      (v) =>
        (rec.vendorOrderId && v.id === rec.vendorOrderId) ||
        (v.orderNumber === rec.orderNumber && v.vendorId === rec.vendorId)
    ) as any;

    const orderStatus = String(masterOrder?.status || '').toUpperCase();
    const voStatus = String(vo?.status || '').toUpperCase();
    if (
      !masterOrder ||
      ['CANCELLED', 'REJECTED'].includes(orderStatus) ||
      ['CANCELLED', 'REJECTED'].includes(voStatus)
    ) {
      rec.status = 'CANCELLED';
      rec.cancellationReason = 'Order or vendor split was cancelled/rejected.';
      rec.cancelledAt = nowIso;
      rec.eligibleRewardPoints = 0;
      rec.walletCreditAmountInr = 0;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    const payStatus = String(
      vo?.paymentStatus || masterOrder.paymentStatus || ''
    ).toUpperCase();
    const refundStatus = String(masterOrder.refundStatus || '').toUpperCase();
    if (
      payStatus === 'REFUNDED' ||
      refundStatus === 'REFUNDED' ||
      refundStatus === 'REFUND_INITIATED' ||
      orderStatus === 'RETURNED'
    ) {
      const remainingPoints = this.computeRemainingPointsAfterReturns(rec, vo);
      if (remainingPoints <= 0) {
        rec.status = 'CANCELLED';
        rec.cancellationReason = 'Payment refunded or full order returned.';
        rec.cancelledAt = nowIso;
        rec.eligibleRewardPoints = 0;
        rec.walletCreditAmountInr = 0;
        rec.updatedAt = nowIso;
        await this.upsertRewardRecord(rec);
        return 'UPDATED';
      }
      rec.eligibleRewardPoints = remainingPoints;
      rec.walletCreditAmountInr = remainingPoints * rec.conversionRateInrPerPoint;
    }

    if (payStatus !== 'PAID') {
      rec.status = 'SUSPENDED';
      rec.suspensionReason = `Waiting for payment confirmation (status: ${payStatus || 'PENDING'}).`;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    if (!['DELIVERED', 'COMPLETED'].includes(voStatus || orderStatus)) {
      rec.status = 'SUSPENDED';
      rec.suspensionReason = `Fulfillment is not in delivered state (${voStatus || orderStatus}).`;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    // Check open return requests for this split
    const openRet = vendorReturns.find(
      (rt: any) =>
        (rt.orderNumber === rec.orderNumber || rt.orderId === rec.orderId) &&
        (!rec.vendorId || rt.vendorId === rec.vendorId) &&
        OPEN_RETURN_STATUSES.has(String(rt.status || '').toUpperCase())
    );
    if (openRet) {
      rec.status = 'SUSPENDED';
      rec.suspensionReason = `Open return request (${openRet.status}) in progress.`;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    // Check any active delivery dispute tickets
    const disputeReason = this.hasActiveDispute(rec);
    if (disputeReason) {
      rec.status = 'SUSPENDED';
      rec.suspensionReason = disputeReason;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    // Recompute kept quantity points after any completed partial refunds
    const remainingPoints = this.computeRemainingPointsAfterReturns(rec, vo);
    rec.eligibleRewardPoints = remainingPoints;
    rec.walletCreditAmountInr = remainingPoints * rec.conversionRateInrPerPoint;
    if (remainingPoints <= 0) {
      rec.status = 'CANCELLED';
      rec.cancellationReason = 'All reward-eligible items were returned/refunded.';
      rec.cancelledAt = nowIso;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);
      return 'UPDATED';
    }

    // Check 3-day waiting period gate before crediting
    const eligibleMs = Date.parse(rec.creditEligibleAt);
    if (Number.isFinite(eligibleMs) && nowMs < eligibleMs) {
      if (rec.status === 'SUSPENDED') {
        rec.status = 'PENDING';
        rec.suspensionReason = undefined;
        rec.updatedAt = nowIso;
        await this.upsertRewardRecord(rec);
        return 'UPDATED';
      }
      return 'SKIPPED';
    }

    rec.status = 'ELIGIBLE';
    rec.suspensionReason = undefined;
    rec.updatedAt = nowIso;
    await this.upsertRewardRecord(rec);

    return await this.creditEligibleRewardRecord(rec, masterOrder, vo);
  }

  private async creditEligibleRewardRecord(
    rec: RewardCreditRecord,
    masterOrder: any,
    vo: any
  ): Promise<'SKIPPED' | 'CREDITED'> {
    if (activeRewardProcessLocks.has(rec.id)) {
      return 'SKIPPED';
    }
    activeRewardProcessLocks.add(rec.id);
    try {
      if (rec.status !== 'ELIGIBLE' || rec.walletTransactionId) {
        return 'SKIPPED';
      }

      // Duplicate transaction ledger safety guard
      const existingTxn = dbStore.walletTransactions.find(
        (tx: any) =>
          tx.rewardCreditId === rec.id &&
          tx.category === 'REWARD' &&
          ['COMPLETED', 'SUCCESS'].includes(String(tx.status || '').toUpperCase())
      ) as any;
      if (existingTxn) {
        rec.status = 'CREDITED';
        rec.creditedAt = rec.creditedAt || existingTxn.createdAt || new Date().toISOString();
        rec.walletTransactionId = existingTxn.id;
        rec.updatedAt = new Date().toISOString();
        await this.upsertRewardRecord(rec);
        await this.syncOrderRewardTotals(rec.orderNumber);
        return 'SKIPPED';
      }

      const pointsToCredit = Math.max(0, normalizeInt(rec.eligibleRewardPoints));
      const creditAmountInr =
        Math.round(pointsToCredit * rec.conversionRateInrPerPoint * 100) / 100;
      if (pointsToCredit <= 0 || creditAmountInr <= 0) {
        return 'SKIPPED';
      }

      const nowIso = new Date().toISOString();
      const customerId = rec.customerId || masterOrder?.customerId || 'cust-guest';
      const tenantId = rec.tenantId || masterOrder?.tenantId || FALLBACK_TENANT_ID;
      const custRec = companyAdminDataService.customers.get(customerId) as any;
      const {
        getAuthoritativeWalletBalance,
        isWalletSeedDemoCustomer,
        saveWalletTransaction,
      } = getPaymentHelpers();
      const prevBal = getAuthoritativeWalletBalance(customerId);
      const nextBal = Math.round((prevBal + creditAmountInr) * 100) / 100;

      if (custRec) {
        custRec.walletBalance = nextBal;
        custRec.updatedAt = nowIso;
        await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
      }
      if (isWalletSeedDemoCustomer(customerId)) {
        dbStore.walletBalance = nextBal;
      }

      const rewardTx: WalletTransaction = {
        id: `wtx_rew_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
        customerId,
        tenantId,
        referenceNumber: `WREW-${Date.now().toString().slice(-6)}`,
        type: 'CREDIT',
        amount: creditAmountInr,
        currency: 'INR',
        category: 'REWARD',
        status: 'COMPLETED',
        description: `Reward points credited for successfully delivered products (+${pointsToCredit} pts, Order #${rec.orderNumber}).`,
        orderId: rec.orderNumber,
        rewardPoints: pointsToCredit,
        rewardCreditId: rec.id,
        fulfillmentRef: rec.fulfillmentRef,
        createdAt: nowIso,
        balanceAfter: nextBal,
      };
      await saveWalletTransaction(rewardTx);

      rec.status = 'CREDITED';
      rec.creditedAt = nowIso;
      rec.walletTransactionId = rewardTx.id;
      rec.suspensionReason = undefined;
      rec.updatedAt = nowIso;
      await this.upsertRewardRecord(rec);

      if (vo) {
        vo.creditedRewardPoints =
          normalizeInt(vo.creditedRewardPoints) + pointsToCredit;
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
      }
      await this.syncOrderRewardTotals(rec.orderNumber);

      if (customerId !== 'cust-guest') {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'CUSTOMER',
          recipientId: customerId,
          type: 'PAYMENT',
          title: 'Your reward points have been credited to your Buildora Wallet!',
          message: `Your reward points have been credited to your Buildora Wallet! Order #${rec.orderNumber}: +${pointsToCredit.toLocaleString('en-IN')} pts (₹${creditAmountInr.toLocaleString('en-IN')}).`,
          severity: 'SUCCESS',
          actionUrl: '/account/wallet',
          metadata: {
            orderNumber: rec.orderNumber,
            vendorOrderId: rec.vendorOrderId,
            rewardCreditId: rec.id,
            rewardPoints: pointsToCredit,
            amount: creditAmountInr,
            transactionId: rewardTx.id,
            dedupKey: `rew-cred-${rec.id}`,
          },
        });
        realtimeBus.emitToCustomer(
          customerId,
          'wallet.balance.updated',
          {
            transactionId: rewardTx.id,
            newBalance: nextBal,
            category: 'REWARD',
            rewardPoints: pointsToCredit,
            orderNumber: rec.orderNumber,
          },
          tenantId
        );
      }

      this.logger.log(
        `Credited ${pointsToCredit} reward pts (₹${creditAmountInr}) for order #${rec.orderNumber} (${rec.id}) -> wallet tx ${rewardTx.id}`
      );
      return 'CREDITED';
    } finally {
      activeRewardProcessLocks.delete(rec.id);
    }
  }

  private async syncOrderRewardTotals(orderNumber: string): Promise<void> {
    if (!orderNumber) return;
    const order = dbStore.orders.find((o) => o.orderNumber === orderNumber) as any;
    if (!order) return;
    const records = rewardCredits.filter((r) => r.orderNumber === orderNumber);
    if (records.length === 0) return;

    const totalCredited = records
      .filter((r) => r.status === 'CREDITED')
      .reduce((s, r) => s + normalizeInt(r.eligibleRewardPoints), 0);
    const hasPending = records.some(
      (r) => r.status === 'PENDING' || r.status === 'SUSPENDED' || r.status === 'ELIGIBLE'
    );
    const allCancelled = records.every((r) => r.status === 'CANCELLED');

    order.creditedRewardPoints = totalCredited;
    order.rewardPointsStatus = allCancelled
      ? 'REVERSED'
      : totalCredited > 0 && hasPending
        ? 'PARTIAL'
        : totalCredited > 0
          ? 'CREDITED'
          : 'PENDING_WAITING_PERIOD';
    await platformPersistenceService.upsert(PlatformOrderModel, order);
  }

  /**
   * Sweeps all pending/suspended reward records and credits those that passed
   * the 3-day waiting period and all post-delivery checks.
   */
  async sweepDueRewards(nowMs: number = Date.now()): Promise<{
    evaluated: number;
    credited: number;
    updated: number;
  }> {
    let evaluated = 0;
    let credited = 0;
    let updated = 0;

    const candidates = rewardCredits.filter(
      (r) =>
        r.status === 'PENDING' ||
        r.status === 'SUSPENDED' ||
        r.status === 'ELIGIBLE'
    );
    for (const rec of candidates) {
      evaluated++;
      const outcome = await this.recomputeEligibilityForRecord(rec, nowMs);
      if (outcome === 'CREDITED') credited++;
      else if (outcome === 'UPDATED') updated++;
    }

    return { evaluated, credited, updated };
  }

  private buildOrderRewardBreakdown(items: any[]): OrderRewardItemBreakdown[] {
    const breakdown: OrderRewardItemBreakdown[] = [];
    for (const it of items || []) {
      const qty = Math.max(1, normalizeInt(it.quantity || 1));
      const perUnit = normalizeInt(
        it.rewardPointsPerUnit ?? it.rewardPoints ?? 0
      );
      const totalEstimated = normalizeInt(
        it.totalEstimatedRewardPoints ??
          it.actualEligibleRewardPoints ??
          perUnit * qty
      );
      if (perUnit <= 0 && totalEstimated <= 0) continue;
      const effectivePerUnit =
        perUnit > 0 ? perUnit : Math.floor(totalEstimated / qty);
      const totalPts = effectivePerUnit > 0 ? effectivePerUnit * qty : totalEstimated;
      breakdown.push({
        productId: String(it.productId || it.id || ''),
        variantId: it.variantId ? String(it.variantId) : undefined,
        sku: it.sku ? String(it.sku) : undefined,
        productName: String(
          it.name || it.productName || 'Construction Material'
        ),
        quantity: qty,
        rewardPointsPerUnit: effectivePerUnit,
        totalPoints: totalPts,
        vendorId: it.vendorId ? String(it.vendorId) : undefined,
      });
    }
    return breakdown;
  }

  /**
   * Computes customer-facing reward breakdown & 5-state eligibility status
   * for an order or individual vendor split using preserved snapshot values.
   */
  getOrderRewardSummary(params: {
    order: any;
    vendorSplits?: any[];
    split?: any;
    returns?: any[];
    nowMs?: number;
  }): OrderRewardSummary {
    const nowMs = params.nowMs ?? Date.now();
    const order = params.order || {};
    const split = params.split;
    const rawItems = split
      ? Array.isArray(split.items)
        ? split.items
        : []
      : Array.isArray(order.items)
        ? order.items
        : [];
    const items = this.buildOrderRewardBreakdown(rawItems);
    const totalFromItems = items.reduce((s, it) => s + it.totalPoints, 0);
    const totalRewardPoints =
      totalFromItems > 0
        ? totalFromItems
        : normalizeInt(
            split?.estimatedRewardPoints ?? order.estimatedRewardPoints ?? 0
          );

    if (totalRewardPoints <= 0) {
      return {
        hasRewards: false,
        status: 'NONE',
        statusLabel: 'No Rewards',
        statusMessage: '',
        totalRewardPoints: 0,
        creditedRewardPoints: 0,
        pendingRewardPoints: 0,
        blockedRewardPoints: 0,
        pointValueInr: REWARD_POINT_INR_VALUE,
        walletCreditAmountInr: 0,
        waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
        items: [],
      };
    }

    const orderNum = String(order.orderNumber || '');
    const matchingRecords = rewardCredits.filter((r) => {
      if (r.orderNumber !== orderNum && r.orderId !== order.id) return false;
      if (!split) return true;
      return (
        (split.vendorOrderId && r.vendorOrderId === split.vendorOrderId) ||
        (split.id && r.vendorOrderId === split.id) ||
        (split.vendorId && r.vendorId === split.vendorId)
      );
    });

    const creditedRecords = matchingRecords.filter(
      (r) => r.status === 'CREDITED'
    );
    const eligibleRecords = matchingRecords.filter(
      (r) => r.status === 'ELIGIBLE'
    );
    const pendingRecords = matchingRecords.filter(
      (r) => r.status === 'PENDING'
    );
    const suspendedRecords = matchingRecords.filter(
      (r) => r.status === 'SUSPENDED'
    );
    const cancelledRecords = matchingRecords.filter(
      (r) => r.status === 'CANCELLED'
    );

    const creditedRewardPoints =
      creditedRecords.length > 0
        ? creditedRecords.reduce(
            (s, r) => s + normalizeInt(r.eligibleRewardPoints),
            0
          )
        : split
          ? normalizeInt(split.creditedRewardPoints ?? 0)
          : normalizeInt(order.creditedRewardPoints ?? 0);
    const blockedRewardPoints = suspendedRecords.reduce(
      (s, r) => s + normalizeInt(r.eligibleRewardPoints),
      0
    );
    const pendingRewardPoints =
      pendingRecords.reduce(
        (s, r) => s + normalizeInt(r.eligibleRewardPoints),
        0
      ) +
      eligibleRecords.reduce(
        (s, r) => s + normalizeInt(r.eligibleRewardPoints),
        0
      );

    const effectiveStatus = String(
      split?.status || order.status || 'ORDER_PLACED'
    ).toUpperCase();
    const payStatus = String(
      split?.paymentStatus || order.paymentStatus || ''
    ).toUpperCase();
    const refundStatus = String(order.refundStatus || '').toUpperCase();
    const returns = Array.isArray(params.returns) ? params.returns : [];
    const hasOpenReturn = returns.some((rt: any) =>
      OPEN_RETURN_STATUSES.has(String(rt?.status || '').toUpperCase())
    );
    const hasRefundedReturn = returns.some(
      (rt: any) => String(rt?.status || '').toUpperCase() === 'REFUNDED'
    );

    const deliveredAt = split
      ? split.deliveredAt || matchingRecords[0]?.deliveredAt
      : order.deliveredAt ||
        order.actualDeliveryTime ||
        matchingRecords[0]?.deliveredAt;
    const creditEligibleAt =
      matchingRecords.find((r) => r.creditEligibleAt)?.creditEligibleAt ||
      (deliveredAt && Number.isFinite(Date.parse(deliveredAt))
        ? new Date(
            Date.parse(deliveredAt) + REWARD_WAITING_PERIOD_MS
          ).toISOString()
        : undefined);
    const latestCredited = creditedRecords[0];

    const isOrderCancelled =
      ['CANCELLED', 'REJECTED', 'RETURNED', 'REFUNDED'].includes(
        effectiveStatus
      ) ||
      payStatus === 'FAILED' ||
      payStatus === 'REFUNDED' ||
      refundStatus === 'REFUNDED' ||
      (matchingRecords.length > 0 &&
        cancelledRecords.length === matchingRecords.length);

    // 5. CANCELLED / NOT ELIGIBLE
    if (isOrderCancelled && creditedRewardPoints === 0) {
      const reason =
        cancelledRecords.find((r) => r.cancellationReason)?.cancellationReason ||
        order.cancellationReason ||
        (payStatus === 'FAILED'
          ? 'Payment failed or invalid.'
          : refundStatus === 'REFUNDED' ||
              payStatus === 'REFUNDED' ||
              hasRefundedReturn
            ? 'Order was returned or refunded.'
            : 'Order was cancelled before reward credit clearance.');
      return {
        hasRewards: true,
        status: 'CANCELLED_NOT_ELIGIBLE',
        statusLabel: 'Cancelled / Not Eligible',
        statusMessage: reason,
        totalRewardPoints,
        creditedRewardPoints: 0,
        pendingRewardPoints: 0,
        blockedRewardPoints: 0,
        pointValueInr: REWARD_POINT_INR_VALUE,
        walletCreditAmountInr: 0,
        waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
        deliveredAt,
        reason,
        items,
      };
    }

    const activeSplits = Array.isArray(params.vendorSplits)
      ? params.vendorSplits
      : [];
    const hasUndeliveredRewardSplit =
      !split &&
      activeSplits.some((sp: any) => {
        const spSt = String(sp?.status || '').toUpperCase();
        const spHasRewards =
          Array.isArray(sp?.items) &&
          sp.items.some(
            (i: any) =>
              normalizeInt(
                i.rewardPointsPerUnit ?? i.totalEstimatedRewardPoints ?? 0
              ) > 0
          );
        return (
          spHasRewards &&
          ![
            'DELIVERED',
            'COMPLETED',
            'CANCELLED',
            'REJECTED',
            'RETURNED',
            'REFUNDED',
          ].includes(spSt)
        );
      });

    // 4. CREDITED (full) or PARTIAL (multi-vendor partial delivery)
    if (creditedRewardPoints > 0) {
      const remainingOpen =
        pendingRewardPoints > 0 ||
        blockedRewardPoints > 0 ||
        hasUndeliveredRewardSplit;
      if (remainingOpen) {
        return {
          hasRewards: true,
          status: 'PARTIAL',
          statusLabel: 'Partially Credited',
          statusMessage:
            'Credited for eligible delivered items; remaining supplier items await delivery or 3-day verification.',
          totalRewardPoints,
          creditedRewardPoints,
          pendingRewardPoints,
          blockedRewardPoints,
          pointValueInr: REWARD_POINT_INR_VALUE,
          walletCreditAmountInr: creditedRewardPoints * REWARD_POINT_INR_VALUE,
          waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
          deliveredAt,
          creditEligibleAt,
          creditedAt: latestCredited?.creditedAt,
          walletTransactionId: latestCredited?.walletTransactionId,
          items,
        };
      }
      return {
        hasRewards: true,
        status: 'CREDITED',
        statusLabel: 'Credited',
        statusMessage:
          'Your reward points have been credited to your Buildora Wallet.',
        totalRewardPoints,
        creditedRewardPoints,
        pendingRewardPoints: 0,
        blockedRewardPoints: 0,
        pointValueInr: REWARD_POINT_INR_VALUE,
        walletCreditAmountInr: creditedRewardPoints * REWARD_POINT_INR_VALUE,
        waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
        deliveredAt,
        creditEligibleAt,
        creditedAt: latestCredited?.creditedAt,
        walletTransactionId: latestCredited?.walletTransactionId,
        items,
      };
    }

    // 3. ELIGIBLE FOR CREDIT
    const isWindowElapsed =
      creditEligibleAt &&
      Number.isFinite(Date.parse(creditEligibleAt)) &&
      nowMs >= Date.parse(creditEligibleAt);
    if (
      (eligibleRecords.length > 0 ||
        (['DELIVERED', 'COMPLETED'].includes(effectiveStatus) &&
          payStatus === 'PAID' &&
          !hasOpenReturn &&
          suspendedRecords.length === 0 &&
          isWindowElapsed)) &&
      pendingRewardPoints + blockedRewardPoints >= 0
    ) {
      const eligiblePts =
        eligibleRecords.reduce(
          (s, r) => s + normalizeInt(r.eligibleRewardPoints),
          0
        ) || totalRewardPoints;
      return {
        hasRewards: true,
        status: 'ELIGIBLE_FOR_CREDIT',
        statusLabel: 'Eligible for Credit',
        statusMessage: 'Your reward points are ready to be credited.',
        totalRewardPoints,
        creditedRewardPoints: 0,
        pendingRewardPoints: eligiblePts,
        blockedRewardPoints: 0,
        pointValueInr: REWARD_POINT_INR_VALUE,
        walletCreditAmountInr: eligiblePts * REWARD_POINT_INR_VALUE,
        waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
        deliveredAt,
        creditEligibleAt,
        items,
      };
    }

    // 2. DELIVERED - VERIFICATION PENDING
    const isDelivered =
      ['DELIVERED', 'COMPLETED', 'PARTIALLY_DELIVERED'].includes(
        effectiveStatus
      ) ||
      pendingRecords.length > 0 ||
      suspendedRecords.length > 0;
    if (isDelivered) {
      const holdReason =
        suspendedRecords.find((r) => r.suspensionReason)?.suspensionReason ||
        (hasOpenReturn
          ? 'Held while return request is under review.'
          : undefined);
      const pendingDisplayPts =
        pendingRecords.reduce(
          (s, r) => s + normalizeInt(r.eligibleRewardPoints),
          0
        ) || totalRewardPoints;
      return {
        hasRewards: true,
        status: 'DELIVERED_VERIFICATION_PENDING',
        statusLabel: 'Delivered – Verification Pending',
        statusMessage:
          holdReason ||
          'Your reward points will be credited after the 3-day verification period.',
        totalRewardPoints,
        creditedRewardPoints: 0,
        pendingRewardPoints: blockedRewardPoints > 0 ? 0 : pendingDisplayPts,
        blockedRewardPoints,
        pointValueInr: REWARD_POINT_INR_VALUE,
        walletCreditAmountInr: totalRewardPoints * REWARD_POINT_INR_VALUE,
        waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
        deliveredAt,
        creditEligibleAt,
        reason: holdReason,
        items,
      };
    }

    // 1. PENDING (order placed / in progress, not yet delivered)
    return {
      hasRewards: true,
      status: 'PENDING',
      statusLabel: 'Pending',
      statusMessage: 'Reward points will be credited after successful delivery.',
      totalRewardPoints,
      creditedRewardPoints: 0,
      pendingRewardPoints: totalRewardPoints,
      blockedRewardPoints: 0,
      pointValueInr: REWARD_POINT_INR_VALUE,
      walletCreditAmountInr: totalRewardPoints * REWARD_POINT_INR_VALUE,
      waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
      items,
    };
  }

  getCustomerRewardSummary(customerId: string) {
    const {
      getAuthoritativeWalletBalance,
      isWalletSeedDemoCustomer,
    } = getPaymentHelpers();
    const isSeed = isWalletSeedDemoCustomer(customerId);
    const records = rewardCredits
      .filter((r) => (r.customerId ? r.customerId === customerId : isSeed))
      .sort(
        (a, b) =>
          new Date(b.updatedAt || b.createdAt || 0).getTime() -
          new Date(a.updatedAt || a.createdAt || 0).getTime()
      );

    const pendingCredits = records
      .filter(
        (r) =>
          r.status === 'PENDING' ||
          r.status === 'SUSPENDED' ||
          r.status === 'ELIGIBLE'
      )
      .map((r) => ({
        ...r,
        remainingMs: Math.max(0, Date.parse(r.creditEligibleAt) - Date.now()),
      }))
      .sort(
        (a, b) =>
          Date.parse(a.creditEligibleAt || '') -
          Date.parse(b.creditEligibleAt || '')
      );

    const totalPendingPoints = records
      .filter((r) => r.status === 'PENDING' || r.status === 'ELIGIBLE')
      .reduce((s, r) => s + normalizeInt(r.eligibleRewardPoints), 0);
    const totalBlockedPoints = records
      .filter((r) => r.status === 'SUSPENDED')
      .reduce((s, r) => s + normalizeInt(r.eligibleRewardPoints), 0);
    const totalCreditedPoints = records
      .filter((r) => r.status === 'CREDITED')
      .reduce((s, r) => s + normalizeInt(r.eligibleRewardPoints), 0);

    const custRec = companyAdminDataService.customers.get(customerId) as any;
    const legacyPointsBalance = Math.max(
      0,
      normalizeInt(custRec?.rewardPoints ?? 0)
    );
    const walletBalance = getAuthoritativeWalletBalance(customerId);

    return {
      walletBalance,
      pointValueInr: REWARD_POINT_INR_VALUE,
      waitingPeriodDays: REWARD_WAITING_PERIOD_DAYS,
      totalPendingPoints,
      totalBlockedPoints,
      totalCreditedPoints,
      legacyPointsBalance,
      pendingCredits,
      history: records,
    };
  }
}

export const rewardPointsService = new RewardPointsService();
