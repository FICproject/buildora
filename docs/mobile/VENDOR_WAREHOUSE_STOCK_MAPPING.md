# VENDOR WAREHOUSE STOCK MAPPING — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/services/company-admin-data.service.ts`

---

## 1. Vendor-Owned Dispatch Location Model

BUILDORA 60 vendors operate their own dispatch warehouses / pickup depots (`vendorWarehouses`, filtered strictly by `wh.vendorId === vendor.id`).

1. **Data Representation on Product**:
   - `warehouseStocks: Record<string, number>`: physical units stored per `warehouseId`.
   - `warehouseReservedStocks: Record<string, number>`: reserved order units per `warehouseId`.
   - `warehouseAllocations[]` returned in `GET /vendor/inventory`:
     - `warehouseId`, `warehouseName`, `city`, `pincode`, `isPrimary`, `isActive`
     - `physicalQty`, `reservedQty`, `availableQty`, `status`
2. **Product-to-Location Scoping Rules**:
   - A product is linked ONLY to dispatch locations present in `warehouseStocks` (or its assigned `product.warehouseId` / primary vendor location when migrating legacy single-location products).
   - **Never** display stock for unrelated locations or another vendor's warehouses.
   - Location filtering (`?warehouseId=`) in `GET /vendor/inventory` shows only SKUs actually stocked/linked at that dispatch location.
3. **Phase 7 Scope Separation**:
   - Warehouses are read-only in Phase 7 (`GET /vendor/warehouses` and `GET /vendor/inventory`). Creating, editing, or deleting warehouses belongs strictly to Phase 8.
