# BUILDORA 60 – Delivery Partner Phase 9: Location Privacy & Security

1. **Partner Identity from Verified JWT:** `DeliveryPartnerLocationController` ignores any forged `partnerId` in request bodies; identity comes solely from verified JWT (`requireDeliveryPartner`).
2. **Active Eligible Assignment Enforcement:** Offline, unapproved, suspended, or idle partners (with zero active shipments) are blocked (`403`/`409`) from transmitting shipment coordinates.
3. **Assignment Ownership & Multi-Vendor Isolation:** Sending `vendorOrderId`/`activeOrderId` belonging to another partner returns `403 Forbidden`. Location updates apply only to that partner's assigned `vendorOrderId` split.
4. **Coordinate & Timestamp Validation:** Out-of-range lat/lng, `(0, 0)`, NaN/Infinity, negative accuracy, or out-of-order stale `recordedAt` timestamps are rejected cleanly without mutating newer backend state.
5. **Rate Limiting & Anti-Spam:** Enforces minimum interval per partner (`2000ms` -> `429 Too Many Requests` for abusive loops).
6. **Private Socket.IO Rooms (`RealtimeGateway`):**
   - Incoming `delivery.location.ping` socket messages verify `client.data.role === 'DELIVERY_PARTNER'` and `client.data.partnerId` before delegating to `DeliveryLocationService`.
   - Outgoing `delivery.location.updated` events emit exclusively to `customer:${master.customerId}`, `tenant:${tenantId}:admin`, and `partner:${partnerId}` — NEVER to `public` or unrelated customers.
7. **Zero Credential/Coordinate Log Leakage:** Backend and Flutter never log raw GPS coordinate streams in production logs.
