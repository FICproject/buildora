import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Link, useNavigate, useParams, useSearchParams } from 'react-router-dom';
import {
  AlertCircle,
  ArrowLeft,
  ArrowRight,
  Building2,
  ChevronLeft,
  ChevronRight,
  Clock,
  Layers,
  PackageOpen,
  RefreshCw,
  RotateCcw,
  Search,
  ShoppingCart,
  SlidersHorizontal,
  Sparkles,
  X,
} from 'lucide-react';
import {
  ActiveCategoryFilters,
  CategoryFilterDimension,
  filterConfigsToDimensions,
  getAvailableFiltersForCategory,
} from '@buildora/constants';
import { CategoryFilterConfiguration, Product } from '@buildora/types';
import { formatCurrency } from '@buildora/utils';
import { api } from '../services/api';
import { ProductCard } from '../components/common/ProductCard';
import { ActiveFilterChips, CategoryFilterSidebar } from '../components/catalog';
import {
  HierarchicalCategoryFilter,
  OrderMaterialsTaxonomyChild,
  OrderMaterialsTaxonomyMain,
} from '../components/orderMaterials/HierarchicalCategoryFilter';
import { Button } from '../components/ui/Button';
import { useAuthStore } from '../store/useAuthStore';
import { useCartStore } from '../store/useCartStore';
import { useOrderStore } from '../store/useOrderStore';

const PAGE_SIZE = 24;
const RECENT_CATS_KEY = 'buildora_om_recent_categories';
const RECENT_PRODUCTS_KEY = 'buildora_om_recent_products';

interface RecentCategoryEntry {
  mainSlug: string;
  mainName: string;
  childSlug?: string;
  childName?: string;
}

interface RecentProductEntry {
  id: string;
  slug: string;
  name: string;
  image?: string;
  price: number;
  unit?: string;
}

const SORT_OPTIONS = [
  { value: 'relevance', label: 'Relevance' },
  { value: 'price_asc', label: 'Price: Low to High' },
  { value: 'price_desc', label: 'Price: High to Low' },
  { value: 'rating', label: 'Top Rated' },
  { value: 'discount', label: 'Highest Discount' },
  { value: 'latest', label: 'Newest First' },
];

function readJsonStorage<T>(key: string): T[] {
  try {
    const raw = localStorage.getItem(key);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function writeJsonStorage<T>(key: string, items: T[]): void {
  try {
    localStorage.setItem(key, JSON.stringify(items));
  } catch {
    // ignore storage quota errors
  }
}

function parseOrderMaterialsFilters(
  searchParams: URLSearchParams,
  fallbackChildSlug?: string
): {
  activeFilters: ActiveCategoryFilters;
  childSlugs: string[];
  search: string;
  page: number;
} {
  const rawChildren = (searchParams.get('child') || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const childSlugs =
    rawChildren.length > 0
      ? Array.from(new Set(rawChildren))
      : fallbackChildSlug
      ? [fallbackChildSlug]
      : [];

  const brands = Array.from(
    new Set(
      (searchParams.get('brand') || '')
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean)
    )
  );
  const subcategories = Array.from(
    new Set(
      (searchParams.get('sub') || '')
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean)
    )
  );
  const inStockOnly = searchParams.get('inStock') === 'true';
  const asapOnly = searchParams.get('asap') === 'true';
  const minPrice = searchParams.get('minPrice') ? Number(searchParams.get('minPrice')) : undefined;
  const maxPrice = searchParams.get('maxPrice') ? Number(searchParams.get('maxPrice')) : undefined;
  const sortBy = searchParams.get('sort') || 'relevance';
  const search = (searchParams.get('q') || '').trim();
  const page = Math.max(1, Number(searchParams.get('page')) || 1);

  let specifications: Record<string, string[]> = {};
  const specsParam = searchParams.get('specs');
  if (specsParam) {
    try {
      const parsed = JSON.parse(specsParam);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        specifications = parsed;
      }
    } catch {
      specifications = {};
    }
  }

  return {
    activeFilters: {
      childCategories: childSlugs,
      brands,
      subcategories,
      inStockOnly,
      asapOnly,
      minPrice: Number.isFinite(minPrice) ? minPrice : undefined,
      maxPrice: Number.isFinite(maxPrice) ? maxPrice : undefined,
      specifications,
      sortBy,
    },
    childSlugs,
    search,
    page,
  };
}

const CategoryImage: React.FC<{
  src?: string;
  alt: string;
  fallback: React.ReactNode;
}> = ({ src, alt, fallback }) => {
  const [failed, setFailed] = useState(false);
  const cleanSrc = (src || '').trim();

  if (!cleanSrc || failed) {
    return (
      <div className="w-full h-full bg-gradient-to-br from-slate-100 via-blue-50/70 to-orange-50/40 flex items-center justify-center text-brand-blue-900/50">
        {fallback}
      </div>
    );
  }

  return (
    <img
      src={cleanSrc}
      alt={alt}
      loading="lazy"
      onError={() => setFailed(true)}
      className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
    />
  );
};

export const OrderMaterialsPage: React.FC = () => {
  const { mainSlug, childSlug } = useParams<{ mainSlug?: string; childSlug?: string }>();
  const [searchParams, setSearchParams] = useSearchParams();
  const navigate = useNavigate();

  const { isAuthenticated } = useAuthStore();
  const addItemToCart = useCartStore((s) => s.addItem);
  const { orders, syncWithBackend } = useOrderStore();

  // Taxonomy state from live backend
  const [mainCategories, setMainCategories] = useState<OrderMaterialsTaxonomyMain[]>([]);
  const [taxonomyLoading, setTaxonomyLoading] = useState(true);
  const [taxonomyError, setTaxonomyError] = useState<string | null>(null);

  // Listing state (for Child Category view or Landing search)
  const [products, setProducts] = useState<Product[]>([]);
  const [meta, setMeta] = useState({ total: 0, page: 1, limit: PAGE_SIZE, totalPages: 1 });
  const [productsLoading, setProductsLoading] = useState(false);
  const [productsError, setProductsError] = useState<string | null>(null);

  // Category-specific dynamic filter configuration + option pool
  const [dynamicFilterDimensions, setDynamicFilterDimensions] = useState<CategoryFilterDimension[]>([]);
  const [hasConfiguredFilters, setHasConfiguredFilters] = useState(false);
  const [facetSourceProducts, setFacetSourceProducts] = useState<Product[]>([]);
  const [isMobileFilterOpen, setIsMobileFilterOpen] = useState(false);

  // UX Enhancements: search input + real recently visited / viewed / order history
  const parsedUrl = useMemo(
    () => parseOrderMaterialsFilters(searchParams, childSlug),
    [searchParams, childSlug]
  );
  const [searchInput, setSearchInput] = useState(parsedUrl.search);
  const [recentCategories, setRecentCategories] = useState<RecentCategoryEntry[]>(() =>
    readJsonStorage<RecentCategoryEntry>(RECENT_CATS_KEY)
  );
  const [recentProducts, setRecentProducts] = useState<RecentProductEntry[]>(() =>
    readJsonStorage<RecentProductEntry>(RECENT_PRODUCTS_KEY)
  );

  useEffect(() => {
    setSearchInput(parsedUrl.search);
  }, [parsedUrl.search]);

  const loadTaxonomy = useCallback(async (silent = false) => {
    if (!silent) {
      setTaxonomyLoading(true);
      setTaxonomyError(null);
    }
    try {
      const tax = await api.getTaxonomyLive();
      const rawMains: any[] = Array.isArray(tax?.mainCategories)
        ? tax.mainCategories
        : Array.isArray(tax?.allMainCategories)
        ? tax.allMainCategories
        : [];
      const rawChildren: any[] = Array.isArray(tax?.childCategories) ? tax.childCategories : [];

      const activeMains: OrderMaterialsTaxonomyMain[] = rawMains
        .filter((m) => m && m.isActive !== false && m.showInNavigation !== false)
        .sort((a, b) => Number(a.sortOrder ?? 0) - Number(b.sortOrder ?? 0))
        .map((m) => {
          const embeddedChildren = Array.isArray(m.childCategories) ? m.childCategories : [];
          const childPool =
            embeddedChildren.length > 0
              ? embeddedChildren
              : rawChildren.filter((c) => c.mainCategoryId === m.id || c.mainCategorySlug === m.slug);

          const activeChildren: OrderMaterialsTaxonomyChild[] = childPool
            .filter((c: any) => c && c.isActive !== false)
            .sort((a: any, b: any) => Number(a.sortOrder ?? 0) - Number(b.sortOrder ?? 0))
            .map((c: any) => ({
              id: c.id,
              name: c.name,
              slug: c.slug,
              description: c.description || '',
              image: c.image || c.imageUrl || '',
              imageUrl: c.imageUrl || c.image || '',
              mainCategoryId: m.id,
              mainCategorySlug: m.slug,
              mainCategoryName: m.name,
              productCount: typeof c.productCount === 'number' ? c.productCount : c.itemCount ?? 0,
              isActive: c.isActive !== false,
            }));

          return {
            id: m.id,
            name: m.name,
            slug: m.slug,
            description: m.description || '',
            image: m.image || m.imageUrl || '',
            imageUrl: m.imageUrl || m.image || '',
            childCount: activeChildren.length,
            productCount: typeof m.productCount === 'number' ? m.productCount : m.itemCount ?? 0,
            isActive: m.isActive !== false,
            showInNavigation: m.showInNavigation !== false,
            childCategories: activeChildren,
          };
        });

      setMainCategories(activeMains);
      setTaxonomyError(null);
    } catch (err: any) {
      if (!silent) {
        setTaxonomyError(err?.message || 'Unable to load construction material categories.');
      }
    } finally {
      if (!silent) {
        setTaxonomyLoading(false);
      }
    }
  }, []);

  useEffect(() => {
    void loadTaxonomy(false);
    const onRealtimeCatalog = () => void loadTaxonomy(true);
    window.addEventListener('buildora:realtime:catalog', onRealtimeCatalog);
    return () => window.removeEventListener('buildora:realtime:catalog', onRealtimeCatalog);
  }, [loadTaxonomy]);

  // Sync customer order history for real Quick Reorder when authenticated
  useEffect(() => {
    if (isAuthenticated && orders.length === 0) {
      void syncWithBackend();
    }
  }, [isAuthenticated, orders.length, syncWithBackend]);

  // Resolve active Main Category and Child Category from route parameters
  const selectedMain = useMemo(() => {
    if (!mainSlug) return null;
    const needle = mainSlug.toLowerCase();
    return (
      mainCategories.find(
        (m) => m.slug.toLowerCase() === needle || m.id.toLowerCase() === needle
      ) || null
    );
  }, [mainCategories, mainSlug]);

  const selectedChild = useMemo(() => {
    if (!selectedMain || !childSlug) return null;
    const needle = childSlug.toLowerCase();
    return (
      selectedMain.childCategories.find(
        (c) => c.slug.toLowerCase() === needle || c.id.toLowerCase() === needle
      ) || null
    );
  }, [selectedMain, childSlug]);

  // Track genuinely visited categories
  useEffect(() => {
    if (!selectedMain) return;
    const entry: RecentCategoryEntry = selectedChild
      ? {
          mainSlug: selectedMain.slug,
          mainName: selectedMain.name,
          childSlug: selectedChild.slug,
          childName: selectedChild.name,
        }
      : {
          mainSlug: selectedMain.slug,
          mainName: selectedMain.name,
        };
    setRecentCategories((prev) => {
      const next = [
        entry,
        ...prev.filter(
          (item) =>
            !(
              item.mainSlug === entry.mainSlug &&
              (item.childSlug || '') === (entry.childSlug || '')
            )
        ),
      ].slice(0, 6);
      writeJsonStorage(RECENT_CATS_KEY, next);
      return next;
    });
  }, [selectedMain, selectedChild]);

  // Popular material shortcuts computed strictly from real active child categories with stock
  const popularShortcuts = useMemo(() => {
    return mainCategories
      .flatMap((m) =>
        m.childCategories.map((c) => ({
          mainSlug: m.slug,
          mainName: m.name,
          child: c,
        }))
      )
      .filter((x) => (x.child.productCount ?? 0) > 0)
      .sort((a, b) => (b.child.productCount ?? 0) - (a.child.productCount ?? 0))
      .slice(0, 6);
  }, [mainCategories]);

  // Real reorder items derived from authenticated order history
  const quickReorderItems = useMemo(() => {
    if (!isAuthenticated || orders.length === 0) return [];
    const seen = new Set<string>();
    const list: Array<{
      productId: string;
      name: string;
      image: string;
      unit: string;
      price: number;
    }> = [];
    for (const order of orders) {
      for (const item of order.items || []) {
        if (!item?.productId || seen.has(item.productId)) continue;
        seen.add(item.productId);
        list.push({
          productId: item.productId,
          name: item.name,
          image: item.image,
          unit: item.unit || 'Unit',
          price: item.unitPrice,
        });
        if (list.length >= 4) return list;
      }
    }
    return list;
  }, [isAuthenticated, orders]);

  // Load configured filter dimensions & facet counts when browsing a Child Category
  useEffect(() => {
    if (!selectedMain || !selectedChild) {
      setDynamicFilterDimensions([]);
      setHasConfiguredFilters(false);
      setFacetSourceProducts([]);
      return;
    }

    let active = true;
    const childScope =
      parsedUrl.childSlugs.length > 0 ? parsedUrl.childSlugs : [selectedChild.slug];

    Promise.all([
      api.getFilters(selectedChild.slug),
      api.getProductsPaginated({
        mainCategory: selectedMain.slug,
        childCategory: childScope.join(','),
        page: 1,
        limit: 200,
      }),
    ])
      .then(([filtersRes, facetRes]) => {
        if (!active) return;
        const cfgs: CategoryFilterConfiguration[] = Array.isArray(filtersRes?.filterConfigs)
          ? filtersRes.filterConfigs
          : [];
        const dims = filterConfigsToDimensions(cfgs);
        setDynamicFilterDimensions(dims);
        setHasConfiguredFilters(
          typeof filtersRes?.hasFilterConfiguration === 'boolean'
            ? filtersRes.hasFilterConfiguration
            : dims.length > 0
        );
        setFacetSourceProducts(facetRes.products);
      })
      .catch(() => {
        if (!active) return;
        setDynamicFilterDimensions([]);
        setHasConfiguredFilters(false);
      });

    return () => {
      active = false;
    };
  }, [selectedMain, selectedChild, parsedUrl.childSlugs.join(',')]);

  // Determine active view mode: LANDING_SEARCH vs CHILD_PRODUCTS vs MAIN_CHILDREN vs LANDING_MAINS
  const isLandingSearch = !mainSlug && Boolean(parsedUrl.search);
  const isChildProductsView = Boolean(selectedMain && selectedChild);

  // Load paginated backend products ONLY when viewing a Child Category or running a Landing search
  const loadProducts = useCallback(async () => {
    if (!isChildProductsView && !isLandingSearch) {
      setProducts([]);
      setMeta({ total: 0, page: 1, limit: PAGE_SIZE, totalPages: 1 });
      setProductsError(null);
      return;
    }

    setProductsLoading(true);
    setProductsError(null);
    try {
      const f = parsedUrl.activeFilters;
      const res = isChildProductsView && selectedMain && selectedChild
        ? await api.getProductsPaginated({
            mainCategory: selectedMain.slug,
            childCategory:
              parsedUrl.childSlugs.length > 0
                ? parsedUrl.childSlugs.join(',')
                : selectedChild.slug,
            subcategory: f.subcategories.length > 0 ? f.subcategories.join(',') : undefined,
            brand: f.brands.length > 0 ? f.brands.join(',') : undefined,
            search: parsedUrl.search || undefined,
            minPrice: f.minPrice,
            maxPrice: f.maxPrice,
            inStockOnly: f.inStockOnly,
            asapOnly: f.asapOnly,
            specifications:
              Object.keys(f.specifications || {}).length > 0 ? f.specifications : undefined,
            sortBy: f.sortBy,
            page: parsedUrl.page,
            limit: PAGE_SIZE,
          })
        : await api.getProductsPaginated({
            search: parsedUrl.search,
            sortBy: f.sortBy,
            page: parsedUrl.page,
            limit: PAGE_SIZE,
          });

      setProducts(res.products);
      setMeta(res.meta);
    } catch (err: any) {
      setProductsError(err?.message || 'Unable to load products right now.');
    } finally {
      setProductsLoading(false);
    }
  }, [
    isChildProductsView,
    isLandingSearch,
    selectedMain,
    selectedChild,
    parsedUrl,
  ]);

  useEffect(() => {
    void loadProducts();
  }, [loadProducts]);

  // Commit filters cleanly into URL parameters
  const commitUrlState = useCallback(
    (
      nextFilters: ActiveCategoryFilters,
      options?: { search?: string; page?: number; childSlugs?: string[] }
    ) => {
      const params = new URLSearchParams();
      const childList = options?.childSlugs ?? nextFilters.childCategories ?? [];
      if (childList.length > 0) {
        const defaultOnly =
          childSlug && childList.length === 1 && childList[0] === childSlug;
        if (!defaultOnly) {
          params.set('child', Array.from(new Set(childList)).join(','));
        }
      }
      if (nextFilters.brands?.length) params.set('brand', nextFilters.brands.join(','));
      if (nextFilters.subcategories?.length) params.set('sub', nextFilters.subcategories.join(','));
      if (nextFilters.inStockOnly) params.set('inStock', 'true');
      if (nextFilters.asapOnly) params.set('asap', 'true');
      if (nextFilters.minPrice !== undefined) params.set('minPrice', String(nextFilters.minPrice));
      if (nextFilters.maxPrice !== undefined) params.set('maxPrice', String(nextFilters.maxPrice));
      if (nextFilters.sortBy && nextFilters.sortBy !== 'relevance') {
        params.set('sort', nextFilters.sortBy);
      }
      if (nextFilters.specifications && Object.keys(nextFilters.specifications).length > 0) {
        params.set('specs', JSON.stringify(nextFilters.specifications));
      }
      const cleanQ = (options?.search !== undefined ? options.search : parsedUrl.search).trim();
      if (cleanQ) params.set('q', cleanQ);
      const nextPage = options?.page ?? 1;
      if (nextPage > 1) params.set('page', String(nextPage));

      setSearchParams(params);
    },
    [childSlug, parsedUrl.search, setSearchParams]
  );

  const handleResetFilters = () => {
    commitUrlState(
      {
        childCategories: selectedChild ? [selectedChild.slug] : [],
        brands: [],
        subcategories: [],
        inStockOnly: false,
        asapOnly: false,
        specifications: {},
        sortBy: parsedUrl.activeFilters.sortBy,
      },
      {
        childSlugs: selectedChild ? [selectedChild.slug] : [],
        page: 1,
      }
    );
  };

  // Dynamic attribute filters for selected Child Category (childCategory flat loop excluded — handled by HierarchicalCategoryFilter)
  const sidebarFilters = useMemo(() => {
    if (!selectedChild) return [];
    const childProducts = facetSourceProducts.length > 0 ? facetSourceProducts : products;
    const raw = getAvailableFiltersForCategory(
      selectedChild.slug,
      childProducts,
      (selectedChild as any).subcategories || [],
      undefined,
      hasConfiguredFilters ? dynamicFilterDimensions : undefined,
      parsedUrl.activeFilters,
      hasConfiguredFilters
    );
    return raw.filter((f) => f.id !== 'childCategory');
  }, [
    selectedChild,
    facetSourceProducts,
    products,
    hasConfiguredFilters,
    dynamicFilterDimensions,
    parsedUrl.activeFilters,
  ]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = searchInput.trim();
    commitUrlState(parsedUrl.activeFilters, { search: clean, page: 1 });
  };

  const trackRecentlyViewedProduct = (product: Product) => {
    const entry: RecentProductEntry = {
      id: product.id,
      slug: product.slug || product.id,
      name: product.name,
      image: product.images?.[0],
      price: product.price,
      unit: product.unit,
    };
    setRecentProducts((prev) => {
      const next = [entry, ...prev.filter((p) => p.id !== entry.id)].slice(0, 6);
      writeJsonStorage(RECENT_PRODUCTS_KEY, next);
      return next;
    });
  };

  const renderPagination = () => {
    if (meta.totalPages <= 1) return null;
    const startIdx = (meta.page - 1) * meta.limit + 1;
    const endIdx = Math.min(meta.total, meta.page * meta.limit);
    return (
      <div className="flex flex-col sm:flex-row items-center justify-between gap-3 pt-6 border-t border-slate-200">
        <span className="text-xs text-slate-500">
          Showing <strong>{startIdx}–{endIdx}</strong> of <strong>{meta.total}</strong> materials
        </span>
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            disabled={meta.page <= 1}
            onClick={() => commitUrlState(parsedUrl.activeFilters, { page: meta.page - 1 })}
            className="px-3 py-1.5 rounded-xl border border-slate-200 bg-white text-xs font-bold text-slate-700 hover:bg-slate-50 disabled:opacity-40 cursor-pointer disabled:cursor-not-allowed inline-flex items-center gap-1"
          >
            <ChevronLeft className="w-3.5 h-3.5" /> Prev
          </button>
          {Array.from({ length: Math.min(5, meta.totalPages) }).map((_, idx) => {
            const pageNum = idx + 1;
            const active = pageNum === meta.page;
            return (
              <button
                key={pageNum}
                type="button"
                onClick={() => commitUrlState(parsedUrl.activeFilters, { page: pageNum })}
                className={`w-8 h-8 rounded-xl text-xs font-black transition-colors cursor-pointer ${
                  active
                    ? 'bg-brand-blue-900 text-white shadow-xs'
                    : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                }`}
              >
                {pageNum}
              </button>
            );
          })}
          <button
            type="button"
            disabled={meta.page >= meta.totalPages}
            onClick={() => commitUrlState(parsedUrl.activeFilters, { page: meta.page + 1 })}
            className="px-3 py-1.5 rounded-xl border border-slate-200 bg-white text-xs font-bold text-slate-700 hover:bg-slate-50 disabled:opacity-40 cursor-pointer disabled:cursor-not-allowed inline-flex items-center gap-1"
          >
            Next <ChevronRight className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>
    );
  };

  // Loading state while fetching initial taxonomy
  if (taxonomyLoading && mainCategories.length === 0) {
    return (
      <div className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 py-8 space-y-6">
        <div className="h-8 w-72 bg-slate-200 rounded-xl animate-pulse" />
        <div className="h-4 w-96 max-w-full bg-slate-200 rounded-lg animate-pulse" />
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-5">
          {Array.from({ length: 8 }).map((_, idx) => (
            <div key={idx} className="rounded-2xl border border-slate-200 bg-white overflow-hidden animate-pulse">
              <div className="aspect-[16/10] bg-slate-200" />
              <div className="p-4 space-y-2">
                <div className="h-4 w-2/3 bg-slate-200 rounded" />
                <div className="h-3 w-full bg-slate-100 rounded" />
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  // Error state when taxonomy fails
  if (taxonomyError && mainCategories.length === 0) {
    return (
      <div className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 py-14">
        <div className="max-w-lg mx-auto rounded-2xl border border-rose-200 bg-rose-50/70 p-8 text-center space-y-4">
          <AlertCircle className="w-10 h-10 text-rose-600 mx-auto" />
          <h1 className="text-lg font-black text-slate-900">Unable to Load Categories</h1>
          <p className="text-xs text-slate-600">{taxonomyError}</p>
          <Button size="sm" onClick={() => void loadTaxonomy(false)} leftIcon={<RefreshCw className="w-3.5 h-3.5" />}>
            Retry
          </Button>
        </div>
      </div>
    );
  }

  // Invalid Main/Child slug guard
  if ((mainSlug && !selectedMain) || (childSlug && !selectedChild)) {
    return (
      <div className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 py-14">
        <div className="max-w-lg mx-auto rounded-2xl border border-slate-200 bg-white p-8 text-center space-y-4 shadow-sm">
          <PackageOpen className="w-10 h-10 text-slate-400 mx-auto" />
          <h1 className="text-lg font-black text-slate-900">Category Unavailable</h1>
          <p className="text-xs text-slate-500">
            This category may be inactive or no longer part of the active catalogue.
          </p>
          <div className="flex items-center justify-center gap-3">
            {selectedMain && (
              <Button variant="outline" size="sm" onClick={() => navigate(`/order-materials/${selectedMain.slug}`)}>
                Back to {selectedMain.name}
              </Button>
            )}
            <Button size="sm" onClick={() => navigate('/order-materials')}>
              Back to Categories
            </Button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 py-6 sm:py-8 space-y-6">
      {/* BREADCRUMB NAVIGATION */}
      <nav aria-label="Breadcrumb" className="flex flex-wrap items-center gap-1.5 text-xs text-slate-500">
        <Link to="/" className="hover:text-brand-blue-900 font-semibold">
          Home
        </Link>
        <ChevronRight className="w-3.5 h-3.5 text-slate-400" />
        {selectedMain ? (
          <Link to="/order-materials" className="hover:text-brand-blue-900 font-semibold">
            Order Materials
          </Link>
        ) : (
          <span className="font-bold text-slate-900">Order Materials</span>
        )}
        {selectedMain && (
          <>
            <ChevronRight className="w-3.5 h-3.5 text-slate-400" />
            {selectedChild ? (
              <Link
                to={`/order-materials/${selectedMain.slug}`}
                className="hover:text-brand-blue-900 font-semibold"
              >
                {selectedMain.name}
              </Link>
            ) : (
              <span className="font-bold text-slate-900">{selectedMain.name}</span>
            )}
          </>
        )}
        {selectedChild && (
          <>
            <ChevronRight className="w-3.5 h-3.5 text-slate-400" />
            <span className="font-bold text-slate-900">{selectedChild.name}</span>
          </>
        )}
      </nav>

      {/* STAGE HEADER + SEARCH */}
      <div className="bg-white rounded-2xl border border-slate-200/90 shadow-2xs p-5 sm:p-6 space-y-4">
        <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
          <div className="space-y-1">
            {selectedMain && !selectedChild && (
              <button
                type="button"
                onClick={() => navigate('/order-materials')}
                className="inline-flex items-center gap-1.5 text-xs font-bold text-brand-blue-800 hover:text-brand-orange-600 mb-1 cursor-pointer"
              >
                <ArrowLeft className="w-3.5 h-3.5" /> Back to Categories
              </button>
            )}
            {selectedMain && selectedChild && (
              <button
                type="button"
                onClick={() => navigate(`/order-materials/${selectedMain.slug}`)}
                className="inline-flex items-center gap-1.5 text-xs font-bold text-brand-blue-800 hover:text-brand-orange-600 mb-1 cursor-pointer"
              >
                <ArrowLeft className="w-3.5 h-3.5" /> Back to {selectedMain.name}
              </button>
            )}
            <h1 className="text-xl sm:text-2xl lg:text-3xl font-black text-slate-900 tracking-tight">
              {selectedChild
                ? selectedChild.name
                : selectedMain
                ? selectedMain.name
                : 'Shop Construction Materials'}
            </h1>
            <p className="text-xs sm:text-sm text-slate-500 max-w-2xl">
              {selectedChild
                ? selectedChild.description ||
                  `Browse verified ${selectedChild.name} products ready for 60-minute jobsite delivery.`
                : selectedMain
                ? selectedMain.description ||
                  `Select a subcategory inside ${selectedMain.name} to browse certified materials.`
                : 'Explore construction materials from trusted vendors and find everything you need for your project.'}
            </p>
          </div>

          {/* Search input & button (visible on Landing and Child Product Listing) */}
          {(!selectedMain || selectedChild) && (
            <form onSubmit={handleSearchSubmit} className="flex items-center gap-2 w-full lg:w-[400px] shrink-0">
              <div className="relative flex-1">
                <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
                <input
                  type="text"
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                  placeholder={
                    selectedChild
                      ? `Search in ${selectedChild.name}...`
                      : 'Search cement, TMT steel, pipes, wires...'
                  }
                  className="w-full pl-9 pr-8 py-2.5 text-xs rounded-xl border border-slate-200 bg-slate-50 focus:bg-white focus:outline-none focus:border-brand-blue-500"
                />
                {searchInput && (
                  <button
                    type="button"
                    onClick={() => {
                      setSearchInput('');
                      commitUrlState(parsedUrl.activeFilters, { search: '', page: 1 });
                    }}
                    aria-label="Clear search"
                    className="absolute right-2.5 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600 cursor-pointer"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>
              <Button type="submit" size="sm" variant="primary" className="shrink-0 py-2.5 px-4">
                Search
              </Button>
            </form>
          )}
        </div>

        {/* Popular Material Shortcuts on Landing (from actual active categories only) */}
        {!selectedMain && popularShortcuts.length > 0 && (
          <div className="flex flex-wrap items-center gap-2 pt-2 border-t border-slate-100">
            <span className="text-[11px] font-bold uppercase tracking-wider text-slate-400 inline-flex items-center gap-1 mr-1">
              <Sparkles className="w-3 h-3 text-brand-orange-500" /> Popular Materials:
            </span>
            {popularShortcuts.map((item) => (
              <Link
                key={item.child.id}
                to={`/order-materials/${item.mainSlug}/${item.child.slug}`}
                className="text-xs font-semibold px-3 py-1 rounded-full bg-slate-100 hover:bg-brand-blue-900 hover:text-white text-slate-700 transition-colors"
              >
                {item.child.name}
              </Link>
            ))}
          </div>
        )}
      </div>

      {/* STAGE 1A: LANDING SEARCH RESULTS (ONLY WHEN SEARCH QUERY SUBMITTED ON LANDING) */}
      {isLandingSearch && (
        <section className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <h2 className="text-base sm:text-lg font-black text-slate-900">
                Search Results for "{parsedUrl.search}"
              </h2>
              <p className="text-xs text-slate-500">{meta.total} matching materials found</p>
            </div>
            <Button
              variant="outline"
              size="sm"
              onClick={() => {
                setSearchInput('');
                commitUrlState(parsedUrl.activeFilters, { search: '', page: 1 });
              }}
            >
              Back to Main Categories
            </Button>
          </div>

          {productsLoading ? (
            <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 gap-4 animate-pulse">
              {Array.from({ length: 10 }).map((_, idx) => (
                <div key={idx} className="h-72 rounded-2xl bg-white border border-slate-200" />
              ))}
            </div>
          ) : productsError ? (
            <div className="rounded-2xl border border-rose-200 bg-rose-50 p-6 text-center space-y-3">
              <p className="text-xs font-bold text-rose-700">{productsError}</p>
              <Button size="sm" variant="outline" onClick={() => void loadProducts()}>
                Retry
              </Button>
            </div>
          ) : products.length === 0 ? (
            <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center space-y-3">
              <PackageOpen className="w-10 h-10 text-slate-300 mx-auto" />
              <p className="text-sm font-bold text-slate-800">No materials found for "{parsedUrl.search}"</p>
              <Button
                size="sm"
                variant="outline"
                onClick={() => {
                  setSearchInput('');
                  commitUrlState(parsedUrl.activeFilters, { search: '', page: 1 });
                }}
              >
                Explore Categories Instead
              </Button>
            </div>
          ) : (
            <>
              <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 gap-3 sm:gap-4">
                {products.map((product) => (
                  <div key={product.id} onClickCapture={() => trackRecentlyViewedProduct(product)}>
                    <ProductCard product={product} />
                  </div>
                ))}
              </div>
              {renderPagination()}
            </>
          )}
        </section>
      )}

      {/* STAGE 1B: MAIN CATEGORIES GRID (/order-materials) */}
      {!selectedMain && !isLandingSearch && (
        <div className="space-y-8">
          <section className="space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-base sm:text-lg font-black text-slate-900">
                Select a Main Category
              </h2>
              <span className="text-xs font-semibold text-slate-500">
                {mainCategories.length} active categories
              </span>
            </div>

            {mainCategories.length === 0 ? (
              <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center space-y-2">
                <PackageOpen className="w-9 h-9 text-slate-300 mx-auto" />
                <p className="text-sm font-bold text-slate-700">No active categories available right now.</p>
              </div>
            ) : (
              <div
                data-testid="order-materials-main-categories"
                className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4 sm:gap-5"
              >
                {mainCategories.map((main) => (
                  <Link
                    key={main.id}
                    to={`/order-materials/${main.slug}`}
                    className="group bg-white rounded-2xl border border-slate-200/90 hover:border-brand-blue-400 shadow-card hover:shadow-card-hover overflow-hidden flex flex-col transition-all duration-200"
                  >
                    <div className="aspect-[16/10] w-full overflow-hidden bg-slate-100 relative">
                      <CategoryImage
                        src={main.image || main.imageUrl}
                        alt={main.name}
                        fallback={<Building2 className="w-10 h-10" />}
                      />
                      <span className="absolute top-3 right-3 px-2.5 py-1 rounded-full bg-white/95 backdrop-blur-xs text-[10px] font-black text-brand-blue-900 shadow-xs">
                        {main.childCategories.length} Categories
                      </span>
                    </div>

                    <div className="p-4 flex-1 flex flex-col justify-between gap-3">
                      <div className="space-y-1">
                        <h3 className="text-sm sm:text-base font-black text-slate-900 group-hover:text-brand-blue-900 transition-colors">
                          {main.name}
                        </h3>
                        {main.description && (
                          <p className="text-xs text-slate-500 line-clamp-2">{main.description}</p>
                        )}
                      </div>

                      <div className="pt-2 border-t border-slate-100 flex items-center justify-between text-xs font-bold text-brand-blue-800 group-hover:text-brand-orange-600">
                        <span>View Categories</span>
                        <ArrowRight className="w-4 h-4 group-hover:translate-x-0.5 transition-transform" />
                      </div>
                    </div>
                  </Link>
                ))}
              </div>
            )}
          </section>

          {/* Recently Visited Categories (shown only when user has visited >= 1 category) */}
          {recentCategories.length > 0 && (
            <section className="space-y-3">
              <h2 className="text-sm font-black text-slate-900 flex items-center gap-1.5">
                <Clock className="w-4 h-4 text-brand-blue-800" />
                Recently Visited Categories
              </h2>
              <div className="flex flex-wrap gap-2">
                {recentCategories.map((rc) => (
                  <Link
                    key={`${rc.mainSlug}-${rc.childSlug || 'main'}`}
                    to={
                      rc.childSlug
                        ? `/order-materials/${rc.mainSlug}/${rc.childSlug}`
                        : `/order-materials/${rc.mainSlug}`
                    }
                    className="px-3.5 py-2 rounded-xl bg-white border border-slate-200 hover:border-brand-blue-400 text-xs font-bold text-slate-700 hover:text-brand-blue-900 shadow-2xs transition-colors"
                  >
                    {rc.childName ? `${rc.mainName} → ${rc.childName}` : rc.mainName}
                  </Link>
                ))}
              </div>
            </section>
          )}

          {/* Recently Viewed Products (shown only when real viewed products exist) */}
          {recentProducts.length > 0 && (
            <section className="space-y-3">
              <h2 className="text-sm font-black text-slate-900">Recently Viewed Materials</h2>
              <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-6 gap-3">
                {recentProducts.map((rp) => (
                  <Link
                    key={rp.id}
                    to={`/products/${rp.slug}`}
                    className="bg-white rounded-xl border border-slate-200 hover:border-brand-blue-400 p-2.5 space-y-2 transition-colors"
                  >
                    <div className="aspect-square rounded-lg bg-slate-100 overflow-hidden">
                      <CategoryImage
                        src={rp.image}
                        alt={rp.name}
                        fallback={<Layers className="w-6 h-6" />}
                      />
                    </div>
                    <div className="text-xs font-bold text-slate-800 line-clamp-1">{rp.name}</div>
                    <div className="text-xs font-black text-brand-blue-900">
                      {formatCurrency(rp.price)}
                    </div>
                  </Link>
                ))}
              </div>
            </section>
          )}

          {/* Quick Reorder from real customer order history */}
          {quickReorderItems.length > 0 && (
            <section className="space-y-3">
              <h2 className="text-sm font-black text-slate-900 flex items-center gap-1.5">
                <ShoppingCart className="w-4 h-4 text-brand-orange-500" />
                Quick Reorder From Past Orders
              </h2>
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
                {quickReorderItems.map((item) => (
                  <div
                    key={item.productId}
                    className="bg-white rounded-xl border border-slate-200 p-3 flex items-center justify-between gap-3"
                  >
                    <div className="min-w-0">
                      <p className="text-xs font-bold text-slate-900 truncate">{item.name}</p>
                      <p className="text-[11px] text-slate-500">
                        {formatCurrency(item.price)} / {item.unit}
                      </p>
                    </div>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() =>
                        addItemToCart({
                          id: item.productId,
                          name: item.name,
                          price: item.price,
                          images: item.image ? [item.image] : [],
                          unit: item.unit,
                        } as any)
                      }
                      className="shrink-0"
                    >
                      Reorder
                    </Button>
                  </div>
                ))}
              </div>
            </section>
          )}
        </div>
      )}

      {/* STAGE 2: CHILD CATEGORIES SELECTION (/order-materials/:mainSlug) */}
      {selectedMain && !selectedChild && (
        <section className="space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="text-base sm:text-lg font-black text-slate-900">
              {selectedMain.name} Subcategories
            </h2>
            <span className="text-xs font-semibold text-slate-500">
              {selectedMain.childCategories.length} categories
            </span>
          </div>

          {selectedMain.childCategories.length === 0 ? (
            <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center space-y-3">
              <PackageOpen className="w-9 h-9 text-slate-300 mx-auto" />
              <p className="text-sm font-bold text-slate-700">
                No active subcategories configured under {selectedMain.name}.
              </p>
              <Button size="sm" variant="outline" onClick={() => navigate('/order-materials')}>
                Back to Categories
              </Button>
            </div>
          ) : (
            <div
              data-testid="order-materials-child-categories"
              className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4 sm:gap-5"
            >
              {selectedMain.childCategories.map((child) => (
                <Link
                  key={child.id}
                  to={`/order-materials/${selectedMain.slug}/${child.slug}`}
                  className="group bg-white rounded-2xl border border-slate-200/90 hover:border-brand-blue-400 shadow-card hover:shadow-card-hover overflow-hidden flex flex-col transition-all duration-200"
                >
                  <div className="aspect-[16/10] w-full overflow-hidden bg-slate-100 relative">
                    <CategoryImage
                      src={child.image || child.imageUrl}
                      alt={child.name}
                      fallback={<Layers className="w-9 h-9" />}
                    />
                    <span className="absolute top-3 right-3 px-2.5 py-1 rounded-full bg-white/95 backdrop-blur-xs text-[10px] font-black text-brand-blue-900 shadow-xs">
                      {child.productCount ?? 0} Products
                    </span>
                  </div>

                  <div className="p-4 flex-1 flex flex-col justify-between gap-3">
                    <div className="space-y-1">
                      <h3 className="text-sm sm:text-base font-black text-slate-900 group-hover:text-brand-blue-900 transition-colors">
                        {child.name}
                      </h3>
                      {child.description && (
                        <p className="text-xs text-slate-500 line-clamp-2">{child.description}</p>
                      )}
                    </div>

                    <div className="pt-2 border-t border-slate-100 flex items-center justify-between text-xs font-bold text-brand-blue-800 group-hover:text-brand-orange-600">
                      <span>Browse Products</span>
                      <ArrowRight className="w-4 h-4 group-hover:translate-x-0.5 transition-transform" />
                    </div>
                  </div>
                </Link>
              ))}
            </div>
          )}
        </section>
      )}

      {/* STAGE 3: CHILD CATEGORY PRODUCT LISTING + HIERARCHICAL FILTERS (/order-materials/:mainSlug/:childSlug) */}
      {isChildProductsView && selectedMain && selectedChild && (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Desktop Left Sidebar */}
          <div className="hidden lg:block lg:col-span-3 space-y-4">
            <HierarchicalCategoryFilter
              mainCategory={selectedMain}
              selectedChildSlugs={parsedUrl.childSlugs}
              onChangeSelectedChildren={(nextChildren) => {
                if (nextChildren.length === 1 && nextChildren[0] !== selectedChild.slug) {
                  navigate(`/order-materials/${selectedMain.slug}/${nextChildren[0]}`);
                  return;
                }
                const targetSlugs =
                  nextChildren.length > 0 ? nextChildren : [selectedChild.slug];
                commitUrlState(
                  { ...parsedUrl.activeFilters, childCategories: targetSlugs },
                  { childSlugs: targetSlugs, page: 1 }
                );
              }}
            />
            <CategoryFilterSidebar
              availableFilters={sidebarFilters}
              activeFilters={parsedUrl.activeFilters}
              onChangeFilters={(updated) => commitUrlState(updated, { page: 1 })}
              onResetFilters={handleResetFilters}
              totalResultsCount={meta.total}
            />
          </div>

          {/* Right Product Listing Column */}
          <div className="lg:col-span-9 space-y-4">
            {/* Toolbar: Count, Mobile Filter Trigger, Sort */}
            <div className="bg-white rounded-2xl border border-slate-200/90 px-4 py-3 flex flex-wrap items-center justify-between gap-3">
              <div className="flex items-center gap-2 text-xs text-slate-600">
                <button
                  type="button"
                  onClick={() => setIsMobileFilterOpen(true)}
                  className="lg:hidden inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-slate-200 bg-slate-50 font-bold text-slate-800 cursor-pointer"
                >
                  <SlidersHorizontal className="w-3.5 h-3.5 text-brand-blue-900" />
                  <span>Filters</span>
                </button>
                <span>
                  <strong className="text-slate-900">{meta.total}</strong>{' '}
                  {meta.total === 1 ? 'product' : 'products'} available
                </span>
              </div>

              <div className="flex items-center gap-2">
                <label htmlFor="om-sort" className="text-xs font-semibold text-slate-500">
                  Sort by:
                </label>
                <select
                  id="om-sort"
                  value={parsedUrl.activeFilters.sortBy}
                  onChange={(e) =>
                    commitUrlState(
                      { ...parsedUrl.activeFilters, sortBy: e.target.value },
                      { page: 1 }
                    )
                  }
                  className="text-xs font-bold text-slate-800 bg-slate-50 border border-slate-200 rounded-xl px-3 py-1.5 focus:outline-none focus:border-brand-blue-500 cursor-pointer"
                >
                  {SORT_OPTIONS.map((opt) => (
                    <option key={opt.value} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            {/* Active Filter Chips */}
            <ActiveFilterChips
              activeFilters={{
                ...parsedUrl.activeFilters,
                childCategories:
                  parsedUrl.childSlugs.length > 1 ||
                  (parsedUrl.childSlugs.length === 1 && parsedUrl.childSlugs[0] !== selectedChild.slug)
                    ? parsedUrl.childSlugs
                    : [],
              }}
              availableFilters={sidebarFilters}
              onRemoveChildCategory={(slugToRemove) => {
                const remaining = parsedUrl.childSlugs.filter((s) => s !== slugToRemove);
                const next = remaining.length > 0 ? remaining : [selectedChild.slug];
                commitUrlState(
                  { ...parsedUrl.activeFilters, childCategories: next },
                  { childSlugs: next, page: 1 }
                );
              }}
              onRemoveBrand={(b) =>
                commitUrlState(
                  {
                    ...parsedUrl.activeFilters,
                    brands: parsedUrl.activeFilters.brands.filter((x) => x !== b),
                  },
                  { page: 1 }
                )
              }
              onRemoveSubcategory={(s) =>
                commitUrlState(
                  {
                    ...parsedUrl.activeFilters,
                    subcategories: parsedUrl.activeFilters.subcategories.filter((x) => x !== s),
                  },
                  { page: 1 }
                )
              }
              onRemoveSpec={(dimId, val) => {
                const nextSpecs = { ...parsedUrl.activeFilters.specifications };
                const remaining = (nextSpecs[dimId] || []).filter((v) => v !== val);
                if (remaining.length === 0) delete nextSpecs[dimId];
                else nextSpecs[dimId] = remaining;
                commitUrlState({ ...parsedUrl.activeFilters, specifications: nextSpecs }, { page: 1 });
              }}
              onRemovePrice={() =>
                commitUrlState(
                  { ...parsedUrl.activeFilters, minPrice: undefined, maxPrice: undefined },
                  { page: 1 }
                )
              }
              onRemoveInStock={() =>
                commitUrlState({ ...parsedUrl.activeFilters, inStockOnly: false }, { page: 1 })
              }
              onRemoveAsap={() =>
                commitUrlState({ ...parsedUrl.activeFilters, asapOnly: false }, { page: 1 })
              }
              onClearAll={handleResetFilters}
            />

            {/* Product Grid States */}
            {productsLoading ? (
              <div className="grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-4 gap-3 sm:gap-4 animate-pulse">
                {Array.from({ length: 8 }).map((_, idx) => (
                  <div key={idx} className="h-72 rounded-2xl bg-white border border-slate-200" />
                ))}
              </div>
            ) : productsError ? (
              <div className="rounded-2xl border border-rose-200 bg-rose-50/70 p-8 text-center space-y-3">
                <AlertCircle className="w-8 h-8 text-rose-600 mx-auto" />
                <p className="text-xs font-bold text-rose-800">{productsError}</p>
                <Button size="sm" variant="outline" onClick={() => void loadProducts()}>
                  Retry
                </Button>
              </div>
            ) : products.length === 0 ? (
              <div className="rounded-2xl border border-slate-200 bg-white p-10 text-center space-y-3">
                <PackageOpen className="w-10 h-10 text-slate-300 mx-auto" />
                <h3 className="text-sm font-black text-slate-900">
                  No active materials match these filters
                </h3>
                <p className="text-xs text-slate-500">
                  Try clearing filters or choosing another subcategory under {selectedMain.name}.
                </p>
                <div className="flex flex-wrap items-center justify-center gap-2 pt-1">
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={handleResetFilters}
                    leftIcon={<RotateCcw className="w-3.5 h-3.5" />}
                  >
                    Reset Filters
                  </Button>
                  <Button
                    size="sm"
                    onClick={() => navigate(`/order-materials/${selectedMain.slug}`)}
                  >
                    Browse {selectedMain.name}
                  </Button>
                </div>
              </div>
            ) : (
              <>
                <div className="grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-4 gap-3 sm:gap-4">
                  {products.map((product) => (
                    <div key={product.id} onClickCapture={() => trackRecentlyViewedProduct(product)}>
                      <ProductCard product={product} />
                    </div>
                  ))}
                </div>
                {renderPagination()}
              </>
            )}
          </div>
        </div>
      )}

      {/* Mobile / Tablet Filter Drawer */}
      {isChildProductsView && selectedMain && selectedChild && isMobileFilterOpen && (
        <div className="fixed inset-0 z-50 lg:hidden flex">
          <div
            className="fixed inset-0 bg-slate-900/50"
            onClick={() => setIsMobileFilterOpen(false)}
          />
          <div className="relative ml-auto w-full max-w-sm bg-white h-full overflow-y-auto p-4 space-y-4 shadow-2xl">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100">
              <span className="font-black text-sm text-slate-900">Filter Materials</span>
              <button
                type="button"
                onClick={() => setIsMobileFilterOpen(false)}
                className="p-1.5 rounded-lg hover:bg-slate-100 text-slate-500"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <HierarchicalCategoryFilter
              mainCategory={selectedMain}
              selectedChildSlugs={parsedUrl.childSlugs}
              onChangeSelectedChildren={(nextChildren) => {
                if (nextChildren.length === 1 && nextChildren[0] !== selectedChild.slug) {
                  setIsMobileFilterOpen(false);
                  navigate(`/order-materials/${selectedMain.slug}/${nextChildren[0]}`);
                  return;
                }
                const targetSlugs =
                  nextChildren.length > 0 ? nextChildren : [selectedChild.slug];
                commitUrlState(
                  { ...parsedUrl.activeFilters, childCategories: targetSlugs },
                  { childSlugs: targetSlugs, page: 1 }
                );
              }}
            />
            <CategoryFilterSidebar
              availableFilters={sidebarFilters}
              activeFilters={parsedUrl.activeFilters}
              onChangeFilters={(updated) => commitUrlState(updated, { page: 1 })}
              onResetFilters={handleResetFilters}
              totalResultsCount={meta.total}
              isMobileModal
            />
            <div className="pt-2">
              <Button className="w-full" onClick={() => setIsMobileFilterOpen(false)}>
                View {meta.total} Results
              </Button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
