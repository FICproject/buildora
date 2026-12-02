# BUILDORA 60 – Delivery Assignment Status Flow (Phase 6)

---

## 1. Per-Request / Per-Partner Lifecycle States

```mermaid
stateDiagram-v2
    [*] --> PENDING_RESPONSE : Vendor marks READY_FOR_PICKUP / READY_FOR_DISPATCH
    PENDING_RESPONSE --> ACCEPTED : Partner calls POST /accept (atomic lock, partner ONLINE, 0 active)
    PENDING_RESPONSE --> REJECTED : Partner calls POST /reject (optional reason)
    PENDING_RESPONSE --> EXPIRED : Backend offerExpiresAt elapsed before accept
    PENDING_RESPONSE --> CANCELLED : Customer, Vendor, or Admin cancels order pre-pickup
    PENDING_RESPONSE --> CLAIMED_OTHER : Another partner claims atomically (removed from tray)

    ACCEPTED --> CANCELLED : Admin/System cancels before pickup -> partner returns ONLINE
    ACCEPTED --> HANDOFF_PHASE_7 : Phase 7 Vendor Pickup workflow begins (ASSIGNED -> PICKED_UP)
```

---

## 2. Synchronized Status Table

| Partner Request State | `DispatchOffer.status` | `ShipmentRecord.status` | `VendorOrder.status` | Partner Availability |
| :--- | :--- | :--- | :--- | :--- |
| **New / Pending Response** | `OPEN` | `CREATED` (`partnerId == null`) | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `ONLINE` |
| **Accepted Assignment** | `ASSIGNED` (`assignedPartnerId == partner.id`) | `ASSIGNED` (`partnerId == partner.id`) | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `BUSY` |
| **Rejected (by Partner X)** | `OPEN` (for other riders; `rejectedBy` contains X) | `CREATED` (`partnerId != X`) | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `ONLINE` |
| **Claimed by Other Partner Y** | `ASSIGNED` (`assignedPartnerId == Y`) | `ASSIGNED` (`partnerId == Y`) | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `ONLINE` |
| **Expired** | `EXPIRED` | `CREATED` (`partnerId == null`) | `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` | `ONLINE` |
| **Cancelled** | `CANCELLED` | `CANCELLED` | `CANCELLED` / `REJECTED` | `ONLINE` (released if was `BUSY`) |

---

## 3. Guardrails Enforced Backend-Side

1. Expired offers (`EXPIRED`) and cancelled fulfilments (`CANCELLED`) reject `/accept`.
2. Claiming an assignment transitions partner `availabilityStatus` to `BUSY` and automatically blocks accepting additional concurrent assignments while active (`409 Conflict`).
3. Rejecting a request never alters `VendorOrder.status` and never fabricates client-side warnings/suspensions.
