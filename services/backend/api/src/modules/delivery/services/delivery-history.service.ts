import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { ShipmentRecord } from '@buildora/types';
import { dbStore } from '../../../database/store';
import {
  estimateItemWeightKg,
  fulfilmentLifecycleService,
} from '../../orders/services/fulfilment-lifecycle.service';
import {
  DEFAULT_TENANT_ID,
  vendorOrders,
  vendorRecords,
  vendorWarehouses,
} from '../../vendors/controllers/vendor.controller';
import { deliveryDispatchOfferService, DispatchOfferRecord } from './delivery-dispatch-offer.service';
import { deliveryPickupService } from './delivery-pickup.service';

export type DeliveryHistoryCategory =
  | 'COMPLETED'
  | 'CANCELLED'
  | 'FAILED'
  | 'REJECTED'
  | 'EXPIRED';

export type DeliveryHistoryStatusFilter = 'ALL' | DeliveryHistoryCategory;

export interface DeliveryHistoryQuery {
  status?: string;
  search?: string;
  from?: string;
  to?: string;
  sort?: string;
  page?: string | number;
  limit?: string | number;
}

export interface DeliveryHistoryActor {
  role: 'DELIVERY_PARTNER' | 'ADMIN';
  id: string;
  name: string;
  tenantId: string;
}

const VALID_STATUS_FILTERS = new Set<string>([
  'ALL',
  'COMPLETED',
  'CANCELLED',
  'FAILED',
  'REJECTED',
  'EXPIRED',
]);

const ACTIVE_SHIPMENT_STATUSES = new Set<string>([
  'ASSIGNED',
  'PICKED_UP',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
]);

const COMPLETED_SHIPMENT_STATUSES = new Set<string>(['DELIVERED', 'COMPLETED']);
const FAILED_SHIPMENT_STATUSES = new Set<string>([
  'FAILED_DELIVERY',
  'FAILED_ATTEMPT',
  'RETURNED',
]);

function maskPhone(raw?: string): string | null {
  const digits = String(raw || '').replace(/\D/g, '');
  if (digits.length < 4) return null;
  return `XXXXXX${digits.slice(-4)}`;
}

function summarizeArea(rawAddress?: any): string {
  if (!rawAddress) return 'Customer Job Site';
  if (typeof rawAddress === 'string') {
    const parts = rawAddress
      .split(',')
      .map((p) => p.trim())
      .filter(Boolean);
    if (parts.length <= 2) return rawAddress.trim() || 'Customer Job Site';
    return parts.slice(-2).join(', ');
  }
  const area = rawAddress.area || rawAddress.landmark;
  const city = rawAddress.city;
  const pincode = rawAddress.pincode;
  const parts = [area, city, pincode].filter((p) => String(p || '').trim().length > 0);
  return parts.join(', ') || 'Customer Job Site';
}

function formatAddress(rawAddress?: any): string {
  if (!rawAddress) return '';
  if (typeof rawAddress === 'string') return rawAddress.trim();
  return [
    rawAddress.building || rawAddress.line1 || rawAddress.street,
    rawAddress.area || rawAddress.landmark,
    rawAddress.city,
    rawAddress.state,
    rawAddress.pincode,
  ]
    .filter((p) => String(p || '').trim().length > 0)
    .join(', ');
}

function parseBoundaryDate(raw: string | undefined, endOfDay: boolean): number | null {
  if (!raw || !raw.trim()) return null;
  const clean = raw.trim();
  const isDateOnly = /^\d{4}-\d{2}-\d{2}$/.test(clean);
  const normalized = isDateOnly
    ? `${clean}T${endOfDay ? '23:59:59.999' : '00:00:00.000'}Z`
    : clean;
  const ms = Date.parse(normalized);
  if (!Number.isFinite(ms)) {
    throw new BadRequestException(`Invalid date filter value: "${clean}". Expected ISO date or YYYY-MM-DD.`);
  }
  return ms;
}

function resolveCancelAttribution(
  vo: any,
  master: any,
  offer: DispatchOfferRecord | null
): {
  cancelledBy: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'SYSTEM';
  cancelledByLabel: string;
  reason: string;
  cancelledAt: string | null;
} {
  const timeline = Array.isArray(vo?.timeline) ? vo.timeline : [];
  const statusHistory = Array.isArray(vo?.statusHistory) ? vo.statusHistory : [];
  const cancelTimeline = [...timeline]
    .reverse()
    .find((t: any) => ['CANCELLED', 'REJECTED'].includes(String(t?.status || '').toUpperCase()));
  const cancelHist = [...statusHistory]
    .reverse()
    .find((h: any) => ['CANCELLED', 'REJECTED'].includes(String(h?.newStatus || '').toUpperCase()));

  let cancelledBy: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'SYSTEM' = 'SYSTEM';
  const rawMasterBy = String(master?.cancelledBy || '').toUpperCase();
  const voStatus = String(vo?.status || '').toUpperCase();
  const titleHint = `${cancelTimeline?.title || ''} ${cancelTimeline?.description || ''} ${cancelHist?.role || ''} ${cancelHist?.remarks || ''} ${offer?.cancellationReason || ''}`.toUpperCase();

  if (rawMasterBy === 'CUSTOMER' || titleHint.includes('BY CUSTOMER') || titleHint.includes('CUSTOMER REQUESTED')) {
    cancelledBy = 'CUSTOMER';
  } else if (rawMasterBy === 'ADMIN' || titleHint.includes('ADMIN')) {
    cancelledBy = 'ADMIN';
  } else if (rawMasterBy === 'VENDOR' || voStatus === 'REJECTED' || String(cancelHist?.role || '').toUpperCase() === 'VENDOR') {
    cancelledBy = 'VENDOR';
  }

  const labelMap: Record<'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'SYSTEM', string> = {
    CUSTOMER: 'Customer',
    ADMIN: 'Company Admin',
    VENDOR: 'Vendor',
    SYSTEM: 'System',
  };

  const reason =
    offer?.cancellationReason ||
    master?.cancellationReason ||
    vo?.rejectionReason ||
    cancelTimeline?.description ||
    cancelHist?.remarks ||
    'Order cancelled prior to delivery completion.';

  const cancelledAt =
    offer?.cancelledAt ||
    vo?.cancelledAt ||
    master?.cancelledAt ||
    cancelTimeline?.timestamp ||
    cancelHist?.timestamp ||
    vo?.updatedAt ||
    null;

  return {
    cancelledBy,
    cancelledByLabel: labelMap[cancelledBy],
    reason,
    cancelledAt,
  };
}

class DeliveryHistoryService {
  private computeOrderWeightKg(vo: any, shipment?: ShipmentRecord | null): number {
    if (Number(shipment?.totalWeightKg || 0) > 0) {
      return Number(shipment!.totalWeightKg);
    }
    if (Number(vo.packingDetails?.totalWeightKg || 0) > 0) {
      return Number(vo.packingDetails.totalWeightKg);
    }
    return (vo.items || []).reduce((sum: number, it: any) => {
      const prod = dbStore.products.find(
        (p: any) => p.id === it.productId || p.sku === it.sku
      );
      return sum + estimateItemWeightKg(it, prod);
    }, 0);
  }

  private buildMergedTimeline(
    vo: any,
    shipment: ShipmentRecord | null,
    offer: DispatchOfferRecord | null,
    actorId: string,
    isAssignedToPartner: boolean
  ) {
    const entries: Array<{
      status: string;
      title: string;
      description: string | null;
      location: string | null;
      timestamp: string;
      actorName: string | null;
      actorRole: string | null;
    }> = [];
    const seen = new Set<string>();

    const pushUnique = (entry: {
      status: string;
      title: string;
      description?: string | null;
      location?: string | null;
      timestamp?: string | null;
      actorName?: string | null;
      actorRole?: string | null;
    }) => {
      const ts = String(entry.timestamp || '').trim();
      if (!ts || !Number.isFinite(Date.parse(ts))) return;
      const st = String(entry.status || 'EVENT').toUpperCase();
      const key = `${st}::${ts}::${entry.title}`;
      if (seen.has(key)) return;
      seen.add(key);
      entries.push({
        status: st,
        title: entry.title,
        description: entry.description?.trim() || null,
        location: entry.location?.trim() || null,
        timestamp: ts,
        actorName: entry.actorName?.trim() || null,
        actorRole: entry.actorRole?.trim() || null,
      });
    };

    if (offer?.offeredAt) {
      pushUnique({
        status: 'OFFERED',
        title: 'Dispatch Request Offered',
        description: 'Ready-for-pickup assignment broadcast to eligible delivery partners.',
        timestamp: offer.offeredAt,
        actorRole: 'SYSTEM',
      });
    }

    const rejectionEntry = offer?.rejectedBy?.find((r) => r.partnerId === actorId);
    if (rejectionEntry?.rejectedAt) {
      pushUnique({
        status: 'REJECTED',
        title: 'Request Rejected',
        description: rejectionEntry.reason || 'Delivery partner declined dispatch request.',
        timestamp: rejectionEntry.rejectedAt,
        actorRole: 'DELIVERY_PARTNER',
      });
    }

    if (offer?.status === 'EXPIRED' && offer.expiredAt) {
      pushUnique({
        status: 'EXPIRED',
        title: 'Dispatch Offer Expired',
        description: 'Dispatch request acceptance window elapsed.',
        timestamp: offer.expiredAt,
        actorRole: 'SYSTEM',
      });
    }

    if (Array.isArray(vo.statusHistory)) {
      for (const h of vo.statusHistory) {
        pushUnique({
          status: String(h.newStatus || 'UPDATED'),
          title: `Status: ${String(h.newStatus || 'UPDATED').replace(/_/g, ' ')}`,
          description: h.remarks || null,
          timestamp: h.timestamp,
          actorName: h.updatedBy || null,
          actorRole: h.role || null,
        });
      }
    }

    if (Array.isArray(vo.timeline)) {
      for (const t of vo.timeline) {
        pushUnique({
          status: String(t.status || 'EVENT'),
          title: t.title || String(t.status || 'Order Update').replace(/_/g, ' '),
          description: t.description || null,
          timestamp: t.timestamp,
          actorRole: 'SYSTEM',
        });
      }
    }

    if (isAssignedToPartner && Array.isArray(shipment?.trackingEvents)) {
      for (const ev of shipment!.trackingEvents) {
        pushUnique({
          status: String(ev.status || 'TRACKING'),
          title: ev.title || String(ev.status || 'Tracking Event').replace(/_/g, ' '),
          description: ev.description || null,
          location: ev.location || null,
          timestamp: ev.timestamp,
          actorName: ev.actor || null,
          actorRole: 'DELIVERY_PARTNER',
        });
      }
    }

    if (offer?.status === 'CANCELLED' && offer.cancelledAt) {
      pushUnique({
        status: 'CANCELLED',
        title: 'Assignment Cancelled',
        description: offer.cancellationReason || 'Order cancelled prior to completion.',
        timestamp: offer.cancelledAt,
        actorRole: 'SYSTEM',
      });
    }

    entries.sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));
    return entries;
  }

  private async classifyEntry(
    vo: any,
    actor: DeliveryHistoryActor
  ): Promise<{
    category: DeliveryHistoryCategory | null;
    shipment: ShipmentRecord | null;
    offer: DispatchOfferRecord | null;
    isAssignedToPartner: boolean;
    assignedToOther: boolean;
    rejectionEntry: { partnerId: string; rejectedAt: string; reason?: string } | null;
  }> {
    const shipment =
      fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
    const voStatus = String(vo.status || '').toUpperCase();
    const shipStatus = String(shipment?.status || '').toUpperCase();

    let offer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);
    if (
      ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus) &&
      !shipment?.partnerId &&
      offer
    ) {
      offer = await deliveryDispatchOfferService.refreshExpiryIfElapsed(offer);
    }

    const isAssignedToPartner =
      actor.role === 'ADMIN' ? Boolean(shipment?.partnerId) : shipment?.partnerId === actor.id;
    const assignedToOther =
      actor.role === 'DELIVERY_PARTNER' &&
      Boolean(shipment?.partnerId && shipment.partnerId !== actor.id);
    const rejectionEntry =
      offer?.rejectedBy?.find((r) => r.partnerId === actor.id) || null;
    const wasNotifiedOrRelated =
      isAssignedToPartner ||
      Boolean(rejectionEntry) ||
      offer?.assignedPartnerId === actor.id ||
      Boolean(offer?.eligiblePartnerIdsNotified?.includes(actor.id));

    const isCancelledOrder =
      voStatus === 'CANCELLED' ||
      voStatus === 'REJECTED' ||
      shipStatus === 'CANCELLED' ||
      offer?.status === 'CANCELLED';

    let category: DeliveryHistoryCategory | null = null;

    if (isAssignedToPartner) {
      if (isCancelledOrder) {
        category = 'CANCELLED';
      } else if (
        COMPLETED_SHIPMENT_STATUSES.has(shipStatus) ||
        voStatus === 'DELIVERED'
      ) {
        category = 'COMPLETED';
      } else if (
        FAILED_SHIPMENT_STATUSES.has(shipStatus) ||
        voStatus === 'FAILED_ATTEMPT'
      ) {
        category = 'FAILED';
      } else if (!ACTIVE_SHIPMENT_STATUSES.has(shipStatus)) {
        category = null;
      }
    } else if (rejectionEntry) {
      category = 'REJECTED';
    } else if (assignedToOther) {
      category = null;
    } else if (wasNotifiedOrRelated && isCancelledOrder) {
      category = 'CANCELLED';
    } else if (
      offer &&
      (offer.status === 'EXPIRED' ||
        (offer.expiresAt && Date.now() > Date.parse(offer.expiresAt))) &&
      (wasNotifiedOrRelated || ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus))
    ) {
      category = 'EXPIRED';
    }

    return {
      category,
      shipment,
      offer,
      isAssignedToPartner,
      assignedToOther,
      rejectionEntry,
    };
  }

  private buildHistoryRecord(
    vo: any,
    classification: {
      category: DeliveryHistoryCategory;
      shipment: ShipmentRecord | null;
      offer: DispatchOfferRecord | null;
      isAssignedToPartner: boolean;
      rejectionEntry: { partnerId: string; rejectedAt: string; reason?: string } | null;
    },
    actor: DeliveryHistoryActor,
    siblingSplitCount: number,
    includeDetail: boolean
  ) {
    const { category, shipment, offer, isAssignedToPartner, rejectionEntry } = classification;
    const master = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber) as any;
    const vendor = vendorRecords.get(vo.vendorId) as any;
    const vendorName =
      vo.vendorName ||
      vendor?.storeName ||
      vendor?.businessInfo?.businessName ||
      'Verified Supplier';

    const deliveryAddrRaw = master?.deliveryAddress || vo.deliveryAddress || {};
    let pickupCtx: {
      warehouse: any | null;
      pickupWarehouseId: string;
      pickupWarehouseName: string;
      pickupAddress: string;
    };
    try {
      pickupCtx = fulfilmentLifecycleService.resolveVendorPickupWarehouse(
        vo.vendorId,
        vo.pickupWarehouseId || shipment?.pickupWarehouseId
      );
    } catch {
      const preferredWhId = vo.pickupWarehouseId || shipment?.pickupWarehouseId;
      const wh =
        vendorWarehouses.find((w: any) => w.id === preferredWhId) ||
        vendorWarehouses.find((w: any) => w.vendorId === vo.vendorId) ||
        null;
      pickupCtx = {
        warehouse: wh,
        pickupWarehouseId: preferredWhId || wh?.id || 'wh-default',
        pickupWarehouseName:
          wh?.warehouseName ||
          shipment?.pickupWarehouseName ||
          vo.pickupWarehouseName ||
          'Vendor Warehouse',
        pickupAddress:
          shipment?.pickupAddress ||
          vo.pickupAddressSnapshot ||
          vo.pickupLocation?.address ||
          '',
      };
    }
    const vendorWh = pickupCtx.warehouse as any;
    const effectivePickupAddr = vendorWh
      ? pickupCtx.pickupAddress
      : shipment?.pickupAddress ||
        vo.pickupAddressSnapshot ||
        vo.pickupLocation?.address ||
        pickupCtx.pickupAddress;
    const effectiveWhName = vendorWh
      ? pickupCtx.pickupWarehouseName
      : shipment?.pickupWarehouseName ||
        vo.pickupWarehouseName ||
        vo.pickupLocation?.warehouseName ||
        pickupCtx.pickupWarehouseName;

    const totalWeightKg = Math.round(this.computeOrderWeightKg(vo, shipment) * 10) / 10;
    const items = Array.isArray(vo.items)
      ? vo.items.map((it: any) => ({
          productId: it.productId,
          sku: it.sku || '',
          name: it.name || 'Construction Material',
          brand: it.brand || null,
          unit: it.unit || 'Unit',
          quantity: Number(it.quantity || 1),
          variantName: it.variantName || null,
        }))
      : [];
    const totalQuantity = items.reduce((sum: number, it: any) => sum + Number(it.quantity || 0), 0);

    const timeline = this.buildMergedTimeline(
      vo,
      shipment,
      offer,
      actor.id,
      isAssignedToPartner
    );
    const latestTimelineTs =
      timeline.length > 0 ? timeline[timeline.length - 1].timestamp : null;

    const linkedTickets = (dbStore.tickets || []).filter(
      (t: any) =>
        t.tenantId === actor.tenantId &&
        t.vendorOrderId === vo.id &&
        (!t.partnerId || t.partnerId === actor.id)
    ) as any[];
    const failedTicket = linkedTickets.find((t: any) => t.category === 'DELIVERY') as any;

    const cancellation =
      category === 'CANCELLED' ? resolveCancelAttribution(vo, master, offer) : null;

    const failure =
      category === 'FAILED'
        ? {
            category: failedTicket?.deliveryIssueCategory || null,
            categoryLabel: failedTicket?.deliveryIssueCategory
              ? String(failedTicket.deliveryIssueCategory).replace(/_/g, ' ')
              : 'Delivery Exception',
            reason:
              (vo as any).failedDeliveryReason ||
              failedTicket?.description ||
              shipment?.delayReason ||
              'Delivery attempt could not be completed.',
            failedAt:
              (vo as any).failedDeliveryAt ||
              failedTicket?.createdAt ||
              latestTimelineTs ||
              shipment?.updatedAt ||
              vo.updatedAt ||
              null,
            ticketNumber: failedTicket?.ticketNumber || null,
            attachmentsCount: Array.isArray(failedTicket?.attachments)
              ? failedTicket.attachments.length
              : 0,
          }
        : null;

    const rejection =
      category === 'REJECTED' && rejectionEntry
        ? {
            rejectedAt: rejectionEntry.rejectedAt,
            reason: rejectionEntry.reason || 'Partner declined dispatch request.',
          }
        : null;

    const expiry =
      category === 'EXPIRED'
        ? {
            offeredAt: offer?.offeredAt || null,
            expiresAt: offer?.expiresAt || null,
            expiredAt: offer?.expiredAt || offer?.expiresAt || null,
          }
        : null;

    let eventTimestamp =
      vo.updatedAt || vo.createdAt || new Date(0).toISOString();
    if (category === 'COMPLETED') {
      eventTimestamp =
        shipment?.deliveredAt ||
        vo.deliveredAt ||
        latestTimelineTs ||
        shipment?.updatedAt ||
        vo.updatedAt ||
        vo.createdAt;
    } else if (category === 'FAILED') {
      eventTimestamp =
        failure?.failedAt ||
        latestTimelineTs ||
        shipment?.updatedAt ||
        vo.updatedAt ||
        vo.createdAt;
    } else if (category === 'CANCELLED') {
      eventTimestamp =
        cancellation?.cancelledAt ||
        latestTimelineTs ||
        shipment?.updatedAt ||
        vo.updatedAt ||
        vo.createdAt;
    } else if (category === 'REJECTED') {
      eventTimestamp =
        rejection?.rejectedAt || latestTimelineTs || vo.updatedAt || vo.createdAt;
    } else if (category === 'EXPIRED') {
      eventTimestamp =
        expiry?.expiredAt || latestTimelineTs || vo.updatedAt || vo.createdAt;
    }

    const pickupLat =
      typeof vendorWh?.latitude === 'number' && Number.isFinite(vendorWh.latitude)
        ? vendorWh.latitude
        : typeof vo.pickupLocation?.latitude === 'number' &&
            Number.isFinite(vo.pickupLocation.latitude)
          ? vo.pickupLocation.latitude
          : null;
    const pickupLng =
      typeof vendorWh?.longitude === 'number' && Number.isFinite(vendorWh.longitude)
        ? vendorWh.longitude
        : typeof vo.pickupLocation?.longitude === 'number' &&
            Number.isFinite(vo.pickupLocation.longitude)
          ? vo.pickupLocation.longitude
          : null;

    const deliveryLat =
      isAssignedToPartner &&
      typeof deliveryAddrRaw?.latitude === 'number' &&
      Number.isFinite(deliveryAddrRaw.latitude)
        ? deliveryAddrRaw.latitude
        : null;
    const deliveryLng =
      isAssignedToPartner &&
      typeof deliveryAddrRaw?.longitude === 'number' &&
      Number.isFinite(deliveryAddrRaw.longitude)
        ? deliveryAddrRaw.longitude
        : null;

    const customerPhoneRaw =
      deliveryAddrRaw?.mobile || master?.customerPhone || vo.customerPhone || null;

    const pickupIssues = isAssignedToPartner
      ? deliveryPickupService.listIssuesForVendorOrder(vo.id, actor.id)
      : [];

    const basePayload: Record<string, any> = {
      id: vo.id,
      vendorOrderId: vo.id,
      shipmentId: shipment?.id || null,
      orderNumber: vo.orderNumber,
      parentOrderId: vo.customerOrderId || master?.id || vo.orderNumber,
      vendorId: vo.vendorId,
      vendorName,
      historyCategory: category,
      orderStatus: vo.status,
      shipmentStatus: shipment?.status || null,
      eventTimestamp,
      isReadOnly: true,
      isMultiVendorSplit: siblingSplitCount > 1,
      splitLabel: siblingSplitCount > 1 ? `Vendor Split • ${vendorName}` : null,
      productSummary: items
        .slice(0, 3)
        .map((it: any) => `${it.name} x${it.quantity}`)
        .join(', '),
      itemCount: items.length,
      totalQuantity,
      packageCount:
        vo.packingDetails?.packageCount ?? shipment?.packageCount ?? items.length,
      totalWeightKg: totalWeightKg > 0 ? totalWeightKg : null,
      pickup: {
        warehouseId: pickupCtx.pickupWarehouseId,
        warehouseName: effectiveWhName,
        area: summarizeArea(effectivePickupAddr),
        address: isAssignedToPartner
          ? effectivePickupAddr
          : summarizeArea(effectivePickupAddr),
        latitude: isAssignedToPartner ? pickupLat : null,
        longitude: isAssignedToPartner ? pickupLng : null,
        arrivedAtPickupAt: isAssignedToPartner
          ? (shipment as any)?.arrivedAtPickupAt || null
          : null,
        pickedUpAt: isAssignedToPartner
          ? shipment?.dispatchedAt || vo.pickedUpAt || null
          : null,
      },
      delivery: {
        area: summarizeArea(deliveryAddrRaw),
        address: isAssignedToPartner
          ? formatAddress(deliveryAddrRaw) ||
            shipment?.siteAddress ||
            summarizeArea(deliveryAddrRaw)
          : summarizeArea(deliveryAddrRaw),
        latitude: deliveryLat,
        longitude: deliveryLng,
        recipientName: isAssignedToPartner
          ? shipment?.recipientName ||
            deliveryAddrRaw?.recipientName ||
            master?.customerName ||
            null
          : null,
        maskedPhone: isAssignedToPartner ? maskPhone(customerPhoneRaw) : null,
        outForDeliveryAt: isAssignedToPartner
          ? (vo as any)?.outForDeliveryAt || null
          : null,
        deliveredAt: isAssignedToPartner
          ? shipment?.deliveredAt || vo.deliveredAt || null
          : null,
      },
      // Security: deliveryOtp MUST NEVER be serialized in history payloads.
      pod: isAssignedToPartner
        ? {
            otpRequired: Boolean(shipment?.deliveryOtp || (shipment as any)?.deliveryOtpVerifiedAt),
            otpVerified: Boolean((shipment as any)?.deliveryOtpVerifiedAt),
            otpVerifiedAt: (shipment as any)?.deliveryOtpVerifiedAt || null,
            proofOfDeliveryUrl: shipment?.proofOfDeliveryUrl || null,
            hasSignature: Boolean(shipment?.recipientSignature),
            deliveryRemarks: shipment?.deliveryRemarks || null,
          }
        : null,
      cancellation,
      failure,
      rejection,
      expiry,
      metrics: {
        distanceKm: null,
        estimatedMinutes: null,
        partnerEarning: null,
        partnerEarningConfigured: false,
        unavailableReason:
          'Earnings & settlement ledger will be enabled in Phase 11.',
      },
    };

    if (!includeDetail) {
      return basePayload;
    }

    return {
      ...basePayload,
      items,
      packing: {
        packageCount:
          vo.packingDetails?.packageCount ?? shipment?.packageCount ?? items.length,
        bagCount: vo.packingDetails?.bagCount ?? null,
        boxCount: vo.packingDetails?.boxCount ?? null,
        bundleCount: vo.packingDetails?.bundleCount ?? null,
        pieceCount: vo.packingDetails?.pieceCount ?? null,
        palletCount: vo.packingDetails?.palletCount ?? null,
        totalWeightKg: totalWeightKg > 0 ? totalWeightKg : null,
        dimensions: vo.packingDetails?.dimensions || null,
        fragileHandling: Boolean(vo.packingDetails?.fragileHandling),
        loadingRequirements: vo.packingDetails?.loadingRequirements || null,
        notes: vo.packingDetails?.notes || null,
      },
      timeline,
      pickupIssues,
      tickets: linkedTickets.map((t: any) => ({
        id: t.id,
        ticketNumber: t.ticketNumber,
        category: t.category,
        deliveryIssueCategory: t.deliveryIssueCategory || null,
        subject: t.subject,
        description: t.description,
        status: t.status,
        createdAt: t.createdAt,
      })),
    };
  }

  async listHistory(actor: DeliveryHistoryActor, query: DeliveryHistoryQuery) {
    const rawStatus = String(query.status || 'ALL').trim().toUpperCase() || 'ALL';
    if (!VALID_STATUS_FILTERS.has(rawStatus)) {
      throw new BadRequestException(
        `Unsupported history status filter "${query.status}". Allowed: ALL, COMPLETED, CANCELLED, FAILED, REJECTED, EXPIRED.`
      );
    }

    const search = String(query.search || '').trim();
    const searchLower = search.toLowerCase();
    const fromMs = parseBoundaryDate(query.from, false);
    const toMs = parseBoundaryDate(query.to, true);
    if (fromMs !== null && toMs !== null && fromMs > toMs) {
      throw new BadRequestException('The "from" date filter cannot be after the "to" date filter.');
    }

    const rawSort = String(query.sort || 'newest').trim().toLowerCase();
    const sort: 'newest' | 'oldest' = rawSort === 'oldest' ? 'oldest' : 'newest';
    const pageNum = Math.max(1, Number.parseInt(String(query.page ?? '1'), 10) || 1);
    const limitNum = Math.min(
      50,
      Math.max(1, Number.parseInt(String(query.limit ?? '15'), 10) || 15)
    );

    const tenantVos = vendorOrders.filter(
      (vo: any) => (vo.tenantId || DEFAULT_TENANT_ID) === actor.tenantId
    );
    const splitCountsByOrder = new Map<string, number>();
    for (const vo of tenantVos) {
      splitCountsByOrder.set(
        vo.orderNumber,
        (splitCountsByOrder.get(vo.orderNumber) || 0) + 1
      );
    }

    const allRecords: Array<Record<string, any>> = [];
    for (const vo of tenantVos) {
      const cls = await this.classifyEntry(vo, actor);
      if (!cls.category) continue;
      allRecords.push(
        this.buildHistoryRecord(
          vo,
          {
            category: cls.category,
            shipment: cls.shipment,
            offer: cls.offer,
            isAssignedToPartner: cls.isAssignedToPartner,
            rejectionEntry: cls.rejectionEntry,
          },
          actor,
          splitCountsByOrder.get(vo.orderNumber) || 1,
          false
        )
      );
    }

    // Search + date boundary filter applied before category counts so counts reflect current search/date window.
    const scopedBySearchAndDate = allRecords.filter((item) => {
      if (fromMs !== null || toMs !== null) {
        const tsMs = Date.parse(String(item.eventTimestamp || ''));
        if (!Number.isFinite(tsMs)) return false;
        if (fromMs !== null && tsMs < fromMs) return false;
        if (toMs !== null && tsMs > toMs) return false;
      }

      if (searchLower.length > 0) {
        const haystack = [
          item.orderNumber,
          item.vendorOrderId,
          item.shipmentId,
          item.vendorName,
          item.pickup?.warehouseName,
          item.delivery?.area,
          item.delivery?.recipientName,
          item.productSummary,
          item.cancellation?.reason,
          item.failure?.reason,
          item.rejection?.reason,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();
        if (!haystack.includes(searchLower)) return false;
      }
      return true;
    });

    const counts = {
      all: scopedBySearchAndDate.length,
      completed: 0,
      cancelled: 0,
      failed: 0,
      rejected: 0,
      expired: 0,
    };
    for (const r of scopedBySearchAndDate) {
      const cat = r.historyCategory as DeliveryHistoryCategory;
      if (cat === 'COMPLETED') counts.completed += 1;
      else if (cat === 'CANCELLED') counts.cancelled += 1;
      else if (cat === 'FAILED') counts.failed += 1;
      else if (cat === 'REJECTED') counts.rejected += 1;
      else if (cat === 'EXPIRED') counts.expired += 1;
    }

    const filtered =
      rawStatus === 'ALL'
        ? scopedBySearchAndDate
        : scopedBySearchAndDate.filter((r) => r.historyCategory === rawStatus);

    filtered.sort((a, b) => {
      const aMs = Date.parse(String(a.eventTimestamp || '')) || 0;
      const bMs = Date.parse(String(b.eventTimestamp || '')) || 0;
      return sort === 'oldest' ? aMs - bMs : bMs - aMs;
    });

    const totalItems = filtered.length;
    const totalPages = Math.max(1, Math.ceil(totalItems / limitNum));
    const safePage = Math.min(pageNum, totalPages);
    const offset = totalItems === 0 ? 0 : (safePage - 1) * limitNum;
    const items = filtered.slice(offset, offset + limitNum);

    return {
      success: true,
      items,
      counts,
      pagination: {
        page: safePage,
        limit: limitNum,
        totalItems,
        totalPages: totalItems === 0 ? 0 : totalPages,
        hasNextPage: totalItems > 0 && safePage < totalPages,
        hasPreviousPage: totalItems > 0 && safePage > 1,
      },
      filters: {
        status: rawStatus,
        search,
        from: query.from?.trim() || null,
        to: query.to?.trim() || null,
        sort,
      },
      meta: {
        earningsConfigured: false,
        distanceConfigured: false,
        syncedAt: new Date().toISOString(),
      },
    };
  }

  async getHistoryDetail(actor: DeliveryHistoryActor, id: string) {
    const cleanId = String(id || '').trim();
    if (!cleanId) {
      throw new BadRequestException('History delivery ID is required.');
    }

    let vo = vendorOrders.find(
      (o: any) =>
        (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId &&
        o.id === cleanId
    );
    if (!vo) {
      const shipmentMatch = (dbStore.shipments || []).find(
        (s) =>
          (s.tenantId || DEFAULT_TENANT_ID) === actor.tenantId &&
          s.id === cleanId
      );
      if (shipmentMatch) {
        vo = vendorOrders.find(
          (o: any) =>
            (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId &&
            o.id === shipmentMatch.vendorOrderId
        );
      }
    }

    if (!vo) {
      throw new NotFoundException(`Delivery history record ${cleanId} was not found.`);
    }

    const cls = await this.classifyEntry(vo, actor);

    if (
      actor.role === 'DELIVERY_PARTNER' &&
      cls.assignedToOther &&
      !cls.rejectionEntry
    ) {
      throw new ForbiddenException(
        'This delivery assignment belongs to another delivery partner.'
      );
    }

    if (!cls.category) {
      const shipStatus = String(cls.shipment?.status || '').toUpperCase();
      if (ACTIVE_SHIPMENT_STATUSES.has(shipStatus)) {
        throw new NotFoundException(
          `Delivery ${vo.id} is still active (${shipStatus}) and has not moved to Delivery History.`
        );
      }
      throw new NotFoundException(
        `Delivery history record ${cleanId} is not available for your account.`
      );
    }

    const siblingCount = vendorOrders.filter(
      (o: any) =>
        (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId &&
        o.orderNumber === vo!.orderNumber
    ).length;

    return {
      success: true,
      data: this.buildHistoryRecord(
        vo,
        {
          category: cls.category,
          shipment: cls.shipment,
          offer: cls.offer,
          isAssignedToPartner: cls.isAssignedToPartner,
          rejectionEntry: cls.rejectionEntry,
        },
        actor,
        siblingCount,
        true
      ),
    };
  }
}

export const deliveryHistoryService = new DeliveryHistoryService();
