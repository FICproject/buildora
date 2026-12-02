# BUILDORA 60 – Delivery Assignment API Mapping (Phase 6)

> **Base Prefix:** `/api/v1`  
> **Authentication:** `Authorization: Bearer <DELIVERY_PARTNER_ACCESS_TOKEN>` (`tokenType: 'DELIVERY_PARTNER'`, `role: 'DELIVERY_PARTNER'`) + `x-tenant-id`

---

## 1. Verified & Extended Phase 6 Endpoints

### 1.1 `GET /api/v1/delivery/requests`
Returns partner-scoped sectioned delivery requests + summary counts + partner operational context:
- **`pendingRequests[]`**: Eligible `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` suborders (`shipment.partnerId == null`, not expired, not rejected by this partner, `totalWeightKg <= partner.maxWeightKg`).
- **`acceptedAssignments[]`**: Active pre-pickup/in-progress shipments where `shipment.partnerId === actor.partnerId` (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`).
- **`rejectedRequests[]`**: Requests previously rejected by this partner (with `rejectedAt` and optional `rejectionReason`).
- **`expiredRequests[]`**: Unclaimed offers whose `offerExpiresAt` elapsed while visible/offered.
- **`cancelledAssignments[]`**: Requests offered to or assigned to this partner that were later cancelled by Customer/Vendor/Admin.
- **`rejectionReasonsSupported`**: `false` (backend has no fixed partner refusal reason categories; optional free-text reason note allowed).

### 1.2 `GET /api/v1/delivery/available-orders` *(Existing endpoint hardened)*
- Preserved for backward compatibility with existing dispatch/tests; for `DELIVERY_PARTNER` callers now enforces partner ownership, vehicle suitability, filters out claimed/rejected/expired orders, and strips sensitive fields (`deliveryOtp`, full customer phone before acceptance).

### 1.3 `GET /api/v1/delivery/requests/:vendorOrderId`
Returns full sanitized details for a single delivery request or accepted assignment:
- `vendorOrderId`, `orderNumber`, `vendorId`, `vendorName`
- `status`, `requestStatus` (`PENDING_RESPONSE` | `ACCEPTED` | `REJECTED` | `EXPIRED` | `CANCELLED`)
- `items[]`: `{ productId, sku, name, brand, unit, quantity, variantName }` *(no vendor cost/commission internals)*
- `packing`: `{ packageCount, bagCount, boxCount, bundleCount, pieceCount, palletCount, totalWeightKg, dimensions, fragileHandling, loadingRequirements, notes }`
- `pickup`: `{ warehouseId, warehouseName, address, city, state, pincode, contactPhone (only when active/assigned), instructions, locationWarning }`
- `delivery`: `{ area, address (masked/area before accept; full address when assigned), city, state, pincode, contactName (assigned only), maskedPhone (assigned only), instructions }`
- `vehicle`: `{ requiredVehicleType, requiredMaxWeightKg, partnerVehicleType, partnerVehicleMaxWeightKg, isCompatible }`
- `timing`: `{ createdAt, readyForPickupAt, offeredAt, expiresAt, estimatedDeliveryTime }`
- `metrics`: `{ distanceKm: null, estimatedMinutes: null, partnerEarning: null, partnerEarningConfigured: false }`
- `deliveryOtp` is **strictly omitted** from all Phase 6 partner responses.

### 1.4 `GET /api/v1/delivery/assignments/active`
Returns all active shipments currently assigned to `actor.partnerId`.

### 1.5 `POST /api/v1/delivery/assignments/:orderId/accept`
- **Body:** `{ vendorOrderId?: string, vehicleNumber?: string (Admin only), vehicleType?: string (Admin only) }`
- **Partner enforcement:** Server extracts `actor.partnerId` from JWT and vehicle details from KYC-verified `partner.vehicleDetails`.
- **Conflict/Rejection Codes:**
  - `403 Forbidden`: Unapproved, KYC pending, suspended/inactive, offline (`availabilityStatus === 'OFFLINE'`), or cross-partner reassignment attempt.
  - `400 Bad Request`: Order not `READY_FOR_PICKUP` / `READY_FOR_DISPATCH`, or load exceeds partner `maxWeightKg`.
  - `409 Conflict`: Request already accepted by another partner, duplicate acceptance by same partner, partner already has an active assignment, or request cancelled.
  - `410 Gone` (mapped cleanly with `409`/`410`): Offer expired (`offerExpiresAt` elapsed).
- **Success (`200` / `201`):** `{ success: true, data: assignment, request: sanitizedDetail, shipments }`

### 1.6 `POST /api/v1/delivery/assignments/:orderId/reject`
- **Body:** `{ vendorOrderId?: string, reason?: string }`
- Validates partner eligibility & non-accepted status. Prevents duplicate rejections (`409 Conflict` if already rejected by this partner or already claimed).

---

## 2. Flutter Route & Endpoint Mapping
- `ApiEndpoints.deliveryRequests` -> `/delivery/requests`
- `ApiEndpoints.deliveryRequestDetail(id)` -> `/delivery/requests/:id`
- `ApiEndpoints.availableOrders` -> `/delivery/available-orders`
- `ApiEndpoints.activeAssignments` -> `/delivery/assignments/active`
- `ApiEndpoints.acceptAssignment(orderId)` -> `/delivery/assignments/:orderId/accept`
- `ApiEndpoints.rejectAssignment(orderId)` -> `/delivery/assignments/:orderId/reject`
