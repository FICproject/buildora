# BUILDORA 60 Vendor Mobile App — Phase 5 Dashboard KPI Definitions

> **Phase 5 Deliverable (3/3)** | **Source of Truth**: `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` & `services/backend/api/src/modules/vendors/services/vendor-analytics.service.ts`

All KPI figures are aggregated exclusively on the NestJS backend / MongoDB query layer (`VendorAnalyticsService` & `VendorController`). The Flutter application renders the exact values returned by the API without recomputing totals or revenue.

---

## 1. KPI Definitions & Backend Formulas

| KPI Name | JSON Field & Source Endpoint | Backend Calculation Rule | UI Format & Tap Action |
|---|---|---|---|
| **Total Products** | `kpis.totalProducts` (`/vendor/analytics/overview`) & `totalProducts` (`/vendor/dashboard/metrics`) | Count of all products owned by `vendor.id` | Integer (`en_IN`) -> `/products` |
| **Active Products** | `kpis.activeProducts` & `activeProducts` | Count of vendor products where `isActive !== false && approvalStatus === 'APPROVED' && !isSuspended` | Integer -> `/products?status=ACTIVE` |
| **Pending Product Approvals** | `pendingApprovalProducts` (`/vendor/dashboard/metrics`) | Count of vendor products where `approvalStatus === 'PENDING_APPROVAL' \|\| revisionStatus === 'PENDING_APPROVAL'` | Integer -> `/products?status=PENDING_APPROVAL` |
| **Rejected Products** | `rejectedProducts` (`/vendor/dashboard/metrics`) | Count of vendor products where `approvalStatus === 'REJECTED'` | Integer -> `/products?status=REJECTED` |
| **Total Brands** | `kpis.totalBrands` (`/vendor/analytics/overview`) | Unique normalized brands across vendor catalog + brand order attributions | Integer (Gold highlight card) -> `/reports` |
| **Low Stock Count** | `kpis.lowStockCount` & `lowStockCount` | Products where `stockCount <= lowStockThreshold` (`stockCount > 0` in metrics) | Integer -> `/inventory?status=LOW_STOCK` |
| **Total Orders** | `ordersOverview.totalOrders` / `kpis.totalOrders` & `totalOrders` | Total vendor split orders in selected period (`ordersFilter` / `ordersStartDate..EndDate`) | Integer + period `ordersGrowthPct` -> `/orders` |
| **Pending (New) Orders** | `newOrders` (`/vendor/dashboard/metrics`) & `summaryCounts.newOrders` | Orders owned by vendor with `status === 'NEW'` | Integer -> `/orders?status=NEW` |
| **Processing Orders** | `processingOrders` (`/vendor/dashboard/metrics`) | Orders with `status` in `['ACCEPTED', 'PROCESSING', 'PACKED', 'READY_FOR_DISPATCH']` | Integer -> `/orders?status=PREPARING` |
| **Completed / Delivered Orders** | `deliveredOrders` (`/vendor/dashboard/metrics`) | Orders with `status === 'DELIVERED'` | Integer -> `/orders?status=DELIVERED` |
| **Cancelled Orders** | `cancelledOrders` (`/vendor/dashboard/metrics`) | Orders with `status === 'CANCELLED' \|\| status === 'REJECTED'` | Integer -> `/orders?status=REJECTED_CANCELLED` |
| **Total Sales / Revenue** | `salesOverview.totalRevenue` / `kpis.totalSales` & `grossRevenue` | `Math.round(sum(o.subtotal ?? o.totalAmount))` excluding `CANCELLED` and `REJECTED` orders in selected period | `₹X,XX,XXX` (`en_IN`) + `salesGrowthPct` -> `/reports` |
| **Pending Settlement** | `kpis.pendingSettlement` & `pendingSettlement` (`/vendor/dashboard/metrics`) | `sum(settlement.netPayable ?? settlement.netAmount)` for vendor settlements where `status !== 'PAID'` | `₹X,XX,XXX` (`en_IN`) -> `/earnings` |

---

## 2. Period Growth Calculation (`calcGrowthPct`)
- **Daily** (`ordersFilter=daily` / `salesFilter=daily`): Last **7 days** compared against the preceding 7-day window.
- **Weekly** (`weekly`): Last **8 weeks** compared against the preceding 8 weeks.
- **Monthly** (`monthly`): Last **6 months** compared against the preceding 6 months.
- **Yearly** (`yearly`): Last **4 years** compared against the preceding 4 years.
- **Custom Range** (`*StartDate` + `*EndDate`): Custom span sliced cleanly by 1 / 7 / 30-day buckets (max 12 buckets) compared against the equal-duration immediately preceding window.
- Formula: If `previous <= 0`, returns `current > 0 ? 100 : 0`; otherwise `Number((((current - previous) / previous) * 100).toFixed(1))`.
