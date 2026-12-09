import React, { useState, useEffect, useMemo, useRef } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import {
  Package,
  Plus,
  Search,
  Edit2,
  Trash2,
  Layers,
  Eye,
  Sliders,
  Sparkles,
  RefreshCw,
  X,
  Image as ImageIcon,
  ChevronRight,
  ChevronLeft,
  ChevronDown,
  CheckCircle2,
  Upload,
} from 'lucide-react';
import { useVendorProductStore } from '../../store/useVendorProductStore';
import {
  PageHeader,
  Card,
  CardContent,
  Button,
  Badge,
  Modal,
  ConfirmDialog,
  EmptyState,
  TablePagination,
} from '../../components/common';
import {
  VendorProduct,
  AttributeSelectorType,
  CategoryFieldSchema,
  ProductImageItem,
  ProductFaq,
  ProductReturnExchangePolicy,
} from '@buildora/types';
import {
  MIN_PRODUCT_IMAGES,
  MAX_PRODUCT_IMAGES,
  MAX_PRODUCT_DESCRIPTION_CHARS,
  validateAndEnforceReturnPolicy,
  validateRewardPointsPerUnit,
  stripHtmlToText,
} from '@buildora/validation';
import {
  ACTIVE_MASTER_CATEGORIES as MASTER_CATEGORIES,
  MAIN_CATEGORIES_SEED,
  CHILD_CATEGORIES_SEED,
  PRODUCT_TYPES_SEED,
  CATEGORY_FIELD_SCHEMAS_SEED,
  getDefaultFieldSchemasForCategory,
  getAttributeTemplatesForCategory,
  resolveCanonicalCategoryHierarchy,
  resolveFullTaxonomy,
  REMOVED_MAIN_CATEGORY_IDS,
  REMOVED_MAIN_CATEGORY_SLUGS,
  REMOVED_CHILD_CATEGORY_IDS,
  REMOVED_CHILD_CATEGORY_SLUGS,
} from '@buildora/constants';
import { hasPackagingMeasureConflict, normalizeProductPackaging } from '@buildora/utils';
import { vendorApi } from '../../services/vendorApi';
import { ProductImagesSection } from '../../components/products/ProductImagesSection';
import { ProductRichContentSection } from '../../components/products/ProductRichContentSection';
import { ProductReturnPolicySection } from '../../components/products/ProductReturnPolicySection';

const SearchableMultiSelectInput: React.FC<{
  label: string;
  options: string[];
  value: string[];
  allowCustom?: boolean;
  onChange: (next: string[]) => void;
}> = ({ label, options, value, allowCustom = true, onChange }) => {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');
  const containerRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const handleOutsideClick = (event: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(event.target as Node)) {
        setOpen(false);
      }
    };
    const handleEscape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleOutsideClick);
    document.addEventListener('keydown', handleEscape);
    return () => {
      document.removeEventListener('mousedown', handleOutsideClick);
      document.removeEventListener('keydown', handleEscape);
    };
  }, [open]);

  const normalizedSelected = useMemo(
    () => (Array.isArray(value) ? value.map((v) => String(v).trim()).filter(Boolean) : []),
    [value]
  );

  const mergedOptions = useMemo(() => {
    const map = new Map<string, string>();
    for (const opt of [...options, ...normalizedSelected]) {
      const cleaned = String(opt || '').trim();
      if (cleaned && !map.has(cleaned.toLowerCase())) {
        map.set(cleaned.toLowerCase(), cleaned);
      }
    }
    return Array.from(map.values());
  }, [options, normalizedSelected]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return mergedOptions;
    return mergedOptions.filter((opt) => opt.toLowerCase().includes(q));
  }, [mergedOptions, query]);

  const trimmedQuery = query.trim();
  const canAddCustom =
    allowCustom &&
    trimmedQuery.length > 0 &&
    !mergedOptions.some((o) => o.toLowerCase() === trimmedQuery.toLowerCase());

  const toggleVal = (opt: string) => {
    const exists = normalizedSelected.some((v) => v.toLowerCase() === opt.toLowerCase());
    if (exists) {
      onChange(normalizedSelected.filter((v) => v.toLowerCase() !== opt.toLowerCase()));
    } else {
      onChange([...normalizedSelected, opt]);
    }
  };

  return (
    <div ref={containerRef} className="relative">
      <button
        type="button"
        onClick={() => setOpen((prev) => !prev)}
        className="w-full min-h-[40px] px-3 py-1.5 bg-white border border-[#E7E5E4] rounded-lg flex items-center justify-between gap-2 text-left text-xs hover:border-[#943D24]/60 cursor-pointer"
      >
        <div className="flex flex-wrap gap-1.5 min-w-0">
          {normalizedSelected.length === 0 ? (
            <span className="text-[#78716C]">Select {label}...</span>
          ) : (
            normalizedSelected.map((item) => (
              <span
                key={item}
                className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-[#FBF3F0] border border-[#943D24]/30 text-[#943D24] font-semibold"
              >
                <span>{item}</span>
                <span
                  role="button"
                  tabIndex={0}
                  onClick={(e) => {
                    e.stopPropagation();
                    onChange(normalizedSelected.filter((v) => v !== item));
                  }}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.stopPropagation();
                      onChange(normalizedSelected.filter((v) => v !== item));
                    }
                  }}
                  className="hover:text-red-700 font-bold"
                >
                  ×
                </span>
              </span>
            ))
          )}
        </div>
        <ChevronDown className={`w-4 h-4 text-[#78716C] shrink-0 transition-transform ${open ? 'rotate-180' : ''}`} />
      </button>

      {open && (
        <div className="mt-1.5 p-2.5 bg-white rounded-xl border border-[#E7E5E4] shadow-lg space-y-2 z-20">
          <div className="relative">
            <Search className="w-3.5 h-3.5 text-[#78716C] absolute left-2.5 top-2" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={`Search or type ${label}...`}
              className="w-full pl-8 pr-2.5 py-1.5 text-xs bg-[#F8F7F5] border border-[#E7E5E4] rounded-lg focus:outline-none focus:border-[#943D24]"
            />
          </div>
          <div className="max-h-44 overflow-y-auto space-y-1">
            {filtered.map((opt) => {
              const checked = normalizedSelected.some((v) => v.toLowerCase() === opt.toLowerCase());
              return (
                <label
                  key={opt}
                  className={`flex items-center gap-2 px-2 py-1.5 rounded-lg text-xs cursor-pointer ${
                    checked ? 'bg-[#FBF3F0] text-[#943D24] font-semibold' : 'hover:bg-[#F8F7F5] text-[#292524]'
                  }`}
                >
                  <input
                    type="checkbox"
                    checked={checked}
                    onChange={() => toggleVal(opt)}
                    className="w-3.5 h-3.5 rounded text-[#943D24]"
                  />
                  <span>{opt}</span>
                </label>
              );
            })}
            {filtered.length === 0 && !canAddCustom && (
              <p className="text-[11px] text-[#78716C] px-2 py-2 text-center">No matching options</p>
            )}
          </div>
          {canAddCustom && (
            <button
              type="button"
              onClick={() => {
                onChange([...normalizedSelected, trimmedQuery]);
                setQuery('');
              }}
              className="w-full flex items-center justify-center gap-1 px-2.5 py-1.5 rounded-lg bg-[#943D24] text-white text-xs font-semibold hover:bg-[#7A301B] cursor-pointer"
            >
              <Plus className="w-3.5 h-3.5" /> Add "{trimmedQuery}"
            </button>
          )}
        </div>
      )}
    </div>
  );
};
import { toast } from '../../store/useToastStore';

interface FormAttribute {
  id: string;
  name: string;
  uiType: AttributeSelectorType;
  optionsStr: string;
  required?: boolean;
}

interface FormVariant {
  id: string;
  name: string;
  sku: string;
  attributes: Record<string, string>;
  price: number;
  mrp: number;
  stock: number;
  inStock: boolean;
  isAvailable?: boolean;
  barcode?: string;
  weight?: string;
  dimensions?: string;
  image?: string;
}

const DEFAULT_CATEGORIES = MASTER_CATEGORIES.map((c) => c.name);

export const VendorProductsPage: React.FC = () => {
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const {
    products,
    fetchProducts,
    addProduct,
    updateProduct,
    deleteProduct,
    isLoading,
  } = useVendorProductStore();

  const [search, setSearch] = useState(searchParams.get('search') || searchParams.get('brand') || '');
  const [selectedCategory, setSelectedCategory] = useState('ALL');
  const [selectedStatus, setSelectedStatus] = useState(searchParams.get('status') || 'ALL');
  const [page, setPage] = useState(1);
  const pageSize = 10;

  // Modal & Delete confirmation
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [editingProduct, setEditingProduct] = useState<VendorProduct | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<VendorProduct | null>(null);
  const [isSaving, setIsSaving] = useState(false);
  const [submissionIdempotencyKey, setSubmissionIdempotencyKey] = useState('');

  // Form states
  const [wizardStep, setWizardStep] = useState<1 | 2 | 3 | 4 | 5>(1);
  const [hasLoadedTaxonomy, setHasLoadedTaxonomy] = useState(false);
  const [taxonomyState, setTaxonomyState] = useState<{
    mainCategories: any[];
    childCategories: any[];
    productTypes: any[];
    newLaunchCollections: any[];
    desktopNavigation?: any[];
    fieldSchemas: CategoryFieldSchema[];
    warehouses: any[];
    brands: any[];
    gstSlabs: number[];
    commissionRate?: number;
  }>({
    mainCategories: MAIN_CATEGORIES_SEED,
    childCategories: CHILD_CATEGORIES_SEED,
    productTypes: PRODUCT_TYPES_SEED,
    newLaunchCollections: [],
    desktopNavigation: [],
    fieldSchemas: CATEGORY_FIELD_SCHEMAS_SEED,
    warehouses: [],
    brands: [],
    gstSlabs: [0, 5, 12, 18, 28],
  });
  const [name, setName] = useState('');
  const [sku, setSku] = useState('');
  const [mainCategoryId, setMainCategoryId] = useState(MAIN_CATEGORIES_SEED[0]?.id || 'mc-1');
  const [childCategoryId, setChildCategoryId] = useState(CHILD_CATEGORIES_SEED[0]?.id || 'cat-1');
  const [productTypeId, setProductTypeId] = useState(PRODUCT_TYPES_SEED[0]?.id || 'sub-1-1');
  const [newLaunchCollectionId, setNewLaunchCollectionId] = useState('');
  const [category, setCategory] = useState('Cement & Concrete');
  const [subCategory, setSubCategory] = useState('OPC 53 Grade Cement');
  const [brand, setBrand] = useState('UltraTech Cement');
  const [unit, setUnit] = useState('50 Kg Bag');
  const [moq, setMoq] = useState('1');
  const [gstRate, setGstRate] = useState('18');
  const [rewardPointsPerUnit, setRewardPointsPerUnit] = useState('0');
  const [mrp, setMrp] = useState('420');
  const [price, setPrice] = useState('380');
  const [stock, setStock] = useState('250');
  const [lowStockThreshold, setLowStockThreshold] = useState('40');
  const [warehouseId, setWarehouseId] = useState('');
  const [showAddWarehouse, setShowAddWarehouse] = useState(false);
  const [newWarehouseName, setNewWarehouseName] = useState('');
  const [newWarehouseAddress, setNewWarehouseAddress] = useState('');
  const [newWarehouseCity, setNewWarehouseCity] = useState('Bengaluru');
  const [newWarehouseDistrict, setNewWarehouseDistrict] = useState('Bengaluru Urban');
  const [newWarehouseState, setNewWarehouseState] = useState('Karnataka');
  const [newWarehousePincode, setNewWarehousePincode] = useState('');
  const [savingWarehouse, setSavingWarehouse] = useState(false);
  const [deliveryModes, setDeliveryModes] = useState<string[]>(['ASAP_60', 'STANDARD']);
  const [enableBulkPricing, setEnableBulkPricing] = useState(true);
  const [bulkTier10Discount, setBulkTier10Discount] = useState('5');
  const [bulkTier50Discount, setBulkTier50Discount] = useState('8');
  const [productStatus, setProductStatus] = useState<'ACTIVE' | 'DRAFT' | 'OUT_OF_STOCK'>('ACTIVE');
  const [inStock, setInStock] = useState(true);
  const [imageItems, setImageItems] = useState<ProductImageItem[]>([]);
  const [primaryImageId, setPrimaryImageId] = useState('');
  const [shortDescription, setShortDescription] = useState('');
  const [highlights, setHighlights] = useState<string[]>([]);
  const [description, setDescription] = useState('');
  const [descriptionHtml, setDescriptionHtml] = useState('');
  const [faqs, setFaqs] = useState<ProductFaq[]>([]);
  const [returnExchangePolicy, setReturnExchangePolicy] = useState<ProductReturnExchangePolicy>({
    policyType: 'RETURN_AND_EXCHANGE',
    returnWindowDays: 7,
    exchangeWindowDays: 7,
    returnEligibilityConditions: '',
    exchangeEligibilityConditions: '',
    acceptedReasons: [],
    productConditionRequirements: '',
    packagingRequirements: '',
    additionalInstructions: '',
  });
  const [productType, setProductType] = useState('');
  const [size, setSize] = useState('');
  const [isNewLaunch, setIsNewLaunch] = useState(false);
  const [categoryAttributes, setCategoryAttributes] = useState<Record<string, any>>({});
  const [fetchedFieldsByCatKey, setFetchedFieldsByCatKey] = useState<Record<string, CategoryFieldSchema[]>>({});
  const [taxonomyRevision, setTaxonomyRevision] = useState(0);
  const [configSyncNotice, setConfigSyncNotice] = useState<string | null>(null);
  const [extraSpecRows, setExtraSpecRows] = useState<Array<{ key: string; value: string }>>([]);
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({});
  const [formError, setFormError] = useState<string | null>(null);

  // Variants
  const [hasVariants, setHasVariants] = useState(false);
  const [formAttributes, setFormAttributes] = useState<FormAttribute[]>([
    { id: 'attr-1', name: 'Size', uiType: 'cards', optionsStr: 'M6, M8' },
  ]);
  const [formVariants, setFormVariants] = useState<FormVariant[]>([]);

  const refreshVendorTaxonomy = () => {
    setFetchedFieldsByCatKey({});
    setTaxonomyRevision((r) => r + 1);
    vendorApi.getTaxonomy().then((res) => {
      if (
        res &&
        Array.isArray(res.mainCategories) &&
        Array.isArray(res.childCategories)
      ) {
        setHasLoadedTaxonomy(true);
        setTaxonomyState((prev) => ({
          ...prev,
          mainCategories: res.mainCategories.filter((m: any) => m.isActive !== false),
          childCategories: res.childCategories.filter((c: any) => c.isActive !== false),
          productTypes: (res.productTypes || []).filter((pt: any) => pt.isActive !== false),
          newLaunchCollections: (res.newLaunchCollections || []).filter((c: any) => c.isActive !== false),
          desktopNavigation: res.desktopNavigation || [],
          fieldSchemas: Array.isArray(res.fieldSchemas)
            ? res.fieldSchemas.filter((f: any) => f.isActive !== false)
            : [],
          warehouses: res.warehouses || [],
          brands: res.brands || [],
          gstSlabs: res.config?.gstSlabs?.length ? res.config.gstSlabs : [0, 5, 12, 18, 28],
          commissionRate: res.config?.commissionRate,
        }));
        if (Array.isArray(res.warehouses) && res.warehouses.length > 0) {
          setWarehouseId((cur) =>
            res.warehouses.some((w: any) => w.id === cur) ? cur : res.warehouses[0].id
          );
        }
      }
    }).catch(() => {});
  };

  useEffect(() => {
    fetchProducts();
    refreshVendorTaxonomy();

    const onVendorRealtime = (evt: Event) => {
      const detail = (evt as CustomEvent).detail || {};
      if (
        detail.event === 'taxonomy.published' ||
        detail.event === 'settings.updated' ||
        detail.event === 'filters.updated' ||
        detail.event === 'newLaunches.updated' ||
        detail.event === 'product.approved' ||
        detail.event === 'product.rejected' ||
        detail.event === 'product.suspended' ||
        detail.event === 'product.submitted' ||
        detail.event === 'product.updated'
      ) {
        refreshVendorTaxonomy();
        fetchProducts();
      }
    };
    const handleFocusOrVisibility = () => {
      if (document.visibilityState === 'visible') {
        refreshVendorTaxonomy();
        fetchProducts();
      }
    };
    window.addEventListener('buildora:vendor:realtime', onVendorRealtime);
    window.addEventListener('focus', handleFocusOrVisibility);
    document.addEventListener('visibilitychange', handleFocusOrVisibility);
    return () => {
      window.removeEventListener('buildora:vendor:realtime', onVendorRealtime);
      window.removeEventListener('focus', handleFocusOrVisibility);
      document.removeEventListener('visibilitychange', handleFocusOrVisibility);
    };
  }, []);

  useEffect(() => {
    const qSearch = searchParams.get('search');
    const qStatus = searchParams.get('status');
    if (qSearch !== null) setSearch(qSearch);
    if (qStatus !== null) setSelectedStatus(qStatus);
  }, [searchParams]);

  const categoryOptions = useMemo(() => {
    const set = new Set(DEFAULT_CATEGORIES);
    products.forEach((p) => {
      if (p.category) set.add(p.category);
    });
    return Array.from(set);
  }, [products]);

  const availableMainCategories = useMemo(
    () =>
      [...(hasLoadedTaxonomy ? taxonomyState.mainCategories : MAIN_CATEGORIES_SEED)]
        .filter(
          (m) =>
            m.isActive !== false &&
            !REMOVED_MAIN_CATEGORY_IDS.has(String(m.id || '')) &&
            !REMOVED_MAIN_CATEGORY_SLUGS.has(String(m.slug || '').toLowerCase())
        )
        .sort((a, b) => (a.sortOrder || 0) - (b.sortOrder || 0)),
    [hasLoadedTaxonomy, taxonomyState.mainCategories]
  );

  const selectedMainCatNode = useMemo(
    () =>
      availableMainCategories.find((m) => m.id === mainCategoryId) ||
      (!editingProduct && !mainCategoryId ? availableMainCategories[0] : undefined),
    [availableMainCategories, mainCategoryId, editingProduct]
  );

  const availableChildCategories = useMemo(() => {
    const source = hasLoadedTaxonomy ? taxonomyState.childCategories : CHILD_CATEGORIES_SEED;
    return source
      .filter(
        (c) =>
          c.mainCategoryId === selectedMainCatNode?.id &&
          c.isActive !== false &&
          !REMOVED_CHILD_CATEGORY_IDS.has(String(c.id || '')) &&
          !REMOVED_CHILD_CATEGORY_SLUGS.has(String(c.slug || '').toLowerCase())
      )
      .sort((a, b) => (a.sortOrder || 0) - (b.sortOrder || 0));
  }, [hasLoadedTaxonomy, taxonomyState.childCategories, selectedMainCatNode]);

  const selectedChildCatNode = useMemo(
    () =>
      availableChildCategories.find((c) => c.id === childCategoryId) ||
      (!editingProduct && !childCategoryId ? availableChildCategories[0] : undefined),
    [availableChildCategories, childCategoryId, editingProduct]
  );

  const availableProductTypes = useMemo(() => {
    const source = hasLoadedTaxonomy ? taxonomyState.productTypes : PRODUCT_TYPES_SEED;
    return source
      .filter((pt) => pt.childCategoryId === selectedChildCatNode?.id && pt.isActive !== false)
      .sort((a, b) => (a.sortOrder || 0) - (b.sortOrder || 0));
  }, [hasLoadedTaxonomy, taxonomyState.productTypes, selectedChildCatNode]);

  const selectedProductTypeNode = useMemo(
    () =>
      availableProductTypes.find((pt) => pt.id === productTypeId) ||
      availableProductTypes[0],
    [availableProductTypes, productTypeId]
  );

  const isAssignedCategoryInactive = useMemo(() => {
    if (!hasLoadedTaxonomy) return false;
    if (mainCategoryId && !availableMainCategories.some((m) => m.id === mainCategoryId)) {
      return true;
    }
    if (
      childCategoryId &&
      !taxonomyState.childCategories.some((c) => c.id === childCategoryId && c.isActive !== false)
    ) {
      return true;
    }
    if (
      productTypeId &&
      !taxonomyState.productTypes.some((pt) => pt.id === productTypeId && pt.isActive !== false)
    ) {
      return true;
    }
    return false;
  }, [hasLoadedTaxonomy, availableMainCategories, taxonomyState.childCategories, taxonomyState.productTypes, mainCategoryId, childCategoryId, productTypeId]);

  const selectedMainCategoryObj = useMemo(() => {
    const found = MASTER_CATEGORIES.find(
      (c) =>
        c.id === selectedChildCatNode?.id ||
        c.slug === selectedChildCatNode?.slug ||
        c.name.toLowerCase() === category.toLowerCase()
    );
    return found || MASTER_CATEGORIES[0];
  }, [selectedChildCatNode, category]);

  const selectedNewLaunchCollection = useMemo(
    () =>
      newLaunchCollectionId
        ? taxonomyState.newLaunchCollections.find((c) => c.id === newLaunchCollectionId)
        : undefined,
    [taxonomyState.newLaunchCollections, newLaunchCollectionId]
  );

  const activeCategoryFields = useMemo(() => {
    const cid = selectedChildCatNode?.id || childCategoryId;
    const cslug = selectedChildCatNode?.slug || '';
    const ptId = selectedProductTypeNode?.id || productTypeId || '';
    const colId = newLaunchCollectionId || '';
    const cacheKey = `${cid}::${ptId}::${colId}`;
    if (fetchedFieldsByCatKey[cacheKey] !== undefined) {
      return [...fetchedFieldsByCatKey[cacheKey]]
        .filter((f) => f.isActive !== false)
        .sort((a, b) => (a.displayOrder || 0) - (b.displayOrder || 0));
    }
    if (colId) {
      return [];
    }
    const liveMatches = taxonomyState.fieldSchemas
      .filter(
        (f) =>
          f.isActive !== false &&
          (f.childCategoryId === cid || (cslug && f.childCategorySlug === cslug))
      )
      .sort((a, b) => (a.displayOrder || 0) - (b.displayOrder || 0));
    if (hasLoadedTaxonomy) return liveMatches;
    return getDefaultFieldSchemasForCategory(cid || cslug);
  }, [
    fetchedFieldsByCatKey,
    taxonomyState.fieldSchemas,
    hasLoadedTaxonomy,
    selectedChildCatNode,
    selectedProductTypeNode,
    childCategoryId,
    productTypeId,
    newLaunchCollectionId,
  ]);

  const groupedCategoryFields = useMemo(() => {
    const groups: Record<string, CategoryFieldSchema[]> = {};
    for (const f of activeCategoryFields) {
      const grp = f.group || 'Core Product Attributes';
      groups[grp] = groups[grp] || [];
      groups[grp].push(f);
    }
    return Object.entries(groups);
  }, [activeCategoryFields]);

  // Refresh dynamic field schema when vendor switches category/collection OR Admin updates filter config while modal is open
  useEffect(() => {
    if (!isModalOpen || !childCategoryId) return;
    let active = true;
    const ptId = selectedProductTypeNode?.id || productTypeId || '';
    const colId = newLaunchCollectionId || '';
    const cacheKey = `${childCategoryId}::${ptId}::${colId}`;
    vendorApi.getCategoryFields(childCategoryId, ptId || undefined, colId || undefined).then((fields) => {
      if (!active) return;
      const cleanFields = Array.isArray(fields) ? fields.filter((f) => f.isActive !== false) : [];
      setFetchedFieldsByCatKey((prev) => ({ ...prev, [cacheKey]: cleanFields }));

      // Safely validate already-entered attributes without silently deleting Vendor input
      if (taxonomyRevision > 0) {
        const cleanKeySet = new Set(cleanFields.map((f) => f.fieldKey.toLowerCase()));
        const nextErrs: Record<string, string> = {};
        let hasInvalidExisting = false;

        for (const [k, rawVal] of Object.entries(categoryAttributes)) {
          const isNonEmpty =
            rawVal !== undefined &&
            rawVal !== null &&
            !(typeof rawVal === 'string' && rawVal.trim() === '') &&
            !(Array.isArray(rawVal) && rawVal.length === 0);
          if (isNonEmpty && !cleanKeySet.has(k.toLowerCase())) {
            hasInvalidExisting = true;
          }
        }
        for (const schema of cleanFields) {
          const rawVal = categoryAttributes[schema.fieldKey];
          const missing =
            rawVal === undefined ||
            rawVal === null ||
            (typeof rawVal === 'string' && rawVal.trim() === '') ||
            (Array.isArray(rawVal) && rawVal.length === 0);
          if (missing && schema.required) {
            nextErrs[schema.fieldKey] = `${schema.label} is now required by Company Admin.`;
          } else if (
            !missing &&
            schema.allowCustomOption === false &&
            Array.isArray(schema.options) &&
            schema.options.length > 0
          ) {
            const allowedLower = new Set(schema.options.map((o) => o.toLowerCase()));
            const vals = Array.isArray(rawVal) ? rawVal : [String(rawVal)];
            const invalidOpt = vals.find((v) => !allowedLower.has(String(v).toLowerCase()));
            if (invalidOpt) {
              nextErrs[schema.fieldKey] = `Option "${invalidOpt}" is no longer permitted for ${schema.label}.`;
            }
          }
        }
        if (hasInvalidExisting || Object.keys(nextErrs).length > 0) {
          setFieldErrors((prev) => ({ ...prev, ...nextErrs }));
          setConfigSyncNotice(
            'Filter configuration was updated by Company Admin. Your entered values were preserved — please review highlighted or removed fields before submitting.'
          );
        } else {
          setConfigSyncNotice(null);
        }
      }
    }).catch(() => {});
    return () => {
      active = false;
    };
  }, [isModalOpen, childCategoryId, selectedProductTypeNode?.id, productTypeId, newLaunchCollectionId, taxonomyRevision]);

  const validateDynamicFieldsClient = (): Record<string, string> => {
    const errs: Record<string, string> = {};
    for (const schema of activeCategoryFields) {
      const rawVal = categoryAttributes[schema.fieldKey];
      const missing =
        rawVal === undefined ||
        rawVal === null ||
        (typeof rawVal === 'string' && rawVal.trim() === '') ||
        (Array.isArray(rawVal) && rawVal.length === 0);
      if (missing) {
        if (schema.required) errs[schema.fieldKey] = `${schema.label} is required.`;
        continue;
      }
      if (schema.fieldType === 'number') {
        const num = Number(rawVal);
        if (Number.isNaN(num)) errs[schema.fieldKey] = `${schema.label} must be a valid number.`;
        else if (schema.validation?.min !== undefined && num < schema.validation.min) {
          errs[schema.fieldKey] = `${schema.label} must be at least ${schema.validation.min}.`;
        } else if (schema.validation?.max !== undefined && num > schema.validation.max) {
          errs[schema.fieldKey] = `${schema.label} cannot exceed ${schema.validation.max}.`;
        }
      } else if (schema.fieldType === 'text' || schema.fieldType === 'textarea') {
        const s = String(rawVal).trim();
        if (schema.validation?.minLength !== undefined && s.length < schema.validation.minLength) {
          errs[schema.fieldKey] = `${schema.label} requires at least ${schema.validation.minLength} characters.`;
        } else if (schema.validation?.pattern) {
          try {
            if (!new RegExp(schema.validation.pattern).test(s)) {
              errs[schema.fieldKey] = schema.validation.patternMessage || `${schema.label} format is invalid.`;
            }
          } catch {}
        }
      }
    }
    return errs;
  };

  const openAddModal = () => {
    setEditingProduct(null);
    setWizardStep(1);
    setFormError(null);
    setFieldErrors({});
    setSubmissionIdempotencyKey(`vp-idem-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`);
    setName('');
    setSku(`SKU-BLR-${Math.floor(1000 + Math.random() * 9000)}`);
    const defaultMain = availableMainCategories[0];
    const defaultChild = defaultMain
      ? (hasLoadedTaxonomy ? taxonomyState.childCategories : CHILD_CATEGORIES_SEED).find(
          (c) => c.mainCategoryId === defaultMain.id && c.isActive !== false
        )
      : undefined;
    const defaultType = defaultChild
      ? (hasLoadedTaxonomy ? taxonomyState.productTypes : PRODUCT_TYPES_SEED).find(
          (pt) => pt.childCategoryId === defaultChild.id && pt.isActive !== false
        )
      : undefined;
    setMainCategoryId(defaultMain?.id || '');
    setChildCategoryId(defaultChild?.id || '');
    setProductTypeId(defaultType?.id || '');
    setCategory(defaultChild?.name || '');
    setSubCategory(defaultType?.name || '');
    setBrand('');
    setUnit('50 Kg Bag');
    setMoq('1');
    setGstRate('18');
    setRewardPointsPerUnit('0');
    setMrp('');
    setPrice('');
    setStock('100');
    setLowStockThreshold('30');
    setWarehouseId(taxonomyState.warehouses[0]?.id || 'WH-BLR-04');
    setDeliveryModes(['ASAP_60', 'STANDARD']);
    setEnableBulkPricing(true);
    setBulkTier10Discount('5');
    setBulkTier50Discount('8');
    setProductStatus('ACTIVE');
    setInStock(true);
    setImageItems([]);
    setPrimaryImageId('');
    setShortDescription('');
    setHighlights([]);
    setDescription('');
    setDescriptionHtml('');
    setFaqs([]);
    setReturnExchangePolicy({
      policyType: 'RETURN_AND_EXCHANGE',
      returnWindowDays: 7,
      exchangeWindowDays: 7,
      returnEligibilityConditions: '',
      exchangeEligibilityConditions: '',
      acceptedReasons: [],
      productConditionRequirements: '',
      packagingRequirements: '',
      additionalInstructions: '',
    });
    setProductType('');
    setSize('');
    setNewLaunchCollectionId('');
    setIsNewLaunch(false);
    setCategoryAttributes({});
    setConfigSyncNotice(null);
    setExtraSpecRows([]);
    setHasVariants(false);
    setFormAttributes([
      { id: 'attr-1', name: 'Size', uiType: 'cards', optionsStr: 'Standard', required: true },
    ]);
    setFormVariants([]);
    setIsModalOpen(true);
  };

  const openEditModal = (p: VendorProduct) => {
    setEditingProduct(p);
    setWizardStep(1);
    setFormError(null);
    setFieldErrors({});
    const resolvedStock = p.stockCount ?? p.stock ?? 0;
    const resolvedTax = resolveFullTaxonomy(p as any, {
      mainCategories: availableMainCategories,
      childCategories: taxonomyState.childCategories,
      productTypes: taxonomyState.productTypes,
    });
    const mId = (p as any).mainCategoryId || resolvedTax.mainCategory?.id || 'mc-1';
    const cId = (p as any).childCategoryId || resolvedTax.childCategory?.id || 'cat-1';
    const ptId =
      (p as any).productTypeId ||
      resolvedTax.productType?.id ||
      taxonomyState.productTypes.find((pt) => pt.childCategoryId === cId)?.id ||
      '';

    setName(p.name);
    setSku(p.sku);
    setMainCategoryId(mId);
    setChildCategoryId(cId);
    setProductTypeId(ptId);
    setCategory(resolvedTax.childCategory?.name || p.category);
    setSubCategory(resolvedTax.productType?.name || p.subCategory || p.subcategory || '');
    const normalizedEditPkg = normalizeProductPackaging(p as any);
    setBrand(p.brand);
    setUnit(normalizedEditPkg.unit || p.unit);
    setMoq(String((p as any).moq ?? 1));
    setGstRate(String(p.gstRate ?? 18));
    setRewardPointsPerUnit(String((p as any).rewardPointsPerUnit ?? (p as any).rewardPoints ?? 0));
    setMrp(String(p.mrp ?? 0));
    setPrice(String(p.price ?? 0));
    setStock(String(resolvedStock));
    setLowStockThreshold(String(p.lowStockThreshold ?? 30));
    setWarehouseId((p as any).warehouseId || taxonomyState.warehouses[0]?.id || 'WH-BLR-04');
    setDeliveryModes(
      Array.isArray(p.deliverySpeedAvailable) && p.deliverySpeedAvailable.length > 0
        ? p.deliverySpeedAvailable
        : ['ASAP_60', 'STANDARD']
    );
    setEnableBulkPricing(Boolean(p.bulkPricing && p.bulkPricing.length > 0));
    setBulkTier10Discount(String(p.bulkPricing?.[0]?.discountPercentage ?? 5));
    setBulkTier50Discount(String(p.bulkPricing?.[1]?.discountPercentage ?? 8));
    setProductStatus(p.status || (resolvedStock > 0 ? 'ACTIVE' : 'OUT_OF_STOCK'));
    setInStock(p.inStock !== false && resolvedStock > 0);
    const pending = (p as any).pendingRevision || {};
    const effectiveImages = Array.isArray(pending.images) ? pending.images : (p.images || []);
    const effectiveImageItems: ProductImageItem[] = Array.isArray(pending.imageItems)
      ? pending.imageItems
      : Array.isArray(p.imageItems) && p.imageItems.length > 0
        ? p.imageItems
        : effectiveImages.map((url: string, idx: number) => ({
            id: `pimg-${idx + 1}`,
            url,
            isPrimary: idx === 0,
            sortOrder: idx,
          }));
    const dedupImageItems: ProductImageItem[] = [];
    const seenUrls = new Set<string>();
    for (const item of effectiveImageItems) {
      if (item?.url && !seenUrls.has(item.url)) {
        seenUrls.add(item.url);
        dedupImageItems.push({ ...item, sortOrder: dedupImageItems.length });
      }
    }
    const resolvedPrimaryId =
      pending.primaryImageId ||
      p.primaryImageId ||
      dedupImageItems.find((i) => i.isPrimary)?.id ||
      dedupImageItems[0]?.id ||
      '';
    setImageItems(dedupImageItems.map((i) => ({ ...i, isPrimary: i.id === resolvedPrimaryId })));
    setPrimaryImageId(resolvedPrimaryId);
    setShortDescription(pending.shortDescription ?? p.shortDescription ?? '');
    setHighlights(
      Array.isArray(pending.highlights)
        ? pending.highlights
        : Array.isArray(p.highlights)
          ? p.highlights
          : []
    );
    const effDescHtml = pending.descriptionHtml ?? p.descriptionHtml ?? '';
    const effDescText = pending.description ?? p.description ?? '';
    setDescriptionHtml(effDescHtml || (effDescText ? `<p>${effDescText}</p>` : ''));
    setDescription(effDescText || stripHtmlToText(effDescHtml));
    const rawFaqs = Array.isArray(pending.faqs) ? pending.faqs : (Array.isArray(p.faqs) ? p.faqs : []);
    const seenFaqQ = new Set<string>();
    const dedupFaqs: ProductFaq[] = [];
    for (const f of rawFaqs) {
      const q = String(f?.question || '').trim();
      const qk = q.toLowerCase();
      if (q && !seenFaqQ.has(qk)) {
        seenFaqQ.add(qk);
        dedupFaqs.push({ id: f.id || `faq-${dedupFaqs.length + 1}`, question: q, answer: String(f.answer || ''), sortOrder: dedupFaqs.length });
      }
    }
    setFaqs(dedupFaqs);
    const effPolicy = pending.returnExchangePolicy || p.returnExchangePolicy;
    setReturnExchangePolicy(
      effPolicy
        ? { ...effPolicy }
        : {
            policyType: 'RETURN_AND_EXCHANGE',
            returnWindowDays: 7,
            exchangeWindowDays: 7,
            returnEligibilityConditions: '',
            exchangeEligibilityConditions: '',
            acceptedReasons: [],
            productConditionRequirements: '',
            packagingRequirements: '',
            additionalInstructions: '',
          }
    );
    setProductType(
      (p as any).productType || p.specifications?.['Product Type'] || p.specifications?.['Type'] || ''
    );
    const rawEditSize = String((p as any).categoryAttributes?.size || (p as any).size || '').trim();
    const cleanEditSize =
      rawEditSize && !hasPackagingMeasureConflict(normalizedEditPkg.packSize, rawEditSize)
        ? rawEditSize
        : '';
    setSize(cleanEditSize);
    setNewLaunchCollectionId((p as any).newLaunchCollectionId || '');
    setIsNewLaunch(Boolean(p.isNewLaunch));
    setCategoryAttributes((p as any).categoryAttributes || {});
    setConfigSyncNotice(null);
    const hasPackAttr = Boolean(
      (p as any).categoryAttributes?.packSize || (p as any).categoryAttributes?.packVolume
    );
    const specEntries = Object.entries(p.specifications || {}).filter(
      ([k]) =>
        !['Product Type', 'Size', 'Packaging'].includes(k) &&
        !(hasPackAttr && k.toLowerCase() === 'pack size')
    );
    setExtraSpecRows(specEntries.map(([key, value]) => ({ key, value: String(value || '') })));

    const hasV = Boolean(
      (p.variants && p.variants.length > 1) || (p.attributes && p.attributes.length > 0)
    );
    setHasVariants(hasV);

    if (p.attributes && p.attributes.length > 0) {
      setFormAttributes(
        p.attributes.map((a, i) => ({
          id: a.id || `attr-${i}`,
          name: a.name,
          uiType: a.uiType || 'cards',
          optionsStr: a.options
            .map((o: any) => (typeof o === 'string' ? o : o.value || ''))
            .join(', '),
          required: a.required ?? true,
        }))
      );
    } else {
      setFormAttributes([
        { id: 'attr-1', name: 'Size', uiType: 'cards', optionsStr: 'Standard', required: true },
      ]);
    }

    if (p.variants && p.variants.length > 0) {
      setFormVariants(
        p.variants.map((v) => ({
          id: v.id,
          name: v.name,
          sku: v.sku,
          attributes: v.attributes || { [p.attributes?.[0]?.name || 'Option']: v.name },
          price: v.price,
          mrp: v.mrp,
          stock: v.stock || 50,
          inStock: v.inStock !== false,
          isAvailable: v.isAvailable !== false,
          barcode: v.barcode,
          weight: v.weight,
          dimensions: v.dimensions,
          image: v.image,
        }))
      );
    } else {
      setFormVariants([]);
    }

    setIsModalOpen(true);
  };

  const handleAddOptionGroup = () => {
    setFormAttributes([
      ...formAttributes,
      {
        id: `attr-${Date.now()}`,
        name: `Option ${formAttributes.length + 1}`,
        uiType: 'cards',
        optionsStr: 'Option A, Option B',
        required: true,
      },
    ]);
  };

  const handleRemoveOptionGroup = (id: string) => {
    setFormAttributes(formAttributes.filter((a) => a.id !== id));
  };

  const handleOptionGroupChange = (idx: number, field: keyof FormAttribute, val: any) => {
    const updated = [...formAttributes];
    updated[idx] = { ...updated[idx], [field]: val };
    setFormAttributes(updated);
  };

  const handleAddTemplateOption = (tpl: any) => {
    setFormAttributes([
      ...formAttributes,
      {
        id: `attr-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        name: tpl.name,
        uiType: tpl.suggestedUiType || 'cards',
        optionsStr: (tpl.suggestedOptions || []).join(', '),
        required: true,
      },
    ]);
  };

  const handleGenerateVariantMatrix = () => {
    const activeAttrs = formAttributes
      .map((a) => ({
        name: a.name.trim(),
        options: a.optionsStr
          .split(',')
          .map((s) => s.trim())
          .filter(Boolean),
      }))
      .filter((a) => a.name && a.options.length > 0);

    if (activeAttrs.length === 0) return;

    let combos: Array<Record<string, string>> = [{}];
    for (const attr of activeAttrs) {
      const nextCombos: Array<Record<string, string>> = [];
      for (const combo of combos) {
        for (const opt of attr.options) {
          nextCombos.push({ ...combo, [attr.name]: opt });
        }
      }
      combos = nextCombos;
    }

    const generated: FormVariant[] = combos.map((c, idx) => {
      const comboName = Object.values(c).join(' / ');
      const existing = formVariants.find((v) => {
        if (!v.attributes) return v.name === comboName;
        return Object.entries(c).every(([k, val]) => v.attributes[k] === val);
      });
      if (existing) {
        return { ...existing, name: comboName, attributes: c };
      }
      const cleanSkuPart = Object.values(c)
        .join('-')
        .replace(/[^a-zA-Z0-9]/g, '')
        .toUpperCase();
      return {
        id: `v-matrix-${Date.now()}-${idx + 1}`,
        name: comboName,
        sku: `${sku || 'SKU'}-${cleanSkuPart || idx + 1}`,
        attributes: c,
        price: Number(price) || 100,
        mrp: Number(mrp) || 150,
        stock: Number(stock) || 50,
        inStock: true,
        isAvailable: true,
      };
    });
    setFormVariants(generated);
  };

  const handleAddVariantRow = () => {
    const newIdx = formVariants.length + 1;
    setFormVariants([
      ...formVariants,
      {
        id: `v-custom-${Date.now()}-${newIdx}`,
        name: `Option ${newIdx}`,
        sku: `${sku}-V${newIdx}`,
        attributes: { [formAttributes[0]?.name || 'Option']: `Option ${newIdx}` },
        price: Number(price) || 100,
        mrp: Number(mrp) || 150,
        stock: 50,
        inStock: true,
        isAvailable: true,
      },
    ]);
  };

  const handleRemoveVariantRow = (idx: number) => {
    setFormVariants(formVariants.filter((_, i) => i !== idx));
  };

  const handleVariantChange = (idx: number, field: keyof FormVariant, val: any) => {
    const updated = [...formVariants];
    updated[idx] = { ...updated[idx], [field]: val };
    setFormVariants(updated);
  };

  const submitWizardProduct = async (submitAsDraft = false) => {
    if (isSaving) return;

    const mrpNum = Number(mrp);
    const priceNum = Number(price);
    const stockNum = Number(stock);

    const nextFieldErrors: Record<string, string> = submitAsDraft ? {} : validateDynamicFieldsClient();
    if (!editingProduct && (!selectedMainCatNode || !selectedChildCatNode)) {
      setFormError('This category is currently inactive and cannot be selected for new products.');
      setWizardStep(1);
      return;
    }
    if (
      !submitAsDraft &&
      isAssignedCategoryInactive &&
      (!editingProduct || editingProduct.approvalStatus === 'DRAFT' || editingProduct.approvalStatus === 'REJECTED')
    ) {
      setFormError('This category is currently inactive and cannot be selected for new products.');
      setWizardStep(1);
      return;
    }
    if (!name.trim()) nextFieldErrors.name = 'Product Name is required.';
    if (!brand.trim()) nextFieldErrors.brand = 'Brand is required.';
    if (!sku.trim()) nextFieldErrors.sku = 'SKU / Product Code is required.';
    if (priceNum <= 0 || Number.isNaN(priceNum)) nextFieldErrors.price = 'Selling Price must be greater than 0.';
    if (mrpNum <= 0 || Number.isNaN(mrpNum)) nextFieldErrors.mrp = 'MRP must be greater than 0.';
    if (priceNum > mrpNum) nextFieldErrors.price = 'Selling Price cannot exceed MRP.';
    const rewardValidation = validateRewardPointsPerUnit(rewardPointsPerUnit);
    if (!rewardValidation.isValid && rewardValidation.error) {
      nextFieldErrors.rewardPointsPerUnit = rewardValidation.error;
    }

    const cleanedHighlights = highlights.map((h) => h.trim());
    const plainDescText = stripHtmlToText(descriptionHtml || description);
    const trimmedFaqs = faqs.map((f) => ({
      ...f,
      question: f.question.trim(),
      answer: f.answer.trim(),
    }));
    const policyValidation = validateAndEnforceReturnPolicy(returnExchangePolicy, {
      requireComplete: !submitAsDraft,
    });

    if (!submitAsDraft) {
      if (imageItems.length < MIN_PRODUCT_IMAGES || imageItems.length > MAX_PRODUCT_IMAGES) {
        nextFieldErrors.images = `Please upload between ${MIN_PRODUCT_IMAGES} and ${MAX_PRODUCT_IMAGES} product images.`;
      }
      if (cleanedHighlights.length === 0) {
        nextFieldErrors.highlights = 'Add at least 1 Product Highlight.';
      } else if (cleanedHighlights.some((h) => !h)) {
        nextFieldErrors.highlights = 'Highlight entries cannot be empty.';
      }
      if (!plainDescText) {
        nextFieldErrors.description = 'Product Description is required.';
      } else if (plainDescText.length > MAX_PRODUCT_DESCRIPTION_CHARS) {
        nextFieldErrors.description = `Product Description must not exceed ${MAX_PRODUCT_DESCRIPTION_CHARS} characters.`;
      }
      if (trimmedFaqs.some((f) => !f.question || !f.answer)) {
        nextFieldErrors.faqs = 'Both Question and Answer are required for every FAQ entry.';
      }
      if (!policyValidation.isValid) {
        nextFieldErrors.returnPolicy = policyValidation.error || 'Complete Return & Exchange Policy fields.';
      }
    } else {
      if (cleanedHighlights.some((h) => !h)) {
        nextFieldErrors.highlights = 'Remove or fill blank highlight rows before saving.';
      }
      if (trimmedFaqs.some((f) => (f.question && !f.answer) || (!f.question && f.answer))) {
        nextFieldErrors.faqs = 'Complete both Question and Answer for partially filled FAQs.';
      }
    }

    if (Object.keys(nextFieldErrors).length > 0) {
      setFieldErrors(nextFieldErrors);
      const firstMsg = Object.values(nextFieldErrors)[0];
      setFormError(firstMsg);
      if (nextFieldErrors.name || nextFieldErrors.brand || Object.keys(validateDynamicFieldsClient()).some((k) => nextFieldErrors[k])) {
        setWizardStep(2);
      } else if (nextFieldErrors.sku || nextFieldErrors.price || nextFieldErrors.mrp || nextFieldErrors.rewardPointsPerUnit) {
        setWizardStep(3);
      } else if (nextFieldErrors.images || nextFieldErrors.highlights || nextFieldErrors.description || nextFieldErrors.faqs || nextFieldErrors.returnPolicy) {
        setWizardStep(4);
      }
      return;
    }

    setFieldErrors({});
    setFormError(null);
    setIsSaving(true);

    try {
      const effectivePrimaryId =
        primaryImageId && imageItems.some((img) => img.id === primaryImageId)
          ? primaryImageId
          : imageItems[0]?.id || '';
      const primaryItem = imageItems.find((i) => i.id === effectivePrimaryId);
      const orderedImageItems = imageItems.map((img, i) => ({
        ...img,
        isPrimary: img.id === effectivePrimaryId,
        sortOrder: i,
      }));
      const parsedImages = primaryItem
        ? [primaryItem.url, ...orderedImageItems.filter((i) => i.id !== primaryItem.id).map((i) => i.url)]
        : orderedImageItems.map((i) => i.url);

      const finalAttributes = hasVariants
        ? formAttributes
            .map((a) => ({
              id: a.id,
              name: a.name.trim(),
              uiType: a.uiType,
              options: a.optionsStr
                .split(',')
                .map((s) => s.trim())
                .filter(Boolean),
              required: a.required ?? true,
            }))
            .filter((a) => a.name && a.options.length > 0)
        : undefined;

      const finalVariants =
        hasVariants && formVariants.length > 0
          ? formVariants.map((v) => ({
              id: v.id,
              name: v.name,
              sku: v.sku,
              attributes: v.attributes || { [formAttributes[0]?.name || 'Option']: v.name },
              price: Number(v.price),
              mrp: Number(v.mrp),
              stock: Number(v.stock),
              inStock: Boolean(v.inStock && Number(v.stock) > 0),
              isAvailable: v.isAvailable !== false,
              discount: v.mrp > v.price ? Math.round(((v.mrp - v.price) / v.mrp) * 100) : 0,
              barcode: v.barcode,
              weight: v.weight,
              dimensions: v.dimensions,
              image: v.image,
            }))
          : undefined;

      const resolvedStatus = submitAsDraft
        ? 'DRAFT'
        : stockNum === 0
        ? 'OUT_OF_STOCK'
        : productStatus;
      const resolvedMain = selectedMainCatNode;
      const resolvedChild = selectedChildCatNode;
      const resolvedType = selectedProductTypeNode;
      const preservingInactiveOriginal = Boolean(editingProduct && (!resolvedMain || !resolvedChild));
      const canonicalChild = preservingInactiveOriginal
        ? {
            id: (editingProduct as any).childCategoryId || editingProduct!.categoryId || '',
            name: (editingProduct as any).childCategoryName || editingProduct!.category || '',
            slug: (editingProduct as any).childCategorySlug || editingProduct!.categorySlug || '',
            mainCategoryId: (editingProduct as any).mainCategoryId || '',
          }
        : resolvedChild || MASTER_CATEGORIES[0];
      const canonicalType = preservingInactiveOriginal
        ? {
            id: (editingProduct as any).productTypeId || editingProduct!.subcategoryId || '',
            name: (editingProduct as any).productTypeName || editingProduct!.subCategory || editingProduct!.subcategory || '',
            slug: (editingProduct as any).productTypeSlug || editingProduct!.subcategorySlug || '',
          }
        : resolvedType;

      const activeFieldKeySet = new Set(activeCategoryFields.map((f) => f.fieldKey.toLowerCase()));
      const sanitizedCategoryAttributes = editingProduct
        ? categoryAttributes
        : Object.fromEntries(
            Object.entries(categoryAttributes).filter(([k]) => activeFieldKeySet.has(k.toLowerCase()))
          );

      // Build human-readable specifications from dynamic CategoryFieldSchema + manual extra specs
      const dynamicSpecs: Record<string, string> = {};
      for (const f of activeCategoryFields) {
        const val = sanitizedCategoryAttributes[f.fieldKey];
        if (val === undefined || val === null || val === '') continue;
        if (Array.isArray(val)) {
          if (val.length > 0) dynamicSpecs[f.label] = val.join(', ');
        } else if (typeof val === 'boolean') {
          if (val) dynamicSpecs[f.label] = 'Yes';
        } else {
          dynamicSpecs[f.label] = f.unitSuffix ? `${val} ${f.unitSuffix}` : String(val);
        }
      }
      for (const row of extraSpecRows) {
        if (row.key.trim() && row.value.trim()) {
          dynamicSpecs[row.key.trim()] = row.value.trim();
        }
      }

      const selectedWh = taxonomyState.warehouses.find((w) => w.id === warehouseId);
      const t10 = Math.max(1, Number(bulkTier10Discount) || 5);
      const t50 = Math.max(t10, Number(bulkTier50Discount) || 8);

      const selectedPackAttr = String(
        sanitizedCategoryAttributes.packSize || sanitizedCategoryAttributes.packVolume || ''
      ).trim();
      const savePkg = normalizeProductPackaging({
        unit: unit.trim(),
        packSize: selectedPackAttr || editingProduct?.packSize || unit.trim(),
        size: sanitizedCategoryAttributes.size
          ? String(sanitizedCategoryAttributes.size)
          : size || undefined,
        specifications: dynamicSpecs,
        categoryAttributes: sanitizedCategoryAttributes,
      });
      const canonicalSavePack = savePkg.packSize || selectedPackAttr || unit.trim();
      const canonicalSaveUnit = savePkg.unit || unit.trim();

      const productData = {
        name: name.trim(),
        sku: sku.trim(),
        mainCategoryId: resolvedMain?.id || (editingProduct as any)?.mainCategoryId || canonicalChild.mainCategoryId || '',
        mainCategoryName: resolvedMain?.name || (editingProduct as any)?.mainCategoryName || '',
        mainCategorySlug: resolvedMain?.slug || (editingProduct as any)?.mainCategorySlug || '',
        childCategoryId: canonicalChild.id,
        childCategoryName: canonicalChild.name,
        childCategorySlug: canonicalChild.slug,
        productTypeId: canonicalType?.id || '',
        productTypeName: canonicalType?.name || '',
        productTypeSlug: canonicalType?.slug || '',
        categoryId: canonicalChild.id,
        category: canonicalChild.name,
        categorySlug: canonicalChild.slug,
        subcategoryId: canonicalType?.id || '',
        subCategory: canonicalType?.name || '',
        subcategory: canonicalType?.name || '',
        subcategorySlug: canonicalType?.slug || '',
        brand: brand.trim(),
        unit: canonicalSaveUnit,
        packSize: canonicalSavePack,
        moq: Math.max(1, Number(moq) || 1),
        gstRate: Number(gstRate),
        rewardPointsPerUnit: rewardValidation.value,
        rewardPoints: rewardValidation.value,
        mrp: mrpNum,
        price: priceNum,
        discount: mrpNum > priceNum ? Math.round(((mrpNum - priceNum) / mrpNum) * 100) : 0,
        stock: stockNum,
        stockCount: stockNum,
        inStock: inStock && stockNum > 0,
        lowStockThreshold: Number(lowStockThreshold) || 30,
        images: parsedImages,
        imageItems: orderedImageItems,
        primaryImageId: effectivePrimaryId || undefined,
        highlights: cleanedHighlights.filter(Boolean),
        description: plainDescText,
        descriptionHtml: descriptionHtml || undefined,
        shortDescription: shortDescription.trim() || undefined,
        faqs: trimmedFaqs.filter((f) => f.question && f.answer),
        returnExchangePolicy: policyValidation.normalized || returnExchangePolicy,
        status: resolvedStatus,
        isDraft: submitAsDraft,
        submitForApproval: !submitAsDraft,
        enforceCategoryFields: !submitAsDraft,
        isActive: resolvedStatus === 'ACTIVE',
        newLaunchCollectionId: newLaunchCollectionId || '',
        isNewLaunch: Boolean(newLaunchCollectionId) || isNewLaunch,
        productType: productType || canonicalType?.name || '',
        size: savePkg.size || '',
        categoryAttributes: sanitizedCategoryAttributes,
        specifications: {
          ...(savePkg.specifications || dynamicSpecs),
          Packaging: canonicalSavePack,
        },
        isBulkEligible: enableBulkPricing,
        bulkPricing: enableBulkPricing
          ? [
              { minQuantity: 10, discountPercentage: t10, unitPrice: Math.round(priceNum * (1 - t10 / 100)) },
              { minQuantity: 50, discountPercentage: t50, unitPrice: Math.round(priceNum * (1 - t50 / 100)) },
            ]
          : [],
        warehouseId,
        warehouseLocation: selectedWh?.name || editingProduct?.warehouseLocation || 'WH-BLR-04 Peenya Hub',
        deliverySpeedAvailable: deliveryModes.length > 0 ? deliveryModes : ['STANDARD'],
        attributes: finalAttributes,
        variants: finalVariants,
        ...(!editingProduct && submissionIdempotencyKey
          ? { idempotencyKey: submissionIdempotencyKey }
          : {}),
      };

      if (editingProduct) {
        const ok = await updateProduct(editingProduct.id, productData as any);
        if (!ok) {
          const msg = useVendorProductStore.getState().error || 'Failed to update product. Please check your entries.';
          setFormError(msg);
          toast.error(msg);
          return;
        }
        if (finalVariants && finalVariants.length > 0) {
          await vendorApi.updateProductVariants(editingProduct.id, finalVariants, finalAttributes);
        }
        await fetchProducts();
        toast.success(
          editingProduct.approvalStatus === 'REJECTED' && !submitAsDraft
            ? 'Product corrected and resubmitted for Company Admin approval.'
            : 'Product updated and synced for review.'
        );
      } else {
        const ok = await addProduct(productData as any);
        if (!ok) {
          const msg = useVendorProductStore.getState().error || 'Failed to submit product. Please try again.';
          setFormError(msg);
          toast.error(msg);
          return;
        }
        await fetchProducts();
        toast.success(
          submitAsDraft
            ? 'Product saved as Draft.'
            : 'Product submitted for Company Admin approval.'
        );
      }
      setIsModalOpen(false);
    } catch (err: any) {
      const msg = err?.message || 'Unable to save product.';
      setFormError(msg);
      if (err?.errors) setFieldErrors(err.errors);
    } finally {
      setIsSaving(false);
    }
  };

  const handleSaveProduct = async (e: React.FormEvent) => {
    e.preventDefault();
    await submitWizardProduct(productStatus === 'DRAFT');
  };

  const handleConfirmDelete = async () => {
    if (!deleteTarget) return;
    const ok = await deleteProduct(deleteTarget.id);
    if (ok) {
      toast.success(`"${deleteTarget.name}" removed from catalog.`);
    }
    setDeleteTarget(null);
  };

  const resolveVendorProductStatus = (p: VendorProduct & Record<string, any>): string => {
    if (p.isSuspended === true) return 'SUSPENDED';
    if (p.approvalStatus === 'DRAFT') return 'DRAFT';
    if (p.approvalStatus === 'REJECTED') return 'REJECTED';
    if (p.approvalStatus === 'PENDING_APPROVAL') return 'PENDING_APPROVAL';
    if (p.isActive === false) return 'INACTIVE';
    const stockNum = p.stockCount ?? p.stock ?? 0;
    if (stockNum <= 0 || p.inStock === false) return 'OUT_OF_STOCK';
    return p.status && p.approvalStatus === 'APPROVED' ? p.status : 'ACTIVE';
  };

  const filteredProducts = products.filter((p) => {
    const q = search.toLowerCase();
    const matchesSearch =
      !q ||
      p.name.toLowerCase().includes(q) ||
      p.sku.toLowerCase().includes(q) ||
      (p.brand || '').toLowerCase().includes(q);
    const matchesCat =
      selectedCategory === 'ALL' ||
      p.category === selectedCategory ||
      (p as any).childCategoryName === selectedCategory;
    const isProdActive =
      p.isActive !== false && p.approvalStatus === 'APPROVED' && !(p as any).isSuspended;
    const resolvedStatus = resolveVendorProductStatus(p as any);
    const matchesStatus =
      selectedStatus === 'ALL' ||
      (selectedStatus === 'ACTIVE' && resolvedStatus === 'ACTIVE') ||
      (selectedStatus === 'INACTIVE' && (!isProdActive || resolvedStatus === 'INACTIVE')) ||
      resolvedStatus === selectedStatus ||
      p.approvalStatus === selectedStatus;
    return matchesSearch && matchesCat && matchesStatus;
  });

  const paginatedProducts = filteredProducts.slice((page - 1) * pageSize, page * pageSize);

  return (
    <div className="space-y-6 pb-8">
      <PageHeader
        title="Products"
        description="Manage your catalog SKUs, GST rates, pricing, variants, and availability."
        actions={
          <>
            <Button
              variant="secondary"
              size="sm"
              onClick={() => navigate('/new-launches')}
              leftIcon={<Sparkles className="w-4 h-4 text-[#943D24]" />}
            >
              New Launches
            </Button>
            <Button
              variant="secondary"
              size="sm"
              onClick={() => navigate('/pricing-offers')}
              leftIcon={<Layers className="w-4 h-4" />}
            >
              Bulk Pricing
            </Button>
            <Button
              variant="primary"
              size="sm"
              onClick={openAddModal}
              leftIcon={<Plus className="w-4 h-4" />}
            >
              Add Product
            </Button>
          </>
        }
      />

      {/* Search & Filters */}
      <Card>
        <CardContent className="p-4">
          <div className="flex flex-col md:flex-row items-stretch md:items-center gap-3">
            <div className="relative flex-1">
              <Search className="w-4 h-4 text-[#78716C] absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
                placeholder="Search by product name, SKU, or brand..."
                className="portal-input pl-9"
              />
            </div>

            <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-3">
              <select
                value={selectedCategory}
                onChange={(e) => {
                  setSelectedCategory(e.target.value);
                  setPage(1);
                }}
                className="portal-input sm:w-48"
              >
                <option value="ALL">All Categories</option>
                {categoryOptions.map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>

              <select
                value={selectedStatus}
                onChange={(e) => {
                  setSelectedStatus(e.target.value);
                  setPage(1);
                }}
                className="portal-input sm:w-44"
              >
                <option value="ALL">All Status</option>
                <option value="ACTIVE">Active (Live)</option>
                <option value="PENDING_APPROVAL">Pending Approval</option>
                <option value="OUT_OF_STOCK">Out of Stock</option>
                <option value="DRAFT">Draft</option>
                <option value="REJECTED">Rejected</option>
                <option value="INACTIVE">Inactive</option>
                <option value="SUSPENDED">Suspended</option>
              </select>
            </div>
          </div>
        </CardContent>
      </Card>

      {/* Products Table */}
      <Card>
        <div className="overflow-x-auto">
          <table className="w-full min-w-[820px] text-left text-xs">
            <thead className="bg-[#F8F7F5] text-[#78716C] font-semibold border-b border-[#E7E5E4]">
              <tr>
                <th className="py-3 px-4">Product</th>
                <th className="py-3 px-4">SKU & Brand</th>
                <th className="py-3 px-4">Category</th>
                <th className="py-3 px-4">Price / MRP</th>
                <th className="py-3 px-4">GST</th>
                <th className="py-3 px-4">Stock</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E7E5E4]">
              {paginatedProducts.length === 0 ? (
                <tr>
                  <td colSpan={8}>
                    <EmptyState
                      icon={<Package className="w-5 h-5" />}
                      title="No products found"
                      description="Try clearing your filters or add a new product to your catalog."
                      action={
                        <Button size="sm" variant="primary" onClick={openAddModal}>
                          Add Product
                        </Button>
                      }
                    />
                  </td>
                </tr>
              ) : (
                paginatedProducts.map((p) => {
                  const stockNum = p.stockCount ?? p.stock ?? 0;
                  const isLow = stockNum > 0 && stockNum <= (p.lowStockThreshold || 30);
                  const statusLabel = resolveVendorProductStatus(p as any);

                  return (
                    <tr key={p.id} className="hover:bg-[#F8F7F5] transition-colors">
                      <td className="py-3.5 px-4">
                        <div className="flex items-center gap-3">
                          {p.images?.[0] ? (
                            <img
                              src={p.images[0]}
                              alt={p.name}
                              className="w-10 h-10 rounded-lg object-cover border border-[#E7E5E4] shrink-0 bg-[#F8F7F5]"
                            />
                          ) : (
                            <div className="w-10 h-10 rounded-lg bg-[#FBF3F0] flex items-center justify-center text-[#943D24] shrink-0">
                              <Package className="w-4 h-4" />
                            </div>
                          )}
                          <div className="min-w-0">
                            <p className="font-semibold text-[#292524] line-clamp-1">{p.name}</p>
                            <p className="text-[11px] text-[#78716C]">
                              {p.unit}
                              {p.variants && p.variants.length > 0
                                ? ` • ${p.variants.length} variants`
                                : ''}
                            </p>
                          </div>
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-mono text-[#292524]">{p.sku}</div>
                        <div className="text-[11px] text-[#78716C]">{p.brand}</div>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="text-[#292524] font-medium flex flex-wrap items-center gap-1.5">
                          <span>{(p as any).childCategoryName || p.category}</span>
                          {(p as any).categoryHierarchyActive === false && (
                            <Badge variant="warning" size="sm">
                              Category Inactive
                            </Badge>
                          )}
                        </div>
                        <div className="text-[11px] text-[#78716C]">
                          {((p as any).mainCategoryName || (p as any).department || '')}
                          {(p as any).productTypeName || p.subCategory || p.subcategory
                            ? ` • ${(p as any).productTypeName || p.subCategory || p.subcategory}`
                            : ''}
                        </div>
                      </td>

                      <td className="py-3.5 px-4">
                        <div className="font-semibold text-[#292524]">
                          ₹{(p.price || 0).toLocaleString('en-IN')}
                        </div>
                        {p.mrp > p.price && (
                          <div className="text-[11px] text-[#78716C] line-through">
                            ₹{p.mrp.toLocaleString('en-IN')}
                          </div>
                        )}
                      </td>

                      <td className="py-3.5 px-4 text-[#78716C]">{p.gstRate ?? 18}%</td>

                      <td className="py-3.5 px-4">
                        <span
                          className={`font-semibold ${
                            stockNum === 0
                              ? 'text-[#DC4545]'
                              : isLow
                              ? 'text-[#D99B16]'
                              : 'text-[#292524]'
                          }`}
                        >
                          {stockNum}
                        </span>
                      </td>

                      <td className="py-3.5 px-4">
                        <Badge
                          variant={
                            statusLabel === 'ACTIVE'
                              ? 'success'
                              : statusLabel === 'PENDING_APPROVAL'
                              ? 'warning'
                              : statusLabel === 'OUT_OF_STOCK' ||
                                statusLabel === 'REJECTED' ||
                                statusLabel === 'SUSPENDED'
                              ? 'danger'
                              : 'neutral'
                          }
                          size="sm"
                        >
                          {statusLabel.replace(/_/g, ' ')}
                        </Badge>
                        {statusLabel === 'PENDING_APPROVAL' && (
                          <div className="text-[10px] text-[#A16207] mt-0.5">
                            Awaiting Admin Approval
                          </div>
                        )}
                        {statusLabel === 'REJECTED' && (p as any).rejectionReason && (
                          <div className="text-[10px] text-[#DC4545] mt-0.5 line-clamp-1" title={(p as any).rejectionReason}>
                            {(p as any).rejectionReason}
                          </div>
                        )}
                      </td>

                      <td className="py-3.5 px-4 text-right">
                        <div className="inline-flex items-center gap-1">
                          <button
                            type="button"
                            onClick={() => openEditModal(p)}
                            className="p-1.5 rounded-lg text-[#78716C] hover:text-[#943D24] hover:bg-[#FBF3F0] transition-colors cursor-pointer"
                            title="Edit Product"
                            aria-label={`Edit ${p.name}`}
                          >
                            <Edit2 className="w-4 h-4" />
                          </button>
                          <button
                            type="button"
                            onClick={() => setDeleteTarget(p)}
                            className="p-1.5 rounded-lg text-[#78716C] hover:text-[#DC4545] hover:bg-[#DC4545]/10 transition-colors cursor-pointer"
                            title="Delete Product"
                            aria-label={`Delete ${p.name}`}
                          >
                            <Trash2 className="w-4 h-4" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
        <TablePagination
          page={page}
          pageSize={pageSize}
          totalItems={filteredProducts.length}
          onPageChange={setPage}
        />
      </Card>

      {/* Add / Edit 5-Step Product Wizard Modal */}
      <Modal
        isOpen={isModalOpen}
        onClose={() => setIsModalOpen(false)}
        title={editingProduct ? `Edit Product — ${editingProduct.name}` : 'Create New Product'}
        subtitle="Complete all 11 product sections including images, highlights, rich description, FAQs & return policy before submitting for Admin approval."
        maxWidth="2xl"
      >
        <form onSubmit={handleSaveProduct} className="space-y-5">
          {/* Stepper Header */}
          <div className="grid grid-cols-2 sm:grid-cols-5 gap-2 bg-[#F8F7F5] p-2 rounded-xl border border-[#E7E5E4]">
            {[
              { step: 1, label: 'Category' },
              { step: 2, label: 'Info & Specs' },
              { step: 3, label: 'Pricing & Stock' },
              { step: 4, label: 'Media & Policy' },
              { step: 5, label: 'Preview & Submit' },
            ].map((item) => {
              const isCurrent = wizardStep === item.step;
              const isCompleted = wizardStep > item.step;
              return (
                <button
                  key={item.step}
                  type="button"
                  onClick={() => setWizardStep(item.step as 1 | 2 | 3 | 4 | 5)}
                  className={`flex items-center gap-2 px-3 py-2 rounded-lg text-xs font-semibold transition-all text-left cursor-pointer ${
                    isCurrent
                      ? 'bg-[#943D24] text-white shadow-xs'
                      : isCompleted
                      ? 'bg-white text-[#292524] border border-emerald-200'
                      : 'text-[#78716C] hover:bg-white/70'
                  }`}
                >
                  <span
                    className={`w-5 h-5 rounded-full flex items-center justify-center text-[10px] font-bold shrink-0 ${
                      isCurrent
                        ? 'bg-[#F6C453] text-[#292524]'
                        : isCompleted
                        ? 'bg-emerald-600 text-white'
                        : 'bg-[#E7E5E4] text-[#57534E]'
                    }`}
                  >
                    {isCompleted ? '✓' : item.step}
                  </span>
                  <span className="truncate">{item.label}</span>
                </button>
              );
            })}
          </div>

          {configSyncNotice && (
            <div className="p-3 rounded-lg bg-amber-50 border border-amber-300 text-amber-900 text-xs font-medium flex items-center justify-between gap-2">
              <span>{configSyncNotice}</span>
              <button
                type="button"
                onClick={() => setConfigSyncNotice(null)}
                className="text-amber-700 hover:text-amber-950 font-bold"
              >
                ×
              </button>
            </div>
          )}

          {formError && (
            <div className="p-3 rounded-lg bg-[#DC4545]/10 border border-[#DC4545]/20 text-[#DC4545] text-xs font-medium">
              {formError}
            </div>
          )}

          {/* STEP 1: 1. CATEGORY & PRODUCT TYPE */}
          {wizardStep === 1 && (
            <div className="space-y-4">
              <div className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
                1. Category &amp; Product Type
              </div>
              {isAssignedCategoryInactive && (
                <div className="p-3 rounded-xl bg-amber-50 border border-amber-300 text-amber-900 text-xs space-y-1">
                  <p className="font-bold">Assigned Category is Currently Inactive</p>
                  <p>
                    {editingProduct
                      ? `This product's category (${(editingProduct as any).mainCategoryName || mainCategoryId} → ${(editingProduct as any).childCategoryName || editingProduct.category}) has been deactivated by Company Admin and is hidden from customers. Select an active category below to reassign, or update stock without changing category.`
                      : 'The previously selected category is now inactive. Please choose an active category below.'}
                  </p>
                </div>
              )}

              <div className="p-3 rounded-xl bg-[#FBF3F0] border border-[#943D24]/20 text-xs flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-bold text-[#943D24]">Selected Category Hierarchy</p>
                  <p className="text-[#292524] mt-0.5 font-medium">
                    Desktop Navigation: <strong>{selectedMainCatNode?.name || 'Inactive / Select Active'}</strong> &rarr; Main Category:{' '}
                    <strong>{selectedChildCatNode?.name || 'Inactive / Select Active'}</strong>
                    {selectedProductTypeNode ? ` → Child Category: ${selectedProductTypeNode.name}` : ''}
                    {selectedNewLaunchCollection ? ` → New Launches: ${selectedNewLaunchCollection.title}` : ''}
                  </p>
                </div>
                <Badge variant="info">{activeCategoryFields.length} Category Fields Loaded</Badge>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div>
                  <label className="portal-label">1. Desktop Navigation *</label>
                  <select
                    value={selectedMainCatNode?.id || ''}
                    onChange={(e) => {
                      const nextMainId = e.target.value;
                      setMainCategoryId(nextMainId);
                      const nextChild = (hasLoadedTaxonomy
                        ? taxonomyState.childCategories
                        : CHILD_CATEGORIES_SEED
                      ).find((c) => c.mainCategoryId === nextMainId && c.isActive !== false);
                      const nextType = nextChild
                        ? (hasLoadedTaxonomy ? taxonomyState.productTypes : PRODUCT_TYPES_SEED).find(
                            (pt) => pt.childCategoryId === nextChild.id && pt.isActive !== false
                          )
                        : undefined;
                      setChildCategoryId(nextChild?.id || '');
                      setProductTypeId(nextType?.id || '');
                      setCategory(nextChild?.name || '');
                      setSubCategory(nextType?.name || '');
                      setCategoryAttributes({});
                      setFieldErrors({});
                    }}
                    className="portal-input"
                    required
                  >
                    {!selectedMainCatNode && (
                      <option value="" disabled>
                        Select Desktop Navigation...
                      </option>
                    )}
                    {availableMainCategories.map((mc) => {
                      const navLabel =
                        taxonomyState.desktopNavigation?.find(
                          (n: any) => n.itemType === 'MAIN_CATEGORY' && n.mainCategoryId === mc.id
                        )?.label || mc.name;
                      return (
                        <option key={mc.id} value={mc.id}>
                          {navLabel}
                        </option>
                      );
                    })}
                  </select>
                </div>

                <div>
                  <label className="portal-label">2. Main Category *</label>
                  <select
                    value={selectedChildCatNode?.id || ''}
                    onChange={(e) => {
                      const nextChildId = e.target.value;
                      const nextChild = availableChildCategories.find((c) => c.id === nextChildId);
                      const nextType = (hasLoadedTaxonomy
                        ? taxonomyState.productTypes
                        : PRODUCT_TYPES_SEED
                      ).find((pt) => pt.childCategoryId === nextChildId && pt.isActive !== false);
                      setChildCategoryId(nextChildId);
                      setProductTypeId(nextType?.id || '');
                      setCategory(nextChild?.name || '');
                      setSubCategory(nextType?.name || '');
                      setCategoryAttributes({});
                      setFieldErrors({});
                    }}
                    className="portal-input"
                    required
                  >
                    {!selectedChildCatNode && (
                      <option value="" disabled>
                        Select an active Main Category...
                      </option>
                    )}
                    {availableChildCategories.map((c) => (
                      <option key={c.id} value={c.id}>
                        {c.name}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className="portal-label">3. Child Category *</label>
                  <select
                    value={selectedProductTypeNode?.id || productTypeId}
                    onChange={(e) => {
                      const nextTypeId = e.target.value;
                      const nextType = availableProductTypes.find((pt) => pt.id === nextTypeId);
                      setProductTypeId(nextTypeId);
                      setSubCategory(nextType?.name || '');
                    }}
                    className="portal-input"
                  >
                    {availableProductTypes.length === 0 ? (
                      <option value="">General</option>
                    ) : (
                      availableProductTypes.map((pt) => (
                        <option key={pt.id} value={pt.id}>
                          {pt.name}
                        </option>
                      ))
                    )}
                  </select>
                </div>

                <div>
                  <label className="portal-label">4. New Launches Collection (Optional)</label>
                  <select
                    aria-label="New Launches Collection"
                    value={newLaunchCollectionId}
                    onChange={(e) => {
                      const nextColId = e.target.value;
                      setNewLaunchCollectionId(nextColId);
                      setIsNewLaunch(Boolean(nextColId));
                      if (!editingProduct) {
                        setCategoryAttributes({});
                      }
                      setFieldErrors({});
                    }}
                    className="portal-input"
                  >
                    <option value="">None (Standard Category Product)</option>
                    {taxonomyState.newLaunchCollections.map((col) => (
                      <option key={col.id} value={col.id}>
                        {col.title || col.name}
                      </option>
                    ))}
                  </select>
                  <p className="text-[11px] text-[#78716C] mt-1">
                    Selecting a New Launches Collection automatically loads its exact Admin-configured product fields.
                  </p>
                </div>
              </div>
            </div>
          )}

          {/* STEP 2: 2. BASIC PRODUCT INFORMATION & BRAND SELECTION */}
          {wizardStep === 2 && (
            <div className="space-y-5">
              <div className="p-3.5 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/60 space-y-3">
                <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
                  2. Basic Product Information &amp; Brand Selection
                </h4>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <div>
                    <label className="portal-label">Product Name *</label>
                    <input
                      type="text"
                      value={name}
                      onChange={(e) => {
                        setName(e.target.value);
                        setFieldErrors((p) => ({ ...p, name: '' }));
                      }}
                      placeholder="e.g. UltraTech Super Cement OPC 53 Grade (50 Kg Bag)"
                      className="portal-input"
                    />
                    {fieldErrors.name && <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.name}</p>}
                  </div>
                  <div>
                    <label className="portal-label">Brand *</label>
                    <input
                      type="text"
                      list="buildora-approved-brands"
                      value={brand}
                      onChange={(e) => {
                        setBrand(e.target.value);
                        setFieldErrors((p) => ({ ...p, brand: '' }));
                      }}
                      placeholder="e.g. UltraTech Cement, Asian Paints, Astral Pipes"
                      className="portal-input"
                    />
                    <datalist id="buildora-approved-brands">
                      {taxonomyState.brands.map((b) => (
                        <option key={b.id} value={b.name} />
                      ))}
                    </datalist>
                    {fieldErrors.brand && <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.brand}</p>}
                  </div>
                  <div className="md:col-span-2">
                    <label className="portal-label">Short Overview / Subtitle (Optional)</label>
                    <input
                      type="text"
                      maxLength={220}
                      value={shortDescription}
                      onChange={(e) => setShortDescription(e.target.value)}
                      placeholder="Concise one-line summary shown under Product Description..."
                      className="portal-input"
                    />
                  </div>
                </div>
              </div>

              {/* DYNAMIC ADMIN-CONFIGURED CATEGORY FIELDS */}
              <div className="space-y-4">
                {groupedCategoryFields.map(([groupName, fields]) => (
                  <div
                    key={groupName}
                    className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/70 space-y-3"
                  >
                    <div className="flex items-center justify-between">
                      <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
                        {selectedNewLaunchCollection
                          ? `New Launches: ${selectedNewLaunchCollection.title}`
                          : selectedChildCatNode?.name}{' '}
                        — {groupName}
                      </h4>
                      <span className="text-[10px] text-[#78716C]">{fields.length} field(s)</span>
                    </div>
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                      {fields.map((field) => {
                        const val = categoryAttributes[field.fieldKey];
                        const err = fieldErrors[field.fieldKey];
                        const isFullWidth = field.fieldType === 'textarea' || field.fieldType === 'multiselect';
                        return (
                          <div key={field.id} className={isFullWidth ? 'md:col-span-2' : ''}>
                            <label className="portal-label">
                              {field.label} {field.required && <span className="text-[#DC4545]">*</span>}
                              {field.unitSuffix && (
                                <span className="ml-1 text-[10px] text-[#78716C] font-normal">({field.unitSuffix})</span>
                              )}
                            </label>

                            {field.fieldType === 'dropdown' ? (
                              <select
                                value={val || ''}
                                onChange={(e) => {
                                  const nextVal = e.target.value;
                                  const prevPackVal = String(
                                    categoryAttributes.packSize || categoryAttributes.packVolume || ''
                                  ).trim();
                                  setCategoryAttributes((prev) => ({ ...prev, [field.fieldKey]: nextVal }));
                                  setFieldErrors((p) => ({ ...p, [field.fieldKey]: '' }));
                                  if (
                                    (field.fieldKey === 'packSize' || field.fieldKey === 'packVolume') &&
                                    nextVal &&
                                    (!unit.trim() ||
                                      unit.trim() === '50 Kg Bag' ||
                                      unit.trim() === prevPackVal ||
                                      hasPackagingMeasureConflict(nextVal, unit))
                                  ) {
                                    setUnit(nextVal);
                                  }
                                }}
                                className="portal-input"
                              >
                                <option value="">Select {field.label}...</option>
                                {(field.options || []).map((opt) => (
                                  <option key={opt} value={opt}>
                                    {opt}
                                  </option>
                                ))}
                              </select>
                            ) : field.fieldType === 'multiselect' ? (
                              <SearchableMultiSelectInput
                                label={field.label}
                                options={field.options || []}
                                value={
                                  Array.isArray(val)
                                    ? val
                                    : typeof val === 'string' && val.trim()
                                    ? val.split(',').map((s) => s.trim()).filter(Boolean)
                                    : []
                                }
                                allowCustom={field.allowCustomOption !== false}
                                onChange={(next) => {
                                  setCategoryAttributes((prev) => ({ ...prev, [field.fieldKey]: next }));
                                  setFieldErrors((p) => ({ ...p, [field.fieldKey]: '' }));
                                }}
                              />
                            ) : field.fieldType === 'checkbox' ? (
                              <label className="flex items-center gap-2 p-2.5 bg-white rounded-lg border border-[#E7E5E4] text-xs text-[#292524] cursor-pointer">
                                <input
                                  type="checkbox"
                                  checked={Boolean(val)}
                                  onChange={(e) =>
                                    setCategoryAttributes((prev) => ({
                                      ...prev,
                                      [field.fieldKey]: e.target.checked,
                                    }))
                                  }
                                  className="w-4 h-4 rounded text-[#943D24]"
                                />
                                <span>{field.helpText || `Yes, includes ${field.label}`}</span>
                              </label>
                            ) : field.fieldType === 'textarea' ? (
                              <textarea
                                rows={2}
                                value={val || ''}
                                onChange={(e) => {
                                  setCategoryAttributes((prev) => ({ ...prev, [field.fieldKey]: e.target.value }));
                                  setFieldErrors((p) => ({ ...p, [field.fieldKey]: '' }));
                                }}
                                placeholder={field.placeholder || `Enter ${field.label}`}
                                className="portal-input"
                              />
                            ) : (
                              <input
                                type={field.fieldType === 'number' ? 'number' : 'text'}
                                step="any"
                                min={field.validation?.min}
                                max={field.validation?.max}
                                value={val ?? ''}
                                onChange={(e) => {
                                  setCategoryAttributes((prev) => ({ ...prev, [field.fieldKey]: e.target.value }));
                                  setFieldErrors((p) => ({ ...p, [field.fieldKey]: '' }));
                                }}
                                placeholder={field.placeholder || `Enter ${field.label}`}
                                className="portal-input"
                              />
                            )}
                            {err && <p className="text-[11px] text-[#DC4545] mt-1">{err}</p>}
                          </div>
                        );
                      })}
                    </div>
                  </div>
                ))}
              </div>

              {/* Extra Technical Specifications & Description & Images */}
              <div className="space-y-3 pt-2 border-t border-[#E7E5E4]">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <label className="portal-label mb-0">Additional Technical Specifications (Optional)</label>
                  <Button
                    type="button"
                    size="sm"
                    variant="secondary"
                    onClick={() => setExtraSpecRows((p) => [...p, { key: '', value: '' }])}
                  >
                    + Add Spec Row
                  </Button>
                </div>
                {extraSpecRows.map((row, rIdx) => (
                  <div key={rIdx} className="grid grid-cols-1 sm:grid-cols-12 gap-2 items-center">
                    <input
                      placeholder="Spec Label (e.g. Country of Origin)"
                      value={row.key}
                      onChange={(e) =>
                        setExtraSpecRows((prev) =>
                          prev.map((r, i) => (i === rIdx ? { ...r, key: e.target.value } : r))
                        )
                      }
                      className="sm:col-span-5 portal-input text-xs py-1.5"
                    />
                    <input
                      placeholder="Spec Value (e.g. India)"
                      value={row.value}
                      onChange={(e) =>
                        setExtraSpecRows((prev) =>
                          prev.map((r, i) => (i === rIdx ? { ...r, value: e.target.value } : r))
                        )
                      }
                      className="sm:col-span-6 portal-input text-xs py-1.5"
                    />
                    <button
                      type="button"
                      onClick={() => setExtraSpecRows((prev) => prev.filter((_, i) => i !== rIdx))}
                      className="sm:col-span-1 text-[#DC4545] flex items-center justify-end sm:justify-center p-1.5 rounded-lg hover:bg-rose-50"
                      aria-label="Remove specification row"
                    >
                      <X className="w-4 h-4" />
                    </button>
                  </div>
                ))}
              </div>

              {/* Variants Section inside Step 2 */}
              <div className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5] space-y-4">
                <div className="flex items-center justify-between flex-wrap gap-2">
                  <div>
                    <div className="text-xs font-semibold text-[#292524] flex items-center gap-1.5">
                      <Sliders className="w-4 h-4 text-[#943D24]" />
                      <span>Product Variants (Optional)</span>
                    </div>
                    <p className="text-[11px] text-[#78716C]">
                      Add pack sizes, dimensions, or colour options with separate SKUs.
                    </p>
                  </div>
                  <label className="flex items-center gap-2 cursor-pointer text-xs font-medium text-[#292524] bg-white px-3 py-1.5 rounded-lg border border-[#E7E5E4]">
                    <input
                      type="checkbox"
                      checked={hasVariants}
                      onChange={(e) => setHasVariants(e.target.checked)}
                      className="w-4 h-4 text-[#943D24] rounded"
                    />
                    <span>Enable Variants</span>
                  </label>
                </div>

                {hasVariants && (
                  <div className="space-y-4 pt-3 border-t border-[#E7E5E4]">
                    {(() => {
                      const templates = getAttributeTemplatesForCategory(category);
                      if (templates.length === 0) return null;
                      return (
                        <div className="p-3 bg-[#FBF3F0] rounded-lg border border-[#943D24]/15 space-y-1.5">
                          <div className="text-[11px] font-semibold text-[#943D24]">
                            Suggested Variant Templates for {category}:
                          </div>
                          <div className="flex flex-wrap gap-1.5">
                            {templates.map((tpl) => {
                              const isAdded = formAttributes.some(
                                (a) => a.name.toLowerCase() === tpl.name.toLowerCase()
                              );
                              return (
                                <button
                                  key={tpl.id}
                                  type="button"
                                  disabled={isAdded}
                                  onClick={() => handleAddTemplateOption(tpl)}
                                  className={`text-[11px] font-medium px-2.5 py-1 rounded-md border ${
                                    isAdded
                                      ? 'bg-[#F8F7F5] text-[#78716C] border-[#E7E5E4] cursor-not-allowed'
                                      : 'bg-white text-[#943D24] border-[#E7E5E4] hover:border-[#943D24] cursor-pointer'
                                  }`}
                                >
                                  + {tpl.name}
                                </button>
                              );
                            })}
                          </div>
                        </div>
                      );
                    })()}

                    <div className="space-y-2.5">
                      <div className="flex items-center justify-between">
                        <span className="text-xs font-semibold text-[#292524]">
                          Option Groups ({formAttributes.length})
                        </span>
                        <Button
                          type="button"
                          size="sm"
                          variant="secondary"
                          onClick={handleAddOptionGroup}
                          leftIcon={<Plus className="w-3.5 h-3.5" />}
                        >
                          Add Option Group
                        </Button>
                      </div>

                      {formAttributes.map((attr, idx) => (
                        <div key={attr.id} className="p-3 bg-white rounded-lg border border-[#E7E5E4] space-y-2">
                          <div className="flex items-center justify-between">
                            <span className="text-xs font-medium text-[#292524]">Group {idx + 1}</span>
                            {formAttributes.length > 1 && (
                              <button
                                type="button"
                                onClick={() => handleRemoveOptionGroup(attr.id)}
                                className="text-[#DC4545] p-1 rounded hover:bg-[#DC4545]/10 cursor-pointer"
                              >
                                <X className="w-3.5 h-3.5" />
                              </button>
                            )}
                          </div>
                          <div className="grid grid-cols-1 md:grid-cols-3 gap-2.5">
                            <input
                              type="text"
                              value={attr.name}
                              onChange={(e) => handleOptionGroupChange(idx, 'name', e.target.value)}
                              className="portal-input py-1.5 text-xs"
                              placeholder="Option Name"
                            />
                            <select
                              value={attr.uiType}
                              onChange={(e) => handleOptionGroupChange(idx, 'uiType', e.target.value as AttributeSelectorType)}
                              className="portal-input py-1.5 text-xs"
                            >
                              <option value="cards">Cards</option>
                              <option value="pills">Pills</option>
                              <option value="dropdown">Dropdown</option>
                              <option value="color_swatches">Colour Swatches</option>
                              <option value="radio">Radio</option>
                            </select>
                            <input
                              type="text"
                              value={attr.optionsStr}
                              onChange={(e) => handleOptionGroupChange(idx, 'optionsStr', e.target.value)}
                              className="portal-input py-1.5 text-xs"
                              placeholder="Values (comma separated)"
                            />
                          </div>
                        </div>
                      ))}

                      <div className="flex items-center justify-between flex-wrap gap-2">
                        <Button
                          type="button"
                          size="sm"
                          variant="primary"
                          onClick={handleGenerateVariantMatrix}
                          leftIcon={<RefreshCw className="w-3.5 h-3.5" />}
                        >
                          Generate Variant Matrix
                        </Button>
                        <button
                          type="button"
                          onClick={handleAddVariantRow}
                          className="text-xs font-medium text-[#943D24] hover:underline cursor-pointer"
                        >
                          + Add Custom Row
                        </button>
                      </div>
                    </div>

                    {formVariants.length > 0 && (
                      <div className="overflow-x-auto max-h-56 rounded-lg border border-[#E7E5E4] bg-white">
                        <table className="w-full text-left text-xs">
                          <thead className="bg-[#F8F7F5] text-[#78716C] font-semibold border-b border-[#E7E5E4] sticky top-0">
                            <tr>
                              <th className="p-2">Variant</th>
                              <th className="p-2">SKU</th>
                              <th className="p-2">Price (₹)</th>
                              <th className="p-2">MRP (₹)</th>
                              <th className="p-2">Stock</th>
                              <th className="p-2 text-center">Remove</th>
                            </tr>
                          </thead>
                          <tbody className="divide-y divide-[#E7E5E4]">
                            {formVariants.map((v, vIdx) => (
                              <tr key={v.id || vIdx}>
                                <td className="p-2">
                                  <input
                                    type="text"
                                    value={v.name}
                                    onChange={(e) => handleVariantChange(vIdx, 'name', e.target.value)}
                                    className="w-28 px-2 py-1 border border-[#E7E5E4] rounded text-xs"
                                  />
                                </td>
                                <td className="p-2">
                                  <input
                                    type="text"
                                    value={v.sku}
                                    onChange={(e) => handleVariantChange(vIdx, 'sku', e.target.value)}
                                    className="w-24 px-2 py-1 border border-[#E7E5E4] rounded text-xs font-mono"
                                  />
                                </td>
                                <td className="p-2">
                                  <input
                                    type="number"
                                    value={v.price}
                                    onChange={(e) => handleVariantChange(vIdx, 'price', Number(e.target.value))}
                                    className="w-20 px-2 py-1 border border-[#E7E5E4] rounded text-xs"
                                  />
                                </td>
                                <td className="p-2">
                                  <input
                                    type="number"
                                    value={v.mrp}
                                    onChange={(e) => handleVariantChange(vIdx, 'mrp', Number(e.target.value))}
                                    className="w-20 px-2 py-1 border border-[#E7E5E4] rounded text-xs"
                                  />
                                </td>
                                <td className="p-2">
                                  <input
                                    type="number"
                                    value={v.stock}
                                    onChange={(e) => handleVariantChange(vIdx, 'stock', Number(e.target.value))}
                                    className="w-16 px-2 py-1 border border-[#E7E5E4] rounded text-xs"
                                  />
                                </td>
                                <td className="p-2 text-center">
                                  <button
                                    type="button"
                                    onClick={() => handleRemoveVariantRow(vIdx)}
                                    className="text-[#DC4545] p-1 cursor-pointer"
                                  >
                                    <Trash2 className="w-3.5 h-3.5" />
                                  </button>
                                </td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      </div>
                    )}
                  </div>
                )}
              </div>
            </div>
          )}

          {/* STEP 3: 3. PRICING, TAX & LIVE STOCK INFORMATION */}
          {wizardStep === 3 && (
            <div className="space-y-4">
              <div className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
                3. Pricing, Tax &amp; Live Stock Information
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div>
                  <label className="portal-label">SKU / Product Code *</label>
                  <input
                    type="text"
                    value={sku}
                    onChange={(e) => {
                      setSku(e.target.value);
                      setFieldErrors((p) => ({ ...p, sku: '' }));
                    }}
                    className="portal-input font-mono"
                  />
                  {fieldErrors.sku && <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.sku}</p>}
                </div>
                <div>
                  <label className="portal-label">Pack / Unit *</label>
                  <input
                    type="text"
                    value={unit}
                    onChange={(e) => setUnit(e.target.value)}
                    placeholder="e.g. 50 Kg Bag, 90m Coil, Piece"
                    className="portal-input"
                  />
                </div>
                <div>
                  <label className="portal-label">MRP (₹) *</label>
                  <input
                    type="number"
                    min="1"
                    value={mrp}
                    onChange={(e) => {
                      setMrp(e.target.value);
                      setFieldErrors((p) => ({ ...p, mrp: '' }));
                    }}
                    className="portal-input"
                  />
                  {fieldErrors.mrp && <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.mrp}</p>}
                </div>
                <div>
                  <label className="portal-label">
                    Selling Price (₹) *{' '}
                    {Number(mrp) > Number(price) && Number(price) > 0 && (
                      <span className="ml-2 text-emerald-700 font-bold">
                        ({Math.round(((Number(mrp) - Number(price)) / Number(mrp)) * 100)}% Discount)
                      </span>
                    )}
                  </label>
                  <input
                    type="number"
                    min="1"
                    value={price}
                    onChange={(e) => {
                      setPrice(e.target.value);
                      setFieldErrors((p) => ({ ...p, price: '' }));
                    }}
                    className="portal-input"
                  />
                  {fieldErrors.price && <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.price}</p>}
                </div>
                <div>
                  <label className="portal-label">GST Rate (%) *</label>
                  <select
                    value={gstRate}
                    onChange={(e) => setGstRate(e.target.value)}
                    className="portal-input"
                  >
                    {(taxonomyState.gstSlabs || [0, 5, 12, 18, 28]).map((slab: number) => (
                      <option key={slab} value={String(slab)}>
                        {slab === 0 ? '0% (Exempt)' : `${slab}% GST`}
                      </option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="portal-label">Minimum Order Quantity (MOQ)</label>
                  <input
                    type="number"
                    min="1"
                    value={moq}
                    onChange={(e) => setMoq(e.target.value)}
                    className="portal-input"
                  />
                </div>
                <div>
                  <label className="portal-label">Reward Points Per Unit</label>
                  <input
                    type="number"
                    min="0"
                    step="1"
                    value={rewardPointsPerUnit}
                    onChange={(e) => {
                      setRewardPointsPerUnit(e.target.value);
                      setFieldErrors((p) => ({ ...p, rewardPointsPerUnit: '' }));
                    }}
                    placeholder="0"
                    className="portal-input"
                  />
                  <p className="text-[11px] text-[#78716C] mt-1">
                    Customers will receive these reward points after successful delivery and completion of the 3-day waiting period.
                  </p>
                  {fieldErrors.rewardPointsPerUnit && (
                    <p className="text-[11px] text-[#DC4545] mt-1">{fieldErrors.rewardPointsPerUnit}</p>
                  )}
                </div>
                <div>
                  <label className="portal-label">Available Stock (Units) *</label>
                  <input
                    type="number"
                    min="0"
                    value={stock}
                    onChange={(e) => setStock(e.target.value)}
                    className="portal-input"
                  />
                </div>
                <div>
                  <label className="portal-label">Low Stock Alert Threshold</label>
                  <input
                    type="number"
                    min="0"
                    value={lowStockThreshold}
                    onChange={(e) => setLowStockThreshold(e.target.value)}
                    className="portal-input"
                  />
                </div>
                <div>
                  <div className="flex items-center justify-between gap-2 mb-1">
                    <label className="portal-label mb-0">Dispatch Warehouse</label>
                    <button
                      type="button"
                      onClick={() => setShowAddWarehouse((prev) => !prev)}
                      className="text-[11px] font-semibold text-[#943D24] hover:underline"
                    >
                      {showAddWarehouse ? 'Close' : '+ Add New Address'}
                    </button>
                  </div>
                  <select
                    value={warehouseId}
                    onChange={(e) => {
                      const val = e.target.value;
                      if (val === '__ADD_NEW__') {
                        setShowAddWarehouse(true);
                      } else {
                        setWarehouseId(val);
                      }
                    }}
                    className="portal-input"
                  >
                    {taxonomyState.warehouses.length === 0 ? (
                      <option value="">No warehouse added yet</option>
                    ) : (
                      taxonomyState.warehouses.map((w) => (
                        <option key={w.id} value={w.id}>
                          {w.name} ({w.pincode})
                        </option>
                      ))
                    )}
                    <option value="__ADD_NEW__">+ Add New Address...</option>
                  </select>

                  {showAddWarehouse && (
                    <div className="mt-2.5 p-3 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5] space-y-2.5">
                      <div className="text-xs font-bold text-[#1C1917]">
                        Add New Dispatch Warehouse Address
                      </div>
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                        <div>
                          <label className="portal-label text-[11px]">Warehouse Name *</label>
                          <input
                            type="text"
                            value={newWarehouseName}
                            onChange={(e) => setNewWarehouseName(e.target.value)}
                            placeholder="e.g., Peenya Industrial Hub"
                            className="portal-input py-1.5 text-xs"
                          />
                        </div>
                        <div>
                          <label className="portal-label text-[11px]">Pincode *</label>
                          <input
                            type="text"
                            maxLength={6}
                            value={newWarehousePincode}
                            onChange={(e) => setNewWarehousePincode(e.target.value.replace(/\D/g, ''))}
                            placeholder="e.g., 560058"
                            className="portal-input py-1.5 text-xs"
                          />
                        </div>
                      </div>
                      <div>
                        <label className="portal-label text-[11px]">Street / Full Address *</label>
                        <input
                          type="text"
                          value={newWarehouseAddress}
                          onChange={(e) => setNewWarehouseAddress(e.target.value)}
                          placeholder="Plot / Building, Street, Locality"
                          className="portal-input py-1.5 text-xs"
                        />
                      </div>
                      <div className="grid grid-cols-1 sm:grid-cols-3 gap-2">
                        <div>
                          <label className="portal-label text-[11px]">City</label>
                          <input
                            type="text"
                            value={newWarehouseCity}
                            onChange={(e) => setNewWarehouseCity(e.target.value)}
                            className="portal-input py-1.5 text-xs"
                          />
                        </div>
                        <div>
                          <label className="portal-label text-[11px]">District</label>
                          <input
                            type="text"
                            value={newWarehouseDistrict}
                            onChange={(e) => setNewWarehouseDistrict(e.target.value)}
                            className="portal-input py-1.5 text-xs"
                          />
                        </div>
                        <div>
                          <label className="portal-label text-[11px]">State</label>
                          <input
                            type="text"
                            value={newWarehouseState}
                            onChange={(e) => setNewWarehouseState(e.target.value)}
                            className="portal-input py-1.5 text-xs"
                          />
                        </div>
                      </div>
                      <div className="flex items-center justify-end gap-2 pt-1">
                        <button
                          type="button"
                          onClick={() => setShowAddWarehouse(false)}
                          className="portal-btn-secondary py-1 px-2.5 text-xs"
                        >
                          Cancel
                        </button>
                        <button
                          type="button"
                          disabled={savingWarehouse}
                          onClick={async () => {
                            const nameTrim = newWarehouseName.trim();
                            const addrTrim = newWarehouseAddress.trim();
                            const pinTrim = newWarehousePincode.trim();
                            if (nameTrim.length < 2) {
                              toast.error('Please enter a valid warehouse name (min 2 characters).');
                              return;
                            }
                            if (addrTrim.length < 4) {
                              toast.error('Please enter the full warehouse address.');
                              return;
                            }
                            if (!/^\d{6}$/.test(pinTrim)) {
                              toast.error('Please enter a valid 6-digit pincode.');
                              return;
                            }
                            setSavingWarehouse(true);
                            try {
                              const res = await vendorApi.createWarehouse({
                                name: nameTrim,
                                warehouseName: nameTrim,
                                address: addrTrim,
                                city: newWarehouseCity.trim() || 'Bengaluru',
                                district: newWarehouseDistrict.trim() || 'Bengaluru Urban',
                                state: newWarehouseState.trim() || 'Karnataka',
                                pincode: pinTrim,
                                country: 'India',
                                isActive: true,
                              });
                              const created = res?.data;
                              if (created?.id) {
                                setTaxonomyState((prev) => ({
                                  ...prev,
                                  warehouses: [...prev.warehouses, created],
                                }));
                                setWarehouseId(created.id);
                                setShowAddWarehouse(false);
                                setNewWarehouseName('');
                                setNewWarehouseAddress('');
                                setNewWarehousePincode('');
                                toast.success(`Warehouse "${created.name}" added and selected.`);
                              } else {
                                toast.error('Failed to add warehouse address.');
                              }
                            } catch (err: any) {
                              toast.error(err?.response?.data?.message || err?.message || 'Failed to add warehouse address.');
                            } finally {
                              setSavingWarehouse(false);
                            }
                          }}
                          className="portal-btn-primary py-1 px-3 text-xs"
                        >
                          {savingWarehouse ? 'Saving...' : 'Save Warehouse Address'}
                        </button>
                      </div>
                    </div>
                  )}
                </div>
                <div>
                  <label className="portal-label">Delivery Availability</label>
                  <div className="flex items-center gap-4 pt-2 text-xs">
                    <label className="flex items-center gap-1.5 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={deliveryModes.includes('ASAP_60')}
                        onChange={(e) =>
                          setDeliveryModes((prev) =>
                            e.target.checked
                              ? Array.from(new Set([...prev, 'ASAP_60']))
                              : prev.filter((x) => x !== 'ASAP_60')
                          )
                        }
                      />
                      <span>60-Min Dispatch</span>
                    </label>
                    <label className="flex items-center gap-1.5 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={deliveryModes.includes('STANDARD')}
                        onChange={(e) =>
                          setDeliveryModes((prev) =>
                            e.target.checked
                              ? Array.from(new Set([...prev, 'STANDARD']))
                              : prev.filter((x) => x !== 'STANDARD')
                          )
                        }
                      />
                      <span>Standard Delivery</span>
                    </label>
                  </div>
                </div>
              </div>

              <div className="p-3.5 rounded-xl bg-[#F8F7F5] border border-[#E7E5E4] space-y-2 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <label className="flex items-center gap-2 font-semibold text-[#292524] cursor-pointer">
                    <input
                      type="checkbox"
                      checked={enableBulkPricing}
                      onChange={(e) => setEnableBulkPricing(e.target.checked)}
                    />
                    <span>Enable B2B Bulk Pricing Tiers</span>
                  </label>
                  <span className="text-[11px] text-[#78716C]">
                    Promotional New Launches curation is managed by Company Admin after approval.
                  </span>
                </div>
                {enableBulkPricing && (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 pt-1">
                    <div>
                      <label className="portal-label">10+ Units Discount (%)</label>
                      <input
                        type="number"
                        min="1"
                        max="50"
                        value={bulkTier10Discount}
                        onChange={(e) => setBulkTier10Discount(e.target.value)}
                        className="portal-input py-1.5"
                      />
                    </div>
                    <div>
                      <label className="portal-label">50+ Units Discount (%)</label>
                      <input
                        type="number"
                        min="1"
                        max="60"
                        value={bulkTier50Discount}
                        onChange={(e) => setBulkTier50Discount(e.target.value)}
                        className="portal-input py-1.5"
                      />
                    </div>
                  </div>
                )}
              </div>
            </div>
          )}

          {/* STEP 4: 6. PRODUCT IMAGES + 7. HIGHLIGHTS + 8. DESCRIPTION + 9. FAQS + 10. RETURN POLICY */}
          {wizardStep === 4 && (
            <div className="space-y-6">
              <ProductImagesSection
                images={imageItems}
                primaryImageId={primaryImageId}
                error={fieldErrors.images}
                onChange={(nextImgs, nextPrimaryId) => {
                  setImageItems(nextImgs);
                  setPrimaryImageId(nextPrimaryId);
                  setFieldErrors((p) => ({ ...p, images: '' }));
                }}
              />

              <ProductRichContentSection
                highlights={highlights}
                onHighlightsChange={(next) => {
                  setHighlights(next);
                  setFieldErrors((p) => ({ ...p, highlights: '' }));
                }}
                highlightsError={fieldErrors.highlights}
                descriptionHtml={descriptionHtml}
                onDescriptionChange={(nextHtml, nextText) => {
                  setDescriptionHtml(nextHtml);
                  setDescription(nextText);
                  setFieldErrors((p) => ({ ...p, description: '' }));
                }}
                descriptionError={fieldErrors.description}
                faqs={faqs}
                onFaqsChange={(next) => {
                  setFaqs(next);
                  setFieldErrors((p) => ({ ...p, faqs: '' }));
                }}
                faqsError={fieldErrors.faqs}
              />

              <ProductReturnPolicySection
                policy={returnExchangePolicy}
                error={fieldErrors.returnPolicy}
                onChange={(nextPolicy) => {
                  setReturnExchangePolicy(nextPolicy);
                  setFieldErrors((p) => ({ ...p, returnPolicy: '' }));
                }}
              />
            </div>
          )}

          {/* STEP 5: 5. PREVIEW & SUBMIT */}
          {wizardStep === 5 && (
            <div className="space-y-4 text-xs">
              <div className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
                5. Preview &amp; Submit
              </div>
              {editingProduct && (
                <div className="p-3 rounded-xl bg-[#F8F7F5] border border-[#E7E5E4] flex items-center justify-between">
                  <span className="font-semibold text-[#292524]">Current Submission Status</span>
                  <Badge
                    variant={
                      editingProduct.approvalStatus === 'APPROVED'
                        ? 'success'
                        : editingProduct.approvalStatus === 'REJECTED'
                        ? 'danger'
                        : 'warning'
                    }
                  >
                    {editingProduct.approvalStatus || 'PENDING_APPROVAL'}
                  </Badge>
                </div>
              )}

              <div className="p-4 rounded-xl border border-[#E7E5E4] bg-white space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-[#943D24] uppercase tracking-wider">1. Category &amp; Product Type</h4>
                  <button type="button" onClick={() => setWizardStep(1)} className="text-[#943D24] font-semibold hover:underline">
                    Edit
                  </button>
                </div>
                <p className="text-[#292524]">
                  {selectedMainCatNode?.name} &rarr; <strong>{selectedChildCatNode?.name}</strong>
                  {selectedProductTypeNode ? ` → ${selectedProductTypeNode.name}` : ''}
                </p>
              </div>

              <div className="p-4 rounded-xl border border-[#E7E5E4] bg-white space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-[#943D24] uppercase tracking-wider">2. Product Information &amp; Specifications</h4>
                  <button type="button" onClick={() => setWizardStep(2)} className="text-[#943D24] font-semibold hover:underline">
                    Edit
                  </button>
                </div>
                <p className="font-bold text-sm text-[#292524]">{name || '—'}</p>
                <p className="text-[#78716C]">Brand: {brand || '—'}</p>
                {activeCategoryFields.length > 0 && (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-2 border-t border-[#E7E5E4]">
                    {activeCategoryFields.map((f) => {
                      const v = categoryAttributes[f.fieldKey];
                      const disp = Array.isArray(v)
                        ? v.join(', ')
                        : typeof v === 'boolean'
                        ? v
                          ? 'Yes'
                          : 'No'
                        : v || '—';
                      return (
                        <div key={f.id}>
                          <span className="text-[#78716C]">{f.label}: </span>
                          <span className="font-semibold text-[#292524]">{disp}</span>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              <div className="p-4 rounded-xl border border-[#E7E5E4] bg-white space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-[#943D24] uppercase tracking-wider">4–5. Pricing, Tax &amp; Live Stock</h4>
                  <button type="button" onClick={() => setWizardStep(3)} className="text-[#943D24] font-semibold hover:underline">
                    Edit
                  </button>
                </div>
                <div className="grid grid-cols-2 sm:grid-cols-3 gap-2 text-[#292524]">
                  <div>SKU: <strong className="font-mono">{sku}</strong></div>
                  <div>Selling Price: <strong>₹{price || 0}</strong></div>
                  <div>MRP: <strong>₹{mrp || 0}</strong></div>
                  <div>GST Rate: <strong>{gstRate}%</strong></div>
                  <div>Unit / MOQ: <strong>{unit} (Min {moq})</strong></div>
                  <div>Reward Points / Unit: <strong>{Number(rewardPointsPerUnit || 0)} pts</strong></div>
                  <div>Stock: <strong>{stock} units</strong></div>
                </div>
              </div>

              <div className="p-4 rounded-xl border border-[#E7E5E4] bg-white space-y-2.5">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-[#943D24] uppercase tracking-wider">
                    6–10. Media, Highlights, Description, FAQs &amp; Policy
                  </h4>
                  <button type="button" onClick={() => setWizardStep(4)} className="text-[#943D24] font-semibold hover:underline">
                    Edit
                  </button>
                </div>
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-[#292524]">
                  <div>Images: <strong>{imageItems.length} uploaded</strong></div>
                  <div>Highlights: <strong>{highlights.filter((h) => h.trim()).length} items</strong></div>
                  <div>FAQs: <strong>{faqs.filter((f) => f.question.trim() && f.answer.trim()).length} Q&amp;As</strong></div>
                  <div>Policy: <strong>{returnExchangePolicy.policyType.replace(/_/g, ' ')}</strong></div>
                </div>
                {imageItems.length > 0 && (
                  <div className="flex flex-wrap gap-2 pt-1">
                    {imageItems.map((img, i) => (
                      <div key={img.id} className={`w-12 h-12 rounded-lg overflow-hidden border ${img.id === primaryImageId ? 'border-[#943D24] ring-1 ring-[#943D24]' : 'border-[#E7E5E4]'}`}>
                        <img src={img.url} alt={`Preview ${i + 1}`} className="w-full h-full object-cover" />
                      </div>
                    ))}
                  </div>
                )}
                {description && (
                  <p className="text-[11px] text-[#57534E] line-clamp-2 pt-1 border-t border-[#E7E5E4]">
                    {description}
                  </p>
                )}
              </div>
            </div>
          )}

          {/* Footer Navigation Controls */}
          <div className="pt-3 flex flex-wrap items-center justify-between gap-2.5 border-t border-[#E7E5E4]">
            <div>
              {wizardStep > 1 && (
                <Button
                  type="button"
                  variant="outline"
                  size="sm"
                  onClick={() => setWizardStep((s) => Math.max(1, s - 1) as 1 | 2 | 3 | 4 | 5)}
                  leftIcon={<ChevronLeft className="w-4 h-4" />}
                >
                  Back
                </Button>
              )}
            </div>

            <div className="flex items-center gap-2">
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() => setIsModalOpen(false)}
              >
                Cancel
              </Button>
              {wizardStep < 5 ? (
                <Button
                  type="button"
                  variant="primary"
                  size="sm"
                  data-testid="wizard-next-step-btn"
                  onClick={() => {
                    if (wizardStep === 2) {
                      const errs = validateDynamicFieldsClient();
                      if (!name.trim()) errs.name = 'Product Name is required.';
                      if (!brand.trim()) errs.brand = 'Brand is required.';
                      if (Object.keys(errs).length > 0) {
                        setFieldErrors(errs);
                        setFormError(Object.values(errs)[0]);
                        return;
                      }
                      setFieldErrors({});
                      setFormError(null);
                    }
                    if (wizardStep === 3) {
                      const errs: Record<string, string> = {};
                      if (!sku.trim()) errs.sku = 'SKU is required.';
                      if (!(Number(mrp) > 0)) errs.mrp = 'MRP must be greater than 0.';
                      if (!(Number(price) > 0)) errs.price = 'Selling Price must be greater than 0.';
                      if (Number(price) > Number(mrp)) errs.price = 'Selling Price cannot exceed MRP.';
                      if (Object.keys(errs).length > 0) {
                        setFieldErrors(errs);
                        setFormError(Object.values(errs)[0]);
                        return;
                      }
                      setFieldErrors({});
                      setFormError(null);
                    }
                    if (wizardStep === 4) {
                      const errs: Record<string, string> = {};
                      if (imageItems.length < MIN_PRODUCT_IMAGES || imageItems.length > MAX_PRODUCT_IMAGES) {
                        errs.images = `Please upload ${MIN_PRODUCT_IMAGES}–${MAX_PRODUCT_IMAGES} product images.`;
                      }
                      const cleanH = highlights.map((h) => h.trim());
                      if (cleanH.length === 0) {
                        errs.highlights = 'Please add at least 1 Product Highlight.';
                      } else if (cleanH.some((h) => !h)) {
                        errs.highlights = 'Highlight entries cannot be empty.';
                      }
                      const plainD = stripHtmlToText(descriptionHtml || description);
                      if (!plainD) {
                        errs.description = 'Product Description is required.';
                      } else if (plainD.length > MAX_PRODUCT_DESCRIPTION_CHARS) {
                        errs.description = `Product Description must not exceed ${MAX_PRODUCT_DESCRIPTION_CHARS} chars.`;
                      }
                      if (faqs.some((f) => !f.question.trim() || !f.answer.trim())) {
                        errs.faqs = 'Both Question and Answer are required for every FAQ entry.';
                      }
                      const polCheck = validateAndEnforceReturnPolicy(returnExchangePolicy, {
                        requireComplete: true,
                      });
                      if (!polCheck.isValid) {
                        errs.returnPolicy = polCheck.error || 'Complete Return & Exchange Policy.';
                      }
                      if (Object.keys(errs).length > 0) {
                        setFieldErrors(errs);
                        setFormError(Object.values(errs)[0]);
                        return;
                      }
                      setFieldErrors({});
                      setFormError(null);
                    }
                    setWizardStep((s) => Math.min(5, s + 1) as 1 | 2 | 3 | 4 | 5);
                  }}
                  rightIcon={<ChevronRight className="w-4 h-4" />}
                >
                  Next Step
                </Button>
              ) : (
                <>
                  <Button
                    type="button"
                    variant="secondary"
                    size="sm"
                    data-testid="wizard-save-draft-btn"
                    isLoading={isSaving || isLoading}
                    onClick={() => submitWizardProduct(true)}
                  >
                    Save as Draft
                  </Button>
                  <Button
                    type="button"
                    variant="primary"
                    size="sm"
                    data-testid="wizard-submit-approval-btn"
                    isLoading={isSaving || isLoading}
                    leftIcon={<CheckCircle2 className="w-4 h-4" />}
                    onClick={() => submitWizardProduct(false)}
                  >
                    {editingProduct ? 'Save & Submit Update' : 'Submit for Approval'}
                  </Button>
                </>
              )}
            </div>
          </div>
        </form>
      </Modal>

      {/* Delete Confirmation */}
      <ConfirmDialog
        isOpen={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        onConfirm={handleConfirmDelete}
        title="Delete Product"
        message={`Are you sure you want to delete "${deleteTarget?.name}" (${deleteTarget?.sku}) from your catalog?`}
        confirmLabel="Delete Product"
      />
    </div>
  );
};
