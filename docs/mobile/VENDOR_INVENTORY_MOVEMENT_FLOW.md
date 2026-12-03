# VENDOR INVENTORY MOVEMENT FLOW — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `services/backend/api/src/modules/orders/services/order-sync.service.ts`
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/database/platform-persistence.service.ts` (`PlatformStockMovementSchema`)

---

## 1. Movement Record Structure (`PlatformStockMovement`)

Every physical stock mutation or order reservation writes an append-only immutable record:
- `id`: Unique transaction ID (`sm-...` / `stk-...`)
- `vendorId`: Owning vendor
- `productId`, `productName`, `sku`
- `warehouseId`, `warehouseName`: Affected dispatch location
- `type`: `INWARD`, `OUTWARD`, `ADJUSTMENT`, `DISPATCH`, `RETURN`, `DAMAGED`
- `quantityDelta`: Signed change (`+qty`, `-qty`, or `0` for reservation holds)
- `quantityBefore`, `quantityAfter`
- `reason`, `referenceNumber` (order number e.g. `ORD-...` or `ADJ-...`)
- `performedBy`: Vendor email/name, `Checkout Engine`, `Payment Verification`, `Order Sync Engine`, `Vendor Rejection Release`, or Company Admin email
- `idempotencyKey`: Deduplicates retried `POST /vendor/inventory/adjust` calls
- `createdAt`: ISO-8601 UTC timestamp

---

## 2. Order Lifecycle & Stock Synchronization Verification

| Lifecycle Event | Handler in `order-sync.service.ts` | Stock & Ledger Effect | Idempotency / Oversell Guard |
| --- | --- | --- | --- |
| Customer checkout (COD / instant confirmed) | `resolveAndApplyOrderStock(items, { reserveOnly: false })` | Deducts `stockCount` & `variant.stock`, emits `inventory.updated`, records `OUTWARD` ledger entry | Validates `qty <= availableStock` (`stockCount - reservedStock`) atomically before mutating |
| Customer checkout (Online Payment Pending) | `resolveAndApplyOrderStock(items, { reserveOnly: true })` | Increments `reservedStock += qty`, updates `inStock`, records reservation `ADJUSTMENT` (`quantityDelta: 0`) | Validates `qty <= availableStock` before reserving |
| Payment Confirmed | `commitReservedOrderStock(order)` | Only when `order.stockReservedOnly === true`: subtracts `qty` from `stockCount` & `reservedStock`, flips `stockReservedOnly = false`, records `OUTWARD` | Guarded by `if (!order.stockReservedOnly) return;` -> cannot deduct twice |
| Pre-dispatch Cancellation / Failed Payment / Vendor Reject Split | `releaseOrderStock(order)` / `releaseVendorOrderSplitStock(vendorOrder)` | Restores `reservedStock` (if `wasReservedOnly`) OR restores `stockCount` (`RETURN` ledger entry), emits `inventory.updated` | Guarded by `if (order.stockReleased) return;` & `if (vendorOrder.stockReleased) return;` -> never restores twice |

All ledger rows are immutable (`GET /vendor/inventory/movements`): Flutter provides search, movement-type filtering, warehouse filtering, date-range filtering, and pagination without any edit/delete UI.
