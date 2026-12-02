# BUILDORA 60 – Delivery Status & State Transition Matrix

> **Single Source of Truth:** [`packages/types/src/index.ts`](file:///e:/Moorthy%20Project/Buildora/packages/types/src/index.ts) (`OrderStatus`, `VendorOrderStatus`, `ShipmentStatus`) and [`order-sync.service.ts`](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/modules/orders/services/order-sync.service.ts) (`ALLOWED_VENDOR_ORDER_TRANSITIONS`).

---

## 1. Unified Status Progression Diagram

```mermaid
stateDiagram-v2
    [*] --> ORDER_PLACED : Customer submits COD / Online Verified
    ORDER_PLACED --> VENDOR_ACCEPTED : Vendor Accept
    ORDER_PLACED --> REJECTED : Vendor Reject
    ORDER_PLACED --> CANCELLED : Customer/Admin Cancel

    VENDOR_ACCEPTED --> PREPARING : Vendor Start Preparing
    PREPARING --> PICKING_IN_PROGRESS : Vendor Picking (optional)
    PICKING_IN_PROGRESS --> PACKING_IN_PROGRESS : Vendor Packing (weight > 0)
    PREPARING --> READY_FOR_PICKUP : Vendor Ready for Pickup (generates deliveryOtp + Shipment)
    PACKING_IN_PROGRESS --> READY_FOR_PICKUP : Vendor Ready for Pickup

    state "Backend Dispatch & Partner Execution" as Dispatch {
        READY_FOR_PICKUP --> ASSIGNED : Partner Accept OR Admin Assign (atomic lock)
        ASSIGNED --> READY_FOR_PICKUP : Partner Reject / Timeout -> Reassign
        ASSIGNED --> PICKED_UP : Partner Confirms Vendor Pickup
        PICKED_UP --> IN_TRANSIT : Transit Checkpoint (optional)
        PICKED_UP --> OUT_FOR_DELIVERY : Partner Starts Final Leg
        IN_TRANSIT --> OUT_FOR_DELIVERY : Partner Starts Final Leg
        OUT_FOR_DELIVERY --> FAILED_ATTEMPT : Customer Unreachable / Site Closed
        FAILED_ATTEMPT --> OUT_FOR_DELIVERY : Re-attempt Delivery
        OUT_FOR_DELIVERY --> DELIVERED : Mandatory 4-Digit OTP + POD Verified
    }

    DELIVERED --> COMPLETED : Settlement / Closure
    DELIVERED --> RETURN_REQUESTED : Customer Return Approved
    FAILED_ATTEMPT --> RETURNED : RTO after max attempts
```

---

## 2. Synchronized Status Mapping Across All 4 Portals & Collections

| Lifecycle Stage | `VendorOrder.status` (DB) | `ShipmentRecord.status` (DB) | `DispatchAssignment.status` (DB) | Master `Order.status` Rollup | Permitted Actor |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Order Created | `NEW` | *(none)* | *(none)* | `ORDER_PLACED` / `PAYMENT_VERIFIED` | Customer / System |
| Vendor Accepts | `VENDOR_ACCEPTED` | *(none)* | *(none)* | `VENDOR_ACCEPTED` / `PARTIALLY_ACCEPTED` | **Vendor Only** |
| Preparing / Packing | `PREPARING` / `PICKING_IN_PROGRESS` / `PACKING_IN_PROGRESS` | `CREATED` (optional on packing) | *(none)* | `PREPARING` / `PACKING_IN_PROGRESS` | **Vendor Only** |
| Ready for Pickup | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `CREATED` / `PICKUP_PENDING` | *(none)* | `READY_FOR_DISPATCH` | **Vendor Only** |
| Partner Assigned | `READY_FOR_PICKUP` *(or add `ASSIGNED`)* | `ASSIGNED` | `ASSIGNED` | `READY_FOR_DISPATCH` | **Delivery Partner (Accept) / Admin** |
| Vendor Handover | `PICKED_UP` | `PICKED_UP` | `PICKED_UP` | `DISPATCHED` / `PARTIALLY_DISPATCHED` | **Assigned Delivery Partner / Admin** |
| En Route to Customer | `IN_TRANSIT` → `OUT_FOR_DELIVERY` | `IN_TRANSIT` → `OUT_FOR_DELIVERY` | `IN_TRANSIT` | `OUT_FOR_DELIVERY` | **Assigned Delivery Partner / Admin** |
| Failed Attempt | `FAILED_ATTEMPT` *(via transitions)* | `FAILED_DELIVERY` | `FAILED` | `FAILED` / `OUT_FOR_DELIVERY` | **Assigned Delivery Partner / Admin** |
| Completed | `DELIVERED` / `COMPLETED` | `DELIVERED` | `DELIVERED` | `DELIVERED` / `PARTIALLY_DELIVERED` / `COMPLETED` | **Assigned Partner (+ mandatory OTP) / Admin** |

---

## 3. Verified Transition Enforcement Gaps to Fix in Backend Phases

1. **`VendorOrderStatus` Missing `'ASSIGNED'` Visibility:** Currently `assignDispatchVehicle` sets `ShipmentRecord.status = 'ASSIGNED'` and `DispatchAssignment.status = 'ASSIGNED'`, while leaving `VendorOrder.status = 'READY_FOR_PICKUP'`. Adding `'ASSIGNED'` cleanly (or checking `shipment.status === 'ASSIGNED'` in Vendor/Admin/Customer views) keeps Vendor Order UI and Dispatch state synchronized while allowing `READY_FOR_PICKUP | ASSIGNED -> PICKED_UP`.
2. **Missing Ownership & State Precondition in `DeliveryController`:**
   - `POST /delivery/assignments/:orderId/out-for-delivery` and `POST /delivery/assignments/:orderId/deliver` currently do **not** validate that `shipment.partnerId === actor.id` or that `vo.status` is already `PICKED_UP` / `IN_TRANSIT` / `OUT_FOR_DELIVERY`.
   - Remediation: Enforce `assertPartnerOwnsAssignment()` and strict transition checks on all partner endpoints.
3. **`confirmSiteDelivery()` Optional OTP Guard Bug:** Currently checks `if (shipment.deliveryOtp && ...)` which skips OTP verification if `deliveryOtp` were missing. Fix to **always require** `shipment.deliveryOtp` when `actorRole === 'DELIVERY_PARTNER'`.
4. **Partner Onboarding / Availability State Machines (New):**
   - `DeliveryPartner.status`: `PENDING_VERIFICATION` → `ACTIVE` | `REJECTED` → `SUSPENDED`.
   - `DeliveryPartner.availabilityStatus`: `OFFLINE` ↔ `ONLINE` ↔ `BUSY` (`OFFLINE` blocked while any assignment is `ASSIGNED | PICKED_UP | OUT_FOR_DELIVERY`).

