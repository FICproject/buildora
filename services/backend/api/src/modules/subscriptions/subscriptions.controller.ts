import {
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Param,
  Post,
  Query,
} from '@nestjs/common';
import {
  requireCustomer,
  verifyCustomerToken,
} from '../../common/customer-auth.util';
import { DEFAULT_TENANT_ID } from '../vendors/controllers/vendor.controller';
import { membershipService } from './membership.service';

@Controller('api/v1/membership')
export class SubscriptionsController {
  @Get('plans')
  getPlans(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = verifyCustomerToken(authHeader);
    const tenantId = headerTenantId || cust?.tenantId || DEFAULT_TENANT_ID;
    const data = membershipService.getPlansWithEligibility(cust?.sub, tenantId);
    return {
      success: true,
      data,
    };
  }

  @Get('benefits')
  getBenefits(
    @Query('tier') tier?: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = verifyCustomerToken(authHeader);
    const tenantId = headerTenantId || cust?.tenantId || DEFAULT_TENANT_ID;
    const plans = membershipService.getTenantPlans(tenantId);
    const current = cust?.sub ? membershipService.getCustomerMembership(cust.sub) : null;

    const cleanTier = tier?.trim().toUpperCase();
    const filtered = cleanTier
      ? plans.filter((p) => p.code === cleanTier)
      : plans;

    const tierMap = new Map<string, { id: string; title: string; description: string; category: string; appliesToTiers: Set<string>; restrictionNote?: string }>();
    for (const plan of filtered) {
      for (const benefit of plan.benefits || []) {
        const key = String(benefit.title || benefit.id || '').trim();
        if (!key) continue;
        if (!tierMap.has(key)) {
          tierMap.set(key, {
            id: benefit.id || `ben-${tierMap.size + 1}`,
            title: key,
            description: benefit.description || `Included in ${plan.name} (${plan.validityDays} days validity).`,
            category: benefit.category || 'PRIVILEGE',
            appliesToTiers: new Set<string>([plan.code]),
            restrictionNote: benefit.restrictionNote,
          });
        } else {
          tierMap.get(key)!.appliesToTiers.add(plan.code);
        }
      }
    }

    const structuredBenefits = Array.from(tierMap.values()).map((item) => ({
      id: item.id,
      title: item.title,
      description: item.description,
      category: item.category,
      appliesToTiers: Array.from(item.appliesToTiers),
      restrictionNote: item.restrictionNote,
      isActive: true,
    }));

    return {
      success: true,
      data: {
        currentTier: current?.status === 'ACTIVE' ? current.planCode : null,
        benefits: structuredBenefits,
        tiers: filtered.map((p) => ({
          planCode: p.code,
          planName: p.name,
          benefits: p.benefits,
          announcements: p.announcements,
          isCurrentPlan: current?.status === 'ACTIVE' && current.planCode === p.code,
        })),
      },
    };
  }

  @Get('status')
  getStatus(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tenantId = headerTenantId || cust.tenantId || DEFAULT_TENANT_ID;
    return {
      success: true,
      data: membershipService.getStatusPayload(cust.sub, tenantId),
    };
  }

  @Get('history')
  getHistory(
    @Headers('authorization') authHeader?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string
  ) {
    const cust = requireCustomer(authHeader);
    const res = membershipService.getCustomerHistory({
      customerId: cust.sub,
      page: Number(page) || 1,
      limit: Number(limit) || 20,
    });
    return {
      success: true,
      data: res.items,
      meta: res.meta,
    };
  }

  @Get('history/:transactionId')
  getTransactionDetail(
    @Param('transactionId') transactionId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tx = membershipService.findTransaction({ transactionId });
    if (!tx) {
      throw new NotFoundException('Membership transaction not found.');
    }
    if (tx.customerId !== cust.sub) {
      throw new ForbiddenException('Unauthorized access to membership transaction.');
    }
    return {
      success: true,
      data: tx,
    };
  }

  @Post('purchase/create-order')
  async createPurchaseOrder(
    @Body()
    body: {
      planCode?: string;
      action?: string;
      idempotencyKey?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('idempotency-key') idempotencyHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const data = await membershipService.createPurchaseOrder({
      customer: cust,
      planCode: body?.planCode || '',
      action: body?.action || 'PURCHASE',
      idempotencyKey: idempotencyHeader || body?.idempotencyKey,
      tenantId: headerTenantId || cust.tenantId || DEFAULT_TENANT_ID,
    });
    return {
      success: true,
      duplicatePrevented: Boolean((data as any).duplicatePrevented),
      data,
    };
  }

  @Post('purchase/verify')
  async verifyPurchase(
    @Body()
    body: {
      transactionId?: string;
      razorpayOrderId?: string;
      razorpayPaymentId?: string;
      razorpaySignature?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const res = await membershipService.verifyAndActivatePayment({
      customerId: cust.sub,
      transactionId: body?.transactionId || '',
      razorpayOrderId: body?.razorpayOrderId || '',
      razorpayPaymentId: body?.razorpayPaymentId || '',
      razorpaySignature: body?.razorpaySignature || '',
    });
    return {
      success: true,
      data: res,
    };
  }

  @Post('purchase/fail')
  async failPurchase(
    @Body()
    body: {
      transactionId?: string;
      razorpayOrderId?: string;
      razorpayPaymentId?: string;
      cancelled?: boolean;
      reason?: string;
    },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tx = membershipService.findTransaction({
      transactionId: body?.transactionId,
      razorpayOrderId: body?.razorpayOrderId,
    });
    if (!tx) {
      return { success: true, data: null };
    }
    if (tx.customerId !== cust.sub) {
      throw new ForbiddenException('Unauthorized access to membership transaction.');
    }
    const updated = await membershipService.failOrCancelTransaction({
      tx,
      cancelled: Boolean(body?.cancelled),
      reason: body?.reason,
      razorpayPaymentId: body?.razorpayPaymentId,
    });
    return {
      success: true,
      data: updated,
    };
  }

  @Get('purchase/reconcile/:transactionId')
  async reconcilePurchase(
    @Param('transactionId') transactionId: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const data = await membershipService.reconcileTransaction(
      cust.sub,
      transactionId
    );
    return {
      success: true,
      data,
    };
  }

  // Direct client-side activation is blocked strictly
  @Post('activate')
  blockDirectActivation(@Headers('authorization') authHeader?: string) {
    requireCustomer(authHeader);
    throw new ForbiddenException(
      'Direct membership activation is disabled. Membership activates strictly after Razorpay payment verification.'
    );
  }
}
