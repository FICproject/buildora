# Customer Website (`apps/customer-web`) – Responsive Report

## 1. Shared Foundation
- [index.css](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/index.css): Added `.responsive-container`, `.table-responsive-wrap`, and `.touch-target` alongside `overflow-x: clip`, `100dvh`, and `.safe-pb`.

## 2. Issues Fixed
1. **Footer Sticky Bar Clearance & Tablet Grid** ([PublicStoreLayout.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/layouts/PublicStoreLayout.tsx), [Footer.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/Footer.tsx)): Moved `pb-20 sm:pb-24` below `<Footer />` so `BottomStickyCartBar` no longer overlaps the footer bottom row; added `md:col-span-2` on the Footer brand column for symmetric 2-column tablet layout.
2. **Home Construction Calculator** ([HomeConstructionCalculatorPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/HomeConstructionCalculatorPage.tsx)): Added `grid-cols-1 xs:grid-cols-[auto_minmax(0,1fr)]` on category tier rows to prevent 320px overflow, and `overflow-y-auto` + `max-h-[85dvh]` on the Buy Materials modal.
3. **Cart Unloading Service Row** ([CartPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/CartPage.tsx)): Converted the 12-column row into `flex-col sm:grid sm:grid-cols-12` so `Remove` and price align cleanly on 320px–479px mobile.
4. **Orders Card Actions** ([OrdersPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/OrdersPage.tsx)): Added `flex-wrap justify-end` so `Get Support`, `Track`, and `Order Details & Invoice` wrap cleanly on 320px–380px screens.
5. **Product Details Sticky Bar & Lightbox** ([ProductDetailPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/ProductDetailPage.tsx)): Tightened 320px spacing (`w-8 xs:w-10`, `px-3.5 xs:px-5`) in `pdp-sticky-action-bar` so Price + Stepper + `Go to Cart` fit within `288px` inner width; upgraded lightbox to `overflow-y-auto` and `dvh`.
6. **Checkout, Hero Carousel, Compare, Location, Auth, Notification Popover, Recently Viewed**:
   - [CheckoutPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/CheckoutPage.tsx): Added `min-w-0 flex-1` and `truncate` on order confirmation item names.
   - [HeroCarousel.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/HeroCarousel.tsx): Hid highlight pills below `xs:` (`375px`) so 320px slides don't collide with pagination dots.
   - [ComparePage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/ComparePage.tsx): Added `sticky left-0 z-10` on the spec label column (`w-32 sm:w-44`).
   - [LocationModal.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/LocationModal.tsx): Aligned mobile map wrapper `min-h-[300px] sm:min-h-[360px]` with `DeliveryLocationMap`.
   - [AuthModal.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/AuthModal.tsx): Replaced invalid `h-13` with `h-12 sm:h-14` and `w-11 xs:w-12`.
   - [OrderMaterialsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/OrderMaterialsPage.tsx): Adjusted Recently Viewed grid to `md:grid-cols-4 lg:grid-cols-6`.
   - [NotificationPopover.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/NotificationPopover.tsx): Added `max-w-[calc(100vw-2rem)]` on desktop/tablet dropdown.

## 3. Build Verification
- `npm run build` (`tsc && vite build`): Passed (exit code `0`, `✓ built in 21.87s`).
