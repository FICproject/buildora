# VENDOR INVENTORY FEATURE MAPPING — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `apps/vendor-web/src/pages/inventory/VendorInventoryPage.tsx`
> - `apps/vendor-web/src/store/useVendorInventoryStore.ts`
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts`

---

## 1. Feature Parity Overview

| Vendor Website Feature (`VendorInventoryPage.tsx`) | Flutter Vendor App Module (`/inventory/...`) | Backend Endpoint | Notes |
| --- | --- | --- | --- |
| Inventory KPI summary (`Available Stock`, `Reserved Stock`, `Low Stock Items`, `Out of Stock`) + Admin summary parity (`Total Inventory Products`, `Total Physical Stock`, `In Stock Products`) | `InventoryDashboardSection` inside `VendorInventoryScreen` | `GET /vendor/inventory` (`summary` object + items) | All counts computed server-side |
| Product Inventory List (`Stock Levels` tab) with search, status filter (`ALL`, `IN_STOCK`, `LOW_STOCK`, `OUT_OF_STOCK`, `RESERVED`), pagination | `VendorInventoryScreen` (Dashboard + List) & `/inventory/low-stock`, `/inventory/out-of-stock` | `GET /vendor/inventory` | Scoped strictly to authenticated operational vendor |
| Warehouse-wise stock breakdown (`Warehouse-wise Stock` tab) | `VendorWarehouseStockScreen` (`/inventory/warehouses`) & Product Stock Detail per-location breakdown | `GET /vendor/inventory`, `GET /vendor/warehouses` | Read-only vendor warehouse selection; no warehouse CRUD in Phase 7 |
| Product Stock Details & Per-Location Allocations | `VendorInventoryDetailScreen` (`/inventory/:productId`) | `GET /vendor/inventory` / `GET /vendor/products/:id` + `GET /vendor/inventory/movements?productId=...` | Shows physical, reserved, available, threshold, units, weight, and location ledger |
| Stock Adjustment Modal (`ADD`, `SUBTRACT`, `SET` + quantity + reason) | `StockAdjustmentSheet` / `VendorStockAdjustScreen` with confirmation dialog & dispatch location selector | `POST /vendor/inventory/adjust` | Sends `Idempotency-Key` header; enforces location ownership & reserved floor |
| Stock Movement History (`Stock History` tab) | `VendorStockHistoryScreen` (`/inventory/movements`) | `GET /vendor/inventory/movements` | Supports `productId`, `warehouseId`, `type`, `from`, `to`, pagination; immutable records |
| Low-Stock & Out-of-Stock Alerts | Filtered views + Alert summary + existing `STOCK` notifications in Notifications feed | `GET /vendor/inventory`, `GET /vendor/notifications` | Uses product's backend-configured `lowStockThreshold` |

---

## 2. Backend Gaps Discovered & Fixed During Audit

1. **Missing `assertOperationalVendor(vendor)` on `/vendor/inventory*` & `/vendor/warehouses` (`GET`)**: Enforced across all vendor inventory endpoints so `SUSPENDED` / non-approved KYC accounts cannot access or mutate stock.
2. **Cross-vendor warehouse isolation gap in `GET /vendor/inventory` & `POST /vendor/inventory/adjust`**:
   - `GET /vendor/inventory` previously matched `!w.vendorId || w.vendorId === vendor.id` — tightened to `w.vendorId === vendor.id` so unowned dark stores do not appear as vendor warehouses.
   - `POST /vendor/inventory/adjust` did not validate `warehouseId` ownership (`vendorWarehouses.find(...) || vendorWarehouses[0]`). Fixed to throw `ForbiddenException` / `BadRequestException` if `warehouseId` is not owned by the vendor or belongs to another vendor.
3. **Per-warehouse arithmetic bug in `POST /vendor/inventory/adjust`**: Previously computed `after` from total `prod.stockCount` and wrote total `after` into `prod.warehouseStocks[body.warehouseId]`, clobbering multi-warehouse sums. Aligned with `CompanyAdminController` warehouse allocation math (`prevWhQty -> nextWhQty`, recomputing `nextTotalStock = sum(warehouseStocks)`).
4. **Duplicate stock adjustment protection**: Added `Idempotency-Key` support on `POST /vendor/inventory/adjust` persisted via `idempotencyKey` on `PlatformStockMovementModel` and checked in `vendorStockMovements`.
5. **Authoritative KPI Summary & Filtered/Paginated Response on `GET /vendor/inventory` and `GET /vendor/inventory/movements`**: Added server-computed `summary`, `image`, `productType`, `updatedAt`, `warehouseAllocations[]` per item, plus optional query filters (`status`, `category`, `warehouseId`, `search`, `type`, `from`, `to`, `page`, `limit`). Existing web callers receive backwards-compatible fields cleanly.
