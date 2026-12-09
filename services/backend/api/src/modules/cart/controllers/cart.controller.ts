import {
  Controller,
  Post,
  Get,
  Put,
  Patch,
  Delete,
  Body,
  Query,
  Headers,
  BadRequestException,
  NotFoundException,
  ConflictException,
} from '@nestjs/common';
import { calculateBulkDiscount, calculateCartSummary, normalizeProductPackaging } from '@buildora/utils';
import { dbStore } from '../../../database/store';
import { requireCustomer, verifyCustomerToken } from '../../../common/customer-auth.util';
import { membershipService } from '../../subscriptions/membership.service';
import { checkCustomerCouponEligibility } from '../../checkout/coupon-eligibility.util';
import {
  PlatformCustomerCartModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { isProductCustomerVisible } from '../../products/controllers/products.controller';
import {
  DEFAULT_TENANT_ID,
  DEFAULT_VENDOR_ID,
  vendorProducts,
  vendorRecords,
} from '../../vendors/controllers/vendor.controller';

const completedCartMergeKeys = new Map<string, { at: number; response: any }>();

function resolveCatalogProductRecord(productId: string) {
  const cleanId = String(productId || '').trim();
  const prod =
    (dbStore.products.find((p) => p.id === cleanId || p.slug === cleanId || p.sku === cleanId) as any) ||
    (vendorProducts.find((vp) => vp.id === cleanId || vp.slug === cleanId || vp.sku === cleanId) as any);
  return prod || null;
}

export function resolveCartCatalogEntry(productId: string, variantId?: string, tenantId?: string) {
  const prod = resolveCatalogProductRecord(productId);
  if (!prod || !isProductCustomerVisible(prod, tenantId || DEFAULT_TENANT_ID)) {
    return null;
  }

  const vp = vendorProducts.find((v) => v.id === prod.id || v.sku === prod.sku) as any;
  const vendorId = prod.vendorId || vp?.vendorId || DEFAULT_VENDOR_ID;
  const vendor = vendorRecords.get(vendorId);
  if (vendor && vendor.status !== 'APPROVED' && (vendor.status as string) !== 'ACTIVE') {
    return null;
  }

  const variants = Array.isArray(prod.variants) ? prod.variants : [];
  const variant = variantId
    ? variants.find((v: any) => v.id === variantId || v.sku === variantId)
    : undefined;
  if (variantId && (!variant || variant.isAvailable === false || variant.inStock === false)) {
    return null;
  }

  const totalStock = Number(variant?.stock ?? (prod as any).stock ?? prod.stockCount ?? vp?.stockCount ?? 0);
  const reserved = variant
    ? 0
    : Number((prod as any).reservedStock ?? vp?.reservedStock ?? 0);
  const maxStock = Math.max(0, totalStock - reserved);
  const basePrice = Number(
    variant?.sellingPrice ?? variant?.price ?? prod.sellingPrice ?? prod.price ?? 0
  );
  const mrp = Number(variant?.mrp ?? prod.mrp ?? basePrice);
  const normalizedPkg = normalizeProductPackaging(prod);
  const unit = variant?.unit || variant?.size || variant?.name || normalizedPkg.unit || 'Unit';
  const bulkPricing = Array.isArray(prod.bulkPricing) ? prod.bulkPricing : undefined;
  const moq = Math.max(1, Number(variant?.moq ?? prod.moq ?? 1));
  const rawMaxOrder = Number(variant?.maxOrderQuantity ?? prod.maxOrderQuantity ?? 0);
  const maxOrderQuantity = rawMaxOrder > 0 ? rawMaxOrder : undefined;
  const speeds = Array.isArray(prod.deliverySpeedAvailable) ? prod.deliverySpeedAvailable : [];
  const rawRewardPts =
    variant?.rewardPointsPerUnit ??
    variant?.rewardPoints ??
    prod.rewardPointsPerUnit ??
    prod.rewardPoints ??
    vp?.rewardPointsPerUnit ??
    vp?.rewardPoints ??
    0;
  const rewardPointsPerUnit = Math.max(0, Math.floor(Number(rawRewardPts) || 0));

  return {
    productId: prod.id,
    variantId: variant?.id,
    variantName: variant?.name,
    sku: variant?.sku || prod.sku || prod.id,
    name: variant ? `${prod.name} (${variant.name})` : prod.name,
    slug: prod.slug,
    brand: prod.brand || 'Buildora Verified',
    vendorId,
    vendorName:
      prod.vendorName ||
      vendor?.storeName ||
      vendor?.businessInfo?.businessName ||
      'Buildora Verified Supplier',
    vendorCity: vendor?.businessInfo?.address?.city || 'Bengaluru',
    vendorVerified: vendor
      ? vendor.status === 'APPROVED' || (vendor.status as string) === 'ACTIVE'
      : true,
    image:
      variant?.image ||
      (Array.isArray(prod.images) && prod.images.length > 0 ? prod.images[0] : prod.image || ''),
    unit,
    price: basePrice,
    unitPrice: basePrice,
    effectiveUnitPrice: basePrice,
    mrp,
    gstRate: Number(prod.gstRate ?? 18),
    bulkPricing,
    bulkDiscountPercentage: 0,
    moq,
    maxOrderQuantity,
    maxStock,
    rewardPointsPerUnit,
    inStock: maxStock > 0,
    isAsap60: speeds.some((s: any) => String(s).toUpperCase() === 'ASAP_60'),
    selectedOptions:
      variant?.attributes && typeof variant.attributes === 'object'
        ? variant.attributes
        : variant?.name
          ? { Option: variant.name }
          : undefined,
    category: prod.category || '',
    categorySlug: prod.categorySlug || '',
  };
}

export function revalidateAndNormalizeCart(
  rawItems: any[],
  tenantId: string = DEFAULT_TENANT_ID
): {
  items: any[];
  unavailableItems: any[];
  issues: Array<{
    productId: string;
    variantId?: string;
    code: string;
    message: string;
    previousPrice?: number;
    currentPrice?: number;
    availableStock?: number;
  }>;
  adjustments: string[];
} {
  const mergedMap = new Map<string, any>();
  const unavailableItems: any[] = [];
  const issues: Array<{
    productId: string;
    variantId?: string;
    code: string;
    message: string;
    previousPrice?: number;
    currentPrice?: number;
    availableStock?: number;
  }> = [];
  const adjustments: string[] = [];

  for (const raw of Array.isArray(rawItems) ? rawItems : []) {
    if (!raw || !raw.productId) continue;
    const key = `${raw.productId}::${raw.variantId || ''}`;
    const catalog = resolveCartCatalogEntry(raw.productId, raw.variantId, tenantId);
    if (!catalog || catalog.maxStock <= 0) {
      const code = !catalog ? 'PRODUCT_UNAVAILABLE' : 'OUT_OF_STOCK';
      const reason = !catalog
        ? `${raw.name || raw.productId} is currently unavailable.`
        : `${catalog.name} is currently out of stock.`;
      adjustments.push(`${reason} Please review or remove it.`);
      issues.push({
        productId: String(raw.productId),
        variantId: raw.variantId ? String(raw.variantId) : undefined,
        code,
        message: reason,
        availableStock: 0,
      });
      unavailableItems.push({
        productId: String(raw.productId),
        variantId: raw.variantId ? String(raw.variantId) : undefined,
        variantName: raw.variantName,
        name: catalog?.name || raw.name || String(raw.productId),
        slug: catalog?.slug || raw.slug || String(raw.productId),
        brand: catalog?.brand || raw.brand || '',
        image: catalog?.image || raw.image || '',
        unit: catalog?.unit || raw.unit || 'unit',
        vendorId: catalog?.vendorId || raw.vendorId || DEFAULT_VENDOR_ID,
        vendorName: catalog?.vendorName || raw.vendorName || 'Buildora Verified Supplier',
        price: catalog?.price ?? Number(raw.price ?? raw.effectiveUnitPrice ?? 0),
        effectiveUnitPrice:
          catalog?.effectiveUnitPrice ?? Number(raw.effectiveUnitPrice ?? raw.price ?? 0),
        mrp: catalog?.mrp ?? Number(raw.mrp ?? 0),
        quantity: Math.max(1, Math.floor(Number(raw.quantity || 1))),
        maxStock: 0,
        isAvailable: false,
        issueCode: code,
        issueMessage: reason,
      });
      continue;
    }

    const reqQty = Math.max(1, Math.floor(Number(raw.quantity || 1)));
    const existing = mergedMap.get(key);
    const combinedQty = (existing ? existing.quantity : 0) + reqQty;
    const effectiveCap = catalog.maxOrderQuantity
      ? Math.min(catalog.maxStock, catalog.maxOrderQuantity)
      : catalog.maxStock;
    const minReqQty = Math.min(catalog.moq, effectiveCap);
    const finalQty = Math.max(minReqQty, Math.min(combinedQty, effectiveCap));

    if (finalQty < combinedQty) {
      const msg = `${catalog.name} quantity adjusted to available limit (${effectiveCap}).`;
      adjustments.push(msg);
      issues.push({
        productId: catalog.productId,
        variantId: catalog.variantId,
        code: 'INSUFFICIENT_STOCK',
        message: msg,
        availableStock: effectiveCap,
      });
    } else if (finalQty > combinedQty) {
      const msg = `${catalog.name} adjusted to minimum order quantity (${minReqQty}).`;
      adjustments.push(msg);
      issues.push({
        productId: catalog.productId,
        variantId: catalog.variantId,
        code: 'MIN_QUANTITY_ADJUSTED',
        message: msg,
        availableStock: effectiveCap,
      });
    }

    const bulkDiscountPercentage = calculateBulkDiscount(finalQty, catalog.bulkPricing);
    const discountedUnitPrice = Math.round(
      catalog.price * (1 - bulkDiscountPercentage / 100)
    );

    const prevPrice = Number(raw.effectiveUnitPrice ?? raw.unitPrice ?? 0);
    if (
      prevPrice > 0 &&
      Math.abs(prevPrice - discountedUnitPrice) > 0 &&
      !issues.some((i) => i.productId === catalog.productId && i.variantId === catalog.variantId && i.code === 'PRICE_CHANGED')
    ) {
      const priceMsg = `${catalog.name} unit price updated from ₹${Math.round(prevPrice)} to ₹${discountedUnitPrice}.`;
      adjustments.push(priceMsg);
      issues.push({
        productId: catalog.productId,
        variantId: catalog.variantId,
        code: 'PRICE_CHANGED',
        message: priceMsg,
        previousPrice: Math.round(prevPrice),
        currentPrice: discountedUnitPrice,
        availableStock: effectiveCap,
      });
    }

    mergedMap.set(key, {
      ...catalog,
      quantity: finalQty,
      isAvailable: true,
      bulkDiscountPercentage,
      effectiveUnitPrice: discountedUnitPrice,
      totalPrice: Number((finalQty * discountedUnitPrice).toFixed(2)),
      rewardPointsPerUnit: catalog.rewardPointsPerUnit,
      totalEstimatedRewardPoints: catalog.rewardPointsPerUnit * finalQty,
    });
  }

  return {
    items: Array.from(mergedMap.values()),
    unavailableItems,
    issues,
    adjustments,
  };
}

export function buildCartSummarySnapshot(items: any[], tenantId?: string) {
  if (!Array.isArray(items) || items.length === 0) {
    return {
      subtotal: 0,
      itemDiscount: 0,
      discountedSubtotal: 0,
      mrpTotal: 0,
      mrpSavings: 0,
      couponDiscount: 0,
      deliveryFee: null,
      handlingFee: 0,
      handlingBreakdown: [],
      unloadingFee: 0,
      gstTotal: 0,
      estimatedTotal: 0,
      grandTotal: 0,
      walletUsed: 0,
      payableAmount: 0,
      estimatedRewardPoints: 0,
      itemCount: 0,
      deliveryFeeStatus: 'CALCULATED_AT_CHECKOUT',
    };
  }

  const cleanTenant = tenantId || DEFAULT_TENANT_ID;
  const tenantCfg = companyAdminDataService.getTenantConfig(cleanTenant);
  const calc = calculateCartSummary({
    items,
    coupon: null,
    deliverySpeed: 'ASAP_60',
    freeDeliveryThreshold: Number(tenantCfg?.deliveryConfig?.freeShippingThreshold ?? 1000),
    standardDeliveryFee: Number(tenantCfg?.deliveryConfig?.defaultShippingCharge ?? 199),
    baseUnloadingFee: Number(tenantCfg?.deliveryConfig?.baseUnloadingFee ?? 199),
  });

  const mrpTotal = Math.round(
    items.reduce((acc, it) => {
      const unitMrp = Number(it.mrp ?? it.price ?? it.effectiveUnitPrice ?? 0);
      return acc + unitMrp * Number(it.quantity || 1);
    }, 0)
  );
  const mrpSavings = Math.max(0, mrpTotal - calc.discountedSubtotal);

  return {
    subtotal: calc.subtotal,
    itemDiscount: calc.itemDiscount,
    discountedSubtotal: calc.discountedSubtotal,
    mrpTotal,
    mrpSavings,
    couponDiscount: 0,
    deliveryFee: null,
    handlingFee: calc.handlingFee,
    handlingBreakdown: calc.handlingBreakdown,
    unloadingFee: 0,
    gstTotal: calc.gstTotal,
    estimatedTotal: calc.discountedSubtotal,
    grandTotal: calc.grandTotal,
    walletUsed: 0,
    payableAmount: calc.discountedSubtotal,
    estimatedRewardPoints: Number(calc.estimatedRewardPoints ?? 0),
    itemCount: calc.itemCount,
    freeDeliveryThreshold: Number(tenantCfg?.deliveryConfig?.freeShippingThreshold ?? 1000),
    deliveryFeeStatus: 'CALCULATED_AT_CHECKOUT',
  };
}

@Controller('api/v1')
export class CartController {
  @Post('cart/calculate')
  calculateCart(@Body() body: any, @Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const tenantCfg = companyAdminDataService.getTenantConfig(cleanTenant);

    let coupon = body.coupon;
    if (typeof coupon === 'string') {
      coupon =
        companyAdminDataService
          .getActiveCoupons(cleanTenant)
          .find((c: any) => c.code.toUpperCase() === coupon.toUpperCase()) || null;
    }

    const summary = calculateCartSummary({
      items: body.items || [],
      coupon: coupon || null,
      deliverySpeed: body.deliverySpeed || 'ASAP_60',
      pincode: body.pincode,
      unloadingOptions: body.unloadingOptions,
      walletBalanceToUse: body.walletBalanceToUse || 0,
      freeDeliveryThreshold: Number(tenantCfg?.deliveryConfig?.freeShippingThreshold ?? 1000),
      standardDeliveryFee: Number(tenantCfg?.deliveryConfig?.defaultShippingCharge ?? 199),
      baseUnloadingFee: Number(tenantCfg?.deliveryConfig?.baseUnloadingFee ?? 199),
    });

    return {
      success: true,
      data: summary,
    };
  }

  @Get('coupons')
  listActiveCoupons(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    return {
      success: true,
      data: companyAdminDataService.getActiveCoupons(cleanTenant),
    };
  }

  @Post('coupons/validate')
  validateCoupon(
    @Body() body: { code: string; cartSubtotal?: number },
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const cust = verifyCustomerToken(authHeader);
    const code = (body.code || '').trim().toUpperCase();
    const coupon = dbStore.coupons.find(
      (c: any) => c.code.toUpperCase() === code && (!c.tenantId || c.tenantId === cleanTenant)
    ) as any;
    if (!coupon || coupon.isActive === false) {
      return {
        success: false,
        message: `Coupon code '${code}' is not valid or has been deactivated.`,
      };
    }

    if (coupon.expiryDate && new Date(coupon.expiryDate) < new Date()) {
      return {
        success: false,
        message: `Coupon code '${coupon.code}' has expired.`,
      };
    }

    if (coupon.minMembershipTier) {
      const memCheck = membershipService.isCustomerEligibleForTier(
        cust?.sub,
        coupon.minMembershipTier
      );
      if (!memCheck.eligible) {
        return {
          success: false,
          message:
            memCheck.reason ||
            `Coupon '${coupon.code}' requires Buildora ${coupon.minMembershipTier} membership.`,
        };
      }
    }

    const custElig = checkCustomerCouponEligibility(coupon, {
      customerId: cust?.sub,
      customerPhone: cust?.phone,
    });
    if (!custElig.eligible) {
      return {
        success: false,
        message: custElig.reason || 'This coupon is valid only on your first eligible order.',
      };
    }

    const subtotal = body.cartSubtotal || 0;
    if (subtotal > 0 && subtotal < Number(coupon.minOrderValue || 0)) {
      return {
        success: false,
        message: `Coupon '${coupon.code}' requires a minimum order value of ₹${coupon.minOrderValue}. Current subtotal is ₹${subtotal}.`,
      };
    }

    return {
      success: true,
      message: `Coupon '${coupon.code}' validated successfully!`,
      data: coupon,
    };
  }

  @Get('serviceability/check')
  checkServiceability(
    @Query('pincode') pincode?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    if (!pincode) {
      return { success: false, message: 'Pincode is required' };
    }

    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const cleanCode = pincode.trim();
    const result = companyAdminDataService.checkTenantPincodeServiceability(cleanTenant, cleanCode);

    return {
      success: result.isServiceable,
      data: result,
      ...result,
    };
  }

  @Post('estimators/calculate')
  calculateEstimator(@Body() body: { type: string; params: any }) {
    return {
      success: true,
      data: {
        calculatedAt: new Date().toISOString(),
        input: body,
      },
    };
  }

  // ========================================================
  // AUTHENTICATED SERVER-SIDE CUSTOMER CART & GUEST MERGE
  // ========================================================

  private async ensureCustomerCartLoaded(customerId: string): Promise<any[]> {
    if (dbStore.customerCarts.has(customerId)) {
      return dbStore.customerCarts.get(customerId) || [];
    }
    if (platformPersistenceService.isDbConnected()) {
      try {
        const doc = await PlatformCustomerCartModel.findOne({ customerId }).lean().exec();
        const persisted = doc && Array.isArray((doc as any).items) ? (doc as any).items : [];
        dbStore.customerCarts.set(customerId, persisted);
        return persisted;
      } catch {
        // Fallback safely to empty cart on transient read failure
      }
    }
    dbStore.customerCarts.set(customerId, []);
    return [];
  }

  private async persistCustomerCart(customerId: string, items: any[]) {
    dbStore.customerCarts.set(customerId, items);
    await platformPersistenceService.upsert(PlatformCustomerCartModel, {
      id: `cart-${customerId}`,
      customerId,
      items,
      updatedAt: new Date().toISOString(),
    });
  }

  private buildCartResponsePayload(
    revalidated: ReturnType<typeof revalidateAndNormalizeCart>,
    tenantId?: string,
    extra: Record<string, any> = {}
  ) {
    const summary = buildCartSummarySnapshot(revalidated.items, tenantId);
    return {
      success: true,
      data: {
        items: revalidated.items,
        unavailableItems: revalidated.unavailableItems,
        issues: revalidated.issues,
        adjustments: revalidated.adjustments,
        itemCount: summary.itemCount,
        summary,
        ...extra,
      },
    };
  }

  @Get('cart')
  async getCustomerCart(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const existing = await this.ensureCustomerCartLoaded(cust.sub);
    const revalidated = revalidateAndNormalizeCart(existing, cleanTenant);
    dbStore.customerCarts.set(cust.sub, existing);
    return this.buildCartResponsePayload(revalidated, cleanTenant);
  }

  @Put('cart')
  async saveCustomerCart(
    @Body() body: { items: any[] },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const revalidated = revalidateAndNormalizeCart(body?.items || [], cleanTenant);
    await this.persistCustomerCart(cust.sub, revalidated.items);
    return this.buildCartResponsePayload(revalidated, cleanTenant);
  }

  @Post('cart/items')
  async addCartItem(
    @Body()
    body: {
      productId?: string;
      variantId?: string;
      quantity?: number;
      expectedUnitPrice?: number;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const productId = String(body?.productId || '').trim();
    if (!productId) {
      throw new BadRequestException({ code: 'INVALID_PRODUCT', message: 'Product ID is required.' });
    }

    const rawProd = resolveCatalogProductRecord(productId);
    if (!rawProd || !isProductCustomerVisible(rawProd, cleanTenant)) {
      throw new NotFoundException({
        code: 'PRODUCT_UNAVAILABLE',
        message: 'This product is currently unavailable or unpublished.',
      });
    }

    const variants = Array.isArray(rawProd.variants) ? rawProd.variants : [];
    let resolvedVariantId = body?.variantId?.trim();
    if (!resolvedVariantId && variants.length === 1) {
      resolvedVariantId = String(variants[0].id || '');
    } else if (!resolvedVariantId && variants.length > 1) {
      throw new BadRequestException({
        code: 'VARIANT_REQUIRED',
        message: `Please select a variant for ${rawProd.name}.`,
      });
    }

    const catalog = resolveCartCatalogEntry(rawProd.id, resolvedVariantId, cleanTenant);
    if (!catalog) {
      throw new BadRequestException({
        code: 'PRODUCT_UNAVAILABLE',
        message: 'Selected product or variant is currently unavailable.',
      });
    }
    if (catalog.maxStock <= 0) {
      throw new ConflictException({
        code: 'OUT_OF_STOCK',
        message: `${catalog.name} is currently out of stock.`,
        availableStock: 0,
      });
    }

    const existing = await this.ensureCustomerCartLoaded(cust.sub);
    const existingLine = existing.find(
      (it) =>
        it.productId === catalog.productId &&
        (it.variantId || '') === (catalog.variantId || '')
    );

    const requestedAdd =
      body?.quantity === undefined ? (existingLine ? 1 : catalog.moq) : Math.floor(Number(body.quantity));
    if (!Number.isFinite(requestedAdd) || requestedAdd < 1) {
      throw new BadRequestException({
        code: 'INVALID_QUANTITY',
        message: 'Quantity must be at least 1.',
      });
    }

    const cap = catalog.maxOrderQuantity
      ? Math.min(catalog.maxStock, catalog.maxOrderQuantity)
      : catalog.maxStock;
    const nextQty = existingLine
      ? existingLine.quantity + requestedAdd
      : Math.max(requestedAdd, Math.min(catalog.moq, cap));

    if (!existingLine && requestedAdd < catalog.moq && catalog.moq <= cap) {
      throw new BadRequestException({
        code: 'MIN_QUANTITY_REQUIRED',
        message: `Minimum order quantity for ${catalog.name} is ${catalog.moq}.`,
        minOrderQuantity: catalog.moq,
        availableStock: cap,
      });
    }

    if (nextQty > cap) {
      const reason =
        catalog.maxOrderQuantity && cap === catalog.maxOrderQuantity && cap < catalog.maxStock
          ? `Maximum order limit of ${catalog.maxOrderQuantity} units reached for ${catalog.name}.`
          : `Only ${catalog.maxStock} units available in stock for ${catalog.name}.`;
      throw new ConflictException({
        code: 'INSUFFICIENT_STOCK',
        message: reason,
        availableStock: cap,
        currentPrice: catalog.price,
      });
    }

    const updatedRaw = existingLine
      ? existing.map((it) =>
          it.productId === catalog.productId &&
          (it.variantId || '') === (catalog.variantId || '')
            ? { ...it, ...catalog, quantity: nextQty, effectiveUnitPrice: body?.expectedUnitPrice ?? it.effectiveUnitPrice }
            : it
        )
      : [
          ...existing,
          {
            ...catalog,
            quantity: nextQty,
            effectiveUnitPrice: body?.expectedUnitPrice ?? catalog.price,
          },
        ];

    const revalidated = revalidateAndNormalizeCart(updatedRaw, cleanTenant);
    await this.persistCustomerCart(cust.sub, revalidated.items);
    const updatedLine = revalidated.items.find(
      (it) => it.productId === catalog.productId && (it.variantId || '') === (catalog.variantId || '')
    );
    return this.buildCartResponsePayload(revalidated, cleanTenant, { updatedItem: updatedLine });
  }

  @Patch('cart/items')
  async updateCartItemQuantity(
    @Body() body: { productId?: string; variantId?: string; quantity?: number },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const productId = String(body?.productId || '').trim();
    const variantId = body?.variantId?.trim();
    const qty = Number(body?.quantity);
    if (!productId || !Number.isFinite(qty)) {
      throw new BadRequestException({
        code: 'INVALID_REQUEST',
        message: 'Product ID and numeric quantity are required.',
      });
    }

    const existing = await this.ensureCustomerCartLoaded(cust.sub);
    const targetMatch = (it: any) =>
      (it.productId === productId || it.slug === productId) &&
      (it.variantId || '') === (variantId || '');
    const targetLine = existing.find(targetMatch);
    if (!targetLine) {
      throw new NotFoundException({
        code: 'CART_ITEM_NOT_FOUND',
        message: 'Cart item was not found.',
      });
    }

    if (qty <= 0) {
      const remaining = existing.filter((it) => !targetMatch(it));
      const revalidated = revalidateAndNormalizeCart(remaining, cleanTenant);
      await this.persistCustomerCart(cust.sub, revalidated.items);
      return this.buildCartResponsePayload(revalidated, cleanTenant, { removed: true });
    }

    const catalog = resolveCartCatalogEntry(targetLine.productId, variantId, cleanTenant);
    if (!catalog || catalog.maxStock <= 0) {
      throw new ConflictException({
        code: !catalog ? 'PRODUCT_UNAVAILABLE' : 'OUT_OF_STOCK',
        message: `${targetLine.name || productId} is currently unavailable or out of stock.`,
        availableStock: 0,
      });
    }

    const intQty = Math.floor(qty);
    const cap = catalog.maxOrderQuantity
      ? Math.min(catalog.maxStock, catalog.maxOrderQuantity)
      : catalog.maxStock;
    if (intQty < catalog.moq && catalog.moq <= cap) {
      throw new BadRequestException({
        code: 'MIN_QUANTITY_REQUIRED',
        message: `Minimum order quantity is ${catalog.moq} ${catalog.unit}.`,
        minOrderQuantity: catalog.moq,
        availableStock: cap,
      });
    }
    if (intQty > cap) {
      const reason =
        catalog.maxOrderQuantity && cap === catalog.maxOrderQuantity && cap < catalog.maxStock
          ? `Maximum allowed quantity per order is ${catalog.maxOrderQuantity}.`
          : `Only ${catalog.maxStock} units available in stock for ${catalog.name}.`;
      throw new ConflictException({
        code: 'INSUFFICIENT_STOCK',
        message: reason,
        availableStock: cap,
        currentPrice: catalog.price,
      });
    }

    const nextRaw = existing.map((it) =>
      targetMatch(it)
        ? { ...it, ...catalog, quantity: intQty, effectiveUnitPrice: catalog.price }
        : it
    );
    const revalidated = revalidateAndNormalizeCart(nextRaw, cleanTenant);
    await this.persistCustomerCart(cust.sub, revalidated.items);
    const updatedLine = revalidated.items.find(targetMatch);
    return this.buildCartResponsePayload(revalidated, cleanTenant, { updatedItem: updatedLine });
  }

  @Delete('cart/items')
  async removeCartItem(
    @Query('productId') queryProductId?: string,
    @Query('variantId') queryVariantId?: string,
    @Body() body?: { productId?: string; variantId?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const productId = String(queryProductId || body?.productId || '').trim();
    const variantId = (queryVariantId ?? body?.variantId ?? '').trim();
    if (!productId) {
      throw new BadRequestException({
        code: 'INVALID_REQUEST',
        message: 'Product ID is required to remove cart item.',
      });
    }

    const existing = await this.ensureCustomerCartLoaded(cust.sub);
    const nextRaw = existing.filter(
      (it) =>
        !(
          (it.productId === productId || it.slug === productId) &&
          (it.variantId || '') === variantId
        )
    );
    const revalidated = revalidateAndNormalizeCart(nextRaw, cleanTenant);
    await this.persistCustomerCart(cust.sub, revalidated.items);
    return this.buildCartResponsePayload(revalidated, cleanTenant, { removed: true });
  }

  @Post('cart/merge')
  async mergeGuestCart(
    @Body() body: { guestItems?: any[]; items?: any[]; idempotencyKey?: string },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const cleanTenant = tenantId || DEFAULT_TENANT_ID;
    const idempKey = body?.idempotencyKey?.trim();
    if (idempKey) {
      const cacheKey = `${cust.sub}::${idempKey}`;
      const existingResult = completedCartMergeKeys.get(cacheKey);
      if (existingResult && Date.now() - existingResult.at < 5 * 60 * 1000) {
        return existingResult.response;
      }
    }

    const serverItems = await this.ensureCustomerCartLoaded(cust.sub);
    const guestItems = Array.isArray(body?.guestItems)
      ? body.guestItems
      : Array.isArray(body?.items)
        ? body.items
        : [];

    const revalidated = revalidateAndNormalizeCart([...serverItems, ...guestItems], cleanTenant);
    await this.persistCustomerCart(cust.sub, revalidated.items);
    const response = this.buildCartResponsePayload(revalidated, cleanTenant);

    if (idempKey) {
      completedCartMergeKeys.set(`${cust.sub}::${idempKey}`, {
        at: Date.now(),
        response,
      });
    }
    return response;
  }

  @Delete('cart')
  async clearCustomerCart(@Headers('authorization') authHeader?: string) {
    const cust = requireCustomer(authHeader);
    await this.persistCustomerCart(cust.sub, []);
    return {
      success: true,
      data: {
        items: [],
        unavailableItems: [],
        issues: [],
        adjustments: [],
        itemCount: 0,
        summary: buildCartSummarySnapshot([]),
      },
    };
  }
}
