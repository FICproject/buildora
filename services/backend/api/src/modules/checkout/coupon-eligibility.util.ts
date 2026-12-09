import { dbStore } from '../../database/store';

function normalizeMobile(phone?: string): string {
  const digits = String(phone || '').replace(/\D/g, '');
  return digits.length >= 10 ? digits.slice(-10) : digits;
}

export function isFirstOrderOnlyCoupon(coupon: any): boolean {
  if (!coupon) return false;
  if (coupon.firstOrderOnly === true) return true;
  return String(coupon.code || '').trim().toUpperCase() === 'BUILD60';
}

export function isQualifyingCustomerOrder(order: any): boolean {
  if (!order) return false;
  const status = String(order.status || '').toUpperCase();
  const payStatus = String(order.paymentStatus || '').toUpperCase();
  if (
    status === 'CANCELLED' ||
    status === 'FAILED' ||
    status === 'PAYMENT_FAILED' ||
    status === 'REJECTED' ||
    payStatus === 'FAILED'
  ) {
    return false;
  }
  // Unpaid online checkout attempts that never completed payment must not burn a first-order coupon
  if (status === 'PENDING_PAYMENT' && payStatus === 'PENDING') {
    return false;
  }
  return true;
}

export function checkCustomerCouponEligibility(
  coupon: any,
  identity: { customerId?: string; customerPhone?: string }
): { eligible: boolean; reason?: string } {
  if (!coupon) {
    return { eligible: false, reason: 'Coupon not found.' };
  }

  const custId = String(identity.customerId || '').trim();
  const normPhone = normalizeMobile(identity.customerPhone);
  if (!custId && !normPhone) {
    return { eligible: true };
  }

  const customerOrders = (dbStore.orders || []).filter((o: any) => {
    if (!isQualifyingCustomerOrder(o)) return false;
    if (custId && o.customerId === custId) return true;
    if (normPhone) {
      const orderPhone = normalizeMobile(o.customerPhone || o.deliveryAddress?.mobile);
      if (orderPhone && orderPhone === normPhone) return true;
    }
    return false;
  });

  const codeUpper = String(coupon.code || '').trim().toUpperCase();
  const priorCouponUses = customerOrders.filter(
    (o: any) => String(o.couponCode || '').trim().toUpperCase() === codeUpper
  );

  if (isFirstOrderOnlyCoupon(coupon)) {
    if (customerOrders.length > 0 || priorCouponUses.length > 0) {
      return {
        eligible: false,
        reason: 'This coupon is valid only on your first eligible order.',
      };
    }
  }

  const perUserLimit = Number(coupon.usageLimitPerCustomer ?? coupon.maxRedemptionsPerUser ?? 0);
  if (perUserLimit > 0 && priorCouponUses.length >= perUserLimit) {
    return {
      eligible: false,
      reason: `You have already redeemed coupon '${codeUpper}'.`,
    };
  }

  return { eligible: true };
}
