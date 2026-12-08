import {
  Controller,
  Get,
  Post,
  Param,
  Body,
  Query,
  Headers,
  NotFoundException,
  BadRequestException,
  ForbiddenException,
} from '@nestjs/common';
import { Res as NestRes } from '@nestjs/common';
import type { Response as ExpressResponse } from 'express';
import { dbStore } from '../../../database/store';
import { VendorReturnRequest } from '@buildora/types';
import { gstInvoiceService } from '../services/gst-invoice.service';
import { fulfilmentLifecycleService } from '../services/fulfilment-lifecycle.service';
import { deliveryDispatchOfferService } from '../../delivery/services/delivery-dispatch-offer.service';
import { rewardPointsService } from '../../rewards/reward-points.service';
import { deliveryLocationService } from '../../delivery-partners/services/delivery-location.service';
import {
  DEFAULT_TENANT_ID,
  DEFAULT_VENDOR_ID,
  vendorOrders,
  vendorRecords,
  vendorReturns,
  vendorWarehouses,
} from '../../vendors/controllers/vendor.controller';
import { requireCustomer } from '../../../common/customer-auth.util';
import {
  PlatformOrderModel,
  PlatformReturnModel,
  PlatformShipmentModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { orderSyncService, resolvePaymentStatusOnOrderCancel } from '../services/order-sync.service';
import {
  createAuthoritativeOrder,
  creditCustomerWalletRefund,
  findOrderPaymentAttempts,
  savePaymentRecord,
} from '../../payments/payment-ledger.service';
import {
  createUpstreamRazorpayRefund,
  getRazorpayCredentials,
} from '../../payments/razorpay.util';

const POST_PICKUP_BLOCKED_STATUSES = [
  'PICKED_UP',
  'DISPATCHED',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
  'PARTIALLY_DISPATCHED',
  'PARTIALLY_DELIVERED',
  'DELIVERED',
  'COMPLETED',
  'CANCELLED',
  'REJECTED',
  'RETURN_REQUESTED',
  'RETURNED',
];

const CANCELLATION_REASONS = [
  { code: 'CHANGED_MIND', label: 'Changed my mind / No longer needed' },
  { code: 'ORDERED_BY_MISTAKE', label: 'Ordered wrong material or quantity' },
  { code: 'DELIVERY_TIME_TOO_LONG', label: 'Delivery timeline does not match site schedule' },
  { code: 'FOUND_BETTER_PRICE', label: 'Found better pricing / local supplier' },
  { code: 'SITE_REQUIREMENTS_CHANGED', label: 'Site specifications or contractor plan changed' },
  { code: 'OTHER', label: 'Other reason' },
];

const ACTIVE_TAB_EXCLUDED = new Set([
  'DELIVERED',
  'COMPLETED',
  'CANCELLED',
  'REJECTED',
  'RETURNED',
  'REFUNDED',
  'FAILED',
]);

const DELIVERED_TAB_SET = new Set(['DELIVERED', 'COMPLETED', 'PARTIALLY_DELIVERED']);
const CANCELLED_TAB_SET = new Set(['CANCELLED', 'REJECTED', 'RETURNED', 'REFUNDED', 'FAILED']);
const LIVE_LOCATION_TTL_MS = 15 * 60 * 1000;

function maskPhoneNumber(raw?: string): string | undefined {
  const digits = String(raw || '').replace(/\D/g, '');
  if (digits.length < 4) return undefined;
  return `+91 ******${digits.slice(-4)}`;
}

function isOutForDeliveryStage(status?: string): boolean {
  return String(status || '').trim().toUpperCase() === 'OUT_FOR_DELIVERY';
}

function isTerminalDeliveryStage(status?: string): boolean {
  return [
    'DELIVERED',
    'COMPLETED',
    'CANCELLED',
    'REJECTED',
    'RETURNED',
    'REFUNDED',
  ].includes(String(status || '').trim().toUpperCase());
}

function extractValidCoordinates(obj: any): { latitude: number; longitude: number } | null {
  const lat = Number(obj?.latitude ?? obj?.lat);
  const lng = Number(obj?.longitude ?? obj?.lng);
  if (Number.isFinite(lat) && Number.isFinite(lng) && (lat !== 0 || lng !== 0)) {
    return { latitude: lat, longitude: lng };
  }
  return null;
}

@Controller('api/v1/orders')
export class OrdersController {
  private assertOrderAccess(order: any, customerId: string) {
    const isSeedDemo = customerId === 'cust-9876543210' || customerId === 'cust-demo-1';
    const owner = order?.customerId;
    if (owner) {
      if (owner !== customerId) {
        throw new ForbiddenException('You do not have permission to access another customer order.');
      }
      return;
    }
    if (!isSeedDemo) {
      throw new ForbiddenException('You do not have permission to access this order.');
    }
  }

  private findAuthorizedOrder(idOrNumber: string, customerId: string): any {
    const needle = String(idOrNumber || '').trim().toLowerCase();
    const order = dbStore.orders.find(
      (o) => o.id.toLowerCase() === needle || o.orderNumber.toLowerCase() === needle
    ) as any;
    if (!order) {
      throw new NotFoundException(`Order ${idOrNumber} not found`);
    }
    this.assertOrderAccess(order, customerId);
    return order;
  }

  private sanitizeShipment(
    shipment: any,
    orderStatus: string,
    splitStatus: string | undefined,
    includeOtpWhenEligible: boolean
  ) {
    const shipmentStatus = String(shipment?.status || '').trim().toUpperCase();
    const showOtp =
      includeOtpWhenEligible &&
      !isTerminalDeliveryStage(orderStatus) &&
      !isTerminalDeliveryStage(splitStatus) &&
      (isOutForDeliveryStage(shipmentStatus) ||
        isOutForDeliveryStage(splitStatus) ||
        isOutForDeliveryStage(orderStatus));

    const driverFirstName = shipment?.driverName
      ? String(shipment.driverName).trim().split(/\s+/)[0]
      : undefined;
    const maskedDriverPhone = maskPhoneNumber(shipment?.driverPhone);

    const lastUpdatedIso = shipment?.lastLocationUpdatedAt;
    const lastUpdatedMs = lastUpdatedIso ? new Date(lastUpdatedIso).getTime() : NaN;
    const isLiveLocationStale =
      !Number.isFinite(lastUpdatedMs) || Date.now() - lastUpdatedMs > LIVE_LOCATION_TTL_MS;

    const isCustomerVisibleStage = ['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(
      shipmentStatus
    );
    const liveCoordinates =
      isCustomerVisibleStage && !isTerminalDeliveryStage(shipmentStatus)
        ? extractValidCoordinates(shipment?.lastKnownCoordinates)
        : null;

    const pickupCoordinates = this.lookupWarehouseCoords(
      shipment?.vendorId,
      shipment?.pickupWarehouseId
    );

    const sanitized: Record<string, any> = {
      ...shipment,
      driverName: driverFirstName,
      driverFirstName,
      driverPhone: undefined,
      maskedDriverPhone,
      recipientPhone: maskPhoneNumber(shipment?.recipientPhone),
      pickupCoordinates,
      liveCoordinates: isLiveLocationStale ? null : liveCoordinates,
      isLiveLocationStale,
    };

    if (showOtp && shipment?.deliveryOtp) {
      sanitized.deliveryOtp = shipment.deliveryOtp;
      sanitized.otpAvailable = true;
    } else {
      delete sanitized.deliveryOtp;
      sanitized.otpAvailable = false;
    }
    return sanitized;
  }

  private lookupWarehouseCoords(vendorId?: string, warehouseId?: string) {
    const wh = vendorWarehouses.find(
      (w: any) =>
        (warehouseId && w.id === warehouseId) || (vendorId && w.vendorId === vendorId)
    ) as any;
    return extractValidCoordinates(wh);
  }

  private static readonly POST_READY_STAGES = new Set([
    'READY_FOR_PICKUP',
    'READY_FOR_DISPATCH',
    'ASSIGNED',
    'PICKED_UP',
    'DISPATCHED',
    'IN_TRANSIT',
    'OUT_FOR_DELIVERY',
    'PARTIALLY_DISPATCHED',
    'PARTIALLY_DELIVERED',
    'DELIVERED',
    'COMPLETED',
    'FAILED_ATTEMPT',
  ]);

  private hasGenuineShipmentAssignment(shipment: any, stage?: string): boolean {
    if (!shipment) return false;
    const shipStatus = String(shipment?.status || '').trim().toUpperCase();
    const orderStage = String(stage || '').trim().toUpperCase();
    if (['CANCELLED', 'REJECTED'].includes(shipStatus)) return false;
    const hasPartner = Boolean(
      shipment?.partnerId ||
        (shipStatus && !['CREATED', 'PENDING'].includes(shipStatus))
    );
    if (!hasPartner) return false;
    if (!orderStage) return true;
    return OrdersController.POST_READY_STAGES.has(orderStage) ||
      ['ASSIGNED', 'PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY', 'DELIVERED', 'FAILED_DELIVERY'].includes(shipStatus);
  }

  private sanitizeDeliveryPartner(order: any, shipments: any[] = [], matchingSplits: any[] = []) {
    const readyShipment = shipments.find((s) =>
      this.hasGenuineShipmentAssignment(s, s?.status || order?.status)
    );
    if (!readyShipment) {
      // Suppress legacy checkout-era pre-populated deliveryPartner records on pre-dispatch orders
      return null;
    }

    const matchingSplit = matchingSplits.find((v) => v.id === readyShipment.vendorOrderId);
    const splitPartner = matchingSplit?.deliveryPartner;
    const rawName =
      readyShipment?.driverName ||
      splitPartner?.driverName ||
      readyShipment?.partnerName ||
      splitPartner?.name;
    const firstName = rawName ? String(rawName).trim().split(/\s+/)[0] : undefined;
    const vehicleType = readyShipment?.vehicleType || splitPartner?.vehicleType;
    const vehicleNumber =
      readyShipment?.vehicleNumber || splitPartner?.vehicleNumber;
    const maskedPhone = maskPhoneNumber(
      readyShipment?.driverPhone || splitPartner?.phone
    );
    const partnerName = readyShipment?.partnerName || splitPartner?.name;

    if (!firstName && !partnerName && !vehicleNumber) {
      return null;
    }

    return {
      name: firstName || partnerName || 'Assigned Partner',
      firstName: firstName || partnerName || 'Partner',
      partnerName: partnerName || undefined,
      vehicleType: vehicleType || undefined,
      vehicleNumber: vehicleNumber || undefined,
      dispatchHub: readyShipment?.dispatchHub || undefined,
      maskedPhone,
      contactAvailable: Boolean(maskedPhone),
      status: readyShipment?.status || order?.status,
    };
  }

  private sanitizeOrderTimeline(order: any, rawShipments: any[] = []) {
    const timeline = Array.isArray(order?.timeline) ? order.timeline : [];
    const hasRealAssignment = rawShipments.some((s) =>
      this.hasGenuineShipmentAssignment(s, order?.status)
    );
    return timeline.filter((t: any) => {
      const st = String(t?.status || '').trim().toUpperCase();
      const title = String(t?.title || '').trim();
      if (st === 'CONFIRMED' && title === 'Vendor Dispatch Allocation') {
        return false;
      }
      if (!hasRealAssignment && ['ASSIGNED', 'PARTNER_ASSIGNED'].includes(st)) {
        return false;
      }
      return true;
    });
  }

  /**
   * Non-destructive read-only audit of historical orders that received premature
   * checkout-era deliveryPartner snapshots prior to Ready for Pickup.
   */
  public auditPrematureAssignments() {
    return dbStore.orders
      .map((order: any) => {
        const orderStatus = String(order?.status || '').trim().toUpperCase();
        const shipments = fulfilmentLifecycleService.getOrderShipments(order.orderNumber);
        const hasRealShipmentPartner = shipments.some((s: any) =>
          this.hasGenuineShipmentAssignment(s, orderStatus)
        );
        const hasPrematurePartnerField =
          Boolean(order?.deliveryPartner) &&
          !OrdersController.POST_READY_STAGES.has(orderStatus) &&
          !hasRealShipmentPartner;
        const hasSyntheticAllocationStep =
          Array.isArray(order?.timeline) &&
          order.timeline.some(
            (t: any) => t?.status === 'CONFIRMED' && t?.title === 'Vendor Dispatch Allocation'
          );
        if (!hasPrematurePartnerField && !hasSyntheticAllocationStep) return null;
        return {
          orderNumber: order.orderNumber,
          status: order.status,
          hasPrematurePartnerField,
          hasSyntheticAllocationStep,
          readTimeSuppressed: true,
        };
      })
      .filter(Boolean);
  }

  private buildRefundSummary(order: any) {
    const attempts = findOrderPaymentAttempts(order.id);
    const rzpRefundAttempt = attempts.find(
      (a) => a.razorpayRefundId || ['REFUND_PENDING', 'REFUNDED', 'PARTIALLY_REFUNDED'].includes(a.status)
    );
    const walletRefundTxns = dbStore.walletTransactions.filter(
      (t: any) =>
        t.orderId === order.orderNumber &&
        t.category === 'REFUND' &&
        (!t.customerId || t.customerId === order.customerId)
    );
    const walletRefundedAmount = walletRefundTxns.reduce(
      (sum: number, tx: any) => sum + Number(tx.amount || 0),
      0
    );
    const gatewayRefundAmount = Number(
      order.gatewayRefundAmount ?? rzpRefundAttempt?.refundAmount ?? 0
    );

    const status =
      order.refundStatus ||
      (order.paymentStatus === 'REFUNDED'
        ? 'REFUNDED'
        : rzpRefundAttempt?.status === 'REFUND_PENDING'
          ? 'REFUND_INITIATED'
          : undefined);

    const destination =
      order.refundDestination ||
      (walletRefundedAmount > 0 && gatewayRefundAmount > 0
        ? 'MIXED'
        : gatewayRefundAmount > 0
          ? 'RAZORPAY'
          : walletRefundedAmount > 0
            ? 'WALLET'
            : undefined);

    return {
      hasRefund: Boolean(status || walletRefundedAmount > 0 || gatewayRefundAmount > 0),
      refundStatus: status || null,
      refundReason: order.refundReason || order.cancellationReason || null,
      refundDestination: destination || null,
      walletRefundAmount: Math.round(walletRefundedAmount * 100) / 100,
      gatewayRefundAmount: Math.round(gatewayRefundAmount * 100) / 100,
      razorpayRefundId: order.razorpayRefundId || rzpRefundAttempt?.razorpayRefundId || null,
      refundUpdatedAt: order.refundUpdatedAt || rzpRefundAttempt?.updatedAt || order.updatedAt,
    };
  }

  private evaluateCancellationEligibility(order: any) {
    const siblingVOs = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
    const shipments = fulfilmentLifecycleService.getOrderShipments(order.orderNumber);
    const orderStatus = String(order.status || '').toUpperCase();

    const blockedSplit = siblingVOs.find((vo) =>
      POST_PICKUP_BLOCKED_STATUSES.includes(String(vo.status || '').toUpperCase())
    );
    const blockedShipment = shipments.find((s) =>
      ['PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY', 'DELIVERED', 'RETURNED'].includes(
        String(s.status || '').toUpperCase()
      )
    );

    const alreadyTerminal = ['CANCELLED', 'REJECTED', 'DELIVERED', 'COMPLETED', 'RETURN_REQUESTED', 'RETURNED', 'REFUNDED'].includes(
      orderStatus
    );

    const canCancel =
      !alreadyTerminal &&
      fulfilmentLifecycleService.isPreDispatchStatus(order.status) &&
      !blockedSplit &&
      !blockedShipment;

    let blockingReason: string | null = null;
    if (orderStatus === 'CANCELLED') {
      blockingReason = 'This order has already been cancelled.';
    } else if (['DELIVERED', 'COMPLETED'].includes(orderStatus)) {
      blockingReason = 'Delivered orders cannot be cancelled. Please submit a Return request instead.';
    } else if (['RETURN_REQUESTED', 'RETURNED'].includes(orderStatus)) {
      blockingReason = 'Return workflow is already active for this order.';
    } else if (!canCancel) {
      blockingReason =
        'Cancellation is permitted only before pickup/dispatch. One or more supplier shipments are already picked up or in transit.';
    }

    const walletUsed = !order.walletReversed && !order.refundedOnCancel
      ? Number(order.walletUsed || 0)
      : 0;
    const isOnlinePaid =
      order.paymentStatus === 'PAID' &&
      String(order.paymentMethod || '').toUpperCase() !== 'COD' &&
      String(order.paymentMethod || '').toUpperCase() !== 'WALLET';
    const gatewayPaid = isOnlinePaid && !order.refundedOnCancel
      ? Math.max(
          0,
          Number(
            order.payableAmount ??
              Math.max(0, Number(order.grandTotal || 0) - Number(order.walletUsed || 0))
          )
        )
      : 0;

    const totalRefund = Math.round((walletUsed + gatewayPaid) * 100) / 100;
    const refundDestination =
      walletUsed > 0 && gatewayPaid > 0
        ? 'MIXED'
        : gatewayPaid > 0
          ? 'RAZORPAY'
          : walletUsed > 0
            ? 'WALLET'
            : 'NONE';

    return {
      canCancel,
      blockingReason,
      allowedReasons: canCancel ? CANCELLATION_REASONS : [],
      refundPreview: {
        willRefund: totalRefund > 0,
        totalRefund,
        walletRefund: Math.round(walletUsed * 100) / 100,
        gatewayRefund: Math.round(gatewayPaid * 100) / 100,
        refundDestination,
      },
    };
  }

  private enrichOrderPayload(
    order: any,
    options: { includeOtp: boolean }
  ) {
    const rawShipments = fulfilmentLifecycleService.getOrderShipments(order.orderNumber);
    const matchingSplits = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
    const invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);

    const sanitizedShipments = rawShipments.map((s: any) => {
      const vo = matchingSplits.find((v) => v.id === s.vendorOrderId);
      return this.sanitizeShipment(s, order.status, vo?.status, options.includeOtp);
    });

    const primaryShipment = sanitizedShipments[0] || null;
    const vendorSplits = matchingSplits.map((vo: any) => {
      const rec = vendorRecords.get(vo.vendorId);
      const shipment =
        sanitizedShipments.find((s: any) => s.vendorOrderId === vo.id) || null;
      const pickupCoords = this.lookupWarehouseCoords(
        vo.vendorId,
        vo.pickupWarehouseId || shipment?.pickupWarehouseId
      );
      const inv =
        invoices.find((i) => i.vendorOrderId === vo.id || i.vendorId === vo.vendorId) ||
        null;

      return {
        vendorOrderId: vo.id,
        vendorId: vo.vendorId,
        vendorName:
          rec?.storeName || rec?.businessInfo?.businessName || 'Verified Supplier',
        legalName: rec?.businessInfo?.businessName,
        vendorCity:
          vo.pickupAddressSnapshot?.city || rec?.businessInfo?.address?.city || 'Bengaluru',
        pickupWarehouseId: vo.pickupWarehouseId,
        pickupWarehouseName: vo.pickupWarehouseName,
        pickupAddressSnapshot: vo.pickupAddressSnapshot,
        pickupCoordinates: pickupCoords,
        status: vo.status,
        items: vo.items || [],
        packingDetails: vo.packingDetails,
        hasShortage: vo.hasShortage,
        shortageReport: vo.shortageReport || [],
        timeline: vo.timeline || [],
        statusHistory: vo.statusHistory || [],
        acceptedAt: vo.acceptedAt,
        pickedAt: vo.pickedAt,
        packedAt: vo.packedAt,
        readyForDispatchAt: vo.readyForDispatchAt,
        dispatchedAt: vo.dispatchedAt,
        deliveredAt: vo.deliveredAt,
        updatedAt: vo.updatedAt,
        shipment,
        driver:
          this.hasGenuineShipmentAssignment(
            rawShipments.find((s: any) => s.vendorOrderId === vo.id),
            vo.status
          ) && shipment?.driverFirstName
            ? {
                name: shipment.driverFirstName,
                firstName: shipment.driverFirstName,
                maskedPhone: shipment.maskedDriverPhone,
                vehicleNumber: shipment.vehicleNumber,
                vehicleType: shipment.vehicleType,
              }
            : null,
        invoice: inv,
      };
    });

    const elig = this.evaluateCancellationEligibility(order);
    const returns = vendorReturns.filter(
      (r: any) =>
        r.orderNumber === order.orderNumber || r.orderId === order.id
    );
    const splitsWithRewards = vendorSplits.map((sp: any) => ({
      ...sp,
      rewardSummary: rewardPointsService.getOrderRewardSummary({
        order,
        split: sp,
        returns,
      }),
    }));
    const rewardSummary = rewardPointsService.getOrderRewardSummary({
      order,
      vendorSplits: splitsWithRewards,
      returns,
    });

    return {
      ...order,
      timeline: this.sanitizeOrderTimeline(order, rawShipments),
      deliveryPartner: this.sanitizeDeliveryPartner(order, rawShipments, matchingSplits),
      destinationCoordinates: extractValidCoordinates(order.deliveryAddress),
      shipments: sanitizedShipments,
      invoices,
      vendorSplits: splitsWithRewards,
      canCancel: elig.canCancel,
      refundSummary: this.buildRefundSummary(order),
      rewardSummary,
      returns,
    };
  }

  @Get()
  getOrders(
    @Headers('authorization') authHeader?: string,
    @Query('tab') tab?: string,
    @Query('status') status?: string,
    @Query('paymentStatus') paymentStatus?: string,
    @Query('search') search?: string,
    @Query('fromDate') fromDate?: string,
    @Query('toDate') toDate?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const cust = requireCustomer(authHeader);
    const isSeedDemo = cust.sub === 'cust-9876543210' || cust.sub === 'cust-demo-1';

    let list = dbStore.orders
      .filter((o: any) => (o.customerId ? o.customerId === cust.sub : isSeedDemo))
      .sort(
        (a: any, b: any) =>
          new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      );

    const upperTab = String(tab || '').trim().toUpperCase();
    if (upperTab === 'ACTIVE') {
      list = list.filter((o: any) => !ACTIVE_TAB_EXCLUDED.has(String(o.status || '').toUpperCase()));
    } else if (upperTab === 'DELIVERED') {
      list = list.filter((o: any) => DELIVERED_TAB_SET.has(String(o.status || '').toUpperCase()));
    } else if (upperTab === 'CANCELLED') {
      list = list.filter((o: any) => CANCELLED_TAB_SET.has(String(o.status || '').toUpperCase()));
    }

    if (status && status.toUpperCase() !== 'ALL') {
      const targetStatuses = status
        .split(',')
        .map((s) => s.trim().toUpperCase())
        .filter(Boolean);
      if (targetStatuses.length > 0) {
        list = list.filter((o: any) =>
          targetStatuses.includes(String(o.status || '').toUpperCase())
        );
      }
    }

    if (paymentStatus && paymentStatus.toUpperCase() !== 'ALL') {
      const targetPay = paymentStatus.trim().toUpperCase();
      list = list.filter(
        (o: any) => String(o.paymentStatus || '').toUpperCase() === targetPay
      );
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      list = list.filter(
        (o: any) =>
          String(o.orderNumber || '').toLowerCase().includes(q) ||
          String(o.id || '').toLowerCase().includes(q) ||
          (Array.isArray(o.items) &&
            o.items.some((it: any) =>
              String(it.name || '').toLowerCase().includes(q)
            ))
      );
    }

    if (fromDate) {
      const fromMs = new Date(fromDate).getTime();
      if (Number.isFinite(fromMs)) {
        list = list.filter((o: any) => new Date(o.createdAt || 0).getTime() >= fromMs);
      }
    }

    if (toDate) {
      const toMs = new Date(toDate).getTime();
      if (Number.isFinite(toMs)) {
        list = list.filter((o: any) => new Date(o.createdAt || 0).getTime() <= toMs);
      }
    }

    const total = list.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const page = Math.max(1, Number(pageParam) || 1);
    const limit = Math.min(100, Math.max(1, Number(limitParam) || (hasPagination ? 20 : 100)));
    const start = (page - 1) * limit;
    const slice = list.slice(start, start + limit);

    // Strip deliveryOtp completely from list summaries (OTP is stage-gated on tracking/detail only)
    const enriched = slice.map((o: any) =>
      this.enrichOrderPayload(o, { includeOtp: false })
    );

    return {
      success: true,
      data: enriched,
      meta: {
        total,
        page,
        limit,
        totalPages: Math.max(1, Math.ceil(total / limit)),
        hasMore: start + slice.length < total,
      },
    };
  }

  @Get(':idOrNumber')
  getOrderById(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    return {
      success: true,
      data: this.enrichOrderPayload(order, { includeOtp: true }),
    };
  }

  @Get(':idOrNumber/track')
  trackOrder(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    const enriched = this.enrichOrderPayload(order, { includeOtp: true });

    return {
      success: true,
      data: {
        orderId: order.id,
        orderNumber: order.orderNumber,
        status: order.status,
        paymentStatus: order.paymentStatus || 'PAID',
        estimatedDeliveryTime: order.estimatedDeliveryTime,
        deliveredAt: order.deliveredAt,
        timeline: enriched.timeline,
        statusHistory: order.statusHistory || [],
        deliveryPartner: enriched.deliveryPartner,
        destination: order.deliveryAddress,
        destinationCoordinates: enriched.destinationCoordinates,
        shipments: enriched.shipments,
        invoices: enriched.invoices,
        vendorSplits: enriched.vendorSplits,
        refundSummary: enriched.refundSummary,
        canCancel: enriched.canCancel,
      },
    };
  }

  @Get(':idOrNumber/details')
  getEnrichedOrderDetails(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    return {
      success: true,
      data: this.enrichOrderPayload(order, { includeOtp: true }),
    };
  }

  @Get(':idOrNumber/cancel-eligibility')
  getCancelEligibility(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    return {
      success: true,
      data: {
        orderId: order.id,
        orderNumber: order.orderNumber,
        status: order.status,
        ...this.evaluateCancellationEligibility(order),
      },
    };
  }

  @Get(':idOrNumber/refunds')
  getOrderRefunds(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    const attempts = findOrderPaymentAttempts(order.id).map((a) => ({
      paymentId: a.id,
      status: a.status,
      amount: a.amount,
      refundAmount: a.refundAmount,
      razorpayRefundId: a.razorpayRefundId,
      razorpayPaymentId: a.razorpayPaymentId,
      updatedAt: a.updatedAt,
    }));
    const returns = vendorReturns.filter(
      (r: any) => r.orderNumber === order.orderNumber || r.orderId === order.id
    );
    return {
      success: true,
      data: {
        ...this.buildRefundSummary(order),
        orderId: order.id,
        orderNumber: order.orderNumber,
        paymentMethod: order.paymentMethod,
        paymentStatus: order.paymentStatus,
        grandTotal: order.grandTotal,
        walletUsed: order.walletUsed || 0,
        attempts,
        returns,
      },
    };
  }

  @Get(':idOrNumber/returns')
  getOrderReturns(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    const returns = vendorReturns.filter(
      (r: any) => r.orderNumber === order.orderNumber || r.orderId === order.id
    );
    return {
      success: true,
      data: returns,
    };
  }

  @Get(':idOrNumber/invoices')
  getOrderInvoices(
    @Param('idOrNumber') idOrNumber: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    const invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    return {
      success: true,
      data: invoices,
    };
  }

  @Get(':idOrNumber/invoices/:invoiceId/pdf')
  async downloadInvoicePdf(
    @Param('idOrNumber') idOrNumber: string,
    @Param('invoiceId') invoiceId: string,
    @NestRes() res: ExpressResponse,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);

    let invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    if (invoices.length === 0) {
      const splits = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
      for (const vo of splits) {
        await gstInvoiceService.buildVendorGstInvoice(vo as any, order);
      }
      invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    }

    const invoice =
      invoices.find((i) => i.id === invoiceId || i.invoiceNumber === invoiceId) ||
      (invoiceId === 'primary' ? invoices[0] : undefined);
    if (!invoice) {
      throw new NotFoundException(`Invoice ${invoiceId} not found for order ${order.orderNumber}`);
    }

    const pdfBuf = await gstInvoiceService.renderGstInvoicePdfBuffer(invoice);
    res.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${invoice.invoiceNumber}.pdf"`,
      'Content-Length': pdfBuf.length,
    });
    res.end(pdfBuf);
  }

  @Get(':idOrNumber/summary/pdf')
  async downloadOrderSummaryPdf(
    @Param('idOrNumber') idOrNumber: string,
    @NestRes() res: ExpressResponse,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);

    const splits = vendorOrders
      .filter((vo) => vo.orderNumber === order.orderNumber)
      .map((vo: any) => {
        const rec = vendorRecords.get(vo.vendorId);
        return {
          vendorOrderId: vo.id,
          vendorId: vo.vendorId,
          vendorName: rec?.storeName || rec?.businessInfo?.businessName || vo.vendorId,
          status: vo.status,
        };
      });
    const invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    const pdfBuf = await gstInvoiceService.renderOrderSummaryPdfBuffer(order, splits, invoices);
    res.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="Order-Summary-${order.orderNumber}.pdf"`,
      'Content-Length': pdfBuf.length,
    });
    res.end(pdfBuf);
  }

  @Post(':idOrNumber/report-issue')
  async reportOrderIssue(
    @Param('idOrNumber') idOrNumber: string,
    @Body()
    body: {
      type: 'DAMAGED' | 'MISSING_ITEM' | 'WRONG_MATERIAL' | 'OTHER';
      description: string;
      affectedSku?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(idOrNumber, cust.sub);
    if (!body?.description || body.description.trim().length < 5) {
      throw new BadRequestException(
        'Please describe the damaged or missing material issue (min 5 chars).'
      );
    }
    const nowIso = new Date().toISOString();
    order.issueReported = {
      type: body.type || 'DAMAGED',
      description: body.description.trim(),
      affectedSku: body.affectedSku,
      reportedBy: cust.sub,
      reportedAt: nowIso,
      status: 'OPEN',
    };
    order.updatedAt = nowIso;
    await platformPersistenceService.upsert(PlatformOrderModel, order);
    await rewardPointsService.handleDeliveryDisputeEvent({
      orderNumber: order.orderNumber,
      reason: `${body.type || 'DAMAGED'}: ${body.description.trim()}`,
    });

    await platformNotificationService.dispatch({
      tenantId: order.tenantId || DEFAULT_TENANT_ID,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Delivery Issue Reported #${order.orderNumber}`,
      message: `${body.type || 'DAMAGED'}: ${body.description.trim()}`,
      severity: 'WARNING',
      actionUrl: '/orders',
      metadata: { orderNumber: order.orderNumber, type: body.type },
    });

    return {
      success: true,
      message: 'Delivery issue logged with Buildora Quality & Claims Desk.',
      data: order.issueReported,
    };
  }

  @Post()
  async createOrder(
    @Body() body: any,
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const customerId = cust.sub;
    const customerPhone = cust.phone || body.deliveryAddress?.mobile || '';
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    const idemKey = idempotencyHeader || body.idempotencyKey;

    if (!Array.isArray(body.items) || body.items.length === 0) {
      throw new BadRequestException('Order items array is required.');
    }

    const paymentMethod = body.paymentMethod || 'COD';
    const reserveOnly = Boolean(body.reserveOnly && paymentMethod !== 'COD');

    const result = await createAuthoritativeOrder({
      body: {
        items: body.items,
        couponCode: body.couponCode || null,
        deliverySpeed: body.deliverySpeed || body.deliveryOption || 'ASAP_60',
        deliveryAddress: body.deliveryAddress,
        isBusinessOrder: body.isBusinessOrder,
        gstin: body.gstin,
        companyName: body.companyName,
        unloadingOptions: body.unloadingOptions,
        walletBalanceToUse: body.walletBalanceToUse ?? body.walletUsed ?? 0,
        estimatedDeliveryTime: body.estimatedDeliveryTime,
      },
      customerId,
      customerPhone,
      customerName: cust?.name || body.deliveryAddress?.recipientName || 'Buildora Customer',
      customerEmail: cust?.email || body.customerEmail,
      tenantId,
      idempotencyKey: idemKey,
      paymentMethod,
      reserveOnly,
    });

    return {
      success: true,
      duplicatePrevented: result.duplicatePrevented || undefined,
      data: result.order,
    };
  }

  @Post(':id/cancel')
  async cancelOrder(
    @Param('id') id: string,
    @Body() body?: { reason?: string; reasonCode?: string; comments?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(id, cust.sub);
    const elig = this.evaluateCancellationEligibility(order);

    if (!elig.canCancel) {
      throw new BadRequestException(
        elig.blockingReason ||
          'Direct cancellation is allowed only before dispatch.'
      );
    }

    const cleanReason =
      String(body?.reason || '').trim() ||
      CANCELLATION_REASONS.find((r) => r.code === body?.reasonCode)?.label ||
      'Customer requested pre-dispatch cancellation';

    // Issue Credit Notes for any finalized GST invoices linked to cancelled order
    const existingInvoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    for (const inv of existingInvoices) {
      await gstInvoiceService.issueCreditNote(inv, cleanReason);
    }

    const nowIso = new Date().toISOString();
    order.status = 'CANCELLED';
    order.cancellationReason = cleanReason;
    order.cancellationComments = body?.comments ? String(body.comments).trim() : undefined;
    order.cancelledAt = nowIso;
    order.cancelledBy = 'CUSTOMER';
    order.updatedAt = nowIso;
    order.timeline = Array.isArray(order.timeline) ? order.timeline : [];
    order.timeline.push({
      status: 'CANCELLED',
      title: 'Order Cancelled',
      description: `${cleanReason}. Inventory released.`,
      timestamp: nowIso,
      completed: true,
    });

    // Release inventory across customer & vendor catalogs
    await orderSyncService.releaseOrderStock(
      order,
      `Customer cancelled order #${order.orderNumber} (${cleanReason})`
    );
    await rewardPointsService.handleOrderCancelledOrRejected({
      orderNumber: order.orderNumber,
      reason: `Customer cancelled order #${order.orderNumber}: ${cleanReason}`,
    });

    const tenantId = order.tenantId || DEFAULT_TENANT_ID;
    for (const vo of vendorOrders) {
      const anyVo = vo as any;
      if (vo.orderNumber === order.orderNumber || anyVo.parentOrderId === order.id) {
        vo.status = 'CANCELLED';
        vo.timeline = Array.isArray(vo.timeline) ? vo.timeline : [];
        vo.timeline.push({
          status: 'CANCELLED',
          title: 'Cancelled by Customer',
          description: cleanReason,
          timestamp: nowIso,
        });
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'VENDOR',
          recipientId: vo.vendorId,
          type: 'ORDER',
          title: `Order Cancelled #${order.orderNumber}`,
          message: `Customer cancelled order #${order.orderNumber} (${cleanReason}). Reserved inventory released.`,
          severity: 'WARNING',
          actionUrl: '/orders',
          metadata: { orderId: vo.id, orderNumber: order.orderNumber },
        });
        realtimeBus.emitToVendor(
          vo.vendorId,
          'order.status.updated',
          { orderId: vo.id, orderNumber: order.orderNumber, status: 'CANCELLED' },
          tenantId
        );
        await deliveryDispatchOfferService.handleOrderCancelled(vo, cleanReason);
      }
    }

    // Mark open shipments cancelled
    for (const s of dbStore.shipments) {
      if (s.orderNumber === order.orderNumber && !isTerminalDeliveryStage(s.status)) {
        const assignedPartnerId = s.partnerId;
        (s as any).status = 'CANCELLED';
        s.updatedAt = nowIso;
        await platformPersistenceService.upsert(PlatformShipmentModel, s);
        if (assignedPartnerId) {
          await deliveryLocationService.stopTrackingForAssignment(
            assignedPartnerId,
            tenantId,
            {
              vendorOrderId: s.vendorOrderId,
              orderNumber: order.orderNumber,
              reason: 'ORDER_CANCELLED',
            }
          );
        }
      }
    }

    // Authoritative Refund Workflow (Wallet portion vs Razorpay Gateway portion)
    if (!order.refundedOnCancel && (elig.refundPreview.walletRefund > 0 || elig.refundPreview.gatewayRefund > 0)) {
      order.refundedOnCancel = true;
      order.refundReason = cleanReason;
      order.refundUpdatedAt = nowIso;
      order.refundDestination = elig.refundPreview.refundDestination;

      if (elig.refundPreview.walletRefund > 0 && order.customerId) {
        await creditCustomerWalletRefund({
          customerId: order.customerId,
          tenantId,
          amount: elig.refundPreview.walletRefund,
          orderNumber: order.orderNumber,
          description: `Wallet credit refund for Cancelled Order #${order.orderNumber}`,
        });
        if (elig.refundPreview.gatewayRefund <= 0) {
          order.paymentStatus = 'REFUNDED';
          order.refundStatus = 'REFUNDED';
        }
      }

      if (elig.refundPreview.gatewayRefund > 0) {
        const attempts = findOrderPaymentAttempts(order.id);
        const paidAttempt = attempts.find((a) => a.status === 'SUCCESS') || attempts[0];
        const rzpPayId = paidAttempt?.razorpayPaymentId || order.razorpayPaymentId;
        const creds = getRazorpayCredentials();

        if (creds.configured && rzpPayId) {
          const upstream = await createUpstreamRazorpayRefund({
            keyId: creds.keyId,
            keySecret: creds.keySecret,
            paymentId: rzpPayId,
            amountInPaise: Math.round(elig.refundPreview.gatewayRefund * 100),
            notes: {
              buildoraOrderId: order.id,
              orderNumber: order.orderNumber,
              reason: cleanReason.slice(0, 100),
            },
          });

          if (upstream.ok && upstream.refund?.id) {
            order.refundStatus = 'REFUND_INITIATED';
            order.gatewayRefundAmount = elig.refundPreview.gatewayRefund;
            order.razorpayRefundId = upstream.refund.id;
            if (paidAttempt) {
              paidAttempt.status = 'REFUND_PENDING';
              paidAttempt.razorpayRefundId = upstream.refund.id;
              paidAttempt.refundAmount = elig.refundPreview.gatewayRefund;
              paidAttempt.updatedAt = nowIso;
              await savePaymentRecord(paidAttempt);
            }
          } else {
            order.refundStatus = 'REFUND_FAILED';
            order.gatewayRefundAmount = elig.refundPreview.gatewayRefund;
          }
        } else {
          order.refundStatus = 'REFUND_INITIATED';
          order.gatewayRefundAmount = elig.refundPreview.gatewayRefund;
        }
      }
    }

    // Transition unpaid paymentStatus (e.g. COD / unpaid online) to CANCELLED;
    // preserve PAID / REFUNDED / FAILED states when payment or refund is in progress.
    order.paymentStatus = resolvePaymentStatusOnOrderCancel(order);

    for (const vo of vendorOrders) {
      const anyVo = vo as any;
      if (vo.orderNumber === order.orderNumber || anyVo.parentOrderId === order.id) {
        anyVo.paymentStatus = order.paymentStatus;
        if (order.refundStatus) anyVo.refundStatus = order.refundStatus;
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
      }
    }

    await platformPersistenceService.upsert(PlatformOrderModel, order);
    await rewardPointsService.handleReturnOrRefundEvent({
      orderNumber: order.orderNumber,
      returnStatus: 'REQUESTED',
      reason: body.reason,
    });
    const enriched = this.enrichOrderPayload(order, { includeOtp: false });

    if (order.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: order.customerId,
        type: 'ORDER',
        title: `Order Cancelled #${order.orderNumber}`,
        message: elig.refundPreview.willRefund
          ? `Order #${order.orderNumber} was cancelled. Refund status: ${order.refundStatus || 'REFUND_INITIATED'}.`
          : `Order #${order.orderNumber} was cancelled before dispatch.`,
        severity: 'INFO',
        actionUrl: `/orders/${order.orderNumber}`,
        metadata: { orderNumber: order.orderNumber, status: 'CANCELLED' },
      });
      realtimeBus.emitToCustomer(
        order.customerId,
        'order.status.updated',
        { orderNumber: order.orderNumber, status: 'CANCELLED', order: enriched },
        tenantId
      );
    }
    realtimeBus.emitToAdmin(
      'order.status.updated',
      { orderNumber: order.orderNumber, status: 'CANCELLED', order: enriched },
      tenantId
    );

    return {
      success: true,
      message: 'Order cancelled successfully. Stock released and refund status updated.',
      data: enriched,
    };
  }

  @Post(':id/return')
  async requestReturn(
    @Param('id') id: string,
    @Body() body: { reason: string; items?: string[]; comments?: string },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const order = this.findAuthorizedOrder(id, cust.sub);
    const upperStatus = String(order.status || '').toUpperCase();
    if (!['DELIVERED', 'COMPLETED', 'PARTIALLY_DELIVERED'].includes(upperStatus)) {
      throw new BadRequestException(
        'Returns can only be requested after order delivery.'
      );
    }
    if (!body?.reason || body.reason.trim().length < 3) {
      throw new BadRequestException('Please provide a valid return reason.');
    }

    const nowIso = new Date().toISOString();
    order.status = 'RETURN_REQUESTED';
    order.updatedAt = nowIso;
    order.timeline = Array.isArray(order.timeline) ? order.timeline : [];
    order.timeline.push({
      status: 'RETURN_REQUESTED',
      title: 'Return / Replacement Requested',
      description: `Reason: ${body.reason}. ${body.comments || 'Pickup inspection queued.'}`,
      timestamp: nowIso,
      completed: true,
    });

    const tenantId = order.tenantId || DEFAULT_TENANT_ID;
    const matchingVendorOrders = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
    const targetVendors =
      matchingVendorOrders.length > 0
        ? matchingVendorOrders
        : [{ vendorId: DEFAULT_VENDOR_ID, items: order.items || [] }];

    const selectedIds = Array.isArray(body.items) && body.items.length > 0
      ? new Set(body.items.map((x) => String(x)))
      : null;

    const createdReturns: VendorReturnRequest[] = [];
    for (const vo of targetVendors) {
      const filteredItems = selectedIds
        ? (vo.items || []).filter(
            (it: any) =>
              selectedIds.has(String(it.productId)) || selectedIds.has(String(it.sku))
          )
        : vo.items || [];
      if (filteredItems.length === 0) continue;

      const items = filteredItems.map((it: any) => ({
        productId: it.productId,
        sku: it.sku || '',
        name: it.name,
        quantity: Number(it.quantity || 1),
        reason: body.reason || 'Site Surplus / Defect',
        condition: 'SEALED' as const,
      }));
      const refundAmount = filteredItems.reduce(
        (s: number, it: any) =>
          s + Number(it.totalPrice ?? (it.unitPrice || it.price || 0) * (it.quantity || 1)),
        0
      );

      const retReq: VendorReturnRequest & Record<string, any> = {
        id: `ret-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        orderId: order.id,
        orderNumber: order.orderNumber,
        vendorId: vo.vendorId,
        customerId: order.customerId,
        customerName: order.customerName || 'Customer',
        pickupAddress: order.deliveryAddress || {},
        items,
        totalRefundAmount: refundAmount,
        status: 'REQUESTED',
        comments: body.comments,
        requestedAt: nowIso,
      };
      vendorReturns.unshift(retReq);
      createdReturns.push(retReq);
      await platformPersistenceService.upsert(PlatformReturnModel, retReq);

      if ((vo as any).id) {
        (vo as any).status = 'RETURN_REQUESTED';
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
      }

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vo.vendorId,
        type: 'ORDER',
        title: `Return Requested #${order.orderNumber}`,
        message: `Reason: ${body.reason}. Value: ₹${refundAmount.toLocaleString()}.`,
        severity: 'WARNING',
        actionUrl: '/returns',
        metadata: { returnId: retReq.id, orderNumber: order.orderNumber },
      });
      realtimeBus.emitToVendor(
        vo.vendorId,
        'order.status.updated',
        { orderNumber: order.orderNumber, status: 'RETURN_REQUESTED', returnRequest: retReq },
        tenantId
      );
    }

    await platformPersistenceService.upsert(PlatformOrderModel, order);
    await rewardPointsService.handleReturnOrRefundEvent({
      orderNumber: order.orderNumber,
      returnStatus: 'REQUESTED',
      reason: body.reason,
    });
    realtimeBus.emitToAdmin(
      'order.status.updated',
      { orderNumber: order.orderNumber, status: 'RETURN_REQUESTED', returns: createdReturns },
      tenantId
    );

    return {
      success: true,
      message: 'Return request submitted to supplier & compliance desk.',
      data: this.enrichOrderPayload(order, { includeOtp: false }),
      returns: createdReturns,
    };
  }
}
