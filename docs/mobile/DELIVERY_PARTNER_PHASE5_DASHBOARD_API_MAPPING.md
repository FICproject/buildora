# BUILDORA 60 – Delivery Partner Phase 5 Dashboard & Availability API & Field Mapping

> **Phase Scope:** Phase 5 ONLY (Dashboard Access Control, Partner Profile Summary, Availability Management & Sync, Active-Delivery Offline Guard, Today's & Overall Delivery Summary from `ShipmentRecord` / `DispatchAssignment`, Real-only Performance Metrics, Recent Delivery Activity, Device/Location Readiness Indicators, Dashboard Alerts & Notifications).
> **Out of Scope (Phases 6–12):** Delivery Request accept/reject (Phase 6), Vendor Pickup (Phase 7), Customer Delivery & POD (Phase 8), Background GPS Tracking & Full Maps (Phase 9), Full Delivery History (Phase 10), Earnings & Settlements Ledger (Phase 11), Full Notifications Center & Support Tickets (Phase 12).

---

## 1. Mandatory Pre-Implementation Audit Summary

| Area | Audited Source | Verified Findings | Phase 5 Implementation Plan |
| :--- | :--- | :--- | :--- |
| **Partner Profile & Session** | `delivery-partner-persistence.service.ts`, `delivery-partner-auth.controller.ts` | `DeliveryPartnerProfileModel` tracks `status` (`KYC_PENDING`, `PENDING_VERIFICATION`, `APPROVED`, `ACTIVE`, `REJECTED`, `SUSPENDED`), `kycStatus`, `vehicleDetails`, `kycDocuments`. Missing `availabilityStatus` (`OFFLINE` \| `ONLINE` \| `BUSY`) and `availabilityUpdatedAt`. | Add `availabilityStatus` (default `'OFFLINE'`) & `availabilityUpdatedAt` to `DeliveryPartnerProfileModel` + `sanitizePartnerDto()`, synced to `CompanyDeliveryPartnerModel` fleet status (`ACTIVE` / `INACTIVE` or metadata). |
| **Dashboard & Availability Endpoints** | `delivery-partners.module.ts`, `DELIVERY_PARTNER_API_INTEGRATION.md` | `GET /api/v1/delivery-partner/dashboard` and `PATCH /api/v1/delivery-partner/availability` were documented in `DELIVERY_PARTNER_API_INTEGRATION.md` but not yet implemented in NestJS. | Implement `DeliveryPartnerDashboardController` inside `DeliveryPartnersModule` backed strictly by `requireDeliveryPartner()` JWT + `partnerId` + `tenantId` ownership isolation. |
| **Shipments & Multi-Vendor Splits** | `fulfilment-lifecycle.service.ts`, `dbStore.shipments`, `companyAdminDataService.dispatchAssignments` | One master `Order` can split into multiple `VendorOrder`s (`vord-<orderNum>-<vendorId>`), each with its own `ShipmentRecord` (`status`, `partnerId`, `vendorOrderId`, `orderNumber`, `pickupWarehouseName`, `siteAddress`, `updatedAt`). | Compute all counts and recent activity strictly from `ShipmentRecord`s where `partnerId === actor.partnerId && tenantId === actor.tenantId` (keyed by `vendorOrderId`, avoiding duplicate parent-order counts). |
| **Active Delivery Offline Restriction** | `DELIVERY_PARTNER_STATUS_FLOW.md` | `OFFLINE` transition must be blocked when partner holds an active delivery (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`). | `PATCH /availability` with `{ online: false }` checks live partner shipments and returns `409 Conflict` if `activeDeliveries > 0`. |
| **Earnings & Performance Metrics** | `DELIVERY_PARTNER_DATABASE_MAPPING.md`, `company-admin-data.service.ts` | `DeliveryEarningLedgerModel` is a Phase 11 dependency (`Does not exist yet`). No partner rating or offer acceptance log (`DispatchOfferLog` is Phase 6) exists yet. | Return `earnings: { configured: false, ... }` (`null` amounts) and `performance: { completedDeliveries, deliverySuccessRate (null if 0 closed trips), acceptanceRate: null, customerRating: null }` — **never** fabricate fake earnings, ratings, or acceptance rates. |
| **Notifications & Alerts** | `platform-notification.service.ts`, `notifications.controller.ts` | `NotificationRecipientRole` supported `'CUSTOMER' \| 'VENDOR' \| 'ADMIN'` only (missing `'DELIVERY_PARTNER'`). | Extend `NotificationRecipientRole` and `NotificationsController.resolveCaller()` with `'DELIVERY_PARTNER'` so `/notifications/unread-count` and dashboard `alerts[]` reflect real backend notifications & account status. |
| **Socket.IO Real-Time Sync** | `realtime-bus.ts`, `realtime.gateway.ts` | `RealtimeGateway` already authenticates `DELIVERY_PARTNER` sockets into `partner:<id>` & `tenant:<tenantId>:partner:<id>`. | Add `'delivery_partner.availability.updated'` event emitted to partner & admin rooms on availability updates; subscribe in Flutter Dashboard controller cleanly. |

---

## 2. Backend Endpoints (Verified & Implemented)

All `/api/v1/delivery-partner/*` endpoints require `Authorization: Bearer <DELIVERY_PARTNER_ACCESS_TOKEN>` (`tokenType: 'DELIVERY_PARTNER'`, `role: 'DELIVERY_PARTNER'`) and `x-tenant-id`.

### 2.1 `GET /api/v1/delivery-partner/dashboard`
Access control:
- Always resolves `partner` from `deliveryPartnerPersistenceService.findById(actor.partnerId)` and validates `partner.tenantId === actor.tenantId`.
- If `partner.status` is not `'APPROVED'` / `'ACTIVE'` (or `kycStatus` is not `'APPROVED'` / `'VERIFIED'`), `eligibleForDispatch` is `false` and `canGoOnline` is `false` (suspended returns `403 Forbidden` or restricted state metadata on `/auth/session`; `/dashboard` returns `403 Forbidden` with `accountStatus` & `kycStatus` context if not approved/active).

Response payload (`200 OK`):
```json
{
  "success": true,
  "data": {
    "partner": {
      "id": "dp-...",
      "tenantId": "tenant-blr-01",
      "fullName": "Ramesh Kumar",
      "phone": "9876543210",
      "status": "APPROVED",
      "kycStatus": "APPROVED",
      "profilePhotoPath": "/delivery-partner/kyc/documents/dpdoc-.../file",
      "vehicleType": "TATA_ACE",
      "vehicleLabel": "Tata Ace",
      "vehicleNumber": "KA01AB1234",
      "maxWeightKg": 1000
    },
    "availability": {
      "status": "OFFLINE",
      "isOnline": false,
      "canGoOnline": true,
      "canGoOffline": true,
      "blockedReason": null,
      "updatedAt": "2026-12-02T10:00:00.000Z"
    },
    "todaySummary": {
      "date": "2026-12-02",
      "assignedCount": 0,
      "activeCount": 0,
      "completedCount": 0,
      "pendingCount": 0,
      "failedOrCancelledCount": 0
    },
    "deliverySummary": {
      "newAvailableCount": 2,
      "activeCount": 0,
      "completedCount": 0,
      "failedOrCancelledCount": 0,
      "totalAssignedCount": 0
    },
    "activeDeliverySummary": null,
    "earnings": {
      "configured": false,
      "currency": "INR",
      "todayEarnings": null,
      "weeklyEarnings": null,
      "availableBalance": null,
      "settlementStatus": null,
      "unavailableReason": "Earnings & settlement ledger will be enabled in Phase 11."
    },
    "performance": {
      "completedDeliveries": 0,
      "deliverySuccessRate": null,
      "acceptanceRate": null,
      "customerRating": null
    },
    "recentActivity": [],
    "alerts": [],
    "unreadNotificationsCount": 0,
    "syncedAt": "2026-12-02T10:05:00.000Z"
  }
}
```

### 2.2 `PATCH /api/v1/delivery-partner/availability`
Request body:
```json
{
  "online": true,
  "locationReady": true
}
```
Backend validation & state machine:
1. If `partner.status === 'SUSPENDED'` or `partner.status === 'INACTIVE'` → `403 Forbidden`.
2. If `online === true`:
   - Requires `(partner.status === 'APPROVED' || partner.status === 'ACTIVE')` and `(partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED')`; otherwise `403 Forbidden`.
   - Requires `vehicleDetails?.vehicleType` and `vehicleDetails?.registrationNumber` configured; otherwise `403 Forbidden`.
   - Sets `availabilityStatus = activeCount > 0 ? 'BUSY' : 'ONLINE'` and `availabilityUpdatedAt = nowIso`.
3. If `online === false`:
   - Counts active shipments for `partner.id` in `['ASSIGNED', 'PICKED_UP', 'IN_TRANSIT', 'OUT_FOR_DELIVERY']`.
   - If `activeCount > 0` → `409 Conflict` (`"Cannot go offline while you have active deliveries in progress."`).
   - Otherwise sets `availabilityStatus = 'OFFLINE'` and `availabilityUpdatedAt = nowIso`.
4. Emits `delivery_partner.availability.updated` to `partner:<id>` and `tenant:<tenantId>:admin`, and writes a `CompanyAuditLogModel` entry (`PARTNER_AVAILABILITY_ONLINE` / `PARTNER_AVAILABILITY_OFFLINE`).

### 2.3 Verified Supporting Endpoints
- `GET /api/v1/delivery-partner/auth/session` → returns live `accountStatus`, `kycStatus`, `availabilityStatus`, `availabilityUpdatedAt`.
- `GET /api/v1/notifications/unread-count` & `GET /api/v1/notifications` → now support `DELIVERY_PARTNER` JWT cleanly.
- `GET /api/v1/delivery-partner/kyc/documents/:docId/file` → authenticated private profile photo stream (`PROFILE_PHOTO`).

---

## 3. Verified Socket.IO Events (`/realtime`)
- `delivery_partner.availability.updated` → `{ partnerId, tenantId, availabilityStatus, isOnline, activeCount, updatedAt }`
- `delivery_partner.kyc.updated` → `{ partnerId, accountStatus, kycStatus, ... }`
- `notification.created` → real-time notification badge refresh trigger
