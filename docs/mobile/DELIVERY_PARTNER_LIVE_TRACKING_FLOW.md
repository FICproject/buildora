# BUILDORA 60 – Delivery Partner Phase 9: Live Tracking Flow

```text
[Approved Online Partner]
    │
    ├──► No Active Assignment ──► trackingAuthorized = false (GPS stream idle, API returns 409 if forced)
    │
    ├──► Accepted Assignment (ASSIGNED)
    │       ├── Active Destination = Vendor Dispatch Warehouse (pickup.latitude / pickup.longitude or address)
    │       └── Foreground/Authorized GPS updates posted -> Admin sees partner moving to warehouse
    │
    ├──► Picked Up -> Out for Delivery (PICKED_UP / IN_TRANSIT / OUT_FOR_DELIVERY)
    │       ├── Active Destination transitions to Customer Delivery Site (delivery.latitude / delivery.longitude or address)
    │       ├── GPS updates stream (throttled + monotonic) -> ShipmentRecord.lastKnownCoordinates updated
    │       └── Customer Tracking & Admin Live Monitor receive `delivery.location.updated`
    │
    └──► Terminal (DELIVERED / FAILED_DELIVERY / CANCELLED / OFFLINE / LOGOUT)
            └── Tracking session stopped immediately (`delivery.tracking.stopped`, GPS streams cancelled)
```
