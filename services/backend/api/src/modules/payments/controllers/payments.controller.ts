import {
  Controller,
  Get,
  Post,
  Param,
  Body,
  Headers,
  Req,
  BadRequestException,
  ForbiddenException,
  NotFoundException,
  OnModuleInit,
  Logger,
} from '@nestjs/common';
import * as crypto from 'crypto';
import { dbStore } from '../../../database/store';
import {
  PlatformOrderModel,
  PlatformPaymentModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { requireCustomer, verifyCustomerToken } from '../../../common/customer-auth.util';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { DEFAULT_TENANT_ID, vendorOrders } from '../../vendors/controllers/vendor.controller';
import { orderSyncService } from '../../orders/services/order-sync.service';
import { membershipService } from '../../subscriptions/membership.service';
import {
  PaymentRecord,
  createAuthoritativeOrder,
  failOrCancelWalletTopup,
  finalizeSuccessfulOnlinePayment,
  finalizeSuccessfulWalletTopup,
  findOrderPaymentAttempts,
  findPaymentRecord,
  findWalletTransaction,
  idempotencyOrderCache,
  reverseWalletDebitForOrder,
  sanitizePaymentForCustomer,
  savePaymentRecord,
} from '../payment-ledger.service';
import {
  createUpstreamRazorpayOrder,
  createUpstreamRazorpayRefund,
  fetchRazorpayEnabledMethods,
  fetchUpstreamRazorpayOrderPayments,
  fetchUpstreamRazorpayPayment,
  formatChannelDetails,
  getRazorpayCredentials,
  processedWebhookEvents,
  timingSafeHexEqual,
} from '../razorpay.util';

@Controller('api/v1/payments')
export class PaymentsController implements OnModuleInit {
  private readonly logger = new Logger(PaymentsController.name);

  async onModuleInit() {
    try {
      const persisted = await platformPersistenceService.loadAll<PaymentRecord>(PlatformPaymentModel);
      if (persisted.length > 0) {
        const seen = new Set(dbStore.payments.map((p: any) => p.id));
        for (const row of persisted) {
          if (!seen.has(row.id)) {
            dbStore.payments.push(row);
          }
          for (const evId of row.processedWebhookEventIds || []) {
            processedWebhookEvents.add(evId);
          }
        }
      }
    } catch (err: any) {
      this.logger.warn(`Failed to load persisted payments: ${err.message}`);
    }
  }

  @Get('razorpay/config')
  async getRazorpayConfig() {
    const { keyId, configured, mode } = getRazorpayCredentials();
    const enabledMethods = configured ? await fetchRazorpayEnabledMethods(keyId) : null;
    const maskedKeyId = configured ? `${keyId.slice(0, 10)}••••${keyId.slice(-4)}` : null;

    const upiUnavailableReason =
      enabledMethods && enabledMethods.upi === false
        ? 'UPI is currently disabled (upi: false) on this Razorpay merchant key. Complete basic KYC/business profile or enable UPI under Razorpay Dashboard -> Account & Settings -> Payment Methods.'
        : null;

    return {
      success: true,
      data: {
        configured,
        mode,
        keyId: configured ? keyId : null,
        maskedKeyId,
        enabledMethods: enabledMethods || {
          upi: false,
          upiIntent: false,
          card: configured,
          netbanking: configured,
          wallet: configured,
          paylater: configured,
        },
        upiUnavailableReason,
        message: configured
          ? `Razorpay ${mode === 'TEST' ? 'Test Mode' : 'Live Mode'} configured.`
          : 'Razorpay credentials missing or invalid. Configure RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET in services/backend/api/.env.',
      },
    };
  }

  @Post('razorpay/order')
  async createRazorpayOrder(
    @Body()
    body: {
      buildoraOrderId?: string;
      items?: Array<{ productId: string; variantId?: string; quantity: number }>;
      couponCode?: string | null;
      deliverySpeed?: 'ASAP_60' | 'EXPRESS_90' | 'SCHEDULED' | 'NEXT_DAY' | 'STANDARD';
      deliveryAddress?: any;
      isBusinessOrder?: boolean;
      gstin?: string;
      companyName?: string;
      unloadingOptions?: any;
      walletBalanceToUse?: number;
      customerEmail?: string;
      paymentMethod?: string;
      receipt?: string;
      idempotencyKey?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException({
        code: 'RAZORPAY_CONFIG_INVALID',
        message:
          'Razorpay payment gateway is not configured on the server. Configure RAZORPAY_KEY_ID (rzp_test_...) and RAZORPAY_KEY_SECRET in services/backend/api/.env and restart the backend.',
      });
    }

    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    const idemKey = idempotencyHeader || body.idempotencyKey;

    // Flow A: Retry payment for an existing pending Buildora Order (never create duplicate order)
    if (body.buildoraOrderId) {
      const needle = String(body.buildoraOrderId).trim().toLowerCase();
      const order = dbStore.orders.find(
        (o) => o.id.toLowerCase() === needle || o.orderNumber.toLowerCase() === needle
      ) as any;
      if (!order) {
        throw new NotFoundException(`Order ${body.buildoraOrderId} not found.`);
      }
      const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
      if (order.customerId ? order.customerId !== cust.sub : !isSeedDemo) {
        throw new ForbiddenException('You do not have permission to pay for another customer order.');
      }
      if ((order.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
        throw new ForbiddenException('Tenant mismatch for payment order.');
      }

      const existingPay = findPaymentRecord({ orderId: order.id, orderNumber: order.orderNumber });
      if (order.paymentStatus === 'PAID' || existingPay?.status === 'SUCCESS') {
        throw new BadRequestException('This order has already been paid.');
      }
      if (order.status === 'DELIVERED' || order.canRetryPayment === false) {
        throw new BadRequestException('This order is no longer eligible for online payment retry.');
      }
      const attempts = findOrderPaymentAttempts(order.id);
      const nextAttemptNumber = attempts.length + 1;

      if (order.stockReleased && !order.stockReservedOnly) {
        await orderSyncService.reserveOrDeductItems(order.items, true, order.orderNumber);
        order.stockReleased = false;
        order.stockReservedOnly = true;
      }

      const amount = Number(order.payableAmount ?? order.grandTotal ?? 0);
      if (amount <= 0) {
        throw new BadRequestException('Order payable amount must be greater than zero.');
      }
      const amountInPaise = Math.round(amount * 100);
      const receipt = (body.receipt || `rcpt_${order.orderNumber}_${Date.now().toString().slice(-4)}`).slice(0, 40);

      const rzpOrder = await createUpstreamRazorpayOrder({
        keyId: creds.keyId,
        keySecret: creds.keySecret,
        amountInPaise,
        currency: 'INR',
        receipt,
        notes: {
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          tenantId,
          customerId: order.customerId || cust?.sub || 'cust-guest',
          attemptNumber: String(nextAttemptNumber),
        },
      });

      const nowIso = new Date().toISOString();
      order.razorpayOrderId = rzpOrder.id;
      order.paymentStatus = 'PENDING';
      order.updatedAt = nowIso;
      if (order.status === 'CANCELLED') order.status = 'ORDER_PLACED';
      await platformPersistenceService.upsert(PlatformOrderModel, order);

      const retryPayment: PaymentRecord = {
        id: 'pay_' + Date.now() + '_' + Math.floor(100 + Math.random() * 900),
        tenantId,
        customerId: order.customerId || cust?.sub || 'cust-guest',
        purpose: 'ORDER',
        orderId: order.id,
        orderNumber: order.orderNumber,
        attemptNumber: nextAttemptNumber,
        paymentMethod: 'RAZORPAY',
        status: 'CREATED',
        amount,
        amountInPaise: rzpOrder.amount,
        currency: rzpOrder.currency,
        receipt: rzpOrder.receipt || receipt,
        razorpayOrderId: rzpOrder.id,
        processedWebhookEventIds: existingPay?.processedWebhookEventIds || [],
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      await savePaymentRecord(retryPayment);

      return {
        success: true,
        data: {
          id: rzpOrder.id,
          amount: rzpOrder.amount,
          currency: rzpOrder.currency,
          receipt: rzpOrder.receipt || receipt,
          status: rzpOrder.status,
          keyId: creds.keyId,
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          order,
        },
      };
    }

    // Flow B: Create authoritative pending order from cart items + Razorpay order
    if (!Array.isArray(body.items) || body.items.length === 0) {
      throw new BadRequestException('Cart items or an existing buildoraOrderId are required.');
    }

    if (idemKey && idempotencyOrderCache.has(idemKey)) {
      const cachedOrder = idempotencyOrderCache.get(idemKey);
      const cachedPay = findPaymentRecord({ orderId: cachedOrder.id });
      if (cachedOrder.paymentStatus !== 'PAID' && cachedPay?.razorpayOrderId && cachedPay.status === 'CREATED') {
        return {
          success: true,
          duplicatePrevented: true,
          data: {
            id: cachedPay.razorpayOrderId,
            amount: cachedPay.amountInPaise,
            currency: cachedPay.currency,
            receipt: cachedPay.receipt,
            status: 'created',
            keyId: creds.keyId,
            buildoraOrderId: cachedOrder.id,
            orderNumber: cachedOrder.orderNumber,
            order: cachedOrder,
          },
        };
      }
    }

    const customerId = cust.sub;
    const customerPhone = cust.phone || body.deliveryAddress?.mobile || '';
    const created = await createAuthoritativeOrder({
      body,
      customerId,
      customerPhone,
      customerName: cust.name || body.deliveryAddress?.recipientName || 'Buildora Customer',
      customerEmail: cust.email || body.customerEmail,
      tenantId,
      idempotencyKey: idemKey,
      paymentMethod: body.paymentMethod || 'RAZORPAY',
      reserveOnly: true,
    });

    const { order, payment } = created;
    const amountInPaise = Math.round(Number(order.payableAmount ?? order.grandTotal) * 100);
    if (amountInPaise <= 0 && order.paymentStatus === 'PAID') {
      return {
        success: true,
        duplicatePrevented: created.duplicatePrevented || undefined,
        data: {
          id: null,
          amount: 0,
          currency: 'INR',
          receipt: payment?.receipt || `rcpt_${order.orderNumber}`,
          status: 'paid_via_wallet',
          keyId: creds.keyId,
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          order,
        },
      };
    }
    const receipt = (body.receipt || `rcpt_${order.orderNumber}`).slice(0, 40);

    try {
      const rzpOrder = await createUpstreamRazorpayOrder({
        keyId: creds.keyId,
        keySecret: creds.keySecret,
        amountInPaise,
        currency: 'INR',
        receipt,
        notes: {
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          tenantId,
          customerId,
        },
      });

      const nowIso = new Date().toISOString();
      order.razorpayOrderId = rzpOrder.id;
      order.updatedAt = nowIso;
      await platformPersistenceService.upsert(PlatformOrderModel, order);

      if (payment) {
        payment.razorpayOrderId = rzpOrder.id;
        payment.receipt = rzpOrder.receipt || receipt;
        payment.status = 'CREATED';
        payment.updatedAt = nowIso;
        await savePaymentRecord(payment);
      }

      return {
        success: true,
        data: {
          id: rzpOrder.id,
          amount: rzpOrder.amount,
          currency: rzpOrder.currency,
          receipt: rzpOrder.receipt || receipt,
          status: rzpOrder.status,
          keyId: creds.keyId,
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          order,
        },
      };
    } catch (err) {
      await orderSyncService.releaseOrderStock(order, 'Razorpay order creation aborted');
      await reverseWalletDebitForOrder({
        order,
        reason: `Wallet credit restored after aborted Razorpay checkout #${order.orderNumber}`,
      });
      const idx = dbStore.orders.findIndex((o) => o.id === order.id);
      if (idx >= 0) dbStore.orders.splice(idx, 1);
      if (payment) {
        payment.status = 'FAILED';
        payment.failureReason = (err as any)?.message || 'Razorpay order initialization failed';
        payment.updatedAt = new Date().toISOString();
        await savePaymentRecord(payment);
      }
      if (idemKey) idempotencyOrderCache.delete(idemKey);
      throw err;
    }
  }

  @Post('razorpay/verify')
  async verifyPayment(
    @Body()
    body: {
      razorpayOrderId: string;
      razorpayPaymentId: string;
      razorpaySignature: string;
      buildoraOrderId?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException('Razorpay secret is not configured on the backend.');
    }

    if (!body.razorpayOrderId || !body.razorpayPaymentId || !body.razorpaySignature) {
      throw new BadRequestException(
        'Missing required Razorpay verification parameters (razorpayOrderId, razorpayPaymentId, razorpaySignature).'
      );
    }

    const cust = requireCustomer(authHeader);
    const payment = findPaymentRecord({
      razorpayOrderId: body.razorpayOrderId,
      orderId: body.buildoraOrderId,
    });

    const linkedOrderId = body.buildoraOrderId || payment?.orderId;
    const order = linkedOrderId
      ? (dbStore.orders.find((o) => o.id === linkedOrderId || o.orderNumber === linkedOrderId) as any)
      : (dbStore.orders.find((o: any) => o.razorpayOrderId === body.razorpayOrderId) as any);

    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
    if (order && (order.customerId ? order.customerId !== cust.sub : !isSeedDemo)) {
      throw new ForbiddenException('You are not authorized to verify payment for this order.');
    }

    const expected = crypto
      .createHmac('sha256', creds.keySecret)
      .update(`${body.razorpayOrderId}|${body.razorpayPaymentId}`)
      .digest('hex');

    if (!timingSafeHexEqual(expected, body.razorpaySignature)) {
      if (payment && payment.status !== 'SUCCESS') {
        payment.status = 'FAILED';
        payment.failureReason = 'Invalid Razorpay HMAC-SHA256 payment signature';
        payment.updatedAt = new Date().toISOString();
        await savePaymentRecord(payment);
      }
      throw new BadRequestException('Payment signature verification failed.');
    }

    if (!order) {
      throw new NotFoundException('Corresponding order record could not be located for this payment.');
    }

    if (payment && payment.razorpayOrderId && payment.razorpayOrderId !== body.razorpayOrderId) {
      throw new BadRequestException('Payment order reference mismatch.');
    }

    // Fetch authoritative payment entity from Razorpay to verify order/amount/currency & capture exact method
    const rzpLookup = await fetchUpstreamRazorpayPayment({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      paymentId: body.razorpayPaymentId,
    });

    if (!rzpLookup.ok) {
      if (rzpLookup.statusCode === 400 || rzpLookup.statusCode === 404) {
        throw new BadRequestException(
          'Razorpay could not find this payment transaction. Order remains unpaid until gateway confirms payment.'
        );
      }
      // Transient upstream timeout/network failure -> return honest pending verification state instead of false success
      const nowIso = new Date().toISOString();
      if (payment && payment.status !== 'SUCCESS') {
        payment.status = 'PENDING';
        payment.razorpayPaymentId = body.razorpayPaymentId;
        payment.razorpaySignatureVerified = true;
        payment.updatedAt = nowIso;
        await savePaymentRecord(payment);
      }
      return {
        success: true,
        data: {
          verified: false,
          pendingVerification: true,
          status: 'PENDING_VERIFICATION',
          paymentId: body.razorpayPaymentId,
          orderId: body.razorpayOrderId,
          buildoraOrderId: order.id,
          orderNumber: order.orderNumber,
          order,
          payment,
          message:
            'Razorpay signature verified, awaiting final gateway capture confirmation. Tap Refresh Status shortly.',
          timestamp: nowIso,
        },
      };
    }

    const rzpPaymentEntity = rzpLookup.entity;
    if (rzpPaymentEntity) {
      if (rzpPaymentEntity.order_id && rzpPaymentEntity.order_id !== body.razorpayOrderId) {
        throw new BadRequestException('Razorpay payment order ID mismatch.');
      }
      if (rzpPaymentEntity.currency && rzpPaymentEntity.currency !== 'INR') {
        throw new BadRequestException(`Unexpected payment currency: ${rzpPaymentEntity.currency}`);
      }
      const expectedPaise = Math.round(Number(order.payableAmount ?? order.grandTotal ?? 0) * 100);
      if (typeof rzpPaymentEntity.amount === 'number' && expectedPaise > 0 && rzpPaymentEntity.amount !== expectedPaise) {
        throw new BadRequestException('Razorpay payment amount mismatch against server order total.');
      }

      const gatewayStatus = String(rzpPaymentEntity.status || '').toLowerCase();
      if (gatewayStatus === 'failed') {
        await this.recordOrderPaymentFailure({
          order,
          payment,
          cancelled: false,
          reason: rzpPaymentEntity.error_description || 'Razorpay reported payment failure.',
          razorpayPaymentId: body.razorpayPaymentId,
        });
        throw new BadRequestException(
          rzpPaymentEntity.error_description || 'Razorpay payment failed on the gateway.'
        );
      }

      if (gatewayStatus !== 'captured') {
        // Authorized / created only -> keep pending/authorized until captured or webhook confirms
        const nowIso = new Date().toISOString();
        if (payment && payment.status !== 'SUCCESS') {
          payment.status = gatewayStatus === 'authorized' ? 'AUTHORIZED' : 'PENDING';
          payment.razorpayPaymentId = body.razorpayPaymentId;
          payment.razorpaySignatureVerified = true;
          if (gatewayStatus === 'authorized') payment.authorizedAt = nowIso;
          payment.updatedAt = nowIso;
          await savePaymentRecord(payment);
        }
        return {
          success: true,
          data: {
            verified: false,
            pendingVerification: true,
            status: 'PENDING_VERIFICATION',
            paymentId: body.razorpayPaymentId,
            orderId: body.razorpayOrderId,
            buildoraOrderId: order.id,
            orderNumber: order.orderNumber,
            order,
            payment,
            message:
              gatewayStatus === 'authorized'
                ? 'Payment is authorized and awaiting capture by Razorpay. Tap Refresh Status to reconcile.'
                : 'Payment confirmation is pending from Razorpay. Tap Refresh Status shortly.',
            timestamp: nowIso,
          },
        };
      }
    }

    const finalized = await finalizeSuccessfulOnlinePayment({
      order,
      payment,
      razorpayOrderId: body.razorpayOrderId,
      razorpayPaymentId: body.razorpayPaymentId,
      verifiedBy: 'CALLBACK_SIGNATURE',
      verifiedGatewayMethod: rzpPaymentEntity?.method,
      paymentChannelDetails: formatChannelDetails(rzpPaymentEntity),
    });

    return {
      success: true,
      duplicatePrevented: finalized.alreadyFinalized || undefined,
      data: {
        verified: true,
        paymentId: body.razorpayPaymentId,
        orderId: body.razorpayOrderId,
        buildoraOrderId: order.id,
        orderNumber: order.orderNumber,
        paymentMethod: finalized.order.paymentMethod,
        paymentChannelDetails: finalized.order.paymentChannelDetails,
        order: finalized.order,
        payment: finalized.payment,
        timestamp: finalized.payment.paidAt || new Date().toISOString(),
      },
    };
  }

  @Post('razorpay/fail')
  async failPayment(
    @Body()
    body: {
      razorpayOrderId?: string;
      buildoraOrderId?: string;
      cancelled?: boolean;
      reason?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const payment = findPaymentRecord({
      razorpayOrderId: body.razorpayOrderId,
      orderId: body.buildoraOrderId,
    });
    const linkedOrderId = body.buildoraOrderId || payment?.orderId;
    const order = linkedOrderId
      ? (dbStore.orders.find((o) => o.id === linkedOrderId || o.orderNumber === linkedOrderId) as any)
      : (dbStore.orders.find((o: any) => o.razorpayOrderId === body.razorpayOrderId) as any);

    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
    if (order && (order.customerId ? order.customerId !== cust.sub : !isSeedDemo)) {
      throw new ForbiddenException('Unauthorized payment state update.');
    }

    return this.recordOrderPaymentFailure({
      order,
      payment,
      cancelled: Boolean(body.cancelled),
      reason: body.reason,
    });
  }

  private async recordOrderPaymentFailure(params: {
    order?: any;
    payment?: PaymentRecord;
    cancelled: boolean;
    reason?: string;
    razorpayPaymentId?: string;
  }) {
    const { order, payment } = params;
    if (order?.paymentStatus === 'PAID' || payment?.status === 'SUCCESS') {
      return {
        success: true,
        alreadyPaid: true,
        message: 'Order payment is already confirmed.',
        data: { order, payment },
      };
    }

    const nowIso = new Date().toISOString();
    const targetPayStatus = params.cancelled ? 'CANCELLED' : 'FAILED';
    const cleanReason =
      params.reason ||
      (params.cancelled ? 'Customer closed or cancelled Razorpay Checkout.' : 'Payment failed at gateway.');

    if (payment) {
      payment.status = targetPayStatus;
      payment.failureReason = cleanReason;
      if (params.razorpayPaymentId) payment.razorpayPaymentId = params.razorpayPaymentId;
      payment.updatedAt = nowIso;
      await savePaymentRecord(payment);
    }

    if (order) {
      order.paymentStatus = targetPayStatus;
      order.canRetryPayment = true;
      order.updatedAt = nowIso;
      order.timeline = Array.isArray(order.timeline) ? order.timeline : [];
      order.timeline.push({
        status: order.status,
        title: params.cancelled ? 'Payment Cancelled — Retry Available' : 'Payment Failed — Retry Available',
        description: cleanReason,
        timestamp: nowIso,
        completed: true,
      });

      await orderSyncService.releaseOrderStock(
        order,
        `${targetPayStatus} for order #${order.orderNumber} — reserved stock released`
      );
      if (Number(order.walletUsed || 0) > 0) {
        await reverseWalletDebitForOrder({
          order,
          reason: `Buildora Cash restored after ${targetPayStatus} for #${order.orderNumber}`,
        });
      }
      await platformPersistenceService.upsert(PlatformOrderModel, order);

      const tenantId = order.tenantId || DEFAULT_TENANT_ID;
      for (const vo of vendorOrders) {
        if (vo.orderNumber === order.orderNumber) {
          (vo as any).paymentStatus = targetPayStatus;
          await platformPersistenceService.upsert(PlatformOrderModel, vo);
          realtimeBus.emitToVendor(vo.vendorId, 'payment.status.updated', {
            orderNumber: order.orderNumber,
            paymentStatus: targetPayStatus,
          }, tenantId);
        }
      }

      if (order.customerId && order.customerId !== 'cust-guest') {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'CUSTOMER',
          recipientId: order.customerId,
          type: 'PAYMENT',
          title: `${params.cancelled ? 'Payment Cancelled' : 'Payment Failed'}: #${order.orderNumber}`,
          message: `${cleanReason} You can safely retry payment from Checkout or My Orders.`,
          severity: 'WARNING',
          actionUrl: `/orders/${order.orderNumber}`,
        });
        realtimeBus.emitToCustomer(order.customerId, 'payment.status.updated', {
          orderNumber: order.orderNumber,
          paymentStatus: targetPayStatus,
        }, tenantId);
      }
      realtimeBus.emitToAdmin('payment.status.updated', {
        orderNumber: order.orderNumber,
        paymentStatus: targetPayStatus,
      }, tenantId);
    }

    return {
      success: true,
      message: params.cancelled
        ? 'Payment cancellation recorded and reserved stock released.'
        : 'Payment failure recorded and reserved stock released.',
      data: {
        buildoraOrderId: order?.id,
        orderNumber: order?.orderNumber,
        paymentStatus: targetPayStatus,
        canRetryPayment: true,
      },
    };
  }

  @Get('razorpay/reconcile/:orderId')
  async reconcileOrderPayment(
    @Param('orderId') orderId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException('Razorpay credentials are not configured on backend.');
    }

    const cust = requireCustomer(authHeader);
    const needle = orderId.trim().toLowerCase();
    const order = dbStore.orders.find(
      (o) => o.id.toLowerCase() === needle || o.orderNumber.toLowerCase() === needle
    ) as any;
    if (!order) throw new NotFoundException(`Order ${orderId} not found.`);
    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
    if (order.customerId ? order.customerId !== cust.sub : !isSeedDemo) {
      throw new ForbiddenException('Unauthorized access to order payment reconciliation.');
    }

    const payment = findPaymentRecord({ orderId: order.id, razorpayOrderId: order.razorpayOrderId });
    const rzpOrderId = order.razorpayOrderId || payment?.razorpayOrderId;
    if (!rzpOrderId) {
      return {
        success: true,
        data: { order, payment, reconciled: false, status: order.paymentStatus },
      };
    }

    if (order.paymentStatus === 'PAID' && payment?.status === 'SUCCESS') {
      return {
        success: true,
        data: { order, payment, reconciled: true, status: 'PAID' },
      };
    }

    const ordLookup = await fetchUpstreamRazorpayOrderPayments({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      razorpayOrderId: rzpOrderId,
    });
    if (!ordLookup.ok) {
      throw new BadRequestException('Unable to query Razorpay payment reconciliation status right now.');
    }

    const captured = ordLookup.items.find((p: any) => p.status === 'captured');
    if (captured) {
      const finalized = await finalizeSuccessfulOnlinePayment({
        order,
        payment,
        razorpayOrderId: rzpOrderId,
        razorpayPaymentId: captured.id,
        verifiedBy: 'RECONCILIATION',
        verifiedGatewayMethod: captured.method,
        paymentChannelDetails: formatChannelDetails(captured),
      });
      return {
        success: true,
        data: {
          order: finalized.order,
          payment: finalized.payment,
          reconciled: true,
          status: 'PAID',
        },
      };
    }

    const failed = ordLookup.items.find((p: any) => p.status === 'failed');
    if (failed && order.paymentStatus !== 'PAID') {
      await this.recordOrderPaymentFailure({
        order,
        payment,
        cancelled: false,
        reason: failed.error_description || 'Razorpay reported payment failure',
        razorpayPaymentId: failed.id,
      });
    }

    const authorized = ordLookup.items.find((p: any) => p.status === 'authorized');
    if (authorized && order.paymentStatus !== 'PAID' && payment) {
      const nowIso = new Date().toISOString();
      payment.status = 'AUTHORIZED';
      payment.authorizedAt = payment.authorizedAt || nowIso;
      payment.razorpayPaymentId = authorized.id;
      payment.updatedAt = nowIso;
      await savePaymentRecord(payment);
    }

    return {
      success: true,
      data: {
        order,
        payment: findPaymentRecord({ orderId: order.id }),
        reconciled: false,
        status: order.paymentStatus,
      },
    };
  }

  @Get('order/:orderId')
  async getOrderPaymentHistory(
    @Param('orderId') orderId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const needle = String(orderId || '').trim().toLowerCase();
    const order = dbStore.orders.find(
      (o) => o.id.toLowerCase() === needle || o.orderNumber.toLowerCase() === needle
    ) as any;
    if (!order) {
      throw new NotFoundException(`Order ${orderId} not found.`);
    }
    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
    if (order.customerId ? order.customerId !== cust.sub : !isSeedDemo) {
      throw new ForbiddenException('You do not have permission to view payments for this order.');
    }

    const attempts = findOrderPaymentAttempts(order.id).map(sanitizePaymentForCustomer);
    return {
      success: true,
      data: {
        orderId: order.id,
        orderNumber: order.orderNumber,
        orderStatus: order.status,
        paymentMethod: order.paymentMethod,
        paymentStatus: order.paymentStatus,
        refundStatus: order.refundStatus || null,
        payableAmount: Number(order.payableAmount ?? order.grandTotal ?? 0),
        currency: 'INR',
        canRetryPayment:
          order.paymentStatus !== 'PAID' &&
          order.status !== 'DELIVERED' &&
          order.canRetryPayment !== false,
        attempts,
      },
    };
  }

  @Post('razorpay/refund/:orderId')
  async initiateRazorpayRefund(
    @Param('orderId') orderId: string,
    @Body() body: { amount?: number; reason?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const creds = getRazorpayCredentials();
    if (!creds.configured) {
      throw new BadRequestException('Razorpay credentials are not configured on backend.');
    }
    const cust = requireCustomer(authHeader);
    const needle = String(orderId || '').trim().toLowerCase();
    const order = dbStore.orders.find(
      (o) => o.id.toLowerCase() === needle || o.orderNumber.toLowerCase() === needle
    ) as any;
    if (!order) throw new NotFoundException(`Order ${orderId} not found.`);
    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';
    if (order.customerId ? order.customerId !== cust.sub : !isSeedDemo) {
      throw new ForbiddenException('Unauthorized refund request.');
    }

    const payment = findOrderPaymentAttempts(order.id).find((p) => p.status === 'SUCCESS');
    const rzpPaymentId = payment?.razorpayPaymentId || order.razorpayPaymentId;
    if (order.paymentStatus !== 'PAID' || !rzpPaymentId) {
      throw new BadRequestException('Only verified Razorpay online payments can be refunded.');
    }
    const orderStatusUpper = String(order.status || '').toUpperCase();
    const eligibleForRefund = ['CANCELLED', 'RETURN_REQUESTED', 'RETURNED', 'REFUND_PROCESSING', 'FAILED'].includes(
      orderStatusUpper
    );
    if (!eligibleForRefund) {
      throw new BadRequestException(
        'Direct refund is only permitted for cancelled or return-authorized orders.'
      );
    }
    if (payment?.status === 'REFUND_PENDING' || payment?.status === 'REFUNDED' || order.refundStatus === 'REFUND_INITIATED') {
      return {
        success: true,
        duplicatePrevented: true,
        data: {
          orderId: order.id,
          orderNumber: order.orderNumber,
          refundStatus: order.refundStatus || payment?.status,
          razorpayRefundId: payment?.razorpayRefundId,
        },
      };
    }

    const maxRefundAmount = Number(order.payableAmount ?? order.grandTotal ?? 0);
    const reqAmount = typeof body?.amount === 'number' && body.amount > 0 ? body.amount : maxRefundAmount;
    if (reqAmount > maxRefundAmount) {
      throw new BadRequestException('Refund amount cannot exceed verified paid amount.');
    }

    const upstream = await createUpstreamRazorpayRefund({
      keyId: creds.keyId,
      keySecret: creds.keySecret,
      paymentId: rzpPaymentId,
      amountInPaise: Math.round(reqAmount * 100),
      notes: {
        buildoraOrderId: order.id,
        orderNumber: order.orderNumber,
        reason: String(body?.reason || 'Customer refund request').slice(0, 100),
      },
    });
    if (!upstream.ok || !upstream.refund?.id) {
      throw new BadRequestException(upstream.error || 'Razorpay refund initiation failed.');
    }

    const nowIso = new Date().toISOString();
    order.refundStatus = 'REFUND_INITIATED';
    order.updatedAt = nowIso;
    await platformPersistenceService.upsert(PlatformOrderModel, order);

    if (payment) {
      payment.status = 'REFUND_PENDING';
      payment.razorpayRefundId = upstream.refund.id;
      payment.refundAmount = reqAmount;
      payment.updatedAt = nowIso;
      await savePaymentRecord(payment);
    }

    return {
      success: true,
      data: {
        orderId: order.id,
        orderNumber: order.orderNumber,
        refundStatus: 'REFUND_INITIATED',
        razorpayRefundId: upstream.refund.id,
        amount: reqAmount,
      },
    };
  }

  @Post('webhook')
  async handleWebhook(
    @Body() payload: any,
    @Headers('x-razorpay-signature') rzpSignature?: string,
    @Headers('x-razorpay-event-id') rzpEventId?: string,
    @Req() req?: any
  ) {
    return this.processWebhookPayload(payload, rzpSignature, rzpEventId, req);
  }

  @Post('razorpay/webhook')
  async handleRazorpayWebhook(
    @Body() payload: any,
    @Headers('x-razorpay-signature') rzpSignature?: string,
    @Headers('x-razorpay-event-id') rzpEventId?: string,
    @Req() req?: any
  ) {
    return this.processWebhookPayload(payload, rzpSignature, rzpEventId, req);
  }

  private async appendWebhookAudit(payment: PaymentRecord | undefined, eventKey: string, event: string, outcome: string) {
    if (!payment || !eventKey) return;
    payment.processedWebhookEventIds = Array.from(new Set([...(payment.processedWebhookEventIds || []), eventKey]));
    payment.webhookAuditLog = payment.webhookAuditLog || [];
    payment.webhookAuditLog.push({
      eventId: eventKey,
      event,
      outcome,
      timestamp: new Date().toISOString(),
    });
    await savePaymentRecord(payment);
  }

  private async processWebhookPayload(
    payload: any,
    rzpSignature?: string,
    rzpEventId?: string,
    req?: any
  ) {
    const creds = getRazorpayCredentials();
    const webhookSecret = creds.webhookSecret;
    if (!webhookSecret) {
      throw new BadRequestException(
        'RAZORPAY_WEBHOOK_SECRET is not configured on backend. Dedicated webhook secret is required.'
      );
    }

    if (!rzpSignature) {
      throw new ForbiddenException('Missing x-razorpay-signature webhook header.');
    }

    const rawBodyStr = req?.rawBody ? req.rawBody.toString('utf8') : JSON.stringify(payload || {});
    const expectedSig = crypto.createHmac('sha256', webhookSecret).update(rawBodyStr).digest('hex');

    if (!timingSafeHexEqual(expectedSig, rzpSignature)) {
      this.logger.warn('Rejected Razorpay webhook with invalid HMAC signature.');
      throw new ForbiddenException('Invalid Razorpay webhook signature.');
    }

    const event = String(payload?.event || '');
    const payEntity = payload?.payload?.payment?.entity;
    const ordEntity = payload?.payload?.order?.entity;
    const refEntity = payload?.payload?.refund?.entity;
    const entityId = payEntity?.id || refEntity?.id || ordEntity?.id || '';
    const eventKey = rzpEventId || `${event}:${entityId}`;

    if (eventKey && processedWebhookEvents.has(eventKey)) {
      this.logger.log(`Duplicate Razorpay webhook ignored cleanly: ${eventKey}`);
      return { received: true, duplicatePrevented: true, event, eventId: eventKey };
    }

    const rzpOrderId = payEntity?.order_id || ordEntity?.id;
    const walletTransactionId =
      payEntity?.notes?.walletTransactionId || ordEntity?.notes?.walletTransactionId;
    const buildoraOrderId =
      payEntity?.notes?.buildoraOrderId || ordEntity?.notes?.buildoraOrderId || refEntity?.notes?.buildoraOrderId;
    const payment = findPaymentRecord({
      razorpayOrderId: rzpOrderId,
      razorpayPaymentId: payEntity?.id || refEntity?.payment_id,
      orderId: buildoraOrderId,
      walletTransactionId,
    });
    const walletTx = findWalletTransaction({
      transactionId: walletTransactionId || payment?.walletTransactionId,
      razorpayOrderId: rzpOrderId,
    });
    const isWalletTopup =
      Boolean(walletTx) ||
      payment?.purpose === 'WALLET_TOPUP' ||
      payEntity?.notes?.purpose === 'WALLET_TOPUP' ||
      ordEntity?.notes?.purpose === 'WALLET_TOPUP';

    if (isWalletTopup && walletTx) {
      if (event === 'payment.captured' || event === 'order.paid') {
        if (payEntity?.id) {
          const finalized = await finalizeSuccessfulWalletTopup({
            walletTx,
            payment,
            razorpayOrderId: rzpOrderId || walletTx.razorpayOrderId || '',
            razorpayPaymentId: payEntity.id,
            verifiedBy: 'WEBHOOK',
            verifiedGatewayMethod: payEntity.method,
            paymentChannelDetails: formatChannelDetails(payEntity),
            gatewayAmountInPaise: typeof payEntity.amount === 'number' ? payEntity.amount : undefined,
            gatewayCurrency: payEntity.currency,
          });
          if (eventKey) {
            processedWebhookEvents.add(eventKey);
            await this.appendWebhookAudit(finalized.payment, eventKey, event, 'WALLET_TOPUP_CAPTURED');
          }
          return {
            received: true,
            purpose: 'WALLET_TOPUP',
            alreadyCredited: finalized.alreadyCredited,
            event,
            eventId: eventKey,
          };
        }
      } else if (event === 'payment.failed') {
        await failOrCancelWalletTopup({
          walletTx,
          payment,
          cancelled: false,
          reason: payEntity?.error_description || 'Webhook reported payment.failed',
          razorpayPaymentId: payEntity?.id,
        });
        if (eventKey) processedWebhookEvents.add(eventKey);
        await this.appendWebhookAudit(payment, eventKey, event, 'WALLET_TOPUP_FAILED');
      } else {
        if (eventKey) processedWebhookEvents.add(eventKey);
        await this.appendWebhookAudit(payment, eventKey, event, 'WALLET_UNHANDLED');
      }
      return {
        received: true,
        purpose: 'WALLET_TOPUP',
        event,
        eventId: eventKey,
      };
    }

    const memTxId =
      payEntity?.notes?.membershipTransactionId || ordEntity?.notes?.membershipTransactionId;
    const memTx = membershipService.findTransaction({
      transactionId: memTxId,
      razorpayOrderId: rzpOrderId,
    });
    const isMembershipPurchase =
      Boolean(memTx) ||
      (payment?.purpose as any) === 'MEMBERSHIP_PURCHASE' ||
      payEntity?.notes?.purpose === 'MEMBERSHIP_PURCHASE' ||
      ordEntity?.notes?.purpose === 'MEMBERSHIP_PURCHASE';

    if (isMembershipPurchase && memTx) {
      if (event === 'payment.captured' || event === 'order.paid') {
        if (payEntity?.id) {
          const activated = await membershipService.finalizeMembershipActivation({
            tx: memTx,
            razorpayOrderId: rzpOrderId || memTx.razorpayOrderId || '',
            razorpayPaymentId: payEntity.id,
            verifiedBy: 'WEBHOOK',
            paymentMethod: payEntity.method,
            paymentChannelDetails: formatChannelDetails(payEntity),
          });
          if (eventKey) {
            processedWebhookEvents.add(eventKey);
            await this.appendWebhookAudit(payment, eventKey, event, 'MEMBERSHIP_ACTIVATED');
          }
          return {
            received: true,
            purpose: 'MEMBERSHIP_PURCHASE',
            alreadyActivated: activated.alreadyActivated,
            event,
            eventId: eventKey,
          };
        }
      } else if (event === 'payment.failed') {
        await membershipService.failOrCancelTransaction({
          tx: memTx,
          cancelled: false,
          reason: payEntity?.error_description || 'Webhook reported payment.failed',
          razorpayPaymentId: payEntity?.id,
        });
        if (eventKey) processedWebhookEvents.add(eventKey);
        await this.appendWebhookAudit(payment, eventKey, event, 'MEMBERSHIP_PAYMENT_FAILED');
      }
      return {
        received: true,
        purpose: 'MEMBERSHIP_PURCHASE',
        event,
        eventId: eventKey,
      };
    }

    const order = buildoraOrderId
      ? (dbStore.orders.find((o) => o.id === buildoraOrderId || o.orderNumber === buildoraOrderId) as any)
      : rzpOrderId
        ? (dbStore.orders.find((o: any) => o.razorpayOrderId === rzpOrderId) as any)
        : payment?.orderId
          ? (dbStore.orders.find((o) => o.id === payment.orderId) as any)
          : undefined;

    if (event === 'payment.authorized') {
      // Out-of-order protection: never downgrade an already captured/refunded payment
      if (payment && !['SUCCESS', 'CAPTURED', 'REFUND_PENDING', 'REFUNDED', 'PARTIALLY_REFUNDED'].includes(payment.status)) {
        const nowIso = new Date().toISOString();
        payment.status = 'AUTHORIZED';
        payment.authorizedAt = payment.authorizedAt || nowIso;
        if (payEntity?.id) payment.razorpayPaymentId = payEntity.id;
        payment.updatedAt = nowIso;
        await this.appendWebhookAudit(payment, eventKey, event, 'PAYMENT_AUTHORIZED_PENDING_CAPTURE');
      } else if (eventKey) {
        processedWebhookEvents.add(eventKey);
      }
      this.logger.log(`Processed webhook payment.authorized (${eventKey}) without false capture.`);
    } else if (event === 'payment.captured' || event === 'order.paid') {
      if (order && payEntity?.id) {
        const expectedPaise = Math.round(Number(order.payableAmount ?? order.grandTotal ?? 0) * 100);
        if (typeof payEntity.amount === 'number' && expectedPaise > 0 && payEntity.amount !== expectedPaise) {
          this.logger.warn(`Webhook amount mismatch for order #${order.orderNumber}: got ${payEntity.amount}, expected ${expectedPaise}`);
          if (eventKey) processedWebhookEvents.add(eventKey);
          await this.appendWebhookAudit(payment, eventKey, event, 'REJECTED_AMOUNT_MISMATCH');
          return { received: true, rejected: true, reason: 'AMOUNT_MISMATCH', event, eventId: eventKey };
        }
        const finalized = await finalizeSuccessfulOnlinePayment({
          order,
          payment,
          razorpayOrderId: rzpOrderId || order.razorpayOrderId,
          razorpayPaymentId: payEntity.id,
          verifiedBy: 'WEBHOOK',
          verifiedGatewayMethod: payEntity.method,
          paymentChannelDetails: formatChannelDetails(payEntity),
        });
        if (eventKey) processedWebhookEvents.add(eventKey);
        await this.appendWebhookAudit(finalized.payment, eventKey, event, 'PAYMENT_CAPTURED');
      } else if (eventKey) {
        processedWebhookEvents.add(eventKey);
      }
      this.logger.log(`Processed webhook ${event} (${eventKey}) cleanly.`);
    } else if (event === 'payment.failed') {
      if (order && order.paymentStatus !== 'PAID' && payment?.status !== 'SUCCESS' && payment?.status !== 'REFUNDED') {
        await this.recordOrderPaymentFailure({
          order,
          payment,
          cancelled: false,
          reason: payEntity?.error_description || 'Webhook reported payment.failed',
          razorpayPaymentId: payEntity?.id,
        });
      }
      if (eventKey) processedWebhookEvents.add(eventKey);
      await this.appendWebhookAudit(payment, eventKey, event, 'PAYMENT_FAILED');
      this.logger.log(`Processed webhook payment.failed (${eventKey}) cleanly.`);
    } else if (event === 'refund.created') {
      const nowIso = new Date().toISOString();
      if (payment && payment.status !== 'REFUNDED') {
        payment.status = 'REFUND_PENDING';
        if (refEntity?.id) payment.razorpayRefundId = refEntity.id;
        if (typeof refEntity?.amount === 'number') payment.refundAmount = refEntity.amount / 100;
        payment.updatedAt = nowIso;
        await this.appendWebhookAudit(payment, eventKey, event, 'REFUND_PENDING');
      }
      if (order && order.paymentStatus !== 'REFUNDED') {
        order.refundStatus = 'REFUND_INITIATED';
        order.updatedAt = nowIso;
        await platformPersistenceService.upsert(PlatformOrderModel, order);
      }
      if (eventKey) processedWebhookEvents.add(eventKey);
      this.logger.log(`Processed webhook refund.created (${eventKey}) cleanly.`);
    } else if (event === 'refund.processed') {
      const nowIso = new Date().toISOString();
      const refundInr = typeof refEntity?.amount === 'number' ? refEntity.amount / 100 : undefined;
      const isPartial =
        typeof refundInr === 'number' &&
        payment &&
        refundInr > 0 &&
        refundInr + 0.01 < payment.amount;
      if (payment) {
        payment.status = isPartial ? 'PARTIALLY_REFUNDED' : 'REFUNDED';
        if (refEntity?.id) payment.razorpayRefundId = refEntity.id;
        if (typeof refundInr === 'number') payment.refundAmount = refundInr;
        payment.updatedAt = nowIso;
        await this.appendWebhookAudit(payment, eventKey, event, payment.status);
      }
      if (order) {
        order.paymentStatus = isPartial ? 'PARTIALLY_REFUNDED' : 'REFUNDED';
        order.refundStatus = isPartial ? 'PARTIALLY_REFUNDED' : 'REFUNDED';
        order.updatedAt = nowIso;
        await platformPersistenceService.upsert(PlatformOrderModel, order);
      }
      if (eventKey) processedWebhookEvents.add(eventKey);
      this.logger.log(`Processed webhook refund.processed (${eventKey}) cleanly.`);
    } else if (event === 'refund.failed') {
      const nowIso = new Date().toISOString();
      if (payment) {
        await this.appendWebhookAudit(payment, eventKey, event, 'REFUND_FAILED');
      }
      if (order) {
        order.refundStatus = 'REFUND_FAILED';
        order.updatedAt = nowIso;
        await platformPersistenceService.upsert(PlatformOrderModel, order);
      }
      if (eventKey) processedWebhookEvents.add(eventKey);
      this.logger.log(`Processed webhook refund.failed (${eventKey}) cleanly.`);
    } else {
      if (eventKey) processedWebhookEvents.add(eventKey);
      await this.appendWebhookAudit(payment, eventKey, event, 'EVENT_ACKNOWLEDGED');
      this.logger.log(`Acknowledged unhandled Razorpay webhook event ${event} (${eventKey}).`);
    }

    return {
      received: true,
      event,
      eventId: eventKey,
    };
  }
}
