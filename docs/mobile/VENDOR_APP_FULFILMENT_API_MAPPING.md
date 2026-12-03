# BUILDORA 60 Vendor Mobile App — Fulfilment API & Socket.IO Mapping (Phase 10)

## 1. REST Endpoints Used

| Action | Method & Path | Controller Handler | Service Method | Auth / Guards | Idempotency |
| :--- | :--- | :--- | :--- | :--- | :--- |
| List Fulfilment Orders + KPIs | `GET /vendor/orders` | `VendorController.getOrders` | `enrichVendorOrder` + `summaryCounts` | `resolveStrictAuthenticatedVendor` + `assertOperationalVendor` | N/A (read) |
| Order Detail | `GET /vendor/orders/:id` | `VendorController.getOrderById` | `enrichVendorOrder` | Strict vendor + `assertOperationalVendor` + vendor/tenant ownership | N/A (read) |
| Accept Order | `POST /vendor/orders/:id/accept` | `VendorController.acceptOrder` | `fulfilmentLifecycleService.vendorAcceptOrder` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `acceptIdempotencyKey` |
| Reject Order | `POST /vendor/orders/:id/reject` | `VendorController.rejectOrder` | `fulfilmentLifecycleService.vendorRejectOrder` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `rejectIdempotencyKey` |
| Start Preparing | `POST /vendor/orders/:id/start-preparing` | `VendorController.startPreparingOrder` | `fulfilmentLifecycleService.vendorStartPreparing` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `startPreparingIdempotencyKey` |
| Record Picking Verification | `POST /vendor/orders/:id/picking` | `VendorController.confirmOrderPicking` | `fulfilmentLifecycleService.vendorConfirmPicking` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `pickingIdempotencyKey` |
| Record Packing Details | `POST /vendor/orders/:id/packing` | `VendorController.confirmOrderPacking` | `fulfilmentLifecycleService.vendorConfirmPacking` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `packingIdempotencyKey` |
| Mark Ready for Pickup | `POST /vendor/orders/:id/ready-for-pickup` | `VendorController.markOrderReadyForPickup` | `fulfilmentLifecycleService.vendorMarkReadyForPickup` | Strict vendor + `assertOperationalVendor` | `Idempotency-Key` -> `readyForPickupIdempotencyKey` |
| View Packing Slip | `GET /vendor/orders/:id/packing-slip` | `VendorController.getOrderPackingSlip` | Snapshot lookup | Strict vendor + `assertOperationalVendor` | N/A (read) |
| Delivery Handover Guard | `POST /vendor/orders/:id/handover` | `VendorController.handoverToDriver` | Blocked by design (`403 ForbiddenException`) | Strict vendor | Blocked |

---

## 2. Query Parameters on `GET /vendor/orders`

- `status`: `ALL`, `NEW`, `ACCEPTED`, `PREPARING`, `PICKING_IN_PROGRESS`, `PACKING_IN_PROGRESS`, `PACKED`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `REJECTED`, `CANCELLED`, `REJECTED_CANCELLED`
- `search`: Order number, fulfilment ID, customer name/phone, product name, or SKU
- `paymentStatus`: `ALL`, `PENDING`, `AUTHORIZED`, `PAID`, `FAILED`, `REFUNDED`, etc.
- `paymentMethod`: `ALL`, `COD`, `RAZORPAY`, `UPI`, `CARD`, `NETBANKING`
- `date`, `dateFrom`, `dateTo`: `yyyy-MM-dd` filter on `createdAt`
- `sort`: `newest` (default, descending `createdAt`) | `oldest` (ascending `createdAt`)
- `page`, `limit`: Server-side pagination metadata (`total`, `page`, `limit`, `totalPages`)

---

## 3. Payloads & Backend Authorization Flags

- `POST /vendor/orders/:id/start-preparing`: `{ note?: string }`
- `POST /vendor/orders/:id/picking`: `{ pickedItems?: Array<{ productId: string; sku?: string; pickedQuantity: number; shortageReason?: string }>, notes?: string }`
- `POST /vendor/orders/:id/packing`: `{ bagCount?: number, boxCount?: number, bundleCount?: number, pieceCount?: number, palletCount?: number, totalWeightKg: number, dimensions?: string, fragileHandling?: boolean, loadingRequirements?: string, notes?: string, markPacked?: boolean, warehouseId?: string }`
- `POST /vendor/orders/:id/ready-for-pickup`: `{ warehouseId?: string, confirmItemsPrepared: boolean, confirmQuantitiesVerified: boolean, notes?: string }`

`enrichVendorOrder` includes `allowedActions`:
```json
{
  "canAccept": false,
  "canReject": true,
  "canStartPreparing": true,
  "canConfirmPicking": false,
  "canConfirmPacking": false,
  "canMarkReadyForPickup": false,
  "canViewPackingSlip": true,
  "cannotAcceptReason": "..."
}
```
And `packingDetails`, `pickingStartedAt`, `pickingCompletedAt`, `packedAt`, `hasShortage`, `shortageReport`, `recommendedVehicle`, and per-item specs (`weightKg`, `dimensions`, `packSize`, `pickedQuantity`, `shortageQuantity`, `shortageReason`, `handlingInstructions`, `fragile`, `specifications`).

---

## 4. Verified Socket.IO Events (`/realtime`)

- `order.created`: New vendor order split created.
- `order.status.updated`: Emitted on accept, reject, start-preparing, picking, packing, ready-for-pickup, delivery partner transit, cancellation, and delivery completion.
- `order.ready_for_pickup`: Emitted to vendor & admin with `orderId`, `orderNumber`, `shipmentId`, `pickupLocation`, `eligiblePartnersCount`.
- `delivery.partner.assigned`: Emitted when a fleet/online delivery partner is assigned (read-only display in vendor UI).
- `payment.status.updated`: Emitted on online payment capture/failure/refund.
- **Resilience**: On reconnect or incomplete payload, controllers fall back to `GET /vendor/orders` / `GET /vendor/orders/:id` and deduplicate via order `updatedAt` and request sequence tokens.
