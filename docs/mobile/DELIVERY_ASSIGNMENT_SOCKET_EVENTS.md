# BUILDORA 60 – Delivery Assignment Socket.IO Events (Phase 6)

> **Gateway:** `/realtime` (`RealtimeGateway` in `services/backend/api/src/modules/realtime/realtime.gateway.ts`)  
> **Delivery Partner Rooms Joined Automatically on Valid JWT Auth:** `partner:<partnerId>` and `tenant:<tenantId>:partner:<partnerId>`

---

## 1. Verified Event Names (`RealtimeEventName`)

| Event Name | Direction | Target Rooms | Payload Summary | Flutter Action |
| :--- | :--- | :--- | :--- | :--- |
| `delivery.request.created` | Server -> Partner | `partner:<eligibleId>` (Online + Approved + Vehicle fit) | `{ vendorOrderId, orderNumber, pickupWarehouseName, city, pincode, totalWeightKg, expiresAt }` | Triggers verified refresh (`fetchRequests`) + deduplicates by `vendorOrderId`. |
| `delivery.partner.assigned` | Server -> Partner, Vendor, Admin | `partner:<claimedId>`, `vendor:<vId>`, `tenant:<tId>:admin` | `{ orderNumber, vendorOrderId, assignment }` | Moves request to `Accepted Assignments`, updates availability/dashboard. |
| `delivery.request.claimed` | Server -> Other Partners | Other previously eligible online partners (`partner:<id>`) | `{ vendorOrderId, orderNumber, claimedByOther: true }` | Removes stale card from Pending Response tray immediately. |
| `delivery.request.rejected` | Server -> Partner & Admin | `partner:<partnerId>`, `tenant:<tId>:admin` | `{ vendorOrderId, orderNumber, partnerId, rejectedAt }` | Moves request to Rejected section cleanly without re-submitting. |
| `delivery.request.expired` | Server -> Partner & Admin | Eligible partners (`partner:<id>`), `tenant:<tId>:admin` | `{ vendorOrderId, orderNumber, expiredAt }` | Marks offer `EXPIRED`, disables Accept button, syncs list. |
| `delivery.request.cancelled` | Server -> Partner & Admin | Assigned/eligible partners (`partner:<id>`), `tenant:<tId>:admin` | `{ vendorOrderId, orderNumber, status: 'CANCELLED', reason }` | Moves offer/assignment to `Cancelled Assignments` and refreshes availability (`ONLINE` if released). |
| `delivery_partner.availability.updated` | Server -> Partner & Admin | `partner:<partnerId>`, `tenant:<tId>:admin` | `{ partnerId, availabilityStatus, isOnline, activeCount, updatedAt }` | Syncs Phase 5 availability badge & Dashboard state immediately. |
| `order.status.updated` | Server -> Vendor & Customer | `vendor:<vId>`, `customer:<cId>` | `{ orderNumber, vendorOrderId, status, deliveryPartner }` | Keeps Vendor Orders & Customer Tracking synced on assign/cancel. |
| `notification.created` | Server -> Partner | `partner:<partnerId>` | Platform notification DTO | Updates dashboard notification badge & alerts. |

---

## 2. Reconnect, Dedup & Logout Safety Rules

- Flutter joins `/realtime` only with a verified `DELIVERY_PARTNER` access token.
- All incoming payloads are checked against `authSessionProvider.partnerId` before mutating local state.
- Any socket reconnection after disconnection/error automatically triggers a backend state refresh (`loadRequests(silent: true)`) so missed events during offline gaps are recovered.
- Logout or partner switch immediately detaches listeners and calls `socketService.disconnect()`, clearing request state.
