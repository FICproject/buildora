# BUILDORA 60 – Delivery Assignment Workflow (Phase 6)

> **Single Source of Truth:** [`fulfilment-lifecycle.service.ts`](file:///E:/Moorthy%20Project/Buildora/services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts) and [`delivery.controller.ts`](file:///E:/Moorthy%20Project/Buildora/services/backend/api/src/modules/delivery/controllers/delivery.controller.ts).

---

## 1. End-to-End Trigger & Assignment Sequence

1. **Vendor Marks Ready for Pickup (`POST /api/v1/vendor/orders/:id/ready-for-pickup`):**
   - `fulfilmentLifecycleService.vendorMarkReadyForPickup()` transitions `VendorOrder.status` to `READY_FOR_PICKUP` (or `READY_FOR_DISPATCH`).
   - Resolves the exact vendor-owned `pickupWarehouseId`, `pickupWarehouseName`, `pickupAddressSnapshot`, and `pickupLocation`.
   - Creates/updates `ShipmentRecord` in `dbStore.shipments` (`PlatformShipmentModel`) keyed to `vendorOrderId`, with `status: 'CREATED'`, `totalWeightKg`, `packageCount`, `vehicleType`, and hidden 4-digit `deliveryOtp`.
   - Creates/updates a lightweight `DispatchOfferRecord` keyed by `vendorOrderId` with `offeredAt` and configurable `expiresAt` (`DISPATCH_OFFER_TTL_MINUTES`, default `15` minutes).
   - Evaluates eligible riders (`APPROVED`/`ACTIVE` + KYC `APPROVED`/`VERIFIED` + `ONLINE` + compatible `maxWeightKg` + no conflicting active delivery) and emits `delivery.request.created` over `/realtime` + notification dispatch.
2. **Partner Opens Delivery Requests (`GET /api/v1/delivery/requests`):**
   - Authenticated via `DELIVERY_PARTNER` Bearer JWT (`partnerId` + `tenantId` extracted server-side; client-supplied `partnerId` is never trusted).
   - Returns sectioned lists derived live from `VendorOrder` + `ShipmentRecord` + `DispatchOfferRecord`: `pendingRequests`, `acceptedAssignments`, `rejectedRequests`, `expiredRequests`, `cancelledAssignments`.
3. **Partner Accepts Request (`POST /api/v1/delivery/assignments/:orderId/accept`):**
   - Acquires per-`vendorOrderId` atomic claim lock.
   - Re-validates live DB partner eligibility (`status`, `kycStatus`, `availabilityStatus === 'ONLINE'`, zero active delivery conflict, `totalWeightKg <= maxWeightKg`), order readiness (`READY_FOR_PICKUP` | `READY_FOR_DISPATCH`), non-cancelled order, unaccepted shipment, and non-expired offer (`expiresAt`).
   - Executes `fulfilmentLifecycleService.assignDispatchVehicle()` scoped by `vendorOrderId`, sets partner `availabilityStatus = 'BUSY'`, marks offer `'ASSIGNED'`, and notifies:
     - Claiming partner (`delivery.partner.assigned`, `delivery_partner.availability.updated`)
     - Other tenant partners (`delivery.request.claimed`)
     - Vendor (`delivery.partner.assigned`, `order.status.updated`, Notification)
     - Admin (`delivery.partner.assigned`)
     - Customer (`order.status.updated`)
4. **Partner Rejects Request (`POST /api/v1/delivery/assignments/:orderId/reject`):**
   - Records per-partner rejection (`partnerId`, `rejectedAt`, optional `reason`) in `DispatchOfferRecord.rejectedBy` without mutating or cancelling the vendor order.
   - Moves the request into this partner's Rejected list and removes it from their active New Requests tray.
   - Re-evaluates remaining eligible online partners and emits `delivery.request.rejected` (`to Admin` + confirming partner).
5. **Cancellation & Expiry Sync:**
   - **Expiry:** When `Date.now() > Date.parse(expiresAt)` while unassigned, backend marks the offer `EXPIRED`, blocks `/accept` (`409` / `410`), and notifies partner/Admin (`delivery.request.expired`).
   - **Vendor / Customer / Admin Cancellation:** When a `VendorOrder` or master `Order` transitions to `CANCELLED` or `REJECTED` pre-pickup, unassigned `DispatchOfferRecord` & `ShipmentRecord` are marked `CANCELLED`; if already assigned pre-pickup, the active shipment is released, partner `availabilityStatus` returns from `BUSY` to `ONLINE`, and `delivery.request.cancelled` is emitted.

---

## 2. Multi-Vendor Suborder Isolation

- Each `VendorOrder` (`vord-<orderNumber>-<vendorId>`) maintains its own `ShipmentRecord` (`vendorOrderId`) and `DispatchAssignment` entry (`vendorOrderId` key when split-scoped).
- Accepting Split A (`vendorOrderId: vord-100-v1`) does **not** claim or block Split B (`vendorOrderId: vord-100-v2`) for other eligible riders.
- Completing or cancelling Split A updates Split A cleanly without prematurely closing the parent `Order` while Split B remains open.
