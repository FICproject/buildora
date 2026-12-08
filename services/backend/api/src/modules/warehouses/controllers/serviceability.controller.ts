import { Controller, Get, Param, Query, Headers, BadRequestException } from '@nestjs/common';
import { BENGALURU_WAREHOUSES } from '@buildora/constants';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';
import { postalLookupService } from '../../vendors/services/postal-lookup.service';

@Controller('api/v1/serviceability')
export class ServiceabilityController {
  @Get('check')
  checkPincode(
    @Query('pincode') pincode: string,
    @Headers('x-tenant-id') tenantId?: string
  ): any {
    if (!pincode) {
      throw new BadRequestException('Pincode query parameter is required.');
    }

    const cleaned = pincode.trim();
    if (!/^[1-9][0-9]{5}$/.test(cleaned)) {
      throw new BadRequestException('Please provide a valid 6-digit Indian PIN code.');
    }

    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const result = companyAdminDataService.checkTenantPincodeServiceability(cleanTenant, cleaned);

    return {
      success: result.isServiceable,
      data: result,
      ...result,
    };
  }

  @Get('pincode/:pincode')
  async lookupAndCheckPincode(
    @Param('pincode') pincode: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cleaned = (pincode || '').trim();
    if (!/^[1-9][0-9]{5}$/.test(cleaned)) {
      throw new BadRequestException('Please provide a valid 6-digit Indian PIN code.');
    }

    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const postal = await postalLookupService.lookup(cleaned);
    const svc = companyAdminDataService.checkTenantPincodeServiceability(cleanTenant, cleaned) as any;
    const tenantCfg = companyAdminDataService.getTenantConfig(cleanTenant);

    const payload = {
      pincode: cleaned,
      country: postal.country || 'India',
      state: svc.isServiceable && svc.state ? svc.state : postal.state,
      city: svc.isServiceable && svc.city ? svc.city : postal.city,
      district: postal.district,
      localities: postal.localities || [],
      locality: svc.locality || (postal.localities && postal.localities[0]) || '',
      zone: svc.zone || svc.deliveryZone || '',
      assignedWarehouse: svc.assignedWarehouse || svc.warehouseName || null,
      warehouseId: svc.warehouseId || null,
      isServiceable: svc.isServiceable,
      etaMinutes: svc.etaMinutes,
      etaText: svc.etaText,
      expressAvailable: svc.expressAvailable,
      deliveryCharge: svc.deliveryCharge ?? null,
      freeDeliveryThreshold: svc.freeDeliveryThreshold ?? null,
      codEnabled: tenantCfg?.paymentConfig?.codEnabled ?? true,
      codMaxOrderValue: tenantCfg?.paymentConfig?.codMaxOrderValue ?? null,
      message: svc.message,
      source: postal.source,
    };

    return {
      success: true,
      data: payload,
    };
  }

  @Get('bengaluru-zones')
  getBengaluruZones(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const tenant = companyAdminDataService.getTenantConfig(cleanTenant);
    const liveWarehouses = companyAdminDataService.getTenantWarehouses(cleanTenant);
    const hubs =
      liveWarehouses.length > 0
        ? liveWarehouses.map((wh: any) => ({
            id: wh.id,
            name: wh.name,
            city: wh.city || tenant.city,
            pincode: wh.pincode || '',
            status: wh.isActive !== false ? 'ONLINE' : 'OFFLINE',
            capacity: wh.capacity || 'HIGH',
            avgTurnaroundMins: Number(wh.avgDispatchMins || 45),
          }))
        : Object.values(BENGALURU_WAREHOUSES).map((wh) => ({
            id: wh.id,
            name: wh.name,
            status: 'ONLINE',
            capacity: 'HIGH',
            avgTurnaroundMins: wh.avgDispatchMins,
          }));

    return {
      city: tenant.city || 'Bengaluru',
      activeHubs: hubs,
    };
  }
}
