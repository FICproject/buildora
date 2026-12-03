# BUILDORA 60 – Delivery Partner Phase 9: Customer & Admin Live Tracking Integration

## 1. Customer App & Web Synchronization (`mobile/customer-app` + `orders.controller.ts`)
- `OrdersController.sanitizeShipment` (`services/backend/api/src/modules/orders/controllers/orders.controller.ts`) reads `shipment.lastKnownCoordinates` and `shipment.lastLocationUpdatedAt`, returning `{ liveCoordinates, isLiveLocationStale, lastKnownLocation, lastLocationUpdatedAt }` only to the owning Customer (`assertOrderAccess`) when status is NOT terminal (`DELIVERED`, `COMPLETED`, `CANCELLED`, `REJECTED`, `RETURNED`).
- `RealtimeBus.emitToCustomer(masterOrder.customerId, 'delivery.location.updated', ...)` notifies ONLY the customer owning that specific vendor split (`vendorOrderId`). Unrelated customers or unrelated multi-vendor splits never receive another rider's coordinates.
- Terminal transitions (`DELIVERED`, `FAILED_DELIVERY`, `CANCELLED`) clear live tracking visibility (`liveCoordinates: null`, `isLiveLocationStale: true`) and emit `delivery.tracking.stopped`.

## 2. Admin Portal Live Monitoring (`company-admin.controller.ts`)
- `GET /api/v1/company-admin/delivery/live-tracking` (protected by `this.requireAdmin(authHeader, 'delivery:read', headerTenantId)`) aggregates active shipments in the Admin's tenant with Partner identity, vehicle metadata, current coordinates, accuracy, last updated time, and pickup/destination addresses without exposing cross-tenant records or unauthorized data.
