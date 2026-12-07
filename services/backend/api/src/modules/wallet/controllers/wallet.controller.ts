import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  Logger,
  NotFoundException,
  OnModuleInit,
  Param,
  Post,
  Query,
} from '@nestjs/common';
import * as crypto from 'crypto';
import { WalletTransaction } from '@buildora/types';
import { dbStore } from '../../../database/store';
import {
  PlatformWalletTxnModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { requireCustomer } from '../../../common/customer-auth.util';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { CheckoutPricingInput, validateAndPriceCheckout } from '../../checkout/checkout-pricing.util';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';
import { orderSyncService } from '../../orders/services/order-sync.service';
import {
  REWARD_POINT_INR_VALUE,
  rewardPointsService,
} from '../../rewards/reward-points.service';
import {
  PaymentRecord,
  failOrCancelWalletTopup,
  finalizeSuccessfulWalletTopup,
  findPaymentRecord,
  findWalletTransaction,
  getAuthoritativeWalletBalance,
  getWalletTopupLimits,
  idempotencyWalletTopupCache,
  isWalletCreditCompleted,
  isWalletSeedDemoCustomer,
  savePaymentRecord,
  saveWalletTransaction,
} from '../../payments/payment-ledger.service';
import {
  createUpstreamRazorpayOrder,
  fetchRazorpayEnabledMethods,
  fetchUpstreamRazorpayOrderPayments,
  fetchUpstreamRazorpayPayment,
  formatChannelDetails,
  getRazorpayCredentials,
  timingSafeHexEqual,
} from '../../payments/razorpay.util';

@Controller('api/v1/wallet')
export class WalletController implements OnModuleInit {
  private readonly logger = new Logger(WalletController.name);

  async onModuleInit() {
    try {
      const persisted = await platformPersistenceService.loadAll<WalletTransaction>(
        PlatformWalletTxnModel
      );
      if (persisted.length > 0) {
        const seen = new Set(dbStore.walletTransactions.map((t: any) => t.id));
        for (const row of persisted) {
          if (!seen.has(row.id)) {
            dbStore.walletTransactions.push(row);
          }
        }
        dbStore.walletTransactions.sort(
          (a: any, b: any) =>
            new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
        );
      }
    } catch (err: any) {
      this.logger.warn(`Failed to load persisted wallet transactions: ${err.message}`);
    }
  }

  @Get()
  getWalletSummary(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    const balance = getAuthoritativeWalletBalance(cust.sub);
    const limits = getWalletTopupLimits(tenantId);
    const creds = getRazorpayCredentials();

    const pendingAmount = dbStore.walletTransactions
      .filter(
        (tx: any) =>
          (tx.customerId ? tx.customerId === cust.sub : isWalletSeedDemoCustomer(cust.sub)) &&
          tx.category === 'TOPUP' &&
          tx.status === 'PENDING'
      )
      .reduce((sum: number, tx: any) => sum + Number(tx.amount || 0), 0);

    const rewardSummary = rewardPointsService.getCustomerRewardSummary(cust.sub);

    return {
      success: true,
      data: {
        currentBalance: balance,
        availableBalance: balance,
        pendingBalance: pendingAmount > 0 ? pendingAmount : isWalletSeedDemoCustomer(cust.sub) ? dbStore.pendingWalletBalance : 0,
        pendingRewardPoints: rewardSummary.totalPendingPoints,
        blockedRewardPoints: rewardSummary.totalBlockedPoints,
        totalCreditedRewardPoints: rewardSummary.totalCreditedPoints,
        rewardPointValueInr: rewardSummary.pointValueInr,
        rewardWaitingPeriodDays: rewardSummary.waitingPeriodDays,
        currency: 'INR',
        minTopupAmount: limits.minAmount,
        maxTopupAmount: limits.maxAmount,
        razorpayConfigured: creds.configured,
        razorpayMode: creds.mode,
        lastUpdated: new Date().toISOString(),
      },
    };
  }

  @Get('rewards')
  getWalletRewards(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    return {
      success: true,
      data: rewardPointsService.getCustomerRewardSummary(cust.sub),
    };
  }

  @Get('transactions')
  getTransactions(
    @Headers('authorization') authHeader?: string,
    @Query('type') type?: 'CREDIT' | 'DEBIT',
    @Query('category') category?: string,
    @Query('status') status?: string,
    @Query('fromDate') fromDate?: string,
    @Query('toDate') toDate?: string,
    @Query('page') rawPage?: string,
    @Query('limit') rawLimit?: string
  ) {
    const cust = requireCustomer(authHeader);
    const isSeedDemo = isWalletSeedDemoCustomer(cust.sub);
    let result = [...dbStore.walletTransactions]
      .filter((tx: any) => (tx.customerId ? tx.customerId === cust.sub : isSeedDemo))
      .sort(
        (a: any, b: any) =>
          new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      );

    if (type) {
      result = result.filter((tx) => tx.type === type);
    }
    if (category && category !== 'ALL') {
      result = result.filter((tx) => String(tx.category || '').toUpperCase() === String(category).toUpperCase());
    }
    if (status && status !== 'ALL') {
      const upperStatus = String(status).toUpperCase();
      if (upperStatus === 'COMPLETED' || upperStatus === 'SUCCESS') {
        result = result.filter((tx) => ['COMPLETED', 'SUCCESS'].includes(String(tx.status || '').toUpperCase()));
      } else if (upperStatus === 'PENDING') {
        result = result.filter((tx) => ['PENDING', 'CREATED'].includes(String(tx.status || '').toUpperCase()));
      } else {
        result = result.filter((tx) => String(tx.status || '').toUpperCase() === upperStatus);
      }
    }
    if (fromDate) {
      const fromMs = Date.parse(fromDate);
      if (Number.isFinite(fromMs)) {
        result = result.filter((tx) => Date.parse(tx.createdAt || '') >= fromMs);
      }
    }
    if (toDate) {
      const toMs = Date.parse(toDate);
      if (Number.isFinite(toMs)) {
        result = result.filter((tx) => Date.parse(tx.createdAt || '') <= toMs);
      }
    }

    const total = result.length;
    const pageNum = rawPage ? Math.max(1, Math.floor(Number(rawPage) || 1)) : 1;
    const limitNum = rawLimit ? Math.max(1, Math.min(100, Math.floor(Number(rawLimit) || 20))) : 0;
    const paged = (limitNum > 0 ? result.slice((pageNum - 1) * limitNum, pageNum * limitNum) : result).map((tx: any) =>
      String(tx.category || '').toUpperCase() === 'REWARD'
        ? {
            ...tx,
            transactionTypeLabel: 'Product Purchase Reward',
            conversionRateInrPerPoint: REWARD_POINT_INR_VALUE,
            creditDisplayStatus: ['COMPLETED', 'SUCCESS'].includes(String(tx.status || '').toUpperCase())
              ? 'Credited'
              : tx.status,
          }
        : tx
    );
    const totalPages = limitNum > 0 ? Math.max(1, Math.ceil(total / limitNum)) : 1;
    const hasMore = limitNum > 0 ? pageNum * limitNum < total : false;

    const balance = Math.max(0, getAuthoritativeWalletBalance(cust.sub));

    return {
      success: true,
      data: paged,
      meta: {
        total,
        page: pageNum,
        limit: limitNum > 0 ? limitNum : total,
        totalPages,
        hasMore,
        currentBalance: balance,
      },
    };
  }

  @Get('transactions/:id')
  getTransactionDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const needle = String(id || '').trim();
    const tx = findWalletTransaction({
      transactionId: needle,
      referenceNumber: needle,
    });
    if (!tx) {
      throw new NotFoundException(`Wallet transaction ${id} not found.`);
    }
    const isSeedDemo = isWalletSeedDemoCustomer(cust.sub);
    if (tx.customerId ? tx.customerId !== cust.sub : !isSeedDemo) {
      throw new ForbiddenException('You do not have permission to view another customer’s wallet transaction.');
    }
    return {
      success: true,
      data:
        String(tx.category || '').toUpperCase() === 'REWARD'
          ? {
              ...tx,
              transactionTypeLabel: 'Product Purchase Reward',
              conversionRateInrPerPoint: REWARD_POINT_INR_VALUE,
              creditDisplayStatus: ['COMPLETED', 'SUCCESS'].includes(
                String(tx.status || '').toUpperCase()
              )
                ? 'Credited'
                : tx.status,
            }
          : tx,
    };
  }

  @Post('eligibility')
  checkWalletEligibility(
    @Body() body: CheckoutPricingInput,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    const availableBalance = Math.max(0, getAuthoritativeWalletBalance(cust.sub));
    const res = validateAndPriceCheckout(
      { ...body, applyWallet: true, customerId: cust.sub },
      tenantId
    );
    if (!res.success) {
      throw new BadRequestException(res.errors.join(' '));
    }

    return {
      success: true,
      data: {
        eligible: availableBalance > 0 && Number(res.walletConfig?.eligibleAmount || 0) > 0,
        availableBalance,
        eligibleAmount: Number(res.walletConfig?.eligibleAmount || 0),
        grandTotal: Number(res.summary.grandTotal || 0),
        remainingPayable: Number(res.payableAmount || 0),
        fullWalletCovered: Boolean(res.walletConfig?.fullWalletCovered),
        currency: 'INR',
        terms: [
          'Buildora Cash can be redeemed up to 100% of verified material & delivery totals.',
          'Wallet top-ups are non-transferable and verified via Razorpay before credit.',
        ],
      },
    };
  }

  @Post('topup/create-order')
  async createTopupOrder(
    @Body()
    body: {
      amount?: number;
      currency?: string;
      idempotencyKey?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    orderSyncService.assertCustomerNotSuspended(cust.sub, cust.phone || '');

    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException({
        code: 'RAZORPAY_CONFIG_INVALID',
        message:
          'Razorpay Test Mode credentials are not configured on the server. Configure RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET in services/backend/api/.env.',
      });
    }

    const currency = String(body.currency || 'INR').trim().toUpperCase();
    if (currency !== 'INR') {
      throw new BadRequestException('Only INR currency is supported for Buildora Wallet top-ups.');
    }

    const rawAmount = Number(body.amount);
    if (!Number.isFinite(rawAmount) || rawAmount <= 0) {
      throw new BadRequestException('Top-up amount must be a valid positive number.');
    }
    const amount = Math.round(rawAmount * 100) / 100;
    const limits = getWalletTopupLimits(tenantId);
    if (amount < limits.minAmount) {
      throw new BadRequestException(
        `Minimum wallet top-up amount is ₹${limits.minAmount.toLocaleString('en-IN')}.`
      );
    }
    if (amount > limits.maxAmount) {
      throw new BadRequestException(
        `Maximum wallet top-up amount per transaction is ₹${limits.maxAmount.toLocaleString('en-IN')}.`
      );
    }
    const amountInPaise = Math.round(amount * 100);

    const idemKey = idempotencyHeader || body.idempotencyKey;
    if (idemKey && idempotencyWalletTopupCache.has(`${cust.sub}:${idemKey}`)) {
      const cachedTxId = idempotencyWalletTopupCache.get(`${cust.sub}:${idemKey}`);
      const existingTx = findWalletTransaction({ transactionId: cachedTxId });
      const existingPay = existingTx
        ? findPaymentRecord({ walletTransactionId: existingTx.id })
        : undefined;
      if (
        existingTx &&
        existingTx.amount === amount &&
        existingTx.status === 'CREATED' &&
        existingTx.razorpayOrderId &&
        existingPay
      ) {
        const enabledMethods = await fetchRazorpayEnabledMethods(creds.keyId);
        return {
          success: true,
          duplicatePrevented: true,
          data: {
            transactionId: existingTx.id,
            referenceNumber: existingTx.referenceNumber,
            razorpayOrderId: existingTx.razorpayOrderId,
            amount: existingTx.amount,
            amountInPaise: existingPay.amountInPaise,
            currency: 'INR',
            keyId: creds.keyId,
            mode: creds.mode,
            enabledMethods,
          },
        };
      }
    }

    const nowIso = new Date().toISOString();
    const transactionId = `wtx_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`;
    const referenceNumber = `WTX-${Date.now().toString().slice(-6)}-${crypto.randomBytes(2).toString('hex').toUpperCase()}`;
    const receipt = `wtop_${referenceNumber}`.slice(0, 40);

    const rzpOrder = await createUpstreamRazorpayOrder({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      amountInPaise,
      currency: 'INR',
      receipt,
      notes: {
        purpose: 'WALLET_TOPUP',
        walletTransactionId: transactionId,
        referenceNumber,
        customerId: cust.sub,
        tenantId,
      },
    });

    const currentBalance = getAuthoritativeWalletBalance(cust.sub);
    const walletTx: WalletTransaction = {
      id: transactionId,
      customerId: cust.sub,
      tenantId,
      referenceNumber,
      type: 'CREDIT',
      amount,
      currency: 'INR',
      category: 'TOPUP',
      status: 'CREATED',
      description: `Wallet Top-Up Initiated (Awaiting Razorpay Payment)`,
      razorpayOrderId: rzpOrder.id,
      paymentMethod: 'RAZORPAY',
      createdAt: nowIso,
      updatedAt: nowIso,
      balanceAfter: currentBalance,
    };

    const paymentRecord: PaymentRecord = {
      id: `pay_wt_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
      tenantId,
      customerId: cust.sub,
      purpose: 'WALLET_TOPUP',
      orderId: transactionId,
      orderNumber: referenceNumber,
      walletTransactionId: transactionId,
      paymentMethod: 'RAZORPAY',
      status: 'CREATED',
      amount,
      amountInPaise: rzpOrder.amount,
      currency: 'INR',
      receipt: rzpOrder.receipt || receipt,
      razorpayOrderId: rzpOrder.id,
      processedWebhookEventIds: [],
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    await saveWalletTransaction(walletTx);
    await savePaymentRecord(paymentRecord);

    if (idemKey) {
      idempotencyWalletTopupCache.set(`${cust.sub}:${idemKey}`, transactionId);
    }

    const customerRecord = companyAdminDataService.customers.get(cust.sub) as any;
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: cust.sub,
      actorName: customerRecord?.name || cust.name || cust.sub,
      actorRole: 'CUSTOMER',
      ipAddress: 'customer-api',
      module: 'WALLET',
      action: 'WALLET_TOPUP_ORDER_CREATED',
      entityType: 'WALLET_TRANSACTION',
      entityId: transactionId,
      referenceId: rzpOrder.id,
      details: `Created Razorpay ${creds.mode} top-up order ${rzpOrder.id} for ₹${amount.toLocaleString('en-IN')} (not credited yet).`,
      status: 'SUCCESS',
      severity: 'SUCCESS',
    });

    const enabledMethods = await fetchRazorpayEnabledMethods(creds.keyId);
    const digits = String(customerRecord?.phone || cust.phone || '').replace(/\D/g, '').slice(-10);

    return {
      success: true,
      data: {
        transactionId,
        referenceNumber,
        razorpayOrderId: rzpOrder.id,
        amount,
        amountInPaise: rzpOrder.amount,
        currency: rzpOrder.currency,
        status: rzpOrder.status,
        keyId: creds.keyId,
        mode: creds.mode,
        enabledMethods,
        customer: {
          name: customerRecord?.name || cust.name || '',
          email: customerRecord?.email || cust.email || '',
          contact: digits.length === 10 ? `+91${digits}` : '',
        },
      },
    };
  }

  @Post('topup/verify')
  async verifyTopupPayment(
    @Body()
    body: {
      transactionId?: string;
      internalTransactionId?: string;
      razorpay_order_id?: string;
      razorpayOrderId?: string;
      razorpay_payment_id?: string;
      razorpayPaymentId?: string;
      razorpay_signature?: string;
      razorpaySignature?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException({
        code: 'RAZORPAY_CONFIG_INVALID',
        message: 'Razorpay credentials are not configured on the backend.',
      });
    }

    const transactionId = (body.transactionId || body.internalTransactionId || '').trim();
    const razorpayOrderId = (body.razorpay_order_id || body.razorpayOrderId || '').trim();
    const razorpayPaymentId = (body.razorpay_payment_id || body.razorpayPaymentId || '').trim();
    const razorpaySignature = (body.razorpay_signature || body.razorpaySignature || '').trim();

    if (!razorpayOrderId || !razorpayPaymentId || !razorpaySignature) {
      throw new BadRequestException(
        'Missing required Razorpay verification parameters (razorpay_order_id, razorpay_payment_id, razorpay_signature).'
      );
    }

    const walletTx = findWalletTransaction({
      transactionId: transactionId || undefined,
      razorpayOrderId,
    });
    const payment = findPaymentRecord({
      walletTransactionId: walletTx?.id || transactionId || undefined,
      razorpayOrderId,
    });

    if (!walletTx || walletTx.category !== 'TOPUP') {
      throw new NotFoundException('Corresponding wallet top-up transaction was not found.');
    }

    if (walletTx.customerId !== cust.sub) {
      companyAdminDataService.recordAuditLog({
        tenantId,
        actorId: cust.sub,
        actorName: cust.name || cust.sub,
        actorRole: 'CUSTOMER',
        ipAddress: 'customer-api',
        module: 'SECURITY',
        action: 'WALLET_TOPUP_UNAUTHORIZED_VERIFY',
        entityType: 'WALLET_TRANSACTION',
        entityId: walletTx.id,
        referenceId: razorpayOrderId,
        details: `Customer ${cust.sub} attempted to verify wallet top-up owned by ${walletTx.customerId}.`,
        status: 'FAILED',
        severity: 'FAILED',
      });
      throw new ForbiddenException('You are not authorized to verify another customer’s wallet transaction.');
    }

    if (walletTx.tenantId && walletTx.tenantId !== tenantId) {
      throw new ForbiddenException('Tenant mismatch for wallet top-up verification.');
    }

    if (transactionId && walletTx.id !== transactionId) {
      throw new BadRequestException('Transaction ID does not match stored Razorpay order.');
    }

    if (!walletTx.razorpayOrderId || walletTx.razorpayOrderId !== razorpayOrderId) {
      throw new BadRequestException('Razorpay order ID mismatch against stored wallet transaction.');
    }

    const expectedSig = crypto
      .createHmac('sha256', creds.keySecret)
      .update(`${razorpayOrderId}|${razorpayPaymentId}`)
      .digest('hex');

    if (!timingSafeHexEqual(expectedSig, razorpaySignature)) {
      if (!isWalletCreditCompleted(walletTx)) {
        await failOrCancelWalletTopup({
          walletTx,
          payment,
          cancelled: false,
          reason: 'Invalid Razorpay HMAC-SHA256 payment signature',
          razorpayPaymentId,
        });
      }
      throw new BadRequestException('Payment signature verification failed. Wallet was not credited.');
    }

    // Idempotency: if already credited previously, return existing result safely without crediting again
    if (isWalletCreditCompleted(walletTx)) {
      const currentBal = getAuthoritativeWalletBalance(cust.sub);
      return {
        success: true,
        duplicatePrevented: true,
        message: 'Wallet top-up was already verified and credited.',
        data: {
          verified: true,
          alreadyCredited: true,
          transactionId: walletTx.id,
          walletCreditRef: walletTx.walletCreditRef,
          razorpayOrderId,
          razorpayPaymentId: walletTx.razorpayPaymentId || razorpayPaymentId,
          paymentMethod: walletTx.paymentMethod,
          paymentChannelDetails: walletTx.paymentChannelDetails,
          newBalance: currentBal,
          transaction: walletTx,
        },
      };
    }

    // Server-side verification with Razorpay Payments API
    const rzpLookup = await fetchUpstreamRazorpayPayment({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      paymentId: razorpayPaymentId,
    });

    if (!rzpLookup.ok || !rzpLookup.entity) {
      companyAdminDataService.recordAuditLog({
        tenantId,
        actorId: cust.sub,
        actorName: cust.name || cust.sub,
        actorRole: 'CUSTOMER',
        ipAddress: 'customer-api',
        module: 'WALLET',
        action: 'WALLET_TOPUP_GATEWAY_VERIFY_FAILED',
        entityType: 'WALLET_TRANSACTION',
        entityId: walletTx.id,
        referenceId: razorpayPaymentId,
        details: `Upstream Razorpay payment lookup failed for ${razorpayPaymentId}: ${rzpLookup.error || 'Unknown error'}. Wallet NOT credited.`,
        status: 'FAILED',
        severity: 'FAILED',
      });
      throw new BadRequestException({
        code: 'RAZORPAY_PAYMENT_UNVERIFIED',
        message:
          'Unable to confirm captured payment status with Razorpay gateway. Wallet was not credited.',
      });
    }

    const rzpEntity = rzpLookup.entity;
    const expectedPaise = Math.round(Number(walletTx.amount) * 100);

    if (rzpEntity.order_id !== razorpayOrderId) {
      throw new BadRequestException('Razorpay payment order_id mismatch.');
    }
    if (String(rzpEntity.currency || '').toUpperCase() !== 'INR') {
      throw new BadRequestException(`Unexpected Razorpay payment currency: ${rzpEntity.currency}`);
    }
    if (typeof rzpEntity.amount !== 'number' || rzpEntity.amount !== expectedPaise) {
      throw new BadRequestException('Razorpay payment amount mismatch against stored wallet transaction.');
    }

    const gatewayStatus = String(rzpEntity.status || '').toLowerCase();
    if (gatewayStatus === 'failed') {
      await failOrCancelWalletTopup({
        walletTx,
        payment,
        cancelled: false,
        reason: rzpEntity.error_description || 'Razorpay reported payment failed.',
        razorpayPaymentId,
      });
      throw new BadRequestException({
        code: 'PAYMENT_FAILED',
        message: rzpEntity.error_description || 'Payment failed at Razorpay. Wallet was not credited.',
      });
    }

    if (gatewayStatus !== 'captured') {
      walletTx.status = 'PENDING';
      walletTx.razorpayPaymentId = razorpayPaymentId;
      walletTx.paymentChannelDetails = formatChannelDetails(rzpEntity);
      walletTx.updatedAt = new Date().toISOString();
      walletTx.description = 'Wallet Top-Up Pending Confirmation at Bank / UPI App';
      await saveWalletTransaction(walletTx);

      if (payment) {
        payment.status = 'PENDING';
        payment.razorpayPaymentId = razorpayPaymentId;
        payment.updatedAt = walletTx.updatedAt;
        await savePaymentRecord(payment);
      }

      throw new BadRequestException({
        code: 'PAYMENT_PENDING',
        message: `Payment status is currently "${gatewayStatus}". Wallet will be credited only after payment capture completes.`,
      });
    }

    const finalized = await finalizeSuccessfulWalletTopup({
      walletTx,
      payment,
      razorpayOrderId,
      razorpayPaymentId,
      verifiedBy: 'CALLBACK_SIGNATURE',
      verifiedGatewayMethod: rzpEntity.method,
      paymentChannelDetails: formatChannelDetails(rzpEntity),
      gatewayAmountInPaise: rzpEntity.amount,
      gatewayCurrency: rzpEntity.currency,
    });

    return {
      success: true,
      duplicatePrevented: finalized.alreadyCredited || undefined,
      message: `₹${walletTx.amount.toLocaleString('en-IN')} verified and added to your Buildora Wallet`,
      data: {
        verified: true,
        alreadyCredited: finalized.alreadyCredited,
        transactionId: finalized.transaction.id,
        walletCreditRef: finalized.transaction.walletCreditRef,
        razorpayOrderId,
        razorpayPaymentId,
        paymentMethod: finalized.transaction.paymentMethod,
        paymentChannelDetails: finalized.transaction.paymentChannelDetails,
        newBalance: finalized.newBalance,
        transaction: finalized.transaction,
      },
    };
  }

  @Post('topup/fail')
  async failTopupPayment(
    @Body()
    body: {
      transactionId?: string;
      razorpayOrderId?: string;
      razorpayPaymentId?: string;
      cancelled?: boolean;
      reason?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const walletTx = findWalletTransaction({
      transactionId: body.transactionId,
      razorpayOrderId: body.razorpayOrderId,
    });
    if (!walletTx || walletTx.category !== 'TOPUP') {
      throw new NotFoundException('Wallet top-up transaction not found.');
    }
    if (walletTx.customerId !== cust.sub) {
      throw new ForbiddenException('Unauthorized update on another customer’s wallet transaction.');
    }

    const payment = findPaymentRecord({
      walletTransactionId: walletTx.id,
      razorpayOrderId: walletTx.razorpayOrderId,
    });

    const result = await failOrCancelWalletTopup({
      walletTx,
      payment,
      cancelled: Boolean(body.cancelled),
      reason: body.reason,
      razorpayPaymentId: body.razorpayPaymentId,
    });

    return {
      success: true,
      alreadyCredited: result.alreadyCredited || undefined,
      message: result.alreadyCredited
        ? 'Payment was already verified and credited.'
        : body.cancelled
          ? 'Wallet top-up cancelled. No amount was credited.'
          : 'Wallet top-up payment failure recorded. No amount was credited.',
      data: {
        transaction: result.transaction,
        currentBalance: result.currentBalance,
      },
    };
  }

  @Get('topup/reconcile/:transactionId')
  async reconcileTopupPayment(
    @Param('transactionId') transactionId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException('Razorpay credentials are not configured on backend.');
    }

    const walletTx = findWalletTransaction({
      transactionId: transactionId.trim(),
      razorpayOrderId: transactionId.trim(),
    });
    if (!walletTx || walletTx.category !== 'TOPUP') {
      throw new NotFoundException(`Wallet top-up transaction ${transactionId} not found.`);
    }
    if (walletTx.customerId !== cust.sub) {
      throw new ForbiddenException('Unauthorized access to another customer’s wallet transaction.');
    }

    if (isWalletCreditCompleted(walletTx)) {
      return {
        success: true,
        data: {
          reconciled: true,
          alreadyCredited: true,
          status: walletTx.status,
          transaction: walletTx,
          newBalance: getAuthoritativeWalletBalance(cust.sub),
        },
      };
    }

    const payment = findPaymentRecord({
      walletTransactionId: walletTx.id,
      razorpayOrderId: walletTx.razorpayOrderId,
    });
    const rzpOrderId = walletTx.razorpayOrderId || payment?.razorpayOrderId;
    if (!rzpOrderId) {
      return {
        success: true,
        data: {
          reconciled: false,
          status: walletTx.status,
          transaction: walletTx,
          newBalance: getAuthoritativeWalletBalance(cust.sub),
        },
      };
    }

    const ordLookup = await fetchUpstreamRazorpayOrderPayments({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      razorpayOrderId: rzpOrderId,
    });
    if (!ordLookup.ok) {
      throw new BadRequestException('Unable to query Razorpay top-up payment status right now.');
    }

    const captured = ordLookup.items.find((p: any) => String(p.status).toLowerCase() === 'captured');
    if (captured) {
      const finalized = await finalizeSuccessfulWalletTopup({
        walletTx,
        payment,
        razorpayOrderId: rzpOrderId,
        razorpayPaymentId: captured.id,
        verifiedBy: 'RECONCILIATION',
        verifiedGatewayMethod: captured.method,
        paymentChannelDetails: formatChannelDetails(captured),
        gatewayAmountInPaise: typeof captured.amount === 'number' ? captured.amount : undefined,
        gatewayCurrency: captured.currency,
      });
      return {
        success: true,
        data: {
          reconciled: true,
          alreadyCredited: finalized.alreadyCredited,
          status: finalized.transaction.status,
          transaction: finalized.transaction,
          newBalance: finalized.newBalance,
        },
      };
    }

    const pendingItem = ordLookup.items.find((p: any) =>
      ['created', 'authorized'].includes(String(p.status).toLowerCase())
    );
    if (pendingItem) {
      walletTx.status = 'PENDING';
      walletTx.razorpayPaymentId = pendingItem.id || walletTx.razorpayPaymentId;
      walletTx.updatedAt = new Date().toISOString();
      await saveWalletTransaction(walletTx);
      return {
        success: true,
        data: {
          reconciled: false,
          status: 'PENDING',
          transaction: walletTx,
          newBalance: getAuthoritativeWalletBalance(cust.sub),
        },
      };
    }

    const failedItem = ordLookup.items.find((p: any) => String(p.status).toLowerCase() === 'failed');
    if (failedItem) {
      const failedRes = await failOrCancelWalletTopup({
        walletTx,
        payment,
        cancelled: false,
        reason: failedItem.error_description || 'Razorpay reported payment failed.',
        razorpayPaymentId: failedItem.id,
      });
      return {
        success: true,
        data: {
          reconciled: false,
          status: failedRes.transaction.status,
          transaction: failedRes.transaction,
          newBalance: failedRes.currentBalance,
        },
      };
    }

    return {
      success: true,
      data: {
        reconciled: false,
        status: walletTx.status,
        transaction: walletTx,
        newBalance: getAuthoritativeWalletBalance(cust.sub),
      },
    };
  }

  // SECURITY LOCKDOWN: Legacy unverified direct-credit endpoint is permanently disabled.
  @Post('topup')
  async blockDirectTopup(
    @Body() body: { amount?: number },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    companyAdminDataService.recordAuditLog({
      tenantId: cust.tenantId || DEFAULT_TENANT_ID,
      actorId: cust.sub,
      actorName: cust.name || cust.sub,
      actorRole: 'CUSTOMER',
      ipAddress: 'customer-api',
      module: 'SECURITY',
      action: 'DIRECT_WALLET_TOPUP_BLOCKED',
      entityType: 'WALLET',
      entityId: cust.sub,
      details: `Blocked direct /wallet/topup call for ₹${Number(body?.amount || 0)} without Razorpay order/signature verification.`,
      status: 'FAILED',
      severity: 'WARNING',
    });
    throw new ForbiddenException(
      'Direct wallet credits are disabled. Please initiate top-up via POST /api/v1/wallet/topup/create-order and complete Razorpay payment verification.'
    );
  }

  // SECURITY LOCKDOWN: Customers cannot directly call refund endpoint to inflate wallet balance.
  @Post('refund')
  async blockCustomerSelfRefund(@Headers('authorization') authHeader?: string) {
    requireCustomer(authHeader);
    throw new ForbiddenException(
      'Direct wallet refund credits are restricted. Order refunds are processed automatically through authorized return/cancellation workflows.'
    );
  }
}
