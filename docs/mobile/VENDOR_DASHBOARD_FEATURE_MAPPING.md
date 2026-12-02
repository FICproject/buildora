# BUILDORA 60 Vendor Mobile App — Phase 5 Dashboard Feature Mapping

> **Phase 5 Deliverable (1/3)** | **Primary References**: `apps/vendor-web/src/pages/dashboard/VendorDashboardPage.tsx`, `OrdersOverviewCard.tsx`, `SalesOverviewCard.tsx`, `ProductBrandOverviewCard.tsx`, `TopBrandsCard.tsx`, `AnalyticsDrilldownDrawer.tsx`, `VendorHeader.tsx`, `VendorSidebar.tsx`

---

## 1. Website-to-Mobile Dashboard Parity Matrix

| Dashboard Section | `apps/vendor-web` Implementation | Flutter Mobile Implementation (`mobile/vendor-app`) | Phase 5 Parity Status |
|---|---|---|---|
| **A. Dashboard Header** | Store Name, User/Store Avatar (`logoUrl`), Approval status, Quick Search (`ORD`/`BLD` -> Orders, else Products), Notification Bell + Unread Badge, Profile shortcut | Business Name + Store Name + Store Logo (`CachedNetworkImage` / fallback monogram) + Welcome greeting + Verification Pill (`Approved`) + Unread Notification Bell (`/notifications`) + Profile Shortcut (`/business-profile`) + Quick Search action | **Full Parity** |
| **B. Hero KPI Summary Grid** | Row 1 (6 Cards): Total Orders (+growth %), Total Sales (₹ +growth %), Total Products (+growth %), Total Brands (Gold accent), Active Products, Low Stock | 2-column responsive KPI grid showing Total Orders, Total Sales (INR `₹`), Total Products, Total Brands (Gold highlight), Active Products, Low Stock + backend growth percentages (`+X%` / `-X%`) & tap-to-navigate destination | **Full Parity** |
| **B2. Extended Order & Approval KPIs** | Backend `/vendor/dashboard/metrics` (17 KPIs) | Secondary KPI chips/cards sourced from `/vendor/dashboard/metrics`: Pending Product Approvals, Rejected Products, Pending/New Orders, Processing Orders, Dispatched Orders, Completed/Delivered Orders, Cancelled Orders, Pending Settlement | **Full Backend Parity** |
| **C. Sales & Order Analytics** | `OrdersOverviewCard` (Bar chart + Daily/Weekly/Monthly/Yearly + Custom Date Range + Drilldown Drawer) & `SalesOverviewCard` (Area/Line chart + Daily/Weekly/Monthly/Yearly + Custom Date Range + Drilldown Drawer) | Native custom-painted `OrdersOverviewChartCard` (interactive bars + period selector + custom date-range picker) & `SalesOverviewChartCard` (area/line trend + period selector + custom date-range picker). Tapping any bar/point opens `AnalyticsDrilldownSheet` (`/vendor/analytics/bucket-details`) | **Full Parity** |
| **C2. Product & Brand Insights** | `ProductBrandOverviewCard` (Active/Inactive Product & Brand donuts) & `TopBrandsCard` (Ranked contribution bars) | `ProductBrandOverviewCard` (custom-painted interactive donut charts + filter shortcuts) & `TopBrandsCard` (ranked top-4 brand sales bars) | **Full Parity** |
| **D. Recent Orders** | `Recent Orders` table (5 recent orders from `/vendor/orders`) + `Orders Requiring Action` feed | Mobile-first `RecentOrdersSection`: shows Order Number, created date, permitted Customer Name, item summary, `₹` Order Amount, Payment Status badge, Order Status badge, tap -> `/orders/:orderId`, `View All` -> `/orders` | **Full Parity** |
| **E. Recent Product Activity** | `Low Stock Alerts` + `/vendor/products` recent catalog feed | `RecentProductActivitySection`: displays recent products across `PENDING_APPROVAL`, `APPROVED`, `REJECTED`, and `DRAFT` states with approval remarks & `LOW_STOCK` indicators; `View All` -> `/products` | **Full Parity** |
| **F. Recent Settlements & Alerts** | `Recent Payments` card (`/vendor/settlements`) & `Important Notifications` (`/vendor/notifications`) | `RecentSettlementsSection` (net payable & payout status, `View All` -> `/earnings`) + `LowStockAlertsSection` (`/inventory?status=LOW_STOCK`) + Notification summary badge | **Full Parity** |
| **G. Quick Actions** | Sidebar links + Dashboard card links (`Products`, `Inventory`, `Orders`, `Warehouses`, `Earnings`) | Mobile `QuickActionsBar`: Add Product (`/products`), Manage Products (`/products`), Manage Inventory (`/inventory`), Manage Orders (`/orders`), Manage Dispatch Locations (`/warehouses`), Payments & Settlements (`/earnings`) | **Full Parity** |
| **H. Mobile Shell & Nav** | `VendorSidebar` (4 groups) + `VendorHeader` | `VendorShellScaffold` with 5-destination `BottomNavigationBar` (Overview, Orders with live badge, Products, Inventory, More Sheet) | **Full Mobile Adaptation** |

---

## 2. Explicit Scope Boundaries (Phase 5)
- **In Scope**: Read-only business KPIs, analytics charts, period & date-range filters, drilldown pagination, recent orders feed, recent product activity feed, low-stock & notification badges, quick action navigation shortcuts, real-time Socket.IO `/realtime` dashboard auto-refresh, and strict account-status access control.
- **Excluded (Phases 6–15)**: Product creation/editing forms, product approval moderation, inventory stock mutations (`POST /vendor/inventory/adjust`), warehouse CRUD, order status mutation buttons (Note: legacy website `Dispatch` button on Dashboard is intentionally omitted per backend `403` compliance rule), and payout withdrawal forms. Destination routes for future phases point cleanly to the Phase-labeled routes already registered in `AppRouter`.
