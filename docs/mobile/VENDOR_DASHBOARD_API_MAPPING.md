# BUILDORA 60 Vendor Mobile App — Phase 5 Dashboard API Mapping

> **Phase 5 Deliverable (2/3)** | **Verified Backend Sources**: `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`, `vendor-analytics.service.ts`

---

## 1. Reused Backend APIs (Strict Vendor Isolation via JWT)

| Endpoint | Method | Query Params | Response Payload | Used For |
|---|---|---|---|---|
| `/vendor/analytics/overview` | `GET` | `ordersFilter`, `salesFilter` (`daily\|weekly\|monthly\|yearly`), `ordersStartDate`, `ordersEndDate`, `salesStartDate`, `salesEndDate` | `{ success, data: { kpis, ordersOverview, salesOverview, productBrandOverview, topBrandsBySales } }` | Primary Dashboard KPIs, Orders Overview Bar Series, Sales Overview Trend Series, Product/Brand Donuts, Top Brands |
| `/vendor/dashboard/metrics` | `GET` | `period` (`today\|yesterday\|7d\|30d\|all`) | `{ success, data: { totalProducts, activeProducts, pendingApprovalProducts, rejectedProducts, totalOrders, newOrders, processingOrders, shippedOrders, dispatchedOrders, deliveredOrders, cancelledOrders, grossRevenue, netEarnings, pendingSettlement, completedPayouts, lowStockCount, outOfStockCount, returnRequests, customerRating, reviewCount } }` | Extended Approval, Order Status & Financial KPI cards (matches all Phase 5 Section 3B KPIs) |
| `/vendor/analytics/bucket-details` | `GET` | `startIso`, `endIso`, `metric` (`orders\|sales`), `page`, `limit` | `{ success, data: { total, page, limit, totalPages, totalRevenue, items } }` | Bar / chart point tap Drilldown Bottom Sheet |
| `/vendor/orders` | `GET` | `page=1`, `limit=5` | `{ success, total, page, limit, totalPages, summaryCounts, data }` | Recent Orders section (paginated to top 5) + live Orders badge (`summaryCounts`) |
| `/vendor/products` | `GET` | `page=1`, `limit=6` *(new optional non-breaking pagination params)* | `{ success, total, page, limit, totalPages, data }` | Recent Product Activity section (avoiding full catalog download) |
| `/vendor/settlements` | `GET` | — | `{ success, data: VendorSettlement[] }` | Recent Payments summary snippet (top 4 recent settlements, graceful fallback if empty) |
| `/vendor/notifications` | `GET` | — | `{ success, unreadCount, data }` | Header notification badge count + important alerts count |
| `/vendor/auth/me` | `GET` | — | `{ success, status, redirectTo, vendor }` | Live verification of vendor approval/suspension status |

---

## 2. Backend Security & Pagination Gaps Identified During Audit

### Gap A: Dashboard/Analytics Access Control for Non-Approved / Suspended / Disabled Vendors
- **Observation**: `resolveStrictAuthenticatedVendor(authHeader)` in `vendor.controller.ts` validates JWT authenticity and scopes queries by `vendor.id` (cross-vendor isolation works), **but did not reject** `DRAFT`, `SUBMITTED`, `UNDER_REVIEW`, `RESUBMISSION_REQUIRED`, `REJECTED`, `SUSPENDED`, or `DISABLED` vendor tokens when hitting `/vendor/dashboard/metrics`, `/vendor/dashboard/charts`, `/vendor/analytics/overview`, `/vendor/analytics/bucket-details`, or `/vendor/analytics/brands`.
- **Minimal Compatible Fix in `vendor.controller.ts`**:
  - Added helper `assertOperationalVendor(vendor)` checking `['APPROVED', 'ACTIVE'].includes(String(vendor.status || vendor.approvalStatus || '').toUpperCase())` (and rejecting `SUSPENDED` / `DISABLED` / `DEACTIVATED` or unapproved statuses with `403 ForbiddenException`).
  - Applied `assertOperationalVendor(vendor)` to `/vendor/dashboard/metrics`, `/vendor/dashboard/charts`, `/vendor/analytics/overview`, `/vendor/analytics/bucket-details`, and `/vendor/analytics/brands`.
  - Verified zero impact on `apps/vendor-web` because `ProtectedRoute.tsx` already restricts operational routes to `APPROVED` / `ACTIVE`.

### Gap B: Unpaginated `GET /vendor/products` Payload
- **Observation**: `GET /vendor/products` previously returned all vendor SKUs with no `page` / `limit` support. Phase 5 Section 8 requires avoiding full-collection transfers into Flutter.
- **Minimal Compatible Fix in `vendor.controller.ts`**:
  - Added optional `@Query('page')` and `@Query('limit')` parameters to `GET /vendor/products`.
  - When omitted (as in existing `apps/vendor-web` calls), behavior is 100% unchanged (`total` + full `data` array). When passed (`?page=1&limit=6`), returns the sliced `data` window plus `page`, `limit`, and `totalPages` alongside `total`.

---

## 3. Authentication, Ownership & Client Guards
- Every request passes `Authorization: Bearer <accessToken>` and `X-Tenant-ID` via `ApiClient` interceptors.
- Never sends a client-supplied `vendorId` as authorization proof; all backend queries filter strictly by `vendor.id` derived from the verified JWT.
- Flutter `RouteGuards.resolveRedirect` + `VendorDashboardRepository` enforce operational status (`VendorAccountStatus.approved`) on entry and redirect `DRAFT` / `PENDING_REVIEW` / `NEEDS_CHANGES` / `REJECTED` / `SUSPENDED` / `DISABLED` vendors immediately.
- Real-time Socket.IO `/realtime` listener triggers debounced refresh on `order.*`, `product.*`, `inventory.updated`, `settlement.status.updated`, `notification.created`, and `vendor.application.*`.
