# VENDOR WAREHOUSE FEATURE MAPPING — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `apps/vendor-web/src/pages/warehouses/VendorWarehousesPage.tsx`
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts`
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`

---

## 1. Feature Parity & Architecture Overview

| Vendor Website Capability (`VendorWarehousesPage.tsx`) | Flutter Vendor App Module (`/warehouses/...`) | Backend Endpoint | Notes |
| --- | --- | --- | --- |
| Registered business address awareness + backend `extractVendorBusinessAddress` | Banner & pre-fill toggle on Add Warehouse (`Use Registered Business Address`) | `GET /vendor/warehouses` (`registeredBusinessAddress`) | Registered business address acts as default pickup fallback when no separate warehouse exists |
| Warehouse summary KPIs | Dashboard cards on `VendorWarehousesScreen` (`Total`, `Active`, `Inactive`, `Pending Verification`, `Approved`, `Rejected`, `Default Location`) | `GET /vendor/warehouses` (`summary` object) | Computed authoritatively on server; tapping cards filters list |
| Vendor-owned warehouse list + search + filters | `VendorWarehousesScreen` (`/warehouses`) | `GET /vendor/warehouses` | Scoped strictly to `w.vendorId === vendor.id`; filters `ALL`, `ACTIVE`, `INACTIVE`, `PENDING_VERIFICATION`, `APPROVED`, `REJECTED` |
| Warehouse details + stock + pickup availability | `VendorWarehouseDetailScreen` (`/warehouses/:warehouseId`) | `GET /vendor/warehouses`, `GET /vendor/inventory?warehouseId=...` | Connects directly to Phase 7 location inventory; displays verification remarks if any |
| Add new warehouse | `VendorWarehouseFormScreen` (`/warehouses/new`) | `POST /vendor/warehouses` | Supports Basic Info, Address & Coordinates, Operational Hours/Pickup Availability, Review before submit |
| Edit existing warehouse | `VendorWarehouseFormScreen` (`/warehouses/:warehouseId/edit`) | `PUT /vendor/warehouses/:id` | Preserves ownership & historical order/inventory links; strips verification fields |
| Set Default Dispatch Location (`isPrimary`) | Confirmation dialog -> set default action on detail/list | `PUT /vendor/warehouses/:id` (`{ isPrimary: true }`) | Cannot set inactive location as primary; never rewrites historical orders or moves stock |
| Activate / Deactivate / Delete warehouse | Action buttons + safety checks | `PUT /vendor/warehouses/:id` (`{ isActive }`), `DELETE /vendor/warehouses/:id` | Backend auto-deactivates instead of deleting when shipments/orders exist, and blocks deactivating warehouses with open active orders or reserved stock |

---

## 2. Backend Gaps Discovered & Fixed During Audit

1. **`deleteWarehouse` array re-binding bug (`vendor.controller.ts`)**: Used `vendorWarehouses = vendorWarehouses.filter(...)`, breaking shared references imported by `CompanyAdminController`, `FulfilmentLifecycleService`, and `checkout-pricing.util.ts`. Fixed to mutate in place via `splice`.
2. **Missing `assertOperationalVendor(vendor)` on `POST/PUT/DELETE /vendor/warehouses`**: Enforced consistently across all warehouse write endpoints.
3. **Unsafe deactivation / deletion / default primary checks**:
   - Prevented setting an `INACTIVE` location as `isPrimary: true`.
   - Blocked deactivation (`isActive: false`) when open unfulfilled `vendorOrders` (`!['DELIVERED', 'CANCELLED', 'REJECTED']`) or reserved product stock (`warehouseReservedStocks[id] > 0`) depend on the location.
   - Added inventory-stock reference check on `deleteWarehouse` (`skuCount > 0` / `warehouseStocks[id] > 0` deactivates safely instead of hard-deleting and stranding inventory).
4. **Expanded warehouse fields & server KPI summary**: Preserved optional `addressLine2`, `landmark`, `district`, `locationType`, `email`, `description`, `operatingDays`, `openingTime`, `closingTime`, `pickupAvailable`, `loadingInstructions`, `latitude`, `longitude`, while stripping client-supplied verification fields (`verificationStatus`, `verifiedBy`, `verifiedAt`, `rejectionReason`).
