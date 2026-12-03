# VENDOR WAREHOUSE API MAPPING — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `apps/vendor-web/src/services/vendorApi.ts`

All endpoints are served under `/api/v1`, authenticated with Bearer JWT (`resolveStrictAuthenticatedVendor` + `assertOperationalVendor`), and strictly scoped to `warehouse.vendorId === vendor.id`.

---

## 1. Endpoints Reused & Enhanced

| Purpose | Method & Path | Query / Request Body | Response Contract | Notes |
| --- | --- | --- | --- | --- |
| List vendor warehouses, KPI summary & registered address | `GET /vendor/warehouses` | Optional `?status=&search=&page=&limit=` | `{ success, total, summary, registeredBusinessAddress, data: Warehouse[], darkStores }` | Enriches each warehouse with `skuCount`, `totalUnits`, `reservedUnits`, `verificationStatus`, `status` |
| Add vendor dispatch warehouse | `POST /vendor/warehouses` | JSON (`name`, `locationType`, `address`, `addressLine2?`, `landmark?`, `city`, `district?`, `state`, `pincode`, `country`, `contactPerson`, `phone`, `email?`, `description?`, `operatingDays?`, `openingTime?`, `closingTime?`, `pickupAvailable`, `loadingInstructions?`, `latitude?`, `longitude?`, `isPrimary`, `locationSource`) + optional `Idempotency-Key` | `{ success, message, data: Warehouse }` | Duplicate name rejected (`400`); supports registered business address source |
| Update / Set Default / Toggle Active | `PUT /vendor/warehouses/:id` | JSON partial editable fields, `{ isPrimary: true }`, or `{ isActive: bool }` | `{ success, message, data: Warehouse }` | Enforces ownership (`403`), active status check before `isPrimary`, and active-order/reserved check before deactivation |
| Delete (or auto-deactivate) warehouse | `DELETE /vendor/warehouses/:id` | Path `:id` | `{ success, deactivatedInstead?, message }` | Auto-deactivates if historical orders/shipments/stock exist; deletes only if unused & non-primary |
| Location Pincode auto-fill | `GET /vendor/pincode-lookup/:pincode` | 6-digit Indian PIN code | `{ success, data: { city, district, state } }` | Existing endpoint reused from Phase 3/4 |
| Location-scoped inventory link | `GET /vendor/inventory?warehouseId=:id` | Query `?warehouseId=` | `{ success, total, summary, data: InventoryItem[] }` | Phase 7 endpoint reused without duplication |

> **No duplicate warehouse collections or APIs were created.** `PlatformWarehouseModel` and `VendorRecord.warehouses` remain the single source of truth.
