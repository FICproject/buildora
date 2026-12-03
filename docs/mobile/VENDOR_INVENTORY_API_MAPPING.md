# VENDOR INVENTORY API MAPPING — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `apps/vendor-web/src/services/vendorApi.ts`

All endpoints are hosted under `/api/v1` and protected by Bearer JWT + `assertOperationalVendor(vendor)` + strict vendor/product/warehouse ownership checks.

---

## 1. Reused & Enhanced Endpoints

| Purpose | Method & Path | Query / Headers | Response Payload | Notes |
| --- | --- | --- | --- | --- |
| Inventory dashboard, stock list & summary | `GET /vendor/inventory` | Optional `?status=&category=&warehouseId=&search=&page=&limit=` | `{ success, total, page?, limit?, totalPages?, summary: InventorySummary, data: InventoryItem[] }` | Computes `availableStock = max(0, stockCount - reservedStock)`, `status`, and per-warehouse `warehouseAllocations[]` |
| Adjust stock at dispatch location | `POST /vendor/inventory/adjust` | Header `Idempotency-Key: <uuid>`; Body `{ productId, adjustmentType: 'ADD' \| 'SUBTRACT' \| 'SET', quantity, reason, warehouseId?, movementType?, referenceNumber? }` | `{ success, idempotentReplay?, message, data: { productId, newStock, availableStock, reservedStock, inStock, warehouseId, warehouseAllocations, movement } }` | Atomic update, syncs customer catalog + MongoDB + emits `inventory.updated` + low-stock `STOCK` notification |
| Fetch stock movement ledger | `GET /vendor/inventory/movements` | Optional `?productId=&warehouseId=&type=&from=&to=&page=&limit=` | `{ success, count, total, page?, limit?, totalPages?, data: StockMovement[] }` | Strictly scoped to `m.vendorId === vendor.id`; chronological newest-first |
| Fetch vendor-owned dispatch locations (read-only) | `GET /vendor/warehouses` | Auth Header | `{ success, data: VendorWarehouse[] }` | Used strictly read-only to list vendor-owned dispatch locations |
| Fetch product details (for unit/dimensions/approval checks) | `GET /vendor/products/:id` | Auth Header | `{ success, data: VendorProduct }` | Used when viewing deep metadata on Stock Details |

> **No duplicate collections or duplicate inventory services created.** Existing `PlatformProductModel` and `PlatformStockMovementModel` schemas are reused.
