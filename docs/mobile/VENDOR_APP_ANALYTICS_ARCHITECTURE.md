# BUILDORA 60 Vendor Mobile App — Analytics & Reporting Architecture (Phase 12)

## 1. Purpose & Source of Truth
- **Single Source of Truth**: All financial, order, product, inventory, warehouse, cancellation, and refund aggregations are computed on the NestJS backend from the vendor-scoped `VendorOrder`, `VendorProduct`, `VendorWarehouse`, `VendorStockMovement`, `VendorSettlement`, and `VendorReturn` collections/stores (`vendor.controller.ts` & `vendor-analytics.service.ts`).
- **No Client-Side Financial Fabrication**: The Flutter app never recomputes platform commission, TDS rates, net settlement payouts, or multi-vendor order splits, and never accesses MongoDB directly.
- **Reused Phase Modules**:
  - Phase 5 (`Dashboard`): Reuses `GET /vendor/dashboard/metrics`, `GET /vendor/dashboard/charts`, `GET /vendor/analytics/overview`, `GET /vendor/analytics/brands`, and `GET /vendor/analytics/bucket-details`.
  - Phase 6 (`Products`): Reuses `GET /vendor/products` and product detail navigation (`/products/:productId`).
  - Phase 7 (`Inventory`): Reuses `GET /vendor/inventory` and `GET /vendor/inventory/movements`.
  - Phase 8 (`Warehouses`): Reuses `GET /vendor/warehouses` location-level stock and warehouse metadata.
  - Phase 9/10 (`Orders & Fulfilment`): Reuses `GET /vendor/orders` and order detail navigation (`/orders/:orderId`).
  - Phase 11 (`Payments & Settlements`): Reuses `GET /vendor/settlements/summary`, `GET /vendor/settlements`, and `GET /vendor/settlements/:id`.

## 2. Flutter Module Architecture (`lib/features/reports/`)
- **Data Layer**:
  - `data/models/reports_models.dart`: Immutable Equatable models (`ReportPeriodPreset`, `ReportSalesGranularity`, `AnalyticsOverviewReport`, `SalesReportData`, `ProductPerformanceReport`, `WarehouseReportData`, `CancellationRefundReport`, `ReportExportCapability`) with defensive defaults for missing optional fields.
  - `data/reports_api_service.dart`: Dio transport with `CancelToken` cancellation on filter changes, delegating to `/vendor/reports/*`, `/vendor/orders`, `/vendor/inventory`, `/vendor/inventory/movements`, `/vendor/settlements/summary`, and `/vendor/settlements`.
  - `data/reports_repository.dart`: Repository interface + `RemoteReportsRepository`, plus CSV file export helper (`path_provider` + `share_plus`).
- **Presentation Layer**:
  - `presentation/providers/reports_controller.dart` & `reports_providers.dart`: Riverpod `Notifier` managing active report tab, shared date-range presets (`Today`, `Yesterday`, `Last 7 Days`, `Last 30 Days`, `This Month`, `Previous Month`, `Custom Range`, `All Time`), per-tab server-filtered pagination, request cancellation, and refresh timestamps.
  - `presentation/widgets/report_charts.dart`: CustomPaint / vector charts backed strictly by backend series (`SalesTrendLineChart`, `OrderStatusDonutChart`, `ProductSalesBarChart`, `InventoryHealthBarChart`, `FinancialBreakdownChart`) with empty-state guards and readable axis/unit labels.
  - `presentation/screens/vendor_reports_screen.dart`: Unified mobile-first Reports & Analytics hub with 7 domain sections (`Overview`, `Sales`, `Orders`, `Revenue`, `Products`, `Inventory & Warehouses`, `Cancellations & Refunds`) plus filter bar, CSV export action, and drilldown navigation to `/orders/:id`, `/products/:id`, `/warehouses/:id`, and `/earnings/settlements/:id`.
