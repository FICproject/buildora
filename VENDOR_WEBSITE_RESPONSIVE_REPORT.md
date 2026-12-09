# Vendor Website (`apps/vendor-web`) – Responsive Report

## 1. Shared Foundation & Layout
- [index.css](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/index.css): Added `.responsive-container`, `.table-responsive-wrap`, and `.touch-target`.
- [VendorHeader.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/layouts/VendorHeader.tsx): Added `ml-auto` so right-side controls stay pinned to the right edge across all pages without a header search bar.
- [VendorSidebar.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/layouts/VendorSidebar.tsx): Hid visible scrollbar track on sidebar `<nav>` while preserving scrollability.

## 2. Issues Fixed
1. **Team Members Table & Invite Modal** ([VendorTeamPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/team/VendorTeamPage.tsx)): Switched `overflow-hidden` table wrapper to `overflow-x-auto` with `min-w-[680px]`; added `max-h-[90dvh] overflow-y-auto` on Invite modal; changed `grid-cols-2` to `grid-cols-1 sm:grid-cols-2`.
2. **Analytics Drilldown Drawer** ([AnalyticsDrilldownDrawer.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/components/analytics/AnalyticsDrilldownDrawer.tsx)): Reduced table `min-w-[560px]` to `min-w-[440px]` to fit inside `max-w-lg` drawer without unnecessary desktop scroll.
3. **Banner Mobile Preview** ([VendorWebsiteContentPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/content/VendorWebsiteContentPage.tsx)): Changed fixed `w-[340px]` to `w-full max-w-[340px]`.
4. **Bulk Pricing & Promotions Forms** ([VendorBulkPricingPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/bulk-pricing/VendorBulkPricingPage.tsx), [VendorPromotionsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/promotions/VendorPromotionsPage.tsx)): Changed `grid-cols-3` / `grid-cols-2` to `grid-cols-1 sm:grid-cols-3` / `grid-cols-1 sm:grid-cols-2`; added `max-h-[90dvh] overflow-y-auto` to Promotions and [VendorReviewsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/reviews/VendorReviewsPage.tsx) modals.
5. **Analytics Chart Headers & Shared Cards** ([OrdersOverviewCard.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/components/analytics/OrdersOverviewCard.tsx), [SalesOverviewCard.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/components/analytics/SalesOverviewCard.tsx), [Card.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/components/common/Card.tsx), [ConfirmDialog.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/components/common/ConfirmDialog.tsx)): Added `flex-wrap` and `min-w-0 flex-1` to prevent squeezing on 320px–479px.
6. **Vendor Support** ([VendorSupportPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/vendor-web/src/pages/support/VendorSupportPage.tsx)): Added `flex-wrap gap-2` to closed-ticket banner and `min-w-0` to reply text input.

## 3. Build Verification
- `npm run build` (`tsc && vite build`): Passed (exit code `0`, `✓ built in 17.36s`).
