# BUILDORA 60 – Delivery Pickup Status Flow (Phase 7)

---

## 1. Audited Pickup State Machine

```mermaid
stateDiagram-v2
    [*] --> ASSIGNED : Phase 6 Partner Accept (Shipment = ASSIGNED, VendorOrder = READY_FOR_PICKUP)
    ASSIGNED --> ASSIGNED_ARRIVED : POST /arrive-pickup (sets arrivedAtPickupAt checkpoint)
    ASSIGNED --> PICKUP_ISSUE_REPORTED : POST /pickup-issue (logs ticket, order NOT cancelled)
    ASSIGNED_ARRIVED --> PICKUP_ISSUE_REPORTED : POST /pickup-issue
    ASSIGNED --> PICKED_UP : POST /pickup (Partner confirms goods collection)
    ASSIGNED_ARRIVED --> PICKED_UP : POST /pickup
    PICKUP_ISSUE_REPORTED --> PICKED_UP : POST /pickup (only if resolved/permitted & uncancelled)
    ASSIGNED --> CANCELLED : Customer/Vendor/Admin pre-pickup cancel (blocks /pickup)
```

---

## 2. Synchronized Portal States on Confirm Pickup

| Entity | Before Pickup | After `POST /pickup` | Notes |
| :--- | :--- | :--- | :--- |
| **`ShipmentRecord.status`** | `'ASSIGNED'` | `'PICKED_UP'` | `dispatchedAt` + `trackingEvents` stamped; `arrivedAtPickupAt` preserved if set. |
| **`VendorOrder.status`** | `'READY_FOR_PICKUP'` / `'READY_FOR_DISPATCH'` | `'PICKED_UP'` | `pickedUpAt` set; `OrderStatusHistoryEntry` appended with role `'DELIVERY_PARTNER'`. |
| **`DispatchAssignment.status`** | `'ASSIGNED'` | `'PICKED_UP'` | Visible in Admin Logistics & Vendor Dispatch pages. |
| **Master `Order.status`** | `'READY_FOR_DISPATCH'` | `'PARTIALLY_DISPATCHED'` (if sibling splits remain open) OR `'DISPATCHED'` (when all active splits picked up) | **Never** becomes `'DELIVERED'` on pickup. |
| **`DeliveryPartner.availabilityStatus`** | `'BUSY'` | `'BUSY'` | Partner remains Busy through Phases 7–8 until final delivery completes. |
