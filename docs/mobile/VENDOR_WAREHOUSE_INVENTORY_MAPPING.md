# VENDOR WAREHOUSE INVENTORY MAPPING — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `mobile/vendor-app/lib/features/inventory/` (Phase 7)

---

## 1. Phase 7 Inventory-to-Warehouse Synchronization Guarantees

1. **Zero Automatic Stock Creation**: Creating a new warehouse initializes zero fake inventory (`skuCount: 0, totalUnits: 0`); products must be explicitly stocked or adjusted at that warehouse via Phase 7 Inventory Adjustment or Product Creation.
2. **Zero Silent Stock Migration on Address/Default Edit**: Editing a warehouse's address, PIN code, contact details, or switching `isPrimary` does not alter any product's `warehouseStocks[id]` or move units between locations.
3. **Location-Scoped Inventory Navigation**:
   - `VendorWarehouseDetailScreen` queries `GET /vendor/inventory?warehouseId=:id` via `InventoryRepository` to display actual SKUs stocked at that specific warehouse (`physicalQty`, `reservedQty`, `availableQty`, `status`), with deep-link navigation to `/inventory/:productId` and `/inventory?warehouseId=:id`.
4. **Deactivated Location Rules**:
   - Warehouses with open orders (`vendorOrders`) or reserved stock (`warehouseReservedStocks[id] > 0`) cannot be deactivated until resolved.
   - Deactivated warehouses remain visible with `INACTIVE` badge and retain their historical inventory & movement records without deletion.
