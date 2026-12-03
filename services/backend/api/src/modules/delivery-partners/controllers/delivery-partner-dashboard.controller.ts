import { ShipmentRecord } from '@buildora/types';
import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  NotFoundException,
  Patch
} from '@nestjs/common';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { deliveryDispatchOfferService } from '../../delivery/services/delivery-dispatch-offer.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { estimateItemWeightKg, fulfilmentLifecycleService } from '../../orders/services/fulfilment-lifecycle.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { DEFAULT_TENANT_ID, vendorOrders } from '../../vendors/controllers/vendor.controller';
import { DELIVERY_PARTNER_ROLE, requireDeliveryPartner } from '../delivery-partner-auth.util';
import { deliveryLocationService } from '../services/delivery-location.service';
import {
  DeliveryPartnerAvailabilityStatus,
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService
} from '../services/delivery-partner-persistence.service';

const ACTIVE_SHIPMENT_STATUSES = new Set<string>([
  'ASSIGNED',
  'PICKED_UP',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY'
]);

const COMPLETED_SHIPMENT_STATUSES = new Set<string>(['DELIVERED']);
const FAILED_SHIPMENT_STATUSES = new Set<string>(['FAILED_DELIVERY', 'RETURNED']);

function extractShipmentTimestamp(s: ShipmentRecord): string {
  const lastEventTs =
    Array.isArray(s.trackingEvents) && s.trackingEvents.length > 0
      ? s.trackingEvents[s.trackingEvents.length - 1]?.timestamp
      : undefined;
  return (
    s.deliveredAt ||
    s.dispatchedAt ||
    lastEventTs ||
    s.lastLocationUpdatedAt ||
    ''
  );
}

function summarizeArea(rawAddress?: string): string {
  const clean = String(rawAddress || '').trim();
  if (!clean) return 'Address on dispatch';
  const parts = clean
    .split(',')
    .map((p) => p.trim())
    .filter(Boolean);
  if (parts.length <= 2) return clean;
  return parts.slice(-2).join(', ');
}

@Controller('api/v1/delivery-partner')
export class DeliveryPartnerDashboardController {
  private async loadOwnedPartner(
    authHeader?: string,
    headerTenantId?: string
  ): Promise<DeliveryPartnerProfileRecord> {
    const actor = requireDeliveryPartner(authHeader);
    const partner = await deliveryPartnerPersistenceService.findById(actor.partnerId);
    if (!partner) {
      throw new NotFoundException('Delivery Partner account not found.');
    }
    const resolvedTenant = headerTenantId?.trim() || actor.tenantId;
    if (partner.tenantId !== actor.tenantId || partner.tenantId !== resolvedTenant) {
      throw new ForbiddenException('Tenant access mismatch.');
    }
    return partner;
  }

  private assertOperationalAccess(partner: DeliveryPartnerProfileRecord) {
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException(
        partner.suspensionReason
          ? `Your Delivery Partner account is suspended: ${partner.suspensionReason}`
          : 'Your Delivery Partner account is suspended.'
      );
    }
    if (partner.status === 'INACTIVE') {
      throw new ForbiddenException(
        'Your Delivery Partner account is inactive. Contact support to reactivate.'
      );
    }
    const statusApproved = partner.status === 'APPROVED' || partner.status === 'ACTIVE';
    const kycApproved = partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';
    if (!statusApproved || !kycApproved) {
      throw new ForbiddenException(
        'KYC verification and Admin approval are required before accessing the Dashboard.'
      );
    }
  }

  private getPartnerShipments(partner: DeliveryPartnerProfileRecord): ShipmentRecord[] {
    const byVendorOrder = new Map<string, ShipmentRecord>();
    for (const s of dbStore.shipments || []) {
      if ((s.tenantId || DEFAULT_TENANT_ID) !== partner.tenantId) continue;
      if (s.partnerId !== partner.id) continue;
      const key = s.vendorOrderId || s.id;
      byVendorOrder.set(key, s);
    }
    return Array.from(byVendorOrder.values());
  }

  private countActivePartnerDeliveries(partner: DeliveryPartnerProfileRecord): number {
    const partnerShipments = this.getPartnerShipments(partner);
    const activeShipmentOrderNumbers = new Set<string>();
    let activeCount = 0;

    for (const s of partnerShipments) {
      if (ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())) {
        activeCount += 1;
        if (s.orderNumber) activeShipmentOrderNumbers.add(s.orderNumber);
      }
    }

    for (const assign of companyAdminDataService.dispatchAssignments.values()) {
      if (assign.tenantId !== partner.tenantId) continue;
      if (assign.partnerId !== partner.id) continue;
      if (activeShipmentOrderNumbers.has(assign.orderId)) continue;
      if (['ASSIGNED', 'PICKED_UP', 'IN_TRANSIT'].includes(String(assign.status || '').toUpperCase())) {
        activeCount += 1;
      }
    }

    return activeCount;
  }

  private countAvailableEligibleOrders(partner: DeliveryPartnerProfileRecord): number {
    const maxWeightKg = partner.vehicleDetails?.maxWeightKg || 0;
    let count = 0;

    for (const vo of vendorOrders) {
      if ((vo.tenantId || DEFAULT_TENANT_ID) !== partner.tenantId) continue;
      const st = String(vo.status || '').toUpperCase();
      if (st !== 'READY_FOR_PICKUP' && st !== 'READY_FOR_DISPATCH') continue;

      const shipment = fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0];
      if (shipment?.partnerId) continue;

      const offer = deliveryDispatchOfferService.getCachedOffer(vo.id);
      if (offer) {
        if (offer.status === 'CANCELLED' || offer.status === 'EXPIRED' || offer.status === 'ASSIGNED') {
          continue;
        }
        if (offer.expiresAt && Date.now() > Date.parse(offer.expiresAt)) {
          continue;
        }
        if (offer.rejectedBy.some((r) => r.partnerId === partner.id)) {
          continue;
        }
      }

      const totalWeightKg =
        Number((vo as any).packingDetails?.totalWeightKg || 0) ||
        (Array.isArray(vo.items)
          ? vo.items.reduce((sum: number, item: any) => sum + estimateItemWeightKg(item), 0)
          : 0);

      if (maxWeightKg > 0 && totalWeightKg > maxWeightKg) continue;
      count += 1;
    }

    return count;
  }

  private buildDashboardResponse(partner: DeliveryPartnerProfileRecord) {
    const shipments = this.getPartnerShipments(partner);
    const activeShipments = shipments.filter((s) =>
      ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    );
    const completedShipments = shipments.filter((s) =>
      COMPLETED_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    );
    const failedShipments = shipments.filter((s) =>
      FAILED_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    );

    const activeCount = this.countActivePartnerDeliveries(partner);
    const completedCount = completedShipments.length;
    const failedCount = failedShipments.length;
    const closedCount = completedCount + failedCount;

    const todayIso = new Date().toISOString().slice(0, 10);
    const todayShipments = shipments.filter((s) => {
      const ts = extractShipmentTimestamp(s);
      return ts.startsWith(todayIso);
    });
    const todayActive = todayShipments.filter((s) =>
      ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    ).length;
    const todayCompleted = todayShipments.filter((s) =>
      COMPLETED_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    ).length;
    const todayFailed = todayShipments.filter((s) =>
      FAILED_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    ).length;

    const newAvailableCount = this.countAvailableEligibleOrders(partner);

    const rawAvail = partner.availabilityStatus || 'OFFLINE';
    const effectiveAvailability: DeliveryPartnerAvailabilityStatus =
      rawAvail === 'OFFLINE' ? 'OFFLINE' : activeCount > 0 ? 'BUSY' : 'ONLINE';
    const isOnline = effectiveAvailability !== 'OFFLINE';

    const hasVehicle = Boolean(
      partner.vehicleDetails?.vehicleType && partner.vehicleDetails?.registrationNumber
    );
    const canGoOnline =
      (partner.status === 'APPROVED' || partner.status === 'ACTIVE') &&
      (partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED') &&
      hasVehicle;
    const canGoOffline = isOnline ? activeCount === 0 : false;
    const blockedReason = !hasVehicle
      ? 'Vehicle details are incomplete.'
      : isOnline && activeCount > 0
        ? `Cannot go offline while ${activeCount} active delivery is in progress.`
        : null;

    const profilePhotoDoc = (partner.kycDocuments || []).find(
      (d) => d.docType === 'PROFILE_PHOTO'
    );

    const activeLead = activeShipments[0] || null;
    const activeDeliverySummary = activeLead
      ? {
          vendorOrderId: activeLead.vendorOrderId,
          orderNumber: activeLead.orderNumber,
          status: activeLead.status,
          pickupWarehouseName: activeLead.pickupWarehouseName || 'Vendor Pickup',
          pickupArea: summarizeArea(activeLead.pickupAddress),
          dropArea: summarizeArea(activeLead.siteAddress),
          packageCount: activeLead.packageCount ?? null,
          totalWeightKg: activeLead.totalWeightKg ?? null,
          updatedAt: extractShipmentTimestamp(activeLead) || null
        }
      : null;

    const recentActivity = [...shipments]
      .sort((a, b) =>
        extractShipmentTimestamp(b).localeCompare(extractShipmentTimestamp(a))
      )
      .slice(0, 8)
      .map((s) => ({
        shipmentId: s.id,
        vendorOrderId: s.vendorOrderId,
        orderNumber: s.orderNumber,
        status: s.status,
        pickupWarehouseName: s.pickupWarehouseName || 'Vendor Warehouse',
        dropArea: summarizeArea(s.siteAddress),
        packageCount: s.packageCount ?? null,
        totalWeightKg: s.totalWeightKg ?? null,
        updatedAt: extractShipmentTimestamp(s) || null
      }));

    const notifFeed = platformNotificationService.listForRecipient(
      partner.tenantId,
      'DELIVERY_PARTNER',
      partner.id,
      { limit: 5 }
    );
    const alerts = notifFeed.items.map((n) => ({
      id: n.id,
      type: n.type,
      title: n.title,
      message: n.message,
      severity: n.severity,
      read: Boolean(n.isRead ?? n.read),
      createdAt: n.createdAt
    }));

    return {
      partner: {
        id: partner.id,
        tenantId: partner.tenantId,
        fullName: partner.personalInfo?.fullName || partner.fullName,
        phone: partner.phone,
        city: partner.personalInfo?.city || partner.city,
        state: partner.personalInfo?.state || partner.state,
        pincode: partner.personalInfo?.pincode || partner.pincode,
        status: partner.status,
        kycStatus: partner.kycStatus,
        profilePhotoPath: profilePhotoDoc
          ? `/delivery-partner/kyc/documents/${encodeURIComponent(profilePhotoDoc.id)}/file`
          : null,
        vehicleType: partner.vehicleDetails?.vehicleType || null,
        vehicleLabel: partner.vehicleDetails?.vehicleLabel || null,
        vehicleNumber: partner.vehicleDetails?.registrationNumber || null,
        maxWeightKg: partner.vehicleDetails?.maxWeightKg ?? null
      },
      availability: {
        status: effectiveAvailability,
        isOnline,
        canGoOnline,
        canGoOffline,
        blockedReason,
        updatedAt: partner.availabilityUpdatedAt || null
      },
      todaySummary: {
        date: todayIso,
        assignedCount: todayShipments.length,
        activeCount: todayActive,
        completedCount: todayCompleted,
        pendingCount: todayActive,
        failedOrCancelledCount: todayFailed
      },
      deliverySummary: {
        newAvailableCount,
        activeCount,
        completedCount,
        failedOrCancelledCount: failedCount,
        totalAssignedCount: shipments.length
      },
      activeDeliverySummary,
      earnings: {
        configured: false,
        currency: 'INR',
        todayEarnings: null,
        weeklyEarnings: null,
        availableBalance: null,
        settlementStatus: null,
        unavailableReason: 'Earnings & settlement ledger will be enabled in Phase 11.'
      },
      performance: {
        completedDeliveries: completedCount,
        deliverySuccessRate:
          closedCount > 0 ? Number(((completedCount / closedCount) * 100).toFixed(1)) : null,
        acceptanceRate: null,
        customerRating: null
      },
      recentActivity,
      alerts,
      unreadNotificationsCount: notifFeed.unreadCount,
      syncedAt: new Date().toISOString()
    };
  }

  @Get('dashboard')
  async getDashboard(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    this.assertOperationalAccess(partner);
    return {
      success: true,
      data: this.buildDashboardResponse(partner)
    };
  }

  @Patch('availability')
  @HttpCode(HttpStatus.OK)
  async updateAvailability(
    @Headers('authorization') authHeader: string | undefined,
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @Body() body?: { online?: boolean; locationReady?: boolean }
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    this.assertOperationalAccess(partner);

    if (typeof body?.online !== 'boolean') {
      throw new BadRequestException('Availability update requires boolean "online" field.');
    }

    const wantOnline = body.online;
    const activeCount = this.countActivePartnerDeliveries(partner);

    if (wantOnline) {
      if (!partner.vehicleDetails?.vehicleType || !partner.vehicleDetails?.registrationNumber) {
        throw new ForbiddenException(
          'Complete vehicle registration before going online for deliveries.'
        );
      }
      if (body.locationReady === false) {
        throw new BadRequestException(
          'Location permission and device location services must be ready before going online.'
        );
      }
    } else if (activeCount > 0) {
      throw new ConflictException(
        `Cannot go offline while ${activeCount} active delivery is in progress.`
      );
    }

    const nowIso = new Date().toISOString();
    const nextAvailability: DeliveryPartnerAvailabilityStatus = wantOnline
      ? activeCount > 0
        ? 'BUSY'
        : 'ONLINE'
      : 'OFFLINE';

    const updated =
      (await deliveryPartnerPersistenceService.updatePartner(partner.id, {
        availabilityStatus: nextAvailability,
        availabilityUpdatedAt: nowIso
      })) || {
        ...partner,
        availabilityStatus: nextAvailability,
        availabilityUpdatedAt: nowIso
      };

    if (!wantOnline) {
      await deliveryLocationService.stopTrackingForAssignment(
        partner.id,
        partner.tenantId,
        { reason: 'PARTNER_OFFLINE' }
      );
    }

    companyAdminDataService.recordAuditLog({
      tenantId: updated.tenantId,
      module: 'DELIVERY_PARTNER_AVAILABILITY',
      action: wantOnline ? 'PARTNER_AVAILABILITY_ONLINE' : 'PARTNER_AVAILABILITY_OFFLINE',
      entityType: 'DELIVERY_PARTNER',
      entityId: updated.id,
      description: `Delivery Partner ${updated.fullName} changed availability to ${nextAvailability}.`,
      performedBy: updated.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    const eventPayload = {
      partnerId: updated.id,
      availabilityStatus: nextAvailability,
      isOnline: nextAvailability !== 'OFFLINE',
      activeCount,
      updatedAt: nowIso
    };
    realtimeBus.emitToDeliveryPartner(
      updated.id,
      'delivery_partner.availability.updated',
      eventPayload,
      updated.tenantId
    );
    realtimeBus.emitToAdmin(
      'delivery_partner.availability.updated',
      eventPayload,
      updated.tenantId
    );

    const dashboardData = this.buildDashboardResponse(updated);
    return {
      success: true,
      message: wantOnline
        ? 'You are now Online and ready for dispatch.'
        : 'You are now Offline.',
      data: dashboardData.availability,
      dashboard: dashboardData
    };
  }
}
