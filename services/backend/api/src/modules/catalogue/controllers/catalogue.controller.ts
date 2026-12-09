import { BadRequestException, Body, Controller, Get, Header, Headers, NotFoundException, Param, Post, Query } from '@nestjs/common';
import {
  applyCategoryFilters,
  filterConfigsToDimensions,
  getAvailableFiltersForCatalog,
  LEGACY_CATEGORY_SLUG_ALIASES,
} from '@buildora/constants';
import { verifyCustomerToken } from '../../../common/customer-auth.util';
import { dbStore } from '../../../database/store';
import {
  buildVendorProductLookup,
  filterEligibleDealProducts,
  filterEligibleNewLaunchProducts,
  isProductCustomerVisible,
  matchesProductSearch,
  toCompactProductSummary,
} from '../../products/controllers/products.controller';
import { taxonomyService } from '../services/taxonomy.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { vendorPromotions } from '../../vendors/controllers/vendor.controller';
import { membershipService } from '../../subscriptions/membership.service';
import { checkCustomerCouponEligibility } from '../../checkout/coupon-eligibility.util';

function sortTaxonomyNodes<T extends { sortOrder?: number; name?: string }>(items: T[]): T[] {
  return [...items].sort((a, b) => {
    const orderDiff = Number(a.sortOrder ?? 9999) - Number(b.sortOrder ?? 9999);
    if (orderDiff !== 0) return orderDiff;
    return String(a.name || '').localeCompare(String(b.name || ''));
  });
}

function selectExploreCategories(mainCategories: any[], maxCards = 24) {
  const selected: any[] = [];
  const seenChildIds = new Set<string>();
  const seenChildSlugs = new Set<string>();

  for (const main of sortTaxonomyNodes<any>(mainCategories)) {
    if (!main || main.isActive === false) continue;
    const candidates = sortTaxonomyNodes<any>(
      Array.isArray(main.childCategories) ? main.childCategories : []
    );
    const picked = candidates.find((child) => {
      if (!child || child.isActive === false) return false;
      const cid = String(child.id || '').trim();
      const cname = String(child.name || '').trim();
      const cslug = String(child.slug || '').trim().toLowerCase();
      if (!cid || !cname || !cslug) return false;
      if (seenChildIds.has(cid) || seenChildSlugs.has(cslug)) return false;
      return true;
    });
    if (!picked) continue;

    seenChildIds.add(String(picked.id).trim());
    seenChildSlugs.add(String(picked.slug).trim().toLowerCase());
    selected.push(picked);
    if (selected.length >= maxCards) break;
  }

  return selected;
}

function buildTaxonomyData(tenantId?: string, includeHidden = false) {
  const cleanTenant = tenantId || 'tenant-buildora-blr';
  const pool = taxonomyService.getTenantPool(cleanTenant);
  const vpLookup = buildVendorProductLookup();
  const visibleProducts = dbStore.products.filter((p) => isProductCustomerVisible(p, cleanTenant, vpLookup));

  const mainCounts = new Map<string, number>();
  const childCounts = new Map<string, number>();
  const typeCounts = new Map<string, number>();

  for (const p of visibleProducts) {
    const resolved = taxonomyService.resolveAndValidateProductTaxonomy(p, {
      strictChildMatch: false,
      tenantId,
    });
    if (resolved.mainCategoryId) {
      mainCounts.set(resolved.mainCategoryId, (mainCounts.get(resolved.mainCategoryId) || 0) + 1);
    }
    if (resolved.childCategoryId) {
      childCounts.set(resolved.childCategoryId, (childCounts.get(resolved.childCategoryId) || 0) + 1);
    }
    if (resolved.productTypeId) {
      typeCounts.set(resolved.productTypeId, (typeCounts.get(resolved.productTypeId) || 0) + 1);
    }
  }

  const mainCategories = sortTaxonomyNodes(
    pool.mainCategories.filter(
      (m) =>
        includeHidden ||
        (m.isActive !== false && taxonomyService.isMainCategoryActiveForPortals(cleanTenant, m.id))
    )
  ).map((main) => {
    const childCategories = sortTaxonomyNodes(
      pool.childCategories.filter(
        (c) => c.mainCategoryId === main.id && (includeHidden || c.isActive !== false)
      )
    ).map((child) => {
      const productTypes = sortTaxonomyNodes(
        pool.productTypes.filter(
          (pt) => pt.childCategoryId === child.id && (includeHidden || pt.isActive !== false)
        )
      ).map((pt) => {
        const count = typeCounts.get(pt.id) || 0;
        return {
          ...pt,
          categorySlug: child.slug,
          productCount: count,
          itemCount: count,
        };
      });
      const count = childCounts.get(child.id) || 0;
      return {
        ...child,
        mainCategorySlug: main.slug,
        mainCategoryName: main.name,
        productCount: count,
        itemCount: count,
        subcategories: productTypes,
        productTypes,
      };
    });

    const count = mainCounts.get(main.id) || 0;
    return {
      ...main,
      childCount: childCategories.length,
      productCount: count,
      itemCount: count,
      childCategories,
    };
  });

  const allChildren = mainCategories.flatMap((m) => m.childCategories);
  const exploreCategories = selectExploreCategories(mainCategories, 24);
  return { mainCategories, allChildren, exploreCategories };
}

function resolveCustomerProductsWithTaxonomy(tenantId?: string) {
  const cleanTenant = tenantId || 'tenant-buildora-blr';
  const vpLookup = buildVendorProductLookup();
  const visibleProducts = dbStore.products.filter((p) => isProductCustomerVisible(p, cleanTenant, vpLookup));
  return visibleProducts.map((p) => {
    const taxonomy = taxonomyService.resolveAndValidateProductTaxonomy(p, {
      strictChildMatch: false,
      tenantId: cleanTenant,
    });
    return { ...p, ...taxonomy };
  });
}

function buildHydratedNewLaunchCollections(tenantId?: string, preResolvedProducts?: any[]) {
  const collections = taxonomyService.getNewLaunchCollections(
    tenantId || 'tenant-buildora-blr',
    true
  );
  const resolvedProducts = preResolvedProducts || resolveCustomerProductsWithTaxonomy(tenantId);

  return collections.map((col) => {
    const curatedSet = new Set(col.productIds || []);
    const mappings = (col.categoryMappings || []).map((m) => {
      const count = resolvedProducts.filter(
        (p) =>
          (m.childCategoryId && (p.productTypeId === m.childCategoryId || p.subcategoryId === m.childCategoryId)) ||
          (m.childCategorySlug && (p.productTypeSlug === m.childCategorySlug || p.subcategorySlug === m.childCategorySlug))
      ).length;
      return { ...m, productCount: count };
    });
    const mappedTypeIds = new Set(mappings.filter((m) => m.childCategoryId).map((m) => m.childCategoryId!));
    const colProducts = resolvedProducts.filter(
      (p) =>
        curatedSet.has(p.id) ||
        p.newLaunchCollectionId === col.id ||
        (p.productTypeId && mappedTypeIds.has(p.productTypeId))
    );
    return {
      ...col,
      categoryMappings: mappings,
      productCount: colProducts.length,
    };
  });
}

@Controller('api/v1')
export class CatalogueController {
  @Get('taxonomy')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getTaxonomyTree(
    @Headers('x-tenant-id') tenantId?: string,
    @Query('view') view?: string,
    @Headers('x-buildora-view') clientView?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const isMobileHome = view === 'mobile-home' || clientView === 'mobile-home';
    const { mainCategories, allChildren, exploreCategories } = buildTaxonomyData(cleanTenant, false);
    const navMainCategories = mainCategories.filter((m) => m.showInNavigation !== false);
    if (isMobileHome) {
      return {
        success: true,
        data: {
          mainCategories: navMainCategories.map((m) => ({
            id: m.id,
            name: m.name,
            slug: m.slug,
            image: (m as any).image,
            imageUrl: (m as any).imageUrl,
            sortOrder: m.sortOrder,
            showInNavigation: m.showInNavigation,
            isActive: m.isActive,
            productCount: m.productCount,
            childCount: m.childCount,
          })),
          exploreCategories: exploreCategories.map((c) => ({
            id: c.id,
            name: c.name,
            slug: c.slug,
            image: c.image,
            imageUrl: c.imageUrl,
            sortOrder: c.sortOrder,
            isActive: c.isActive,
            mainCategoryId: c.mainCategoryId,
            mainCategorySlug: c.mainCategorySlug,
            productCount: c.productCount,
            subcategories: Array.isArray(c.productTypes)
              ? c.productTypes.map((pt: any) => ({ id: pt.id, isActive: pt.isActive }))
              : [],
          })),
        },
      };
    }
    const desktopNavigation = taxonomyService.getPublishedDesktopNavigation(cleanTenant, false);
    const publishMetadata = taxonomyService.getPublishMetadata(cleanTenant);
    const allProductTypes = allChildren.flatMap((c) => c.productTypes || []);
    const navigationSections = navMainCategories.map((section) => ({
      id: section.id,
      name: section.name,
      slug: section.slug,
      sortOrder: section.sortOrder,
      mainCategories: (section.childCategories || []).map((mainCat) => ({
        id: mainCat.id,
        name: mainCat.name,
        slug: mainCat.slug,
        sortOrder: mainCat.sortOrder,
        departmentId: section.id,
        departmentSlug: section.slug,
        departmentName: section.name,
        productCount: mainCat.productCount,
        childCategories: (mainCat.productTypes || mainCat.subcategories || []).map((childCat) => ({
          id: childCat.id,
          name: childCat.name,
          slug: childCat.slug,
          sortOrder: childCat.sortOrder,
          parentMainSlug: mainCat.slug,
          parentMainName: mainCat.name,
          productCount: childCat.productCount,
        })),
      })),
    }));
    return {
      success: true,
      data: {
        mainCategories: navMainCategories,
        allMainCategories: mainCategories,
        childCategories: allChildren,
        exploreCategories,
        productTypes: allProductTypes,
        navigationSections,
        desktopNavigation,
        publishMetadata,
        tree: navMainCategories,
        newLaunchCollections: buildHydratedNewLaunchCollections(cleanTenant),
        brands: dbStore.brands,
      },
    };
  }

  @Get('navigation')
  getDesktopNavigation(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    return {
      success: true,
      data: taxonomyService.getPublishedDesktopNavigation(cleanTenant, false),
      metadata: taxonomyService.getPublishMetadata(cleanTenant),
    };
  }

  @Get('categories')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getCategories(@Headers('x-tenant-id') tenantId?: string) {
    const { mainCategories, allChildren, exploreCategories } = buildTaxonomyData(tenantId, false);
    return {
      success: true,
      data: allChildren,
      mainCategories,
      exploreCategories,
    };
  }

  @Get('categories/:slug')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getCategoryBySlug(
    @Param('slug') slug: string,
    @Headers('x-tenant-id') tenantId?: string
  ) {
    const rawNeedle = slug.toLowerCase();
    const needle = LEGACY_CATEGORY_SLUG_ALIASES[rawNeedle] || rawNeedle;
    const { mainCategories, allChildren } = buildTaxonomyData(tenantId, false);

    // Match Child Category first
    const child = allChildren.find(
      (c) => c.slug.toLowerCase() === needle || c.id.toLowerCase() === needle
    );
    if (child) {
      const parentMain = mainCategories.find((m) => m.id === child.mainCategoryId);
      return {
        success: true,
        level: 'CHILD',
        data: {
          ...child,
          level: 'CHILD',
          mainCategory: parentMain
            ? { id: parentMain.id, name: parentMain.name, slug: parentMain.slug }
            : null,
        },
      };
    }

    // Also match Main Category directly (landing page shows products from all its Child Categories)
    const main = mainCategories.find(
      (m) => m.slug.toLowerCase() === needle || m.id.toLowerCase() === needle
    );
    if (main) {
      const allChildTypes = main.childCategories.flatMap((c) => c.productTypes || []);
      return {
        success: true,
        level: 'MAIN',
        data: {
          ...main,
          level: 'MAIN',
          subcategories: allChildTypes,
        },
      };
    }

    throw new NotFoundException(`Category "${slug}" is currently inactive or unavailable.`);
  }

  @Get('new-launches')
  getPromotionalNewLaunches(
    @Headers('x-tenant-id') tenantId?: string,
    @Query('collection') collectionSlug?: string,
    @Query('child') childNeedle?: string,
    @Query('search') search?: string,
    @Query('view') view?: string,
    @Headers('x-buildora-view') clientView?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const isMobileHome = view === 'mobile-home' || clientView === 'mobile-home';
    const resolvedProducts = resolveCustomerProductsWithTaxonomy(cleanTenant);
    const collections = buildHydratedNewLaunchCollections(cleanTenant, resolvedProducts);

    let activeCollection = collectionSlug
      ? collections.find(
          (c) =>
            c.slug.toLowerCase() === collectionSlug.toLowerCase() ||
            c.id.toLowerCase() === collectionSlug.toLowerCase()
        ) || null
      : null;

    if (collectionSlug && !activeCollection) {
      return {
        success: true,
        data: {
          collections,
          activeCollection: null,
          shortcuts: [],
          activeShortcut: null,
          products: [],
        },
      };
    }

    const targetCollections = activeCollection ? [activeCollection] : collections;
    const allShortcuts = targetCollections.flatMap((c) => c.categoryMappings || []);
    const cleanChild = childNeedle?.trim().toLowerCase();
    const matchedShortcut = cleanChild
      ? allShortcuts.find(
          (m) =>
            m.id.toLowerCase() === cleanChild ||
            (m.childCategoryId || '').toLowerCase() === cleanChild ||
            (m.childCategorySlug || '').toLowerCase() === cleanChild ||
            m.displayLabel.trim().toLowerCase() === cleanChild
        ) || null
      : null;

    const curatedIdSet = new Set(targetCollections.flatMap((c) => c.productIds || []));
    const allowedTypeIds = new Set(
      (matchedShortcut ? [matchedShortcut] : allShortcuts)
        .filter((m) => m.childCategoryId)
        .map((m) => m.childCategoryId!)
    );

    let matched = resolvedProducts.filter((p) => {
      if (matchedShortcut) {
        return Boolean(matchedShortcut.childCategoryId && p.productTypeId === matchedShortcut.childCategoryId);
      }
      if (activeCollection) {
        return (
          curatedIdSet.has(p.id) ||
          p.newLaunchCollectionId === activeCollection.id ||
          Boolean(p.productTypeId && allowedTypeIds.has(p.productTypeId))
        );
      }
      return (
        p.isNewLaunch ||
        curatedIdSet.has(p.id) ||
        Boolean(p.newLaunchCollectionId) ||
        Boolean(p.productTypeId && allowedTypeIds.has(p.productTypeId))
      );
    });

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      matched = matched.filter(
        (p) =>
          p.name?.toLowerCase().includes(q) ||
          p.brand?.toLowerCase().includes(q) ||
          p.sku?.toLowerCase().includes(q) ||
          p.childCategoryName?.toLowerCase().includes(q) ||
          p.productTypeName?.toLowerCase().includes(q)
      );
    }

    return {
      success: true,
      data: {
        collections: isMobileHome
          ? collections.map((c: any) => ({
              id: c.id,
              title: c.title,
              name: c.name,
              slug: c.slug,
              imageUrl: c.imageUrl,
              bannerImage: c.bannerImage,
              isActive: c.isActive,
              publishStatus: c.publishStatus,
              productCount: c.productCount,
              displayOrder: c.displayOrder,
              productIds: c.productIds,
              categoryMappings: (c.categoryMappings || []).map((m: any) => ({
                childCategoryId: m.childCategoryId,
              })),
            }))
          : collections,
        activeCollection,
        shortcuts: activeCollection ? activeCollection.categoryMappings || [] : [],
        activeShortcut: matchedShortcut,
        products: (isMobileHome
          ? matched.map(toCompactProductSummary)
          : matched) as typeof matched,
      },
    };
  }

  @Get('new-launches/:slug')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getNewLaunchCollectionBySlug(
    @Param('slug') slug: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Query('child') childNeedle?: string,
    @Query('search') search?: string,
    @Query('brand') brand?: string,
    @Query('minPrice') minPrice?: string,
    @Query('maxPrice') maxPrice?: string,
    @Query('specs') specsRaw?: string,
    @Query('sort') sort?: string,
    @Query('page') pageParam?: string,
    @Query('limit') limitParam?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const resolvedProducts = resolveCustomerProductsWithTaxonomy(cleanTenant);
    const collections = buildHydratedNewLaunchCollections(cleanTenant, resolvedProducts);
    const collection = collections.find(
      (c) => c.slug.toLowerCase() === slug.toLowerCase() || c.id.toLowerCase() === slug.toLowerCase()
    );
    if (!collection) {
      throw new NotFoundException(`New Launches collection "${slug}" not found or unpublished.`);
    }

    const res = this.getPromotionalNewLaunches(cleanTenant, collection.slug, childNeedle, search);
    const baseProducts = res.data.products;

    let parsedSpecs: Record<string, string[]> = {};
    if (specsRaw) {
      try {
        const parsed = JSON.parse(specsRaw);
        if (parsed && typeof parsed === 'object') parsedSpecs = parsed;
      } catch {
        parsedSpecs = {};
      }
    }

    const activeFilters = {
      brands: brand ? brand.split(',').map((b) => b.trim()).filter(Boolean) : [],
      subcategories: [],
      inStockOnly: false,
      asapOnly: false,
      minPrice: minPrice !== undefined && minPrice !== '' ? Number(minPrice) : undefined,
      maxPrice: maxPrice !== undefined && maxPrice !== '' ? Number(maxPrice) : undefined,
      specifications: parsedSpecs,
      sortBy: sort || 'relevance',
    };

    const { filterConfigs, availableFilters } = taxonomyService.getCustomerAvailableFilters(
      cleanTenant,
      collection.slug,
      baseProducts,
      [],
      [],
      undefined,
      collection.id,
      activeFilters
    );

    const hasBackendFilters =
      activeFilters.brands.length > 0 ||
      activeFilters.minPrice !== undefined ||
      activeFilters.maxPrice !== undefined ||
      Object.keys(activeFilters.specifications).length > 0;

    let finalProducts = hasBackendFilters
      ? applyCategoryFilters(baseProducts, activeFilters, collection.slug, filterConfigsToDimensions(filterConfigs))
      : baseProducts;

    if (sort === 'price-low' || sort === 'price_asc') {
      finalProducts = [...finalProducts].sort((a, b) => a.price - b.price);
    } else if (sort === 'price-high' || sort === 'price_desc') {
      finalProducts = [...finalProducts].sort((a, b) => b.price - a.price);
    }

    const total = finalProducts.length;
    const hasPagination = pageParam !== undefined || limitParam !== undefined;
    const page = Math.max(1, Number(pageParam) || 1);
    const limit = Math.min(100, Math.max(1, Number(limitParam) || 20));
    const pagedProducts = hasPagination
      ? finalProducts.slice((page - 1) * limit, page * limit)
      : finalProducts;

    return {
      success: true,
      data: {
        collection,
        collections,
        shortcuts: collection.categoryMappings || [],
        activeShortcut: res.data.activeShortcut,
        filterConfigs,
        availableFilters,
        products: pagedProducts,
        allCollectionProductsCount: baseProducts.length,
        ...(hasPagination
          ? {
              meta: {
                total,
                page,
                limit,
                totalPages: Math.max(1, Math.ceil(total / limit)),
                hasMore: page * limit < total,
              },
            }
          : {}),
      },
    };
  }

  @Get('brands')
  getBrands(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const list = dbStore.brands.filter(
      (b: any) => (!b.tenantId || b.tenantId === cleanTenant) && b.isActive !== false
    );
    return {
      success: true,
      data: list,
    };
  }

  @Get('brands/:slug')
  getBrandBySlug(@Param('slug') slug: string, @Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const brand = dbStore.brands.find(
      (b: any) =>
        b.slug === slug &&
        b.isActive !== false &&
        (!b.tenantId || b.tenantId === cleanTenant)
    );
    return {
      success: !!brand,
      data: brand,
    };
  }

  @Get('config/store')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getPublicStoreConfig(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    return {
      success: true,
      data: companyAdminDataService.getPublicStoreConfig(cleanTenant),
    };
  }

  @Get('storefront/config')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getStorefrontConfigAlias(@Headers('x-tenant-id') tenantId?: string) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    return {
      success: true,
      data: companyAdminDataService.getPublicStoreConfig(cleanTenant),
    };
  }

  @Get('filters')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getPublicFilters(
    @Headers('x-tenant-id') tenantId?: string,
    @Query('category') category?: string,
    @Query('mainCategory') mainCategory?: string,
    @Query('childCategory') childCategoryQuery?: string,
    @Query('subcategory') subcategory?: string,
    @Query('productType') productType?: string,
    @Query('collection') collectionSlug?: string,
    @Query('newLaunchCollectionId') collectionId?: string,
    @Query('child') childNeedle?: string,
    @Query('brand') brand?: string,
    @Query('search') search?: string,
    @Query('minPrice') minPrice?: string,
    @Query('maxPrice') maxPrice?: string,
    @Query('inStockOnly') inStockOnly?: string,
    @Query('asapOnly') asapOnly?: string,
    @Query('newLaunch') newLaunch?: string,
    @Query('deals') deals?: string,
    @Query('specifications') specifications?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const effectiveCategoryParam = category || childCategoryQuery || mainCategory || '';
    const effectiveSubParam = productType || subcategory;
    const rawNeedle = effectiveCategoryParam.trim().toLowerCase();
    const canonicalSlug = LEGACY_CATEGORY_SLUG_ALIASES[rawNeedle] || rawNeedle;

    const cleanSearch = (search || '').trim().toLowerCase();
    if (cleanSearch.length > 120) {
      throw new BadRequestException('Search query cannot exceed 120 characters.');
    }
    const parsedMinPrice = minPrice !== undefined && minPrice !== '' ? Number(minPrice) : undefined;
    const parsedMaxPrice = maxPrice !== undefined && maxPrice !== '' ? Number(maxPrice) : undefined;
    if (parsedMinPrice !== undefined && (!Number.isFinite(parsedMinPrice) || parsedMinPrice < 0)) {
      throw new BadRequestException('minPrice must be a non-negative number.');
    }
    if (parsedMaxPrice !== undefined && (!Number.isFinite(parsedMaxPrice) || parsedMaxPrice < 0)) {
      throw new BadRequestException('maxPrice must be a non-negative number.');
    }
    if (parsedMinPrice !== undefined && parsedMaxPrice !== undefined && parsedMinPrice > parsedMaxPrice) {
      throw new BadRequestException('minPrice cannot exceed maxPrice.');
    }

    let parsedSpecs: Record<string, string[]> = {};
    if (specifications) {
      try {
        const dec = JSON.parse(specifications);
        if (dec && typeof dec === 'object' && !Array.isArray(dec)) {
          parsedSpecs = dec;
        }
      } catch {
        throw new BadRequestException('Invalid specifications filter JSON.');
      }
    }

    const activeFilters = {
      childCategories: childCategoryQuery
        ? childCategoryQuery.split(',').map((c) => c.trim()).filter(Boolean)
        : [],
      brands: brand ? brand.split(',').map((b) => b.trim()).filter(Boolean) : [],
      subcategories: effectiveSubParam
        ? effectiveSubParam.split(',').map((s) => s.trim()).filter(Boolean)
        : [],
      inStockOnly: inStockOnly === 'true',
      asapOnly: asapOnly === 'true',
      minPrice: parsedMinPrice,
      maxPrice: parsedMaxPrice,
      specifications: parsedSpecs,
      searchQuery: cleanSearch || undefined,
    };
    const hasAnyActiveFilter =
      activeFilters.childCategories.length > 0 ||
      activeFilters.brands.length > 0 ||
      activeFilters.subcategories.length > 0 ||
      activeFilters.inStockOnly ||
      activeFilters.asapOnly ||
      activeFilters.minPrice !== undefined ||
      activeFilters.maxPrice !== undefined ||
      Object.keys(activeFilters.specifications).length > 0 ||
      Boolean(activeFilters.searchQuery);

    const collectionScope = taxonomyService.resolveNewLaunchCollectionScope(
      cleanTenant,
      collectionId || collectionSlug || effectiveCategoryParam,
      false,
      true
    );
    if (collectionScope) {
      const resolvedProducts = resolveCustomerProductsWithTaxonomy(cleanTenant);
      const collections = buildHydratedNewLaunchCollections(cleanTenant, resolvedProducts);
      const col = collections.find((c) => c.id === collectionScope.id) || collectionScope;
      const curatedIdSet = new Set(col.productIds || []);
      const shortcuts = col.categoryMappings || [];
      const cleanChild = childNeedle?.trim().toLowerCase();
      const matchedShortcut = cleanChild
        ? shortcuts.find(
            (m: any) =>
              m.id.toLowerCase() === cleanChild ||
              (m.childCategoryId || '').toLowerCase() === cleanChild ||
              (m.childCategorySlug || '').toLowerCase() === cleanChild ||
              m.displayLabel.trim().toLowerCase() === cleanChild
          )
        : undefined;
      const allowedTypeIds = new Set(
        (matchedShortcut ? [matchedShortcut] : shortcuts)
          .filter((m: any) => m.childCategoryId)
          .map((m: any) => m.childCategoryId!)
      );
      const colProducts = resolvedProducts.filter((p) =>
        matchedShortcut
          ? Boolean(matchedShortcut.childCategoryId && p.productTypeId === matchedShortcut.childCategoryId)
          : curatedIdSet.has(p.id) ||
            p.newLaunchCollectionId === col.id ||
            Boolean(p.productTypeId && allowedTypeIds.has(p.productTypeId))
      );
      const { filterConfigs, availableFilters, hasFilterConfiguration } = taxonomyService.getCustomerAvailableFilters(
        cleanTenant,
        col.slug,
        colProducts,
        [],
        [],
        undefined,
        col.id,
        hasAnyActiveFilter ? activeFilters : undefined
      );
      return {
        success: true,
        data: {
          filterConfigs,
          availableFilters,
          hasFilterConfiguration,
          filterConfigVersion: taxonomyService.getFilterSyncVersion(cleanTenant),
          attributes: [],
          fieldSchemas: [],
          totalMatchingProducts: colProducts.length,
        },
      };
    }

    const { mainCategories, allChildren } = buildTaxonomyData(cleanTenant, false);
    const matchedChild = canonicalSlug
      ? allChildren.find((c) => c.slug.toLowerCase() === canonicalSlug || c.id.toLowerCase() === rawNeedle)
      : undefined;
    const matchedMain = !matchedChild && canonicalSlug
      ? mainCategories.find((m) => m.slug.toLowerCase() === canonicalSlug || m.id.toLowerCase() === rawNeedle)
      : undefined;

    const attributes = companyAdminDataService.attributes.filter(
      (a) =>
        (!a.tenantId || a.tenantId === cleanTenant) &&
        a.isFilterable !== false &&
        (!effectiveCategoryParam ||
          a.categoryName?.toLowerCase() === effectiveCategoryParam.toLowerCase() ||
          a.categoryName?.toLowerCase() === canonicalSlug ||
          a.code?.toLowerCase() === effectiveCategoryParam.toLowerCase())
    );
    const fieldSchemas = taxonomyService.getTenantFieldSchemas(
      cleanTenant,
      canonicalSlug || effectiveCategoryParam,
      false
    );

    // Filter customer-visible approved products scoped to matched category/subcategory/search
    let visibleProducts = dbStore.products
      .filter((p) => isProductCustomerVisible(p, cleanTenant))
      .map((p) => ({
        ...p,
        ...taxonomyService.resolveAndValidateProductTaxonomy(p, { strictChildMatch: false, tenantId: cleanTenant }),
      }));
    if (newLaunch === 'true') {
      visibleProducts = filterEligibleNewLaunchProducts(visibleProducts, cleanTenant);
    }
    if (deals === 'true') {
      visibleProducts = filterEligibleDealProducts(visibleProducts, cleanTenant);
    }
    if (canonicalSlug && !matchedChild && !matchedMain) {
      return {
        success: true,
        data: {
          filterConfigs: [],
          availableFilters: [],
          hasFilterConfiguration: false,
          attributes: [],
          fieldSchemas: [],
          totalMatchingProducts: 0,
        },
      };
    }

    const searchFilteredVisible = cleanSearch
      ? visibleProducts.filter((p) => matchesProductSearch(p, cleanSearch))
      : visibleProducts;

    // Global catalog / search results mode (no specific Main or Child category selected)
    if (!canonicalSlug) {
      const globalAvailableFilters = getAvailableFiltersForCatalog(
        searchFilteredVisible,
        undefined,
        allChildren
      );
      const isSpecialListing = newLaunch === 'true' || deals === 'true';
      const normalizedAvailableFilters = isSpecialListing
        ? globalAvailableFilters.map((f) =>
            f.id === 'category' ? { ...f, id: 'childCategory', name: 'Category' } : f
          )
        : globalAvailableFilters;
      return {
        success: true,
        data: {
          filterConfigs: [],
          availableFilters: normalizedAvailableFilters,
          hasFilterConfiguration: false,
          filterConfigVersion: taxonomyService.getFilterSyncVersion(cleanTenant),
          attributes: [],
          fieldSchemas: [],
          totalMatchingProducts: searchFilteredVisible.length,
        },
      };
    }

    const categoryProducts = matchedChild
      ? searchFilteredVisible.filter((p) => {
          const sameChild = p.childCategoryId === matchedChild.id || p.childCategorySlug === matchedChild.slug;
          if (!sameChild) return false;
          if (effectiveSubParam) {
            const subLow = effectiveSubParam.trim().toLowerCase();
            return (
              p.productTypeSlug?.toLowerCase() === subLow ||
              p.subcategorySlug?.toLowerCase() === subLow ||
              p.productTypeName?.toLowerCase() === subLow ||
              p.productTypeId?.toLowerCase() === subLow
            );
          }
          return true;
        })
      : matchedMain
      ? searchFilteredVisible.filter((p) => p.mainCategoryId === matchedMain.id || p.mainCategorySlug === matchedMain.slug)
      : searchFilteredVisible;

    const childCategoriesForFilter = matchedChild
      ? matchedChild.productTypes || matchedChild.subcategories || []
      : [];
    const mainChildCategoriesForFilter = matchedMain ? matchedMain.childCategories || [] : [];
    const subNeedle = effectiveSubParam ? effectiveSubParam.trim().toLowerCase() : '';
    const matchedProductType =
      subNeedle && matchedChild
        ? childCategoriesForFilter.find(
            (pt: any) =>
              pt.id?.toLowerCase() === subNeedle ||
              pt.slug?.toLowerCase() === subNeedle ||
              pt.name?.toLowerCase() === subNeedle
          )
        : undefined;

    const { filterConfigs, availableFilters, hasFilterConfiguration } = taxonomyService.getCustomerAvailableFilters(
      cleanTenant,
      matchedChild?.slug || matchedMain?.slug || canonicalSlug,
      categoryProducts,
      childCategoriesForFilter,
      mainChildCategoriesForFilter,
      matchedProductType?.id,
      undefined,
      hasAnyActiveFilter ? activeFilters : undefined
    );

    return {
      success: true,
      data: {
        filterConfigs,
        availableFilters,
        hasFilterConfiguration,
        filterConfigVersion: taxonomyService.getFilterSyncVersion(cleanTenant),
        attributes,
        fieldSchemas,
        totalMatchingProducts: categoryProducts.length,
      },
    };
  }

  private resolveOptionalCustomerId(authHeader?: string): string | undefined {
    if (!authHeader || !authHeader.startsWith('Bearer ')) return undefined;
    const token = authHeader.slice(7).trim();
    if (!token) return undefined;
    return verifyCustomerToken(token)?.sub;
  }

  private normalizePromotionForCustomer(p: any, customerId?: string) {
    const discountType = String(
      p.discountType || (p.discountPercent !== undefined ? 'PERCENTAGE' : 'FLAT')
    ).toUpperCase();
    const discountValue = Number(p.discountValue ?? p.discountPercent ?? 0);
    const tierCheck = membershipService.isCustomerEligibleForTier(
      customerId,
      p.minMembershipTier
    );
    const now = Date.now();
    const startMs = p.startDate ? new Date(p.startDate).getTime() : NaN;
    const endMs = p.endDate ? new Date(p.endDate).getTime() : NaN;
    const isExpired =
      p.status !== 'ACTIVE' ||
      (!Number.isNaN(endMs) && endMs < now) ||
      (!Number.isNaN(startMs) && startMs > now);

    return {
      ...p,
      discountType,
      discountValue,
      minMembershipTier: p.minMembershipTier || null,
      isExpired,
      isEligible: !isExpired && tierCheck.eligible,
      eligibilityReason: isExpired
        ? 'This promotion is expired or inactive.'
        : tierCheck.reason || null,
    };
  }

  private normalizeCouponForCustomer(c: any, customerId?: string) {
    const tierCheck = membershipService.isCustomerEligibleForTier(
      customerId,
      c.minMembershipTier
    );
    const custElig = checkCustomerCouponEligibility(c, { customerId });
    const now = Date.now();
    const expMs = c.expiryDate ? new Date(c.expiryDate).getTime() : NaN;
    const isExpired = c.isActive === false || (!Number.isNaN(expMs) && expMs < now);

    return {
      ...c,
      minMembershipTier: c.minMembershipTier || null,
      isExpired,
      isEligible: !isExpired && tierCheck.eligible && custElig.eligible,
      eligibilityReason: isExpired
        ? 'This coupon has expired or is inactive.'
        : !custElig.eligible
          ? custElig.reason || 'This coupon is valid only on your first eligible order.'
          : tierCheck.reason || null,
    };
  }

  @Get('deals')
  getPublicDeals(
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('authorization') authHeader?: string,
    @Query('view') view?: string,
    @Headers('x-buildora-view') clientView?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const isMobileHome = view === 'mobile-home' || clientView === 'mobile-home';
    const customerId = this.resolveOptionalCustomerId(authHeader);
    const coupons = companyAdminDataService
      .getActiveCoupons(cleanTenant)
      .map((c: any) => this.normalizeCouponForCustomer(c, customerId));
    const activePromos = vendorPromotions
      .filter((p: any) => {
        if (p.tenantId && p.tenantId !== cleanTenant) return false;
        const normalized = this.normalizePromotionForCustomer(p, customerId);
        return !normalized.isExpired;
      })
      .map((p: any) => this.normalizePromotionForCustomer(p, customerId));
    const vpLookup = buildVendorProductLookup();
    const visibleProducts = dbStore.products.filter((p) => isProductCustomerVisible(p, cleanTenant, vpLookup));
    const discountedProducts = filterEligibleDealProducts(visibleProducts, cleanTenant);
    const dealProductsPayload = isMobileHome
      ? discountedProducts.slice(0, 24).map(toCompactProductSummary)
      : discountedProducts;
    const dealsContent =
      companyAdminDataService.getPublishedStorefrontContent(cleanTenant).deals;
    return {
      success: true,
      data: {
        coupons,
        promotions: activePromos,
        dealsContent,
        products: dealProductsPayload,
      },
    };
  }

  @Get('deals/:idOrCode')
  getDealOrOfferById(
    @Param('idOrCode') idOrCode: string,
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const customerId = this.resolveOptionalCustomerId(authHeader);
    const needle = String(idOrCode || '').trim().toLowerCase();
    const visibleProducts = dbStore.products.filter((p) =>
      isProductCustomerVisible(p, cleanTenant)
    );

    const coupon = (dbStore.coupons || []).find(
      (c: any) =>
        (!c.tenantId || c.tenantId === cleanTenant) &&
        (String(c.code || '').toLowerCase() === needle ||
          String(c.id || '').toLowerCase() === needle)
    );
    if (coupon) {
      return {
        success: true,
        data: {
          offerType: 'COUPON',
          offer: this.normalizeCouponForCustomer(coupon, customerId),
          applicableProducts: [],
        },
      };
    }

    const promo = vendorPromotions.find(
      (p: any) =>
        (!p.tenantId || p.tenantId === cleanTenant) &&
        String(p.id || '').toLowerCase() === needle
    );
    if (promo) {
      const normalized = this.normalizePromotionForCustomer(promo, customerId);
      const applicableIds = new Set<string>(promo.applicableProductIds || []);
      const applicableProducts = applicableIds.size
        ? visibleProducts.filter((p) => applicableIds.has(p.id))
        : [];
      return {
        success: true,
        data: {
          offerType: 'PROMOTION',
          offer: normalized,
          applicableProducts,
        },
      };
    }

    throw new NotFoundException(`Offer '${idOrCode}' was not found.`);
  }

  @Post('offers/validate')
  validateOfferForCustomer(
    @Body() body: { code?: string; promotionId?: string; subtotal?: number },
    @Headers('x-tenant-id') tenantId?: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cleanTenant = tenantId || 'tenant-buildora-blr';
    const customerId = this.resolveOptionalCustomerId(authHeader);
    const subtotal = Math.max(0, Number(body?.subtotal ?? 0));

    if (body?.code) {
      const cleanCode = String(body.code).trim().toUpperCase();
      const coupon = (dbStore.coupons || []).find(
        (c: any) =>
          (!c.tenantId || c.tenantId === cleanTenant) &&
          String(c.code || '').toUpperCase() === cleanCode
      );
      if (!coupon) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'COUPON',
            code: cleanCode,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: 'Invalid coupon code.',
          },
        };
      }

      const norm = this.normalizeCouponForCustomer(coupon, customerId);
      if (norm.isExpired) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'COUPON',
            code: cleanCode,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: 'This coupon has expired or is no longer active.',
          },
        };
      }
      if (!norm.isEligible) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'COUPON',
            code: cleanCode,
            requiresMembershipTier: (coupon as any).minMembershipTier || null,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: norm.eligibilityReason || 'Membership eligibility required.',
          },
        };
      }
      const minOrder = Number(coupon.minOrderValue || 0);
      if (subtotal > 0 && subtotal < minOrder) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'COUPON',
            code: cleanCode,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: `Minimum order value of ₹${minOrder} is required for ${cleanCode}.`,
          },
        };
      }

      const basis = subtotal > 0 ? subtotal : Math.max(minOrder, 1000);
      const rawDiscount =
        coupon.discountType === 'PERCENTAGE'
          ? Math.round((basis * Number(coupon.discountValue || 0)) / 100)
          : Number(coupon.discountValue || 0);
      const capped = coupon.maxDiscount
        ? Math.min(rawDiscount, Number(coupon.maxDiscount))
        : rawDiscount;
      const discountAmount = Math.min(basis, Math.max(0, capped));

      return {
        success: true,
        data: {
          valid: true,
          offerType: 'COUPON',
          code: coupon.code,
          discountAmount,
          finalSubtotal: Math.max(0, basis - discountAmount),
          message: `Coupon ${coupon.code} is valid and ready to apply.`,
        },
      };
    }

    if (body?.promotionId) {
      const promo = vendorPromotions.find(
        (p: any) =>
          (!p.tenantId || p.tenantId === cleanTenant) && p.id === body.promotionId
      );
      if (!promo) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'PROMOTION',
            promotionId: body.promotionId,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: 'Promotion not found.',
          },
        };
      }

      const norm = this.normalizePromotionForCustomer(promo, customerId);
      if (norm.isExpired) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'PROMOTION',
            promotionId: promo.id,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: 'This promotion has expired or is inactive.',
          },
        };
      }
      if (!norm.isEligible) {
        return {
          success: true,
          data: {
            valid: false,
            offerType: 'PROMOTION',
            promotionId: promo.id,
            requiresMembershipTier: norm.minMembershipTier,
            discountAmount: 0,
            finalSubtotal: subtotal,
            reason: norm.eligibilityReason || 'Membership eligibility required.',
          },
        };
      }

      const basis = subtotal > 0 ? subtotal : 1000;
      const discountAmount =
        norm.discountType === 'PERCENTAGE'
          ? Math.min(basis, Math.round((basis * norm.discountValue) / 100))
          : Math.min(basis, norm.discountValue);

      return {
        success: true,
        data: {
          valid: true,
          offerType: 'PROMOTION',
          promotionId: promo.id,
          discountAmount,
          finalSubtotal: Math.max(0, basis - discountAmount),
          message: `Promotion '${promo.title}' is active and eligible.`,
        },
      };
    }

    throw new BadRequestException('Provide coupon code or promotionId to validate.');
  }
}
