import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  HttpException,
  HttpStatus,
} from '@nestjs/common';
import { ShipmentRecord } from '@buildora/types';
import {
  PlatformShipmentModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { fulfilmentLifecycleService } from '../../orders/services/fulfilment-lifecycle.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { DEFAULT_TENANT_ID, vendorOrders } from '../../vendors/controllers/vendor.controller';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService,
} from './delivery-partner-persistence.service';

export const ELIGIBLE_TRACKING_SHIPMENT_STATUSES = new Set<string>([
  'ASSIGNED',
  'PICKED_UP',
  'DISPATCHED',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
]);

export const CUSTOMER_VISIBLE_TRACKING_STATUSES = new Set<string>([
  'PICKED_UP',
  'DISPATCHED',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
]);

const MIN_PING_INTERVAL_MS = 2000;

export interface PartnerLocationPingInput {
  lat?: number;
  lng?: number;
  accuracyMeters?: number;
  heading?: number;
  speedMps?: number;
  recordedAt?: string;
  activeOrderId?: string;
  vendorOrderId?: string;
  checkpointLabel?: string;
}

class DeliveryLocationService {
  private readonly lastAcceptedPingMsByPartner = new Map<string, number>();

  private assertPartnerEligibleForTracking(partner: DeliveryPartnerProfileRecord) {
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException(
        partner.suspensionReason
          ? `Account suspended: ${partner.suspensionReason}`
          : 'Suspended delivery partners cannot share location updates.'
      );
    }
    if (partner.status === 'INACTIVE') {
      throw new ForbiddenException('Inactive accounts cannot share live location.');
    }
    const statusOk = partner.status === 'APPROVED' || partner.status === 'ACTIVE';
    const kycOk = partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';
    if (!statusOk || !kycOk) {
      throw new ForbiddenException(
        'KYC approval is required before live GPS tracking.'
      );
    }
    if (partner.availabilityStatus === 'OFFLINE') {
      throw new ConflictException(
        'Partner is Offline. Switch to Online with an active assignment before sending live GPS updates.'
      );
    }
  }

  resolveActiveOwnedShipment(
    partnerId: string,
    tenantId: string,
    requestedVoId?: string,
    requestedOrderId?: string
  ): { shipment: ShipmentRecord; vo: any } | null {
    const cleanVoId = requestedVoId?.trim();
    const cleanOrdId = requestedOrderId?.trim();

    if (cleanVoId || cleanOrdId) {
      const vo = vendorOrders.find(
        (v) =>
          (v.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          (cleanVoId
            ? v.id === cleanVoId
            : v.id === cleanOrdId || v.orderNumber === cleanOrdId)
      );
      if (!vo) {
        throw new ForbiddenException(
          'Requested assignment was not found or is not accessible.'
        );
      }
      const shipment =
        fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
      if (!shipment || shipment.partnerId !== partnerId) {
        throw new ForbiddenException(
          'Unauthorized: you can only share live GPS for your own active assignment.'
        );
      }
      const st = String(shipment.status || '').toUpperCase();
      if (!ELIGIBLE_TRACKING_SHIPMENT_STATUSES.has(st)) {
        throw new ConflictException(
          `Tracking is not active for shipment in status "${st}".`
        );
      }
      return { shipment, vo };
    }

    const shipment = (dbStore.shipments || []).find(
      (s) =>
        (s.tenantId || DEFAULT_TENANT_ID) === tenantId &&
        s.partnerId === partnerId &&
        ELIGIBLE_TRACKING_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    );
    if (!shipment) return null;
    const vo = vendorOrders.find((v) => v.id === shipment.vendorOrderId) || null;
    if (!vo) return null;
    return { shipment, vo };
  }

  validateCoordinates(latRaw: unknown, lngRaw: unknown): { lat: number; lng: number } {
    const lat = Number(latRaw);
    const lng = Number(lngRaw);
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
      throw new BadRequestException('Valid numeric latitude and longitude are required.');
    }
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      throw new BadRequestException('Coordinates are outside valid WGS84 latitude/longitude bounds.');
    }
    if (Math.abs(lat) < 0.0001 && Math.abs(lng) < 0.0001) {
      throw new BadRequestException('Invalid zero coordinates rejected.');
    }
    return {
      lat: Math.round(lat * 1_000_000) / 1_000_000,
      lng: Math.round(lng * 1_000_000) / 1_000_000,
    };
  }

  getActiveTrackingState(partner: DeliveryPartnerProfileRecord) {
    const statusOk = partner.status === 'APPROVED' || partner.status === 'ACTIVE';
    const kycOk = partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';
    if (!statusOk || !kycOk || partner.status === 'SUSPENDED') {
      return {
        trackingAuthorized: false,
        reason: 'Account is not approved for operational tracking.',
        activeAssignment: null,
        liveLocation: null,
      };
    }

    const active = this.resolveActiveOwnedShipment(partner.id, partner.tenantId);
    if (!active || partner.availabilityStatus === 'OFFLINE') {
      return {
        trackingAuthorized: false,
        reason: !active
          ? 'No active delivery assignment requires GPS sharing.'
          : 'Partner availability is Offline.',
        activeAssignment: null,
        liveLocation: null,
      };
    }

    const { shipment, vo } = active;
    const coords = (shipment as any).lastKnownCoordinates;
    return {
      trackingAuthorized: true,
      reason: null,
      activeAssignment: {
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        shipmentId: shipment.id,
        shipmentStatus: shipment.status,
      },
      liveLocation:
        coords && typeof coords.latitude === 'number' && typeof coords.longitude === 'number'
          ? {
              latitude: coords.latitude,
              longitude: coords.longitude,
              accuracyMeters: coords.accuracyMeters ?? null,
              heading: coords.heading ?? null,
              speedMps: coords.speedMps ?? null,
              recordedAt: coords.recordedAt || shipment.lastLocationUpdatedAt || null,
              serverReceivedAt: coords.serverReceivedAt || shipment.lastLocationUpdatedAt || null,
            }
          : null,
    };
  }

  async updatePartnerLocation(
    partner: DeliveryPartnerProfileRecord,
    payload: PartnerLocationPingInput,
    options?: { bypassRateLimit?: boolean }
  ) {
    this.assertPartnerEligibleForTracking(partner);
    const active = this.resolveActiveOwnedShipment(
      partner.id,
      partner.tenantId,
      payload.vendorOrderId,
      payload.activeOrderId
    );
    if (!active) {
      throw new ConflictException(
        'Live GPS tracking requires an active delivery assignment.'
      );
    }

    const { lat, lng } = this.validateCoordinates(payload.lat, payload.lng);

    if (
      payload.accuracyMeters !== undefined &&
      (!Number.isFinite(Number(payload.accuracyMeters)) ||
        Number(payload.accuracyMeters) < 0)
    ) {
      throw new BadRequestException('GPS accuracyMeters must be non-negative.');
    }
    if (
      payload.speedMps !== undefined &&
      (!Number.isFinite(Number(payload.speedMps)) || Number(payload.speedMps) < 0)
    ) {
      throw new BadRequestException('GPS speedMps must be non-negative.');
    }

    const nowMs = Date.now();
    if (!options?.bypassRateLimit) {
      const prevPingMs = this.lastAcceptedPingMsByPartner.get(partner.id) || 0;
      if (nowMs - prevPingMs < MIN_PING_INTERVAL_MS) {
        throw new HttpException(
          'Location updates are arriving too frequently. Wait before sending the next GPS ping.',
          HttpStatus.TOO_MANY_REQUESTS
        );
      }
    }

    const parsedRecordedMs = payload.recordedAt
      ? Date.parse(payload.recordedAt)
      : nowMs;
    if (payload.recordedAt && !Number.isFinite(parsedRecordedMs)) {
      throw new BadRequestException('Invalid recordedAt timestamp.');
    }
    const effectiveRecordedIso = new Date(
      Math.min(parsedRecordedMs, nowMs + 60_000)
    ).toISOString();

    const { shipment, vo } = active;
    const prevUpdatedMs = shipment.lastLocationUpdatedAt
      ? Date.parse(shipment.lastLocationUpdatedAt)
      : 0;
    if (
      Number.isFinite(prevUpdatedMs) &&
      prevUpdatedMs > 0 &&
      Date.parse(effectiveRecordedIso) < prevUpdatedMs
    ) {
      return {
        accepted: false,
        reason: 'STALE_TIMESTAMP',
        shipmentId: shipment.id,
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        lastLocationUpdatedAt: shipment.lastLocationUpdatedAt,
      };
    }

    const nowIso = new Date(nowMs).toISOString();
    const coordRecord = {
      latitude: lat,
      longitude: lng,
      accuracyMeters:
        payload.accuracyMeters !== undefined
          ? Math.round(Number(payload.accuracyMeters) * 10) / 10
          : null,
      heading:
        payload.heading !== undefined && Number.isFinite(Number(payload.heading))
          ? Math.round(Number(payload.heading) * 10) / 10
          : null,
      speedMps:
        payload.speedMps !== undefined && Number.isFinite(Number(payload.speedMps))
          ? Math.round(Number(payload.speedMps) * 10) / 10
          : null,
      recordedAt: effectiveRecordedIso,
      serverReceivedAt: nowIso,
    };

    (shipment as any).lastKnownCoordinates = coordRecord;
    shipment.lastLocationUpdatedAt = effectiveRecordedIso;
    if (payload.checkpointLabel?.trim()) {
      shipment.lastKnownLocation = payload.checkpointLabel.trim();
    }
    shipment.updatedAt = nowIso;
    this.lastAcceptedPingMsByPartner.set(partner.id, nowMs);

    await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
    await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      lastLocation: coordRecord,
    } as any);

    const shipStatus = String(shipment.status || '').toUpperCase();
    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === vo.orderNumber
    ) as any;

    const adminAndPartnerPayload = {
      partnerId: partner.id,
      partnerName: partner.fullName,
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      shipmentId: shipment.id,
      shipmentStatus: shipStatus,
      coordinates: {
        latitude: lat,
        longitude: lng,
        accuracyMeters: coordRecord.accuracyMeters,
        heading: coordRecord.heading,
        speedMps: coordRecord.speedMps,
      },
      recordedAt: effectiveRecordedIso,
      serverReceivedAt: nowIso,
    };

    realtimeBus.emitToDeliveryPartner(
      partner.id,
      'delivery.location.updated',
      adminAndPartnerPayload,
      partner.tenantId
    );
    realtimeBus.emitToAdmin(
      'delivery.location.updated',
      adminAndPartnerPayload,
      partner.tenantId
    );

    // Privacy gate: emit live GPS to Customer ONLY after pickup is completed.
    if (
      masterOrder?.customerId &&
      CUSTOMER_VISIBLE_TRACKING_STATUSES.has(shipStatus)
    ) {
      realtimeBus.emitToCustomer(
        masterOrder.customerId,
        'delivery.location.updated',
        {
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          shipmentId: shipment.id,
          shipmentStatus: shipStatus,
          liveCoordinates: { latitude: lat, longitude: lng },
          lastLocationUpdatedAt: effectiveRecordedIso,
          isLiveLocationStale: false,
        },
        partner.tenantId
      );
    }

    return {
      accepted: true,
      shipmentId: shipment.id,
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      shipmentStatus: shipStatus,
      liveLocation: coordRecord,
    };
  }

  async stopTrackingForAssignment(
    partnerId: string,
    tenantId: string,
    options?: {
      vendorOrderId?: string;
      orderNumber?: string;
      reason?: string;
    }
  ) {
    let shipment: ShipmentRecord | undefined;
    if (options?.vendorOrderId) {
      shipment = (dbStore.shipments || []).find(
        (s) =>
          (s.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          s.partnerId === partnerId &&
          s.vendorOrderId === options.vendorOrderId
      );
    } else {
      shipment = (dbStore.shipments || []).find(
        (s) =>
          (s.tenantId || DEFAULT_TENANT_ID) === tenantId &&
          s.partnerId === partnerId
      );
    }

    if (shipment) {
      delete (shipment as any).lastKnownCoordinates;
      shipment.updatedAt = new Date().toISOString();
      await platformPersistenceService.upsert(PlatformShipmentModel, shipment);
    }

    this.lastAcceptedPingMsByPartner.delete(partnerId);
    await deliveryPartnerPersistenceService.updatePartner(partnerId, {
      lastLocation: null,
    } as any);

    const orderNum = options?.orderNumber || shipment?.orderNumber || null;
    const masterOrder = orderNum
      ? (dbStore.orders.find((o) => o.orderNumber === orderNum) as any)
      : null;

    const payload = {
      partnerId,
      vendorOrderId: options?.vendorOrderId || shipment?.vendorOrderId || null,
      orderNumber: orderNum,
      shipmentId: shipment?.id || null,
      reason: options?.reason || 'TRACKING_STOPPED',
    };

    realtimeBus.emitToDeliveryPartner(
      partnerId,
      'delivery.tracking.stopped',
      payload,
      tenantId
    );
    realtimeBus.emitToAdmin('delivery.tracking.stopped', payload, tenantId);
    if (masterOrder?.customerId) {
      realtimeBus.emitToCustomer(
        masterOrder.customerId,
        'delivery.tracking.stopped',
        payload,
        tenantId
      );
    }

    return { stopped: true, ...payload };
  }

  listAdminLiveDeliveries(tenantId: string) {
    const results: any[] = [];
    for (const s of dbStore.shipments || []) {
      if ((s.tenantId || DEFAULT_TENANT_ID) !== tenantId) continue;
      if (!s.partnerId) continue;
      const st = String(s.status || '').toUpperCase();
      if (!ELIGIBLE_TRACKING_SHIPMENT_STATUSES.has(st)) continue;

      const partner =
        deliveryPartnerPersistenceService.getCachedById(s.partnerId) ||
        companyAdminDataService.deliveryPartners.get(s.partnerId);
      const vo = vendorOrders.find((v) => v.id === s.vendorOrderId) as any;
      const coords = (s as any).lastKnownCoordinates;

      results.push({
        shipmentId: s.id,
        orderNumber: s.orderNumber,
        vendorOrderId: s.vendorOrderId,
        vendorName: vo?.vendorName || null,
        shipmentStatus: st,
        partnerId: s.partnerId,
        partnerName:
          (partner as any)?.fullName ||
          (partner as any)?.name ||
          s.partnerName ||
          s.driverName ||
          'Assigned Partner',
        vehicleType: s.vehicleType || (partner as any)?.vehicleDetails?.vehicleLabel || null,
        vehicleNumber:
          s.vehicleNumber ||
          (partner as any)?.vehicleDetails?.registrationNumber ||
          null,
        pickupAddress: s.pickupAddress || vo?.pickupAddressSnapshot || null,
        destinationAddress: s.siteAddress || null,
        liveCoordinates:
          coords && typeof coords.latitude === 'number'
            ? {
                latitude: coords.latitude,
                longitude: coords.longitude,
                accuracyMeters: coords.accuracyMeters ?? null,
                speedMps: coords.speedMps ?? null,
              }
            : null,
        lastLocationUpdatedAt: s.lastLocationUpdatedAt || null,
      });
    }
    return results;
  }

  resetPartnerRateLimitForTest(partnerId: string) {
    this.lastAcceptedPingMsByPartner.delete(partnerId);
  }
}

export const deliveryLocationService = new DeliveryLocationService();
