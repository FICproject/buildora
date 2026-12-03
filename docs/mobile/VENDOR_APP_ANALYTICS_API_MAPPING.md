# BUILDORA 60 Vendor Mobile App — Analytics & Report API Mapping (Phase 12)

## 1. Backend Endpoints Integrated

| Report Section | Endpoint | Parameters | Security / Isolation | Source |
| :--- | :--- | :--- | :--- | :--- |
| **Overview Dashboard** | `GET /vendor/reports/overview` | `?period=&dateFrom=&dateTo=` | `resolveStrictAuthenticatedVendor` + `assertOperationalVendor` | Existing `VendorController` hardened |
| **Dashboard KPIs & Series** | `GET /vendor/dashboard/metrics`<br>`GET /vendor/analytics/overview` | `?period=&dateFrom=&dateTo=`<br>`?ordersFilter=&salesFilter=&...` | Strict vendor JWT + operational check | Reused from Phase 5 (hardened period support) |
| **Sales Report** | `GET /vendor/reports/sales` | `?period=&dateFrom=&dateTo=&granularity=&category=&warehouseId=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor`, `o.vendorId === vendor.id` | Existing `VendorController.getSalesReport` upgraded |
| **Order Reports** | `GET /vendor/orders` | `?status=&search=&dateFrom=&dateTo=&page=&limit=` | Strict vendor JWT + dedup `${orderNumber}::${vendorId}` | Reused from Phase 9 (`summaryCounts` + `periodSummaryCounts`) |
| **Revenue & Financial Reports** | `GET /vendor/settlements/summary`<br>`GET /vendor/settlements` | `?period=&dateFrom=&dateTo=`<br>`?status=&search=&dateFrom=&dateTo=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor` + masked bank | Reused from Phase 11 |
| **Product Performance** | `GET /vendor/reports/products` | `?period=&dateFrom=&dateTo=&category=&status=&search=&sort=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor` | Added under existing `VendorController` `/vendor/reports/*` |
| **Inventory Reports** | `GET /vendor/inventory`<br>`GET /vendor/inventory/movements` | `?status=&category=&warehouseId=&search=&page=&limit=`<br>`?warehouseId=&type=&from=&to=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor` | Reused from Phase 7 |
| **Warehouse-Wise Reports** | `GET /vendor/reports/warehouses` | `?period=&dateFrom=&dateTo=&status=&search=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor`, owned `vendorWarehouses` only | Added under existing `VendorController` `/vendor/reports/*` |
| **Cancellation & Refund Reports** | `GET /vendor/reports/cancellations-refunds` | `?period=&dateFrom=&dateTo=&type=&refundStatus=&search=&page=&limit=` | Strict vendor JWT + `assertOperationalVendor` | Added under existing `VendorController` `/vendor/reports/*` |

## 2. Export API Audit
- `GET /vendor/invoices/:id/pdf` exists for individual legal GST Tax Invoices.
- `GET /vendor/products/export` exists for catalog export.
- **Missing Backend Capability**: There is NO `GET /vendor/reports/export` endpoint for PDF or Excel analytics exports in `services/backend/api`. Per Phase 12 guidelines, no unapproved export backend is invented; Flutter provides CSV export matching `VendorReportsPage.tsx` and clearly indicates PDF/Excel export unavailability.
