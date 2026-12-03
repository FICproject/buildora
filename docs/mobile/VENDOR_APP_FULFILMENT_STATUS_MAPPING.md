# BUILDORA 60 Vendor Mobile App — Fulfilment Status Mapping (Phase 10)

## 1. Raw Status Normalization (`VendorController.normalizeVendorStatusBucket`)

| Raw Backend Status (`VendorOrder.status`) | Normalized Bucket (`statusBucket`) | UI Label | Allowed Vendor Transitions |
| :--- | :--- | :--- | :--- |
| `NEW`, `ORDER_PLACED`, `PAYMENT_PENDING`, `PAYMENT_VERIFIED` | `NEW` | New / Pending | `Accept Order` (if payment & stock valid), `Reject Order` |
| `VENDOR_ACCEPTED`, `ACCEPTED`, `CONFIRMED`, `PARTIALLY_ACCEPTED` | `ACCEPTED` | Accepted | `Start Preparing`, `Reject Order`, `Mark Ready for Pickup` (or Step-by-Step Pick & Pack) |
| `PREPARING`, `PROCESSING` | `PREPARING` | Preparing | `Confirm Picking`, `Record Packing`, `Mark Ready for Pickup`, `Reject Order` |
| `PICKING_IN_PROGRESS` | `PREPARING` | Material Picking | `Record Packing`, `Mark Preparation Complete`, `Mark Ready for Pickup`, `Reject Order` |
| `PACKING_IN_PROGRESS` | `PREPARING` | Packing In Progress | `Mark Preparation Complete (Packed)`, `Mark Ready for Pickup`, `Reject Order` |
| `PACKED` | `PREPARING` | Preparation Complete (Packed) | `Mark Ready for Pickup`, `Reject Order` |
| `READY_FOR_PICKUP`, `READY_FOR_DISPATCH` | `READY_FOR_PICKUP` | Ready for Pickup | Read-only (Awaiting Delivery Partner); `Reject Order` permitted by backend pre-dispatch rule only |
| `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT` | `PICKED_UP` | Picked Up | Read-only tracking (Delivery Partner controlled) |
| `OUT_FOR_DELIVERY` | `OUT_FOR_DELIVERY` | Out for Delivery | Read-only tracking (Delivery Partner controlled) |
| `DELIVERED`, `COMPLETED` | `DELIVERED` | Completed | Read-only history |
| `REJECTED` | `REJECTED_CANCELLED` (`isRejected`) | Rejected | Terminal negative |
| `CANCELLED` | `REJECTED_CANCELLED` (`isCancelled`) | Cancelled | Terminal negative |

---

## 2. Parent Master Order Status Aggregation (`computeMasterOrderStatus`)

| Active Sibling Vendor Fulfilment States | Parent Master Order Status (Customer App & Admin Portal) |
| :--- | :--- |
| All splits `REJECTED` or `CANCELLED` | `CANCELLED` |
| Some `VENDOR_ACCEPTED`, others `NEW` | `PARTIALLY_ACCEPTED` |
| All active splits `VENDOR_ACCEPTED` | `VENDOR_ACCEPTED` |
| Any active split in `PREPARING` / `PICKING_IN_PROGRESS` | `PICKING_IN_PROGRESS` |
| Any active split in `PACKING_IN_PROGRESS` / `PACKED` | `PACKING_IN_PROGRESS` |
| All active splits `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `READY_FOR_DISPATCH` |
| Some picked up / dispatched, others earlier stage | `PARTIALLY_DISPATCHED` |
| All active splits picked up / in transit | `DISPATCHED` -> `IN_TRANSIT` -> `OUT_FOR_DELIVERY` |
| Some delivered, others active | `PARTIALLY_DELIVERED` |
| All active delivered / completed | `DELIVERED` -> `COMPLETED` |

---

## 3. Order Fulfilment Timeline Rules

1. Stages rendered vertically using **only real backend fields / `statusHistory` / `timeline` timestamps**:
   - `Order Placed` (`createdAt`)
   - `Vendor Accepted` (`acceptedAt`)
   - `Preparation Started` (`preparingAt`)
   - `Material Picking Verified` (`pickingCompletedAt` / `pickingStartedAt`)
   - `Packed / Preparation Complete` (`packedAt`)
   - `Ready for Pickup` (`readyForPickupAt` / `readyForDispatchAt`)
   - `Delivery Partner Assigned` (`deliveryPartner.assignedAt`)
   - `Picked Up` (`pickedUpAt` / `deliveryPartner.pickedUpAt`)
   - `Out for Delivery` (`statusHistory` / `OUT_FOR_DELIVERY`)
   - `Delivered` (`deliveredAt` / `deliveryPartner.deliveredAt`)
2. Future stages show `Pending` (null timestamp); fabricated timestamps are strictly forbidden.
3. Terminal negative orders (`REJECTED`, `CANCELLED`) highlight failure banner with `rejectionReason` / `cancellationReason` and timestamp.
