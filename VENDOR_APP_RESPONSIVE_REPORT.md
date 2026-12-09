# Vendor Mobile App (`mobile/vendor-app`) – Responsive Report

## 1. Shared Foundation
- [app_spacing.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-app/lib/core/theme/app_spacing.dart): Added `tabletMinWidth`, `tabletMaxContentWidth`, `isTablet`, `responsiveContentWidth`, `textScale`, `scaledHeight`, and `gridColumns`.

## 2. Issues Fixed
1. **VendorAppBar Title Overflow** ([vendor_app_bar.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-app/lib/core/widgets/vendor_app_bar.dart)): Added `maxLines: 1, overflow: TextOverflow.ellipsis` on both `title` and `subtitle` to prevent vertical `AppBar` overflow on `320px` screens.
2. **Dashboard KPI Grid** ([dashboard_kpi_grid.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-web/../mobile/vendor-app/lib/features/dashboard/presentation/widgets/dashboard_kpi_grid.dart)): Scaled `mainAxisExtent` by `MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45)`.
3. **Quick Actions Grid** ([dashboard_activity_and_actions.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-app/lib/features/dashboard/presentation/widgets/dashboard_activity_and_actions.dart)): Replaced `childAspectRatio: 2.75` (which produced `<48px` tiles at `320px`) with `mainAxisExtent: 50 * textScale`.
4. **Earnings KPI Grid** ([vendor_earnings_screen.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-app/lib/features/earnings/presentation/screens/vendor_earnings_screen.dart)): Adapted `crossAxisCount` to `3` on `>=600dp` tablets and `2` on phones, scaling `childAspectRatio` with `textScaler`.
5. **Customer Review Reply Bottom Sheet** ([vendor_customers_screen.dart](file:///e:/Moorthy%20Project/Buildora/mobile/vendor-app/lib/features/commerce/presentation/screens/vendor_customers_screen.dart)): Wrapped `Column` in `SingleChildScrollView` so keyboard `viewInsets` cannot cause overflow on compact phones.
