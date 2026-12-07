# BUILDORA 60 — Customer Website Complete Feature Inventory (Phase 0 Audit)

> **Source of Truth**: `apps/customer-web/src`  
> **Companion Backend**: `services/backend/api/src`  
> **Date**: 2026-12-07

This document catalogues every customer-facing module, widget, workflow, store, validation rule, and real-time integration present in the existing BUILDORA 60 Customer Website.

---

## 1. Global App Shell, Layout & Realtime Engine

| Module / File | Capabilities |
|---|---|
| `apps/customer-web/src/layouts/RootLayout.tsx` | Wraps public/checkout/account layouts, mounts global modals (`AuthModal`, `LocationModal`, `BulkPricingModal`, `CartDrawer`), bottom sticky bar (`BottomStickyCartBar`), and `ScrollToTop`. |
| `apps/customer-web/src/layouts/PublicStoreLayout.tsx` | Renders `Header`, routed storefront `<Outlet />`, and `Footer`. |
| `apps/customer-web/src/layouts/CustomerAccountLayout.tsx` | Auth-gated shell for `/account/*`, `/orders/*`, `/projects/*`, `/support/*`; 8-item sidebar (`Overview`, `Profile`, `My Orders`, `Site Addresses`, `Buildora Wallet`, `Saved Materials`, `Support Desk`, `Sign Out`). Note: standalone Rewards menu/page is removed. |
| `apps/customer-web/src/layouts/CheckoutLayout.tsx` | Streamlined header/container shell for `/checkout`. |
| `apps/customer-web/src/services/realtime.ts` | WebSocket listener subscribing to catalog, store config, announcements/CMS, serviceability (`serviceability.updated`), and order updates (`buildora:realtime:catalog`, `buildora:realtime:config`, `buildora:realtime:order`). |
| `apps/customer-web/src/store/useStoreConfigStore.ts` | Loads and caches `GET /config/store` (tenant name, city, delivery fee, `freeShippingThreshold`, `codEnabled`, `codMaxOrderValue`, `content.banners`, `content.announcements`). |

---

## 2. Header, Global Navigation & Smart Search

- **File**: `apps/customer-web/src/components/common/Header.tsx`, `SmartSearchBar.tsx`, `NotificationPopover.tsx`
- **Desktop Header**:
  - `BUILDORA 60` brand mark + Delivery Location trigger (`{etaMinutes} mins`, `{label} - {locality}, {pincode}` or `Enter Pincode` / `Check Serviceability`).
  - Inline `SmartSearchBar`: 15+ rotating placeholder phrases (cycling every 2.8s), pre-typing dropdown (`Popular Searches`, `Shop by Category`, `Newly Launched Materials` with wishlist & `+ Add` actions), live client-side matching across Categories (top 3), Brands (top 2), and Products (top 4, matching `name`, `brand`, `sku`, `category`), `localStorage` search history (`buildora_search_history`).
  - Right actions: Sign In / Profile button, Wishlist button + count badge, `NotificationPopover` (desktop dropdown, `<640px` bottom sheet), Wallet balance badge (`formatCurrency(user.walletBalance)`), Cart button (`Cart ({summary.itemCount})`).
  - Navigation Strip (`Row 2`): Backend-driven via `GET /taxonomy` (`desktopNavigation`, `mainCategories`, `navigationSections`, `newLaunchCollections`); `Home` pill, main department dropdowns (2-panel hover mega-menu with Left main categories & Right child categories + counts), `New Launches` dropdown (`FEATURED COLLECTIONS` + `categoryMappings` links), highlighted `Deals` link (`/deals`). Polls `/taxonomy` every 15s + listens to realtime events.
- **Mobile Header (`<768px`)**: Hamburger drawer (department accordions + `New Launches` + `Deals & Offers` + quick links), brand/location stack, Wallet/Wishlist/Notifications/Cart buttons, full-width `SmartSearchBar` trigger opening full-screen search modal.

---

## 3. Homepage (`apps/customer-web/src/pages/HomePage.tsx`)

1. **Hero Section (`HeroCarousel.tsx`)**: Left headline (`BUILD SMART. DELIVER FAST.`) + 3 primary action buttons (`Order Materials` -> `/order-materials`, `Material Estimator` -> `/tools/material-estimator`, `Home Construction Calculator` -> `/tools/home-construction-calculator`); Right animated slide carousel powered by `GET /config/store` (`content.banners`, 5.5s auto-play, pause on hover, swipe/arrows/dots, bottom floating `Live Bengaluru Dark Store Network` + warehouse name + ETA).
2. **Promotional Ticker (`AnnouncementTicker.tsx`)**: Continuous CSS marquee sourced from `storeConfig.content.announcements` (active/published only).
3. **Deal of the Day**: Filtered `products.filter((p) => p.isDealOfTheDay || p.discount >= 10)` (up to 6 cards in grid) + `See All Deals ({count})` -> `/deals` + countdown timer.
4. **Explore Categories**: `selectExploreCategoriesFromTaxonomy()` (up to 24 `CategoryCard`s), loading skeleton (6 cards), error state + Retry, empty state + `/products`.
5. **Newly Launched Materials**: Horizontal/grid product showcase + `View New ->` (`/products?sort=newest`).
6. **Best Sellers** (renamed from `Contractor Best Sellers`, subtitle removed): Filtered `products.filter(p => p.isBestSeller)` + `View All ->` (`/products`).
7. **Promotional Banner — Home Construction Calculator**: Direct CTA to `/tools/home-construction-calculator`.
8. **Category Spotlights**: `cement-concrete` and `wires-mcb-distribution-boards` curated grids.
9. **Interactive Tools Grid**: Material Estimator & Home Construction Calculator preview cards.
10. **Knowledge Hub & Construction Tips**: Top 3 guides from `GET /knowledge-hub` (`/knowledge-hub/:slug`).
11. **Customer Testimonials**: 3 static contractor/homeowner testimonial cards.
12. **Mobile App Promo Strip**: `Android • Coming Soon`, `iOS • Coming Soon`.
13. **Footer (`Footer.tsx`)**: 4 trust badges (`60-Min Quick Dispatch`, `100% Genuine Materials`, `Instant GST ITC Invoicing`, `Site Support Desk`), brand summary & contact details, newsletter signup input (UI only), 4 navigation link columns (`Categories`, `Account & Tools`, `Support & Resources`, `Policies & Compliance`), payment modes strip.

---

## 4. Product Discovery, Catalogue, Filters, Sorting & Comparison

- **Category Landing (`CategoryPage.tsx`)**: `/categories/:slug` & `/categories/:slug/:subcategorySlug`, legacy slug alias mapping (`LEGACY_CATEGORY_SLUG_ALIASES`, `NEW_LAUNCHES_CATEGORIES`), breadcrumb (`Home > [Main] > Category > [ProductType]`), child category quick-filter pills, `CategoryHorizontalFilterBar`, `ActiveFilterChips`, 24/page pagination, realtime catalog refresh.
- **Full Product Listing (`ProductListingPage.tsx`)**: `/products` with `CategoryHorizontalFilterBar` (quick toggles `60-Min Delivery` & `In Stock`, dynamic filter popovers/bottom sheet, custom From/To price validation, option search), `ActiveFilterChips`, `ProductCard` grid.
- **Order Materials Flow (`OrderMaterialsPage.tsx`)**: 3-stage contractor bulk procurement experience (`/order-materials`, `/:mainSlug`, `/:mainSlug/:childSlug`): search bar, Popular Materials shortcuts, Main Category cards, Recently Visited Categories (`buildora_om_recent_categories`), Recently Viewed Materials (`buildora_om_recent_products`), Quick Reorder From Past Orders, desktop `HierarchicalCategoryFilter.tsx` multi-child tree + `CategoryFilterSidebar.tsx`, `MobileFilterDrawer.tsx`, 6-option backend sort (`relevance`, `price_asc`, `price_desc`, `rating`, `discount`, `latest`), numbered 24/page pagination.
- **Brands (`BrandsPage.tsx`, `BrandCard.tsx`)**: `/brands` Authorized Manufacturer Directory + `/brands/:slug` brand banner & filtered catalogue.
- **Search Page (`SearchPage.tsx`)**: `/search?q=...` matching category pills + product cards grid.
- **Deals & Offers (`DealsPage.tsx`)**: `/deals` / `/offers`, active coupons (`isActive`, code, min order, copy button) + discounted promotion products grid.
- **New Launches (`NewLaunchesPage.tsx`)**: `/new-launches`, `/:collectionSlug`, `/:collectionSlug/:childSlug`, search, collections grid, mapped category shortcuts (`ExternalLink` to category page), dynamic `CategoryHorizontalFilterBar` + 24/page pagination.
- **Product Comparison (`ComparePage.tsx`, `useCompareStore.ts`)**: `/compare` side-by-side table up to 4 products (`Category`, `Rating`, `Delivery Dispatch`, `Stock Availability`, union of all dynamic `specifications` keys, `Add to Cart`, Remove / Clear All).

---

## 5. Product Card & Product Details

- **ProductCard (`ProductCard.tsx`)**: Multi-image swipe/arrow gallery + dots, `Save {discount}%` badge, Wishlist toggle (with `AuthModal` pending replay), Selling Price, MRP strikethrough, `(Incl GST)`, `BulkPriceTrigger` (`Bulk price ₹X >` -> `BulkPricingModal`), title, `Assured 1% cashback`, `Free Delivery on ₹{freeThreshold}+`, dynamic specification subtitle (`Grade` / `Tile Dimensions` / `Thickness` / `Standard` / `unit`), `⚡ 60 Mins` badge, Out of Stock overlay, `{N} Options` modal trigger (`VariantSelectionModal` with variant thumbnail, Save amount, stock count, GST footer) or single-variant `Add` / `QuantityControl`.
- **ProductDetailPage (`ProductDetailPage.tsx`)**: Breadcrumbs, primary-ordered image gallery + zoom + `Enlarge Preview` lightbox + thumbnails + wishlist, 2 safety/GST trust badges, `ProductDeliveryInfoBar` (free delivery threshold, 5 delivery speeds, COD vs Online Payment), Brand link -> `/brands/:slug`, price/MRP/discount/`Incl GST`, Reward Points banner (`rewardPointsPerUnit * qty`), `BulkPriceTrigger`, 5 attribute UI renderers (`pills`, `color_swatches`, `dropdown`, `radio`, `cards` with `% OFF` badge) + multi-variant cards + inline unavailable/OOS alerts, inline + sticky bottom `Add to Cart` / `QuantityControl` / `Go to Cart`, bulk discount applied callout, stock limit warning, MOQ indicator, `Compare Specs` toggle, `ProductInfoAccordion` (`Highlights`, `Description`, `Specifications`, `FAQs` with first open, `Return & Exchange Policy` + `Go to My Orders`), and Related Products (4 items grid).

---

## 6. Location, Cart, Checkout & Payment

- **Delivery Location (`LocationModal.tsx`, `DeliveryLocationMap.tsx`, `useLocationStore.ts`, `locationService.ts`)**: Interactive 3-step wizard: (1) `SELECT_ADDRESS`, (2) `SEARCH_LOCATION` (Google Places / built-in Bengaluru autocomplete + GPS geolocation button), (3) `LOCATION_DETAILS` (interactive draggable OpenStreetMap raster pin map + reverse-geocode + address form).
- **Cart & Checkout (`CartPage.tsx`, `CartDrawer.tsx`, `BottomStickyCartBar.tsx`, `DeliveryChargeModal.tsx`, `HandlingChargeModal.tsx`, `GstinModal.tsx`, `CheckoutPage.tsx`, `CheckoutPaymentModal.tsx`)**:
  - Whole-cart server sync (`PUT /cart`, `/cart/merge`, `/cart/validate`, `/cart/calculate`), free shipping progress bar (`CartDrawer`), unloading toggle + warning + fee modal (`HandlingChargeModal`), delivery fee modal (`DeliveryChargeModal`), B2B GSTIN capture (`GstinModal` with `"Save to profile"` vs `"Use for this order"` choice), Coupon code apply/remove, Reward points earning preview, direct Cart `CheckoutPaymentModal` OR full `/checkout` flow (saved address selector + inline Add Address form + `checkBengaluruServiceability`), and Razorpay Web Checkout (`razorpay.ts`, order verify, failure cleanup, reconcile).

---

## 7. Authentication, Account, Orders, Wallet, Support, Projects & Tools

- **Authentication (`AuthModal.tsx`, `ProtectedRouteGate.tsx`, `useAuthStore.ts`)**: Modal-first 2-step Phone + 4-digit OTP authentication (`+91` + 10-digit regex, 30s resend timer, dev OTP helper) preserving pending actions (`WISHLIST_ADD`, route gates).
- **Account & Security (`AccountDashboardPage.tsx`, `ProfilePage.tsx`, `ChangePhoneNumberModal.tsx`, `SecurityPage.tsx`)**: Live KPI summary cards (Wallet balance, Total Orders, Active Dispatches, Wishlist count), active delivery banner + tracking CTA, recent orders preview, quick shortcuts; Profile & GST editing; 2-factor Phone Change wizard; Security PIN & sessions UI.
- **Orders & Tracking (`OrdersPage.tsx`, `OrderTrackingPage.tsx`, `DeliveryTimeline.tsx`)**: Order list & detail view, per-order Reward Points breakdown & status (`PENDING` -> `DELIVERED - VERIFICATION PENDING` -> `ELIGIBLE FOR CREDIT` -> `CREDITED`), per-item `Get Support` link with `&productId=`, always-available `Report Damaged / Missing`, Cancellation & Return modals, Invoice PDF & Order Summary PDF downloads, 11-stage Delivery Timeline + Handover OTP.
- **Wallet, Wishlist, Notifications (`WalletPage.tsx`, `WishlistPage.tsx`, `NotificationsPage.tsx`)**: Cash balance + pending rewards KPI + 5 filter tabs (`ALL`, `CREDIT`, `DEBIT`, `REFUND`, `REWARD`) + Razorpay top-up modal; Wishlist synced with server & merge; Notifications center + `Mark all read` + `Clear all`.
- **Support Desk (`SupportPage.tsx`)**: Master-detail ticket hub with 7 status filters + live counters, Create Ticket (`categoryId`, sub-issue `issueTypeId`, order link, `relatedProductId`, `affectedQuantity`, `preferredContactMethod`, `priority`, attachment upload), ticket thread messages, policy notice banner.
- **Projects & Construction Tools (`ProjectsPage.tsx`, `MaterialEstimatorPage.tsx`, `HomeConstructionCalculatorPage.tsx`, `KnowledgeHubPage.tsx`, `StaticPages.tsx`)**: Saved project shopping lists + bulk Add All to Cart; 5 quick material calculators with 1-click Add to Cart; full IS 456 turnkey home cost calculator with SVG breakdown, category overrides, Save/Load projects (`/construction-calculator/*`), Quotation request, PDF print, Web Share; public Knowledge Hub guides; About, Contact (`/contact`), FAQ (`/faq`), Policy & Serviceability pages.
