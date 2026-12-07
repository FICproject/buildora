# BUILDORA 60 — Customer Website vs Customer Mobile Feature Parity Matrix (Phase 0 Audit)

> **Status Legend (Strict)**:
> - **`MATCHED`**: Same backend data, fields, validations, business rules, and actions verified working on both Website and Mobile.
> - **`PARTIALLY MATCHED`**: Screen or feature exists on Mobile, but specific Website fields, actions, validations, routes, or parity behaviors are missing or diverge.
> - **`MISSING`**: Existing Customer Website page, component, modal, or workflow does not exist on Mobile.
> - **`BROKEN`**: Present on Mobile but fails Website business rules or throws errors under valid Website scenarios.
> - **`NOT APPLICABLE`**: Platform-specific or non-backed mock web behavior intentionally different on native mobile (documented with reason).

---

## 1. Global Chrome, Header, Footer & Navigation

| Feature / Module | Customer Website (`apps/customer-web/src`) | Customer Mobile (`mobile/customer-app/lib`) | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Brand Header & Location Trigger** | `Header.tsx` (`BUILDORA 60`, ETA `60 mins` / `Check Serviceability`, `label - locality, pincode`) | `HomeTopAppBar` (`home_top_bar.dart`: `BuildoraLogo`, `city • pincode` + live ETA pill `home_location_eta_badge`, cold-start persistence) | **MATCHED** | Full ETA pill display & cold-start location persistence completed in Phase G. |
| **Header Wishlist & Wallet Balance Pills** | Header Wishlist badge + `₹balance` Wallet pill + Notifications popover + Cart badge | Bottom tabs (`Home`, `Categories`, `Wishlist`, `Orders`, `Account`) + Cart/Notification/Account icons in Top Bar | **MATCHED** | Adapted cleanly to mobile 5-tab bar without overcrowding Top Bar (`Wallet` accessible in Account; Wishlist is bottom tab). |
| **Dynamic Department Mega-Menu** | `Header.tsx` Row 2 (`visibleDesktopNavigation` polling `/taxonomy` 15s + realtime socket + 2-panel hover menu + mobile drawer) | `QuickCategoryStrip` (`Home`) + `CategoriesScreen` (`Categories` tab) | **PARTIALLY MATCHED** | Mobile relies on static taxonomy cache (5m TTL) with no WebSocket `taxonomy` auto-invalidation on listing/category pages. |
| **CMS Announcement Ticker** | `AnnouncementTicker.tsx` marquee scrolling active published announcements | `HomeAnnouncementBar` dismissible card with manual cycle arrows (`dismissAnnouncement`) | **MATCHED** | Both filter out draft/unpublished/expired announcements cleanly via `/config/store`. |
| **Homepage Footer / Trust Strip** | `Footer.tsx` (4 trust badges, store contact, newsletter UI, 4 link columns, payment modes) | Replaced on Homepage with `HomeDiscoveryFeed` per explicit user direction (`BUILDORA 60 • Build Smart. Deliver Fast.` card removed) | **NOT APPLICABLE** | Explicitly removed from Mobile Homepage Bottom per prior user instruction; Support Desk & Full Catalogue remain accessible in Account & Categories. |
| **Global Cart Drawer & Sticky Bar** | `CartDrawer.tsx` (free-shipping progress bar `₹1,000`) & `BottomStickyCartBar.tsx` | `BottomStickyCartBar` (`bottom_sticky_cart_bar.dart` wired in `MainShellScaffold` browsing tabs & `SearchResultsScreen`) + Free Delivery Progress Banner in `CartScreen` | **MATCHED** | Persistent item/price bar with `Go to Cart` CTA & Free Delivery progress completed in Phase H. |
| **Product Compare Store & Page** | `useCompareStore.ts` + `ComparePage.tsx` (`/compare`, up to 4 items) | `compareProvider` + `CompareScreen` (`/compare`, up to 4 items, dynamic specs diff, Add to Cart) | **MATCHED** | Side-by-side comparison table & PDP `Compare Specs` flow complete in Phase D. |

---

## 2. Homepage Sections (`HomePage.tsx` vs `HomeScreen`)

| Section | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Hero Carousel** | `HeroCarousel.tsx` (slides + Left headline + 3 Tool CTAs + bottom dark-store/warehouse/ETA pill + arrows) | `HomeBannerCarousel` (`PageView` + prev/next arrows + live dark-store ETA status bar + shimmer/error/retry) | **PARTIALLY MATCHED** | Hero arrows and Live Dark Store Network ETA bar implemented in Phase C; left hero tool CTAs (`Order Materials`, `Material Estimator`, `Home Construction Calculator`) still pending Phases E/I. |
| **Deal of the Day** | `HomePage.tsx` L128 & L198 (`isDealOfTheDay \|\| discount >= 10` + hardcoded timer) | `HomeDealOfTheDaySection` (real backend `dealStartDate`/`dealEndDate` timer, positioned above Explore Categories, hides when empty/expired) | **MATCHED (Mobile more accurate)** | Mobile avoids Web's hardcoded `08:42:19` fallback timer and hides empty/expired deals cleanly. |
| **Explore Categories** | `ExploreCategoriesSection` (`selectExploreCategoriesFromTaxonomy`, up to 24, shimmer/error/empty) | `ExploreCategoriesSection` (responsive 2–4 col grid, shimmer/error/empty) | **MATCHED** | Same `/taxonomy` source, 24-card limit, and states. |
| **Newly Launched Materials** | `HomePage.tsx` (`products.slice(4, 8)` -> `/products?sort=newest`) | `NewLaunchesSection` (live collections chips + `/new-launches` -> `RouteNames.newLaunches`) | **MATCHED (Mobile richer)** | Mobile renders actual Admin-published New Launch collections; Web Home slices `products.slice(4, 8)`. |
| **Best Sellers** | `"Best Sellers"` heading (no subtitle, `isBestSeller` filter, `View All ->`) | `"Best Sellers"` heading (`subtitle: null`, `isBestSeller` filter, `View All`) | **MATCHED** | Aligned across Web and Mobile. |
| **Category Spotlights & Calculator Promos** | Hardcoded `cement-concrete` & `wires-mcb-distribution-boards` grids + Calculator/Estimator promos | Omitted (uses `Featured Products`, `Deals & Site Savings`, & `HomeDiscoveryFeed` instead) | **MISSING** | Missing Home Construction Calculator & Material Estimator promos (pending Phase G/tools implementation). |
| **Knowledge Hub Home Preview & Testimonials** | Top 3 articles from `/knowledge-hub` + 3 testimonial cards | `HomeKnowledgeSection` (`home_knowledge_section.dart` horizontal 3-article preview linking to `/support/guides/:slug`) | **PARTIALLY MATCHED** | Knowledge Hub Home preview implemented in Phase C; customer testimonial cards remain omitted for compact mobile scroll height. |
| **Continuous Discovery Product Feed** | Absent on Web Home | `HomeDiscoveryFeedSliverGrid` (seeded backend shuffle, deduplicated pagination, end message) | **MATCHED (Mobile-enhanced)** | Implemented per explicit user specification. |

---

## 3. Product Card (`ProductCard.tsx` vs `BuildoraProductCard`)

| Field / Action | Website (`ProductCard.tsx`) | Mobile (`BuildoraProductCard` & callers) | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Multi-Image Carousel & Dots** | Swipe + prev/next arrows + dots indicator (`images.length > 1`) | `PageView` swipe carousel + bottom dot indicators (`imageUrls.length > 1`) parsed in both `HomeProductModel` & `CatalogProductModel` | **MATCHED** | Full swipeable image gallery on product cards across Home, Search, Related & Grids. |
| **Discount Badge** | Top-left `Save {discount}%` | Top-left `{discount}% OFF` (orange) | **MATCHED** | Equivalent discount calculation when MRP > Price. |
| **Price, MRP & `(Incl GST)` Label** | Price, strikethrough MRP, `(Incl GST)` | Price, strikethrough MRP, compact `(Incl GST)` indicator | **MATCHED** | Synchronized across `BuildoraProductCard`. |
| **Bulk Price Link & Modal** | `BulkPriceTrigger` (`Bulk price ₹X >`) -> `BulkPricingModal` | `BulkPriceTriggerChip` (`Bulk price ₹X ›`) -> `BuildoraBulkPricingSheet` backed by shared `ProductJsonParsingHelpers` | **MATCHED** | Sorted volume slabs with `BEST VALUE` highlight available directly from cards & PDP. |
| **Cashback / Reward Points** | Hardcoded `Assured 1% cashback` badge on card | Real `rewardPointsPerUnit` parsed on both `HomeProductModel` and `CatalogProductModel` (`+N pts`) | **MATCHED (Mobile more accurate)** | Shows verified product reward points across Home, Catalog, Search & Related cards. |
| **Free Delivery Threshold Text** | `Free Delivery on ₹{freeThreshold}+` | `Free Delivery on ₹{freeThreshold}+` sourced dynamically from `/config/store` via `appShellProvider` | **MATCHED** | Live Admin `freeShippingThreshold` rendered on Home, Search, Grids & Related cards. |
| **Specification Subtitle (`Grade`, `Dimensions`, `Thickness`, `Standard`)** | Extracted first spec key falling back to `unit` | Extracted via `ProductJsonParsingHelpers.extractSpecSubtitle` (`Grade`, `Tile Dimensions`, `Thickness`, `Standard`) | **MATCHED** | Appended cleanly on product card subtitle line. |
| **Multi-Variant `{N} Options` Modal & Out-of-Stock Check** | `{variants.length} Options` + cart badge -> `VariantSelectionModal` (thumbnail, Save ₹, unit stock, GST footer); checks all-variants OOS | `{variantCount} Options` CTA + `allVariantsOutOfStock` check; `QuickVariantPickerSheet` with thumbnail, `Save ₹X`, stock count & `{gst}% GST • 60-Min Site Delivery` footer | **MATCHED** | Full modal & variant out-of-stock parity implemented in Phase D. |
| **Wishlist, Add, Quantity Stepper, Ratings** | Heart (with `AuthModal` replay), `Add`, `QuantityControl` | `AnimatedWishlistButton` (`/login` redirect), `ADD TO CART`, `CartQuantitySelector` (MOQ & maxOrderQty enforced), consistent rating pills | **MATCHED** | Cards across Home, Grids, Search & Related materials align cleanly. |

---

## 4. Product Details Page (`ProductDetailPage.tsx` vs `ProductDetailsScreen`)

| Feature / Section | Website PDP | Mobile PDP | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Gallery, Lightbox Zoom, Arrows, Trust Badges** | Gallery + zoom + lightbox modal + thumbnails + **2 Trust Badges (`Brand Certified`, `Instant GST ITC`)** + wishlist on image + prev/next arrows | Swipe `PageView` + `InteractiveViewer` zoom modal + thumbnails + 2 Trust Guarantee Chips (`Brand Certified Fresh Stock`, `Instant B2B GST ITC Invoicing`) | **MATCHED** | Complete visual & trust parity achieved in Phase D. |
| **`ProductDeliveryInfoBar` (Above Title)** | Free Delivery on ₹X+ threshold + **5 delivery speed labels** (`ASAP_60`/`EXPRESS_90`/`SCHEDULED`/`NEXT_DAY`/`STANDARD`) + **Payment Eligibility (`Pay on Delivery` / `Online Payment`)** | `pdp_delivery_info_bar` (Free Delivery on ₹X+ threshold, 5-speed ETA helper, `Pay on Delivery` / `Online Payment (UPI / Card)` using `/config/store` COD rules) + location change & vendor block | **MATCHED** | 100% parity with Website `ProductDeliveryInfoBar.tsx`. |
| **Pricing, GST, Reward Points Banner** | MRP, Price, `% OFF`, `Incl GST Shipping calculated at checkout.`, Reward Points banner | MRP, Price, `% OFF`, `Incl. of GST • Per unit`, Reward Points banner | **MATCHED** | Reward points calculation (`qty * perUnit`) matches identically. |
| **Bulk Pricing Tiers Modal** | `BulkPriceTrigger` (`Bulk price ₹X >`) -> `BulkPricingModal` | `BulkPriceTriggerChip` -> `BuildoraBulkPricingSheet` + live `Bulk Discount Applied` banner when cart qty qualifies | **MATCHED** | Complete Phase D parity. |
| **Attribute & Variant Selectors (`cards`, `pills`, `color_swatches`, `dropdown`, `radio`)** | All 5 types + `{discount}% OFF` badge on cards + fallback clickable unavailable pills + inline warning banner | All 5 types + `{discount}% OFF` badges + fallback switching on multi-attribute combinable pairs + inline warning banner (`pdp_variant_warning_banner`) | **MATCHED** | Matches Web fallback switching while locking truly unavailable global variants. |
| **Inline CTA, Bulk Discount Notice, MOQ Note, Compare Specs** | Inline + sticky CTA, Bulk discount applied notice, MOQ note, Max Stock alert, **`Compare Specs`** button (`/compare`) | Sticky bar + live Bulk Discount Applied banner, MOQ badge, Max Stock Reached alert, **`Compare Specs`** button -> `/compare` | **MATCHED** | Full Phase D parity. |
| **Accordions & Policy Navigation** | Highlights, Rich Description + 2-col Applications, Specs, FAQs (1st expanded), Return Policy + **`Go to My Orders ->`** link | Same sections + **`Go to My Orders →`** action in `ProductReturnPolicySection` | **MATCHED** | Full return policy & order navigation parity. |
| **Related Products** | Up to 4 items grid + **`View All ->`** link (`/categories/:slug`) | Horizontal carousel (up to 8) + **`View All →`** link (`/categories/:slug`) | **MATCHED** | Full related products parity. |
| **Live Catalog Synchronization** | `buildora:realtime:catalog` + `BroadcastChannel` + focus | Manual refresh + location change listener only | **PARTIALLY MATCHED** | Subscribe PDP controller to catalog/product socket events when active. |

---

## 5. Categories, Subcategories, Procurement & Brands

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Main & Child Categories Directory** | `Header` mega-menu, `HomePage`, `CategoryPage` | `CategoriesScreen` (`MainCategoryRail` + child grid) & `CategoryDetailScreen` | **MATCHED** | Backed by identical `/taxonomy` & `/categories/:slug`. |
| **Category Page Product Listing + Legacy Aliases** | `/categories/:slug/:subcategorySlug` shows product grid immediately + child filter pills + `LEGACY_CATEGORY_SLUG_ALIASES` | `/categories/:slug` & `/categories/:slug/:childSlug` with `legacyCategorySlugAliases` normalized in `CategoriesRepositoryImpl` | **PARTIALLY MATCHED** | Legacy alias normalization & `:childSlug` routing complete in Phase E; category landing preserves child cards + direct `View Products` drill-in cleanly. |
| **Quick Order Materials 3-Stage Flow** | `/order-materials` (`Popular Shortcuts`, `Recently Visited Categories/Materials`, `Quick Reorder Past Orders`, `HierarchicalCategoryFilter` multi-child tree) | `OrderMaterialsScreen` (`/order-materials`, `/:mainSlug`, `/:mainSlug/:childSlug`, Popular shortcuts, persisted Recently Visited Categories, Quick Reorder, `HierarchicalCategoryTreeFilter`) | **MATCHED** | Full 3-stage contractor procurement flow completed in Phase E. |
| **Brands Directory & Brand Pages** | `/brands` & `/brands/:slug` (`BrandsPage.tsx`, `GET /brands`) | `BrandsScreen` (`/brands` & `/brands/:slug`, `brandsRepositoryProvider` wired to `ApiEndpoints.brands`, `CatalogProductGridCard`) | **MATCHED** | Authorized Manufacturer Directory, Brand Showcase & PDP brand links complete in Phase E. |

---

## 6. Search, Dynamic Filters & Sorting

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Search Suggestions & Recent Searches** | `SmartSearchBar`: rotating placeholders, **Popular Searches**, **Shop by Category**, **Newly Launched Materials**, client suggestions | `HomeSearchHeader` rotating placeholders + `SearchScreen` backend `GET /search`, Recent Searches + **Popular Searches**, **Shop by Category**, **Newly Launched Materials** | **MATCHED** | Full rotating prompt & pre-typing discovery parity achieved in Phase E. |
| **Category / Attribute Filters (`GET /filters`)** | `CategoryHorizontalFilterBar`: quick pills (`60-Min Delivery`, `In Stock`), instant apply, search inside any dimension (`options > 0`), `CATEGORY_FILTER_CONFIGS` fallback, decimal From/To price | `SearchResultsScreen` inline `60-Min Delivery` & `In Stock` quick-toggle chips + `FilterBottomSheet` (`options >= 5` search, decimal/slider price, `SINGLE`/`MULTI`) | **MATCHED** | Full quick-toggle pills & option search parity completed in Phase E. |
| **Sorting Options** | `OrderMaterialsPage`: 6 options (`relevance`, `price_asc`, `price_desc`, `rating`, `discount`, `latest`); `CategoryPage` also computes `speed` | `SortBottomSheet`: exact 6 backend options (`relevance`, `price_asc`, `price_desc`, `rating`, `discount`, `latest`) | **MATCHED** | Full backend sort alignment (`OrderMaterialsPage` parity; add `speed` if surfaced on Web UI). |

---

## 7. Deals, Offers & New Launches

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Deals Hub (`/deals`)** | Coupons (copy) + discounted products grid (omits promotions UI & `/deals/:idOrCode`) | `DealsScreen` + `OfferDetailScreen` (`/deals/:idOrCode`, promotions, coupons, `POST /offers/validate`, eligibility reasons, discounted grid) | **MATCHED (Mobile ahead)** | Mobile covers 100% of Web `/deals` plus active `promotions` & validation. |
| **New Launches Hub (`/new-launches`)** | `/new-launches/:collectionSlug/:childSlug` with search, collection grid, mapped category shortcuts, full `CategoryHorizontalFilterBar` + 24/page pagination | `NewLaunchesScreen` (`/new-launches`) & `NewLaunchCollectionScreen` (`/new-launches/:slug` & `/:childSlug` + `/offers` redirect, search, `SortBottomSheet`, `FilterBottomSheet` multi-dimension/price/stock/60-min, quick pills, collection switcher, full-catalog link, pagination) | **MATCHED** | Full search, multi-dimension `/filters`, sorting, quick pills, collection switcher & child route parity completed in Phase F. |

---

## 8. Delivery Location & Product Availability

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Saved Addresses + Pincode Modal + Sync** | `LocationModal` (`SELECT_ADDRESS` -> `SEARCH_LOCATION` -> `LOCATION_DETAILS`) synced across Header, PDP, Checkout | `_LocationSelectorSheet` (saved addresses radio + Bengaluru landmark/area autocomplete + GPS zone + interactive `OsmLocationPinPickerSheet` + pincode/city verification + `/serviceability` link) persisted in `LocalCacheService` | **MATCHED** | Area autocomplete, interactive OpenStreetMap pin picker & full cold-start metadata persistence completed in Phase G. |
| **Address Book (`/addresses`)** | Add, Set Default, `"Deliver to this site"`, Delete + per-card Serviceable badge (`AddressesPage`) | View, Add, **Edit**, Delete, Set Default, Select Delivery Site + `OsmLocationPinPickerSheet` `latitude`/`longitude` capture + per-card `SERVICEABLE` & `MAP PIN SAVED` badges | **MATCHED** | Per-card Serviceable badge & map coordinate capture completed in Phase G. |
| **Unserviceable Pincode UX & `/serviceability` Info** | Allows viewing unserviceable pincode (`Check Serviceability` / `Delivery time calculated at checkout`) + `/serviceability` Policy page (`GET /serviceability/bengaluru-zones`) | Dedicated `ServiceabilityZonesScreen` (`/serviceability`) backed by `/serviceability/bengaluru-zones` + live pincode lookup & validation guard in `_LocationSelectorSheet` | **MATCHED** | Interactive `/serviceability` hubs & pincode checker screen implemented in Phase G while preserving mobile invalid-pincode rejection guard. |

---

## 9. Cart, Checkout & Razorpay Payment

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **Cart Line Items, Qty Stepper & Bulk Pricing** | `CartPage` (2-col, ETA banner, reward pts badge, coupons, **unloading toggle**, **GSTIN modal trigger**, **Bill Details Delivery/Handling charge modals**, **direct `CheckoutPaymentModal`**) | `CartScreen` (vendor-grouped items, Free Delivery progress, Promo Coupon input/apply, Site Unloading toggle, GSTIN Modal trigger, Delivery/Handling Charge info modals, Quick Express Order Review sheet, `CartPriceSummaryCard`, `Proceed to Checkout`) | **MATCHED** | Full coupon, unloading, GSTIN, fee modal, and quick express checkout parity completed in Phase H. |
| **Checkout Flow, Inline Address & GSTIN Persistence** | `CheckoutPage` (inline Add Address form, **explicit `saveGstToProfile` toggle**, COD/Razorpay) | `CheckoutScreen` (Delivery Speed selector, Buildora Cash Wallet toggle, Inline Add Site Address bottom sheet, `BuildoraGstinModal` + `saveGstToProfile` checkbox & optional Company Name, Delivery/Handling Charge `(i)` modals) + `/payment` | **MATCHED** | Full inline Add Address, `saveGstToProfile`, optional company name & charge info modal parity completed in Phase H. |
| **Razorpay Payment, Verification & Reconciliation** | `razorpay.ts` web SDK + `/order`, `/verify`, `/fail`, `/reconcile/:orderId` | Native Razorpay SDK (`PaymentScreen`) + preferred method chips + `/payments/order/:orderId` history | **MATCHED (Mobile richer)** | Authoritative server pricing, verification, failure release & reconciliation intact. |

---

## 10. Authentication, Account, Orders, Wallet, Support & Tools

| Feature | Website | Mobile | Status | Verified Gap Summary |
|---|---|---|---|---|
| **OTP Auth & Route Protection** | `AuthModal` (in-page overlay + `pendingAction` replay) + `ProtectedRouteGate` | `LoginScreen` / `OtpVerificationScreen` / `RegistrationScreen` + `AppRouteGuards` (`/login?from=...`) | **PARTIALLY MATCHED** | Mobile full-screen route guard works across navigation, but lacks in-place action replay (e.g. tapping Wishlist on card returns to Home without toggling Wishlist automatically); `/wishlist` differs in guest gating. |
| **Account Dashboard (`/account`)** | `AccountDashboardPage` (4 live KPIs: Wallet, Orders, Dispatches, Wishlist; Active Dispatch banner; Recent Orders top 3; quick cards) | `CustomerAccountDashboardScreen` (`features/account/`: 4 live KPI cards, business GSTIN header, Active Dispatch GPS banner, Recent Material Orders top 3, Site Addresses/Support/Membership shortcuts, **Site Projects**, **Material Estimator**, **Cost Calculator**, **About Buildora** links, Sign Out) | **MATCHED** | Complete Account Dashboard & Tools navigation parity achieved across Phases C & I. |
| **Profile & Change Phone** | `ProfilePage` (Personal + GST) + `ChangePhoneNumberModal` | `CustomerProfileScreen` + `EditProfileScreen` + `Avatar Upload/Delete` + `ChangePhoneScreen` (+ audit logs) | **MATCHED (Mobile ahead)** | Full field & phone-change flow parity plus profile photo management. |
| **Security Page (`/account/security`)** | `SecurityPage` (local mock PIN / SMS toggle / active sessions) | `SettingsScreen` (theme, privacy notes: passwords/biometrics unused) | **NOT APPLICABLE** | Web `/account/security` is non-functional local mock state omitted from Web sidebar; real phone-change security exists in Mobile. |
| **My Orders, Order Details & Rewards Integration** | `OrdersPage`: Rewards per order, 3-day verification states, Invoice/Summary PDF, Cancel, Return, per-item **`Get Support` (`&productId=`)**, always-visible **`Report Damaged / Missing`** | `OrdersScreen` + `OrderDetailsScreen`: Rewards per order, 3-day verification states, Cancel Eligibility API, Return, PDFs, per-item **`Get Support`** (`&productId=...&category=PRODUCT`), always-visible **`Report Damaged / Missing`** | **MATCHED** | Per-item support pre-fill & universal issue reporting completed in Phase I. |
| **Live Order Tracking** | `OrderTrackingPage` (11 stages, OTP, driver location text) | `OrderTrackingScreen` (`DeliveryTrackingMap` OpenStreetMap, Socket.IO `LIVE`, 9-stage timeline + Event Log, Proof of Delivery, OTP) | **MATCHED (Mobile ahead)** | Mobile provides true interactive tracking map + live WebSocket updates. |
| **Buildora Wallet & Reward Credits** | `WalletPage` (Balance, Pending 3-Day Rewards, 5 filter tabs `ALL/CREDIT/DEBIT/REFUND/REWARD`, Top-Up modal) | `WalletScreen`, `WalletTopUpScreen`, `WalletTransactionsScreen` (includes **`Rewards`** `REWARD` filter chip alongside Top-Ups, Order Spend, Refunds, Pending, Failed; standalone Rewards page remains removed) | **MATCHED** | Dedicated `Rewards` ledger filter added in Phase I while keeping standalone Rewards page removed per project specification. |
| **Wishlist & Notifications** | `WishlistPage` & `NotificationsPage` | `WishlistScreen` (+ `Move to Cart`) & `NotificationsScreen` (+ Filters, Delete, Clear Read, Preferences, FCM) | **MATCHED (Mobile ahead)** | Full parity plus richer Mobile notification controls. |
| **Support Desk (`/support`)** | `SupportPage`: 7 status tabs + counts, `issueTypeId` sub-issues, `relatedProductId` + `affectedQuantity`, `preferredContactMethod`, priority `LOW/NORMAL/HIGH/URGENT`, `refundPolicyNotice` banner, attachments | `SupportHomeScreen`, `SupportTicketsScreen`, `SupportTicketCreateScreen` (**`issueTypeId`**, **`relatedProductId`**, **`affectedQuantity`**, **`preferredContactMethod`**, `LOW`/`NORMAL`/`HIGH`/`URGENT` priorities, `refundPolicySummary` banner, deep-link `?productId=`) | **MATCHED** | Full ticket form metadata, item shortage/damage linkage & refund review banner completed in Phase I. |
| **Project Shopping Lists (`/account/projects` & `/projects`)** | `ProjectsPage` (create project, budget/location/pincode, material manifest, **1-click Add All to Cart**) | `ProjectsScreen` (`/projects` & `/account/projects` redirect, `LocalCacheService` persistence, add/remove materials, **Add All Project Materials to Cart**) | **MATCHED** | Full BOQ site project management & 1-click cart push implemented in Phase I. |
| **Material Estimator (`/tools/material-estimator`)** | `MaterialEstimatorPage` (5 interactive estimators: Concrete, Paint, Tiles, Waterproofing, Plywood + 1-click Add to Cart) | `MaterialEstimatorScreen` (`/tools/material-estimator`, `MaterialEstimatorsEngine` matching `MaterialEstimators`, 5 calculators + catalog lookup Add to Cart) | **MATCHED** | All 5 construction estimators & Add to Cart workflow implemented in Phase I. |
| **Home Construction Calculator (`/tools/home-construction-calculator`)** | `HomeConstructionCalculatorPage` (IS 456 calculator, Sq.Ft/Sq.M, 13 categories, quality tiers & inclusions) | `HomeConstructionCalculatorScreen` (`/tools/home-construction-calculator`, `ConstructionCalculatorEngine` mirroring `calculateFullConstructionEstimate`, Sq.Ft/Sq.M toggle, 13-category breakdown & inclusions) | **MATCHED** | Core IS 456 estimation engine, unit toggle & 13-category overrides implemented in Phase I. |
| **Knowledge Hub (`/knowledge-hub`), About (`/about`), Serviceability (`/serviceability`)** | Dedicated `/knowledge-hub/:slug` (cover image, tags, date, related guides), `/about`, `/serviceability` map | `KnowledgeHubScreen` (cover `BuildoraNetworkImage`, tags, `publishedAt`, summary, Related Engineering Guides), `AboutScreen` (`/about`), `ServiceabilityZonesScreen` (`/serviceability`) | **MATCHED** | Knowledge Hub visual upgrade, `/about`, and `/serviceability` screens completed across Phases G & I. |
