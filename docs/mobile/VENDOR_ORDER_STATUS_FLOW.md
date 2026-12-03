# VENDOR ORDER STATUS FLOW — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` (`normalizeVendorStatusBucket`)
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`

---

## 1. Status Normalization & Stage Timeline

| Raw Backend `status` Values | Normalized `statusBucket` | Human Label | Phase 9 Permitted Actions |
| --- | --- | --- | --- |
| `NEW`, `ORDER_PLACED`, `PAYMENT_VERIFIED`, `PAYMENT_PENDING` | `NEW` | New / Pending Acceptance | `Accept Order` (when stock & payment valid), `Reject Order` |
| `VENDOR_ACCEPTED`, `ACCEPTED`, `CONFIRMED` | `ACCEPTED` | Accepted | `Reject Order` (pre-pickup only); Preparing moves to Phase 10 |
| `PREPARING`, `PICKING_IN_PROGRESS`, `PACKING_IN_PROGRESS`, `PROCESSING`, `PACKED` | `PREPARING` | Preparing / Processing | Read-only in Phase 9 (Phase 10 owns Packing / Ready for Pickup) |
| `READY_FOR_PICKUP`, `READY_FOR_DISPATCH` | `READY_FOR_PICKUP` | Ready for Pickup | Read-only (awaiting Delivery Partner assignment/collection) |
| `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT` | `PICKED_UP` | Picked Up | Read-only (updated only by Delivery Partner) |
| `OUT_FOR_DELIVERY` | `OUT_FOR_DELIVERY` | Out for Delivery | Read-only |
| `DELIVERED`, `COMPLETED` | `DELIVERED` | Delivered | Read-only |
| `REJECTED` | `REJECTED_CANCELLED` | Rejected | Terminal — no vendor transitions permitted |
| `CANCELLED` | `REJECTED_CANCELLED` | Cancelled | Terminal — no vendor transitions permitted |

---

## 2. 7-Stage Vertical Timeline (Matches `OrderDetailsDrawer.tsx`)

1. **Order Placed** (`NEW` / `createdAt`)
2. **Vendor Accepted** (`VENDOR_ACCEPTED` / `acceptedAt`)
3. **Preparing & Packing** (`PREPARING`, `PACKING_IN_PROGRESS`, `PACKED` / `preparingAt`)
4. **Ready for Pickup** (`READY_FOR_PICKUP` / `readyForPickupAt`)
5. **Delivery Partner Assigned** (`deliveryPartner.assignedAt` / `shipment.updatedAt`)
6. **Picked Up** (`PICKED_UP` / `dispatchedAt`)
7. **Out for Delivery** (`OUT_FOR_DELIVERY`)
8. **Delivered** (`DELIVERED` / `deliveredAt`)

Or terminal negative banner (`Rejected` with `rejectionReason` & `rejectedAt`, or `Cancelled` with `cancellationReason` & `cancelledAt`). Missing timestamps are never fabricated.
