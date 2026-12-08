import {
  Controller,
  Get,
  Post,
  Body,
  Header,
  Headers,
  Param,
  Query,
  BadRequestException,
  NotFoundException
} from '@nestjs/common';
import { dbStore } from '../../../database/store';
import {
  CATEGORY_ATTRIBUTE_TEMPLATES,
  LEGACY_CATEGORY_SLUG_ALIASES,
  LEGACY_PRODUCT_TYPE_SLUG_ALIASES,
  extractProductValuesForDimension,
  filterConfigsToDimensions,
  getAttributeTemplatesForCategory,
} from '@buildora/constants';
import { normalizeProductPackaging } from '@buildora/utils';
import { vendorRecords, vendorProducts, vendorPromotions } from '../../vendors/controllers/vendor.controller';
import { taxonomyService } from '../../catalogue/services/taxonomy.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';

export function filterEligibleNewLaunchProducts<
  T extends { id?: string; productTypeId?: string; newLaunchCollectionId?: string; isNewLaunch?: boolean }
>(products: T[], tenantId: string, collectionNeedle?: string): T[] {
  const cleanTenant = tenantId || 'tenant-buildora-blr';
  const activeCollections = taxonomyService.getNewLaunchCollections(cleanTenant, true);

  if (collectionNeedle && collectionNeedle.trim()) {
    const needle = collectionNeedle.trim().toLowerCase();
    const matched = activeCollections.find(
      (c) => c.slug.toLowerCase() === needle || c.id.toLowerCase() === needle
    );
    if (!matched) return [];
    const curatedSet = new Set(matched.productIds || []);
    const mappedTypeIds = new Set(
      (matched.categoryMappings || [])
        .filter((m) => m.childCategoryId)
        .map((m) => m.childCategoryId!)
    );
    return products.filter(
      (p) =>
        (p.id && curatedSet.has(p.id)) ||
        p.newLaunchCollectionId === matched.id ||
        Boolean(p.productTypeId && mappedTypeIds.has(p.productTypeId))
    );
  }

  const activeCollectionIds = new Set(activeCollections.map((c) => c.id));
  const curatedIds = new Set(activeCollections.flatMap((c) => c.productIds || []));
  const mappedTypeIds = new Set(
    activeCollections
      .flatMap((c) => c.categoryMappings || [])
      .filter((m) => m.childCategoryId)
      .map((m) => m.childCategoryId!)
  );

  return products.filter(
    (p) =>
      Boolean(p.isNewLaunch) ||
      (p.id ? curatedIds.has(p.id) : false) ||
      Boolean(p.newLaunchCollectionId && activeCollectionIds.has(p.newLaunchCollectionId)) ||
      Boolean(p.productTypeId && mappedTypeIds.has(p.productTypeId))
  );
}

export function filterEligibleDealProducts<
  T extends { id?: string; vendorProductId?: string; mrp?: number; price?: number }
>(products: T[], tenantId: string): T[] {
  const cleanTenant = tenantId || 'tenant-buildora-blr';
  const now = Date.now();
  const activePromoProductIds = new Set<string>();

  for (const promo of vendorPromotions as any[]) {
    if (promo.tenantId && promo.tenantId !== cleanTenant) continue;
    if (promo.status !== 'ACTIVE') continue;
    const startMs = promo.startDate ? new Date(promo.startDate).getTime() : NaN;
    const endMs = promo.endDate ? new Date(promo.endDate).getTime() : NaN;
    if (!Number.isNaN(startMs) && startMs > now) continue;
    if (!Number.isNaN(endMs) && endMs < now) continue;
    for (const pid of promo.applicableProductIds || []) {
      if (pid) activePromoProductIds.add(String(pid));
    }
  }

  return products.filter(
    (p) =>
      Number(p.mrp || 0) > Number(p.price || 0) ||
      Boolean(p.id && activePromoProductIds.has(p.id)) ||
      Boolean(p.vendorProductId && activePromoProductIds.has(p.vendorProductId))
  );
}

const MAX_SEARCH_QUERY_LENGTH = 120;

function normalizeValidatedSearch(raw?: string): string {
  if (!raw) return '';
  const trimmed = raw.trim();
  if (trimmed.length > MAX_SEARCH_QUERY_LENGTH) {
    throw new BadRequestException(`Search query cannot exceed ${MAX_SEARCH_QUERY_LENGTH} characters.`);
  }
  return trimmed.toLowerCase();
}

function parseValidatedNonNegativePrice(raw: string | undefined, fieldLabel: string): number | undefined {
  if (raw === undefined || raw === '') return undefined;
  const num = Number(raw);
  if (!Number.isFinite(num) || num < 0) {
    throw new BadRequestException(`${fieldLabel} must be a non-negative number.`);
  }
  return num;
}

export function matchesProductSearch(p: any, needle: string): boolean {
  if (!needle) return true;
  const fields = [
    p.name,
    p.brand,
    p.sku,
    p.id,
    p.category,
    p.childCategoryName,
    p.mainCategoryName,
    p.subcategory,
    p.productTypeName,
    ...(p.specifications && typeof p.specifications === 'object' ? Object.values(p.specifications) : []),
    ...(p.categoryAttributes && typeof p.categoryAttributes === 'object' ? Object.values(p.categoryAttributes) : []),
  ];
  return fields.some((val) => val !== undefined && val !== null && String(val).toLowerCase().includes(needle));
}

export function buildVendorProductLookup() {
  const byKey = new Map<string, any>();
  for (const v of vendorProducts as any[]) {
    if (v?.id) byKey.set(`id:${v.id}`, v);
    if (v?.sku) byKey.set(`sku:${v.sku}`, v);
  }
  return byKey;
}

export function findVendorProduct(p: any, lookup?: Map<string, any>): any {
  if (lookup) {
    return (p?.id ? lookup.get(`id:${p.id}`) : undefined) || (p?.sku ? lookup.get(`sku:${p.sku}`) : undefined);
  }
  return vendorProducts.find((v) => v.id === p.id || v.sku === p.sku) as any;
}

export function toCompactProductSummary(p: any) {
  const pkg = normalizeProductPackaging(p);
  const images = Array.isArray(p.images) ? p.images.slice(0, 1) : [];
  const rawVariants = Array.isArray(p.variants)
    ? p.variants.slice(0, 2).map((v: any) => ({ id: v?.id }))
    : undefined;
  return {
    id: p.id,
    name: p.name,
    slug: p.slug,
    brand: p.brand,
    images,
    imageUrl: p.imageUrl,
    price: p.price,
    mrp: p.mrp,
    discount: p.discount,
    rating: p.rating,
    reviewCount: p.reviewCount,
    unit: pkg.unit || p.unit,
    packSize: pkg.packSize || p.packSize,
    availableStock: p.availableStock,
    stockCount: p.stockCount,
    inStock: p.inStock,
    deliverySpeedAvailable: p.deliverySpeedAvailable,
    isBestSeller: p.isBestSeller,
    isDealOfTheDay: p.isDealOfTheDay,
    isNewLaunch: p.isNewLaunch,
    newLaunchCollectionId: p.newLaunchCollectionId,
    productTypeId: p.productTypeId,
    childCategoryName: p.childCategoryName,
    childCategorySlug: p.childCategorySlug,
    category: p.category,
    categorySlug: p.categorySlug,
    moq: p.moq,
    maxOrderQuantity: p.maxOrderQuantity,
    rewardPointsPerUnit: Math.max(0, Math.floor(Number(p.rewardPointsPerUnit ?? p.rewardPoints ?? 0) || 0)),
    rewardPoints: Math.max(0, Math.floor(Number(p.rewardPointsPerUnit ?? p.rewardPoints ?? 0) || 0)),
    variants: rawVariants,
    vendorId: p.vendorId,
    vendorName: p.vendorName,
    isActive: p.isActive,
    isSuspended: p.isSuspended,
    approvalStatus: p.approvalStatus,
  };
}

function computeSeededOrderHash(seed: string, productId: string): number {
  const input = `${seed}:${productId}`;
  let hash = 2166136261;
  for (let i = 0; i < input.length; i++) {
    hash ^= input.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
}

export function isProductCustomerVisible(
  p: any,
  tenantId = 'tenant-buildora-blr',
  vpLookup?: Map<string, any>
): boolean {
  if (!p) return false;
  if (p.tenantId && tenantId && p.tenantId !== tenantId) return false;
  if (p.isActive === false || p.isDeleted === true) return false;
  if (p.isSuspended === true) return false;
  if (p.isPublished === false) return false;
  const pubStatus = String(p.publishStatus || '').toUpperCase();
  if (pubStatus && pubStatus !== 'PUBLISHED') return false;
  if (p.approvalStatus && p.approvalStatus !== 'APPROVED') return false;

  const vp = findVendorProduct(p, vpLookup);
  if (vp) {
    if (vp.isActive === false || vp.isSuspended === true) return false;
    if (vp.approvalStatus && vp.approvalStatus !== 'APPROVED') return false;
  }

  const vendorId = p.vendorId || vp?.vendorId;
  if (vendorId) {
    const vendor = vendorRecords.get(vendorId);
    if (vendor && vendor.status !== 'APPROVED' && (vendor.status as string) !== 'ACTIVE') {
      return false;
    }
  }

  if (!taxonomyService.isProductCategoryHierarchyActive(p, tenantId || 'tenant-buildora-blr')) {
    return false;
  }
  return true;
}

export function enrichStorefrontProduct(
  p: any,
  tenantId = 'tenant-buildora-blr',
  vpLookup?: Map<string, any>
) {
  const vp = findVendorProduct(p, vpLookup);
  const vendorId = p.vendorId || vp?.vendorId || 'vnd-apex-01';
  const vendor = vendorRecords.get(vendorId);
  const totalStock = Number(p.stockCount ?? vp?.stockCount ?? 0);
  const reserved = Number(p.reservedStock ?? vp?.reservedStock ?? 0);
  const availableStock = Math.max(0, totalStock - reserved);
  const hierarchy = taxonomyService.resolveAndValidateProductTaxonomy(p, {
    strictChildMatch: false,
    tenantId,
  });

  const {
    auditLogs: _auditLogs,
    versionHistory: _versionHistory,
    pendingRevision: _pendingRevision,
    commissionRate: _commissionRate,
    commissionAmount: _commissionAmount,
    netPayout: _netPayout,
    costPrice: _costPrice,
    vendorCost: _vendorCost,
    purchasePrice: _purchasePrice,
    margin: _margin,
    marginPercent: _marginPercent,
    lowStockThreshold: _lowStockThreshold,
    revisionStatus: _revisionStatus,
    hasPendingChanges: _hasPendingChanges,
    rejectedBy: _rejectedBy,
    rejectedAt: _rejectedAt,
    rejectionReason: _rejectionReason,
    ...publicProduct
  } = p;

  return normalizeProductPackaging({
    ...publicProduct,
    mainCategoryId: hierarchy.mainCategoryId || p.mainCategoryId,
    mainCategorySlug: hierarchy.mainCategorySlug || p.mainCategorySlug,
    mainCategoryName: hierarchy.mainCategoryName || p.mainCategoryName,
    childCategoryId: hierarchy.childCategoryId || p.childCategoryId,
    childCategorySlug: hierarchy.childCategorySlug || p.childCategorySlug,
    childCategoryName: hierarchy.childCategoryName || p.childCategoryName,
    productTypeId: hierarchy.productTypeId || p.productTypeId,
    productTypeSlug: hierarchy.productTypeSlug || p.productTypeSlug,
    productTypeName: hierarchy.productTypeName || p.productTypeName,
    brandId: p.brandId || hierarchy.brandId,
    categoryId: hierarchy.childCategoryId || p.categoryId,
    categorySlug: hierarchy.childCategorySlug || p.categorySlug,
    category: hierarchy.childCategoryName || p.category,
    subcategoryId: hierarchy.productTypeId || p.subcategoryId,
    subcategorySlug: hierarchy.productTypeSlug || p.subcategorySlug,
    subcategory: hierarchy.productTypeName || p.subcategory,
    categoryAttributes: p.categoryAttributes || vp?.categoryAttributes || {},
    specifications: p.specifications || vp?.specifications || {},
    highlights: Array.isArray(p.highlights) ? p.highlights : (Array.isArray(vp?.highlights) ? vp.highlights : []),
    descriptionHtml: p.descriptionHtml || vp?.descriptionHtml || undefined,
    imageItems: Array.isArray(p.imageItems) ? p.imageItems : (Array.isArray(vp?.imageItems) ? vp.imageItems : undefined),
    primaryImageId: p.primaryImageId || vp?.primaryImageId || undefined,
    faqs: Array.isArray(p.faqs) ? p.faqs : (Array.isArray(vp?.faqs) ? vp.faqs : []),
    returnPolicy: p.returnPolicy || vp?.returnPolicy || undefined,
    returnExchangePolicy: p.returnExchangePolicy || vp?.returnExchangePolicy || undefined,
    moq: p.moq ?? vp?.moq ?? 1,
    rewardPointsPerUnit: Math.max(0, Math.floor(Number(p.rewardPointsPerUnit ?? vp?.rewardPointsPerUnit ?? p.rewardPoints ?? vp?.rewardPoints ?? 0) || 0)),
    rewardPoints: Math.max(0, Math.floor(Number(p.rewardPointsPerUnit ?? vp?.rewardPointsPerUnit ?? p.rewardPoints ?? vp?.rewardPoints ?? 0) || 0)),
    vendorId,
    vendorName: p.vendorName || vendor?.storeName || vendor?.businessInfo?.businessName || 'Buildora Verified Supplier',
    vendorCity: vendor?.businessInfo?.address?.city || 'Bengaluru',
    vendorVerified: vendor ? vendor.status === 'APPROVED' || (vendor.status as string) === 'ACTIVE' : true,
    reservedStock: reserved,
    availableStock,
    inStock: availableStock > 0 && p.isActive !== false
  });
}

@Controller('api/v1')
export class ProductsController {
  private buildDynamicAttributeTemplates(tenantId?: string) {
    const merged: Record<string, any[]> = { ...CATEGORY_ATTRIBUTE_TEMPLATES };
    const attrs = companyAdminDataService.attributes.filter(
      (a) => !tenantId || !a.tenantId || a.tenantId === tenantId
    );
    for (const attr of attrs) {
      const catKey = (attr.categoryName || 'general').toLowerCase().replace(/[^a-z0-9]+/g, '-');
      const existing = merged[catKey] ? [...merged[catKey]] : [];
      if (!existing.some((x) => x.name?.toLowerCase() === attr.name.toLowerCase())) {
        existing.push({
          name: attr.name,
          code: attr.code,
          uiType: 'pills',
          options: attr.values || [],
          required: Boolean(attr.isRequired),
        });
      }
      merged[catKey] = existing;
    }
    return merged;
  }

  @Get('categories/:slug/attribute-templates')
  getCategoryAttributeTemplates(@Param('slug') slug: string) {
    const all = this.buildDynamicAttributeTemplates();
    const templates = all[slug.toLowerCase()] || getAttributeTemplatesForCategory(slug);
    return {
      success: true,
      categorySlug: slug,
      data: templates
    };
  }

  @Get('category-attribute-templates')
  getAllCategoryAttributeTemplates(@Query('category') category?: string) {
    const all = this.buildDynamicAttributeTemplates();
    if (category) {
      return {
        success: true,
        data: all[category.toLowerCase()] || getAttributeTemplatesForCategory(category)
      };
    }
    return {
      success: true,
      data: all
    };
  }
  @Get('products')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getProducts(
    @Headers('x-tenant-id') tenantId?: string,
    @Query('mainCategory') mainCategory?: string,
    @Query('childCategory') childCategory?: string,
    @Query('category') category?: string,
    @Query('productType') productType?: string,
    @Query('subcategory') subcategory?: string,
    @Query('brand') brand?: string,
    @Query('search') search?: string,
    @Query('minPrice') minPrice?: string,
    @Query('maxPrice') maxPrice?: string,
    @Query('inStockOnly') inStockOnly?: string,
    @Query('asapOnly') asapOnly?: string,
    @Query('rating') rating?: string,
    @Query('specifications') specifications?: string,
    @Query('newLaunch') newLaunch?: string,
    @Query('deals') deals?: string,
    @Query('collection') collection?: string,
    @Query('newLaunchCollectionId') collectionId?: string,
    @Query('type') type?: string,
    @Query('size') size?: string,
    @Query('sortBy') sortBy?: string,
    @Query('seed') seed?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Query('view') view?: string,
    @Headers('x-buildora-view') clientView?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const isMobileHome = view === 'mobile-home' || clientView === 'mobile-home';
    const validatedMinPrice = parseValidatedNonNegativePrice(minPrice, 'minPrice');
    const validatedMaxPrice = parseValidatedNonNegativePrice(maxPrice, 'maxPrice');
    if (
      validatedMinPrice !== undefined &&
      validatedMaxPrice !== undefined &&
      validatedMinPrice > validatedMaxPrice
    ) {
      throw new BadRequestException('minPrice cannot exceed maxPrice.');
    }
    const validatedSearch = normalizeValidatedSearch(search);

    const pool = taxonomyService.getTenantPool(cleanTenant);
    const vpLookup = buildVendorProductLookup();

    const seenIds = new Set<string>();
    let result = dbStore.products
      .filter((p) => isProductCustomerVisible(p, cleanTenant, vpLookup))
      .map((p) => enrichStorefrontProduct(p, cleanTenant, vpLookup))
      .filter((p) => {
        if (!p.id || seenIds.has(p.id)) return false;
        seenIds.add(p.id);
        return true;
      });

    // Helper: collect active descendant child category IDs for a Main Category match
    const resolveMainMatchIds = (needles: string[]) => {
      const matchedMains = pool.mainCategories.filter(
        (m) =>
          taxonomyService.isMainCategoryActiveForPortals(cleanTenant, m.id) &&
          (needles.includes(m.id.toLowerCase()) ||
            needles.includes(m.slug.toLowerCase()) ||
            needles.includes(m.name.trim().toLowerCase()))
      );
      const mainIds = new Set(matchedMains.map((m) => m.id));
      const activeChildIds = new Set(
        pool.childCategories
          .filter((c) => mainIds.has(c.mainCategoryId) && c.isActive !== false)
          .map((c) => c.id)
      );
      return { mainIds, activeChildIds };
    };

    const resolveChildMatchIds = (needles: string[]) => {
      const matchedChildren = pool.childCategories.filter(
        (c) =>
          c.isActive !== false &&
          taxonomyService.isMainCategoryActiveForPortals(cleanTenant, c.mainCategoryId) &&
          (needles.includes(c.id.toLowerCase()) ||
            needles.includes(c.slug.toLowerCase()) ||
            needles.includes(c.name.trim().toLowerCase()))
      );
      return new Set(matchedChildren.map((c) => c.id));
    };

    if (mainCategory) {
      const rawMains = mainCategory.split(',').map((m) => m.trim().toLowerCase()).filter(Boolean);
      const mains = Array.from(
        new Set(rawMains.flatMap((m) => [m, LEGACY_CATEGORY_SLUG_ALIASES[m] || m]))
      );
      const { mainIds, activeChildIds } = resolveMainMatchIds(mains);
      if (mainIds.size === 0) {
        result = [];
      } else {
        result = result.filter(
          (p) =>
            (p.mainCategoryId && mainIds.has(p.mainCategoryId)) ||
            (p.childCategoryId && activeChildIds.has(p.childCategoryId))
        );
      }
    }

    let scopedParentChildIds: Set<string> | null = null;
    if (childCategory) {
      const rawChildren = childCategory.split(',').map((c) => c.trim().toLowerCase()).filter(Boolean);
      const children = Array.from(
        new Set(rawChildren.flatMap((c) => [c, LEGACY_CATEGORY_SLUG_ALIASES[c] || c]))
      );
      const childIds = resolveChildMatchIds(children);
      scopedParentChildIds = childIds;
      result =
        childIds.size > 0
          ? result.filter((p) => p.childCategoryId && childIds.has(p.childCategoryId))
          : [];
    }

    if (category) {
      const rawCats = category.split(',').map((c) => c.trim().toLowerCase()).filter(Boolean);
      const cats = Array.from(
        new Set(rawCats.flatMap((c) => [c, LEGACY_CATEGORY_SLUG_ALIASES[c] || c]))
      );
      const childIds = resolveChildMatchIds(cats);
      const { mainIds, activeChildIds } = resolveMainMatchIds(cats);

      if (childIds.size > 0 || mainIds.size > 0) {
        scopedParentChildIds = childIds.size > 0 ? childIds : activeChildIds;
        result = result.filter(
          (p) =>
            (childIds.size > 0 && p.childCategoryId && childIds.has(p.childCategoryId)) ||
            (mainIds.size > 0 &&
              ((p.mainCategoryId && mainIds.has(p.mainCategoryId)) ||
                (p.childCategoryId && activeChildIds.has(p.childCategoryId))))
        );
      } else {
        result = [];
      }
    }

    const effectiveSubOrType = productType || subcategory;
    if (effectiveSubOrType) {
      const rawSubs = effectiveSubOrType.split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);
      const subs = Array.from(
        new Set(
          rawSubs.flatMap((s) => {
            const alias = LEGACY_PRODUCT_TYPE_SLUG_ALIASES[s];
            return alias ? [s, alias.slug.toLowerCase(), alias.productTypeId.toLowerCase()] : [s];
          })
        )
      );
      const matchedTypeIds = new Set(
        pool.productTypes
          .filter((pt) => {
            if (pt.isActive === false) return false;
            if (scopedParentChildIds && scopedParentChildIds.size > 0 && !scopedParentChildIds.has(pt.childCategoryId)) {
              return false;
            }
            return (
              subs.includes(pt.id.toLowerCase()) ||
              subs.includes(pt.slug.toLowerCase()) ||
              subs.includes(pt.name.trim().toLowerCase())
            );
          })
          .map((pt) => pt.id)
      );
      result = result.filter(
        (p) =>
          (p.productTypeId && matchedTypeIds.has(p.productTypeId)) ||
          subs.includes((p.productTypeSlug || p.subcategorySlug || '').toLowerCase()) ||
          subs.includes((p.productTypeName || p.subcategory || '').toLowerCase()) ||
          subs.includes(String(p.productTypeId || (p as any).subcategoryId || '').toLowerCase())
      );
    }
    if (brand) {
      const brands = brand.split(',').map((b) => b.trim().toLowerCase()).filter(Boolean);
      result = result.filter(
        (p) => brands.includes((p.brandSlug || '').toLowerCase()) || brands.includes((p.brand || '').toLowerCase())
      );
    }
    if (inStockOnly === 'true') {
      result = result.filter((p) => p.inStock);
    }
    if (asapOnly === 'true') {
      result = result.filter((p) => p.deliverySpeedAvailable?.includes('ASAP_60'));
    }
    if (rating) {
      const minRating = Number(rating);
      if (!isNaN(minRating)) {
        result = result.filter((p) => p.rating >= minRating);
      }
    }
    const effectiveCollection = collection || collectionId;
    if (newLaunch === 'true' || (effectiveCollection && effectiveCollection.trim())) {
      result = filterEligibleNewLaunchProducts(result, cleanTenant, effectiveCollection);
    }
    if (deals === 'true') {
      result = filterEligibleDealProducts(result, cleanTenant);
    }
    if (type) {
      const types = type.split(',').map((t) => t.trim().toLowerCase()).filter(Boolean);
      const normalizeSlug = (val: string) => val.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
      result = result.filter((p) => {
        const candidates = [
          (p as any).productType,
          p.productTypeName,
          p.productTypeSlug,
          p.subcategory,
          p.subcategorySlug,
          p.specifications?.['Product Type'],
          p.specifications?.['Type'],
        ].filter(Boolean);
        return types.some((t) => {
          const tNorm = normalizeSlug(t);
          return candidates.some((c) => {
            const cStr = String(c).toLowerCase();
            return cStr.includes(t) || normalizeSlug(cStr) === tNorm;
          });
        });
      });
    }
    if (size) {
      const sizes = size.split(',').map((s) => s.trim().toLowerCase());
      result = result.filter((p) => {
        const prodSize = (p as any).size || p.specifications?.['Size'] || p.packSize || p.unit;
        return sizes.some((s) => prodSize && String(prodSize).toLowerCase().includes(s));
      });
    }
    if (validatedMinPrice !== undefined) {
      result = result.filter((p) => p.price >= validatedMinPrice);
    }
    if (validatedMaxPrice !== undefined) {
      result = result.filter((p) => p.price <= validatedMaxPrice);
    }
    if (specifications) {
      let parsed: any;
      try {
        parsed = JSON.parse(specifications);
      } catch {
        throw new BadRequestException('Invalid specifications filter JSON.');
      }
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        throw new BadRequestException('Specifications filter must be a key-to-array map.');
      }

      // Resolve active Admin-configured dimensions so mobile and web match identical attributes.
      const singleChildId =
        scopedParentChildIds && scopedParentChildIds.size === 1
          ? Array.from(scopedParentChildIds)[0]
          : undefined;
      const activeConfigs = taxonomyService
        .getCategoryFilterConfigs(cleanTenant, {
          childCategoryId: singleChildId,
          useDraft: false,
          includeInactive: false,
          showInCustomer: true,
        });
      const configuredDims = filterConfigsToDimensions(activeConfigs);
      const dimById = new Map(configuredDims.map((d) => [d.id.toLowerCase(), d]));
      const hasManagedDims = singleChildId !== undefined && configuredDims.length > 0;

      for (const [key, values] of Object.entries(parsed)) {
        if (!Array.isArray(values) || values.length === 0) continue;
        const dimKey = key.trim().toLowerCase();
        if (dimKey === 'rating') {
          const ratingTargets = values.map((v) => String(v));
          result = result.filter((p) =>
            ratingTargets.some((rStr) => {
              if (rStr.includes('4.5')) return (p.rating || 0) >= 4.5;
              if (rStr.includes('4')) return (p.rating || 0) >= 4.0;
              if (rStr.includes('3')) return (p.rating || 0) >= 3.0;
              return false;
            })
          );
          continue;
        }

        const matchedDim = dimById.get(dimKey);
        if (hasManagedDims && !matchedDim) {
          throw new BadRequestException(`Filter dimension "${key}" is not configured or inactive for this category.`);
        }

        const expectedLower = values.map((v) => String(v).trim().toLowerCase());
        result = result.filter((p) => {
          if (matchedDim) {
            const extracted = extractProductValuesForDimension(p, matchedDim);
            if (extracted.some((ev) => expectedLower.includes(ev.toLowerCase()))) {
              return true;
            }
          }
          const specVal = p.specifications?.[key];
          const attrVal = p.categoryAttributes?.[key];
          return expectedLower.some(
            (ev) =>
              (specVal !== undefined && String(specVal).toLowerCase() === ev) ||
              (attrVal !== undefined && String(attrVal).toLowerCase() === ev)
          );
        });
      }
    }
    if (validatedSearch) {
      result = result.filter((p) => matchesProductSearch(p, validatedSearch));
    }

    if (sortBy === 'price_asc' || sortBy === 'price-low') {
      result.sort((a, b) => a.price - b.price);
    } else if (sortBy === 'price_desc' || sortBy === 'price-high') {
      result.sort((a, b) => b.price - a.price);
    } else if (sortBy === 'rating') {
      result.sort((a, b) => (b.rating || 0) - (a.rating || 0));
    } else if (sortBy === 'discount') {
      result.sort((a, b) => (b.discount || 0) - (a.discount || 0));
    } else if (sortBy === 'latest') {
      result.sort((a, b) => {
        if (a.isNewLaunch && !b.isNewLaunch) return -1;
        if (!a.isNewLaunch && b.isNewLaunch) return 1;
        return b.id.localeCompare(a.id);
      });
    } else if (sortBy === 'random') {
      const feedSeed = String(seed || 'buildora-feed').trim() || 'buildora-feed';
      result.sort((a, b) => {
        const diff =
          computeSeededOrderHash(feedSeed, a.id) -
          computeSeededOrderHash(feedSeed, b.id);
        return diff !== 0 ? diff : a.id.localeCompare(b.id);
      });
    }

    const pageNum = Math.max(1, Number(page) || 1);
    const limitNum = limit === 'all' ? Math.max(1, result.length) : Math.max(1, Number(limit) || 200);
    const startIndex = (pageNum - 1) * limitNum;
    const paginated = result.slice(startIndex, startIndex + limitNum);
    const payload = isMobileHome ? paginated.map(toCompactProductSummary) : paginated;
    const totalPages = Math.ceil(result.length / limitNum);

    return {
      success: true,
      data: payload,
      meta: {
        total: result.length,
        page: pageNum,
        limit: limitNum,
        totalPages,
        hasMore: startIndex + paginated.length < result.length,
      }
    };
  }

  @Get('products/:slug')
  getProductBySlug(
    @Param('slug') slug: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Query('pincode') pincode?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const raw = dbStore.products.find((p) => p.slug === slug || p.id === slug);
    if (!raw || !isProductCustomerVisible(raw, cleanTenant)) {
      throw new NotFoundException('Product not found or currently unavailable.');
    }
    const enriched = enrichStorefrontProduct(raw, cleanTenant);
    const tenantCfg = companyAdminDataService.getTenantConfig(cleanTenant);
    const cleanPin = (pincode || '').trim();
    const svc =
      /^[1-9][0-9]{5}$/.test(cleanPin)
        ? (companyAdminDataService.checkTenantPincodeServiceability(cleanTenant, cleanPin) as any)
        : undefined;

    const rawThreshold =
      svc?.freeDeliveryThreshold ?? tenantCfg?.deliveryConfig?.freeShippingThreshold;
    const freeDeliveryThreshold =
      rawThreshold !== undefined &&
      rawThreshold !== null &&
      Number.isFinite(Number(rawThreshold))
        ? Number(rawThreshold)
        : null;
    const rawProductThreshold =
      (raw as any).freeDeliveryThreshold ??
      (raw as any).categoryAttributes?.freeDeliveryThreshold;
    const productFreeDeliveryThreshold =
      rawProductThreshold !== undefined &&
      rawProductThreshold !== null &&
      Number.isFinite(Number(rawProductThreshold))
        ? Number(rawProductThreshold)
        : null;
    const rawCharge =
      svc?.deliveryCharge ?? tenantCfg?.deliveryConfig?.defaultShippingCharge;
    const deliveryCharge =
      rawCharge !== undefined &&
      rawCharge !== null &&
      Number.isFinite(Number(rawCharge))
        ? Number(rawCharge)
        : null;

    const rawRestrictions = (raw as any).deliveryRestrictions;
    const deliveryRestrictions = Array.isArray(rawRestrictions)
      ? rawRestrictions.map((r: any) => String(r || '').trim()).filter(Boolean)
      : [];

    const activeWarehouses = companyAdminDataService
      .getTenantWarehouses(cleanTenant)
      .filter((w: any) => w.isActive !== false);
    const matchedWh = (raw as any).warehouseId
      ? activeWarehouses.find((w: any) => w.id === (raw as any).warehouseId)
      : undefined;

    return {
      success: true,
      data: {
        ...enriched,
        deliveryInfo: {
          freeDeliveryThreshold,
          productFreeDeliveryThreshold,
          deliveryCharge,
          isFreeDeliveryEligible:
            (raw as any).isFreeDeliveryEligible !== false &&
            (raw as any).categoryAttributes?.freeDeliveryEligible !== false,
          deliveryRestrictions,
          codEnabled: tenantCfg?.paymentConfig?.codEnabled ?? true,
          codMaxOrderValue: tenantCfg?.paymentConfig?.codMaxOrderValue ?? null,
          assignedWarehouse:
            svc?.assignedWarehouse ||
            svc?.warehouseName ||
            matchedWh?.name ||
            null,
          warehouseId: svc?.warehouseId || matchedWh?.id || null,
          warehouseCity: matchedWh?.city || enriched.vendorCity || null,
          isServiceable: svc ? Boolean(svc.isServiceable) : null,
          etaMinutes: svc?.etaMinutes ?? null,
          etaText: svc?.etaText ?? tenantCfg?.deliveryConfig?.expressEtaText ?? null,
          deliveryMessage: svc?.message ?? null,
        },
      },
    };
  }

  @Get('search')
  searchGlobal(
    @Query('q') q?: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const needle = normalizeValidatedSearch(q);
    if (!needle) {
      return { success: true, data: { products: [], categories: [], productTypes: [], brands: [] } };
    }

    const cleanTenant = tenantId || 'tenant-buildora-blr';

    const matchedProducts = dbStore.products
      .filter((p) => isProductCustomerVisible(p, cleanTenant))
      .map((p) => enrichStorefrontProduct(p, cleanTenant))
      .filter((p) => matchesProductSearch(p, needle))
      .slice(0, 8);

    const activePool = taxonomyService.getTenantPool(cleanTenant);
    const activeChildMap = new Map<string, any>();
    const matchedCategories = activePool.childCategories
      .filter((c) => {
        const active =
          c.isActive !== false &&
          taxonomyService.isMainCategoryActiveForPortals(cleanTenant, c.mainCategoryId);
        if (active) activeChildMap.set(c.id, c);
        return active && c.name.toLowerCase().includes(needle);
      })
      .slice(0, 6);

    const matchedProductTypes = activePool.productTypes
      .filter((pt) => {
        if (pt.isActive === false) return false;
        const parentChild = activeChildMap.get(pt.childCategoryId);
        if (!parentChild) return false;
        return pt.name.toLowerCase().includes(needle) || pt.slug.toLowerCase().includes(needle);
      })
      .slice(0, 6)
      .map((pt) => {
        const parentChild = activeChildMap.get(pt.childCategoryId);
        return {
          ...pt,
          categorySlug: parentChild?.slug || '',
          childCategoryName: parentChild?.name || '',
        };
      });

    const matchedBrands = dbStore.brands
      .filter(
        (b: any) =>
          b.isActive !== false &&
          (!b.tenantId || b.tenantId === cleanTenant) &&
          String(b.name || '').toLowerCase().includes(needle)
      )
      .slice(0, 6);

    return {
      success: true,
      data: {
        products: matchedProducts,
        categories: matchedCategories,
        productTypes: matchedProductTypes,
        brands: matchedBrands,
      },
    };
  }

  @Post('cart/validate')
  validateCartItems(
    @Headers('x-tenant-id') tenantId?: string,
    @Body()
    body?: {
      items: Array<{
        productId: string;
        variantId?: string;
        quantity: number;
        unitPrice?: number;
      }>;
    }
  ) {
    if (!body || !Array.isArray(body.items)) {
      throw new BadRequestException('Items array is required for cart validation.');
    }

    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const issues: Array<{
      productId: string;
      variantId?: string;
      code: string;
      message: string;
      previousPrice?: number;
      currentPrice?: number;
      availableStock?: number;
    }> = [];
    const validatedItems: any[] = [];

    for (const item of body.items) {
      const rawProd =
        dbStore.products.find(
          (p) =>
            p.id === item.productId ||
            p.slug === item.productId ||
            p.sku === item.productId ||
            `vp-${p.id}` === item.productId
        ) ||
        vendorProducts.find(
          (vp) =>
            vp.id === item.productId ||
            vp.slug === item.productId ||
            vp.sku === item.productId
        );
      if (!rawProd || !isProductCustomerVisible(rawProd, cleanTenant)) {
        issues.push({
          productId: item.productId,
          variantId: item.variantId,
          code: 'PRODUCT_NOT_FOUND',
          message: `Product is no longer available or is currently suspended.`,
          availableStock: 0,
        });
        continue;
      }

      const prod = enrichStorefrontProduct(rawProd, cleanTenant);
      if (!prod.inStock || prod.availableStock <= 0) {
        issues.push({
          productId: prod.id,
          variantId: item.variantId,
          code: 'OUT_OF_STOCK',
          message: `${prod.name} is currently out of stock.`,
          availableStock: 0,
        });
        continue;
      }

      let currentPrice = prod.price;
      let currentMrp = prod.mrp ?? prod.price;
      let availableStock = prod.availableStock;
      let resolvedName = prod.name;
      let resolvedUnit = prod.unit || 'unit';
      let resolvedImage =
        Array.isArray(prod.images) && prod.images.length > 0 ? prod.images[0] : '';
      let resolvedVariantName: string | undefined;
      let resolvedOptions: Record<string, string> | undefined;
      let moq = Math.max(1, Number(prod.moq ?? 1));
      let maxOrderQuantity = Number((prod as any).maxOrderQuantity ?? 0) || undefined;

      if (item.variantId && Array.isArray(prod.variants)) {
        const variant = prod.variants.find(
          (v: any) => v.id === item.variantId || v.sku === item.variantId
        );
        if (!variant) {
          issues.push({
            productId: prod.id,
            variantId: item.variantId,
            code: 'VARIANT_NOT_FOUND',
            message: `Selected option for ${prod.name} is no longer available.`,
            availableStock: 0,
          });
          continue;
        }

        if (variant.isAvailable === false) {
          issues.push({
            productId: prod.id,
            variantId: variant.id,
            code: 'VARIANT_UNAVAILABLE',
            message: `${prod.name} (${variant.name}) is no longer an available option.`,
            availableStock: 0,
          });
          continue;
        }

        if (!variant.inStock || (variant.stock !== undefined && variant.stock <= 0)) {
          issues.push({
            productId: prod.id,
            variantId: variant.id,
            code: 'VARIANT_OUT_OF_STOCK',
            message: `${prod.name} (${variant.name}) is out of stock.`,
            availableStock: 0,
          });
          continue;
        }

        currentPrice = Number(variant.price ?? prod.price);
        currentMrp = Number(variant.mrp ?? currentMrp);
        resolvedVariantName = variant.name;
        resolvedName = `${prod.name} (${variant.name})`;
        resolvedUnit = variant.unit || variant.size || variant.name || resolvedUnit;
        resolvedImage = variant.image || resolvedImage;
        if (variant.attributes && typeof variant.attributes === 'object') {
          resolvedOptions = variant.attributes;
        }
        moq = Math.max(1, Number((variant as any).moq ?? moq));
        const vMax = Number((variant as any).maxOrderQuantity ?? 0);
        if (vMax > 0) maxOrderQuantity = vMax;
        if (variant.stock !== undefined) {
          availableStock = Math.max(0, Number(variant.stock));
        }
      }

      const effectiveCap = maxOrderQuantity
        ? Math.min(availableStock, maxOrderQuantity)
        : availableStock;
      if (item.quantity > effectiveCap) {
        issues.push({
          productId: prod.id,
          variantId: item.variantId,
          code: 'INSUFFICIENT_STOCK',
          message: `Only ${effectiveCap} units available for ${resolvedName}. Requested: ${item.quantity}.`,
          availableStock: effectiveCap,
        });
      } else if (item.quantity < Math.min(moq, effectiveCap)) {
        issues.push({
          productId: prod.id,
          variantId: item.variantId,
          code: 'MIN_QUANTITY_REQUIRED',
          message: `Minimum order quantity for ${resolvedName} is ${moq}.`,
          availableStock: effectiveCap,
        });
      }

      if (
        item.unitPrice !== undefined &&
        Math.abs(Number(item.unitPrice) - Number(currentPrice)) > 0
      ) {
        issues.push({
          productId: prod.id,
          variantId: item.variantId,
          code: 'PRICE_CHANGED',
          message: `Price for ${resolvedName} updated from ₹${Math.round(Number(item.unitPrice))} to ₹${Math.round(currentPrice)}.`,
          previousPrice: Math.round(Number(item.unitPrice)),
          currentPrice: Math.round(currentPrice),
          availableStock: effectiveCap,
        });
      }

      const speeds = Array.isArray(prod.deliverySpeedAvailable)
        ? prod.deliverySpeedAvailable
        : [];
      validatedItems.push({
        productId: prod.id,
        variantId: item.variantId,
        variantName: resolvedVariantName,
        selectedOptions: resolvedOptions,
        name: resolvedName,
        slug: prod.slug,
        brand: prod.brand || 'Buildora Verified',
        image: resolvedImage,
        unit: resolvedUnit,
        vendorId: prod.vendorId,
        vendorName: prod.vendorName,
        vendorCity: prod.vendorCity,
        vendorVerified: prod.vendorVerified,
        currentPrice,
        price: currentPrice,
        mrp: currentMrp,
        gstRate: Number(prod.gstRate ?? 18),
        moq,
        maxOrderQuantity,
        availableStock: effectiveCap,
        inStock: true,
        isAsap60: speeds.some((s: any) => String(s).toUpperCase() === 'ASAP_60'),
        bulkPricing: prod.bulkPricing,
      });
    }

    return {
      success: true,
      isValid: issues.length === 0,
      issues,
      validatedItems
    };
  }
}
