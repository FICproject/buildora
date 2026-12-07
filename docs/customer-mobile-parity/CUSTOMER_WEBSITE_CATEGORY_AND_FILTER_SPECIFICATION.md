# BUILDORA 60 — Customer Website Category, Search, Filter & Sorting Specification (Phase 0 Audit)

> **Website Sources**: `CategoryPage.tsx`, `ProductListingPage.tsx`, `OrderMaterialsPage.tsx`, `SearchPage.tsx`, `NewLaunchesPage.tsx`, `BrandsPage.tsx`, `SmartSearchBar.tsx`, `CategoryHorizontalFilterBar.tsx`, `CategoryFilterSidebar.tsx`, `MobileFilterDrawer.tsx`, `ActiveFilterChips.tsx`, `HierarchicalCategoryFilter.tsx`  
> **Mobile Sources**: `features/categories/**/*`, `features/search/**/*`, `features/filters/**/*`, `features/new_launches/**/*`

---

## 1. Category Hierarchy & URL Resolution

1. **Taxonomy API (`GET /api/v1/taxonomy`)**:
   - Returns: `mainCategories`, `childCategories`, `productTypes`, `exploreCategories`, `desktopNavigation`, `navigationSections`, `newLaunchCollections`.
   - Active rule: Only active (`isActive !== false`), non-deleted hierarchy nodes and published/approved SKUs appear.
   - Explore Categories rule (`selectExploreCategoriesFromTaxonomy.ts`): Selects verified active categories (capped at 24).
2. **Routes on Customer Website**:
   - `/categories/:slug` & `/categories/:slug/:subcategorySlug` (`CategoryPage.tsx`):
     - Resolves `LEGACY_CATEGORY_SLUG_ALIASES` & `NEW_LAUNCHES_CATEGORIES` before calling `GET /categories/:slug`.
     - Displays category header, breadcrumb (`Home > [Main] > Current > [ProductType]`), quick-filter pills for Child Categories (on Main Category landing), `CategoryHorizontalFilterBar`, `ActiveFilterChips`, and immediate paginated grid (24 items/page).
   - `/order-materials`, `/order-materials/:mainSlug`, `/order-materials/:mainSlug/:childSlug` (`OrderMaterialsPage.tsx`):
     - 3-stage contractor workflow: Stage 1 (Search + Popular Materials top-6 shortcuts + Main Category cards + Recently Visited Categories + Recently Viewed Materials + Quick Reorder Past Orders), Stage 2 (Child Categories grid), Stage 3 (`HierarchicalCategoryFilter` multi-select tree + `CategoryFilterSidebar` + 6-option sort + numbered 24/page pagination).
   - `/products` (`ProductListingPage.tsx`) & `/brands` / `/brands/:slug` (`BrandsPage.tsx`).

---

## 2. Search Experience

| Feature | Website (`SmartSearchBar.tsx` + `SearchPage.tsx`) | Mobile (`SearchScreen` + `SearchResultsScreen`) | Parity Status |
|---|---|---|---|
| **Search Bar Trigger** | Rotating placeholder phrases (15+ strings, 2.8s interval); opens inline dropdown (`>=768px`) or full-screen overlay (`<768px`) | Tapping search bar pushes `/search` (`SearchScreen`) with static hint | **PARTIALLY MATCHED** |
| **Pre-Typing Content** | Popular Search Terms (8 chips), Shop by Category (8 desktop / 6 mobile + `See All`), Newly Launched Materials (`products.slice(4, 8)` with Wishlist & `+`) | Recent Searches chips (max 5 persisted, removable + Clear All) + search guidance tip card | **PARTIALLY MATCHED** |
| **Live Suggestions** | Client-side over `products`, `categories`, `brands` (3 cats, 2 brands, 4 products; matches name, brand, sku, category) | Backend `GET /search?q=...` (300ms debounce) returning Matching Categories, **Product Types**, Brands, Products + View All | **MATCHED (Mobile richer)** |
| **Search Results View** | `/search?q=...` (`SearchPage.tsx`) renders basic category pills + unpaginated/unfiltered grid | `/products?search=...` (`SearchResultsScreen`) renders full Filters + Sort + Infinite Pagination + Location Bar | **MATCHED (Mobile ahead)** |

---

## 3. Dynamic Filtering (`GET /api/v1/filters`)

- **Backend Parameters**: `category`, `subcategory`, `childCategory`, `productType`, `collection`, plus active filter values on Mobile for faceted count updates & `filterConfigVersion` invalidation.
- **Filter Dimension Types (`CategoryHorizontalFilterBar.tsx` vs `FilterBottomSheet`)**:
  - `SINGLE` (radio) and `MULTI` (checkbox).
  - `Availability & Speed`: `inStockOnly` (`In Stock`) & `asapOnly` (`60-Min Delivery`).
  - `Price Range`: Custom Min/Max inputs (`From`/`To`). Web allows decimals (`step="any"`), Mobile enforces integer inputs + validates bounds (`minPriceBoundary`..`maxPriceBoundary`, `min <= max`) alongside `RangeSlider`.
  - `Dynamic Category Attributes` & `Brand` & `Subcategory` / `Product Type`: Web shows option search whenever `options.length > 0` and falls back to `CATEGORY_FILTER_CONFIGS`; Mobile shows option search when `options.length >= 7` and renders `GET /filters` dimensions directly.
  - **Quick Bar UX**: Web displays `60-Min Delivery`, `In Stock`, and individual dimension pills directly on the horizontal toolbar (instant apply); Mobile groups quick toggles & dimensions inside `FilterBottomSheet` (`Apply Filters` draft button) with `ActiveFilterChipsBar` above results.

---

## 4. Sorting Options

| Page / Screen | Exposed UI Sort Options |
|---|---|
| Web `CategoryPage` / `ProductListingPage` / `NewLaunchesPage` | `relevance`, `price-low`, `price-high` (internal `useMemo` also handles `rating`, `discount`, `speed`) |
| Web `OrderMaterialsPage` | `relevance`, `price_asc`, `price_desc`, `rating`, `discount`, `latest` |
| Mobile `SearchResultsScreen` (`SortBottomSheet`) | `relevance`, `price_asc`, `price_desc`, `rating`, `discount`, `latest` (omits `speed`) |
| Mobile `NewLaunchCollectionScreen` | `relevance`, `price-low`, `price-high` |
| Mobile `NewLaunchesScreen` | None (missing filters, search & sort) |
