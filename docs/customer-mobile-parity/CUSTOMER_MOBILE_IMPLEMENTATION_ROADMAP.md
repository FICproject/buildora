# BUILDORA 60 — Customer Website to Customer Mobile Implementation Roadmap

> Follows **Execution Roadmap (Phases C–K)** from project requirements cleanly, in strict dependency order so every phase builds and passes regression tests cleanly before advancing.

---

## Phase A & Phase B (COMPLETED — Phase 0)
- Completed full code audit across Customer Website (`apps/customer-web/src`), Customer Mobile (`mobile/customer-app/lib`), and Backend APIs (`services/backend/api/src`).
- Created all 11 audit, specification, API mapping, journey, UI/UX, parity matrix, roadmap, and test protocol documents in `docs/customer-mobile-parity/`.

---

## Phase C — Account Dashboard, Homepage Enhancements & Global Navigation Parity
**Scope**:
1. Build a proper Customer Account Dashboard (`features/account/` -> `/account`) matching `AccountDashboardPage.tsx` (Wallet Balance, Orders count, Active Dispatches, Wishlist count KPIs, Active Dispatch Tracking banner, Recent Orders preview, Quick Links to Addresses, Projects, Support, Membership, Settings).
2. Enhance `HomeBannerCarousel` (arrow controls + bottom Live Dark Store / ETA indicator matching `HeroCarousel.tsx`) and add Knowledge Hub Guides & Calculator/Tools quick-entry cards on Homepage (`HomeScreen`).
3. Ensure Mobile `OrderTracking` / `Home` / `ProductDetails` listen cleanly to live WebSocket events (`order`, `content`, `catalog`, `serviceability`).

---

## Phase D — Product Card & Product Details (PDP) 100% Parity
**Scope**:
1. Upgrade `HomeProduct` & `CatalogProductItem` models (`home_models.dart`, `search_models.dart`) to parse `List<String> imageUrls`, `List<BulkPricingTier> bulkPricing`, `rewardPointsPerUnit`, `variantCount`, `allVariantsOutOfStock`, `specifications` (`Grade`/`Tile Dimensions`/`Thickness`/`Standard`), and `gstRate`.
2. Upgrade `BuildoraProductCard` (`common/widgets/product_card.dart`):
   - Optional multi-image swipe carousel + dots when `imageUrls.length > 1`.
   - `(Incl GST)` label alongside price.
   - `Bulk price ₹X >` trigger opening reusable `BuildoraBulkPricingSheet` (`BulkPricingModal` parity).
   - `{N} Options` button with cart badge -> upgraded `QuickVariantPickerSheet` (showing variant thumbnail, `Save ₹X`, unit stock count, `{gstRate}% GST • 60-Min Site Delivery` footer).
   - Free Delivery threshold (`Free Delivery on ₹{freeThreshold}+` from `/config/store`) + real `+N pts` reward points + spec subtitle + consistent rating pill.
3. Upgrade `ProductDetailsScreen` & `ProductSectionsWidgets`:
   - Add `ProductDeliveryInfoBar` metrics (Free delivery threshold, 5-speed ETA formatting `ASAP_60`/`EXPRESS_90`/`SCHEDULED`/`NEXT_DAY`/`STANDARD`, Payment eligibility `Pay on Delivery` vs `Online Payment`).
   - Render **`BulkPriceTrigger` + `BuildoraBulkPricingSheet`** from `ProductDetail.bulkPricing`.
   - Add 2 gallery guarantee badges (`Brand Certified Fresh Stock`, `Instant B2B GST ITC Invoicing`), option/variant card `% OFF` badges, clickable fallback option switching + inline Unavailable/OOS/Max-Stock warning banners, MOQ note, and live **Bulk Discount Applied** callout.
   - Implement **Product Comparison** (`features/compare/` -> `/compare`, `useCompareProvider` up to 4 products, `Compare Specs` button on PDP, specification diff table + Add to Cart).
   - Add `Go to My Orders ->` link on Return Policy card and `View All ->` on Related Materials.

---

## Phase E — Categories, Order Materials, Brands, Search, Filters & Sorting Parity
**Scope**:
1. Add **Brands Directory & Showcase** (`features/brands/` -> `/brands`, `/brands/:slug`, wired to `ApiEndpoints.brands` + `/products?brand=...` + BrandCard + PDP brand link navigation).
2. Add **Order Materials 3-Stage Procurement Flow** (`features/order_materials/` -> `/order-materials`, `/:mainSlug`, `/:mainSlug/:childSlug`, Popular Materials shortcuts, Recently Visited Categories/Materials persisted locally, Quick Reorder Past Orders, Hierarchical multi-child filter tree).
3. Upgrade **Categories & Search**:
   - Legacy slug alias resolution (`LEGACY_CATEGORY_SLUG_ALIASES`, `NEW_LAUNCHES_CATEGORIES`) in `CategoryDetailScreen`.
   - Pre-typing discovery on `/search` (`Popular Searches`, `Shop by Category`, `Newly Launched Materials` + Rotating placeholder prompts on Home Search bar).
   - 1-tap `60-Min Delivery` & `In Stock` quick-filter toggle chips directly on `SearchResultsScreen` bar + decimal-friendly price validation alignment + `options.length >= 5` option search.

---

## Phase F — Deals, Promotions & New Launches Parity
**Scope**:
1. Upgrade `NewLaunchCollectionScreen` (`features/new_launches/`) to call `GET /filters` and support full dynamic specification, `minPrice`/`maxPrice`, `inStockOnly`, and `asapOnly` filters (`FilterBottomSheet`), plus collection switcher strip, `:childSlug` routing, and `/categories/:slug` full-catalogue shortcut links.
2. Add Search, Filter & Sort (`CategoryHorizontalFilterBar` mobile parity) to `NewLaunchesScreen` (`/new-launches`).
3. Ensure `/offers` redirects/aliases cleanly to `/deals`.

---

## Phase G — Delivery Location & Serviceability Parity
**Scope**:
1. Upgrade `_LocationSelectorSheet` (`home_top_bar.dart`) + `AddressFormScreen` (`address_form_screen.dart`):
   - Add Location/Landmark autocomplete search (local Bengaluru directory + backend `/serviceability` & Google Places when configured) + GPS `"Use current location"` detection (`geolocator` / permission-safe wrapper).
   - Add Interactive **Map Pin Location Picker** (`flutter_map` / OpenStreetMap matching existing `DeliveryTrackingMap` infrastructure + `latitude`/`longitude` fields on `CustomerAddress`).
   - Show ETA & address label (`60 mins • Home - 560072`) in Top App Bar (`HomeTopAppBar`), persist `etaMinutes`, `etaText`, `isServiceable`, `locality`, `label` across app restarts in `LocalCacheService`.
   - Align non-serviceable pincode display (`Check Serviceability` / `Delivery time calculated at checkout` option cleanly separated from invalid format errors) and add `/serviceability` (`ServiceabilityZonesScreen` using `ApiEndpoints.bengaluruZones`) + per-card Serviceable badges on `AddressesScreen`.

---

## Phase H — Cart, Checkout & Razorpay Payment Parity
**Scope**:
1. Add optional **Cart summary free-delivery progress bar**, direct **Coupon Code** input, **Unloading Service toggle (`₹199` breakdown sheet)**, **Delivery & Handling Charge breakdown modals**, **GSTIN modal sheet** (with `saveGstToProfile` toggle & optional company name parity), and **Direct Checkout Payment bottom sheet** inside `CartScreen` matching `CartPage.tsx`.
2. Add **Inline "Add New Site Address" sheet/form** inside `CheckoutScreen` matching `CheckoutPage.tsx` so contractors never lose checkout flow context.
3. Add compact floating/sticky **Cart Action Bar** (`BottomStickyCartBar` equivalent) on eligible catalog/search views when cart has items.

---

## Phase I — Orders, Wallet Rewards Support & Construction Tools Parity
**Scope**:
1. **Orders & Support Parity**:
   - Add per-item **`Get Support`** button (`&productId=...`) on `OrderDetailsScreen` line items and make **`Report Damaged / Missing`** always accessible matching `OrdersPage.tsx`.
   - Upgrade `SupportTicketCreateScreen` & `SupportRemoteDataSource` with **Sub-Issue (`issueTypeId`)**, **Related Product (`relatedProductId`) + `affectedQuantity`**, **`preferredContactMethod`** (`IN_APP`/`PHONE`/`WHATSAPP`/`EMAIL`), and Website Priority values (`LOW`, `NORMAL`, `HIGH`, `URGENT`).
   - Add status filter tabs (`ALL`, `OPEN`, `IN_PROGRESS`, `WAITING_FOR_CUSTOMER`, `RESOLVED`, `CLOSED`) + policy notice banner on `SupportTicketsScreen`.
2. **Wallet**: Add `REWARD` filter chip to `WalletTransactionsScreen` alongside existing Top-Ups/Spend/Refunds tabs (no standalone Rewards page).
3. **Projects & Tools & Content Parity**:
   - Implement **Project Shopping Lists** (`features/projects/` -> `/projects`, `/projects/:id` + `Add All to Cart`).
   - Implement **Material Estimator** (`features/tools/material_estimator` -> `/tools/material-estimator` with all 5 calculators + Add to Cart).
   - Implement **Home Construction Cost Calculator** (`features/tools/construction_calculator` -> `/tools/home-construction-calculator` with Sq.Ft/Sq.M, breakdown chart, 13 resource categories, Buy Materials, Request Quotation, Save/Load `/construction-calculator/*`).
   - Upgrade **Knowledge Hub** (`KnowledgeHubScreen` cover image, tags, published date, related guides) + add **`/about` (`AboutScreen`)** & `/serviceability`.

---

## Phase J & Phase K — Integration, 20-Product Parity Audit & Release Verification
1. Verify all new & modified screens across compact (`320x640`), phone (`390x844`), tablet (`800x1100`), slow/offline network, empty, and error states.
2. Run 20-product Website-to-Mobile data & action comparison across all categories against the shared NestJS backend (`/api/v1`).
3. Update `CUSTOMER_MOBILE_FEATURE_PARITY_MATRIX.md` & finalize `CUSTOMER_MOBILE_PARITY_TEST_REPORT.md` only when every applicable Website feature reaches `MATCHED`.
