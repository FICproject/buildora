# BUILDORA 60 — Delivery Partner Phase 10: Delivery History API Mapping

All endpoints are served under `/api/v1/delivery` by `DeliveryController` (`services/backend/api/src/modules/delivery/controllers/delivery.controller.ts`), protected by `resolveAuthorizedDeliveryActor()` requiring a valid Delivery Partner JWT (`DELIVERY_PARTNER_ROLE`), matching `tenantId`, approved KYC/Account status, and optional `x-tenant-id` check.

---

## 1. Endpoints Inventory

| Endpoint | Method | Purpose | Read-Only | Existing/New |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery/assignments/history` | `GET` | Paginated, filtered, searchable delivery history list with server counts | Yes | **Added in Phase 10** (planned in Phase 0 `DELIVERY_PARTNER_API_INTEGRATION.md`) |
| `/api/v1/delivery/assignments/history/:id` | `GET` | Read-only full history detail by `vendorOrderId` or `shipmentId` | Yes | **Added in Phase 10** |
| `/api/v1/delivery-partner/dashboard` | `GET` | Returns dashboard `recentActivity` (latest 8) & `deliverySummary` counts | Yes | Existing (Phase 5) |
| `/api/v1/delivery/requests/:id` | `GET` | Request/assignment inspection endpoint (used during active phases) | Yes | Existing (Phase 6–8) |

---

## 2. `GET /api/v1/delivery/assignments/history`

### Query Parameters
| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `status` | `string` | `ALL` | Category filter: `ALL`, `COMPLETED`, `CANCELLED`, `FAILED`, `REJECTED`, `EXPIRED` (case-insensitive) |
| `search` | `string` | `""` | Case-insensitive substring search on `orderNumber`, `vendorOrderId`, `shipmentId`, `vendorName`, `pickup.warehouseName`, `delivery.area`, `delivery.recipientName`, `cancellationReason`, `failureReason` |
| `from` | `string` | `null` | Start date (`YYYY-MM-DD` parsed as `00:00:00.000Z` or full ISO timestamp) compared against event timestamp |
| `to` | `string` | `null` | End date (`YYYY-MM-DD` extended to `23:59:59.999Z` or full ISO timestamp) compared against event timestamp |
| `sort` | `string` | `newest` | `newest` (descending event timestamp) or `oldest` (ascending event timestamp) |
| `page` | `number` | `1` | 1-based page number (`>= 1`) |
| `limit` | `number` | `15` | Page size (`1` to `50`) |

### Response Payload
```json
{
  "success": true,
  "items": [
    {
      "id": "vo-101",
      "vendorOrderId": "vo-101",
      "shipmentId": "shp-101",
      "orderNumber": "ORD-2026-0091",
      "parentOrderId": "ord-0091",
      "vendorId": "vnd-001",
      "vendorName": "Apex RMC & Aggregates",
      "historyCategory": "COMPLETED",
      "orderStatus": "DELIVERED",
      "shipmentStatus": "DELIVERED",
      "eventTimestamp": "2026-12-02T14:22:00.000Z",
      "isReadOnly": true,
      "isMultiVendorSplit": true,
      "splitLabel": "Vendor Split • Apex RMC & Aggregates",
      "productSummary": "OPC 53 Cement x20",
      "itemCount": 1,
      "totalQuantity": 20,
      "packageCount": 20,
      "totalWeightKg": 1000,
      "pickup": {
        "warehouseId": "wh-01",
        "warehouseName": "Peenya Batching Yard",
        "area": "Peenya, Bengaluru",
        "address": "Plot 42, Peenya Industrial Area, Bengaluru",
        "latitude": 13.0285,
        "longitude": 77.5197,
        "arrivedAtPickupAt": "2026-12-02T13:10:00.000Z",
        "pickedUpAt": "2026-12-02T13:20:00.000Z"
      },
      "delivery": {
        "area": "Whitefield, Bengaluru",
        "address": "Site 14, ITPL Main Rd, Whitefield, Bengaluru",
        "latitude": 12.9698,
        "longitude": 77.75,
        "recipientName": "Ramesh Site Engg",
        "maskedPhone": "******4321",
        "outForDeliveryAt": "2026-12-02T13:25:00.000Z",
        "deliveredAt": "2026-12-02T14:22:00.000Z"
      },
      "pod": {
        "otpRequired": true,
        "otpVerified": true,
        "otpVerifiedAt": "2026-12-02T14:21:10.000Z",
        "proofOfDeliveryUrl": "/api/v1/delivery/assignments/ORD-2026-0091/pod-evidence/ev-1",
        "hasSignature": true,
        "deliveryRemarks": "Handed to site supervisor"
      },
      "cancellation": null,
      "failure": null,
      "rejection": null,
      "expiry": null,
      "metrics": {
        "distanceKm": null,
        "estimatedMinutes": null,
        "partnerEarning": null,
        "partnerEarningConfigured": false,
        "unavailableReason": "Earnings & settlement ledger will be enabled in Phase 11."
      }
    }
  ],
  "counts": {
    "all": 12,
    "completed": 5,
    "cancelled": 3,
    "failed": 2,
    "rejected": 1,
    "expired": 1
  },
  "pagination": {
    "page": 1,
    "limit": 15,
    "totalItems": 12,
    "totalPages": 1,
    "hasNextPage": false,
    "hasPreviousPage": false
  },
  "filters": {
    "status": "ALL",
    "search": "",
    "from": null,
    "to": null,
    "sort": "newest"
  },
  "meta": {
    "earningsConfigured": false,
    "distanceConfigured": false,
    "syncedAt": "2026-12-03T10:30:00.000Z"
  }
}
```

---

## 3. `GET /api/v1/delivery/assignments/history/:id`

Resolves `:id` by `vendorOrderId` or `shipmentId` within `actor.tenantId`.
- Returns `403 ForbiddenException` if another partner owns the shipment or the requesting partner has no assignment/offer relationship with it.
- Returns `404 NotFoundException` if the ID does not exist or corresponds only to an in-progress active delivery / pending offer.
- Extends the summary payload with:
  - `items[]`: SKU, name, brand, unit, quantity, variantName
  - `packing`: package/bag/box/bundle/piece/pallet counts, totalWeightKg, dimensions, fragileHandling, loadingRequirements, notes
  - `timeline[]`: chronologically sorted deduplicated events merged from `shipment.trackingEvents`, `vendorOrder.statusHistory`, `vendorOrder.timeline`, and `dispatchOffer` events (`offeredAt`, `assignedAt`, `rejectedAt`, `expiredAt`, `cancelledAt`) — never fabricating timestamps
  - `pickupIssues[]`: recorded Phase 7 pickup discrepancy reports for `vendorOrderId` + `partnerId`
  - `tickets[]`: recorded delivery/failed-attempt support tickets linked to `vendorOrderId` + `partnerId`
  - **Security Stripping:** `shipment.deliveryOtp` is NEVER included; only `otpRequired`, `otpVerified`, and `otpVerifiedAt` are exposed. Unaccepted offers (`REJECTED` / `EXPIRED` / unaccepted `CANCELLED`) keep pickup/delivery street addresses masked (`area` only) and `contactPhone: null` (`maskedPhone: null`).
