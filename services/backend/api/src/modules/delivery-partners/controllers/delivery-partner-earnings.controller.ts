import {
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Param,
  Query,
} from '@nestjs/common';
import { requireDeliveryPartner } from '../delivery-partner-auth.util';
import { deliveryPartnerEarningsService } from '../services/delivery-partner-earnings.service';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService,
} from '../services/delivery-partner-persistence.service';

@Controller('api/v1/delivery-partner/earnings')
export class DeliveryPartnerEarningsController {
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
    const statusApproved =
      partner.status === 'APPROVED' || partner.status === 'ACTIVE';
    const kycApproved =
      partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';
    if (!statusApproved || !kycApproved) {
      throw new ForbiddenException(
        'KYC verification and Admin approval are required before accessing Earnings.'
      );
    }
    return partner;
  }

  @Get('summary')
  async getSummary(
    @Query('period') period?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.getSummary(partner, {
      period,
      from,
      to,
    });
  }

  @Get('deliveries')
  async listDeliveryEarnings(
    @Query('status') status?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('search') search?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.listDeliveryEarnings(partner, {
      status,
      from,
      to,
      search,
      page,
      limit,
    });
  }

  @Get('deliveries/:id')
  async getDeliveryEarningDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.getDeliveryEarningDetail(partner, id);
  }

  @Get('wallet')
  async getWallet(
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.getWallet(partner, {
      from,
      to,
      page,
      limit,
    });
  }

  @Get('settlements')
  async listSettlements(
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.listSettlements(partner, {
      status,
      search,
      from,
      to,
      page,
      limit,
    });
  }

  @Get('settlements/:id')
  async getSettlementDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.getSettlementDetail(partner, id);
  }

  @Get('transactions')
  async listTransactions(
    @Query('type') type?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.listTransactions(partner, {
      type,
      from,
      to,
      page,
      limit,
    });
  }

  @Get('incentives')
  async listIncentives(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.listIncentives(partner);
  }

  @Get('bank-account')
  async getBankAccount(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return deliveryPartnerEarningsService.getBankAccount(partner);
  }
}
