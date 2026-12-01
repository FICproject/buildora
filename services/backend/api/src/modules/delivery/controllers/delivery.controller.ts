import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Param,
  Post,
} from '@nestjs/common';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { fulfilmentLifecycleService } from '../../orders/services/fulfilment-lifecycle.service';
import { DEFAULT_TENANT_ID, vendorOrders } from '../../vendors/controllers/vendor.controller';

@Controller('api/v1/delivery')
export class DeliveryController {
  /**
   * Authorizes either an active Delivery Partner (by partnerId header) or an Admin with delivery:manage.
   * Explicitly forbids Vendor Portal tokens from calling partner pickup/delivery endpoints.
   */
  private resolveAuthorizedDeliveryActor(
    authHeader?: string,
    partnerIdHeader?: string,
    headerTenantId?: string
  ) {
    if (authHeader?.startsWith('Bearer ')) {
      const token = authHeader.slice(7).trim();
      try {
        const admin = companyAdminSecurityService.verifyAccessToken(token);
        const tenantId = headerTenantId || admin.tenantId || DEFAULT_TENANT_ID;
        if (
          admin.permissions?.includes('*') ||
          admin.permissions?.includes('delivery:manage')
        ) {
          return { role: 'ADMIN' as const, id: admin.sub, name: admin.name, tenantId };
        }
      } catch {
        // Check if a vendor or non-admin token tried to call partner endpoints directly
      }
      if (!partnerIdHeader) {
        throw new ForbiddenException(
          'Unauthorized: only authorized Delivery Partners or Dispatch Administrators can perform delivery actions.'
        );
      }
    }

    const partnerId = String(partnerIdHeader || '').trim();
    if (!partnerId) {
      throw new ForbiddenException(
        'Delivery Partner credentials (x-partner-id) or Admin authorization required.'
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
      partner,
      tenantId: partner.tenantId || DEFAULT_TENANT_ID,
    };
  }

  @Get('available-orders')
  listEligiblePickupOrders(
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerId?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = this.resolveAuthorizedDeliveryActor(authHeader, partnerId, tenantHeader);
    const eligible = vendorOrders
      .filter((vo: any) => {
        if ((vo.tenantId || DEFAULT_TENANT_ID) !== actor.tenantId) return false;
        const st = String(vo.status || '').toUpperCase();
        return st === 'READY_FOR_PICKUP' || st === 'READY_FOR_DISPATCH';
      })
      .map((vo: any) => {
        const shipment = fulfilmentLifecycleService.getOrderShipments(vo.orderNumber, vo.id)[0] || null;
        return {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          status: vo.status,
          pickupWarehouseId: vo.pickupWarehouseId || shipment?.pickupWarehouseId,
          pickupWarehouseName: vo.pickupWarehouseName || shipment?.pickupWarehouseName,
          pickupAddress: vo.pickupAddressSnapshot || shipment?.pickupAddress,
          deliveryAddress: vo.deliveryAddress,
          shipment,
        };
      });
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
      vehicleNumber: string;
      vehicleType?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = this.resolveAuthorizedDeliveryActor(authHeader, partnerHeader, tenantHeader);
    const targetPartnerId =
      actor.role === 'DELIVERY_PARTNER'
        ? actor.id
        : String(body?.partnerId || '').trim();
    if (!targetPartnerId) {
      throw new BadRequestException('partnerId is required.');
    }
    if (!String(body?.vehicleNumber || '').trim()) {
      throw new BadRequestException('vehicleNumber is required to accept pickup assignment.');
    }

    const vo = vendorOrders.find(
      (o) =>
        (body?.vendorOrderId
          ? o.id === body.vendorOrderId
          : o.id === orderId || o.orderNumber === orderId) &&
        (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId
    );
    if (!vo) throw new NotFoundException(`Order ${orderId} not found.`);
    const st = String(vo.status || '').toUpperCase();
    if (!['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'].includes(st)) {
      throw new BadRequestException(
        `Order #${vo.orderNumber} is not ready for pickup yet (status: ${vo.status}).`
      );
    }

    const resData = await fulfilmentLifecycleService.assignDispatchVehicle(actor.tenantId, {
      orderIdOrNumber: vo.orderNumber,
      vendorOrderId: body?.vendorOrderId || vo.id,
      partnerId: targetPartnerId,
      driverName: body?.driverName || actor.name,
      driverPhone: body?.driverPhone,
      vehicleNumber: body.vehicleNumber,
      vehicleType: body?.vehicleType,
      actorName: actor.name,
    });
    return { success: true, data: resData.assignment, shipments: resData.shipments };
  }

  @Post('assignments/:orderId/pickup')
  async confirmPickupAtVendor(
    @Param('orderId') orderId: string,
    @Body() body?: { vendorOrderId?: string; location?: string; note?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-partner-id') partnerHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const actor = this.resolveAuthorizedDeliveryActor(authHeader, partnerHeader, tenantHeader);
    const vo = vendorOrders.find(
      (o) =>
        (body?.vendorOrderId
          ? o.id === body.vendorOrderId
          : o.id === orderId || o.orderNumber === orderId) &&
        (o.tenantId || DEFAULT_TENANT_ID) === actor.tenantId
    );
    if (!vo) throw new NotFoundException(`Order ${orderId} not found.`);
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
      note: body?.note || `Collected from ${(vo as any).pickupWarehouseName || 'vendor pickup point'} by ${actor.name}`,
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
    const actor = this.resolveAuthorizedDeliveryActor(authHeader, partnerHeader, tenantHeader);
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
    const actor = this.resolveAuthorizedDeliveryActor(authHeader, partnerHeader, tenantHeader);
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
