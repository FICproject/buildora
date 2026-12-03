# BUILDORA 60 Vendor Mobile App — Fulfilment Workflow Specification (Phase 10)

## 1. Purpose & Parity Reference

This document maps the verified end-to-end **Vendor Order Fulfilment Workflow** across:
- **Vendor Website**: `apps/vendor-web/src/pages/orders/VendorOrdersPage.tsx`, `OrderDetailsDrawer.tsx`, `useVendorOrderStore.ts`, `vendorApi.ts`
- **Backend Service**: `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts` (`FulfilmentLifecycleService`)
- **Backend Controller**: `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
- **Order Synchronization & Stock Engine**: `services/backend/api/src/modules/orders/services/order-sync.service.ts` (`OrderSyncService`)
- **Flutter Vendor App**: `mobile/vendor-app/lib/features/orders/...` & `RoutePaths.delivery` (`VendorFulfilmentScreen`)

BUILDORA 60 maintains a single authoritative backend order/fulfilment architecture. No duplicate backend order services or MongoDB collections are introduced.

---

## 2. Responsibility Separation (Strict Phase 10 Boundaries)

1. **Vendor**:
   - Views vendor-scoped fulfilment splits (`VendorOrder`).
   - Accepts or rejects incoming eligible orders.
   - Starts preparation (`PREPARING`).
   - Optionally verifies material picking (`PICKING_IN_PROGRESS`, flags shortages with mandatory reason, zero silent SKU substitution).
   - Records construction material packing details (`PACKING_IN_PROGRESS` or `PACKED`: bags/boxes/bundles/pieces/pallets, total weight kg, dimensions, fragile handling, loading requirements).
   - Validates active vendor-owned dispatch location and marks the order `READY_FOR_PICKUP` after explicit item & quantity verification.
2. **Backend (`FulfilmentLifecycleService`)**:
   - Enforces vendor ownership, KYC/application active status (`assertOperationalVendor`), payment confirmation, live warehouse stock validation, and idempotency replay protection.
   - Computes multi-vendor parent order status (`computeMasterOrderStatus`) and broadcasts updates to Customer App, Admin Portal, and eligible Delivery Partners.
   - Creates `ShipmentRecord` and opens dispatch offers (`deliveryDispatchOfferService.ensureOfferOpen`) on `READY_FOR_PICKUP`.
3. **Delivery Partner & Admin Portal**:
   - Claims/assigns dispatch vehicle and confirms `PICKED_UP`, `OUT_FOR_DELIVERY`, and OTP-verified `DELIVERED`.
   - `POST /vendor/orders/:id/handover` always returns HTTP `403 ForbiddenException` (`Vendors cannot manually mark an order as Picked Up or Dispatched. Delivery Partner confirmation is required.`).

---

## 3. Construction Material Handling & Warehouse/Inventory Rules

1. **Construction Specs (Actual Backend Data Only)**:
   - Displays `weightKg` (only when configured on product/order/packing), `dimensions`, `packSize`, `unit`, `packingDetails` (`packageCount`, `bagCount`, `boxCount`, `bundleCount`, `pieceCount`, `palletCount`, `totalWeightKg`, `fragileHandling`, `loadingRequirements`, `notes`), `recommendedVehicle` (`VEHICLE_CAPACITY_SPECS` matching `shipment.totalWeightKg`), and delivery instructions (`deliveryInstructions`).
   - Never invents weights or dimensions if unconfigured; never mutates original ordered `quantity`.
2. **Inventory Synchronization (`OrderSyncService` + `FulfilmentLifecycleService`)**:
   - Checkout reserves or commits stock depending on payment method (`stockReservedOnly` for online pending; deducted for COD/paid checkout).
   - `vendorAcceptOrder` validates live unreserved stock (`totalStock - reservedStock >= qty` or existing `checkoutHandledStock`) and atomically reserves stock only if checkout did not already handle it—zero client-side stock deduction.
   - `vendorRejectOrder` and customer/admin pre-dispatch cancellation call `releaseVendorOrderSplitStock` / `releaseOrderStock` with `stockReleased` idempotency guard to prevent double restoration.
3. **Warehouse Ownership & Historical Address Preservation**:
   - `OrderSyncService.splitAndCreateVendorOrders` snapshots initial `pickupWarehouseId`, `pickupWarehouseName`, `pickupAddressSnapshot`, and `pickupLocation` at creation time.
   - Editing a vendor warehouse address later never alters `pickupAddressSnapshot` on existing orders.
   - `vendorMarkReadyForPickup` permits selecting from verified active vendor-owned warehouses with mapped stock (`validateLocationStock: true`, `requireActive: true`) only before `READY_FOR_PICKUP` / dispatch; post-ready reassignment is rejected (`400 Bad Request`).

---

## 4. Multi-Vendor Order Synchronization

- Customer parent orders (`dbStore.orders`) split cleanly into one `VendorOrder` per vendor (`vord-<orderNumber>-<vendorId>`).
- Each vendor only sees and transitions their own `VendorOrder` split.
- Completing preparation or marking `READY_FOR_PICKUP` for Vendor A recomputes the parent order status via `computeMasterOrderStatus`:
  - Vendor A `READY_FOR_PICKUP` + Vendor B `VENDOR_ACCEPTED` -> Parent becomes `PARTIALLY_ACCEPTED` / stays in preparation/picking until **all** active sibling splits are `READY_FOR_PICKUP` -> Parent becomes `READY_FOR_DISPATCH`.
- Customer App and Admin Portal receive `order.status.updated` via `realtimeBus` alongside platform notifications (`platformNotificationService.dispatch`).
