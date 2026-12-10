import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { Order, VendorInvoice, VendorOrder, VendorSettlement } from '@buildora/types';
import { dbStore } from '../../../database/store';
import {
  PlatformOrderModel,
  PlatformProductModel,
  PlatformSettlementModel,
  PlatformStockMovementModel,
  PlatformWalletTxnModel,
  VendorInvoiceModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { isProductCustomerVisible } from '../../products/controllers/products.controller';
import { realtimeBus } from '../../realtime/realtime-bus';
import { fulfilmentLifecycleService } from './fulfilment-lifecycle.service';
import { rewardPointsService } from '../../rewards/reward-points.service';
import {
  DEFAULT_TENANT_ID,
  DEFAULT_VENDOR_ID,
  syncVendorProductToCustomerCatalog,
  vendorInvoices,
  vendorOrders,
  vendorProducts,
  vendorRecords,
  vendorSettlements,
  vendorStockMovements,
  vendorWarehouses,
} from '../../vendors/controllers/vendor.controller';

function resolveProductWarehouseMeta(product: any, vendorId: string) {
  const whId = product?.warehouseId || '';
  const vendor = vendorRecords.get(vendorId);
  const ownedActive = vendorWarehouses.filter(
    (w: any) =>
      w.vendorId === vendorId &&
      w.isActive !== false &&
      w.status !== 'INACTIVE' &&
      w.ownershipType !== 'LEGACY_PLATFORM'
  );
  const wh =
    ownedActive.find((w: any) => w.id === whId) ||
    ownedActive.find((w: any) => w.isPrimary) ||
    ownedActive[0];
  return {
    warehouseId: wh?.id || (vendor ? `vwh-addr-${vendor.id}` : whId || 'vendor-registered-address'),
    warehouseName:
      wh?.warehouseName ||
      wh?.name ||
      vendor?.storeName ||
      vendor?.businessInfo?.businessName ||
      product?.warehouseLocation ||
      'Vendor Registered Address',
  };
}

const UNPAID_CANCEL_ELIGIBLE = new Set(['', 'PENDING', 'UNPAID', 'AUTHORIZED', 'INITIATED']);

export function resolvePaymentStatusOnOrderCancel(order: {
  paymentStatus?: string;
  refundStatus?: string;
}): string {
  const payStatus = String(order?.paymentStatus || 'PENDING').trim().toUpperCase();
  const refundStatus = String(order?.refundStatus || '').trim().toUpperCase();

  if (payStatus === 'REFUNDED' || refundStatus === 'REFUNDED') {
    return 'REFUNDED';
  }
  if (payStatus === 'REFUND_INITIATED' || payStatus === 'REFUND_PENDING') {
    return payStatus;
  }
  if (['PAID', 'SUCCESS', 'CAPTURED'].includes(payStatus)) {
    return payStatus;
  }
  if (payStatus === 'FAILED' || payStatus === 'PAYMENT_FAILED') {
    return payStatus;
  }
  if (UNPAID_CANCEL_ELIGIBLE.has(payStatus)) {
    return 'CANCELLED';
  }
  return payStatus || 'CANCELLED';
}

export const ALLOWED_VENDOR_ORDER_TRANSITIONS: Record<string, string[]> = {
  NEW: ['VENDOR_ACCEPTED', 'ACCEPTED', 'REJECTED', 'CANCELLED'],
  ORDER_PLACED: ['VENDOR_ACCEPTED', 'ACCEPTED', 'REJECTED', 'CANCELLED'],
  PAYMENT_VERIFIED: ['VENDOR_ACCEPTED', 'ACCEPTED', 'REJECTED', 'CANCELLED'],
  VENDOR_ACCEPTED: ['PREPARING', 'PICKING_IN_PROGRESS', 'PROCESSING', 'REJECTED', 'CANCELLED'],
  ACCEPTED: ['PREPARING', 'PICKING_IN_PROGRESS', 'PROCESSING', 'REJECTED', 'CANCELLED'],
  PREPARING: ['PICKING_IN_PROGRESS', 'PACKING_IN_PROGRESS', 'PACKED', 'READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'REJECTED', 'CANCELLED'],
  PICKING_IN_PROGRESS: ['PREPARING', 'PACKING_IN_PROGRESS', 'PACKED', 'READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'REJECTED', 'CANCELLED'],
  PROCESSING: ['PREPARING', 'PICKING_IN_PROGRESS', 'PACKING_IN_PROGRESS', 'PACKED', 'READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'REJECTED', 'CANCELLED'],
  PACKING_IN_PROGRESS: ['PACKED', 'READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'REJECTED', 'CANCELLED'],
  PACKED: ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'REJECTED', 'CANCELLED'],
  READY_FOR_PICKUP: ['ASSIGNED', 'PICKED_UP', 'DISPATCHED', 'REJECTED', 'CANCELLED'],
  READY_FOR_DISPATCH: ['ASSIGNED', 'PICKED_UP', 'DISPATCHED', 'REJECTED', 'CANCELLED'],
  ASSIGNED: ['PICKED_UP', 'DISPATCHED', 'REJECTED', 'CANCELLED'],
  PICKED_UP: ['IN_TRANSIT', 'OUT_FOR_DELIVERY', 'FAILED_ATTEMPT'],
  DISPATCHED: ['IN_TRANSIT', 'OUT_FOR_DELIVERY', 'FAILED_ATTEMPT'],
  IN_TRANSIT: ['OUT_FOR_DELIVERY', 'FAILED_ATTEMPT'],
  OUT_FOR_DELIVERY: ['DELIVERED', 'FAILED_ATTEMPT'],
  FAILED_ATTEMPT: ['OUT_FOR_DELIVERY', 'IN_TRANSIT', 'CANCELLED'],
  DELIVERED: ['COMPLETED', 'RETURN_REQUESTED', 'RETURNED'],
  COMPLETED: ['RETURN_REQUESTED', 'RETURNED'],
  RETURN_REQUESTED: ['RETURNED'],
  REJECTED: [],
  CANCELLED: [],
  RETURNED: [],
};

class OrderSyncService {
  findVendorProductMatch(productId: string, sku?: string) {
    return vendorProducts.find(
      (vp) =>
        vp.id === productId ||
        vp.id === `vp-${productId}` ||
        vp.id.replace(/^vp-/, '') === productId ||
        (sku && vp.sku === sku)
    ) as any;
  }

  findCustomerProductMatch(productId: string, sku?: string) {
    return dbStore.products.find(
      (p) =>
        p.id === productId ||
        `vp-${p.id}` === productId ||
        p.id === productId.replace(/^vp-/, '') ||
        (sku && p.sku === sku)
    ) as any;
  }

  assertCustomerNotSuspended(customerId?: string, phone?: string) {
    const cleanPhone = (phone || '').replace(/\D/g, '').slice(-10);
    for (const c of companyAdminDataService.customers.values()) {
      if (
        (customerId && c.id === customerId) ||
        (cleanPhone && c.phone === cleanPhone)
      ) {
        if (c.status === 'BLOCKED' || (c.status as string) === 'SUSPENDED') {
          throw new ForbiddenException(
            'Your account is currently suspended and cannot place orders. Contact support.'
          );
        }
      }
    }
  }

  async reserveOrDeductItems(
    items: Array<{ productId: string; variantId?: string; quantity: number }>,
    reserveOnly: boolean,
    orderNumber: string
  ) {
    // 1. Atomic pre-validation pass across every line item before any mutation
    const resolvedLines: Array<{
      custProd: any;
      vendProd: any;
      variantId?: string;
      qty: number;
      vendorId: string;
    }> = [];

    for (const item of items) {
      const qty = Math.max(1, Number(item.quantity || 1));
      const custProd = this.findCustomerProductMatch(item.productId);
      const vendProd = this.findVendorProductMatch(item.productId, custProd?.sku);

      const effectiveProd = custProd || vendProd;
      if (!effectiveProd || !isProductCustomerVisible(effectiveProd)) {
        throw new BadRequestException(
          `Product "${effectiveProd?.name || item.productId}" is unavailable, draft, pending approval, or suspended.`
        );
      }

      const vendorId = effectiveProd.vendorId || vendProd?.vendorId || DEFAULT_VENDOR_ID;
      const vendor = vendorRecords.get(vendorId);
      if (vendor && vendor.status !== 'APPROVED' && (vendor.status as string) !== 'ACTIVE') {
        throw new BadRequestException(
          `Supplier for "${effectiveProd.name}" is currently unavailable (${vendor.status}).`
        );
      }

      const totalStock = Number(vendProd?.stockCount ?? custProd?.stockCount ?? 0);
      const reservedStock = Number(vendProd?.reservedStock ?? custProd?.reservedStock ?? 0);
      let availableStock = Math.max(0, totalStock - reservedStock);

      if (item.variantId && Array.isArray(effectiveProd.variants)) {
        const vr = effectiveProd.variants.find((v: any) => v.id === item.variantId);
        if (!vr || vr.isAvailable === false) {
          throw new BadRequestException(`Selected variant for "${effectiveProd.name}" is unavailable.`);
        }
        availableStock = Math.min(availableStock, Number(vr.stock ?? availableStock));
      }

      if (qty > availableStock) {
        throw new BadRequestException(
          `Insufficient stock for "${effectiveProd.name}". Only ${availableStock} unit(s) remaining.`
        );
      }

      resolvedLines.push({ custProd, vendProd, variantId: item.variantId, qty, vendorId });
    }

    // 2. Apply atomic stock mutation now that all checks passed
    const nowIso = new Date().toISOString();
    for (const line of resolvedLines) {
      const { custProd, vendProd, variantId, qty, vendorId } = line;
      const primary = vendProd || custProd;
      const prevStock = Number(primary.stockCount ?? 0);
      const prevReserved = Number(primary.reservedStock ?? 0);

      if (reserveOnly) {
        const nextReserved = prevReserved + qty;
        if (vendProd) {
          vendProd.reservedStock = nextReserved;
          vendProd.inStock = Math.max(0, vendProd.stockCount - nextReserved) > 0;
          vendProd.updatedAt = nowIso;
        }
        if (custProd) {
          custProd.reservedStock = nextReserved;
          custProd.inStock = Math.max(0, custProd.stockCount - nextReserved) > 0;
        }
      } else {
        const nextStock = Math.max(0, prevStock - qty);
        if (vendProd) {
          vendProd.stockCount = nextStock;
          vendProd.stock = nextStock;
          vendProd.inStock = Math.max(0, nextStock - prevReserved) > 0;
          vendProd.updatedAt = nowIso;
        }
        if (custProd) {
          custProd.stockCount = nextStock;
          custProd.inStock = Math.max(0, nextStock - prevReserved) > 0;
        }
      }

      if (variantId) {
        for (const holder of [custProd, vendProd].filter(Boolean)) {
          const v = (holder.variants || []).find((vr: any) => vr.id === variantId);
          if (v && !reserveOnly) {
            v.stock = Math.max(0, Number(v.stock || 0) - qty);
            v.inStock = v.stock > 0;
          }
        }
      }

      if (vendProd) {
        syncVendorProductToCustomerCatalog(vendProd);
        await platformPersistenceService.upsert(PlatformProductModel, vendProd);
      }

      const afterStock = vendProd ? vendProd.stockCount : custProd.stockCount;
      const whMeta = resolveProductWarehouseMeta(primary, vendorId);
      const movement: any = {
        id: `sm-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        vendorId,
        productId: primary.id,
        productName: primary.name,
        sku: primary.sku,
        warehouseId: whMeta.warehouseId,
        warehouseName: whMeta.warehouseName,
        type: reserveOnly ? 'ADJUSTMENT' : 'OUTWARD',
        quantityDelta: reserveOnly ? 0 : -qty,
        quantityBefore: prevStock,
        quantityAfter: afterStock,
        reason: reserveOnly
          ? `Stock reserved (${qty} units) for pending online payment #${orderNumber}`
          : `Deducted for confirmed order #${orderNumber}`,
        referenceNumber: orderNumber,
        performedBy: 'Checkout Engine',
        createdAt: nowIso,
      };
      vendorStockMovements.unshift(movement);
      await platformPersistenceService.upsert(PlatformStockMovementModel, movement);

      const effectiveAvail = Math.max(0, afterStock - Number(primary.reservedStock || 0));
      realtimeBus.emitPublic('inventory.updated', {
        productId: primary.id,
        sku: primary.sku,
        stockCount: afterStock,
        availableStock: effectiveAvail,
        inStock: effectiveAvail > 0,
      });
      realtimeBus.emitVendorAndAdmin(vendorId, 'inventory.updated', {
        productId: primary.id,
        sku: primary.sku,
        stockCount: afterStock,
        availableStock: effectiveAvail,
        movement,
      });

      const threshold = Number(primary.lowStockThreshold ?? 10);
      if (effectiveAvail <= threshold) {
        await platformNotificationService.dispatch({
          recipientRole: 'VENDOR',
          recipientId: vendorId,
          type: 'STOCK',
          title: effectiveAvail === 0 ? `Out of Stock: ${primary.name}` : `Low Stock Alert: ${primary.name}`,
          message: `Order #${orderNumber} left ${effectiveAvail} available unit(s) for SKU ${primary.sku}.`,
          severity: effectiveAvail === 0 ? 'CRITICAL' : 'WARNING',
          actionUrl: '/inventory',
          metadata: { productId: primary.id, availableStock: effectiveAvail },
        });
      }
    }

    return resolvedLines;
  }

  async commitReservedOrderStock(order: any) {
    if (!order?.items?.length || !order.stockReservedOnly) return;
    const nowIso = new Date().toISOString();

    for (const item of order.items) {
      const qty = Math.max(1, Number(item.quantity || 1));
      const custProd = this.findCustomerProductMatch(item.productId, item.sku);
      const vendProd = this.findVendorProductMatch(item.productId, item.sku || custProd?.sku);
      const primary = vendProd || custProd;
      if (!primary) continue;

      const before = Number(primary.stockCount ?? 0);
      const nextStock = Math.max(0, before - qty);
      const nextReserved = Math.max(0, Number(primary.reservedStock ?? 0) - qty);

      if (vendProd) {
        vendProd.stockCount = nextStock;
        vendProd.stock = nextStock;
        vendProd.reservedStock = nextReserved;
        vendProd.inStock = Math.max(0, nextStock - nextReserved) > 0;
        vendProd.updatedAt = nowIso;
        syncVendorProductToCustomerCatalog(vendProd);
        await platformPersistenceService.upsert(PlatformProductModel, vendProd);
      }
      if (custProd) {
        custProd.stockCount = nextStock;
        custProd.reservedStock = nextReserved;
        custProd.inStock = Math.max(0, nextStock - nextReserved) > 0;
      }

      if (item.variantId) {
        for (const holder of [custProd, vendProd].filter(Boolean)) {
          const v = (holder.variants || []).find((vr: any) => vr.id === item.variantId);
          if (v) {
            v.stock = Math.max(0, Number(v.stock || 0) - qty);
            v.inStock = v.stock > 0;
          }
        }
      }

      const vendorId = primary.vendorId || DEFAULT_VENDOR_ID;
      const whMeta = resolveProductWarehouseMeta(primary, vendorId);
      const movement: any = {
        id: `sm-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        vendorId,
        productId: primary.id,
        productName: primary.name,
        sku: primary.sku,
        warehouseId: whMeta.warehouseId,
        warehouseName: whMeta.warehouseName,
        type: 'OUTWARD',
        quantityDelta: -qty,
        quantityBefore: before,
        quantityAfter: nextStock,
        reason: `Reserved stock committed after payment confirmation (#${order.orderNumber})`,
        referenceNumber: order.orderNumber,
        performedBy: 'Payment Verification',
        createdAt: nowIso,
      };
      vendorStockMovements.unshift(movement);
      await platformPersistenceService.upsert(PlatformStockMovementModel, movement);

      const avail = Math.max(0, nextStock - nextReserved);
      realtimeBus.emitPublic('inventory.updated', {
        productId: primary.id,
        sku: primary.sku,
        stockCount: nextStock,
        availableStock: avail,
        inStock: avail > 0,
      });
    }

    order.stockReservedOnly = false;
    order.paymentStatus = 'PAID';
    await platformPersistenceService.upsert(PlatformOrderModel, order);
    for (const vo of vendorOrders) {
      if (vo.orderNumber === order.orderNumber) {
        (vo as any).stockReservedOnly = false;
      }
    }
  }

  /** Shared helper that atomically restores reserved or deducted stock for a list of order items. */
  private async releaseItemsStock(
    items: any[],
    options: { orderNumber: string; wasReservedOnly: boolean; reason: string; performedBy?: string }
  ) {
    const nowIso = new Date().toISOString();
    for (const item of items) {
      const qty = Math.max(1, Number(item.quantity || 1));
      const custProd = this.findCustomerProductMatch(item.productId, item.sku);
      const vendProd = this.findVendorProductMatch(item.productId, item.sku || custProd?.sku);
      const primary = vendProd || custProd;
      if (!primary) continue;

      const before = Number(primary.stockCount ?? 0);
      const prevReserved = Number(primary.reservedStock ?? 0);

      if (options.wasReservedOnly) {
        const nextReserved = Math.max(0, prevReserved - qty);
        if (vendProd) {
          vendProd.reservedStock = nextReserved;
          vendProd.inStock = Math.max(0, vendProd.stockCount - nextReserved) > 0;
          vendProd.updatedAt = nowIso;
        }
        if (custProd) {
          custProd.reservedStock = nextReserved;
          custProd.inStock = Math.max(0, custProd.stockCount - nextReserved) > 0;
        }
      } else {
        const nextStock = before + qty;
        if (vendProd) {
          vendProd.stockCount = nextStock;
          vendProd.stock = nextStock;
          vendProd.inStock = Math.max(0, nextStock - prevReserved) > 0;
          vendProd.updatedAt = nowIso;
        }
        if (custProd) {
          custProd.stockCount = nextStock;
          custProd.inStock = Math.max(0, nextStock - prevReserved) > 0;
        }
        if (item.variantId) {
          for (const holder of [custProd, vendProd].filter(Boolean)) {
            const v = (holder.variants || []).find((vr: any) => vr.id === item.variantId);
            if (v) {
              v.stock = Number(v.stock || 0) + qty;
              v.inStock = true;
            }
          }
        }
      }

      if (vendProd) {
        syncVendorProductToCustomerCatalog(vendProd);
        await platformPersistenceService.upsert(PlatformProductModel, vendProd);
      }

      const vendorId = primary.vendorId || DEFAULT_VENDOR_ID;
      const after = vendProd ? vendProd.stockCount : custProd.stockCount;
      const whMeta = resolveProductWarehouseMeta(primary, vendorId);
      const movement: any = {
        id: `sm-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        vendorId,
        productId: primary.id,
        productName: primary.name,
        sku: primary.sku,
        warehouseId: whMeta.warehouseId,
        warehouseName: whMeta.warehouseName,
        type: 'RETURN',
        quantityDelta: options.wasReservedOnly ? 0 : qty,
        quantityBefore: before,
        quantityAfter: after,
        reason: options.reason,
        referenceNumber: options.orderNumber,
        performedBy: options.performedBy || 'Order Sync Engine',
        createdAt: nowIso,
      };
      vendorStockMovements.unshift(movement);
      await platformPersistenceService.upsert(PlatformStockMovementModel, movement);

      const avail = Math.max(0, after - Number(primary.reservedStock || 0));
      realtimeBus.emitPublic('inventory.updated', {
        productId: primary.id,
        sku: primary.sku,
        stockCount: after,
        availableStock: avail,
        inStock: avail > 0,
      });
      realtimeBus.emitVendorAndAdmin(vendorId, 'inventory.updated', {
        productId: primary.id,
        sku: primary.sku,
        stockCount: after,
        availableStock: avail,
        movement,
      });
    }
  }

  /** Releases stock belonging to a single rejected vendor order split idempotently. */
  async releaseVendorOrderSplitStock(vendorOrder: any, masterOrder: any, reason: string) {
    if (!vendorOrder?.items?.length || vendorOrder.stockReleased || masterOrder?.stockReleased) {
      return;
    }
    const wasReservedOnly = Boolean(
      masterOrder ? masterOrder.stockReservedOnly : vendorOrder.stockReservedOnly
    );
    await this.releaseItemsStock(vendorOrder.items, {
      orderNumber: vendorOrder.orderNumber,
      wasReservedOnly,
      reason,
      performedBy: 'Vendor Rejection Release',
    });
    vendorOrder.stockReleased = true;
    vendorOrder.stockReservedOnly = false;
    await platformPersistenceService.upsert(PlatformOrderModel, vendorOrder);

    if (masterOrder) {
      const siblings = vendorOrders.filter((vo) => vo.orderNumber === masterOrder.orderNumber);
      if (siblings.length > 0 && siblings.every((vo: any) => Boolean(vo.stockReleased))) {
        masterOrder.stockReleased = true;
        masterOrder.stockReservedOnly = false;
        await platformPersistenceService.upsert(PlatformOrderModel, masterOrder);
      }
    }
  }

  async releaseOrderStock(order: any, reason: string) {
    if (!order?.items?.length || order.stockReleased) return;
    const wasReservedOnly = Boolean(order.stockReservedOnly);
    const siblings = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber) as any[];
    // Skip items whose vendor split already released its stock individually
    const itemsToRelease =
      siblings.length > 0
        ? siblings.filter((s) => !s.stockReleased).flatMap((s) => s.items || [])
        : order.items;

    if (itemsToRelease.length > 0) {
      await this.releaseItemsStock(itemsToRelease, {
        orderNumber: order.orderNumber,
        wasReservedOnly,
        reason,
      });
    }

    for (const vo of siblings) {
      if (!vo.stockReleased) {
        vo.stockReleased = true;
        vo.stockReservedOnly = false;
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
      }
    }

    order.stockReleased = true;
    order.stockReservedOnly = false;
    await platformPersistenceService.upsert(PlatformOrderModel, order);
  }

  async splitAndCreateVendorOrders(order: any, tenantId = DEFAULT_TENANT_ID) {
    const byVendor = new Map<string, any[]>();
    for (const item of order.items || []) {
      const custProd = this.findCustomerProductMatch(item.productId, item.sku);
      const vendProd = this.findVendorProductMatch(item.productId, item.sku || custProd?.sku);
      const vendorId = item.vendorId || vendProd?.vendorId || custProd?.vendorId || DEFAULT_VENDOR_ID;
      const list = byVendor.get(vendorId) || [];
      list.push({
        ...item,
        vendorId,
        brand: item.brand || vendProd?.brand || custProd?.brand || '',
        hsnCode: item.hsnCode || vendProd?.hsnCode || custProd?.hsnCode || '',
        unit: item.unit || vendProd?.unit || custProd?.unit || 'Unit',
        packSize: item.packSize || vendProd?.packSize || custProd?.packSize || 'Standard',
        gstRate: Number(item.gstRate ?? vendProd?.gstRate ?? custProd?.gstRate ?? 18),
      });
      byVendor.set(vendorId, list);
    }

    const createdVendorOrders: VendorOrder[] = [];
    const addr = order.deliveryAddress || {};
    const addressText =
      typeof addr === 'string'
        ? addr
        : [addr.building, addr.street, addr.area, addr.city, addr.pincode].filter(Boolean).join(', ');

    for (const [vendorId, items] of byVendor.entries()) {
      // Idempotency guard: prevent duplicate VendorOrder splits for the same customer order + vendor
      const existingSplit = vendorOrders.find(
        (vo) => vo.orderNumber === order.orderNumber && vo.vendorId === vendorId
      );
      if (existingSplit) {
        createdVendorOrders.push(existingSplit);
        continue;
      }

      const tenantCfg = companyAdminDataService.getTenantConfig(tenantId);
      const vendorRec = vendorRecords.get(vendorId) as any;
      const commissionRatePercent = Number(
        vendorRec?.commissionRate ?? tenantCfg?.paymentConfig?.platformCommissionPercent ?? 6
      );
      const defaultGstRate = Number(tenantCfg?.taxConfig?.defaultGstRate ?? 18);

      const mappedItems = items.map((it) => {
        const unitPrice = Number(it.effectiveUnitPrice ?? it.unitPrice ?? it.price ?? 0);
        const quantity = Math.max(1, Number(it.quantity || 1));
        const gstRate = Number(it.gstRate ?? defaultGstRate);
        const lineTotal = Math.round(Number(it.totalAmount ?? it.totalPrice ?? unitPrice * quantity));
        const gstAmt =
          typeof it.gstAmount === 'number'
            ? it.gstAmount
            : Math.round(lineTotal * (gstRate / (100 + gstRate)));
        const taxableAmount = Math.max(0, lineTotal - gstAmt);
        const commAmt = Math.round((lineTotal * commissionRatePercent) / 100);
        const rewardPointsPerUnit = Math.max(0, Math.floor(Number(it.rewardPointsPerUnit ?? 0) || 0));
        const totalEstimatedRewardPoints = Math.max(
          0,
          Math.floor(Number(it.totalEstimatedRewardPoints ?? rewardPointsPerUnit * quantity) || 0)
        );
        return {
          productId: it.productId,
          variantId: it.variantId,
          variantName: it.variantName || (it.variantId ? it.unit : undefined),
          sku: it.sku || '',
          name: it.name,
          brand: it.brand || '',
          hsnCode: it.hsnCode || '',
          gstRate,
          image: it.image || '',
          quantity,
          unitPrice,
          taxableAmount,
          gstAmount: gstAmt,
          totalPrice: taxableAmount,
          totalAmount: lineTotal,
          rewardPointsPerUnit,
          totalEstimatedRewardPoints,
          actualEligibleRewardPoints: totalEstimatedRewardPoints,
          priceIncludesGst: true,
          commissionRate: commissionRatePercent,
          commissionAmount: commAmt,
          netPayout: Math.max(0, lineTotal - commAmt),
          unit: it.unit || 'Unit',
          packSize: it.packSize || 'Standard',
        };
      });

      const subtotal = mappedItems.reduce((sum, it) => sum + Number(it.taxableAmount || 0), 0);
      const gstAmount = mappedItems.reduce((sum, it) => sum + Number(it.gstAmount || 0), 0);
      const totalAmount = mappedItems.reduce((sum, it) => sum + Number(it.totalAmount || 0), 0);
      const platformFee = mappedItems.reduce((sum, it) => sum + Number(it.commissionAmount || 0), 0);
      const netPayout = Math.max(0, totalAmount - platformFee);
      const estimatedRewardPoints = mappedItems.reduce(
        (sum, it) => sum + Number(it.totalEstimatedRewardPoints || 0),
        0
      );

      const vOrder: VendorOrder & Record<string, any> = {
        id: `vord-${order.orderNumber}-${vendorId}`.replace(/[^a-zA-Z0-9_-]/g, ''),
        parentOrderId: order.id,
        customerOrderId: order.id,
        orderNumber: order.orderNumber,
        vendorId,
        tenantId,
        customerId: order.customerId,
        customerName: order.customerName || addr.recipientName || 'Verified Customer',
        customerPhone: order.customerPhone || addr.mobile || '',
        deliveryAddress:
          typeof addr === 'object'
            ? addr
            : {
                id: 'addr-order',
                type: 'WORK',
                recipientName: order.customerName || 'Verified Customer',
                mobile: order.customerPhone || '',
                building: addressText,
                street: '',
                area: '',
                city: 'Bengaluru',
                state: 'Karnataka',
                pincode: '560001',
                fullAddress: addressText,
                isDefault: true,
              },
        deliveryAddressText: addressText,
        pincode: addr.pincode || '560001',
        deliveryOption: order.deliverySpeed || 'ASAP_60',
        deliverySpeed: order.deliverySpeed || 'ASAP_60',
        items: mappedItems,
        subtotal,
        gstTotal: gstAmount,
        gstAmount,
        commissionTotal: platformFee,
        deliveryCharge: order.deliveryFee || 0,
        platformFee,
        netPayout,
        totalAmount,
        estimatedRewardPoints,
        creditedRewardPoints: 0,
        stockReservedOnly: Boolean(order.stockReservedOnly),
        stockReleased: false,
        paymentMethod: order.paymentMethod || 'COD',
        paymentStatus: order.paymentStatus || (order.paymentMethod === 'COD' ? 'PENDING' : 'PAID'),
        status: 'NEW',
        createdAt: order.createdAt || new Date().toISOString(),
        timeline: [
          {
            status: 'NEW',
            title: 'New Customer Order Received',
            description: `Customer order #${order.orderNumber} received for vendor fulfillment.`,
            timestamp: new Date().toISOString(),
          },
        ],
      };

      try {
        const pickupCtx = fulfilmentLifecycleService.resolveVendorOrderPickupContext(vendorId, vOrder);
        vOrder.pickupWarehouseId = pickupCtx.pickupWarehouseId;
        vOrder.pickupWarehouseName = pickupCtx.pickupWarehouseName;
        vOrder.pickupAddressSnapshot = pickupCtx.pickupAddress;
        vOrder.pickupLocation = {
          warehouseId: pickupCtx.pickupWarehouseId,
          warehouseName: pickupCtx.pickupWarehouseName,
          address: pickupCtx.pickupAddress,
          city: pickupCtx.city,
          state: pickupCtx.state,
          pincode: pickupCtx.pincode,
          locationStockMapped: pickupCtx.locationStockMapped,
          warning: pickupCtx.warning,
        };
      } catch {
        // Stores may not be registered yet during early bootstrap seeds; enriched on read/accept.
      }

      vendorOrders.unshift(vOrder);
      createdVendorOrders.push(vOrder);
      await platformPersistenceService.upsert(PlatformOrderModel, vOrder);

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendorId,
        type: 'ORDER',
        title: `New Customer Order #${order.orderNumber}`,
        message: `${mappedItems.length} item(s) worth ₹${totalAmount.toLocaleString('en-IN')} awaiting confirmation.`,
        severity: 'INFO',
        actionUrl: '/orders',
        metadata: { orderId: vOrder.id, orderNumber: order.orderNumber, dedupKey: `new-order-${vOrder.id}` },
      });

      realtimeBus.emitToVendor(vendorId, 'order.created', { order: vOrder }, tenantId);
    }

    order.vendorSplits = createdVendorOrders.map((vo) => ({
      vendorOrderId: vo.id,
      vendorId: vo.vendorId,
      status: vo.status,
      subtotal: vo.subtotal,
      totalAmount: vo.totalAmount,
    }));

    return createdVendorOrders;
  }

  async syncVendorOrderStatusToCustomer(
    vendorOrder: VendorOrder & Record<string, any>,
    nextVendorStatus: string,
    note?: string
  ) {
    const allowed = ALLOWED_VENDOR_ORDER_TRANSITIONS[vendorOrder.status] || [];
    if (nextVendorStatus !== vendorOrder.status && !allowed.includes(nextVendorStatus)) {
      throw new BadRequestException(
        `Invalid order state transition from ${vendorOrder.status} to ${nextVendorStatus}.`
      );
    }

    const nowIso = new Date().toISOString();
    vendorOrder.status = nextVendorStatus as any;
    vendorOrder.updatedAt = nowIso;
    if (!Array.isArray(vendorOrder.timeline)) vendorOrder.timeline = [];
    vendorOrder.timeline.push({
      status: nextVendorStatus as any,
      title: `Vendor status: ${nextVendorStatus}`,
      description: note || `Order moved to ${nextVendorStatus}`,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vendorOrder);

    const custStatusMap: Record<string, Order['status']> = {
      NEW: 'ORDER_PLACED',
      VENDOR_ACCEPTED: 'VENDOR_ACCEPTED',
      ACCEPTED: 'VENDOR_ACCEPTED',
      PREPARING: 'PICKING_IN_PROGRESS',
      PICKING_IN_PROGRESS: 'PICKING_IN_PROGRESS',
      PROCESSING: 'PICKING_IN_PROGRESS',
      PACKING_IN_PROGRESS: 'PACKING_IN_PROGRESS',
      PACKED: 'PACKING_IN_PROGRESS',
      READY_FOR_PICKUP: 'READY_FOR_DISPATCH',
      READY_FOR_DISPATCH: 'READY_FOR_DISPATCH',
      PICKED_UP: 'DISPATCHED',
      DISPATCHED: 'DISPATCHED',
      IN_TRANSIT: 'IN_TRANSIT',
      OUT_FOR_DELIVERY: 'OUT_FOR_DELIVERY',
      FAILED_ATTEMPT: 'FAILED',
      DELIVERED: 'DELIVERED',
      COMPLETED: 'COMPLETED',
      REJECTED: 'CANCELLED',
      CANCELLED: 'CANCELLED',
    };

    const custOrder = dbStore.orders.find(
      (o) =>
        o.id === vendorOrder.parentOrderId ||
        o.orderNumber === vendorOrder.orderNumber ||
        o.id === vendorOrder.id
    ) as any;

    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { fulfilmentLifecycleService } = require('./fulfilment-lifecycle.service');
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { gstInvoiceService } = require('./gst-invoice.service');

    if (custOrder) {
      const siblingOrders = vendorOrders.filter(
        (vo) => vo.orderNumber === vendorOrder.orderNumber
      );

      const aggregateStatus: string =
        fulfilmentLifecycleService.computeMasterOrderStatus(siblingOrders, custOrder) ||
        custStatusMap[nextVendorStatus] ||
        nextVendorStatus;

      custOrder.status = aggregateStatus;
      custOrder.updatedAt = nowIso;
      if (!Array.isArray(custOrder.timeline)) custOrder.timeline = [];
      custOrder.timeline.push({
        status: aggregateStatus,
        title: fulfilmentLifecycleService.formatHumanStatus(nextVendorStatus),
        description: note || `Supplier update: ${nextVendorStatus}`,
        timestamp: nowIso,
        completed: true,
      });

      if (nextVendorStatus === 'DELIVERED' && custOrder.paymentMethod === 'COD') {
        custOrder.paymentStatus = 'PAID';
        vendorOrder.paymentStatus = 'PAID';
      }

      if (nextVendorStatus === 'PICKED_UP' || nextVendorStatus === 'DISPATCHED' || nextVendorStatus === 'DELIVERED') {
        await gstInvoiceService.buildVendorGstInvoice(vendorOrder, custOrder);
      }

      // Generate invoice & settlement accrual on DELIVERED if not created yet
      if (nextVendorStatus === 'DELIVERED') {
        await this.ensureDeliveredFinancials(vendorOrder, custOrder);
      }

      // Release vendor split stock & initiate authorized refund workflow when rejected/cancelled
      if (nextVendorStatus === 'REJECTED' || nextVendorStatus === 'CANCELLED') {
        await this.releaseVendorOrderSplitStock(
          vendorOrder,
          custOrder,
          `Split #${vendorOrder.orderNumber} ${nextVendorStatus.toLowerCase()} by supplier`
        );
        await rewardPointsService.handleOrderCancelledOrRejected({
          orderNumber: vendorOrder.orderNumber,
          vendorOrderId: vendorOrder.id,
          vendorId: vendorOrder.vendorId,
          reason: `Vendor order split ${nextVendorStatus.toLowerCase()} by supplier`,
        });
        if (siblingOrders.every((vo) => vo.status === 'CANCELLED' || vo.status === 'REJECTED')) {
          if ((custOrder.walletUsed || 0) > 0 && !custOrder.walletRefundedOnCancel) {
            custOrder.walletRefundedOnCancel = true;
            const walletRefund = Number(custOrder.walletUsed || 0);
            const custRec = custOrder.customerId
              ? companyAdminDataService.customers.get(custOrder.customerId)
              : undefined;
            if (custRec) {
              custRec.walletBalance = Number(custRec.walletBalance || 0) + walletRefund;
            }
            dbStore.walletBalance += walletRefund;
            const refTx: any = {
              id: `tx-ref-${Date.now()}`,
              customerId: custOrder.customerId,
              referenceNumber: `WRF-${Date.now().toString().slice(-6)}`,
              type: 'CREDIT',
              amount: walletRefund,
              category: 'REFUND',
              status: 'COMPLETED',
              orderId: custOrder.orderNumber,
              description: `Wallet refund for rejected/cancelled order #${custOrder.orderNumber}`,
              createdAt: nowIso,
              balanceAfter: custRec ? custRec.walletBalance : dbStore.walletBalance,
            };
            dbStore.walletTransactions.unshift(refTx);
            await platformPersistenceService.upsert(PlatformWalletTxnModel, refTx);
          }
          if (custOrder.paymentStatus === 'PAID' && custOrder.paymentMethod !== 'COD') {
            custOrder.refundStatus = 'REFUND_INITIATED';
            (vendorOrder as any).refundStatus = 'REFUND_INITIATED';
          } else if ((custOrder.walletUsed || 0) > 0 && custOrder.paymentMethod === 'COD') {
            custOrder.paymentStatus = 'REFUNDED';
            custOrder.refundStatus = 'REFUNDED';
          } else {
            custOrder.paymentStatus = resolvePaymentStatusOnOrderCancel(custOrder);
          }
        }
        (vendorOrder as any).paymentStatus = resolvePaymentStatusOnOrderCancel({
          paymentStatus: (vendorOrder as any).paymentStatus || custOrder.paymentStatus,
          refundStatus: (vendorOrder as any).refundStatus || custOrder.refundStatus,
        });
        if (custOrder.refundStatus && !(vendorOrder as any).refundStatus) {
          (vendorOrder as any).refundStatus = custOrder.refundStatus;
        }
        await platformPersistenceService.upsert(PlatformOrderModel, vendorOrder);
      }

      await platformPersistenceService.upsert(PlatformOrderModel, custOrder);
    }

    const tenantId = vendorOrder.tenantId || DEFAULT_TENANT_ID;
    const customerId = custOrder?.customerId || vendorOrder.customerId;
    if (customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: customerId,
        type: 'ORDER',
        title: `Order #${vendorOrder.orderNumber}: ${nextVendorStatus.replace(/_/g, ' ')}`,
        message: note || `Your order status is now ${nextVendorStatus.replace(/_/g, ' ')}.`,
        severity: nextVendorStatus === 'CANCELLED' || nextVendorStatus === 'REJECTED' ? 'WARNING' : 'INFO',
        actionUrl: `/orders/${vendorOrder.orderNumber}`,
        metadata: { orderNumber: vendorOrder.orderNumber, status: nextVendorStatus },
      });
      realtimeBus.emitToCustomer(
        customerId,
        'order.status.updated',
        { orderNumber: vendorOrder.orderNumber, status: custOrder?.status || nextVendorStatus, vendorStatus: nextVendorStatus, order: custOrder },
        tenantId
      );
    }

    realtimeBus.emitVendorAndAdmin(
      vendorOrder.vendorId,
      'order.status.updated',
      { orderId: vendorOrder.id, orderNumber: vendorOrder.orderNumber, status: nextVendorStatus, order: vendorOrder },
      tenantId
    );
  }

  public async ensureDeliveredFinancials(vendorOrder: any, custOrder: any) {
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { gstInvoiceService } = require('./gst-invoice.service');
    await gstInvoiceService.buildVendorGstInvoice(vendorOrder, custOrder);

    const existingSettl = vendorSettlements.find(
      (s: any) => s.orderNumber === vendorOrder.orderNumber && s.vendorId === vendorOrder.vendorId
    );
    if (!existingSettl) {
      const tenantCfg = companyAdminDataService.getTenantConfig(vendorOrder.tenantId || DEFAULT_TENANT_ID);
      const vendorRec = vendorRecords.get(vendorOrder.vendorId) as any;
      const commRate = Number(vendorRec?.commissionRate ?? tenantCfg?.paymentConfig?.platformCommissionPercent ?? 6);
      const tdsRate = Number(tenantCfg?.taxConfig?.tdsRate ?? 1);
      const gross = Number(vendorOrder.subtotal || 0);
      const commission = Number(vendorOrder.platformFee || Math.round((gross * commRate) / 100));
      const taxDeductions = Math.round((gross * tdsRate) / 100);
      const netPayable = Math.max(0, gross - commission - taxDeductions);
      const settl: VendorSettlement & Record<string, any> = {
        id: `stl-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        settlementNumber: `SETTL-BLD-${Math.floor(10000 + Math.random() * 90000)}`,
        vendorId: vendorOrder.vendorId,
        orderNumber: vendorOrder.orderNumber,
        period: 'Order Fulfillment Settlement',
        orderCount: 1,
        ordersCount: 1,
        grossRevenue: gross,
        grossAmount: gross,
        platformCommission: commission,
        commissionAmount: commission,
        taxDeductions,
        tdsAmount: taxDeductions,
        netPayable,
        netAmount: netPayable,
        status: 'PENDING',
        createdAt: new Date().toISOString(),
      };
      vendorSettlements.unshift(settl);
      await platformPersistenceService.upsert(PlatformSettlementModel, settl);
    }
  }
}

export const orderSyncService = new OrderSyncService();
