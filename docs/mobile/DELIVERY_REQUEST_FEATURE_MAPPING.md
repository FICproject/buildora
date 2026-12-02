# BUILDORA 60 – Delivery Request Feature Mapping (Phase 6)

> **Scope:** Maps Phase 6 Delivery Requests & Assignment Management capabilities in `mobile/delivery-app` directly to verified backend schemas, endpoints, and cross-portal workflows across Customer, Vendor, Admin, and Delivery Partner.

---

## 1. Phase 6 Feature-to-Backend Mapping

| Feature | UI / State Component | Backend Endpoint / Source | Rules & Honest Boundaries |
| :--- | :--- | :--- | :--- |
| **Sectioned Delivery Requests List** | `DeliveryRequestsScreen` + `DeliveryRequestsController` | `GET /api/v1/delivery/requests` (backed by `VendorOrder`, `ShipmentRecord`, `DispatchOfferRecord`) | Sections rendered strictly from live backend buckets: **New / Pending Response**, **Accepted Assignments**, **Rejected**, **Expired**, **Cancelled**. Zero synthetic requests. |
| **Order & Fulfilment Details** | `DeliveryRequestDetailScreen` | `GET /api/v1/delivery/requests/:vendorOrderId` | Order number, `vendorOrderId`, item names & quantities, `packingDetails` (`packageCount`, `bagCount`, `boxCount`, `bundleCount`, `pieceCount`, `palletCount`, `totalWeightKg`, `dimensions`, `fragileHandling`, `loadingRequirements`, `notes`). |
| **Vendor Pickup Info** | `DeliveryRequestDetailScreen` Pickup Card | `VendorOrder.pickupLocation` / `ShipmentRecord.pickupWarehouseName` & `pickupAddress` | Exact vendor-selected warehouse name, pickup address, and permitted warehouse/store phone (only exposed as authorized; no vendor margin/cost pricing). |
| **Customer Delivery Info** | `DeliveryRequestDetailScreen` Delivery Card | `Order.deliveryAddress` / `VendorOrder.deliveryAddress` / `ShipmentRecord.siteAddress` | Pending offers expose area/city/pincode + unloading notes; full street address & masked contact are exposed only once accepted (`ASSIGNED`). `deliveryOtp` is **stripped**. |
| **Distance, ETA & Fee** | Request Details Summary | Nullable fields (`distanceKm`, `estimatedMinutes`, `partnerEarning`) | **Not fabricated:** No external distance routing API or Phase 11 partner earning rule exists yet, so unconfigured fields return `null` and UI renders `"Not configured"`. |
| **Accept Delivery Request** | Accept CTA + Atomic Confirmation | `POST /api/v1/delivery/assignments/:orderId/accept` | Checks partner `APPROVED`/`ACTIVE`, `kycStatus`, `ONLINE`, zero conflicting active delivery (or valid single-active lock), `maxWeightKg`, unaccepted non-expired/non-cancelled offer, and atomic claim lock (`409` on race/duplicate). |
| **Reject Delivery Request** | Reject Confirmation Dialog | `POST /api/v1/delivery/assignments/:orderId/reject` | Backend supports optional free-text `reason`; **no invented rejection reason categories or refusal penalty rules** in Flutter. |
| **Expiry Countdown & Cancellation** | Countdown pill (`offerExpiresAt`) + Auto-resync | `DispatchOfferRecord.expiresAt`, `VendorOrder.status` | Countdown shown **only** when backend returns `offerExpiresAt`. On `00:00`, Accept is disabled immediately and controller refreshes from backend. |
| **Real-Time Socket.IO Sync** | `SocketService` integration in `DeliveryRequestsController` | `delivery.request.*`, `delivery.partner.assigned`, `delivery_partner.availability.updated`, `order.status.updated` | Authenticated `/realtime` connection refreshes/patches partner-scoped state cleanly, prevents duplicates by `vendorOrderId`, and detaches on logout. |
| **Multi-Vendor Suborder Support** | Split-aware cards (`vendorOrderId`) | Separate `VendorOrder` & `ShipmentRecord` per vendor split | Parent `Order` with 2 vendors produces 2 distinct requests with separate vendor pickup addresses and independent acceptance locks. |

---

## 2. Explicit Scope Boundary Check (Phase 6 vs. Phases 7–9)

Implemented in Phase 6:
- Request list (sectioned by live status), request detail inspection, atomic accept, permitted reject, expiry & cancellation handling, real-time Socket.IO & availability synchronization, multi-vendor split handling.

Explicitly deferred to Phases 7–9:
- **Phase 7:** Vendor pickup arrival (`arrive-pickup`), item checklist confirmation, missing/damaged package report, `PICKED_UP` transition.
- **Phase 8:** Customer delivery arrival, mandatory 4-digit `deliveryOtp` entry, POD photo/signature capture, `DELIVERED` transition.
- **Phase 9:** Live background GPS pings and interactive route map navigation.
