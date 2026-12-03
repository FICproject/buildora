# VENDOR PICKUP LOCATION RULES — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`
> - `services/backend/api/src/modules/orders/utils/checkout-pricing.util.ts`

---

## 1. Order Fulfilment & Delivery Partner Pickup Contract

1. **Fulfilment Resolution (`resolveVendorPickupWarehouse`)**:
   - Filters `vendorWarehouses` strictly to `w.vendorId === vendorId && w.ownershipType !== 'LEGACY_PLATFORM'` and active status (`w.isActive !== false && w.status !== 'INACTIVE'`).
   - Resolves preferred `warehouseId` (if product/order specifies one) or active primary (`isPrimary === true`) warehouse, falling back to `extractVendorBusinessAddress(vendor)` only when the vendor has no separate warehouses.
2. **Historical Address Immutability**:
   - Confirmed orders and active shipments snapshot `pickupWarehouseId`, `pickupWarehouseName`, and `pickupAddress` (`addressSnapshot`).
   - Updating a warehouse address or changing default `isPrimary` applies only to newly created/eligible orders and never overwrites confirmed pickup snapshots on historical shipments or Delivery Partner assignments.
3. **Multi-Vendor Order Isolation**:
   - Split vendor orders retain independent `pickupWarehouseId` and `pickupAddress` per vendor without leaking another vendor's dispatch details.
4. **Coordinate / Map Handling**:
   - Optional `latitude` / `longitude` numeric fields are validated strictly (`-90..90`, `-180..180`) when entered; no paid external map provider or fabricated coordinates are introduced.
