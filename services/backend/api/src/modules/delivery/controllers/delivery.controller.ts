import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  ForbiddenException,
  Get,
  GoneException,
  Headers,
  NotFoundException,
  Param,
  Post,
} from '@nestjs/common';
import { ShipmentRecord } from '@buildora/types';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { verifyDeliveryPartnerAccessToken } from '../../delivery-partners/delivery-partner-auth.util';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService,
} from '../../delivery-partners/services/delivery-partner-persistence.service';
import {
  estimateItemWeightKg,
  fulfilmentLifecycleService,
  normalizeVehicleType,
  VEHICLE_CAPACITY_SPECS,
} from '../../orders/services/fulfilment-lifecycle.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import {
  DEFAULT_TENANT_ID,
  vendorOrders,
  vendorRecords,
} from '../../vendors/controllers/vendor.controller';
import {
  deliveryDispatchOfferService,
  DispatchOfferRecord,
} from '../services/delivery-dispatch-offer.service';

const ACTIVE_SHIPMENT_STATUSES = new Set([
  'ASSIGNED',
  'PICKED_UP',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY',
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

function sanitizeShipmentForPartner(shipment: ShipmentRecord | null) {
  if (!shipment) return null;
  const copy: any = { ...shipment };
  delete copy.deliveryOtp;
  return copy;
}

@Controller('api/v1/delivery')
export class DeliveryController {
  /**
   * Authorizes either an active Delivery Partner (strictly verified via Bearer JWT)
   * or an Admin with delivery:manage. Explicitly forbids Customer & Vendor tokens.
   */
  private async resolveAuthorizedDeliveryActor(
    authHeader?: string,
    partnerIdHeader?: string,
    headerTenantId?: string
  ) {
    if (authHeader?.startsWith('Bearer ')) {
      const token = authHeader.slice(7).trim();
      try {
        const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
        const tenantId = headerTenantId || admin.tenantId || DEFAULT_TENANT_ID;
        if (
          admin.permissions?.includes('*') ||
          admin.permissions?.includes('delivery:manage')
        ) {
          return {
            role: 'ADMIN' as const,
            id: admin.sub,
            name: admin.name,
            tenantId,
            profile: null as DeliveryPartnerProfileRecord | null,
            partner: null as any,
          };
        }
      } catch {
        // Not an admin token — continue to Delivery Partner verification
      }

      const dpToken = verifyDeliveryPartnerAccessToken(token);
      if (dpToken) {
        const tenantId = headerTenantId?.trim() || dpToken.tenantId || DEFAULT_TENANT_ID;
        if (headerTenantId && dpToken.tenantId && dpToken.tenantId !== headerTenantId.trim()) {
          throw new ForbiddenException('Tenant mismatch for Delivery Partner.');
        }
        const profile = await deliveryPartnerPersistenceService.findById(dpToken.partnerId);
        if (!profile) {
          throw new ForbiddenException('Delivery Partner account was not found.');
        }
        if (profile.tenantId !== tenantId) {
          throw new ForbiddenException('Tenant mismatch for Delivery Partner.');
        }
        const statusOk = profile.status === 'APPROVED' || profile.status === 'ACTIVE';
        const kycOk = profile.kycStatus === 'APPROVED' || profile.kycStatus === 'VERIFIED';
        if (!statusOk || !kycOk) {
          throw new ForbiddenException(
            'Delivery Partner account verification must be approved before performing deliveries.'
          );
        }
        const fleetPartner = companyAdminDataService.deliveryPartners.get(dpToken.partnerId);
        return {
          role: 'DELIVERY_PARTNER' as const,
          id: dpToken.partnerId,
          name: profile.fullName || dpToken.fullName,
          profile,
          partner: fleetPartner || profile,
          tenantId,
        };
      }

      throw new ForbiddenException(
        'Unauthorized: only authorized Delivery Partners or Dispatch Administrators can perform delivery actions.'
      );
    }

    const partnerId = String(partnerIdHeader || '').trim();
    if (!partnerId) {
      throw new ForbiddenException(
        'Delivery Partner credentials (Bearer token or x-partner-id) required.'
      );
    }
    const partner = companyAdminDataService.deliveryPartners.get(partnerId);
    if (!partner || partner.status !== 'ACTIVE') {
      throw new ForbiddenException('Active registered Delivery Partner not found.');
    }
    if (headerTenantId && partner.tenantId !== headerTenantId) {
      throw new ForbiddenException('Tenant mismatch for Delivery Partner.');
    }
    return {
      role: 'DELIVERY_PARTNER' as const,
      id: partner.id,
      name: partner.contactPerson || partner.name,
      profile: null as DeliveryPartnerProfileRecord | null,
      partner,
      tenantId: partner.tenantId || DEFAULT_TENANT_ID,
    };
  }

  private countActivePartnerShipments(partnerId: string, tenantId: string): number {
    return (dbStore.shipments || []).filter(
      (s) =>
        (s.tenantId || DEFAULT_TENANT_ID) === tenantId &&
        s.partnerId === partnerId &&
        ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    ).length;
  }

  private getPartnerMaxWeightKg(actor: {
    profile: DeliveryPartnerProfileRecord | null;
    partner: any;
  }): number {
    const profileCap = Number(actor.profile?.vehicleDetails?.maxWeightKg || 0);
    if (profileCap > 0) return profileCap;
    if (actor.profile?.vehicleDetails?.vehicleType) {
      return normalizeVehicleType(actor.profile.vehicleDetails.vehicleType).maxWeightKg;
    }
    const fleetTypes = actor.partner?.vehicleTypes;
    if (Array.isArray(fleetTypes) && fleetTypes.length > 0) {
      return Math.max(...fleetTypes.map((vt: string) => normalizeVehicleType(vt).maxWeightKg));
    }
    return 0;
  }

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

  private buildPartnerRequestPayload(
    vo: any,
    shipment: ShipmentRecord | null,
    offer: DispatchOfferRecord | null,
    actor: {
      id: string;
      profile: DeliveryPartnerProfileRecord | null;
      partner: any;
    }
  ) {
    const master = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber) as any;
    const vendor = vendorRecords.get(vo.vendorId) as any;
    const totalWeightKg = Math.round(this.computeOrderWeightKg(vo, shipment) * 10) / 10;
    const reqVehicleSpec =
      VEHICLE_CAPACITY_SPECS.find((v) => v.maxWeightKg >= totalWeightKg) ||
      VEHICLE_CAPACITY_SPECS[VEHICLE_CAPACITY_SPECS.length - 1];
    const partnerMaxWeight = this.getPartnerMaxWeightKg(actor);
    const partnerVehicleLabel =
      actor.profile?.vehicleDetails?.vehicleLabel ||
      actor.profile?.vehicleDetails?.vehicleType ||
      actor.partner?.vehicleTypes?.[0] ||
      null;
    const isCompatible = partnerMaxWeight <= 0 || totalWeightKg <= partnerMaxWeight;

    const voStatus = String(vo.status || '').toUpperCase();
    const shipStatus = String(shipment?.status || '').toUpperCase();
    const isAssignedToPartner = shipment?.partnerId === actor.id;
    const isRejectedByPartner = Boolean(
      offer?.rejectedBy?.some((r) => r.partnerId === actor.id)
    );
    const rejectionEntry = offer?.rejectedBy?.find((r) => r.partnerId === actor.id);

    let requestStatus:
      | 'PENDING_RESPONSE'
      | 'ACCEPTED'
      | 'REJECTED'
      | 'EXPIRED'
      | 'CANCELLED' = 'PENDING_RESPONSE';

    if (
      voStatus === 'CANCELLED' ||
      voStatus === 'REJECTED' ||
      shipStatus === 'CANCELLED' ||
      offer?.status === 'CANCELLED'
    ) {
      requestStatus = 'CANCELLED';
    } else if (isAssignedToPartner && shipStatus !== 'CANCELLED') {
      requestStatus = 'ACCEPTED';
    } else if (isRejectedByPartner) {
      requestStatus = 'REJECTED';
    } else if (
      offer?.status === 'EXPIRED' ||
      (offer?.expiresAt && Date.now() > Date.parse(offer.expiresAt))
    ) {
      requestStatus = 'EXPIRED';
    } else {
      requestStatus = 'PENDING_RESPONSE';
    }

    const deliveryAddrRaw = master?.deliveryAddress || vo.deliveryAddress || {};
    const pickupCtx = fulfilmentLifecycleService.resolveVendorPickupWarehouse(
      vo.vendorId,
      vo.pickupWarehouseId || shipment?.pickupWarehouseId
    );
    const vendorWh = pickupCtx.warehouse as any;
    const effectiveWhId = vendorWh
      ? pickupCtx.pickupWarehouseId
      : shipment?.pickupWarehouseId ||
        vo.pickupWarehouseId ||
        vo.pickupLocation?.warehouseId ||
        pickupCtx.pickupWarehouseId;
    const effectiveWhName = vendorWh
      ? pickupCtx.pickupWarehouseName
      : shipment?.pickupWarehouseName ||
        vo.pickupWarehouseName ||
        vo.pickupLocation?.warehouseName ||
        pickupCtx.pickupWarehouseName;
    const effectivePickupAddr = vendorWh
      ? pickupCtx.pickupAddress
      : shipment?.pickupAddress ||
        vo.pickupAddressSnapshot ||
        vo.pickupLocation?.address ||
        pickupCtx.pickupAddress;
    const pickupCity =
      vo.pickupLocation?.city ||
      vendorWh?.city ||
      vendor?.businessInfo?.address?.city ||
      '';
    const pickupState =
      vo.pickupLocation?.state ||
      vendorWh?.state ||
      vendor?.businessInfo?.address?.state ||
      '';
    const pickupPincode =
      vo.pickupLocation?.pincode ||
      vendorWh?.pincode ||
      vendor?.businessInfo?.address?.pincode ||
      '';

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

    const packing = {
      packageCount: vo.packingDetails?.packageCount ?? shipment?.packageCount ?? items.length,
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
    };

    const vendorContact = isAssignedToPartner
      ? vendorWh?.contactPhone || vendor?.phone || null
      : maskPhone(vendorWh?.contactPhone || vendor?.phone);
    const customerContact = isAssignedToPartner
      ? deliveryAddrRaw?.mobile || master?.customerPhone || vo.customerPhone || null
      : null;

    return {
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      parentOrderId: vo.customerOrderId || master?.id || vo.orderNumber,
      vendorId: vo.vendorId,
      vendorName:
        vo.vendorName ||
        vendor?.storeName ||
        vendor?.businessInfo?.businessName ||
        'Verified Supplier',
      orderStatus: vo.status,
      shipmentId: shipment?.id || null,
      shipmentStatus: shipment?.status || null,
      requestStatus,
      canAccept:
        requestStatus === 'PENDING_RESPONSE' &&
        !shipment?.partnerId &&
        ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus) &&
        isCompatible,
      canReject:
        requestStatus === 'PENDING_RESPONSE' &&
        !shipment?.partnerId &&
        ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus),
      items,
      productSummary: items
        .slice(0, 3)
        .map((it: any) => `${it.name} x${it.quantity}`)
        .join(', '),
      packing,
      pickup: {
        warehouseId: effectiveWhId,
        warehouseName: effectiveWhName,
        area: summarizeArea(effectivePickupAddr),
        address: isAssignedToPartner ? effectivePickupAddr : summarizeArea(effectivePickupAddr),
        city: pickupCity,
        state: pickupState,
        pincode: pickupPincode,
        contactPhone: vendorContact,
        contactMasked: !isAssignedToPartner,
        instructions: vo.pickupLocation?.warning || null,
      },
      delivery: {
        area: summarizeArea(deliveryAddrRaw),
        address: isAssignedToPartner
          ? formatAddress(deliveryAddrRaw) || shipment?.siteAddress || summarizeArea(deliveryAddrRaw)
          : summarizeArea(deliveryAddrRaw),
        city: deliveryAddrRaw?.city || '',
        state: deliveryAddrRaw?.state || '',
        pincode: deliveryAddrRaw?.pincode || '',
        contactName: isAssignedToPartner
          ? deliveryAddrRaw?.recipientName || master?.customerName || 'Customer'
          : null,
        maskedPhone: isAssignedToPartner ? maskPhone(customerContact || undefined) : null,
        contactPhone: isAssignedToPartner ? customerContact : null,
        instructions:
          deliveryAddrRaw?.deliveryInstructions ||
          deliveryAddrRaw?.landmark ||
          null,
      },
      vehicle: {
        requiredVehicleType: shipment?.vehicleType || reqVehicleSpec.label,
        requiredMaxWeightKg: reqVehicleSpec.maxWeightKg,
        suitabilityNote: reqVehicleSpec.suitability,
        partnerVehicleType: partnerVehicleLabel,
        partnerVehicleMaxWeightKg: partnerMaxWeight > 0 ? partnerMaxWeight : null,
        isCompatible,
      },
      timing: {
        createdAt: vo.createdAt || null,
        readyForPickupAt: vo.readyForPickupAt || vo.readyForDispatchAt || vo.updatedAt || null,
        offeredAt: offer?.offeredAt || null,
        expiresAt: offer?.expiresAt || null,
        acceptedAt: isAssignedToPartner ? offer?.assignedAt || shipment?.updatedAt || null : null,
        rejectedAt: rejectionEntry?.rejectedAt || null,
        rejectionReason: rejectionEntry?.reason || null,
        cancelledAt: offer?.cancelledAt || vo.cancelledAt || null,
        cancellationReason: offer?.cancellationReason || null,
        estimatedDeliveryTime:
          shipment?.estimatedArrivalTime || master?.estimatedDeliveryTime || null,
      },
      metrics: {
        distanceKm: null,
        estimatedMinutes: null,
        partnerEarning: null,
        partnerEarningConfigured: false,
      },
    };
  }

  private findTenantVendorOrders(tenantId: string, idOrNumber: string, explicitVoId?: string) {
    return vendorOrders.filter(
      (o) =>
        (o.tenantId || DEFAULT_TENANT_ID) === tenantId &&
        (explicitVoId
          ? o.id === explicitVoId
          : o.id === idOrNumber || o.orderNumber === idOrNumber)
    );
  }

  @Get('requests')
  async listPartnerRequests(
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerIdHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerIdHeader,
      tenantHeader
    );
    const tenantId = actor.tenantId;
    const partnerMaxWeight = this.getPartnerMaxWeightKg(actor);
    const activeCount = this.countActivePartnerShipments(actor.id, tenantId);
    const availStatus = actor.profile?.availabilityStatus || (actor.role === 'ADMIN' ? 'ONLINE' : 'ONLINE');
    const isOnline = availStatus !== 'OFFLINE';
    const hasVehicle =
      actor.role === 'ADMIN' ||
      Boolean(
        actor.profile?.vehicleDetails?.vehicleType &&
          actor.profile?.vehicleDetails?.registrationNumber
      );

    let eligibilityBlockReason: string | null = null;
    if (!hasVehicle) {
      eligibilityBlockReason = 'Verified vehicle details are required before accepting deliveries.';
    } else if (!isOnline) {
      eligibilityBlockReason = 'You are Offline. Switch to Online on the Dashboard to receive new delivery requests.';
    } else if (activeCount > 0) {
      eligibilityBlockReason = 'Complete your current active delivery assignment before accepting another request.';
    }
    const eligibleForNewRequests = hasVehicle && isOnline && activeCount === 0;

    const pendingRequests: any[] = [];
    const acceptedAssignments: any[] = [];
    const rejectedRequests: any[] = [];
    const expiredRequests: any[] = [];
    const cancelledAssignments: any[] = [];

    const tenantVos = [...vendorOrders]
      .filter((vo: any) => (vo.tenantId || DEFAULT_TENANT_ID) === tenantId)
      .sort((a: any, b: any) =>
        String(b.updatedAt || b.createdAt || '').localeCompare(
          String(a.updatedAt || a.createdAt || '')
        )
      );

    for (const vo of tenantVos) {
      const shipment =
        fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
      const voStatus = String(vo.status || '').toUpperCase();
      let offer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);

      if (
        ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus) &&
        !shipment?.partnerId
      ) {
        offer = await deliveryDispatchOfferService.ensureOfferOpen(vo, tenantId);
        offer = await deliveryDispatchOfferService.refreshExpiryIfElapsed(offer);
      }

      const assignedToMe = shipment?.partnerId === actor.id;
      const assignedToOther = Boolean(shipment?.partnerId && shipment.partnerId !== actor.id);
      const rejectedByMe = Boolean(
        offer?.rejectedBy?.some((r) => r.partnerId === actor.id)
      );
      const wasOfferedOrRelated =
        assignedToMe ||
        rejectedByMe ||
        Boolean(offer?.eligiblePartnerIdsNotified?.includes(actor.id));

      if (
        (voStatus === 'CANCELLED' ||
          voStatus === 'REJECTED' ||
          String(shipment?.status || '').toUpperCase() === 'CANCELLED' ||
          offer?.status === 'CANCELLED') &&
        wasOfferedOrRelated
      ) {
        cancelledAssignments.push(
          this.buildPartnerRequestPayload(vo, shipment, offer, actor)
        );
        continue;
      }

      if (assignedToMe) {
        const shpSt = String(shipment?.status || '').toUpperCase();
        if (ACTIVE_SHIPMENT_STATUSES.has(shpSt)) {
          acceptedAssignments.push(
            this.buildPartnerRequestPayload(vo, shipment, offer, actor)
          );
        }
        continue;
      }

      if (assignedToOther) {
        continue;
      }

      if (rejectedByMe) {
        rejectedRequests.push(
          this.buildPartnerRequestPayload(vo, shipment, offer, actor)
        );
        continue;
      }

      if (
        offer?.status === 'EXPIRED' &&
        (wasOfferedOrRelated || ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus))
      ) {
        expiredRequests.push(
          this.buildPartnerRequestPayload(vo, shipment, offer, actor)
        );
        continue;
      }

      if (
        eligibleForNewRequests &&
        ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus) &&
        offer?.status === 'OPEN'
      ) {
        const weightKg = this.computeOrderWeightKg(vo, shipment);
        if (partnerMaxWeight > 0 && weightKg > partnerMaxWeight) {
          continue;
        }
        pendingRequests.push(
          this.buildPartnerRequestPayload(vo, shipment, offer, actor)
        );
      }
    }

    return {
      success: true,
      data: {
        pendingRequests,
        acceptedAssignments,
        rejectedRequests,
        expiredRequests,
        cancelledAssignments,
        meta: {
          partnerAvailability: availStatus,
          eligibleForNewRequests,
          eligibilityBlockReason,
          activeCount,
          rejectionReasonsSupported: false,
          syncedAt: new Date().toISOString(),
        },
      },
    };
  }

  @Get('requests/:id')
  async getRequestDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerIdHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerIdHeader,
      tenantHeader
    );
    const matches = this.findTenantVendorOrders(actor.tenantId, id);
    if (matches.length === 0) {
      throw new NotFoundException(`Delivery request ${id} was not found.`);
    }
    const vo = matches[0];
    const shipment =
      fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
    if (
      actor.role === 'DELIVERY_PARTNER' &&
      shipment?.partnerId &&
      shipment.partnerId !== actor.id
    ) {
      throw new ForbiddenException(
        'This delivery assignment belongs to another delivery partner.'
      );
    }

    let offer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);
    const voStatus = String(vo.status || '').toUpperCase();
    if (
      ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(voStatus) &&
      !shipment?.partnerId
    ) {
      offer = await deliveryDispatchOfferService.ensureOfferOpen(vo, actor.tenantId);
      offer = await deliveryDispatchOfferService.refreshExpiryIfElapsed(offer);
    }

    return {
      success: true,
      data: this.buildPartnerRequestPayload(vo, shipment, offer, actor),
    };
  }

  @Get('assignments/active')
  async listActiveAssignments(
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerIdHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerIdHeader,
      tenantHeader
    );
    const activeItems: any[] = [];
    for (const s of dbStore.shipments || []) {
      if ((s.tenantId || DEFAULT_TENANT_ID) !== actor.tenantId) continue;
      if (actor.role === 'DELIVERY_PARTNER' && s.partnerId !== actor.id) continue;
      if (!ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())) continue;
      const vo = vendorOrders.find((o) => o.id === s.vendorOrderId);
      if (!vo) continue;
      const offer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);
      activeItems.push(this.buildPartnerRequestPayload(vo, s, offer, actor));
    }

    return {
      success: true,
      count: activeItems.length,
      data: activeItems,
    };
  }

  @Get('available-orders')
  async listEligiblePickupOrders(
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerId?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerId,
      tenantHeader
    );
    const partnerMaxWeight = this.getPartnerMaxWeightKg(actor);
    const eligible: any[] = [];

    for (const vo of vendorOrders as any[]) {
      if ((vo.tenantId || DEFAULT_TENANT_ID) !== actor.tenantId) continue;
      const st = String(vo.status || '').toUpperCase();
      if (st !== 'READY_FOR_PICKUP' && st !== 'READY_FOR_DISPATCH') continue;

      const shipment =
        fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
      if (actor.role === 'DELIVERY_PARTNER') {
        if (shipment?.partnerId) continue;
        const offer = await deliveryDispatchOfferService.ensureOfferOpen(vo, actor.tenantId);
        const checked = await deliveryDispatchOfferService.refreshExpiryIfElapsed(offer);
        if (checked.status !== 'OPEN') continue;
        if (checked.rejectedBy.some((r) => r.partnerId === actor.id)) continue;
        const loadKg = this.computeOrderWeightKg(vo, shipment);
        if (partnerMaxWeight > 0 && loadKg > partnerMaxWeight) continue;
      }

      eligible.push({
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        status: vo.status,
        pickupWarehouseId: vo.pickupWarehouseId || shipment?.pickupWarehouseId,
        pickupWarehouseName: vo.pickupWarehouseName || shipment?.pickupWarehouseName,
        pickupAddress: vo.pickupAddressSnapshot || shipment?.pickupAddress,
        deliveryAddress:
          actor.role === 'DELIVERY_PARTNER' ? summarizeArea(vo.deliveryAddress) : vo.deliveryAddress,
        shipment:
          actor.role === 'DELIVERY_PARTNER'
            ? sanitizeShipmentForPartner(shipment)
            : shipment,
      });
    }

    return { success: true, count: eligible.length, data: eligible };
  }

  @Post('assignments/:orderId/accept')
  async acceptDeliveryAssignment(
    @Param('orderId') orderId: string,
    @Body()
    body: {
      partnerId?: string;
      vendorOrderId?: string;
      driverName?: string;
      driverPhone?: string;
      vehicleNumber?: string;
      vehicleType?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerHeader,
      tenantHeader
    );
    const targetPartnerId =
      actor.role === 'DELIVERY_PARTNER' ? actor.id : String(body?.partnerId || '').trim();
    if (!targetPartnerId) {
      throw new BadRequestException('partnerId is required.');
    }

    if (actor.role === 'DELIVERY_PARTNER' && actor.profile) {
      if (actor.profile.availabilityStatus === 'OFFLINE') {
        throw new ForbiddenException(
          'You are currently Offline. Go Online before accepting a delivery request.'
        );
      }
      if (
        !actor.profile.vehicleDetails?.vehicleType ||
        !actor.profile.vehicleDetails?.registrationNumber
      ) {
        throw new ForbiddenException(
          'Verified vehicle registration details are required before accepting requests.'
        );
      }
    }

    const matches = this.findTenantVendorOrders(
      actor.tenantId,
      orderId,
      body?.vendorOrderId
    );
    if (matches.length === 0) {
      throw new NotFoundException(`Order ${orderId} not found.`);
    }
    const vo = matches[0];

    const resolvedVehicleNumber =
      actor.role === 'DELIVERY_PARTNER' && actor.profile?.vehicleDetails?.registrationNumber
        ? actor.profile.vehicleDetails.registrationNumber
        : String(body?.vehicleNumber || '').trim();
    if (!resolvedVehicleNumber) {
      throw new BadRequestException(
        'vehicleNumber is required to accept pickup assignment.'
      );
    }

    const resolvedVehicleType =
      actor.role === 'DELIVERY_PARTNER' && actor.profile?.vehicleDetails?.vehicleType
        ? actor.profile.vehicleDetails.vehicleLabel || actor.profile.vehicleDetails.vehicleType
        : body?.vehicleType;

    return deliveryDispatchOfferService.withClaimLock(vo.id, async () => {
      const livePartner =
        actor.role === 'DELIVERY_PARTNER' && actor.profile
          ? await deliveryPartnerPersistenceService.findById(actor.id)
          : actor.profile;
      if (actor.role === 'DELIVERY_PARTNER' && livePartner) {
        const statusOk = livePartner.status === 'APPROVED' || livePartner.status === 'ACTIVE';
        const kycOk = livePartner.kycStatus === 'APPROVED' || livePartner.kycStatus === 'VERIFIED';
        if (!statusOk || !kycOk) {
          throw new ForbiddenException(
            'Your Delivery Partner account is no longer eligible to accept requests.'
          );
        }
        if (livePartner.availabilityStatus === 'OFFLINE') {
          throw new ForbiddenException(
            'You are currently Offline. Go Online before accepting a delivery request.'
          );
        }
      }

      const st = String(vo.status || '').toUpperCase();
      if (st === 'CANCELLED' || st === 'REJECTED') {
        throw new ConflictException(
          `Order #${vo.orderNumber} was cancelled and can no longer be accepted.`
        );
      }

      const shipment =
        fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
      if (shipment?.partnerId) {
        if (shipment.partnerId === targetPartnerId) {
          throw new ConflictException(
            'Duplicate submission: you have already accepted this delivery assignment.'
          );
        }
        throw new ConflictException(
          'This delivery request was already accepted by another delivery partner.'
        );
      }

      if (!['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(st)) {
        throw new BadRequestException(
          `Order #${vo.orderNumber} is not ready for pickup yet (status: ${vo.status}).`
        );
      }

      if (actor.role === 'DELIVERY_PARTNER') {
        const activeCount = this.countActivePartnerShipments(actor.id, actor.tenantId);
        if (activeCount > 0) {
          throw new ConflictException(
            'You already have an active delivery assignment. Complete it before accepting another request.'
          );
        }

        const existingOffer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);
        if (existingOffer) {
          const refreshedOffer =
            await deliveryDispatchOfferService.refreshExpiryIfElapsed(existingOffer);
          if (refreshedOffer.status === 'CANCELLED') {
            throw new ConflictException('This delivery request has been cancelled.');
          }
          if (refreshedOffer.status === 'EXPIRED') {
            throw new GoneException('This delivery request has expired.');
          }
          if (refreshedOffer.rejectedBy.some((r) => r.partnerId === actor.id)) {
            throw new ConflictException('You have already declined this delivery request.');
          }
        }
      }

      const resData = await fulfilmentLifecycleService.assignDispatchVehicle(actor.tenantId, {
        orderIdOrNumber: vo.orderNumber,
        vendorOrderId: vo.id,
        partnerId: targetPartnerId,
        driverName: body?.driverName || actor.name,
        driverPhone:
          actor.role === 'DELIVERY_PARTNER' && livePartner
            ? livePartner.phone
            : body?.driverPhone,
        vehicleNumber: resolvedVehicleNumber,
        vehicleType: resolvedVehicleType,
        actorName: actor.name,
      });

      const nowIso = new Date().toISOString();
      if (actor.role === 'DELIVERY_PARTNER' && livePartner) {
        await deliveryPartnerPersistenceService.updatePartner(livePartner.id, {
          availabilityStatus: 'BUSY',
          availabilityUpdatedAt: nowIso,
        });
        realtimeBus.emitToDeliveryPartner(
          livePartner.id,
          'delivery_partner.availability.updated',
          {
            partnerId: livePartner.id,
            availabilityStatus: 'BUSY',
            isOnline: true,
            activeCount: this.countActivePartnerShipments(livePartner.id, actor.tenantId),
            updatedAt: nowIso,
          },
          actor.tenantId
        );
      }

      const updatedShipment = resData.shipments[0] || shipment;
      const offer = await deliveryDispatchOfferService.findByVendorOrderId(vo.id);

      return {
        success: true,
        data: resData.assignment,
        request: this.buildPartnerRequestPayload(vo, updatedShipment, offer, actor),
        shipments: resData.shipments.map(sanitizeShipmentForPartner),
      };
    });
  }

  @Post('assignments/:orderId/reject')
  async rejectDeliveryAssignment(
    @Param('orderId') orderId: string,
    @Body() body?: { vendorOrderId?: string; reason?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerHeader,
      tenantHeader
    );
    if (actor.role !== 'DELIVERY_PARTNER') {
      throw new ForbiddenException('Only a Delivery Partner can reject a delivery request.');
    }

    const matches = this.findTenantVendorOrders(
      actor.tenantId,
      orderId,
      body?.vendorOrderId
    );
    if (matches.length === 0) {
      throw new NotFoundException(`Order ${orderId} not found.`);
    }
    const vo = matches[0];

    return deliveryDispatchOfferService.withClaimLock(vo.id, async () => {
      const shipment =
        fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
      if (shipment?.partnerId) {
        throw new ConflictException(
          shipment.partnerId === actor.id
            ? 'You have already accepted this assignment.'
            : 'This delivery request has already been claimed by another partner.'
        );
      }
      const st = String(vo.status || '').toUpperCase();
      if (st === 'CANCELLED' || st === 'REJECTED') {
        throw new ConflictException('This delivery request is already cancelled.');
      }
      if (!['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(st)) {
        throw new BadRequestException(
          `Order #${vo.orderNumber} is not open for partner response (status: ${vo.status}).`
        );
      }

      const offer = await deliveryDispatchOfferService.recordPartnerRejection(
        vo,
        actor.tenantId,
        actor.id,
        body?.reason
      );

      return {
        success: true,
        message: 'Delivery request declined cleanly.',
        request: this.buildPartnerRequestPayload(vo, shipment, offer, actor),
      };
    });
  }

  private assertShipmentOwnership(
    actor: { role: 'ADMIN' | 'DELIVERY_PARTNER'; id: string },
    vo: any
  ) {
    if (actor.role !== 'DELIVERY_PARTNER') return;
    const shipment = fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0];
    if (shipment && shipment.partnerId !== actor.id) {
      throw new ForbiddenException(
        'Unauthorized: this assignment belongs to another Delivery Partner.'
      );
    }
  }

  @Post('assignments/:orderId/pickup')
  async confirmPickupAtVendor(
    @Param('orderId') orderId: string,
    @Body() body?: { vendorOrderId?: string; location?: string; note?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerHeader,
      tenantHeader
    );
    const vo = vendorOrders.find(
      (o) =>
        (body?.vendorOrderId
          ? o.id === body.vendorOrderId
          : o.id === orderId || o.orderNumber === orderId) &&
        (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId
    );
    if (!vo) throw new NotFoundException(`Order ${orderId} not found.`);
    this.assertShipmentOwnership(actor, vo);

    const st = String(vo.status || '').toUpperCase();
    if (!['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(st)) {
      throw new BadRequestException(
        `Cannot collect pickup for order in status "${vo.status}".`
      );
    }

    const resData = await fulfilmentLifecycleService.updateShipmentTransitStatus({
      orderIdOrNumber: vo.orderNumber,
      vendorOrderId: body?.vendorOrderId || vo.id,
      status: 'PICKED_UP',
      location: body?.location || (vo as any).pickupAddressSnapshot,
      note:
        body?.note ||
        `Collected from ${(vo as any).pickupWarehouseName || 'vendor pickup point'} by ${actor.name}`,
      actorName: actor.name,
    });
    return { success: true, data: resData };
  }

  @Post('assignments/:orderId/out-for-delivery')
  async markOutForDelivery(
    @Param('orderId') orderId: string,
    @Body() body?: { vendorOrderId?: string; location?: string; note?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerHeader,
      tenantHeader
    );
    const vo = this.findTenantVendorOrders(actor.tenantId, orderId, body?.vendorOrderId)[0];
    if (vo) this.assertShipmentOwnership(actor, vo);

    const resData = await fulfilmentLifecycleService.updateShipmentTransitStatus({
      orderIdOrNumber: orderId,
      vendorOrderId: body?.vendorOrderId,
      status: 'OUT_FOR_DELIVERY',
      location: body?.location,
      note: body?.note || 'Delivery partner is out for customer delivery',
      actorName: actor.name,
    });
    return { success: true, data: resData };
  }

  @Post('assignments/:orderId/deliver')
  async completePartnerDelivery(
    @Param('orderId') orderId: string,
    @Body()
    body: {
      vendorOrderId?: string;
      otp?: string;
      recipientName: string;
      proofOfDeliveryUrl?: string;
      notes?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = await this.resolveAuthorizedDeliveryActor(
      authHeader,
      partnerHeader,
      tenantHeader
    );
    const vo = this.findTenantVendorOrders(actor.tenantId, orderId, body?.vendorOrderId)[0];
    if (vo) this.assertShipmentOwnership(actor, vo);

    const resData = await fulfilmentLifecycleService.confirmSiteDelivery({
      orderIdOrNumber: orderId,
      vendorOrderId: body?.vendorOrderId,
      otp: body?.otp,
      recipientName: body?.recipientName,
      proofOfDeliveryUrl: body?.proofOfDeliveryUrl,
      notes: body?.notes,
      actorRole: actor.role === 'ADMIN' ? 'ADMIN' : 'DELIVERY_PARTNER',
      actorId: actor.id,
      actorName: actor.name,
    });
    return { success: true, data: resData };
  }
}
