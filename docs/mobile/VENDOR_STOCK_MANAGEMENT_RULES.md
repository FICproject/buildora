# VENDOR STOCK MANAGEMENT RULES — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/orders/services/order-sync.service.ts`
> - `services/backend/api/src/modules/company-admin/services/company-admin-data.service.ts`

---

## 1. Stock Arithmetic & Availability Invariants

1. **Physical Stock (`stockCount`)**: Total physical inventory across all vendor-owned dispatch locations (`sum(warehouseStocks)`).
2. **Reserved Stock (`reservedStock`)**: Units allocated to open or payment-pending customer orders (`0 <= reservedStock <= stockCount`).
3. **Available Stock (`availableStock`)**:
   - Formula: `availableStock = max(0, stockCount - reservedStock)` (computed per product and per warehouse: `max(0, warehousePhysical - warehouseReserved)`).
4. **Stock Health Status Derivation** (`lowStockThreshold` defaults to `10` only when absent on legacy product records):
   - `availableStock == 0` → `OUT_OF_STOCK`
   - `availableStock <= lowStockThreshold` → `LOW_STOCK`
   - `availableStock > lowStockThreshold` → `IN_STOCK`

---

## 2. Stock Adjustment Rules (`POST /vendor/inventory/adjust`)

1. **Permitted Types**: `ADD` (increase), `SUBTRACT` (decrease), `SET` (explicit physical count at selected location).
2. **Negative Stock Guard**:
   - `quantity < 0` or NaN/non-finite rejected (`400 Bad Request`).
   - `ADD` / `SUBTRACT` require `quantity > 0`.
   - `SUBTRACT` where `quantity > warehousePhysicalQty` rejected (`400 Bad Request`).
3. **Reserved Stock Floor Guard**:
   - Never allow physical stock at a warehouse to drop below `warehouseReservedQty`, nor total `stockCount` below `reservedStock` (`400 Bad Request`).
4. **Reason Requirement**:
   - Adjustment reason required (trimmed non-empty text, minimum 3 characters on mobile + sanitized).
5. **Approval & Ownership Guard**:
   - Vendor must own the product (`prod.vendorId === vendor.id`) and warehouse (`wh.vendorId === vendor.id`).
   - Suspended / non-approved vendors receive `403`.
6. **Construction Material Units**:
   - Displays exact configured `unit` (`Bags`, `Pieces`, `Kg`, `Tons`, `Meters`, `Feet`, `Boxes`, `Bundles`, `Litres`, `Coil`, `Sq.Ft`, `Sheet`, `Pair`) and `packSize` / `weightGrams` without implicit unit conversion.
   - Integer quantities validated cleanly when product unit requires discrete counts.
7. **Duplicate Submission Prevention**:
   - Mobile generates a fresh `Idempotency-Key` UUID per adjustment session/dialog and reuses it across network retries for that exact adjustment; resets once confirmed or cancelled.
