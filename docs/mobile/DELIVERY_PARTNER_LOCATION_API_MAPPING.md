# BUILDORA 60 – Delivery Partner Phase 9: Location API Mapping

## 1. Delivery Partner Location Endpoints (`DeliveryPartnerLocationController`)
Base path: `/api/v1/delivery-partner/location`
- `GET /api/v1/delivery-partner/location/active`
  - Auth: `DELIVERY_PARTNER` JWT (`requireDeliveryPartner` + approved/active/online checks).
  - Returns `{ success: true, trackingAuthorized: boolean, activeAssignment: ..., liveLocation: { latitude, longitude, accuracyMeters, speedMps, heading, recordedAt, serverReceivedAt } | null }`.
- `POST /api/v1/delivery-partner/location`
  - Body: `{ lat, lng, accuracyMeters?, heading?, speedMps?, recordedAt?, activeOrderId?, vendorOrderId? }`
  - Guards: approved & non-suspended & non-offline partner, active eligible shipment ownership (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`), valid finite coordinates excluding `(0,0)`, monotonic `recordedAt`, minimum burst interval (`2s`).
  - Persists to existing `PlatformShipmentModel` (`lastKnownCoordinates`, `lastLocationUpdatedAt`) and `DeliveryPartnerProfileModel` (`lastLocation`), emits `delivery.location.updated` strictly to owning Customer, Admin, and Partner rooms.
- `POST /api/v1/delivery-partner/location/stop`
  - Body: `{ vendorOrderId?, reason? }`
  - Explicitly marks tracking stopped cleanly and emits `delivery.tracking.stopped` to partner/admin/customer rooms.

## 2. Existing Customer & Admin Consumption Endpoints (Reused)
- Customer Tracking: `GET /api/v1/orders/:idOrNumber/track` (`OrdersController.sanitizeShipment`) automatically reads `shipment.lastKnownCoordinates` & `shipment.lastLocationUpdatedAt` when non-terminal and within 15-minute TTL.
- Admin Monitoring: `GET /api/v1/company-admin/delivery/overview` & new `GET /api/v1/company-admin/delivery/live-tracking` (requires `delivery:read` Admin JWT).
