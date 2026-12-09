# BUILDORA 60 – Complete Responsive Design Audit (Stage 1)

**Audit Date:** 2026-12-09  
**Scope:** Customer Website (`apps/customer-web`), Vendor Website (`apps/vendor-web`), Admin Websites (`apps/company-admin-web`, `apps/platform-admin-web`), and Flutter Mobile Apps (`mobile/customer-app`, `mobile/vendor-app`, `mobile/delivery-app`).

---

## 1. Executive Summary

Across all six applications, the core responsive infrastructure (`tailwind.config.js` breakpoints `xs: 375px` through `2xl: 1536px`, `overflow-x: clip`, `100dvh`, and Flutter `AppDimensions` / `SafeArea` helpers) is partially in place, **but critical layout bugs and overflow gaps exist** on small mobile (`320px–374px`), tablet (`768px–1023px`), and under system font scaling (`textScale >= 1.3`) in Flutter:

| Application | Status | High-Priority Findings |
|---|---|---|
| `apps/customer-web` | Active | Sticky cart bar overlaps `Footer`; `HeroCarousel` clips at 320px; `HomeConstructionCalculatorPage` tier grid & `OrdersPage` action row overflow at 320px; `CartPage` unloading row squeezes at 320px; `ProductDetailPage` sticky bar tight at 320px; `ComparePage` lacks sticky label column; `LocationModal` map gap; inline modals bypass `<Modal />`; no Playwright suite. |
| `apps/vendor-web` | Active | `VendorTeamPage` table lacks `overflow-x-auto`; `AnalyticsDrilldownDrawer` table (`min-w-[560px]`) overflows its `max-w-lg` drawer; `VendorWebsiteContentPage` mobile preview (`w-[340px]`) overflows modal on `<375px`; unprefixed `grid-cols-2`/`grid-cols-3` in `VendorBulkPricingPage`, `VendorPromotionsPage`, `VendorTeamPage`; `OrdersOverviewCard` / `SalesOverviewCard` headers & x-axis labels crowd at 320px–479px; `SalesOverviewCard` `<svg preserveAspectRatio="none">` distorts circles; quick search hidden `<1024px`. |
| `apps/company-admin-web` | Active | `WarehouseFormModal` passes `maxWidth="lg"` instead of `"max-w-lg"` (renders full-width); `TeamSupportSettingsPage` uses `col-span-2` inside `grid-cols-1 sm:grid-cols-2` forcing 2 columns on `<640px`; `WebsiteContentPage` mobile preview (`w-[340px]`) overflows `<392px`; `CatalogProductsPage` mega-menu preview clips right edge; `AdminSupportTicketsPage` reply toggle & `InventoryWarehousesPage` view toggle crowd `<375px`; `ProductInventoryDetailDrawer` unprefixed `grid-cols-2`/`grid-cols-3`. |
| `apps/platform-admin-web` | Scaffold Only | Only `export {};` placeholders exist (`src/App.tsx`, `src/pages/*`). No Tailwind/UI implementation yet. |
| `mobile/customer-app` | Active | 7 screens missing `SafeArea` under `edgeToEdge`; fixed-height carousels (`HomeBannerCarousel` 196px, `HomeNewLaunches` 82px/88px, `HomeKnowledge` 236px, `HomeCms` 210px/148px) overflow at `textScale >= 1.3`; `ProductStickyBottomBar` crowds `View Cart` at 320px; `BrandsScreen` switches to 3 cols at 340px causing vertical overflow; `OrderMaterialsScreen` omits `textScale` in card height; several dialogs/sheets lack `SingleChildScrollView` or `useSafeArea`. |
| `mobile/vendor-app` | Active | Missing `SystemChrome` / `AnnotatedRegion` in bootstrap/app; 13 screens missing `SafeArea`; `DashboardKpiGrid` hardcoded `mainAxisExtent: 126`; `Quick Actions` `childAspectRatio: 2.75` shorter than `48px` min button height at 320px; `VendorEarningsScreen` hardcoded 2-col `1.55` ratio; 3 bottom sheets (`Reply`, `CreatePromo`, `Inspection`) lack `SingleChildScrollView` around `viewInsets`; `VendorAppBar` title lacks `ellipsis`; fixed-width label `SizedBox` (`110–145px`) in 10 screens. |
| `mobile/delivery-app` | Active | Missing `SystemChrome` / `AnnotatedRegion` in bootstrap/app; `AppTheme` `NavigationBar` fixed `height: 68` clips scaled labels; `AppScaffold` `bottomNavigationBar` lacks `SafeArea(top: false)`; `_SignaturePadDialog` fixed `width: 320, height: 180` overflows 320px/landscape; `RejectRequestDialog` & `kyc_document_card` preview lack `SingleChildScrollView`; `AuthScaffold` `minHeight` lacks `.clamp(0.0, double.infinity)`; `DeliverySummarySection` fixed `childAspectRatio` & 2-col cap. |

---

## 2. Detailed Findings by Application

### A. Customer Website (`apps/customer-web`)
1. `apps/customer-web/src/components/common/Footer.tsx` & `PublicStoreLayout.tsx:22-26`: `pb-20 sm:pb-24` is applied only to `<main>`, not `<Footer />`, causing `BottomStickyCartBar` to cover the bottom copyright/payment strip. Also `Footer.tsx:82` (`grid-cols-1 md:grid-cols-2 lg:grid-cols-6` with 5 children) creates an asymmetric 2+2+1 tablet grid.
2. `apps/customer-web/src/pages/HomeConstructionCalculatorPage.tsx:1237,1278,1313`: Category tier grid overflows 320px–374px; custom modals (`lines 1502,1599,1685`) bypass `<Modal />`.
3. `apps/customer-web/src/pages/OrdersPage.tsx:1191,983`: Order card actions (`flex items-center gap-2 shrink-0` without `flex-wrap`) overflow 320px–380px; invoice modal supplier row lacks `min-w-0`.
4. `apps/customer-web/src/pages/CartPage.tsx:510-538,828`: Unloading service row uses 12-col grid on `<640px` instead of stacking; GST row lacks `min-w-0`.
5. `apps/customer-web/src/pages/ProductDetailPage.tsx:1199-1276,883,952,1158`: Sticky bar with `cartQuantity > 0` exceeds 288px inner width at 320px; variant cards lack `min-w-0`; Lightbox uses `vh` instead of `dvh` and lacks body scroll lock.
6. `apps/customer-web/src/pages/CheckoutPage.tsx:612`: Confirmation row lacks `min-w-0`.
7. `apps/customer-web/src/pages/SupportPage.tsx:913`: Closed-ticket banner lacks `flex-wrap`.
8. `apps/customer-web/src/pages/ProjectsPage.tsx:282-308`: Material row squeezes title to ~75px on 320px.
9. `apps/customer-web/src/pages/OrderMaterialsPage.tsx:1020`: `md:grid-cols-6` is too dense at 768px (`~106px` per card).
10. `apps/customer-web/src/components/common/HeroCarousel.tsx:139,182-254`: Overlay pills/CTA risk colliding with `bottom-16` dots on 320px; `lg:col-span-5` makes hero nearly square (`~380x340`) at 1024px.
11. `apps/customer-web/src/components/common/LocationModal.tsx:607` vs `DeliveryLocationMap.tsx:159`: 60px empty gap below 300px map on `<640px`.
12. `apps/customer-web/src/components/common/AuthModal.tsx:405`: Invalid Tailwind `h-13` class on OTP input.
13. `apps/customer-web/src/pages/ComparePage.tsx:55-165`: Missing `sticky left-0` label column & mobile-friendly sizing.
14. `apps/customer-web/src/components/common/Header.tsx:458,517,684,1161`: Mobile icon buttons `34x34px` (<44px touch target); mobile drawer `calc(100dvh-105px)` slightly tight for 2-row header; `NotificationPopover.tsx:129,238` uses `82vh` without `dvh`/`safe-pb`.

### B. Vendor Website (`apps/vendor-web`)
1. `apps/vendor-web/src/pages/team/VendorTeamPage.tsx:166,258,269,326`: Table uses `overflow-hidden` instead of `overflow-x-auto`; modal lacks `max-h-[90dvh] overflow-y-auto`; unprefixed `grid-cols-2`.
2. `apps/vendor-web/src/components/analytics/AnalyticsDrilldownDrawer.tsx:67,82`: Table `min-w-[560px]` exceeds `Drawer` `max-w-lg` (512px) on all viewports.
3. `apps/vendor-web/src/pages/content/VendorWebsiteContentPage.tsx:682`: Fixed `w-[340px]` mobile preview overflows modal on `<375px`.
4. `apps/vendor-web/src/pages/bulk-pricing/VendorBulkPricingPage.tsx:277`: Unprefixed `grid-cols-3` squeezes inputs on mobile.
5. `apps/vendor-web/src/pages/promotions/VendorPromotionsPage.tsx:180,212,237`: Modal lacks `max-h-[90dvh] overflow-y-auto`; unprefixed `grid-cols-2`.
6. `apps/vendor-web/src/pages/reviews/VendorReviewsPage.tsx:219`: Custom modal lacks `max-h-[90dvh] overflow-y-auto`.
7. `apps/vendor-web/src/components/analytics/OrdersOverviewCard.tsx:64,180,247` & `SalesOverviewCard.tsx:93,237,309`: Headers lack `flex-wrap`; x-axis labels overlap on 320px–479px when `series.length <= 8`; `SalesOverviewCard` `preserveAspectRatio="none"` distorts SVG circles.
8. `apps/vendor-web/src/components/common/Card.tsx:32,54` & `ConfirmDialog.tsx:43`: Missing `min-w-0` and `flex-wrap`.
9. `apps/vendor-web/src/pages/support/VendorSupportPage.tsx:625,778,826`: `min-h-[600px]` excessive on stacked mobile; closed banner lacks `flex-wrap`; reply input lacks `min-w-0`.
10. `apps/vendor-web/src/layouts/VendorHeader.tsx:98`: Quick search `hidden lg:block` unavailable `<1024px`.
11. `apps/vendor-web/src/pages/profile/VendorBusinessProfilePage.tsx:428`, `VendorOnboardingPage.tsx:143`, `VendorSettingsPage.tsx:178`: Missing `mx-auto` on `max-w-*` containers.

### C. Admin Website (`apps/company-admin-web`)
1. `apps/company-admin-web/src/components/WarehouseFormModal.tsx:122,159`: `maxWidth="lg"` bug (should be `"max-w-lg"`); `sm:grid-cols-5` squeezes 5 fields at 640px.
2. `apps/company-admin-web/src/pages/TeamSupportSettingsPage.tsx:889,919`: `col-span-2` inside `grid-cols-1 sm:grid-cols-2` forces 2 columns on `<640px` (should be `sm:col-span-2`).
3. `apps/company-admin-web/src/pages/WebsiteContentPage.tsx:772`: `w-[340px]` mobile preview overflows modal on `<392px`.
4. `apps/company-admin-web/src/pages/CatalogProductsPage.tsx:988-1092`: Desktop nav preview dropdown `left-0 w-[480px]` clips right edge and lacks click/touch toggle.
5. `apps/company-admin-web/src/pages/AdminSupportTicketsPage.tsx:1051,1214`: Reply visibility toggle lacks `flex-wrap`; nested `max-h-[70vh]` inside `Modal`.
6. `apps/company-admin-web/src/pages/InventoryWarehousesPage.tsx:327`: View mode switcher `inline-flex` lacks `flex-wrap`.
7. `apps/company-admin-web/src/components/ProductInventoryDetailDrawer.tsx:375,486,546,621,644`: Unprefixed `grid-cols-2` / `grid-cols-3` and non-wrapping flex rows.
8. `apps/company-admin-web/src/components/layout/AdminLayout.tsx:520`: Mobile drawer lacks body scroll lock & `Escape` handler; `ui/index.tsx:383` Drawer backdrop lacks click-to-close.
9. `apps/company-admin-web/src/pages/DashboardPage.tsx`, `CustomersLogisticsPage.tsx`, `FinanceReportsPage.tsx`, `TeamSupportSettingsPage.tsx`: Tables lack `min-w-[...]` / `whitespace-nowrap`, compressing columns on mobile.

### D. Flutter Mobile Apps (`mobile/customer-app`, `mobile/vendor-app`, `mobile/delivery-app`)
See individual detailed findings in Sections 1–3 of the Flutter Audit above (covering `SafeArea`, `SystemChrome`, `textScaler` fixed-height overflows, `GridView` fixed aspect ratios, `AlertDialog`/`showModalBottomSheet` keyboard handling, and `Row` `Flexible`/`ellipsis` guards).
