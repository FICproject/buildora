import {
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Post,
} from '@nestjs/common';
import { requireDeliveryPartner } from '../delivery-partner-auth.util';
import { deliveryLocationService } from '../services/delivery-location.service';
import { deliveryPartnerPersistenceService } from '../services/delivery-partner-persistence.service';

@Controller('api/v1/delivery-partner/location')
export class DeliveryPartnerLocationController {
  private async loadPartner(authHeader?: string, headerTenantId?: string) {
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

  @Get('active')
  async getActiveTrackingSession(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const partner = await this.loadPartner(authHeader, tenantHeader);
    return {
      success: true,
      ...deliveryLocationService.getActiveTrackingState(partner),
    };
  }

  @Post()
  async pushLocationUpdate(
    @Body()
    body: {
      lat?: number;
      lng?: number;
      accuracyMeters?: number;
      heading?: number;
      speedMps?: number;
      recordedAt?: string;
      activeOrderId?: string;
      vendorOrderId?: string;
      checkpointLabel?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const partner = await this.loadPartner(authHeader, tenantHeader);
    const result = await deliveryLocationService.updatePartnerLocation(
      partner,
      body || {}
    );
    return {
      success: true,
      ...result,
    };
  }

  @Post('stop')
  async stopTracking(
    @Body() body?: { vendorOrderId?: string; orderNumber?: string; reason?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantHeader?: string
  ) {
    const partner = await this.loadPartner(authHeader, tenantHeader);
    const result = await deliveryLocationService.stopTrackingForAssignment(
      partner.id,
      partner.tenantId,
      {
        vendorOrderId: body?.vendorOrderId,
        orderNumber: body?.orderNumber,
        reason: body?.reason || 'PARTNER_PAUSED_OR_STOPPED',
      }
    );
    return {
      success: true,
      ...result,
    };
  }
}
