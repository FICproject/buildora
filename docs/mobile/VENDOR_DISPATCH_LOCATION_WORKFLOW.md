# VENDOR DISPATCH LOCATION WORKFLOW — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`

---

## 1. Ownership & Multi-Location Lifecycle

1. **Vendor-Owned Model**: Every dispatch location carries `ownershipType: 'VENDOR_OWNED'` and `vendorId: vendor.id`. BUILDORA 60 owns zero vendor warehouses.
2. **Registered Business Address Fallback**:
   - When creating a warehouse with `locationSource: 'registeredBusinessAddress'`, backend populates `address`, `city`, `district`, `state`, `pincode`, and `country` from `extractVendorBusinessAddress(vendor)`.
   - When a vendor has zero separate warehouses during checkout/fulfilment, `FulfilmentLifecycleService.resolveVendorPickupWarehouse` falls back safely to the vendor's registered business address (`vwh-addr-${vendor.id}`).
3. **Default (`isPrimary`) Location Rules**:
   - First warehouse created by a vendor defaults to `isPrimary: true`.
   - Switching `isPrimary: true` requires the target warehouse to be `ACTIVE` and clears `isPrimary` on all other warehouses belonging only to that vendor.
   - Changing `isPrimary` affects **only future default selections** — existing orders, confirmed pickups, and existing product stock allocations remain untouched.
4. **Deactivation & Deletion Guards**:
   - Deactivating (`isActive: false`) is blocked (`400`) if open unfulfilled orders (`!DELIVERED/CANCELLED/REJECTED`) or reserved stock (`warehouseReservedStocks[id] > 0`) are attached to that location, or if it is the vendor's only active default while orders exist.
   - Attempting `DELETE /vendor/warehouses/:id` on a warehouse with historical shipments/orders or stocked SKUs preserves records by marking it `INACTIVE` (`deactivatedInstead: true`) rather than deleting it.
