import { Controller, Post, Body, Headers } from '@nestjs/common';
import { verifyCustomerToken } from '../../../common/customer-auth.util';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';
import { CheckoutPricingInput, validateAndPriceCheckout } from '../checkout-pricing.util';

export type CheckoutValidatePayload = CheckoutPricingInput;

@Controller('api/v1/checkout')
export class CheckoutController {
  @Post('validate')
  validateCheckout(
    @Body() body: CheckoutValidatePayload,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = verifyCustomerToken(authHeader);
    const res = validateAndPriceCheckout(
      { ...body, customerId: cust?.sub || body.customerId },
      tenantId || cust?.tenantId || DEFAULT_TENANT_ID
    );
    if (!res.success) {
      return {
        success: false,
        errors: res.errors,
      };
    }

    return {
      success: true,
      data: {
        summary: res.summary,
        validatedItems: res.validatedItems,
        vendorGroups: res.vendorGroups,
        serviceability: res.serviceability,
        codConfig: res.codConfig,
        walletConfig: res.walletConfig,
        coupon: res.coupon,
        deliverySpeed: body.deliverySpeed || 'ASAP_60',
        payableAmount: res.payableAmount,
        estimatedRewardPoints: res.estimatedRewardPoints,
      },
    };
  }
}
