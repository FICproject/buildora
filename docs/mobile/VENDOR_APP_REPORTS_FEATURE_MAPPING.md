# BUILDORA 60 Vendor Mobile App — Reports Feature Parity Mapping (Phase 12)

## 1. Vendor Website to Vendor Mobile App Parity

| Domain | Vendor Website (`VendorReportsPage.tsx`) | Vendor Mobile App (`VendorReportsScreen`) | Status |
| :--- | :--- | :--- | :--- |
| **Analytics Overview KPIs** | Total Revenue, Orders, AOV, Low/Out-of-Stock cards (`dateRange`) | Full KPI dashboard: Total Sales, Total Orders, Completed, Pending, Cancelled, Gross Revenue, Eligible Vendor Earnings, Pending Settlement, Best Selling Products, Low Stock Products, Repeat Customer Trends, Last Updated timestamp | Enhanced Parity |
| **Date Filters** | `7d`, `30d`, `90d` dropdown | `Today`, `Yesterday`, `Last 7 Days`, `Last 30 Days`, `This Month`, `Previous Month`, `Custom Range`, `All Time` + Period Comparison (when bounded) | Enhanced Parity |
| **Sales Reports** | Daily bar chart + Top categories (`VendorReportsPage` `SALES` tab) | Time-series trend chart (`daily`/`weekly`/`monthly`), Sales by Category, Sales by Product, Sales by Warehouse, Paginated Sales Order Ledger | Enhanced Parity |
| **Brand Overview** | `BRANDS` tab via `/vendor/analytics/brands` | Reused in Overview/Sales & Dashboard (`/analytics/brands`) | Full Parity |
| **Order Reports** | `ORDERS` tab reading `useVendorOrderStore` | Backend-filtered Order Summary by status (`NEW`, `ACCEPTED`, `PREPARING`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `CANCELLED`, `REJECTED`), status distribution donut chart, search, date filter, paginated list | Enhanced Parity |
| **Revenue & Financial Reports** | `SETTLEMENTS` tab reading `useVendorSettlementStore` | Integrates Phase 11 summary & settlements: Gross Sales, Gross Order Value, Commission, TDS, Refunds, Eligible Earnings, Pending vs Completed Settlement, Financial Breakdown chart, UTR/references | Full Parity |
| **Product Performance** | `PRODUCTS` tab showing category revenue only | Server-filtered Product Performance (`Total Active`, `Approved`, `Pending Approval`, `Rejected`), ranked by Sales or Units Sold, search, category filter, tap -> `/products/:id` | Enhanced Parity |
| **Inventory & Warehouse Reports** | `INVENTORY` tab reading `useVendorInventoryStore` | Server-filtered Inventory Health (`In Stock`, `Low Stock`, `Out of Stock`, `Reserved`, `Available`), Stock Movements summary, plus Warehouse-wise breakdown (`SKUs`, `Physical`, `Reserved`, `Available`, `Low/Out Stock`, `Orders`, `Sales`) | Enhanced Parity |
| **Cancellations & Refunds** | Spread across `VendorReturnsPage.tsx` and `VendorEarningsPage.tsx` | Dedicated read-only report tab distinguishing Cancellations vs Rejections vs Return Refund lifecycle (`INITIATED`, `PROCESSING`, `COMPLETED`, `FAILED`) | Enhanced Parity |
| **Report Export** | Client-side CSV export (`buildora_vendor_report_<range>.csv`) in `VendorReportsPage.tsx` | Matches Web CSV export for authenticated vendor's backend-fetched sales data via `path_provider` + `share_plus`. Backend PDF/Excel report export API does not exist (documented gap). | Parity + Honest Gap |

## 2. Read-Only Enforcement
- Reports module NEVER modifies order statuses, inventory stock, warehouse allocations, product approval states, commission rates, or cancellation/refund statuses.
