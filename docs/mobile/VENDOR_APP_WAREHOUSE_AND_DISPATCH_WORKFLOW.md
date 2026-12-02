# BUILDORA 60 — Vendor App Warehouse & Dispatch Location Workflow

> **Phase 0 Deliverable (9/12)** | **Audited Sources**: `VendorWarehousesPage.tsx`, `VendorDeliveryPage.tsx`, `fulfilment-lifecycle.service.ts`, `vendor.controller.ts`

---

## 1. Vendor-Owned Warehouse Ownership Model

BUILDORA 60 **does not own product warehouses** for vendor inventory storage. Every vendor owns and manages their own dispatch depots / pickup locations (`ownershipType: 'VENDOR_OWNED'` in `platform_warehouses`).

### Fallback Pickup Address Resolution (`resolveVendorPickupWarehouse`)
When resolving the pickup point for an order:
1. If a specific `preferredWarehouseId` is provided (and is not a synthetic ID), backend verifies ownership (`w.vendorId === vendorId`) and ensures `isActive !== false && status !== 'INACTIVE'`.
2. If no `preferredWarehouseId` is specified, backend selects the vendor's active **Primary** warehouse (`isPrimary === true`), or the first active warehouse.
3. If the vendor has **no separate warehouses configured**, backend falls back automatically to the vendor's **Registered Business Address** (`vendor.businessInfo.address`) with synthetic ID `vwh-addr-<vendorId>`.
4. If the vendor *has* registered warehouses, but **all** of them are deactivated (`INACTIVE`), dispatching (`READY_FOR_PICKUP`) is blocked with `400 Bad Request`.

---

## 2. Warehouse CRUD & Historical Order Integrity

Verified in `vendor.controller.ts` (`GET/POST/PUT/DELETE /vendor/warehouses`):

| Operation | Endpoint | Business & Validation Rules |
|---|---|---|
| **List Warehouses** | `GET /vendor/warehouses` | Returns vendor-owned warehouses enriched with `skuCount`, `totalUnits` (computed from `warehouseStocks`), and `status` (`ACTIVE`/`INACTIVE`), plus `darkStores` (tenant hubs for SLA settings). |
| **Create Warehouse** | `POST /vendor/warehouses` | Name >= 2 chars; rejects duplicate warehouse names per vendor; uses custom address/pincode if provided, otherwise defaults to vendor's registered business address; sets `isPrimary: true` automatically if first warehouse; clears `isPrimary` on siblings if `isPrimary: true`. |
| **Update Warehouse** | `PUT /vendor/warehouses/:id` | Enforces `warehouse.vendorId === vendor.id` (`403 Forbidden` otherwise); updates `addressSnapshot`, `isPrimary`, `isActive`, manager contact. |
| **Delete / Deactivate** | `DELETE /vendor/warehouses/:id` | Enforces ownership; if warehouse is referenced by any `dbStore.shipments` or `vendorOrders`, **never deletes** — sets `isActive: false`, `status: 'INACTIVE'`, returns `deactivatedInstead: true`. Primary warehouse delete button is disabled in UI. |

---

## 3. Product-to-Warehouse Stock Mapping & Order Eligibility

Never assume every product is stocked at every vendor warehouse:

```mermaid
flowchart TD
    Start["Vendor marks Order Ready for Pickup"] --> Multi{"Vendor has > 1\nactive warehouse?"}
    Multi -- "No (0 or 1)" --> Resolve["Use Primary Warehouse or\nRegistered Business Address"]
    Multi -- "Yes" --> Mapped{"Product has\nwarehouseStocks map?"}
    Mapped -- "Yes" --> Check["Filter eligibleWarehouseIds\nwhere warehouseStocks[whId] >= ordered qty"]
    Check --> Valid{"Selected warehouseId\nin eligibleWarehouseIds?"}
    Valid -- "Yes" --> Proceed["Stage Shipment at Selected Pickup Location"]
    Valid -- "No" --> Reject["400 Bad Request:\nInsufficient mapped stock at selected location"]
    Mapped -- "No" --> Warn["Attach locationStockMapped=false warning:\nVerify stock physically at pickup location"]
    Warn --> Proceed
```

- In `OrderDetailsDrawer.tsx` & `VendorOrdersPage.tsx` (`Ready for Pickup` modal), the pickup warehouse selector surfaces `pickupLocation.activeWarehouses` and highlights `eligibleWarehouseIds` so vendors select a stocked location.

---

## 4. Delivery Hub & SLA Settings (`VendorDeliveryPage` Tab `SETTINGS`)

- `GET /vendor/delivery/settings` & `PUT /vendor/delivery/settings` manage vendor dispatch SLA configuration:
  - `preparationTimeMins` (default `25–30` mins, min `5`).
  - `dispatchCutoff` (default `18:00`).
  - `assignedDarkStoreId` (links vendor facility to a configured tenant fulfillment hub / dark store zone from `tenantDarkStores`).
- **Mobile Adaptation**:
  - Dedicated `Warehouses` screen (cards, Add/Edit bottom sheet, Primary badge, Delete/Deactivate confirmation).
  - `Delivery & Dispatch Settings` screen for SLA lead time, cutoff time picker, tenant hub selector, and read-only live dispatch tracker (`GET /vendor/dispatches`).
