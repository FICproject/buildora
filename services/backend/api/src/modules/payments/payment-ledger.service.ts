import { BadRequestException, ForbiddenException } from '@nestjs/common';
import * as crypto from 'crypto';
import { Order, WalletTransaction } from '@buildora/types';
import { dbStore } from '../../database/store';
import {
  PlatformOrderModel,
  PlatformPaymentModel,
  PlatformWalletTxnModel,
  platformPersistenceService,
} from '../../database/platform-persistence.service';
import {
  CompanyCustomerModel,
  companyAdminPersistenceService,
} from '../company-admin/services/company-admin-persistence.service';
import { companyAdminDataService } from '../company-admin/services/company-admin-data.service';
import { platformNotificationService } from '../notifications/platform-notification.service';
import { realtimeBus } from '../realtime/realtime-bus';
import { DEFAULT_TENANT_ID, vendorOrders } from '../vendors/controllers/vendor.controller';
import { orderSyncService } from '../orders/services/order-sync.service';
import { validateAndPriceCheckout, CheckoutPricingInput } from '../checkout/checkout-pricing.util';
import {
  isCustomerSeedDemo,
  sanitizeCustomerName,
} from '../customer/customer-profile.util';

export type LedgerPaymentStatus =
  | 'INITIATED'
  | 'CREATED'
  | 'PENDING'
  | 'AUTHORIZED'
  | 'CAPTURED'
  | 'SUCCESS'
  | 'FAILED'
  | 'CANCELLED'
  | 'REFUND_PENDING'
  | 'REFUNDED'
  | 'PARTIALLY_REFUNDED';
export type LedgerPaymentMethod = 'COD' | 'UPI' | 'CARD' | 'NETBANKING' | 'WALLET' | 'PAY_LATER' | 'RAZORPAY';

export function normalizeRazorpayPaymentMethod(rawMethod?: string): LedgerPaymentMethod {
  const clean = String(rawMethod || '').trim().toLowerCase();
  if (clean === 'upi') return 'UPI';
  if (clean === 'card') return 'CARD';
  if (clean === 'netbanking') return 'NETBANKING';
  if (clean === 'wallet') return 'WALLET';
  if (clean === 'paylater' || clean === 'pay_later') return 'PAY_LATER';
  if (clean === 'cod') return 'COD';
  return 'RAZORPAY';
}

export interface PaymentRecord {
  id: string;
  tenantId: string;
  customerId: string;
  purpose?: 'ORDER' | 'WALLET_TOPUP';
  orderId: string;
  orderNumber: string;
  attemptNumber?: number;
  walletTransactionId?: string;
  walletCreditRef?: string;
  paymentMethod: LedgerPaymentMethod;
  verifiedGatewayMethod?: string;
  paymentChannelDetails?: string;
  status: LedgerPaymentStatus;
  amount: number;
  amountInPaise: number;
  currency: string;
  receipt?: string;
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
  razorpayRefundId?: string;
  refundAmount?: number;
  razorpaySignatureVerified?: boolean;
  failureReason?: string;
  processedWebhookEventIds: string[];
  webhookAuditLog?: Array<{
    eventId: string;
    event: string;
    outcome: string;
    timestamp: string;
  }>;
  createdAt: string;
  authorizedAt?: string;
  paidAt?: string;
  verifiedAt?: string;
  updatedAt: string;
}

export const idempotencyOrderCache = new Map<string, any>();
export const idempotencyWalletTopupCache = new Map<string, any>();
const activeWalletCreditLocks = new Set<string>();
const activeCustomerWalletDebitLocks = new Set<string>();

export async function reverseWalletDebitForOrder(params: {
  order: any;
  reason?: string;
}) {
  const order = params.order;
  const walletUsed = Number(order?.walletUsed || 0);
  if (!order || walletUsed <= 0 || order.walletReversed || order.refundedOnCancel) {
    return { reversed: false, amount: 0 };
  }
  order.walletReversed = true;
  const customerId = order.customerId || 'cust-guest';
  const tenantId = order.tenantId || DEFAULT_TENANT_ID;
  const nowIso = new Date().toISOString();
  const custRec = companyAdminDataService.customers.get(customerId);
  const currentBal = getAuthoritativeWalletBalance(customerId);
  const nextBal = Math.round((currentBal + walletUsed) * 100) / 100;

  if (custRec) {
    custRec.walletBalance = nextBal;
    await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
  }
  if (isWalletSeedDemoCustomer(customerId)) {
    dbStore.walletBalance = nextBal;
  }

  const revTx: WalletTransaction = {
    id: `wtx_rev_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
    customerId,
    tenantId,
    referenceNumber: `WREV-${Date.now().toString().slice(-6)}`,
    type: 'CREDIT',
    amount: walletUsed,
    currency: 'INR',
    category: 'REVERSAL' as any,
    status: 'COMPLETED',
    description:
      params.reason || `Wallet reversal for incomplete checkout #${order.orderNumber}`,
    orderId: order.orderNumber,
    createdAt: nowIso,
    balanceAfter: nextBal,
  };
  await saveWalletTransaction(revTx);

  if (customerId !== 'cust-guest') {
    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'CUSTOMER',
      recipientId: customerId,
      type: 'PAYMENT',
      title: `Buildora Cash Restored (+₹${walletUsed.toLocaleString('en-IN')})`,
      message: `₹${walletUsed.toLocaleString('en-IN')} from cancelled checkout #${order.orderNumber} was returned to your Buildora Cash Wallet.`,
      severity: 'INFO',
      actionUrl: '/account/wallet',
      metadata: { orderNumber: order.orderNumber, amount: walletUsed, transactionId: revTx.id },
    });
  }
  return { reversed: true, amount: walletUsed, balanceAfter: nextBal, transaction: revTx };
}

export async function creditCustomerWalletRefund(params: {
  customerId: string;
  tenantId?: string;
  amount: number;
  orderNumber: string;
  description?: string;
}) {
  const cleanAmount = Math.round(Number(params.amount || 0) * 100) / 100;
  if (!params.customerId || cleanAmount <= 0) {
    return { credited: false, amount: 0 };
  }
  const tenantId = params.tenantId || DEFAULT_TENANT_ID;
  const nowIso = new Date().toISOString();
  const custRec = companyAdminDataService.customers.get(params.customerId);
  const currentBal = getAuthoritativeWalletBalance(params.customerId);
  const nextBal = Math.round((currentBal + cleanAmount) * 100) / 100;

  if (custRec) {
    custRec.walletBalance = nextBal;
    await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
  }
  if (isWalletSeedDemoCustomer(params.customerId)) {
    dbStore.walletBalance = nextBal;
  }

  const refundTx: WalletTransaction = {
    id: `wtx_ref_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
    customerId: params.customerId,
    tenantId,
    referenceNumber: `WREF-${Date.now().toString().slice(-6)}`,
    type: 'CREDIT',
    amount: cleanAmount,
    currency: 'INR',
    category: 'REFUND',
    status: 'COMPLETED',
    description: params.description || `Refund for Order #${params.orderNumber}`,
    orderId: params.orderNumber,
    createdAt: nowIso,
    balanceAfter: nextBal,
  };
  await saveWalletTransaction(refundTx);

  if (params.customerId !== 'cust-guest') {
    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'CUSTOMER',
      recipientId: params.customerId,
      type: 'PAYMENT',
      title: `Buildora Cash Refund (+₹${cleanAmount.toLocaleString('en-IN')})`,
      message: `₹${cleanAmount.toLocaleString('en-IN')} from Order #${params.orderNumber} has been credited to your Buildora Cash Wallet.`,
      severity: 'SUCCESS',
      actionUrl: '/account/wallet',
      metadata: { orderNumber: params.orderNumber, amount: cleanAmount, transactionId: refundTx.id },
    });
    realtimeBus.emitToCustomer(
      params.customerId,
      'wallet.balance.updated',
      {
        transactionId: refundTx.id,
        newBalance: nextBal,
        orderNumber: params.orderNumber,
      },
      tenantId
    );
  }

  return { credited: true, amount: cleanAmount, balanceAfter: nextBal, transaction: refundTx };
}

export function mapMethodToLedger(method?: string): LedgerPaymentMethod {
  const upper = String(method || '').toUpperCase();
  if (upper === 'COD') return 'COD';
  if (upper === 'UPI') return 'UPI';
  if (upper === 'CARD') return 'CARD';
  if (upper === 'NETBANKING') return 'NETBANKING';
  if (upper === 'WALLET') return 'WALLET';
  if (upper === 'PAY_LATER' || upper === 'PAYLATER') return 'PAY_LATER';
  return 'RAZORPAY';
}

export async function savePaymentRecord(payment: PaymentRecord) {
  const existingIdx = dbStore.payments.findIndex(
    (p: any) => p.id === payment.id || (payment.razorpayOrderId && p.razorpayOrderId === payment.razorpayOrderId)
  );
  if (existingIdx >= 0) {
    dbStore.payments[existingIdx] = payment;
  } else {
    dbStore.payments.unshift(payment);
  }
  await platformPersistenceService.upsert(PlatformPaymentModel, payment);
  return payment;
}

export function findPaymentRecord(query: {
  paymentId?: string;
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
  orderId?: string;
  orderNumber?: string;
  walletTransactionId?: string;
}): PaymentRecord | undefined {
  return dbStore.payments.find((p: PaymentRecord) => {
    if (query.paymentId && p.id === query.paymentId) return true;
    if (query.razorpayOrderId && p.razorpayOrderId === query.razorpayOrderId) return true;
    if (query.razorpayPaymentId && p.razorpayPaymentId === query.razorpayPaymentId) return true;
    if (query.orderId && p.orderId === query.orderId) return true;
    if (query.orderNumber && p.orderNumber === query.orderNumber) return true;
    if (query.walletTransactionId && p.walletTransactionId === query.walletTransactionId) return true;
    return false;
  });
}

export function findOrderPaymentAttempts(orderIdOrNumber: string): PaymentRecord[] {
  const clean = String(orderIdOrNumber || '').trim().toLowerCase();
  if (!clean) return [];
  return dbStore.payments
    .filter(
      (p: PaymentRecord) =>
        p.purpose !== 'WALLET_TOPUP' &&
        (String(p.orderId || '').toLowerCase() === clean ||
          String(p.orderNumber || '').toLowerCase() === clean)
    )
    .sort((a: PaymentRecord, b: PaymentRecord) =>
      String(b.createdAt || '').localeCompare(String(a.createdAt || ''))
    );
}

export function sanitizePaymentForCustomer(p: PaymentRecord) {
  return {
    id: p.id,
    orderId: p.orderId,
    orderNumber: p.orderNumber,
    attemptNumber: p.attemptNumber ?? 1,
    paymentMethod: p.paymentMethod,
    verifiedGatewayMethod: p.verifiedGatewayMethod,
    paymentChannelDetails: p.paymentChannelDetails,
    status: p.status,
    amount: p.amount,
    amountInPaise: p.amountInPaise,
    currency: p.currency,
    receipt: p.receipt,
    razorpayOrderId: p.razorpayOrderId,
    razorpayPaymentId: p.razorpayPaymentId,
    razorpayRefundId: p.razorpayRefundId,
    refundAmount: p.refundAmount,
    razorpaySignatureVerified: Boolean(p.razorpaySignatureVerified),
    failureReason: p.failureReason,
    createdAt: p.createdAt,
    authorizedAt: p.authorizedAt,
    paidAt: p.paidAt,
    verifiedAt: p.verifiedAt,
    updatedAt: p.updatedAt,
  };
}

/**
 * Authoritatively validates cart items, recalculates pricing server-side,
 * enforces COD/stock/address rules, persists order + payment ledger records,
 * and prevents duplicates via idempotency keys.
 */
export async function createAuthoritativeOrder(params: {
  body: CheckoutPricingInput & Record<string, any>;
  customerId: string;
  customerPhone?: string;
  customerName?: string;
  customerEmail?: string;
  tenantId?: string;
  idempotencyKey?: string;
  paymentMethod: string;
  reserveOnly: boolean;
}) {
  const tenantId = params.tenantId || DEFAULT_TENANT_ID;
  const customerId = params.customerId || 'cust-guest';
  const customerPhone = params.customerPhone || params.body.deliveryAddress?.mobile || '';

  // 0. Check customer account suspension
  orderSyncService.assertCustomerNotSuspended(customerId, customerPhone);

  // 1. Idempotency check
  if (params.idempotencyKey && idempotencyOrderCache.has(params.idempotencyKey)) {
    const cached = idempotencyOrderCache.get(params.idempotencyKey);
    const existingPay = findPaymentRecord({ orderId: cached.id });
    return {
      duplicatePrevented: true,
      order: cached,
      payment: existingPay,
    };
  }

  // 2. Authoritative server-side price, stock, serviceability & coupon validation
  const priced = validateAndPriceCheckout({ ...params.body, customerId }, tenantId);
  if (!priced.success) {
    throw new BadRequestException(priced.errors.join(' '));
  }

  const finalPayable = Number(priced.payableAmount ?? priced.summary.grandTotal ?? 0);
  const tenantCfg = priced.tenantCfg;

  // 3. Enforce COD limits if COD
  const ledgerMethod = mapMethodToLedger(params.paymentMethod);
  if (ledgerMethod === 'COD') {
    if (tenantCfg?.paymentConfig?.codEnabled === false) {
      throw new BadRequestException('Cash on Delivery is currently disabled by Company Admin.');
    }
    const maxCod = Number(tenantCfg?.paymentConfig?.codMaxOrderValue ?? 50000);
    if (maxCod > 0 && finalPayable > maxCod) {
      throw new BadRequestException(
        `Cash on Delivery is available for orders up to ₹${maxCod.toLocaleString('en-IN')} only. Please choose Pay Online.`
      );
    }
  }

  const walletUsed = Number(priced.summary.walletUsed || 0);
  if (walletUsed > 0 && activeCustomerWalletDebitLocks.has(customerId)) {
    throw new BadRequestException(
      'Another checkout using your Buildora Cash Wallet is currently in progress. Please wait a moment.'
    );
  }
  if (walletUsed > 0) {
    activeCustomerWalletDebitLocks.add(customerId);
  }

  let debitTx: WalletTransaction | undefined;
  let preDebitCustBalance: number | undefined;
  let newOrder: (Order & Record<string, any>) | undefined;
  let paymentRecord: PaymentRecord | undefined;

  try {
    const id = 'ord-' + Date.now() + '-' + Math.floor(100 + Math.random() * 900);
    const orderNumber = 'BLD-' + new Date().getFullYear() + '-' + Math.floor(1000 + Math.random() * 9000);
    const createdAt = new Date().toISOString();
    const isFullWalletOrder = walletUsed > 0 && finalPayable <= 0;
    const resolvedLedgerMethod: LedgerPaymentMethod = isFullWalletOrder
      ? 'WALLET'
      : ledgerMethod;
    const reserveOnly =
      resolvedLedgerMethod === 'COD' || isFullWalletOrder
        ? false
        : Boolean(params.reserveOnly);

    // 4. Synchronously validate & reserve wallet balance BEFORE awaiting stock checks (prevents double-spend race)
    if (walletUsed > 0) {
      const currentBal = getAuthoritativeWalletBalance(customerId);
      if (walletUsed > currentBal) {
        throw new BadRequestException(
          `Insufficient Buildora Cash balance (available ₹${currentBal}, requested ₹${walletUsed}).`
        );
      }
      preDebitCustBalance = currentBal;
      const nextBal = Math.max(0, Math.round((currentBal - walletUsed) * 100) / 100);
      const custRec = companyAdminDataService.customers.get(customerId);
      if (custRec) {
        custRec.walletBalance = nextBal;
        await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
      }
      if (isWalletSeedDemoCustomer(customerId)) {
        dbStore.walletBalance = nextBal;
      }
      debitTx = {
        id: `tx_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
        customerId,
        tenantId,
        referenceNumber: 'WTX-' + Date.now().toString().slice(-6),
        type: 'DEBIT',
        amount: walletUsed,
        currency: 'INR',
        category: 'CHECKOUT',
        status: 'COMPLETED',
        description: `Applied to Order #${orderNumber}`,
        orderId: orderNumber,
        createdAt,
        balanceAfter: nextBal,
      };
    }

    // 5. Atomic stock reservation/deduction (rollback wallet balance cleanly if stock allocation fails)
    try {
      await orderSyncService.reserveOrDeductItems(priced.validatedItems, reserveOnly, orderNumber);
    } catch (stockErr) {
      if (walletUsed > 0 && preDebitCustBalance !== undefined) {
        const custRec = companyAdminDataService.customers.get(customerId);
        if (custRec) {
          custRec.walletBalance = preDebitCustBalance;
          await companyAdminPersistenceService.upsert(CompanyCustomerModel, custRec);
        }
        if (isWalletSeedDemoCustomer(customerId)) {
          dbStore.walletBalance = preDebitCustBalance;
        }
      }
      throw stockErr;
    }

    if (debitTx) {
      await saveWalletTransaction(debitTx);
      if (customerId !== 'cust-guest') {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'CUSTOMER',
          recipientId: customerId,
          type: 'PAYMENT',
          title: `Buildora Cash Applied (-₹${walletUsed.toLocaleString('en-IN')})`,
          message: `₹${walletUsed.toLocaleString('en-IN')} from Buildora Cash Wallet was applied to Order #${orderNumber}.`,
          severity: 'INFO',
          actionUrl: '/account/wallet',
          metadata: { orderNumber, transactionId: debitTx.id, amount: walletUsed },
        });
      }
    }

    const deliverySpeed = params.body.deliverySpeed || 'ASAP_60';
    const estimatedDeliveryTime =
      params.body.estimatedDeliveryTime ||
      (deliverySpeed === 'ASAP_60' ? 'Within 60 minutes' : 'Tomorrow 8:00 AM - 11:00 AM');

    const paymentStatus = isFullWalletOrder ? 'PAID' : 'PENDING';
    // Resolve authoritative customer name from backend customer profile
    const cleanPhoneLookup = String(customerPhone || '').replace(/\D/g, '').slice(-10);
    let profileRecord: any = companyAdminDataService.customers.get(customerId);
    if (!profileRecord && cleanPhoneLookup) {
      profileRecord = Array.from(companyAdminDataService.customers.values()).find(
        (c) => String(c.phone || '').replace(/\D/g, '').slice(-10) === cleanPhoneLookup
      );
    }
    if (!profileRecord && companyAdminPersistenceService.isDbConnected()) {
      profileRecord = await CompanyCustomerModel.findOne({
        $or: [
          { id: customerId },
          ...(cleanPhoneLookup ? [{ phone: cleanPhoneLookup }, { phone: `+91${cleanPhoneLookup}` }] : []),
        ],
      })
        .lean()
        .exec();
    }
    const seedDemo = isCustomerSeedDemo(customerId, cleanPhoneLookup);
    const authoritativeProfileName = sanitizeCustomerName(profileRecord?.name, seedDemo);
    const fallbackRecipientName = sanitizeCustomerName(params.body.deliveryAddress?.recipientName, seedDemo);
    const fallbackParamName = sanitizeCustomerName(params.customerName, seedDemo);
    const resolvedCustomerName =
      authoritativeProfileName || fallbackParamName || fallbackRecipientName || 'Verified Customer';

    newOrder = {
      id,
      orderNumber,
      tenantId,
      customerId,
      customerName: resolvedCustomerName,
      customerPhone,
      customerEmail: params.customerEmail,
      createdAt,
      updatedAt: createdAt,
      items: priced.validatedItems,
      deliveryAddress: params.body.deliveryAddress as any,
      deliveryOption: deliverySpeed,
      estimatedDeliveryTime,
      paymentMethod: (isFullWalletOrder
        ? 'WALLET'
        : resolvedLedgerMethod === 'COD'
          ? 'COD'
          : 'RAZORPAY') as any,
      paymentStatus: paymentStatus as any,
      paidAt: isFullWalletOrder ? createdAt : undefined,
      stockReservedOnly: reserveOnly,
      subtotal: priced.summary.subtotal,
      itemDiscount: priced.summary.itemDiscount,
      couponDiscount: priced.summary.couponDiscount,
      couponCode: priced.coupon?.code || undefined,
      gstTotal: priced.summary.gstTotal,
      deliveryFee: priced.summary.deliveryFee,
      handlingFee: priced.summary.handlingFee,
      handlingBreakdown: priced.summary.handlingBreakdown,
      unloadingFee: priced.summary.unloadingFee,
      unloadingOptions: params.body.unloadingOptions,
      walletUsed,
      grandTotal: priced.summary.grandTotal,
      payableAmount: finalPayable,
      estimatedRewardPoints: Number(priced.totalEstimatedRewardPoints ?? priced.summary.estimatedRewardPoints ?? 0),
      creditedRewardPoints: 0,
      rewardPointsStatus:
        Number(priced.totalEstimatedRewardPoints ?? priced.summary.estimatedRewardPoints ?? 0) > 0
          ? 'PENDING_DELIVERY'
          : 'NONE',
      isBusinessOrder: Boolean(params.body.isBusinessOrder),
      gstin: params.body.isBusinessOrder && params.body.gstin ? String(params.body.gstin).trim().toUpperCase() : undefined,
      companyName: params.body.isBusinessOrder && params.body.companyName ? String(params.body.companyName).trim() : undefined,
      status: (isFullWalletOrder ? 'PAYMENT_VERIFIED' : 'ORDER_PLACED') as any,
      timeline: [
        {
          status: 'ORDER_PLACED' as const,
          title: 'Order Placed',
          description: isFullWalletOrder
            ? `Order created and ₹${walletUsed.toLocaleString('en-IN')} debited from Buildora Cash Wallet.`
            : resolvedLedgerMethod === 'COD'
              ? 'Pay on Delivery (COD) order created.'
              : 'Order created and stock reserved. Awaiting Razorpay online payment verification.',
          timestamp: createdAt,
          completed: true,
        },
        ...(isFullWalletOrder
          ? [
              {
                status: 'PAYMENT_VERIFIED' as const,
                title: 'Payment Confirmed',
                description: `Paid ₹${walletUsed.toLocaleString('en-IN')} using Buildora Cash Wallet.`,
                timestamp: createdAt,
                completed: true,
              },
            ]
          : []),
      ],
    };

    dbStore.orders.unshift(newOrder);
    await orderSyncService.splitAndCreateVendorOrders(newOrder, tenantId);
    await platformPersistenceService.upsert(PlatformOrderModel, newOrder);

    // 6. Create Payment Ledger Record
    paymentRecord = {
      id: 'pay_' + Date.now() + '_' + Math.floor(100 + Math.random() * 900),
      tenantId,
      customerId,
      orderId: id,
      orderNumber,
      paymentMethod: resolvedLedgerMethod,
      status: isFullWalletOrder
        ? 'SUCCESS'
        : resolvedLedgerMethod === 'COD'
          ? 'PENDING'
          : 'CREATED',
      amount: isFullWalletOrder ? walletUsed : finalPayable,
      amountInPaise: Math.round((isFullWalletOrder ? walletUsed : finalPayable) * 100),
      currency: 'INR',
      receipt: 'rcpt_' + orderNumber,
      paidAt: isFullWalletOrder ? createdAt : undefined,
      verifiedAt: isFullWalletOrder ? createdAt : undefined,
      processedWebhookEventIds: [],
      createdAt,
      updatedAt: createdAt,
    };
    await savePaymentRecord(paymentRecord);

    // 7. For COD or Full-Wallet orders, immediately update customer KPIs and notify Admin/Customer
    if (resolvedLedgerMethod === 'COD' || isFullWalletOrder) {
      const existingCustomer = companyAdminDataService.customers.get(customerId);
      if (existingCustomer) {
        existingCustomer.totalOrders = (existingCustomer.totalOrders || 0) + 1;
        existingCustomer.totalSpent =
          (existingCustomer.totalSpent || 0) + Number(priced.summary.grandTotal || finalPayable);
        (existingCustomer as any).lastOrderAt = createdAt;
      }

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'ORDER',
        title: isFullWalletOrder
          ? `New Wallet Order #${orderNumber}`
          : `New COD Order #${orderNumber}`,
        message: isFullWalletOrder
          ? `${newOrder.customerName} paid ₹${walletUsed.toLocaleString('en-IN')} using Buildora Cash Wallet.`
          : `${newOrder.customerName} placed a Pay On Delivery order worth ₹${finalPayable.toLocaleString('en-IN')}.`,
        severity: 'INFO',
        actionUrl: '/orders',
        metadata: { orderId: id, orderNumber },
      });
      if (customerId !== 'cust-guest') {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'CUSTOMER',
          recipientId: customerId,
          type: 'ORDER',
          title: `Order Confirmed #${orderNumber}`,
          message: isFullWalletOrder
            ? `Your order worth ₹${walletUsed.toLocaleString('en-IN')} has been confirmed with Buildora Cash Wallet.`
            : `Your Pay On Delivery order for ₹${finalPayable.toLocaleString('en-IN')} has been confirmed.`,
          severity: 'SUCCESS',
          actionUrl: `/orders/${orderNumber}`,
          metadata: { orderId: id, orderNumber },
        });
        realtimeBus.emitToCustomer(customerId, 'order.created', { order: newOrder }, tenantId);
      }
      realtimeBus.emitToAdmin('order.created', { order: newOrder }, tenantId);
    }

    if (params.idempotencyKey) {
      idempotencyOrderCache.set(params.idempotencyKey, newOrder);
    }

    return {
      duplicatePrevented: false,
      order: newOrder,
      payment: paymentRecord,
    };
  } finally {
    if (walletUsed > 0) {
      activeCustomerWalletDebitLocks.delete(customerId);
    }
  }
}

export async function finalizeSuccessfulOnlinePayment(params: {
  order: any;
  payment?: PaymentRecord;
  razorpayOrderId: string;
  razorpayPaymentId: string;
  verifiedBy: 'CALLBACK_SIGNATURE' | 'WEBHOOK' | 'RECONCILIATION';
  verifiedGatewayMethod?: string;
  paymentChannelDetails?: string;
}) {
  const { order, razorpayOrderId, razorpayPaymentId } = params;
  const nowIso = new Date().toISOString();
  const resolvedMethod = params.verifiedGatewayMethod
    ? normalizeRazorpayPaymentMethod(params.verifiedGatewayMethod)
    : params.payment?.paymentMethod && params.payment.paymentMethod !== 'RAZORPAY'
      ? params.payment.paymentMethod
      : 'RAZORPAY';

  // Replay protection: ensure this razorpayPaymentId is not already settled on another order
  const replayOther = dbStore.payments.find(
    (p: PaymentRecord) =>
      p.razorpayPaymentId === razorpayPaymentId &&
      p.status === 'SUCCESS' &&
      p.orderId !== order.id
  );
  if (replayOther) {
    throw new BadRequestException(
      `Razorpay payment ${razorpayPaymentId} has already been verified against order #${replayOther.orderNumber}.`
    );
  }

  // Check idempotency: already paid
  if (
    order.paymentStatus === 'PAID' &&
    order.paymentId === razorpayPaymentId &&
    params.payment?.status === 'SUCCESS'
  ) {
    return { alreadyFinalized: true, order, payment: params.payment };
  }
  if (order.paymentStatus === 'PAID' && order.paymentId && order.paymentId !== razorpayPaymentId) {
    throw new BadRequestException(
      `Order #${order.orderNumber} is already paid under reference ${order.paymentId}. Duplicate capture blocked.`
    );
  }

  // If stock had been temporarily released during a cancelled/failed attempt and now captured/retried
  if (order.stockReleased && !order.stockReservedOnly) {
    await orderSyncService.reserveOrDeductItems(order.items, true, order.orderNumber);
    order.stockReleased = false;
    order.stockReservedOnly = true;
  }

  await orderSyncService.commitReservedOrderStock(order);

  order.paymentStatus = 'PAID';
  order.paymentMethod = resolvedMethod;
  order.paymentChannelDetails = params.paymentChannelDetails || order.paymentChannelDetails;
  order.paymentId = razorpayPaymentId;
  order.razorpayOrderId = razorpayOrderId;
  order.razorpayPaymentId = razorpayPaymentId;
  order.paidAt = order.paidAt || nowIso;
  order.updatedAt = nowIso;
  if (['CANCELLED', 'ORDER_PLACED', 'PAYMENT_PENDING'].includes(String(order.status || '').toUpperCase())) {
    order.status = 'PAYMENT_VERIFIED';
  }
  order.timeline = Array.isArray(order.timeline) ? order.timeline : [];
  if (
    !order.timeline.some(
      (t: any) =>
        t.status === 'PAYMENT_VERIFIED' ||
        t.title === 'Payment Confirmed' ||
        t.title === 'Payment Verified & Stock Committed'
    )
  ) {
    order.timeline.push({
      status: 'PAYMENT_VERIFIED',
      title: 'Payment Confirmed',
      description: `Verified ${resolvedMethod} payment via Razorpay Ref: ${razorpayPaymentId} (${params.verifiedBy})`,
      timestamp: nowIso,
      completed: true,
    });
  }

  await platformPersistenceService.upsert(PlatformOrderModel, order);

  const paymentRecord: PaymentRecord = params.payment || findPaymentRecord({ razorpayOrderId, orderId: order.id }) || {
    id: 'pay_' + Date.now(),
    tenantId: order.tenantId || DEFAULT_TENANT_ID,
    customerId: order.customerId || 'cust-guest',
    orderId: order.id,
    orderNumber: order.orderNumber,
    paymentMethod: resolvedMethod,
    status: 'SUCCESS',
    amount: Number(order.payableAmount || order.grandTotal || 0),
    amountInPaise: Math.round(Number(order.payableAmount || order.grandTotal || 0) * 100),
    currency: 'INR',
    razorpayOrderId,
    razorpayPaymentId,
    processedWebhookEventIds: [],
    createdAt: order.createdAt || nowIso,
    updatedAt: nowIso,
  };

  paymentRecord.paymentMethod = resolvedMethod;
  if (params.verifiedGatewayMethod) paymentRecord.verifiedGatewayMethod = params.verifiedGatewayMethod;
  if (params.paymentChannelDetails) paymentRecord.paymentChannelDetails = params.paymentChannelDetails;
  paymentRecord.status = 'SUCCESS';
  paymentRecord.razorpayOrderId = razorpayOrderId;
  paymentRecord.razorpayPaymentId = razorpayPaymentId;
  paymentRecord.razorpaySignatureVerified = true;
  paymentRecord.paidAt = paymentRecord.paidAt || nowIso;
  paymentRecord.verifiedAt = nowIso;
  paymentRecord.updatedAt = nowIso;
  paymentRecord.failureReason = undefined;
  await savePaymentRecord(paymentRecord);

  // Update customer KPI once on payment success
  if (!order.customerKpiCounted) {
    order.customerKpiCounted = true;
    const custRec = order.customerId ? companyAdminDataService.customers.get(order.customerId) : undefined;
    if (custRec) {
      custRec.totalOrders = (custRec.totalOrders || 0) + 1;
      custRec.totalSpent = (custRec.totalSpent || 0) + Number(order.payableAmount || order.grandTotal || 0);
      (custRec as any).lastOrderAt = nowIso;
    }
    await platformPersistenceService.upsert(PlatformOrderModel, order);
  }

  const tenantId = order.tenantId || DEFAULT_TENANT_ID;
  for (const vo of vendorOrders) {
    if (vo.orderNumber === order.orderNumber) {
      (vo as any).paymentStatus = 'PAID';
      (vo as any).paymentMethod = resolvedMethod;
      if (vo.status === 'CANCELLED') vo.status = 'NEW';
      await platformPersistenceService.upsert(PlatformOrderModel, vo);
      realtimeBus.emitToVendor(vo.vendorId, 'payment.status.updated', {
        orderNumber: order.orderNumber,
        paymentStatus: 'PAID',
        paymentMethod: resolvedMethod,
        paymentId: razorpayPaymentId,
      }, tenantId);
    }
  }

  await platformNotificationService.dispatch({
    tenantId,
    recipientRole: 'ADMIN',
    recipientId: 'TENANT_ADMIN',
    type: 'ORDER',
    title: `Online Payment Confirmed #${order.orderNumber}`,
    message: `Razorpay payment ${razorpayPaymentId} verified for ₹${Number(order.payableAmount || order.grandTotal || 0).toLocaleString('en-IN')}.`,
    severity: 'SUCCESS',
    actionUrl: '/orders',
    metadata: { orderId: order.id, orderNumber: order.orderNumber, razorpayPaymentId },
  });

  if (order.customerId && order.customerId !== 'cust-guest') {
    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'CUSTOMER',
      recipientId: order.customerId,
      type: 'PAYMENT',
      title: `Payment Successful #${order.orderNumber}`,
      message: `Your Razorpay payment (${razorpayPaymentId}) was verified and your order is confirmed.`,
      severity: 'SUCCESS',
      actionUrl: `/orders/${order.orderNumber}`,
      metadata: { orderId: order.id, orderNumber: order.orderNumber, razorpayPaymentId },
    });
    realtimeBus.emitToCustomer(order.customerId, 'payment.status.updated', {
      orderNumber: order.orderNumber,
      paymentStatus: 'PAID',
      paymentId: razorpayPaymentId,
    }, tenantId);
    realtimeBus.emitToCustomer(order.customerId, 'order.created', { order }, tenantId);
  }
  realtimeBus.emitToAdmin('payment.status.updated', {
    orderNumber: order.orderNumber,
    paymentStatus: 'PAID',
    paymentId: razorpayPaymentId,
  }, tenantId);

  return { alreadyFinalized: false, order, payment: paymentRecord };
}

export const DEFAULT_MIN_WALLET_TOPUP_INR = 100;
export const DEFAULT_MAX_WALLET_TOPUP_INR = 100000;

export function getWalletTopupLimits(tenantId?: string) {
  const tenant = tenantId ? companyAdminDataService.tenants.get(tenantId) : undefined;
  const cfg = (tenant?.paymentConfig || {}) as any;
  const minAmount = Math.max(1, Number(cfg.walletMinTopup ?? DEFAULT_MIN_WALLET_TOPUP_INR));
  const maxAmount = Math.max(minAmount, Number(cfg.walletMaxTopup ?? DEFAULT_MAX_WALLET_TOPUP_INR));
  return { minAmount, maxAmount, currency: 'INR' as const };
}

export function isWalletSeedDemoCustomer(customerId?: string): boolean {
  return customerId === 'cust-9876543210' || customerId === 'cust-demo-1';
}

export function getAuthoritativeWalletBalance(customerId: string): number {
  const customerRecord = companyAdminDataService.customers.get(customerId) as any;
  if (customerRecord) {
    return Number(customerRecord.walletBalance ?? 0);
  }
  return isWalletSeedDemoCustomer(customerId) ? Number(dbStore.walletBalance ?? 0) : 0;
}

export function findWalletTransaction(query: {
  transactionId?: string;
  referenceNumber?: string;
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
}): WalletTransaction | undefined {
  return dbStore.walletTransactions.find((tx: any) => {
    if (query.transactionId && tx.id === query.transactionId) return true;
    if (query.referenceNumber && tx.referenceNumber === query.referenceNumber) return true;
    if (query.razorpayOrderId && tx.razorpayOrderId === query.razorpayOrderId) return true;
    if (query.razorpayPaymentId && tx.razorpayPaymentId === query.razorpayPaymentId) return true;
    return false;
  });
}

export async function saveWalletTransaction(tx: WalletTransaction) {
  const idx = dbStore.walletTransactions.findIndex((row: any) => row.id === tx.id);
  if (idx >= 0) {
    dbStore.walletTransactions[idx] = tx;
  } else {
    dbStore.walletTransactions.unshift(tx);
  }
  await platformPersistenceService.upsert(PlatformWalletTxnModel, tx);
  return tx;
}

export function isWalletCreditCompleted(tx?: WalletTransaction | null): boolean {
  if (!tx) return false;
  return tx.status === 'SUCCESS' || tx.status === 'COMPLETED' || Boolean(tx.walletCreditRef);
}

export async function finalizeSuccessfulWalletTopup(params: {
  walletTx: WalletTransaction;
  payment?: PaymentRecord;
  razorpayOrderId: string;
  razorpayPaymentId: string;
  verifiedBy: 'CALLBACK_SIGNATURE' | 'WEBHOOK' | 'RECONCILIATION';
  verifiedGatewayMethod?: string;
  paymentChannelDetails?: string;
  gatewayAmountInPaise?: number;
  gatewayCurrency?: string;
}) {
  const { walletTx, razorpayOrderId, razorpayPaymentId } = params;
  const customerId = walletTx.customerId || '';

  // Prevent concurrent double credit in single-threaded event loop before any await
  if (activeWalletCreditLocks.has(walletTx.id)) {
    const currentBal = getAuthoritativeWalletBalance(customerId);
    return {
      alreadyCredited: true,
      transaction: walletTx,
      payment: params.payment,
      newBalance: currentBal,
    };
  }

  // Idempotency guard 1: transaction already credited
  if (isWalletCreditCompleted(walletTx) || params.payment?.status === 'SUCCESS') {
    const currentBal = getAuthoritativeWalletBalance(customerId);
    return {
      alreadyCredited: true,
      transaction: walletTx,
      payment: params.payment,
      newBalance: currentBal,
    };
  }

  // Idempotency guard 2: same razorpayPaymentId already credited on any transaction
  const dupByPayId = dbStore.walletTransactions.find(
    (t: any) =>
      t.id !== walletTx.id &&
      t.razorpayPaymentId === razorpayPaymentId &&
      isWalletCreditCompleted(t)
  );
  if (dupByPayId) {
    const currentBal = getAuthoritativeWalletBalance(customerId);
    return {
      alreadyCredited: true,
      transaction: dupByPayId,
      payment: params.payment,
      newBalance: currentBal,
    };
  }

  // Validate order match & currency/amount integrity
  if (walletTx.razorpayOrderId && walletTx.razorpayOrderId !== razorpayOrderId) {
    throw new BadRequestException('Razorpay order ID does not match stored wallet top-up transaction.');
  }
  if (params.gatewayCurrency && params.gatewayCurrency.toUpperCase() !== 'INR') {
    throw new BadRequestException(`Unexpected wallet top-up currency: ${params.gatewayCurrency}`);
  }
  const expectedPaise = Math.round(Number(walletTx.amount) * 100);
  if (
    typeof params.gatewayAmountInPaise === 'number' &&
    params.gatewayAmountInPaise !== expectedPaise
  ) {
    throw new BadRequestException('Razorpay payment amount does not match wallet top-up transaction amount.');
  }

  activeWalletCreditLocks.add(walletTx.id);
  try {
    const nowIso = new Date().toISOString();
    const tenantId = walletTx.tenantId || DEFAULT_TENANT_ID;
    const creditAmount = Number(Number(walletTx.amount).toFixed(2));
    const resolvedMethod = params.verifiedGatewayMethod
      ? normalizeRazorpayPaymentMethod(params.verifiedGatewayMethod)
      : 'RAZORPAY';
    const walletCreditRef = `WCR-${Date.now()}-${crypto.randomBytes(3).toString('hex').toUpperCase()}`;

    const customerRecord = customerId
      ? (companyAdminDataService.customers.get(customerId) as any)
      : undefined;
    const previousBalance = getAuthoritativeWalletBalance(customerId);
    const nextBalance = Number((previousBalance + creditAmount).toFixed(2));

    // Mutate wallet balance synchronously before awaiting persistence
    if (customerRecord) {
      customerRecord.walletBalance = nextBalance;
      customerRecord.updatedAt = nowIso;
    }
    if (!customerRecord || isWalletSeedDemoCustomer(customerId)) {
      dbStore.walletBalance = nextBalance;
    }

    walletTx.status = 'SUCCESS';
    walletTx.razorpayOrderId = razorpayOrderId;
    walletTx.razorpayPaymentId = razorpayPaymentId;
    walletTx.paymentMethod = resolvedMethod;
    walletTx.paymentChannelDetails = params.paymentChannelDetails || resolvedMethod;
    walletTx.walletCreditRef = walletCreditRef;
    walletTx.verifiedBy = params.verifiedBy;
    walletTx.verifiedAt = nowIso;
    walletTx.updatedAt = nowIso;
    walletTx.failureReason = undefined;
    walletTx.balanceAfter = nextBalance;
    walletTx.description = `Wallet Top-Up via ${params.paymentChannelDetails || resolvedMethod} (Ref: ${razorpayPaymentId})`;

    const paymentRecord: PaymentRecord =
      params.payment ||
      findPaymentRecord({
        walletTransactionId: walletTx.id,
        razorpayOrderId,
      }) || {
        id: 'pay_wt_' + Date.now(),
        tenantId,
        customerId: customerId || 'cust-guest',
        purpose: 'WALLET_TOPUP',
        orderId: walletTx.id,
        orderNumber: walletTx.referenceNumber,
        walletTransactionId: walletTx.id,
        paymentMethod: resolvedMethod,
        status: 'SUCCESS',
        amount: creditAmount,
        amountInPaise: expectedPaise,
        currency: 'INR',
        razorpayOrderId,
        razorpayPaymentId,
        processedWebhookEventIds: [],
        createdAt: walletTx.createdAt || nowIso,
        updatedAt: nowIso,
      };

    paymentRecord.purpose = 'WALLET_TOPUP';
    paymentRecord.walletTransactionId = walletTx.id;
    paymentRecord.walletCreditRef = walletCreditRef;
    paymentRecord.paymentMethod = resolvedMethod;
    if (params.verifiedGatewayMethod) paymentRecord.verifiedGatewayMethod = params.verifiedGatewayMethod;
    if (params.paymentChannelDetails) paymentRecord.paymentChannelDetails = params.paymentChannelDetails;
    paymentRecord.status = 'SUCCESS';
    paymentRecord.razorpayOrderId = razorpayOrderId;
    paymentRecord.razorpayPaymentId = razorpayPaymentId;
    paymentRecord.razorpaySignatureVerified = true;
    paymentRecord.paidAt = paymentRecord.paidAt || nowIso;
    paymentRecord.verifiedAt = nowIso;
    paymentRecord.updatedAt = nowIso;
    paymentRecord.failureReason = undefined;

    if (customerRecord) {
      await companyAdminPersistenceService.upsert(CompanyCustomerModel, customerRecord);
    }
    await saveWalletTransaction(walletTx);
    await savePaymentRecord(paymentRecord);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: customerId || 'SYSTEM',
      actorName: customerRecord?.name || customerId || 'Customer',
      actorRole: 'CUSTOMER',
      ipAddress: 'razorpay-gateway',
      module: 'WALLET',
      action: 'WALLET_TOPUP_CREDITED',
      entityType: 'WALLET_TRANSACTION',
      entityId: walletTx.id,
      referenceId: walletCreditRef,
      details: `Wallet credited by ₹${creditAmount.toLocaleString('en-IN')} (${previousBalance} -> ${nextBalance}) after Razorpay verification (${params.verifiedBy}). Payment ID: ${razorpayPaymentId}`,
      status: 'SUCCESS',
      severity: 'SUCCESS',
      previousValues: { walletBalance: previousBalance, status: 'PENDING' },
      updatedValues: {
        walletBalance: nextBalance,
        status: 'SUCCESS',
        walletCreditRef,
        razorpayOrderId,
        razorpayPaymentId,
      },
      dedupKey: `wallet-credit-${walletTx.id}`,
    });

    if (customerId && customerId !== 'cust-guest') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: customerId,
        type: 'PAYMENT',
        title: `Wallet Top-Up Successful (+₹${creditAmount.toLocaleString('en-IN')})`,
        message: `₹${creditAmount.toLocaleString('en-IN')} has been verified and credited to your Buildora Cash Wallet (Ref: ${walletCreditRef}).`,
        severity: 'SUCCESS',
        actionUrl: '/account/wallet',
        metadata: {
          transactionId: walletTx.id,
          walletCreditRef,
          razorpayPaymentId,
          newBalance: nextBalance,
        },
      });
      realtimeBus.emitToCustomer(
        customerId,
        'wallet.balance.updated',
        {
          transactionId: walletTx.id,
          newBalance: nextBalance,
          walletCreditRef,
          razorpayPaymentId,
        },
        tenantId
      );
    }

    return {
      alreadyCredited: false,
      transaction: walletTx,
      payment: paymentRecord,
      newBalance: nextBalance,
    };
  } finally {
    activeWalletCreditLocks.delete(walletTx.id);
  }
}

export async function failOrCancelWalletTopup(params: {
  walletTx: WalletTransaction;
  payment?: PaymentRecord;
  cancelled: boolean;
  reason?: string;
  razorpayPaymentId?: string;
}) {
  const { walletTx } = params;
  if (isWalletCreditCompleted(walletTx) || params.payment?.status === 'SUCCESS') {
    return {
      alreadyCredited: true,
      transaction: walletTx,
      payment: params.payment,
      currentBalance: getAuthoritativeWalletBalance(walletTx.customerId || ''),
    };
  }

  const nowIso = new Date().toISOString();
  const nextStatus = params.cancelled ? 'CANCELLED' : 'FAILED';
  const cleanReason =
    params.reason ||
    (params.cancelled
      ? 'Customer closed or cancelled Razorpay Checkout.'
      : 'Wallet top-up payment failed at Razorpay gateway.');
  const currentBalance = getAuthoritativeWalletBalance(walletTx.customerId || '');

  walletTx.status = nextStatus;
  walletTx.failureReason = cleanReason;
  walletTx.razorpayPaymentId = params.razorpayPaymentId || walletTx.razorpayPaymentId;
  walletTx.balanceAfter = currentBalance;
  walletTx.updatedAt = nowIso;
  walletTx.description = params.cancelled
    ? 'Wallet Top-Up Cancelled (No amount deducted/credited)'
    : `Wallet Top-Up Failed (${cleanReason})`;

  if (params.payment) {
    params.payment.status = nextStatus;
    params.payment.failureReason = cleanReason;
    if (params.razorpayPaymentId) params.payment.razorpayPaymentId = params.razorpayPaymentId;
    params.payment.updatedAt = nowIso;
    await savePaymentRecord(params.payment);
  }

  await saveWalletTransaction(walletTx);

  const tenantId = walletTx.tenantId || DEFAULT_TENANT_ID;
  companyAdminDataService.recordAuditLog({
    tenantId,
    actorId: walletTx.customerId || 'SYSTEM',
    actorName: walletTx.customerId || 'Customer',
    actorRole: 'CUSTOMER',
    ipAddress: 'razorpay-gateway',
    module: 'WALLET',
    action: params.cancelled ? 'WALLET_TOPUP_CANCELLED' : 'WALLET_TOPUP_FAILED',
    entityType: 'WALLET_TRANSACTION',
    entityId: walletTx.id,
    referenceId: walletTx.razorpayOrderId || walletTx.referenceNumber,
    details: `${nextStatus} for wallet top-up ₹${walletTx.amount}: ${cleanReason}`,
    status: params.cancelled ? 'WARNING' : 'FAILED',
    severity: 'WARNING',
    dedupKey: `wallet-fail-${walletTx.id}-${nextStatus}`,
  });

  return {
    alreadyCredited: false,
    transaction: walletTx,
    payment: params.payment,
    currentBalance,
  };
}
