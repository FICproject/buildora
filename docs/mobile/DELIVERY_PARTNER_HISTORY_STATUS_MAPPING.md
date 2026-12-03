# BUILDORA 60 — Delivery Partner Phase 10: Status Classification & Transition Rules

## 1. History Category Classification Matrix

| `historyCategory` | Backend Source Condition (Evaluated in Priority Order) | Terminal? | Shown in History? | Attributable to Partner? |
| :--- | :--- | :--- | :--- | :--- |
| **`CANCELLED`** | Assigned to partner (`shipment.partnerId === partner.id`) AND (`shipment.status === 'CANCELLED'` OR `vo.status` in `['CANCELLED', 'REJECTED']` OR `offer.status === 'CANCELLED'`) | Yes | Yes | Uses `cancelledBy` (`CUSTOMER`, `VENDOR`, `ADMIN`, `SYSTEM`) from backend order/offer |
| **`COMPLETED`** | `shipment.partnerId === partner.id` AND (`shipment.status` in `['DELIVERED', 'COMPLETED']` OR `vo.status === 'DELIVERED'`) | Yes | Yes | Partner completed delivery |
| **`FAILED`** | `shipment.partnerId === partner.id` AND (`shipment.status` in `['FAILED_DELIVERY', 'FAILED_ATTEMPT', 'RETURNED']` OR `vo.status === 'FAILED_ATTEMPT'`) | Yes | Yes | Delivery attempt exception reported |
| **`REJECTED`** | Partner appears in `offer.rejectedBy[]` (`r.partnerId === partner.id`) AND NOT assigned to this partner | Yes (for this partner) | Yes | Partner explicitly declined request |
| **`CANCELLED`** (Unaccepted) | Partner was offered/notified (`offer.eligiblePartnerIdsNotified` includes partner, did not reject, not assigned) AND (`vo.status` in `['CANCELLED', 'REJECTED']` OR `offer.status === 'CANCELLED'`) | Yes | Yes | Uses `cancelledBy` (`CUSTOMER`, `VENDOR`, `ADMIN`, `SYSTEM`) |
| **`EXPIRED`** | `offer.status === 'EXPIRED'` (or past `offer.expiresAt` while not assigned) AND (`offer.eligiblePartnerIdsNotified` includes partner OR `vo` was eligible in tenant, and partner did not reject) | Yes | Yes | Offer SLA window elapsed (`expiredAt`) |
| *Excluded (Active)* | `shipment.status` in `['ASSIGNED', 'PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY']` or `requestStatus === 'PENDING_RESPONSE'` | No | **No** | Handled in Phases 6–9 |
| *Excluded (Other Partner)* | Assigned to a different `partnerId` and requesting partner never interacted/rejected | N/A | **No** | Access denied (`403` on detail lookup) |

---

## 2. Cancelled vs Failed Distinction Rules

1. **Failed Delivery (`FAILED`)**:
   - Triggered when the delivery partner arrived/attempted delivery and recorded an exception via `POST /api/v1/delivery/assignments/:orderId/failed-delivery` (`FAILED_ATTEMPT` / `FAILED_DELIVERY`) or admin marked `RETURNED`.
   - Captures `failure.category` (`CUSTOMER_UNAVAILABLE`, `WRONG_OR_INCOMPLETE_ADDRESS`, `SITE_ACCESS_RESTRICTED`, `CUSTOMER_REFUSED`, `UNSAFE_OR_BLOCKED_ACCESS`, `PACKAGE_DAMAGED`, `OTHER`), `failure.reason`, `failure.failedAt`, and linked `DLV-*` ticket number.
2. **Cancelled Delivery (`CANCELLED`)**:
   - Triggered when Customer (`cancelledBy: 'CUSTOMER'`), Admin (`Admin override` / `Cancelled by Admin`), Vendor, or System cancels or rejects the order prior to delivery completion.
   - Displays explicit initiator attribution (`Cancelled by Customer`, `Cancelled by Admin`, `Cancelled by Vendor`, or `Cancelled by System`) + `cancellationReason` + `cancelledAt` without falsely classifying it as a partner failure.
3. **Rejected Offer (`REJECTED`)**:
   - Triggered when the partner called `POST /api/v1/delivery/assignments/:orderId/reject`. Stores `rejectedAt` and partner-supplied `reason`. Even if the underlying order is later cancelled or claimed by another partner, the partner's personal interaction log preserves `REJECTED`.
4. **Expired Offer (`EXPIRED`)**:
   - Triggered when a dispatch offer's `expiresAt` window elapses without acceptance. Displays `offeredAt` and `expiredAt` cleanly.

---

## 3. Timeline Event Sources (No Synthetic Fabrication)

`timeline[]` merges authentic recorded entries only:
1. `dispatch_offers`: `offeredAt` ("Dispatch Offer Broadcast"), `rejectedAt` ("Request Rejected by Partner"), `expiredAt` ("Offer Expired"), `cancelledAt` ("Assignment Cancelled").
2. `vendorOrders.statusHistory[]`: authentic backend status transitions (`previousStatus -> newStatus`, `remarks`, `updatedBy`, `role`, `timestamp`).
3. `vendorOrders.timeline[]`: customer/vendor order milestones (`ORDER_PLACED`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `FAILED_ATTEMPT`, `CANCELLED`).
4. `shipment.trackingEvents[]`: shipment arrival, pickup, transit, OTP/POD completion, failure, or cancellation events.

Events with empty/missing `timestamp` are omitted rather than invented.
