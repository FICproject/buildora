# BUILDORA 60 – Delivery Assignment Workflow

## End-to-End Lifecycle States
Tracked in `DispatchOfferRecord.assignmentState` (`dispatch_offers` collection) and `ShipmentRecord.status`:

1. `PENDING_ASSIGNMENT` — Order is marked Ready for Pickup, but product weight/dimensions are missing (`requiresManualReview = true`). Admin receives an escalation alert (`delivery.assignment.manual_review_required`).
2. `REQUEST_SENT` — `DeliveryDispatchOfferService.initiateRankedDispatch()` ranks all eligible online partners and dispatches the request sequentially to `currentTargetPartnerId` (`attemptCount = 1..maxRetryAttempts`, configurable via `DISPATCH_MAX_RETRY_ATTEMPTS`, default `5`).
3. `REJECTED` — Current target partner declines with an optional reason (`POST /api/v1/delivery/assignments/:orderId/reject`). System immediately calls `advanceToNextEligiblePartner()` to offer the next ranked partner.
4. `REQUEST_EXPIRED` — Request window (`DISPATCH_REQUEST_WINDOW_SECONDS` or `DISPATCH_OFFER_TTL_MINUTES`, default 15m) elapses without response. `refreshExpiryIfElapsed()` automatically advances to the next ranked partner.
5. `ASSIGNED` — Target partner accepts (`POST /api/v1/delivery/assignments/:orderId/accept`) inside `withClaimLock(vendorOrderId)` atomic lock, preventing double-acceptance race conditions.
6. `PICKED_UP` → `IN_TRANSIT` → `DELIVERED` — Progressed exclusively by the assigned Delivery Partner (or Admin override). Vendors cannot mark Picked Up or Delivered.
7. `NO_PARTNER_AVAILABLE` — All eligible partners rejected/expired or `maxRetryAttempts` reached (`status = 'EXPIRED'`). Admin receives escalation alert (`delivery.assignment.no_partner_available`) for manual assignment.
8. `CANCELLED` — Order cancelled before handover; partner availability is released back to `ONLINE` if no other active shipment remains.

## Multi-Vendor Isolation
Each vendor split (`VendorOrder.id`) creates an independent `DispatchOfferRecord` keyed by `vendorOrderId`, so different vendors in the same customer order can be assigned different vehicle types independently.
