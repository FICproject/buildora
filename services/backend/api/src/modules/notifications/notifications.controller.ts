import {
  BadRequestException,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  Patch,
  Post,
  Put,
  Param,
  Query,
  Body,
  Headers,
  UnauthorizedException,
  NotFoundException,
} from '@nestjs/common';
import { verifyCustomerToken } from '../../common/customer-auth.util';
import { companyAdminSecurityService } from '../company-admin/services/company-admin-security.service';
import { verifyDeliveryPartnerAccessToken } from '../delivery-partners/delivery-partner-auth.util';
import { vendorSecurityService } from '../vendors/services/vendor-security.service';
import {
  NotificationRecipientRole,
  platformNotificationService,
} from './platform-notification.service';

@Controller('api/v1/notifications')
export class NotificationsController {
  private resolveCaller(
    authHeader?: string,
    tenantHeader?: string,
    portalHint?: string
  ): { tenantId: string; role: NotificationRecipientRole; recipientId: string } {
    const tenantId = tenantHeader || 'tenant-buildora-blr';
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new UnauthorizedException('Authorization bearer token is required.');
    }

    if (portalHint === 'COMPANY_ADMIN' || !portalHint) {
      try {
        const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
        return { tenantId: admin.tenantId, role: 'ADMIN', recipientId: admin.sub };
      } catch {
        if (portalHint === 'COMPANY_ADMIN') {
          throw new UnauthorizedException('Invalid Company Admin token.');
        }
      }
    }

    if (portalHint === 'VENDOR' || !portalHint) {
      const vendor = vendorSecurityService.verifyToken(authHeader);
      if (vendor?.vendorId) {
        return { tenantId, role: 'VENDOR', recipientId: vendor.vendorId };
      } else if (portalHint === 'VENDOR') {
        throw new UnauthorizedException('Invalid Vendor token.');
      }
    }

    if (portalHint === 'DELIVERY_PARTNER' || !portalHint) {
      const rawToken = authHeader.slice(7).trim();
      const partner = verifyDeliveryPartnerAccessToken(rawToken);
      if (partner?.partnerId) {
        return {
          tenantId: partner.tenantId || tenantId,
          role: 'DELIVERY_PARTNER',
          recipientId: partner.partnerId,
        };
      } else if (portalHint === 'DELIVERY_PARTNER') {
        throw new UnauthorizedException('Invalid Delivery Partner token.');
      }
    }

    const customer = verifyCustomerToken(authHeader);
    if (customer?.sub) {
      return {
        tenantId: customer.tenantId || tenantId,
        role: 'CUSTOMER',
        recipientId: customer.sub,
      };
    }

    throw new UnauthorizedException('Invalid or expired session token.');
  }

  @Get()
  list(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string,
    @Query('unreadOnly') unreadOnly?: string,
    @Query('readStatus') readStatus?: string,
    @Query('type') type?: string,
    @Query('search') search?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const data = platformNotificationService.listForRecipient(
      caller.tenantId,
      caller.role,
      caller.recipientId,
      {
        unreadOnly: unreadOnly === 'true',
        readStatus,
        type,
        search,
        page: page ? Number(page) : undefined,
        limit: limit ? Number(limit) : undefined,
      }
    );
    return { success: true, data };
  }

  @Get('unread-count')
  unreadCount(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const data = platformNotificationService.listForRecipient(
      caller.tenantId,
      caller.role,
      caller.recipientId,
      { unreadOnly: true }
    );
    return { success: true, data: { unreadCount: data.unreadCount } };
  }

  @Post('device-token')
  async registerDeviceToken(
    @Body()
    body: {
      token?: string;
      platform?: string;
      deviceId?: string;
      appVersion?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const token = String(body?.token || '').trim();
    if (token.length < 10) {
      throw new BadRequestException('A valid FCM device token is required.');
    }
    const { record, fcmServerConfigured } =
      await platformNotificationService.registerDeviceToken({
        tenantId: caller.tenantId,
        recipientRole: caller.role,
        recipientId: caller.recipientId,
        token,
        platform: body?.platform,
        deviceId: body?.deviceId,
        appVersion: body?.appVersion,
      });
    return {
      success: true,
      data: {
        registered: true,
        id: record.id,
        platform: record.platform,
        fcmServerConfigured,
        updatedAt: record.updatedAt,
      },
    };
  }

  @Delete('device-token')
  async deregisterDeviceToken(
    @Body() body?: { token?: string },
    @Query('token') queryToken?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const deactivatedCount =
      await platformNotificationService.deregisterDeviceToken({
        tenantId: caller.tenantId,
        recipientRole: caller.role,
        recipientId: caller.recipientId,
        token: body?.token || queryToken,
      });
    return {
      success: true,
      data: { deregistered: true, deactivatedCount },
    };
  }

  @Patch(':id/read')
  async markRead(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const updated = await platformNotificationService.markRead(
      id,
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    if (!updated) {
      throw new NotFoundException('Notification not found for current account.');
    }
    return { success: true, data: updated };
  }

  @Post('mark-all-read')
  async markAllRead(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const count = await platformNotificationService.markAllRead(
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    return { success: true, data: { markedCount: count } };
  }

  @Delete('clear-read')
  async clearRead(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const clearedCount = await platformNotificationService.clearRead(
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    return { success: true, data: { clearedCount } };
  }

  @Delete('clear-all')
  async clearAll(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const clearedCount = await platformNotificationService.clearAll(
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    return { success: true, data: { clearedCount } };
  }

  @Delete(':id')
  async clearOne(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const cleared = await platformNotificationService.clearOne(
      id,
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    if (!cleared) {
      throw new NotFoundException('Notification not found for current account.');
    }
    return { success: true, data: cleared };
  }

  @Get('preferences')
  getPreferences(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const data = platformNotificationService.getPreferences(
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    return { success: true, data };
  }

  @Put('preferences')
  async updatePreferences(
    @Body() body: Record<string, any>,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const data = await platformNotificationService.updatePreferences(
      caller.tenantId,
      caller.role,
      caller.recipientId,
      body || {}
    );
    return { success: true, data };
  }

  @Get(':id')
  getById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('x-portal') portalHint?: string
  ) {
    const caller = this.resolveCaller(authHeader, tenantId, portalHint);
    const res = platformNotificationService.getByIdForRecipient(
      id,
      caller.tenantId,
      caller.role,
      caller.recipientId
    );
    if (res.status === 'FORBIDDEN') {
      throw new ForbiddenException('Access denied: notification belongs to another account.');
    }
    if (res.status === 'NOT_FOUND' || !res.record) {
      throw new NotFoundException('Notification not found for current account.');
    }
    return { success: true, data: res.record };
  }
}
