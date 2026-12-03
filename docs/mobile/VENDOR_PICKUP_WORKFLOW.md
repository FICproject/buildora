# BUILDORA 60 – Vendor Pickup & Goods Collection Workflow (Phase 7)

> **Single Source of Truth:** [`delivery.controller.ts`](file:///E:/Moorthy%20Project/Buildora/services/backend/api/src/modules/delivery/controllers/delivery.controller.ts) and [`fulfilment-lifecycle.service.ts`](file:///E:/Moorthy%20Project/Buildora/services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts).

---

## 1. End-to-End Vendor Pickup Sequence

1. **Precondition (Phase 6 Completed):**
   - Vendor marked `VendorOrder.status = 'READY_FOR_PICKUP'` (or `'READY_FOR_DISPATCH'`).
   - Backend stamped `pickupWarehouseId`, `pickupWarehouseName`, `pickupAddressSnapshot`, `packingDetails`, and `ShipmentRecord`.
   - Delivery Partner accepted the assignment atomically -> `ShipmentRecord.status = 'ASSIGNED'`, `DispatchAssignment.status = 'ASSIGNED'`, `partner.availabilityStatus = 'BUSY'`.
2. **Navigate to Vendor Warehouse:**
   - Partner opens Active Pickup Workspace (`PickupScreen` / `/pickup`).
   - Displays exact warehouse name, full pickup address, authorized warehouse/vendor phone, `packingDetails`, fragile/loading alerts, and external Maps launch (from verified `latitude`/`longitude` if configured, otherwise formatted address).
3. **Arrival at Pickup (`POST /api/v1/delivery/assignments/:orderId/arrive-pickup`):**
   - Partner taps **Arrived at Pickup** when at the vendor warehouse.
   - Backend asserts `shipment.partnerId === actor.id`, `shipment.status === 'ASSIGNED'`, non-cancelled `VendorOrder`, and stamps `shipment.arrivedAtPickupAt` + tracking event `'Arrived at Vendor Pickup Location'` (idempotent on repeat calls).
4. **Goods Collection Checklist & Discrepancy Handling:**
   - Partner inspects read-only `items[]`, quantities, `packageCount`, `totalWeightKg`, `dimensions`, and `fragileHandling` instructions.
   - If discrepancies exist (`MISSING_ITEM`, `QUANTITY_MISMATCH`, `DAMAGED_PACKAGING`, `WRONG_ITEM`, `PACKAGE_COUNT_MISMATCH`, `OTHER_DISCREPANCY`), Partner attaches optional verified photo evidence (`<= 5 MB`, JPEG/PNG/WEBP/PDF) and submits a **Pickup Issue Report** (`POST /pickup-issue`).
   - Issue creates a `PlatformSupportTicketModel` record (`source: 'DELIVERY_PARTNER'`), attaches incident summary to the shipment, notifies Admin + Vendor, and **does NOT mutate or auto-cancel the customer order**.
5. **Confirm Goods Collection (`POST /api/v1/delivery/assignments/:orderId/pickup`):**
   - Partner checks off verified items/packages and confirms in `AppDialog.confirm`.
   - Backend validates `shipment.partnerId === actor.id`, `shipment.status === 'ASSIGNED'`, and `VendorOrder.status in ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH']`.
   - Prevents duplicate pickup confirmation (`409 Conflict` if already `PICKED_UP` or `CANCELLED`).
   - Calls `fulfilmentLifecycleService.updateShipmentTransitStatus({ status: 'PICKED_UP', ... })`, generating/updating GST Tax Invoice (`gstInvoiceService`), rolling up Master Order (`PARTIALLY_DISPATCHED` if sibling split pending, or `DISPATCHED`), notifying Vendor & Admin, and emitting Socket.IO updates.
6. **Multi-Vendor Rule:**
   - Separate vendor fulfilments (`vord-...-v1`, `vord-...-v2`) remain strictly isolated. Picking up Split A NEVER modifies Split B and NEVER marks the parent order Delivered.
