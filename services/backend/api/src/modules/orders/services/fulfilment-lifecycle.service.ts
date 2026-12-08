import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import {
  Order,
  OrderPackingDetails,
  OrderStatus,
  OrderStatusHistoryEntry,
  ShipmentRecord,
  ShipmentStatus,
  VendorInvoice,
  VendorOrder,
  VendorOrderStatus,
} from '@buildora/types';
import { dbStore } from '../../../database/store';
import {
  DispatchAssignmentModel,
  PlatformOrderModel,
  PlatformProductModel,
  PlatformShipmentModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { companyAdminPersistenceService } from '../../company-admin/services/company-admin-persistence.service';
import { deliveryDispatchOfferService } from '../../delivery/services/delivery-dispatch-offer.service';
import { deliveryPartnerPersistenceService } from '../../delivery-partners/services/delivery-partner-persistence.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { gstInvoiceService } from './gst-invoice.service';
import { rewardPointsService } from '../../rewards/reward-points.service';

export interface VehicleCapacitySpec {
  code: string;
  label: string;
  maxWeightKg: number;
  suitability: string;
}

export const VEHICLE_CAPACITY_SPECS: VehicleCapacitySpec[] = [
  {
    code: 'TWO_WHEELER',
    label: '2-Wheeler Express',
    maxWeightKg: 25,
    suitability: 'Small hardware, adhesives, switches & fasteners (up to 25 kg)',
  },
  {
    code: 'MINI_TRUCK',
    label: 'Mini Truck',
    maxWeightKg: 800,
    suitability: 'Up to 800 kg (15 cement bags, paint buckets, fittings)',
  },
  {
    code: 'TATA_ACE',
    label: 'Tata Ace',
    maxWeightKg: 1000,
    suitability: 'Up to 1,000 kg (tiles, CPVC pipes, medium site loads)',
  },
  {
    code: 'PICKUP_VEHICLE',
    label: 'Pickup Vehicle',
    maxWeightKg: 1500,
    suitability: 'Up to 1,500 kg (multi-pallet hardware & waterproofing)',
  },
  {
    code: 'LIGHT_COMMERCIAL_VEHICLE',
    label: 'Light Commercial Vehicle',
    maxWeightKg: 3500,
    suitability: 'Up to 3,500 kg (plywood, sanitaryware, bulk site supply)',
  },
  {
    code: 'HEAVY_GOODS_VEHICLE',
    label: 'Heavy Goods Vehicle',
    maxWeightKg: 12000,
    suitability: 'Up to 12,000 kg (bulk cement, TMT steel & project freight)',
  },
];

export function normalizeVehicleType(raw?: string): VehicleCapacitySpec {
  const s = String(raw || 'TATA_ACE')
    .trim()
    .toUpperCase()
    .replace(/[\s-]+/g, '_');
  if (s.includes('2W') || s.includes('BIKE') || s.includes('TWO')) {
    return VEHICLE_CAPACITY_SPECS[0];
  }
  if (s.includes('MINI')) return VEHICLE_CAPACITY_SPECS[1];
  if (s.includes('TATA') || s.includes('ACE')) return VEHICLE_CAPACITY_SPECS[2];
  if (s.includes('PICKUP')) return VEHICLE_CAPACITY_SPECS[3];
  if (s.includes('LCV') || s.includes('LIGHT')) return VEHICLE_CAPACITY_SPECS[4];
  if (s.includes('HGV') || s.includes('HEAVY') || s.includes('TRUCK')) {
    return VEHICLE_CAPACITY_SPECS[5];
  }
  return VEHICLE_CAPACITY_SPECS[2];
}

export function estimateItemWeightKg(item: any, catalogProd?: any): number {
  const explicitUnitKg = Number(
    item?.weightKg ?? catalogProd?.weightKg ?? catalogProd?.weight ?? 0
  );
  if (explicitUnitKg > 0) {
    return explicitUnitKg * Math.max(1, Number(item.quantity || 1));
  }
  const text = `${item?.name || ''} ${item?.unit || ''} ${catalogProd?.unit || ''
    }`.toLowerCase();
  const qty = Math.max(1, Number(item?.quantity || 1));
  if (text.includes('50 kg') || text.includes('50kg') || text.includes('cement')) {
    return 50 * qty;
  }
  if (text.includes('25 kg') || text.includes('25kg')) return 25 * qty;
  if (text.includes('20 l') || text.includes('20l') || text.includes('20 kg')) {
    return 20 * qty;
  }
  if (text.includes('box') || text.includes('tile')) return 18 * qty;
  if (text.includes('sheet') || text.includes('ply')) return 22 * qty;
  return 4 * qty;
}

export function validateVehicleCapacity(
  vehicleTypeInput: string | undefined,
  totalWeightKg: number
): VehicleCapacitySpec {
  const spec = normalizeVehicleType(vehicleTypeInput);
  if (totalWeightKg > spec.maxWeightKg) {
    const recommended = VEHICLE_CAPACITY_SPECS.filter(
      (v) => v.maxWeightKg >= totalWeightKg
    ).map((v) => `${v.label} (max ${v.maxWeightKg} kg)`);
    throw new BadRequestException(
      `Selected vehicle "${spec.label}" (max ${spec.maxWeightKg} kg) cannot safely carry this ${Math.round(
        totalWeightKg
      )} kg construction load. Assign: ${recommended.join(', ') || 'Heavy Goods Vehicle split load'
      }.`
    );
  }
  return spec;
}

interface StoreBindings {
  getVendorOrders: () => (VendorOrder & Record<string, any>)[];
  getVendorProducts: () => any[];
  getVendorRecords: () => Map<string, any>;
  getVendorWarehouses: () => any[];
  getVendorInvoices: () => VendorInvoice[];
  releaseStockForVendorOrder: (vo: VendorOrder & Record<string, any>, reason: string) => Promise<void>;
  ensureFinancials: (vo: VendorOrder & Record<string, any>, master?: Order) => Promise<void>;
}

const PRE_DISPATCH_STATUSES = new Set([
  'ORDER_PLACED',
  'PAYMENT_PENDING',
  'PAYMENT_VERIFIED',
  'NEW',
  'VENDOR_ACCEPTED',
  'PARTIALLY_ACCEPTED',
  'ACCEPTED',
  'CONFIRMED',
  'PREPARING',
  'PICKING_IN_PROGRESS',
  'PACKING_IN_PROGRESS',
  'PROCESSING',
  'PACKED',
  'READY_FOR_PICKUP',
  'READY_FOR_DISPATCH',
]);

const POST_PICKUP_STATUSES = new Set([
  'PICKED_UP',
  'DISPATCHED',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
  'COMPLETED',
]);

class FulfilmentLifecycleService {
  private bindings: StoreBindings | null = null;

  registerStores(bindings: StoreBindings) {
    this.bindings = bindings;
  }

  private getBindings(): StoreBindings {
    if (!this.bindings) {
      throw new Error('FulfilmentLifecycleService stores are not registered yet.');
    }
    return this.bindings;
  }

  public isPreDispatchStatus(status?: string): boolean {
    return PRE_DISPATCH_STATUSES.has(String(status || '').toUpperCase());
  }

  public appendHistory(
    target: Record<string, any>,
    entry: {
      previousStatus?: string;
      newStatus: string;
      updatedBy: string;
      role: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'DELIVERY_PARTNER' | 'SYSTEM';
      remarks?: string;
      source?: string;
      timestamp?: string;
    }
  ) {
    if (!Array.isArray(target.statusHistory)) {
      target.statusHistory = [];
    }
    const hist: OrderStatusHistoryEntry = {
      previousStatus: entry.previousStatus || String(target.status || 'NEW'),
      newStatus: entry.newStatus,
      updatedBy: entry.updatedBy,
      role: entry.role,
      timestamp: entry.timestamp || new Date().toISOString(),
      remarks: entry.remarks,
      source: entry.source,
    };
    target.statusHistory.push(hist);
  }

  public appendTimeline(
    target: Record<string, any>,
    entry: { status: string; title: string; description?: string; timestamp?: string }
  ) {
    if (!Array.isArray(target.timeline)) {
      target.timeline = [];
    }
    const ts = entry.timestamp || new Date().toISOString();
    const dup = target.timeline.some(
      (t: any) => String(t.status || '').toUpperCase() === entry.status.toUpperCase() && t.title === entry.title
    );
    if (!dup) {
      target.timeline.push({
        status: entry.status,
        title: entry.title,
        description: entry.description,
        timestamp: ts,
      });
    }
  }

  public matchEligibleDeliveryPartners(
    tenantId: string,
    pickupPincode?: string,
    deliveryPincode?: string,
    totalWeightKg = 50
  ) {
    const seen = new Set<string>();
    const results: Array<{
      id: string;
      name: string;
      activeDeliveries: number;
      isRegisteredOnlineRider?: boolean;
    }> = [];

    const onlineProfiles = deliveryPartnerPersistenceService
      .listCachedByTenant(tenantId)
      .filter((dp) => {
        const statusOk = dp.status === 'APPROVED' || dp.status === 'ACTIVE';
        const kycOk = dp.kycStatus === 'APPROVED' || dp.kycStatus === 'VERIFIED';
        const availOk = dp.availabilityStatus === 'ONLINE';
        const cap = Number(dp.vehicleDetails?.maxWeightKg || 0);
        const capOk = cap <= 0 || cap >= totalWeightKg;
        const activeShipments = (dbStore.shipments || []).filter(
          (s) =>
            s.partnerId === dp.id &&
            ['ASSIGNED', 'PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(
              String(s.status || '').toUpperCase()
            )
        ).length;
        return statusOk && kycOk && availOk && capOk && activeShipments === 0;
      });

    for (const dp of onlineProfiles) {
      seen.add(dp.id);
      results.push({
        id: dp.id,
        name: dp.fullName,
        activeDeliveries: 0,
        isRegisteredOnlineRider: true,
      });
    }

    const fleetPartners = Array.from(companyAdminDataService.deliveryPartners.values()).filter(
      (dp) => (!tenantId || dp.tenantId === tenantId) && dp.status === 'ACTIVE' && !seen.has(dp.id)
    );
    for (const dp of fleetPartners) {
      const capMatch =
        !Array.isArray(dp.vehicleTypes) ||
        dp.vehicleTypes.length === 0 ||
        dp.vehicleTypes.some((vt: string) => normalizeVehicleType(vt).maxWeightKg >= totalWeightKg);
      const pinList = Array.isArray(dp.servicePincodes) ? dp.servicePincodes : [];
      const pinMatch =
        pinList.length === 0 ||
        !deliveryPincode ||
        pinList.includes(deliveryPincode) ||
        (pickupPincode ? pinList.includes(pickupPincode) : false);
      if (capMatch && pinMatch) {
        results.push({
          id: dp.id,
          name: dp.name,
          activeDeliveries: Number(dp.activeDeliveries || 0),
        });
      }
    }

    return results.sort((a, b) => a.activeDeliveries - b.activeDeliveries);
  }

  public resolveVendorOrderPickupContext(
    vendorId: string,
    vendorOrder: VendorOrder & Record<string, any>,
    preferredWarehouseId?: string,
    options?: { requireActive?: boolean; validateLocationStock?: boolean }
  ) {
    const b = this.getBindings();
    const vendor = b.getVendorRecords().get(vendorId);
    const allVendorWhs = b
      .getVendorWarehouses()
      .filter((w: any) => w.vendorId === vendorId && w.ownershipType !== 'LEGACY_PLATFORM');
    const activeVendorWhs = allVendorWhs.filter(
      (w: any) => w.isActive !== false && w.status !== 'INACTIVE'
    );
    const vendorAddr: any = vendor?.businessInfo?.address || {};

    // Inspect product-to-warehouse stock mapping across the vendor's active locations
    const vProds = b.getVendorProducts().filter((p: any) => p.vendorId === vendorId);
    let anyMultiMapped = false;
    const candidateWhIds = activeVendorWhs.map((w: any) => w.id);
    const eligibleWarehouseIds = activeVendorWhs.length > 0
      ? activeVendorWhs
        .filter((wh: any) => {
          return (vendorOrder.items || []).every((it: any) => {
            const vp = vProds.find(
              (p: any) =>
                p.id === it.productId ||
                p.id === `vp-${it.productId}` ||
                p.id.replace(/^vp-/, '') === it.productId ||
                (it.sku && p.sku === it.sku)
            );
            const whStocks = vp?.warehouseStocks;
            if (whStocks && typeof whStocks === 'object' && Object.keys(whStocks).length > 0) {
              if (Object.keys(whStocks).length > 1) anyMultiMapped = true;
              if (whStocks[wh.id] !== undefined) {
                return Number(whStocks[wh.id]) >= Number(it.quantity || 1);
              }
              return activeVendorWhs.length === 1;
            }
            return activeVendorWhs.length <= 1 || wh.isPrimary || wh.id === vp?.warehouseId;
          });
        })
        .map((w: any) => w.id)
      : [];

    const chosenId =
      preferredWarehouseId ||
      (vendorOrder as any).pickupWarehouseId ||
      eligibleWarehouseIds[0] ||
      undefined;

    const baseInfo = this.resolveVendorPickupWarehouse(vendorId, chosenId, {
      requireActive: Boolean(options?.requireActive),
      validateOwnership: Boolean(options?.requireActive && preferredWarehouseId),
    });

    if (
      options?.validateLocationStock &&
      preferredWarehouseId &&
      candidateWhIds.length > 1 &&
      anyMultiMapped &&
      !eligibleWarehouseIds.includes(preferredWarehouseId)
    ) {
      throw new BadRequestException(
        `Selected pickup location "${baseInfo.pickupWarehouseName}" does not have sufficient mapped stock for all ordered items.`
      );
    }

    const hasPreservedSnapshot = Boolean((vendorOrder as any).pickupAddressSnapshot);
    const shouldPreserveHistoricalAddress =
      hasPreservedSnapshot &&
      (!preferredWarehouseId ||
        preferredWarehouseId === (vendorOrder as any).pickupWarehouseId ||
        !options?.requireActive);

    const wh = baseInfo.warehouse;
    const savedLoc = (vendorOrder as any).pickupLocation || {};
    const city =
      (shouldPreserveHistoricalAddress ? savedLoc.city : undefined) ||
      wh?.city ||
      vendorAddr.city ||
      'Bengaluru';
    const state =
      (shouldPreserveHistoricalAddress ? savedLoc.state : undefined) ||
      wh?.state ||
      vendorAddr.state ||
      'Karnataka';
    const pincode =
      (shouldPreserveHistoricalAddress ? savedLoc.pincode : undefined) ||
      wh?.pincode ||
      vendorAddr.pincode ||
      '560001';
    const pickupWarehouseId = shouldPreserveHistoricalAddress
      ? (vendorOrder as any).pickupWarehouseId || baseInfo.pickupWarehouseId
      : baseInfo.pickupWarehouseId;
    const pickupWarehouseName = shouldPreserveHistoricalAddress
      ? (vendorOrder as any).pickupWarehouseName || baseInfo.pickupWarehouseName
      : baseInfo.pickupWarehouseName;
    const pickupAddress = shouldPreserveHistoricalAddress
      ? (vendorOrder as any).pickupAddressSnapshot || baseInfo.pickupAddress
      : baseInfo.pickupAddress;

    const locationStockMapped = candidateWhIds.length <= 1 || anyMultiMapped;
    const warning =
      candidateWhIds.length > 1 && !anyMultiMapped
        ? 'Multiple pickup locations exist without per-location stock mapping on all SKUs; verify stock physically at the selected pickup location.'
        : undefined;

    return {
      ...baseInfo,
      pickupWarehouseId,
      pickupWarehouseName,
      pickupAddress,
      city,
      state,
      pincode,
      eligibleWarehouseIds,
      locationStockMapped,
      warning,
    };
  }

  public getOrderShipments(orderNumber: string, vendorOrderId?: string): ShipmentRecord[] {
    return (dbStore.shipments || []).filter(
      (s: ShipmentRecord) =>
        s.orderNumber === orderNumber &&
        (!vendorOrderId || s.vendorOrderId === vendorOrderId)
    );
  }

  public resolveVendorPickupWarehouse(
    vendorId: string,
    preferredWarehouseId?: string,
    options?: { requireActive?: boolean; validateOwnership?: boolean }
  ): {
    warehouse: any | null;
    vendor: any;
    pickupWarehouseId: string;
    pickupWarehouseName: string;
    pickupAddress: string;
  } {
    const b = this.getBindings();
    const vendor = b.getVendorRecords().get(vendorId);
    const allVendorWhs = b
      .getVendorWarehouses()
      .filter((w: any) => w.vendorId === vendorId && w.ownershipType !== 'LEGACY_PLATFORM');
    const activeVendorWhs = allVendorWhs.filter(
      (w: any) => w.isActive !== false && w.status !== 'INACTIVE'
    );

    const isSyntheticFallback =
      preferredWarehouseId === 'vendor-registered-address' ||
      String(preferredWarehouseId || '').startsWith('vwh-addr-');

    let selectedWh: any = null;
    if (preferredWarehouseId && !isSyntheticFallback) {
      selectedWh = allVendorWhs.find((w: any) => w.id === preferredWarehouseId);
      if (!selectedWh) {
        if (options?.requireActive || options?.validateOwnership) {
          throw new BadRequestException(
            'Selected pickup warehouse does not belong to this vendor.'
          );
        }
        selectedWh =
          activeVendorWhs.find((w: any) => w.isPrimary) ||
          activeVendorWhs[0] ||
          null;
      } else if (
        (selectedWh.isActive === false || selectedWh.status === 'INACTIVE') &&
        (options?.requireActive || options?.validateOwnership)
      ) {
        throw new BadRequestException(
          `Warehouse "${selectedWh.warehouseName || selectedWh.name}" is inactive and cannot be used for new pickups or deliveries.`
        );
      }
    } else {
      if (options?.requireActive && allVendorWhs.length > 0 && activeVendorWhs.length === 0) {
        throw new BadRequestException(
          'All registered warehouses for this vendor are currently deactivated. Activate a pickup warehouse before dispatching.'
        );
      }
      selectedWh =
        activeVendorWhs.find((w: any) => w.isPrimary) ||
        activeVendorWhs[0] ||
        null;
    }

    const vendorAddr: any = vendor?.businessInfo?.address || {};
    const addrParts = selectedWh
      ? [
        selectedWh.warehouseName || selectedWh.name,
        selectedWh.addressSnapshot ||
        [
          selectedWh.address || vendorAddr.building,
          selectedWh.city || vendorAddr.city,
          selectedWh.state || vendorAddr.state,
          selectedWh.pincode || vendorAddr.pincode,
        ]
          .filter(Boolean)
          .join(', '),
      ]
      : [
        vendor?.storeName || vendor?.businessInfo?.businessName || 'Vendor Pickup Location',
        vendorAddr.building || vendorAddr.street,
        vendorAddr.area,
        vendorAddr.city,
        vendorAddr.state,
        vendorAddr.pincode,
      ];

    const pickupAddress =
      addrParts.filter(Boolean).join(', ') || 'Vendor Registered Business Address';
    const pickupWarehouseName =
      selectedWh?.warehouseName ||
      selectedWh?.name ||
      vendor?.storeName ||
      vendor?.businessInfo?.businessName ||
      'Vendor Primary Pickup Location';
    const pickupWarehouseId =
      selectedWh?.id || (vendor ? `vwh-addr-${vendor.id}` : 'vendor-registered-address');

    return {
      warehouse: selectedWh,
      vendor,
      pickupWarehouseId,
      pickupWarehouseName,
      pickupAddress,
    };
  }

  public async ensureShipmentForVendorOrder(
    vo: VendorOrder & Record<string, any>,
    masterOrder?: Order & Record<string, any>,
    options?: { warehouseId?: string; requireActiveWarehouse?: boolean }
  ): Promise<ShipmentRecord> {
    let shipment = (dbStore.shipments || []).find(
      (s: ShipmentRecord) => s.vendorOrderId === vo.id
    ) as ShipmentRecord | undefined;

    if (!shipment) {
      const pickupInfo = this.resolveVendorPickupWarehouse(
        vo.vendorId,
        options?.warehouseId || vo.pickupWarehouseId,
        { requireActive: Boolean(options?.requireActiveWarehouse) }
      );
      const totalWeightKg =
        Number(vo.packingDetails?.totalWeightKg || 0) ||
        (vo.items || []).reduce((sum: number, it: any) => {
          const prod = dbStore.products.find(
            (p: any) => p.id === it.productId || p.sku === it.sku
          );
          return sum + estimateItemWeightKg(it, prod);
        }, 0);

      const recommendedVehicle =
        VEHICLE_CAPACITY_SPECS.find((v) => v.maxWeightKg >= totalWeightKg)?.label ||
        'Heavy Goods Vehicle';

      const shipAddr: any = masterOrder?.deliveryAddress || vo.deliveryAddress || {};
      const dropAddrStr = [
        shipAddr.building || shipAddr.line1 || shipAddr.street,
        shipAddr.area || shipAddr.landmark,
        shipAddr.city,
        shipAddr.state,
        shipAddr.pincode,
      ]
        .filter(Boolean)
        .join(', ');

      const whId = pickupInfo.warehouse
        ? pickupInfo.pickupWarehouseId
        : vo.pickupWarehouseId || pickupInfo.pickupWarehouseId;
      const whName = pickupInfo.warehouse
        ? pickupInfo.pickupWarehouseName
        : vo.pickupWarehouseName ||
          vo.pickupLocation?.warehouseName ||
          pickupInfo.pickupWarehouseName;
      const whAddr = pickupInfo.warehouse
        ? pickupInfo.pickupAddress
        : vo.pickupAddressSnapshot ||
          vo.pickupLocation?.address ||
          pickupInfo.pickupAddress;

      vo.pickupWarehouseId = whId;
      vo.pickupWarehouseName = whName;
      vo.pickupAddressSnapshot = whAddr;

      const otp = String(Math.floor(1000 + Math.random() * 9000));
      const nowIso = new Date().toISOString();
      shipment = {
        id: `shp-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        tenantId: vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr',
        orderId: masterOrder?.id || vo.id,
        orderNumber: vo.orderNumber,
        vendorOrderId: vo.id,
        vendorId: vo.vendorId,
        pickupWarehouseId: whId,
        pickupWarehouseName: whName,
        pickupAddress: whAddr,
        siteAddress: dropAddrStr || 'Customer Job Site',
        dispatchHub: whName,
        vehicleType: recommendedVehicle,
        packageCount: vo.packingDetails?.packageCount,
        totalWeightKg: Math.round(totalWeightKg * 10) / 10,
        status: 'CREATED',
        deliveryOtp: otp,
        trackingEvents: [
          {
            status: 'CREATED',
            title: 'Packed & Staged for Dispatch',
            description: `Estimated load weight: ${Math.round(totalWeightKg)} kg (${recommendedVehicle})`,
            location: pickupInfo.pickupWarehouseName,
            timestamp: nowIso,
            actor: pickupInfo.vendor?.storeName || pickupInfo.pickupWarehouseName || 'Vendor',
          },
        ],
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      dbStore.shipments.unshift(shipment);
      vo.shipmentId = shipment.id;
      vo.deliveryOtp = otp;
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
      await platformPersistenceService.upsert(PlatformOrderModel, vo);
    }

    return shipment;
  }

  public computeMasterOrderStatus(
    siblingOrders: (VendorOrder & Record<string, any>)[],
    masterOrder: Order & Record<string, any>
  ): OrderStatus {
    if (!siblingOrders || siblingOrders.length === 0) {
      return masterOrder.status;
    }
    const statuses = siblingOrders.map((s) => String(s.status || '').toUpperCase());

    if (statuses.every((s) => s === 'CANCELLED' || s === 'REJECTED')) {
      return 'CANCELLED';
    }
    const active = statuses.filter((s) => s !== 'CANCELLED' && s !== 'REJECTED');
    if (active.length === 0) return 'CANCELLED';

    if (active.every((s) => s === 'COMPLETED')) return 'COMPLETED';
    if (active.every((s) => s === 'DELIVERED' || s === 'COMPLETED')) return 'DELIVERED';
    if (active.some((s) => s === 'DELIVERED' || s === 'COMPLETED')) {
      return 'PARTIALLY_DELIVERED';
    }
    if (active.every((s) => s === 'FAILED_ATTEMPT' || s === 'FAILED_DELIVERY' || s === 'FAILED')) {
      return 'FAILED';
    }
    if (active.every((s) => s === 'OUT_FOR_DELIVERY')) return 'OUT_FOR_DELIVERY';
    if (active.every((s) => s === 'IN_TRANSIT' || s === 'OUT_FOR_DELIVERY')) {
      return 'IN_TRANSIT';
    }
    if (
      active.every((s) =>
        ['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(s)
      )
    ) {
      return 'DISPATCHED';
    }
    if (
      active.some((s) =>
        ['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(s)
      )
    ) {
      return 'PARTIALLY_DISPATCHED';
    }
    if (active.every((s) => ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(s))) {
      return 'READY_FOR_DISPATCH';
    }
    if (active.some((s) => ['PACKING_IN_PROGRESS', 'PACKED'].includes(s))) {
      return 'PACKING_IN_PROGRESS';
    }
    if (active.some((s) => ['PREPARING', 'PICKING_IN_PROGRESS', 'PROCESSING'].includes(s))) {
      return 'PICKING_IN_PROGRESS';
    }
    if (active.every((s) => ['VENDOR_ACCEPTED', 'ACCEPTED'].includes(s))) {
      return 'VENDOR_ACCEPTED';
    }
    if (active.some((s) => ['VENDOR_ACCEPTED', 'ACCEPTED'].includes(s))) {
      return 'PARTIALLY_ACCEPTED';
    }
    return masterOrder.paymentStatus === 'PAID'
      ? 'PAYMENT_VERIFIED'
      : 'ORDER_PLACED';
  }

  public async recomputeAndBroadcastMasterOrder(
    orderNumber: string,
    actor: { role: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'DELIVERY_PARTNER' | 'SYSTEM'; name: string },
    note: string
  ) {
    const b = this.getBindings();
    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === orderNumber
    ) as (Order & Record<string, any>) | undefined;
    if (!masterOrder) return;

    const siblings = b
      .getVendorOrders()
      .filter((vo) => vo.orderNumber === orderNumber);
    const nextMasterStatus = this.computeMasterOrderStatus(siblings, masterOrder);
    const prevMasterStatus = String(masterOrder.status || 'ORDER_PLACED');
    const nowIso = new Date().toISOString();

    masterOrder.status = nextMasterStatus;
    masterOrder.updatedAt = nowIso;
    this.appendHistory(masterOrder, {
      previousStatus: prevMasterStatus,
      newStatus: nextMasterStatus,
      updatedBy: actor.name,
      role: actor.role,
      remarks: note,
      timestamp: nowIso,
    });

    if (!Array.isArray(masterOrder.timeline)) masterOrder.timeline = [];
    const lastEntry = masterOrder.timeline[masterOrder.timeline.length - 1];
    if (!lastEntry || lastEntry.status !== nextMasterStatus || lastEntry.description !== note) {
      masterOrder.timeline.push({
        status: nextMasterStatus,
        title: this.formatHumanStatus(nextMasterStatus),
        description: note,
        timestamp: nowIso,
        completed: true,
      });
    }

    await platformPersistenceService.upsert(PlatformOrderModel, masterOrder);

    const tenantId = masterOrder.tenantId || 'tenant-buildora-blr';
    if (masterOrder.customerId) {
      realtimeBus.emitToCustomer(
        masterOrder.customerId,
        'order.status.updated',
        { orderNumber: masterOrder.orderNumber, status: nextMasterStatus, order: masterOrder },
        tenantId
      );
    }
    realtimeBus.emitToAdmin(
      'order.status.updated',
      { orderNumber: masterOrder.orderNumber, status: nextMasterStatus, order: masterOrder },
      tenantId
    );
  }

  public formatHumanStatus(status: string): string {
    const map: Record<string, string> = {
      ORDER_PLACED: 'Order Placed',
      PAYMENT_PENDING: 'Awaiting Payment Verification',
      PAYMENT_VERIFIED: 'Payment Verified / COD Confirmed',
      PARTIALLY_ACCEPTED: 'Partially Accepted by Vendors',
      VENDOR_ACCEPTED: 'Vendor Accepted',
      ACCEPTED: 'Vendor Accepted',
      CONFIRMED: 'Order Confirmed',
      PREPARING: 'Preparing Order',
      PICKING_IN_PROGRESS: 'Preparing Materials',
      PACKING_IN_PROGRESS: 'Preparing & Packing',
      PACKED: 'Packed & Ready',
      READY_FOR_PICKUP: 'Ready for Pickup',
      READY_FOR_DISPATCH: 'Ready for Pickup',
      PARTIALLY_DISPATCHED: 'Partially Dispatched',
      DISPATCHED: 'Picked Up by Delivery Partner',
      IN_TRANSIT: 'In Transit to Site',
      OUT_FOR_DELIVERY: 'Out for Delivery',
      PARTIALLY_DELIVERED: 'Partially Delivered',
      DELIVERED: 'Delivered to Site',
      COMPLETED: 'Order Completed',
      CANCELLED: 'Cancelled',
      REJECTED: 'Rejected by Vendor',
      FAILED_DELIVERY: 'Delivery Attempt Failed',
      FAILED_ATTEMPT: 'Delivery Attempt Failed',
      PICKED_UP: 'Picked Up from Vendor Depot',
      CREATED: 'Shipment Staged',
      ASSIGNED: 'Vehicle & Driver Assigned',
    };
    return map[String(status).toUpperCase()] || status.replace(/_/g, ' ');
  }

  private getOwnedVendorOrder(vendorId: string, vendorOrderId: string) {
    const b = this.getBindings();
    const anyMatch = b
      .getVendorOrders()
      .find((o) => o.id === vendorOrderId || o.orderNumber === vendorOrderId);
    const owned = b
      .getVendorOrders()
      .find(
        (o) =>
          (o.id === vendorOrderId || o.orderNumber === vendorOrderId) &&
          o.vendorId === vendorId
      );
    if (!owned) {
      if (anyMatch && anyMatch.vendorId !== vendorId) {
        throw new ForbiddenException(
          'Access denied: you cannot modify another vendor order.'
        );
      }
      throw new NotFoundException(`Vendor order ${vendorOrderId} not found.`);
    }
    return owned;
  }

  async vendorAcceptOrder(
    vendorId: string,
    vendorOrderId: string,
    actorName = 'Vendor Manager',
    note?: string
  ) {
    const b = this.getBindings();
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (!['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED'].includes(cur)) {
      throw new BadRequestException(
        `Cannot accept order from status "${vo.status}".`
      );
    }
    if ((vo as any).stockReservationConfirmed) {
      throw new BadRequestException('Order has already been accepted and stock confirmed.');
    }

    const masterOrder = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber) as any;
    const payMethod = String(masterOrder?.paymentMethod || (vo as any).paymentMethod || 'COD').toUpperCase();
    const payStatus = String(masterOrder?.paymentStatus || (vo as any).paymentStatus || 'PENDING').toUpperCase();
    if (payMethod !== 'COD' && ['FAILED', 'CANCELLED', 'PENDING'].includes(payStatus)) {
      throw new BadRequestException(
        `Cannot accept order #${vo.orderNumber}: online payment status is ${payStatus}.`
      );
    }

    const tenantId = vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr';
    const checkoutHandledStock = Boolean(
      masterOrder &&
      !masterOrder.stockReleased &&
      (masterOrder.stockReservedOnly || payMethod === 'COD' || payStatus === 'PAID')
    );

    const pendingReservations: Array<{ vendProd: any; custProd: any; qty: number }> = [];
    for (const item of vo.items || []) {
      const qty = Math.max(1, Number(item.quantity || 1));
      const custProd = dbStore.products.find(
        (p: any) =>
          p.id === item.productId ||
          `vp-${p.id}` === item.productId ||
          p.id === String(item.productId || '').replace(/^vp-/, '') ||
          (item.sku && p.sku === item.sku)
      ) as any;
      const vendProd = b
        .getVendorProducts()
        .find(
          (p: any) =>
            p.vendorId === vendorId &&
            (p.id === item.productId ||
              p.id === `vp-${item.productId}` ||
              p.id.replace(/^vp-/, '') === item.productId ||
              (item.sku && p.sku === item.sku))
        );

      const primary = vendProd || custProd;
      const totalStock = Number(primary?.stockCount ?? primary?.stockQuantity ?? primary?.stock ?? 0);
      const reservedStock = Number(primary?.reservedStock ?? 0);
      const availableUnreserved = Math.max(0, totalStock - reservedStock);

      let hasValidStock = false;
      if (!primary) {
        hasValidStock = false;
      } else if (checkoutHandledStock) {
        hasValidStock = masterOrder?.stockReservedOnly
          ? reservedStock >= qty && totalStock >= qty
          : totalStock >= 0 && reservedStock <= totalStock;
      } else {
        hasValidStock = availableUnreserved >= qty;
      }

      if (!hasValidStock) {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'VENDOR',
          recipientId: vendorId,
          type: 'STOCK',
          title: `Stock Validation Failure #${vo.orderNumber}`,
          message: `Insufficient live stock for "${item.name}" (available: ${availableUnreserved}, required: ${qty}). Reconcile inventory or reject with reason.`,
          severity: 'CRITICAL',
          actionUrl: '/inventory',
          metadata: { orderId: vo.id, orderNumber: vo.orderNumber, sku: item.sku, dedupKey: `stock-fail-${vo.id}` },
        });
        throw new BadRequestException(
          `Insufficient live stock for "${item.name}" (available: ${availableUnreserved}, required: ${qty}). Reconcile inventory or reject with reason.`
        );
      }

      if (!checkoutHandledStock && vendProd) {
        pendingReservations.push({ vendProd, custProd, qty });
      }
    }

    const nowIso = new Date().toISOString();
    // Reserve stock atomically if not already reserved/deducted at checkout
    for (const r of pendingReservations) {
      r.vendProd.reservedStock = Number(r.vendProd.reservedStock || 0) + r.qty;
      r.vendProd.inStock = Math.max(0, Number(r.vendProd.stockCount || 0) - r.vendProd.reservedStock) > 0;
      r.vendProd.updatedAt = nowIso;
      if (r.custProd) {
        r.custProd.reservedStock = r.vendProd.reservedStock;
        r.custProd.inStock = r.vendProd.inStock;
      }
      await platformPersistenceService.upsert(PlatformProductModel, r.vendProd);
    }

    const pickupCtx = this.resolveVendorOrderPickupContext(vendorId, vo, (vo as any).pickupWarehouseId);
    const prev = vo.status;
    vo.status = 'VENDOR_ACCEPTED';
    (vo as any).acceptedAt = nowIso;
    (vo as any).stockReservationConfirmed = true;
    (vo as any).pickupWarehouseId = pickupCtx.pickupWarehouseId;
    (vo as any).pickupWarehouseName = pickupCtx.pickupWarehouseName;
    (vo as any).pickupAddressSnapshot = pickupCtx.pickupAddress;
    vo.updatedAt = nowIso;

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'VENDOR_ACCEPTED',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: note || 'Vendor verified stock & accepted order for fulfilment.',
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: 'VENDOR_ACCEPTED',
      title: 'Vendor Accepted',
      description: note || `Accepted by ${vo.vendorName || actorName}.`,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Supplier (${vo.vendorName || actorName}) accepted order #${vo.orderNumber}.`
    );

    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Vendor Accepted #${vo.orderNumber}`,
        message: 'Your order was accepted by the vendor and will be prepared soon.',
        severity: 'INFO',
        actionUrl: `/orders/${vo.orderNumber}`,
        metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, dedupKey: `cust-accept-${vo.id}` },
      });
    }

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendorId,
      type: 'ORDER',
      title: `Order Accepted #${vo.orderNumber}`,
      message: `Order #${vo.orderNumber} accepted. Stock confirmed and queued for preparation.`,
      severity: 'SUCCESS',
      actionUrl: '/orders',
      metadata: { orderId: vo.id, orderNumber: vo.orderNumber, dedupKey: `vend-accept-${vo.id}` },
    });

    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: vo.status,
      order: vo,
    }, tenantId);

    return vo;
  }

  async vendorRejectOrder(
    vendorId: string,
    vendorOrderId: string,
    reason: string,
    actorName = 'Vendor Manager'
  ) {
    const cleanReason = String(reason || '').trim();
    if (cleanReason.length < 3) {
      throw new BadRequestException(
        'A valid rejection reason is mandatory (minimum 3 characters).'
      );
    }
    const b = this.getBindings();
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (POST_PICKUP_STATUSES.has(cur) || cur === 'REJECTED' || cur === 'CANCELLED') {
      throw new BadRequestException(
        `Cannot reject order once it is "${vo.status}".`
      );
    }

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'REJECTED';
    (vo as any).rejectionReason = cleanReason;
    (vo as any).rejectedAt = nowIso;
    vo.updatedAt = nowIso;

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'REJECTED',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: `Rejected by vendor: ${cleanReason}`,
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: 'REJECTED',
      title: 'Order Rejected',
      description: cleanReason,
      timestamp: nowIso,
    });

    await b.releaseStockForVendorOrder(vo, cleanReason);

    const masterOrder = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber) as any;
    const payMethod = String(masterOrder?.paymentMethod || (vo as any).paymentMethod || 'COD').toUpperCase();
    const payStatus = String(masterOrder?.paymentStatus || (vo as any).paymentStatus || 'PENDING').toUpperCase();
    if (payStatus === 'PAID' && payMethod !== 'COD') {
      // Trigger cancellation/refund workflow without falsely marking gateway refund complete
      (vo as any).refundStatus = 'REFUND_INITIATED';
      if (masterOrder) {
        masterOrder.refundStatus = 'REFUND_INITIATED';
        masterOrder.refundReason = cleanReason;
        await platformPersistenceService.upsert(PlatformOrderModel, masterOrder);
      }
    }

    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Supplier (${vo.vendorName || vendorId}) rejected order: ${cleanReason}`
    );

    const tenantId = vo.tenantId || 'tenant-buildora-blr';
    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendorId,
      type: 'ORDER',
      title: `Order Rejected #${vo.orderNumber}`,
      message: `Order #${vo.orderNumber} rejected (${cleanReason}). Stock reservation released.`,
      severity: 'WARNING',
      actionUrl: '/orders',
      metadata: { orderId: vo.id, orderNumber: vo.orderNumber, reason: cleanReason, dedupKey: `vend-reject-${vo.id}` },
    });

    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Order Rejected #${vo.orderNumber}`,
        message: `Vendor could not fulfil items in #${vo.orderNumber}: ${cleanReason}.${payStatus === 'PAID' && payMethod !== 'COD' ? ' Authorized refund workflow initiated.' : ''}`,
        severity: 'WARNING',
        actionUrl: `/orders/${vo.orderNumber}`,
        metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, reason: cleanReason, dedupKey: `cust-reject-${vo.id}` },
      });
    }

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Vendor Rejected Split #${vo.orderNumber}`,
      message: `${vo.vendorName || vendorId} rejected order #${vo.orderNumber}. Reason: ${cleanReason}`,
      severity: 'WARNING',
      actionUrl: '/orders',
      metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, reason: cleanReason, dedupKey: `admin-reject-${vo.id}` },
    });

    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: 'REJECTED',
      order: vo,
    }, tenantId);

    await deliveryDispatchOfferService.handleOrderCancelled(vo, cleanReason);

    return vo;
  }

  async vendorStartPreparing(
    vendorId: string,
    vendorOrderId: string,
    actorName = 'Vendor Staff',
    note?: string
  ) {
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (!['VENDOR_ACCEPTED', 'ACCEPTED'].includes(cur)) {
      throw new BadRequestException(
        `Order must be Accepted before starting preparation (current status: ${vo.status}).`
      );
    }

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'PREPARING';
    (vo as any).preparingAt = nowIso;
    vo.updatedAt = nowIso;

    const msg = note?.trim() || 'Vendor started preparing ordered products for pickup.';
    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'PREPARING',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: msg,
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: 'PREPARING',
      title: 'Preparing',
      description: msg,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Supplier started preparing #${vo.orderNumber}.`
    );

    const masterOrder = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber) as any;
    const tenantId = vo.tenantId || 'tenant-buildora-blr';
    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Preparing Order #${vo.orderNumber}`,
        message: 'The vendor is currently preparing your items for pickup.',
        severity: 'INFO',
        actionUrl: `/orders/${vo.orderNumber}`,
        metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, dedupKey: `cust-prep-${vo.id}` },
      });
    }

    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: vo.status,
      order: vo,
    }, tenantId);

    return vo;
  }

  async vendorMarkReadyForPickup(
    vendorId: string,
    vendorOrderId: string,
    actorName = 'Vendor Staff',
    options?: {
      warehouseId?: string;
      confirmItemsPrepared?: boolean;
      confirmQuantitiesVerified?: boolean;
      notes?: string;
    }
  ) {
    if (options?.confirmItemsPrepared === false || options?.confirmQuantitiesVerified === false) {
      throw new BadRequestException(
        'Please confirm all ordered items and quantities are prepared before marking Ready for Pickup.'
      );
    }

    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (
      ![
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PACKING_IN_PROGRESS',
        'PROCESSING',
        'PACKED',
      ].includes(cur)
    ) {
      throw new BadRequestException(
        `Cannot mark Ready for Pickup from status "${vo.status}". Vendor must accept and start preparing the order first.`
      );
    }

    const pickupCtx = this.resolveVendorOrderPickupContext(
      vendorId,
      vo,
      options?.warehouseId || (vo as any).pickupWarehouseId,
      { requireActive: true, validateLocationStock: true }
    );

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'READY_FOR_PICKUP';
    (vo as any).readyForPickupAt = nowIso;
    (vo as any).readyForDispatchAt = nowIso;
    vo.updatedAt = nowIso;
    (vo as any).pickupWarehouseId = pickupCtx.pickupWarehouseId;
    (vo as any).pickupWarehouseName = pickupCtx.pickupWarehouseName;
    (vo as any).pickupAddressSnapshot = pickupCtx.pickupAddress;
    (vo as any).pickupLocation = {
      warehouseId: pickupCtx.pickupWarehouseId,
      warehouseName: pickupCtx.pickupWarehouseName,
      address: pickupCtx.pickupAddress,
      city: pickupCtx.city,
      state: pickupCtx.state,
      pincode: pickupCtx.pincode,
      locationStockMapped: pickupCtx.locationStockMapped,
      warning: pickupCtx.warning,
    };

    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === vo.orderNumber
    ) as any;
    const shipment = await this.ensureShipmentForVendorOrder(vo, masterOrder, {
      warehouseId: pickupCtx.warehouse?.id,
      requireActiveWarehouse: true,
    });

    const tenantId = vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr';
    const deliveryPincode = masterOrder?.deliveryAddress?.pincode || vo.deliveryAddress?.pincode;
    const eligiblePartners = this.matchEligibleDeliveryPartners(
      tenantId,
      pickupCtx.pincode,
      deliveryPincode,
      Number(shipment.totalWeightKg || 50)
    );

    if (['CREATED', 'ASSIGNED'].includes(String(shipment.status || 'CREATED'))) {
      (shipment as any).pickupWarehouseId = pickupCtx.pickupWarehouseId;
      (shipment as any).pickupWarehouseName = pickupCtx.pickupWarehouseName;
      shipment.pickupAddress = pickupCtx.pickupAddress;
      shipment.dispatchHub = pickupCtx.pickupWarehouseName;
      (shipment as any).eligibleForAssignment = true;
      (shipment as any).assignmentStatus = shipment.partnerId ? 'ASSIGNED' : 'AWAITING_PARTNER';
      (shipment as any).eligiblePartnersCount = eligiblePartners.length;
      (shipment as any).eligiblePartnerIds = eligiblePartners.map((p) => p.id);
      shipment.updatedAt = nowIso;
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
    }

    const msg =
      options?.notes?.trim() ||
      `Order prepared and marked Ready for Pickup at ${pickupCtx.pickupWarehouseName}. Eligible delivery partners notified (${eligiblePartners.length} available).`;

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'READY_FOR_PICKUP',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: msg,
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: 'READY_FOR_PICKUP',
      title: 'Ready for Pickup',
      description: msg,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Ready for Pickup #${vo.orderNumber}`,
      message: `${vo.vendorName || vendorId} marked #${vo.orderNumber} Ready for Pickup at ${pickupCtx.pickupWarehouseName} (${eligiblePartners.length} active partner(s) matched).`,
      severity: 'INFO',
      actionUrl: '/delivery',
      metadata: {
        orderNumber: vo.orderNumber,
        vendorOrderId: vo.id,
        shipmentId: shipment.id,
        pickupWarehouseId: pickupCtx.pickupWarehouseId,
        eligiblePartnersCount: eligiblePartners.length,
        dedupKey: `admin-rfp-${vo.id}`,
      },
    });

    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Ready for Pickup #${vo.orderNumber}`,
        message: 'Your order is packed and awaiting delivery partner pickup.',
        severity: 'INFO',
        actionUrl: `/orders/${vo.orderNumber}`,
        metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, dedupKey: `cust-rfp-${vo.id}` },
      });
    }

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Order packed and ready for delivery partner pickup (${pickupCtx.pickupWarehouseName}).`
    );

    realtimeBus.emitVendorAndAdmin(
      vendorId,
      'order.ready_for_pickup',
      {
        orderId: vo.id,
        orderNumber: vo.orderNumber,
        shipmentId: shipment.id,
        pickupLocation: (vo as any).pickupLocation,
        eligiblePartnersCount: eligiblePartners.length,
      },
      tenantId
    );
    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: vo.status,
      order: vo,
    }, tenantId);

    const onlinePartnerIds = eligiblePartners
      .filter((p) => p.isRegisteredOnlineRider)
      .map((p) => p.id);
    const offer = await deliveryDispatchOfferService.ensureOfferOpen(
      vo,
      tenantId,
      onlinePartnerIds
    );
    for (const pid of onlinePartnerIds) {
      realtimeBus.emitToDeliveryPartner(
        pid,
        'delivery.request.created',
        {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          shipmentId: shipment.id,
          pickupWarehouseName: pickupCtx.pickupWarehouseName,
          pickupArea: pickupCtx.city,
          pickupPincode: pickupCtx.pincode,
          totalWeightKg: shipment.totalWeightKg ?? null,
          expiresAt: offer.expiresAt || null,
        },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'DELIVERY_PARTNER',
        recipientId: pid,
        type: 'ORDER',
        title: `New Delivery Request #${vo.orderNumber}`,
        message: `Pickup at ${pickupCtx.pickupWarehouseName} (${shipment.totalWeightKg || 0} kg). Respond before expiry.`,
        severity: 'INFO',
        actionUrl: `/delivery-requests`,
        metadata: {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          dedupKey: `dp-req-${vo.id}-${pid}`,
        },
      });
    }

    return { vendorOrder: vo, shipment, eligiblePartnersCount: eligiblePartners.length, offer };
  }

  async vendorConfirmPicking(
    vendorId: string,
    vendorOrderId: string,
    payload: {
      pickedItems?: Array<{
        productId: string;
        sku?: string;
        pickedQuantity: number;
        shortageReason?: string;
      }>;
      notes?: string;
    },
    actorName = 'Depot Picker'
  ) {
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (
      !['VENDOR_ACCEPTED', 'ACCEPTED', 'PREPARING', 'PICKING_IN_PROGRESS', 'PROCESSING'].includes(
        cur
      )
    ) {
      throw new BadRequestException(
        `Picking is only valid after acceptance (current status: ${vo.status}).`
      );
    }

    const shortages: Array<{ productId: string; name: string; ordered: number; picked: number; reason: string }> = [];
    if (Array.isArray(payload?.pickedItems) && payload.pickedItems.length > 0) {
      for (const reqItem of payload.pickedItems) {
        const line = (vo.items || []).find(
          (i: any) => i.productId === reqItem.productId || (reqItem.sku && i.sku === reqItem.sku)
        ) as any;
        if (!line) {
          throw new BadRequestException(
            `Silent SKU substitution prohibited: unknown productId "${reqItem.productId}" is not in this order.`
          );
        }
        const pickedQty = Number(reqItem.pickedQuantity ?? line.quantity);
        if (pickedQty < line.quantity) {
          if (!reqItem.shortageReason || !reqItem.shortageReason.trim()) {
            throw new BadRequestException(
              `Shortage reason is required when picked quantity (${pickedQty}) is less than ordered (${line.quantity}) for ${line.name}.`
            );
          }
          line.pickedQuantity = pickedQty;
          line.shortageQuantity = line.quantity - pickedQty;
          line.shortageReason = reqItem.shortageReason.trim();
          shortages.push({
            productId: line.productId,
            name: line.name,
            ordered: line.quantity,
            picked: pickedQty,
            reason: reqItem.shortageReason.trim(),
          });
        } else {
          line.pickedQuantity = line.quantity;
          line.shortageQuantity = 0;
        }
      }
    } else {
      for (const line of vo.items || []) {
        (line as any).pickedQuantity = line.quantity;
      }
    }

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'PICKING_IN_PROGRESS';
    vo.pickingStartedAt = vo.pickingStartedAt || nowIso;
    vo.pickingCompletedAt = nowIso;
    vo.hasShortage = shortages.length > 0;
    vo.shortageReport = shortages;
    vo.updatedAt = nowIso;

    const noteMsg =
      shortages.length > 0
        ? `Picking recorded with ${shortages.length} shortage flag(s): ${shortages
          .map((s) => `${s.name} (${s.picked}/${s.ordered}: ${s.reason})`)
          .join('; ')}`
        : payload?.notes || 'All ordered construction materials picked and batch-verified.';

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'PICKING_IN_PROGRESS',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: noteMsg,
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: 'PICKING_IN_PROGRESS',
      title: 'Material Picking Verified',
      description: noteMsg,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    const tenantId = vo.tenantId || 'tenant-buildora-blr';
    if (shortages.length > 0) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'ORDER',
        title: `Picking Shortage Alert #${vo.orderNumber}`,
        message: noteMsg,
        severity: 'CRITICAL',
        actionUrl: '/orders',
        metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, shortages },
      });
    }

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      noteMsg
    );
    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: vo.status,
      order: vo,
    }, tenantId);
    return vo;
  }

  async vendorConfirmPacking(
    vendorId: string,
    vendorOrderId: string,
    packing: {
      bags?: number;
      bagCount?: number;
      boxes?: number;
      boxCount?: number;
      bundles?: number;
      bundleCount?: number;
      pieces?: number;
      pieceCount?: number;
      pallets?: number;
      palletCount?: number;
      totalWeightKg: number;
      dimensions?: string;
      fragile?: boolean;
      fragileHandling?: boolean;
      loadingNotes?: string;
      loadingRequirements?: string;
      notes?: string;
      markPacked?: boolean;
      markReadyForDispatch?: boolean;
      warehouseId?: string;
    },
    actorName = 'Packing Supervisor'
  ) {
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (
      ![
        'VENDOR_ACCEPTED',
        'ACCEPTED',
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PROCESSING',
        'PACKING_IN_PROGRESS',
        'PACKED',
      ].includes(cur)
    ) {
      throw new BadRequestException(
        `Packing cannot be performed in status "${vo.status}".`
      );
    }

    const totalWeightKg = Number(packing?.totalWeightKg || 0);
    if (totalWeightKg <= 0) {
      throw new BadRequestException(
        'Verified shipment totalWeightKg (> 0 kg) is required for vehicle allocation.'
      );
    }

    const bagCount = Number(packing.bagCount ?? packing.bags ?? 0);
    const boxCount = Number(packing.boxCount ?? packing.boxes ?? 0);
    const bundleCount = Number(packing.bundleCount ?? packing.bundles ?? 0);
    const pieceCount = Number(packing.pieceCount ?? packing.pieces ?? 0);
    const palletCount = Number(packing.palletCount ?? packing.pallets ?? 0);
    const packageCount = bagCount + boxCount + bundleCount + pieceCount + palletCount || 1;
    const fragileHandling = Boolean(packing.fragileHandling ?? packing.fragile);
    const loadingRequirements = packing.loadingRequirements || packing.loadingNotes || '';

    const nowIso = new Date().toISOString();
    const cleanPacking: OrderPackingDetails = {
      packageCount,
      bagCount,
      boxCount,
      bundleCount,
      pieceCount,
      palletCount,
      totalWeightKg: Math.round(totalWeightKg * 100) / 100,
      dimensions: packing.dimensions || '',
      fragileHandling,
      loadingRequirements,
      notes: packing.notes || loadingRequirements,
      packedAt: nowIso,
    };

    const prev = vo.status;
    vo.packingDetails = cleanPacking;
    vo.status = packing.markReadyForDispatch
      ? 'READY_FOR_DISPATCH'
      : packing.markPacked
        ? 'PACKED'
        : 'PACKING_IN_PROGRESS';
    vo.packedAt = nowIso;
    vo.updatedAt = nowIso;

    const pkgParts = [
      bagCount ? `${bagCount} bags` : '',
      boxCount ? `${boxCount} boxes` : '',
      bundleCount ? `${bundleCount} bundles` : '',
      pieceCount ? `${pieceCount} pcs` : '',
      palletCount ? `${palletCount} pallets` : '',
    ]
      .filter(Boolean)
      .join(', ');

    const noteMsg = `Packed (${pkgParts || `${packageCount} packages`}) • Total Weight: ${cleanPacking.totalWeightKg} kg${fragileHandling ? ' • FRAGILE' : ''
      }.`;

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: vo.status,
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: noteMsg,
      timestamp: nowIso,
    });
    this.appendTimeline(vo, {
      status: vo.status,
      title: packing.markPacked ? 'Preparation Complete (Packed)' : 'Packing Details Recorded',
      description: noteMsg,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    if (packing.markReadyForDispatch) {
      const pickupInfo = this.resolveVendorPickupWarehouse(
        vendorId,
        packing.warehouseId || (vo as any).pickupWarehouseId,
        { requireActive: true }
      );
      (vo as any).pickupWarehouseId = pickupInfo.pickupWarehouseId;
      (vo as any).pickupWarehouseName = pickupInfo.pickupWarehouseName;
      (vo as any).pickupAddressSnapshot = pickupInfo.pickupAddress;
      await platformPersistenceService.upsert(PlatformOrderModel, vo);
      const masterOrder = dbStore.orders.find(
        (o) => o.orderNumber === vo.orderNumber
      ) as any;
      await this.ensureShipmentForVendorOrder(vo, masterOrder, {
        warehouseId: pickupInfo.warehouse?.id,
        requireActiveWarehouse: true,
      });
    }

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      noteMsg
    );
    realtimeBus.emitToVendor(vendorId, 'order.status.updated', {
      orderId: vo.id,
      orderNumber: vo.orderNumber,
      status: vo.status,
      order: vo,
    }, vo.tenantId || 'tenant-buildora-blr');
    return vo;
  }

  async vendorMarkReadyForDispatch(
    vendorId: string,
    vendorOrderId: string,
    actorName = 'Dispatch Coordinator',
    warehouseId?: string
  ) {
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (
      ![
        'PREPARING',
        'PICKING_IN_PROGRESS',
        'PACKING_IN_PROGRESS',
        'PROCESSING',
        'PACKED',
      ].includes(cur)
    ) {
      throw new BadRequestException(
        `Cannot mark Ready for Dispatch from "${vo.status}". Vendor must accept and prepare the order first.`
      );
    }

    const pickupInfo = this.resolveVendorPickupWarehouse(
      vendorId,
      warehouseId || (vo as any).pickupWarehouseId,
      { requireActive: true }
    );

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'READY_FOR_DISPATCH';
    vo.readyForDispatchAt = nowIso;
    vo.updatedAt = nowIso;
    (vo as any).pickupWarehouseId = pickupInfo.pickupWarehouseId;
    (vo as any).pickupWarehouseName = pickupInfo.pickupWarehouseName;
    (vo as any).pickupAddressSnapshot = pickupInfo.pickupAddress;

    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === vo.orderNumber
    ) as any;
    const shipment = await this.ensureShipmentForVendorOrder(vo, masterOrder, {
      warehouseId: pickupInfo.warehouse?.id,
      requireActiveWarehouse: true,
    });
    if (['CREATED', 'ASSIGNED'].includes(String(shipment.status || 'CREATED'))) {
      (shipment as any).pickupWarehouseId = pickupInfo.pickupWarehouseId;
      (shipment as any).pickupWarehouseName = pickupInfo.pickupWarehouseName;
      shipment.pickupAddress = pickupInfo.pickupAddress;
      shipment.dispatchHub = pickupInfo.pickupWarehouseName;
      shipment.updatedAt = nowIso;
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
    }

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'READY_FOR_DISPATCH',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: `Material staged at ${pickupInfo.pickupWarehouseName} (${shipment.totalWeightKg} kg). Shipment ${shipment.id} ready for vehicle assignment.`,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await platformNotificationService.dispatch({
      tenantId: vo.tenantId || 'tenant-buildora-blr',
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Ready for Dispatch #${vo.orderNumber}`,
      message: `${vo.vendorName || vendorId} staged ${shipment.totalWeightKg} kg (${shipment.vehicleType}). Assign vehicle & driver.`,
      severity: 'INFO',
      actionUrl: '/delivery',
      metadata: { orderNumber: vo.orderNumber, vendorOrderId: vo.id, shipmentId: shipment.id },
    });

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Materials packed & ready for vehicle dispatch (${shipment.id}).`
    );

    const tenantId = vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr';
    const eligible = this.matchEligibleDeliveryPartners(
      tenantId,
      (vo as any).pickupLocation?.pincode,
      masterOrder?.deliveryAddress?.pincode || vo.deliveryAddress?.pincode,
      Number(shipment.totalWeightKg || 50)
    );
    const onlineIds = eligible.filter((p) => p.isRegisteredOnlineRider).map((p) => p.id);
    const offer = await deliveryDispatchOfferService.ensureOfferOpen(vo, tenantId, onlineIds);
    for (const pid of onlineIds) {
      realtimeBus.emitToDeliveryPartner(
        pid,
        'delivery.request.created',
        {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          shipmentId: shipment.id,
          pickupWarehouseName: pickupInfo.pickupWarehouseName,
          totalWeightKg: shipment.totalWeightKg ?? null,
          expiresAt: offer.expiresAt || null,
        },
        tenantId
      );
    }

    return { vendorOrder: vo, shipment, offer };
  }

  async vendorHandoverToDriver(
    vendorId: string,
    vendorOrderId: string,
    payload: {
      vehicleNumber?: string;
      driverName?: string;
      driverPhone?: string;
      handoverRef?: string;
      notes?: string;
    },
    actorName = 'Gate Security / Dispatcher'
  ) {
    const vo = this.getOwnedVendorOrder(vendorId, vendorOrderId);
    const cur = String(vo.status || '').toUpperCase();
    if (!['READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'ASSIGNED'].includes(cur)) {
      throw new BadRequestException(
        `Order must be READY_FOR_PICKUP or READY_FOR_DISPATCH before driver handover (current: ${vo.status}).`
      );
    }

    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === vo.orderNumber
    ) as any;
    const shipment = await this.ensureShipmentForVendorOrder(vo, masterOrder);
    if (!shipment.partnerId) {
      throw new BadRequestException(
        'Cannot complete driver handover before a Delivery Partner has been assigned.'
      );
    }

    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'DISPATCHED';
    vo.dispatchedAt = nowIso;
    vo.updatedAt = nowIso;

    shipment.status = 'PICKED_UP';
    shipment.dispatchedAt = nowIso;
    if (payload.vehicleNumber) shipment.vehicleNumber = payload.vehicleNumber;
    if (payload.driverName) shipment.driverName = payload.driverName;
    if (payload.driverPhone) shipment.driverPhone = payload.driverPhone;
    if (payload.handoverRef) shipment.dispatchReference = payload.handoverRef;
    shipment.updatedAt = nowIso;
    shipment.trackingEvents.push({
      status: 'PICKED_UP',
      title: 'Dispatched from Vendor Depot',
      location: shipment.pickupAddress,
      description:
        payload.notes ||
        `Handed over to ${shipment.driverName || payload.driverName || 'Assigned Driver'}${shipment.vehicleNumber ? ` (${shipment.vehicleNumber})` : ''
        }.`,
      timestamp: nowIso,
      actor: actorName,
    });

    const existingAssign =
      companyAdminDataService.dispatchAssignments.get(vo.id) ||
      companyAdminDataService.dispatchAssignments.get(vo.orderNumber);
    if (existingAssign) {
      existingAssign.status = 'PICKED_UP';
      existingAssign.updatedAt = nowIso;
      void companyAdminPersistenceService.upsert(DispatchAssignmentModel, existingAssign);
    }

    await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    const invoice = await gstInvoiceService.buildVendorGstInvoice(vo, masterOrder, {
      vehicleNumber: shipment.vehicleNumber,
      deliveryReference: shipment.id,
    });

    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'DISPATCHED',
      updatedBy: actorName,
      role: 'VENDOR',
      remarks: `Dispatched (${shipment.id}) & GST Invoice ${invoice.invoiceNumber} generated.`,
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);

    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'VENDOR', name: actorName },
      `Dispatched from depot (${shipment.vehicleNumber || shipment.vehicleType}). Tax Invoice ${invoice.invoiceNumber} ready.`
    );

    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId: vo.tenantId || 'tenant-buildora-blr',
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Order Dispatched #${vo.orderNumber}`,
        message: `Vehicle ${shipment.vehicleNumber || shipment.vehicleType} left depot. Delivery OTP: ${shipment.deliveryOtp}`,
        severity: 'INFO',
        actionUrl: '/orders',
        metadata: {
          orderNumber: vo.orderNumber,
          shipmentId: shipment.id,
          invoiceNumber: invoice.invoiceNumber,
        },
      });
    }

    return { vendorOrder: vo, shipment, invoice };
  }

  async assignDispatchVehicle(
    tenantId: string,
    payload: {
      orderIdOrNumber: string;
      vendorOrderId?: string;
      partnerId: string;
      driverName?: string;
      driverPhone?: string;
      vehicleNumber: string;
      vehicleType?: string;
      dispatchHub?: string;
      estimatedDispatchTime?: string;
      estimatedArrivalTime?: string;
      reassignReason?: string;
      actorName?: string;
    }
  ) {
    const b = this.getBindings();
    const masterOrder = dbStore.orders.find(
      (o) =>
        o.orderNumber === payload.orderIdOrNumber || o.id === payload.orderIdOrNumber
    ) as (Order & Record<string, any>) | undefined;
    const siblingVOs = b
      .getVendorOrders()
      .filter((vo) =>
        payload.vendorOrderId
          ? vo.id === payload.vendorOrderId
          : vo.orderNumber === (masterOrder?.orderNumber || payload.orderIdOrNumber) ||
          vo.id === payload.orderIdOrNumber
      );

    if (!masterOrder && siblingVOs.length === 0) {
      throw new NotFoundException(`Order ${payload.orderIdOrNumber} not found.`);
    }

    const partner =
      companyAdminDataService.deliveryPartners.get(payload.partnerId) ||
      (() => {
        const dpProfile = deliveryPartnerPersistenceService.getCachedById(payload.partnerId);
        if (!dpProfile) return null;
        return {
          id: dpProfile.id,
          tenantId: dpProfile.tenantId,
          name: dpProfile.fullName,
          code: `DP-${dpProfile.phone.slice(-4)}`,
          contactPerson: dpProfile.fullName,
          phone: dpProfile.phone,
          vehicleTypes: dpProfile.vehicleDetails?.vehicleLabel
            ? [dpProfile.vehicleDetails.vehicleLabel]
            : ['Tata Ace'],
          servicePincodes: [dpProfile.pincode],
          activeDeliveries: 0,
          completedDeliveries: 0,
          onTimeRate: 100,
          status: 'ACTIVE' as const,
          baseCharge: 199,
          perKmCharge: 18,
          createdAt: dpProfile.createdAt,
        };
      })();
    if (!partner) {
      throw new BadRequestException('Selected delivery partner was not found.');
    }

    const targetVOs = siblingVOs;
    const payMethod = String(masterOrder?.paymentMethod || '').toUpperCase();
    const payStatus = String(masterOrder?.paymentStatus || '').toUpperCase();
    if (masterOrder && payMethod !== 'COD' && payStatus !== 'PAID') {
      throw new BadRequestException(
        `Delivery Partner cannot be assigned until payment is confirmed (paymentStatus: ${masterOrder.paymentStatus || 'PENDING'}).`
      );
    }
    const assignableStates = new Set(['READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'ASSIGNED']);
    const unreadyVOs = targetVOs.filter(
      (vo) => !assignableStates.has(String(vo.status || '').toUpperCase())
    );
    if (unreadyVOs.length > 0) {
      throw new BadRequestException(
        `Delivery Partner assignment is only allowed after vendor marks the order Ready for Pickup (current status: ${unreadyVOs[0].status}).`
      );
    }
    const totalWeightKg = targetVOs.reduce((sum, vo) => {
      return (
        sum +
        (Number(vo.packingDetails?.totalWeightKg || 0) ||
          (vo.items || []).reduce((s: number, it: any) => {
            const p = dbStore.products.find(
              (prod: any) => prod.id === it.productId || prod.sku === it.sku
            );
            return s + estimateItemWeightKg(it, p);
          }, 0))
      );
    }, 0);

    const spec = validateVehicleCapacity(
      payload.vehicleType || partner.vehicleTypes?.[0] || 'Tata Ace',
      totalWeightKg
    );

    const orderKey = masterOrder?.orderNumber || targetVOs[0].orderNumber;
    const assignMapKey = payload.vendorOrderId || orderKey;
    const existingAssign = payload.vendorOrderId
      ? companyAdminDataService.dispatchAssignments.get(payload.vendorOrderId)
      : companyAdminDataService.dispatchAssignments.get(orderKey);
    if (existingAssign && !String(payload.reassignReason || '').trim()) {
      throw new BadRequestException(
        'A reassignment reason is required when changing an already-assigned vehicle or partner.'
      );
    }

    const nowIso = new Date().toISOString();
    const driverName = payload.driverName || partner.contactPerson || `${partner.name} Driver`;
    const driverPhone = payload.driverPhone || partner.phone;

    // Validate vendor pickup warehouses before assigning a new delivery
    const primaryVo = targetVOs[0];
    let resolvedPickupMeta = primaryVo
      ? this.resolveVendorPickupWarehouse(
        primaryVo.vendorId,
        (primaryVo as any).pickupWarehouseId,
        { requireActive: true }
      )
      : null;

    const requestedHub =
      payload.dispatchHub &&
        payload.dispatchHub.trim() &&
        payload.dispatchHub.trim() !== 'Bengaluru Primary Logistics Hub'
        ? payload.dispatchHub.trim()
        : '';

    const assignment: any = {
      orderId: assignMapKey,
      orderNumber: orderKey,
      vendorOrderId: payload.vendorOrderId || targetVOs[0]?.id,
      tenantId,
      partnerId: partner.id,
      partnerName: partner.name,
      driverName,
      driverPhone,
      vehicleType: spec.label,
      vehicleNumber: payload.vehicleNumber.trim().toUpperCase(),
      pickupWarehouseId: resolvedPickupMeta?.pickupWarehouseId,
      pickupWarehouseName: resolvedPickupMeta?.pickupWarehouseName,
      pickupAddress: resolvedPickupMeta?.pickupAddress,
      dispatchHub:
        requestedHub ||
        resolvedPickupMeta?.pickupWarehouseName ||
        'Vendor Registered Pickup Location',
      estimatedDispatchTime: payload.estimatedDispatchTime || nowIso,
      estimatedArrivalTime:
        payload.estimatedArrivalTime ||
        new Date(Date.now() + 50 * 60 * 1000).toISOString(),
      reassignReason: payload.reassignReason,
      assignedAt: nowIso,
      updatedAt: nowIso,
      status: 'ASSIGNED',
      eta: 'Within 60 mins',
    };
    companyAdminDataService.dispatchAssignments.set(assignMapKey, assignment);
    void companyAdminPersistenceService.upsert(DispatchAssignmentModel, assignment);

    const updatedShipments: ShipmentRecord[] = [];
    for (const vo of targetVOs) {
      const voPickup = this.resolveVendorPickupWarehouse(
        vo.vendorId,
        (vo as any).pickupWarehouseId,
        { requireActive: true }
      );
      const shipment = await this.ensureShipmentForVendorOrder(vo, masterOrder, {
        warehouseId: voPickup.warehouse?.id,
        requireActiveWarehouse: true,
      });
      shipment.partnerId = partner.id;
      shipment.partnerName = partner.name;
      shipment.driverName = driverName;
      shipment.driverPhone = driverPhone;
      shipment.vehicleType = spec.label;
      shipment.vehicleNumber = assignment.vehicleNumber;
      const effectiveWhId = voPickup.warehouse
        ? voPickup.pickupWarehouseId
        : (shipment as any).pickupWarehouseId ||
          (vo as any).pickupWarehouseId ||
          voPickup.pickupWarehouseId;
      const effectiveWhName = voPickup.warehouse
        ? voPickup.pickupWarehouseName
        : (shipment as any).pickupWarehouseName ||
          (vo as any).pickupWarehouseName ||
          (vo as any).pickupLocation?.warehouseName ||
          voPickup.pickupWarehouseName;
      const effectivePickupAddr = voPickup.warehouse
        ? voPickup.pickupAddress
        : shipment.pickupAddress ||
          (vo as any).pickupAddressSnapshot ||
          (vo as any).pickupLocation?.address ||
          voPickup.pickupAddress;
      (shipment as any).pickupWarehouseId = effectiveWhId;
      (shipment as any).pickupWarehouseName = effectiveWhName;
      shipment.pickupAddress = effectivePickupAddr;
      shipment.dispatchHub = requestedHub || effectiveWhName;
      shipment.estimatedDispatchTime = assignment.estimatedDispatchTime;
      shipment.estimatedArrivalTime = assignment.estimatedArrivalTime;
      if (shipment.status === 'CREATED') shipment.status = 'ASSIGNED';
      shipment.updatedAt = nowIso;
      shipment.trackingEvents.push({
        status: shipment.status,
        title: existingAssign ? 'Vehicle / Partner Reassigned' : 'Delivery Vehicle Assigned',
        location: assignment.dispatchHub,
        description: `${partner.name} • ${spec.label} (${assignment.vehicleNumber})${payload.reassignReason ? ` • Reason: ${payload.reassignReason}` : ''
          }`,
        timestamp: nowIso,
        actor: payload.actorName || 'Dispatch Admin',
      });
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
      (vo as any).deliveryPartner = {
        partnerId: partner.id,
        name: partner.name,
        driverName,
        phone: driverPhone,
        vehicleNumber: assignment.vehicleNumber,
        vehicleType: spec.label,
        assignedAt: nowIso,
      };
      updatedShipments.push(shipment);
    }

    const allOrderVOs = b.getVendorOrders().filter((vo) => vo.orderNumber === orderKey);
    const shouldMirrorMasterPartner =
      allOrderVOs.length <= 1 ||
      !payload.vendorOrderId ||
      allOrderVOs.every(
        (v) =>
          targetVOs.some((t) => t.id === v.id) ||
          Boolean((v as any).deliveryPartner?.vehicleNumber)
      );
    if (masterOrder && shouldMirrorMasterPartner) {
      masterOrder.deliveryPartner = {
        name: partner.name,
        phone: driverPhone,
        vehicleNumber: assignment.vehicleNumber,
      };
      (masterOrder as any).driverName = driverName;
      (masterOrder as any).vehicleType = spec.label;
      await platformPersistenceService.upsert(PlatformOrderModel, masterOrder);
    }

    for (const vo of targetVOs) {
      this.appendTimeline(vo, {
        status: 'ASSIGNED',
        title: 'Delivery Partner Assigned',
        description: `${partner.name} • ${driverName} (${assignment.vehicleNumber})`,
        timestamp: nowIso,
      });
      await platformPersistenceService.upsert(PlatformOrderModel, vo);
      realtimeBus.emitVendorAndAdmin(
        vo.vendorId,
        'delivery.partner.assigned',
        { orderNumber: orderKey, vendorOrderId: vo.id, assignment },
        tenantId
      );
      realtimeBus.emitToDeliveryPartner(
        partner.id,
        'delivery.partner.assigned',
        { orderNumber: orderKey, vendorOrderId: vo.id, assignmentStatus: 'ASSIGNED' },
        tenantId
      );
      const { otherPartnerIds } = await deliveryDispatchOfferService.markAssigned(
        vo.id,
        orderKey,
        tenantId,
        partner.id
      );
      for (const otherId of otherPartnerIds) {
        realtimeBus.emitToDeliveryPartner(
          otherId,
          'delivery.request.claimed',
          { vendorOrderId: vo.id, orderNumber: orderKey, claimedByOther: true },
          tenantId
        );
      }
      realtimeBus.emitToVendor(
        vo.vendorId,
        'order.status.updated',
        { orderNumber: orderKey, vendorOrderId: vo.id, assignment },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vo.vendorId,
        type: 'ORDER',
        title: `Delivery Partner Assigned #${orderKey}`,
        message: `${driverName} (${spec.label} • ${assignment.vehicleNumber}) via ${partner.name} assigned for pickup.`,
        severity: 'INFO',
        actionUrl: '/orders',
        metadata: { orderNumber: orderKey, vendorOrderId: vo.id, dedupKey: `dp-assigned-${vo.id}-${partner.id}` },
      });
    }

    if (masterOrder?.customerId) {
      realtimeBus.emitToCustomer(
        masterOrder.customerId,
        'order.status.updated',
        { orderNumber: orderKey, deliveryPartner: masterOrder.deliveryPartner },
        tenantId
      );
    }

    return { assignment, shipments: updatedShipments };
  }

  async updateShipmentTransitStatus(payload: {
    orderIdOrNumber: string;
    vendorOrderId?: string;
    status: string;
    location?: string;
    note?: string;
    delayReason?: string;
    failureReason?: string;
    actorName?: string;
  }) {
    const b = this.getBindings();
    const rawUpper = String(payload.status || 'IN_TRANSIT').toUpperCase();
    if (rawUpper === 'DELIVERED') {
      throw new BadRequestException(
        'DELIVERED requires OTP & site proof confirmation via confirmDelivery.'
      );
    }

    const mappedShipmentStatus: ShipmentStatus =
      rawUpper === 'DISPATCHED' || rawUpper === 'PICKED_UP'
        ? 'PICKED_UP'
        : rawUpper === 'OUT_FOR_DELIVERY'
          ? 'OUT_FOR_DELIVERY'
          : rawUpper === 'FAILED' || rawUpper === 'FAILED_ATTEMPT' || rawUpper === 'FAILED_DELIVERY'
            ? 'FAILED_DELIVERY'
            : 'IN_TRANSIT';

    const targetVOs = b
      .getVendorOrders()
      .filter(
        (vo) =>
          (vo.orderNumber === payload.orderIdOrNumber || vo.id === payload.orderIdOrNumber) &&
          (!payload.vendorOrderId || vo.id === payload.vendorOrderId)
      );

    const masterOrder = dbStore.orders.find(
      (o) =>
        o.orderNumber === payload.orderIdOrNumber || o.id === payload.orderIdOrNumber
    ) as (Order & Record<string, any>) | undefined;

    if (targetVOs.length === 0 && !masterOrder) {
      throw new NotFoundException(`Order / Shipment ${payload.orderIdOrNumber} not found.`);
    }

    const nowIso = new Date().toISOString();
    const voStatusMap: Record<string, VendorOrderStatus> = {
      PICKED_UP: 'PICKED_UP',
      IN_TRANSIT: 'IN_TRANSIT',
      OUT_FOR_DELIVERY: 'OUT_FOR_DELIVERY',
    };

    const updatedShipments: ShipmentRecord[] = [];
    for (const vo of targetVOs) {
      const sh = await this.ensureShipmentForVendorOrder(vo, masterOrder);
      const curVo = String(vo.status || '').toUpperCase();
      const curSh = String(sh.status || '').toUpperCase();
      if (!sh.partnerId) {
        throw new BadRequestException(
          `Cannot mark ${mappedShipmentStatus} before a Delivery Partner is assigned to order #${vo.orderNumber}.`
        );
      }
      if (
        mappedShipmentStatus === 'PICKED_UP' &&
        !['READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'ASSIGNED', 'PICKED_UP'].includes(curVo)
      ) {
        throw new BadRequestException(
          `Cannot mark Picked Up from status "${vo.status}". Order must be Ready for Pickup with an assigned Delivery Partner.`
        );
      }
      if (
        mappedShipmentStatus === 'OUT_FOR_DELIVERY' &&
        !['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY', 'FAILED_ATTEMPT'].includes(curVo) &&
        !['PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY', 'FAILED_DELIVERY'].includes(curSh)
      ) {
        throw new BadRequestException(
          `Cannot mark Out for Delivery before Picked Up (current order status: ${vo.status}, shipment status: ${sh.status}).`
        );
      }
      if (
        mappedShipmentStatus === 'IN_TRANSIT' &&
        !['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'FAILED_ATTEMPT'].includes(curVo) &&
        !['PICKED_UP', 'IN_TRANSIT', 'FAILED_DELIVERY'].includes(curSh)
      ) {
        throw new BadRequestException(
          `Cannot mark In Transit before Picked Up (current order status: ${vo.status}, shipment status: ${sh.status}).`
        );
      }
      sh.status = mappedShipmentStatus;
      sh.updatedAt = nowIso;
      if (mappedShipmentStatus === 'PICKED_UP' && !sh.dispatchedAt) sh.dispatchedAt = nowIso;
      if (payload.location) {
        sh.lastKnownLocation = payload.location;
        sh.lastLocationUpdatedAt = nowIso;
      }
      if (payload.delayReason) sh.delayReason = payload.delayReason;
      if (payload.failureReason) sh.deliveryRemarks = payload.failureReason;

      sh.trackingEvents.push({
        status: mappedShipmentStatus,
        title: this.formatHumanStatus(rawUpper),
        location: payload.location || sh.lastKnownLocation || sh.pickupAddress,
        description:
          payload.note ||
          payload.delayReason ||
          payload.failureReason ||
          `Shipment moved to ${rawUpper}`,
        timestamp: nowIso,
        actor: payload.actorName || 'Delivery Partner',
      });
      await platformPersistenceService.upsert(PlatformShipmentModel, sh);
      updatedShipments.push(sh);

      const nextVoStatus = voStatusMap[mappedShipmentStatus];
      if (nextVoStatus) {
        const prev = vo.status;
        vo.status = nextVoStatus;
        if (nextVoStatus === 'PICKED_UP') (vo as any).pickedUpAt = (vo as any).pickedUpAt || nowIso;
        if (nextVoStatus === 'OUT_FOR_DELIVERY') (vo as any).outForDeliveryAt = (vo as any).outForDeliveryAt || nowIso;
        vo.updatedAt = nowIso;
        this.appendHistory(vo, {
          previousStatus: prev,
          newStatus: nextVoStatus,
          updatedBy: payload.actorName || 'Delivery Partner',
          role: 'DELIVERY_PARTNER',
          remarks:
            payload.note ||
            payload.delayReason ||
            payload.failureReason ||
            this.formatHumanStatus(nextVoStatus),
          timestamp: nowIso,
        });
        this.appendTimeline(vo, {
          status: nextVoStatus,
          title:
            nextVoStatus === 'PICKED_UP'
              ? 'Picked Up'
              : nextVoStatus === 'OUT_FOR_DELIVERY'
                ? 'Out for Delivery'
                : this.formatHumanStatus(nextVoStatus),
          description: payload.note || this.formatHumanStatus(nextVoStatus),
          timestamp: nowIso,
        });
        await platformPersistenceService.upsert(PlatformOrderModel, vo);

        const tenantId = vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr';
        realtimeBus.emitToVendor(
          vo.vendorId,
          'order.status.updated',
          { orderId: vo.id, orderNumber: vo.orderNumber, status: nextVoStatus, order: vo },
          tenantId
        );
        if (nextVoStatus === 'PICKED_UP') {
          await platformNotificationService.dispatch({
            tenantId,
            recipientRole: 'VENDOR',
            recipientId: vo.vendorId,
            type: 'ORDER',
            title: `Order Picked Up #${vo.orderNumber}`,
            message: `Delivery partner (${sh.driverName || payload.actorName || 'Assigned Rider'}) collected order #${vo.orderNumber}.`,
            severity: 'INFO',
            actionUrl: '/orders',
            metadata: { orderId: vo.id, orderNumber: vo.orderNumber, dedupKey: `vend-pickup-${vo.id}` },
          });
        }
      }

      if (mappedShipmentStatus === 'PICKED_UP') {
        await gstInvoiceService.buildVendorGstInvoice(vo, masterOrder, {
          vehicleNumber: sh.vehicleNumber,
          deliveryReference: sh.id,
        });
      }
    }

    const orderNum = masterOrder?.orderNumber || targetVOs[0]?.orderNumber || payload.orderIdOrNumber;
    const assign =
      (payload.vendorOrderId
        ? companyAdminDataService.dispatchAssignments.get(payload.vendorOrderId)
        : undefined) || companyAdminDataService.dispatchAssignments.get(orderNum);
    if (assign) {
      assign.status =
        mappedShipmentStatus === 'FAILED_DELIVERY'
          ? 'FAILED'
          : mappedShipmentStatus === 'PICKED_UP'
            ? 'PICKED_UP'
            : 'IN_TRANSIT';
      assign.updatedAt = nowIso;
      void companyAdminPersistenceService.upsert(DispatchAssignmentModel, assign);
    }

    await this.recomputeAndBroadcastMasterOrder(
      orderNum,
      { role: 'ADMIN', name: payload.actorName || 'Dispatch Control' },
      payload.note ||
      payload.delayReason ||
      payload.failureReason ||
      `${this.formatHumanStatus(rawUpper)}${payload.location ? ` (${payload.location})` : ''}`
    );

    if (masterOrder?.customerId && mappedShipmentStatus === 'OUT_FOR_DELIVERY') {
      await platformNotificationService.dispatch({
        tenantId: masterOrder.tenantId || 'tenant-buildora-blr',
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Out for Delivery #${orderNum}`,
        message: 'Your construction materials are arriving soon. Open Order Tracking to view your handover OTP when receiving the goods.',
        severity: 'INFO',
        actionUrl: `/orders/${orderNum}/track`,
        metadata: { orderNumber: orderNum },
      });
    }

    return { orderNumber: orderNum, status: mappedShipmentStatus, shipments: updatedShipments };
  }

  async confirmSiteDelivery(payload: {
    orderIdOrNumber: string;
    vendorOrderId?: string;
    otp?: string;
    recipientName: string;
    proofOfDeliveryUrl?: string;
    recipientSignature?: string;
    notes?: string;
    actorRole: 'ADMIN' | 'DELIVERY_PARTNER' | 'CUSTOMER';
    actorId: string;
    actorName: string;
    markCompleted?: boolean;
  }) {
    if (!String(payload.recipientName || '').trim()) {
      throw new BadRequestException('Recipient / Site Engineer name is required at handover.');
    }

    const b = this.getBindings();
    const targetVOs = b
      .getVendorOrders()
      .filter(
        (vo) =>
          (vo.orderNumber === payload.orderIdOrNumber || vo.id === payload.orderIdOrNumber) &&
          (!payload.vendorOrderId || vo.id === payload.vendorOrderId)
      );
    const masterOrder = dbStore.orders.find(
      (o) =>
        o.orderNumber === payload.orderIdOrNumber || o.id === payload.orderIdOrNumber
    ) as (Order & Record<string, any>) | undefined;

    if (targetVOs.length === 0 && !masterOrder) {
      throw new NotFoundException(`Order ${payload.orderIdOrNumber} not found.`);
    }

    const nowIso = new Date().toISOString();
    const invoices: VendorInvoice[] = [];

    for (const vo of targetVOs) {
      const shipment = await this.ensureShipmentForVendorOrder(vo, masterOrder);
      const curVo = String(vo.status || '').toUpperCase();
      const curSh = String(shipment.status || '').toUpperCase();
      if (!shipment.partnerId) {
        throw new BadRequestException(
          `Cannot mark Delivered for order #${vo.orderNumber}: no Delivery Partner is assigned.`
        );
      }
      if (
        !['OUT_FOR_DELIVERY', 'DELIVERED'].includes(curVo) &&
        !['OUT_FOR_DELIVERY', 'DELIVERED'].includes(curSh)
      ) {
        throw new BadRequestException(
          `Order #${vo.orderNumber} must be Out for Delivery before Delivery confirmation (current: ${vo.status}).`
        );
      }
      if (
        shipment.deliveryOtp &&
        String(payload.otp || '').trim() !== String(shipment.deliveryOtp)
      ) {
        throw new BadRequestException(
          `Invalid Delivery OTP for shipment ${shipment.id}. Ask customer/site engineer for the 4-digit OTP.`
        );
      }

      const finalVoStatus: VendorOrderStatus =
        payload.markCompleted ? 'COMPLETED' : 'DELIVERED';
      const prev = vo.status;
      shipment.status = 'DELIVERED';
      shipment.deliveredAt = nowIso;
      shipment.recipientName = payload.recipientName.trim();
      shipment.proofOfDeliveryUrl = payload.proofOfDeliveryUrl || shipment.proofOfDeliveryUrl;
      shipment.recipientSignature = payload.recipientSignature || shipment.recipientSignature;
      shipment.deliveryRemarks = payload.notes || 'OTP verified handover';
      shipment.updatedAt = nowIso;
      shipment.trackingEvents.push({
        status: 'DELIVERED',
        title: 'Delivered at Construction Site',
        location: shipment.siteAddress,
        description: `Received by ${payload.recipientName.trim()} (OTP Verified). ${payload.notes || ''}`.trim(),
        timestamp: nowIso,
        actor: payload.actorName,
      });
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);

      vo.status = finalVoStatus;
      vo.deliveredAt = nowIso;
      if (finalVoStatus === 'COMPLETED') vo.completedAt = nowIso;
      if ((masterOrder?.paymentMethod === 'COD' || (vo as any).paymentMethod === 'COD') && (vo as any).paymentStatus !== 'PAID') {
        (vo as any).paymentStatus = 'PAID';
      }
      vo.updatedAt = nowIso;
      this.appendHistory(vo, {
        previousStatus: prev,
        newStatus: finalVoStatus,
        updatedBy: payload.actorName,
        role: payload.actorRole,
        remarks: `Site delivery confirmed via OTP for ${payload.recipientName.trim()}.`,
        timestamp: nowIso,
      });
      this.appendTimeline(vo, {
        status: finalVoStatus,
        title: 'Delivered',
        description: `Delivered to ${payload.recipientName.trim()}.`,
        timestamp: nowIso,
      });
      await platformPersistenceService.upsert(PlatformOrderModel, vo);

      const inv = await gstInvoiceService.buildVendorGstInvoice(vo, masterOrder, {
        vehicleNumber: shipment.vehicleNumber,
        deliveryReference: shipment.id,
      });
      await b.ensureFinancials(vo, masterOrder);
      invoices.push(inv);
      await rewardPointsService.scheduleRewardsForDeliveredVendorOrder({
        vendorOrder: vo,
        masterOrder,
        deliveredAtIso: nowIso,
      });

      const tenantId = vo.tenantId || masterOrder?.tenantId || 'tenant-buildora-blr';
      realtimeBus.emitToVendor(
        vo.vendorId,
        'order.status.updated',
        { orderNumber: vo.orderNumber, vendorOrderId: vo.id, status: finalVoStatus, invoiceNumber: inv.invoiceNumber, order: vo },
        tenantId
      );
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vo.vendorId,
        type: 'ORDER',
        title: `Order Delivered #${vo.orderNumber}`,
        message: `Order #${vo.orderNumber} delivered to ${payload.recipientName.trim()}. Settlement accrued and GST Tax Invoice ${inv.invoiceNumber} ready.`,
        severity: 'SUCCESS',
        actionUrl: '/orders',
        metadata: { orderId: vo.id, orderNumber: vo.orderNumber, invoiceNumber: inv.invoiceNumber, dedupKey: `vend-deliv-${vo.id}` },
      });
    }

    const orderNum = masterOrder?.orderNumber || targetVOs[0].orderNumber;
    const assign =
      (payload.vendorOrderId
        ? companyAdminDataService.dispatchAssignments.get(payload.vendorOrderId)
        : undefined) || companyAdminDataService.dispatchAssignments.get(orderNum);
    if (assign) {
      assign.status = 'DELIVERED';
      assign.updatedAt = nowIso;
      void companyAdminPersistenceService.upsert(DispatchAssignmentModel, assign);
    }

    if (masterOrder) {
      if (masterOrder.paymentMethod === 'COD' && masterOrder.paymentStatus !== 'PAID') {
        masterOrder.paymentStatus = 'PAID';
        masterOrder.paidAt = nowIso;
      }
      masterOrder.deliveredAt = nowIso;
    }

    await this.recomputeAndBroadcastMasterOrder(
      orderNum,
      { role: payload.actorRole, name: payload.actorName },
      `Delivered & verified with site OTP (Recipient: ${payload.recipientName.trim()}).`
    );

    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId: masterOrder.tenantId || 'tenant-buildora-blr',
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Delivered #${orderNum}`,
        message: `Materials handed over to ${payload.recipientName.trim()}. GST Tax Invoice is available for download.`,
        severity: 'SUCCESS',
        actionUrl: '/orders',
        metadata: { orderNumber: orderNum },
      });
    }

    return { orderNumber: orderNum, invoices };
  }

  async completeVendorOrder(vendorOrderId: string, actorName = 'System / Admin') {
    const b = this.getBindings();
    const vo = b
      .getVendorOrders()
      .find((o) => o.id === vendorOrderId || o.orderNumber === vendorOrderId);
    if (!vo) throw new NotFoundException(`Order ${vendorOrderId} not found.`);
    if (!['DELIVERED', 'COMPLETED'].includes(String(vo.status).toUpperCase())) {
      throw new BadRequestException('Only delivered orders can be marked COMPLETED.');
    }
    const nowIso = new Date().toISOString();
    const prev = vo.status;
    vo.status = 'COMPLETED';
    vo.completedAt = nowIso;
    vo.updatedAt = nowIso;
    this.appendHistory(vo, {
      previousStatus: prev,
      newStatus: 'COMPLETED',
      updatedBy: actorName,
      role: 'ADMIN',
      remarks: 'Order lifecycle closed & settlement finalized.',
      timestamp: nowIso,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);
    await this.recomputeAndBroadcastMasterOrder(
      vo.orderNumber,
      { role: 'ADMIN', name: actorName },
      'Order completed & financially closed.'
    );
    return vo;
  }

  public detectOrderExceptions(tenantId: string) {
    const b = this.getBindings();
    const nowMs = Date.now();
    const exceptions: Array<{
      id: string;
      type: string;
      severity: 'CRITICAL' | 'HIGH' | 'MEDIUM';
      orderNumber: string;
      vendorOrderId?: string;
      vendorName?: string;
      message: string;
      detectedAt: string;
    }> = [];

    const tenantOrders = dbStore.orders.filter(
      (o: any) => !tenantId || o.tenantId === tenantId || !o.tenantId
    );
    for (const o of tenantOrders as any[]) {
      const ageMins = (nowMs - new Date(o.createdAt || nowMs).getTime()) / 60000;
      if (o.paymentStatus === 'PENDING' && o.paymentMethod !== 'COD' && ageMins > 15) {
        exceptions.push({
          id: `exc-pay-${o.orderNumber}`,
          type: 'PAYMENT_PENDING',
          severity: 'MEDIUM',
          orderNumber: o.orderNumber,
          message: `Online payment unverified for ${Math.round(ageMins)} mins`,
          detectedAt: o.createdAt,
        });
      }
      if (o.issueReported) {
        exceptions.push({
          id: `exc-iss-${o.orderNumber}`,
          type: 'DISPUTED_ISSUE',
          severity: 'CRITICAL',
          orderNumber: o.orderNumber,
          message: `Customer reported ${o.issueReported.type}: ${o.issueReported.description}`,
          detectedAt: o.issueReported.reportedAt || o.updatedAt,
        });
      }
    }

    const tenantVOs = b
      .getVendorOrders()
      .filter((vo) => !tenantId || vo.tenantId === tenantId || !vo.tenantId);

    for (const vo of tenantVOs) {
      const status = String(vo.status || '').toUpperCase();
      const updatedMs = new Date(vo.updatedAt || vo.createdAt || nowMs).getTime();
      const ageMins = (nowMs - updatedMs) / 60000;

      if (status === 'NEW' && ageMins > 15) {
        exceptions.push({
          id: `exc-acc-${vo.id}`,
          type: 'VENDOR_ACCEPTANCE_SLA',
          severity: 'HIGH',
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          vendorName: vo.vendorName || vo.vendorId,
          message: `Vendor acceptance overdue by ${Math.round(ageMins - 15)} mins`,
          detectedAt: vo.createdAt,
        });
      }
      if ((status === 'READY_FOR_PICKUP' || status === 'READY_FOR_DISPATCH') && ageMins > 30) {
        exceptions.push({
          id: `exc-disp-${vo.id}`,
          type: 'DISPATCH_SLA_DELAY',
          severity: 'HIGH',
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          vendorName: vo.vendorName || vo.vendorId,
          message: `Staged for dispatch > 30 mins without driver handover`,
          detectedAt: vo.updatedAt,
        });
      }
      if (vo.hasShortage) {
        exceptions.push({
          id: `exc-short-${vo.id}`,
          type: 'PICKING_SHORTAGE',
          severity: 'HIGH',
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          vendorName: vo.vendorName || vo.vendorId,
          message: `Partial stock shortage reported during depot picking`,
          detectedAt: vo.updatedAt,
        });
      }
      if (status === 'FAILED_DELIVERY' || status === 'FAILED_ATTEMPT') {
        exceptions.push({
          id: `exc-fail-${vo.id}`,
          type: 'DELIVERY_FAILED',
          severity: 'CRITICAL',
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          vendorName: vo.vendorName || vo.vendorId,
          message: `Site delivery failed — requires rescheduling`,
          detectedAt: vo.updatedAt,
        });
      }
    }

    return exceptions;
  }
}

export const fulfilmentLifecycleService = new FulfilmentLifecycleService();
