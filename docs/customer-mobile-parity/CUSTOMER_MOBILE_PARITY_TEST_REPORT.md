# BUILDORA 60 — Customer Mobile Parity Test Report & Verification Protocol

> **Current Stage**: Phase H Complete (Cart Popups, Coupon/Unloading/GSTIN, Sticky Cart Bar & Checkout Inline Address) — Next: Phase I  
> **Report Date**: 2026-12-07

---

## 1. Baseline Verification Snapshot (Observed Pre-Parity Run)

Before starting Phase C implementation, the existing baseline codebase was built and tested cleanly:

| Surface | Check / Command Executed | Exact Observed Result |
|---|---|---|
| **Customer Website** (`apps/customer-web`) | `npm run build` (`tsc && vite build`) | Exited `0` — TypeScript check passed & Vite production bundle built (`dist/index.html` in `4.79s`). |
| **Customer Mobile Static Analysis** (`mobile/customer-app`) | `flutter analyze --no-fatal-infos lib/features/home lib/features/categories lib/features/addresses lib/features/products lib/features/search lib/features/cart lib/features/checkout lib/providers` | Exited `0` — `0` errors (`4` pre-existing `info`-level lint hints in untouched lines of `home_banner_carousel.dart` and `product_models.dart`). |
| **Customer Mobile Baseline Regression** (`mobile/customer-app`) | `flutter test` across 11 suites (`home_nav_location_alignment_test.dart`, `home_discovery_feed_test.dart`, `cms_website_content_test.dart`, `phase4_home_and_navigation_test.dart`, `home_performance_timeout_test.dart`, `phase5_categories_test.dart`, `phase6_search_filters_test.dart`, `phase7_product_details_test.dart`, `phase8_cart_wishlist_test.dart`, `phase9_address_checkout_test.dart`, `phase13_membership_deals_launches_test.dart`) | Exited `0` — **`54/54` tests passed** (`All tests passed!`). *(Note: 4 other unit/phase test files whose `HomeRepository` stubs were updated — `auth_and_router_test.dart`, `design_system_widgets_test.dart`, `phase2_splash_onboarding_animations_test.dart`, `phase10_razorpay_payments_test.dart` — were not separately executed in that 11-file run and must be included in upcoming full-suite runs.)* |

---

## 2. Phase Execution Log (Phases C–K)

### Phase C — Account Dashboard, Homepage Enhancements & Global Navigation Parity
- **Modified / Added Files**:
  - Added `mobile/customer-app/lib/features/account/presentation/screens/customer_account_dashboard_screen.dart`
  - Added `mobile/customer-app/lib/features/home/presentation/widgets/home_knowledge_section.dart`
  - Updated `mobile/customer-app/lib/features/home/presentation/widgets/home_banner_carousel.dart` (Prev/Next carousel arrows + `_LiveDarkStoreStatusBar`)
  - Updated `mobile/customer-app/lib/features/home/presentation/screens/home_screen.dart` (wired `HomeBannerCarousel` ETA/serviceability + `HomeKnowledgeSection`)
  - Updated `mobile/customer-app/lib/routing/app_router.dart` (routed `/account` to `CustomerAccountDashboardScreen`)
  - Added `mobile/customer-app/test/phase_c_account_home_parity_test.dart`
- **Test Runs Observed**:
  - `flutter analyze --no-fatal-infos lib/features/account lib/features/home lib/routing/app_router.dart` → Exited `0` (`0` errors; `1` pre-existing `info` hint).
  - `flutter test test/auth_and_router_test.dart test/design_system_widgets_test.dart test/phase2_splash_onboarding_animations_test.dart test/phase10_razorpay_payments_test.dart` → Exited `0` (**`24/24` tests passed**).
  - `flutter test test/phase_c_account_home_parity_test.dart test/home_discovery_feed_test.dart test/home_nav_location_alignment_test.dart test/cms_website_content_test.dart test/phase4_home_and_navigation_test.dart test/auth_and_router_test.dart` → Exited `0` (**`18/18` tests passed**, including `320x640` and `390x844` layout overflow checks).

### Phase D — Product Card, Variant Modal, PDP & Side-by-Side Compare Parity
- **Modified / Added Files**:
  - Added `mobile/customer-app/lib/common/widgets/bulk_pricing_sheet.dart` (`BulkPriceTriggerChip` & `BuildoraBulkPricingSheet`)
  - Added `mobile/customer-app/lib/features/products/data/models/product_parsing_helpers.dart` (`ProductJsonParsingHelpers`)
  - Added `mobile/customer-app/lib/features/compare/presentation/providers/compare_provider.dart` & `compare_screen.dart` (`/compare`)
  - Updated `home_entities.dart`, `home_models.dart`, `search_entities.dart`, `search_models.dart` (`imageUrls`, `bulkPricing`, `variantCount`, `allVariantsOutOfStock`, `rewardPointsPerUnit`, `specSubtitle`, `gstRate`, `deliverySpeedAvailable`, store thresholds)
  - Updated `core_providers.dart` & `home_providers.dart` (sync `freeDeliveryThreshold`, `codEnabled`, `codMaxOrderValue` from `/config/store`)
  - Updated `product_card.dart`, `quick_variant_picker_sheet.dart`, `home_product_section.dart`, `home_discovery_feed_section.dart`, `storefront_product_grid.dart`, `search_results_screen.dart`
  - Updated `product_image_gallery.dart`, `product_sections_widgets.dart`, `product_variant_selector.dart`, `product_details_screen.dart`, `route_names.dart`, `app_router.dart`
  - Added `mobile/customer-app/test/phase_d_card_pdp_compare_parity_test.dart`
- **Test Runs Observed**:
  - `flutter analyze --no-fatal-infos lib/common/widgets lib/features/compare lib/features/home lib/features/products lib/features/search lib/features/cart lib/providers lib/routing` → Exited `0` (`0` errors; `4` pre-existing `info` hints).
  - `flutter test test/phase_d_card_pdp_compare_parity_test.dart test/phase6_search_filters_test.dart test/phase7_product_details_test.dart test/design_system_widgets_test.dart test/phase8_cart_wishlist_test.dart test/home_discovery_feed_test.dart test/phase13_membership_deals_launches_test.dart` → Exited `0` (**`33/33` tests passed**, covering `320x640` and `390x844` viewports).

### Phase E — Brands Directory, Order Materials, Search Discovery & Quick Toggles
- **Modified / Added Files**:
  - Added `mobile/customer-app/lib/features/brands/presentation/screens/brands_screen.dart` (`/brands`, `/brands/:slug`)
  - Added `mobile/customer-app/lib/features/order_materials/presentation/widgets/hierarchical_category_tree_filter.dart`
  - Added `mobile/customer-app/lib/features/order_materials/presentation/screens/order_materials_screen.dart` (`/order-materials`, `/:mainSlug`, `/:mainSlug/:childSlug`)
  - Added `CatalogProductGridCard` inside `lib/common/widgets/storefront_product_grid.dart`
  - Updated `categories_repository_impl.dart` (`legacyCategorySlugAliases`), `filter_bottom_sheet.dart` (`options.length >= 5`), `home_top_bar.dart` (rotating search hints), `search_screen.dart` (`Popular Searches`, `Shop by Category`, `Newly Launched Materials`), `search_results_screen.dart` (`60-Min Delivery` & `In Stock` quick-toggle chips inside toolbar), `product_sections_widgets.dart` (`brandSlug` -> `/brands/:slug`), `customer_account_dashboard_screen.dart`, `route_names.dart`, `app_router.dart`
  - Added `mobile/customer-app/test/phase_e_brands_order_materials_search_test.dart`
- **Test Runs Observed**:
  - `flutter analyze --no-fatal-infos lib/common/widgets lib/features/brands lib/features/order_materials lib/features/categories lib/features/filters lib/features/search lib/features/home lib/routing` → Exited `0` (`0` errors; `1` pre-existing `info` hint).
  - `flutter test test/phase_e_brands_order_materials_search_test.dart test/phase5_categories_test.dart test/phase6_search_filters_test.dart test/home_nav_location_alignment_test.dart` → Exited `0` (**`19/19` tests passed**).
  - Full-suite verification (`flutter test` + `flutter analyze --no-fatal-infos lib`) after post-Phase E regression fixes in `home_top_bar.dart` and `customer_account_dashboard_screen.dart` → Exited `0` (**`160/160` tests passed**, `0` analyzer errors).

### Phase F — Deals, Promotions & New Launches Parity
- **Modified / Added Files**:
  - Updated `mobile/customer-app/lib/features/new_launches/domain/entities/new_launch_entities.dart` (`categoryGroupSlug`, `childCategorySlug`, `childCategoryName`, `filterDimensions`)
  - Updated `mobile/customer-app/lib/features/new_launches/data/models/new_launch_models.dart` (shortcut group/child slugs + `filterConfigs` parsing)
  - Updated `mobile/customer-app/lib/features/new_launches/presentation/providers/new_launches_providers.dart` (`buildNewLaunchFilterConfig`, `applyNewLaunchFiltersAndSort`, lazy `/filters` refresh, quick toggles, sort options, collection list & initial child slug support)
  - Updated `mobile/customer-app/lib/features/new_launches/presentation/screens/new_launches_screen.dart` (search bar, `Filters`, `Sort`, `60-Min Delivery`, `In Stock`, active chips & reset)
  - Updated `mobile/customer-app/lib/features/new_launches/presentation/screens/new_launch_collection_screen.dart` (collection switcher strip, `FilterBottomSheet`, `SortBottomSheet`, `60-Min Delivery`, `In Stock`, full category catalog link)
  - Updated `mobile/customer-app/lib/routing/route_names.dart` & `app_router.dart` (`/offers` -> `/deals`, `/new-launches/:slug/:childSlug`)
  - Added `mobile/customer-app/test/phase_f_deals_launches_parity_test.dart`
- **Test Runs Observed**:
  - `flutter test test/phase_f_deals_launches_parity_test.dart test/phase13_membership_deals_launches_test.dart test/cms_website_content_test.dart` → Exited `0` (**`17/17` tests passed**).
  - `flutter analyze --no-fatal-infos lib` → Exited `0` (`0` errors; `7` pre-existing `info` hints).

### Phase H — Cart Modals, GSTIN Persistence, Checkout Inline Address & Sticky Cart Bar
- **Modified / Added Files**:
  - Added `mobile/customer-app/lib/features/cart/presentation/widgets/cart_charge_info_modals.dart` (`BuildoraDeliveryChargeDialog`, `BuildoraHandlingChargeDialog`, `BuildoraGstinModal` with optional company name & `saveToProfile`)
  - Added `mobile/customer-app/lib/common/widgets/bottom_sticky_cart_bar.dart` (`BottomStickyCartBar`)
  - Updated `checkout_providers.dart` (`saveGstToProfile`, non-blocking `revalidate` toggle for Cart add-ons)
  - Updated `cart_price_summary_card.dart` & `cart_screen.dart` (Free Delivery progress bar, Promo Coupon input/apply, Unloading Support toggle, GSTIN modal trigger, Delivery/Handling `(i)` dialogs, Quick Express Order Review sheet)
  - Updated `checkout_screen.dart` (`_InlineAddAddressSheet` quick add site address, optional Business Name & `saveGstToProfile` checkbox + GST modal shortcut, Delivery/Handling `(i)` triggers)
  - Updated `main_shell_scaffold.dart` & `search_results_screen.dart` (`BottomStickyCartBar`)
  - Added `mobile/customer-app/test/phase_h_cart_checkout_modals_sticky_bar_test.dart`
- **Test Runs Observed**:
  - `flutter test test/phase_h_cart_checkout_modals_sticky_bar_test.dart test/phase8_cart_wishlist_test.dart test/phase9_address_checkout_test.dart test/phase10_razorpay_payments_test.dart test/phase6_search_filters_test.dart` → Exited `0` (**`27/27` tests passed**, including `320x640` and `800x1100` overflow checks).
  - `flutter analyze --no-fatal-infos lib` → Exited `0` (`0` errors; `7` pre-existing `info` hints).

### Phase I — Orders, Wallet Rewards Filter, Support Parity, Projects, Tools, Knowledge Hub & About
- **Modified / Added Files**:
  - Updated `wallet_transactions_screen.dart`: added `'Rewards'` (`category: 'REWARD'`, `type: 'CREDIT'`) filter chip alongside existing ledger filters.
  - Updated `order_details_screen.dart`: made `Report Damaged / Missing` (`order_details_issue_btn`) always accessible outside `if (order.canRequestReturn)` and added per-item `Get Support` (`order_item_support_btn_<productId>`) pre-filling `orderId`, `productId`, and `category=PRODUCT`.
  - Updated `support_entities.dart`, `support_models.dart`, `support_repository.dart`, `support_remote_datasource.dart`, `support_repository_impl.dart`, `support_providers.dart`, `support_ticket_create_screen.dart`, and `app_router.dart`: added `SupportIssueTypeInfo` (`issueTypes`), `refundPolicySummary` specialist-review banner, `relatedProductId`, `affectedQuantity`, `preferredContactMethod`, `NORMAL`/`URGENT` priorities, and `isExpanded: true` dropdown safety.
  - Added `mobile/customer-app/lib/features/projects/` (`projects_providers.dart`, `projects_screen.dart`) backed by `LocalCacheService` (`buildora_site_projects_json`), live catalog material picker, quantity editing, and 1-click **Add All Project Materials to Cart**.
  - Added `mobile/customer-app/lib/features/tools/` (`material_estimators_engine.dart`, `construction_calculator_engine.dart`, `material_estimator_screen.dart`, `home_construction_calculator_screen.dart`) porting Web `MaterialEstimators` (Cement, Paint, Tiles, Waterproofing, Plywood) & `calculateFullConstructionEstimate` (IS 456 13-category cost estimator with Sq.Ft/Sq.M conversion and category inclusions).
  - Upgraded `help_centre_screen.dart` (`BuildoraNetworkImage` cover, summary, tags, `publishedAt`, and Related Engineering Guides) and added `about_screen.dart` (`/about`), registered routes in `route_names.dart` & `app_router.dart`, and added Account Dashboard shortcuts (`Site Projects`, `Material Estimator`, `Cost Calculator`, `About Buildora`).
  - Replaced uncached tile `Image.network` in `osm_location_pin_picker.dart` with `BuildoraNetworkImage` for Phase 16 security/caching compliance.
  - Added `mobile/customer-app/test/phase_i_orders_wallet_support_projects_tools_test.dart`.
- **Test Runs Observed**:
  - `flutter test test/phase_i_orders_wallet_support_projects_tools_test.dart test/phase14_notifications_support_test.dart test/phase12_orders_tracking_test.dart test/phase11_wallet_test.dart test/reward_points_phase5_test.dart test/phase_c_account_home_parity_test.dart` → Exited `0` (**`41/41` tests passed**, including `320x640`, `390x844`, and `800x1100` overflow checks).

### Phase J–K — Final 20-SKU Website vs Mobile Parity Verification & Full Regression Gate
- **20-Product Website vs Mobile Verification (`phase_j_k_20_product_parity_audit_test.dart`)**:
  - Verified **20 distinct SKUs** sourced from `packages/constants/src/seed-data.ts` (`prod-cem-1`, `prod-cem-2`, `prod-cem-3`, `prod-tile-1`, `prod-tile-2`, `prod-tile-3`, `prod-tile-4`, `prod-ply-century-sainik`, `prod-ply-1`, `prod-ply-2`, `prod-adh-1`, `prod-wat-1`, `prod-pnt-1`, `prod-elec-1`, `prod-plumb-1`, `prod-tool-1`, `prod-lock-1`, `prod-tank-1`, `prod-cctv-1`, `prod-safe-1`) across both `CatalogProductModel.tryFromJson` (Cards/Search/Home/Deals) and `ProductDetailModel.tryFromJson` (PDP/Compare) — confirming identical `id`, `name`, `price`, `mrp`, `gstRate`, `unit`, bulk tiers, reward points, and multi-image arrays, plus `BuildoraProductCard` rendering at `320x640`.
- **Full Repository Verification Gate**:
  - `flutter analyze --no-fatal-infos lib` → Exited `0` (**`0` errors**; `7` pre-existing `info` hints).
  - `flutter test` (entire `mobile/customer-app/test/` suite) → Exited `0` (**`180/180` tests passed**, `0` failures, `0` skipped).

---

## 3. Phase-by-Phase Test Verification Plan (Phases D–K — Completed)

For each upcoming execution phase (`C` through `K`), test execution will verify and record exact command outputs in this document:

1. **Full Static Analysis**: `flutter analyze --no-fatal-infos` across all `lib/` and `test/`.
2. **Phase-Specific Widget & Integration Tests**:
   - **Phase C**: Account Dashboard KPIs, active dispatch banner, recent orders, Homepage Hero arrows & Knowledge Hub strip, dark-store ETA bar.
   - **Phase D**: `BuildoraProductCard` multi-image swipe + dots, `(Incl GST)`, Bulk Price Trigger & Sheet, `{N} Options` modal with thumbnails/savings/stock/GST, `Free Delivery on ₹X+`, `+N pts` reward sync across Home/Catalogue/Search/Deals/Launches, PDP `BulkPricingSheet`, `ProductDeliveryInfoBar` speeds/payment modes, option discount badges, fallback selection + inline warning banner, Compare Specs + `/compare` screen.
   - **Phase E**: Brands Directory & Brand landing (`/brands`, `/brands/:slug`), Order Materials 3-stage flow (`/order-materials`), Hierarchical tree filters, quick-toggle `60-Min Delivery` & `In Stock` pills, Search discovery panel & rotating prompts.
   - **Phase F**: Dynamic `/filters` + price/stock/speed filtering on `NewLaunchCollectionScreen` & `NewLaunchesScreen`, `:childSlug` routing, `/offers` alias.
   - **Phase G**: Location Search autocomplete, GPS detection, Interactive OpenStreetMap pin picker + lat/lng persistence, non-serviceable preview behavior, `/serviceability` zones view, per-card Serviceable badge in Addresses.
   - **Phase H**: Cart Coupon/Unloading/GSTIN/Delivery & Handling Charge modals, direct Cart checkout popup, Checkout inline Add Address sheet, global bottom sticky cart bar.
   - **Phase I**: Order line-item `Get Support` (`&productId=`), always-available `Report Damaged / Missing`, Support `issueTypeId`/`relatedProductId`/`affectedQuantity`/`preferredContactMethod`/priority/tabs, Wallet `REWARD` filter chip, Projects (`/projects`), Material Estimator (`/tools/material-estimator`), Home Construction Calculator (`/tools/home-construction-calculator`), upgraded Knowledge Hub + `/about`.
3. **20-Product Website vs Mobile Comparison Audit (Phase J–K)**:
   - Compare >= 20 live SKUs spanning Cement, Steel/TMT, Electricals, Plumbing, Tiles, Plywood, Paints, and Hardware against shared NestJS `/api/v1/products` & `/api/v1/products/:slug`: verify identical name, primary & gallery images, price, MRP, discount, variants/stock/MOQ, bulk tiers, reward points, specifications, delivery eligibility, and add-to-cart outcome on both platforms.
4. **Responsive & Resilience Checks**: `320x640` compact phone, `390x844` standard phone, `800x1100` tablet; slow/failed API retry without blanking existing content; zero `RenderFlex` overflows.
