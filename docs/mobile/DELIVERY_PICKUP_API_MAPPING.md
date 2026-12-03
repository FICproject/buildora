# BUILDORA 60 – Delivery Pickup API Mapping (Phase 7)

> **Base Prefix:** `/api/v1`  
> **Authentication:** `Authorization: Bearer <DELIVERY_PARTNER_ACCESS_TOKEN>` + `x-tenant-id`

---

## 1. Phase 7 Verified & Compatible Endpoints (`DeliveryController`)

### 1.1 `GET /api/v1/delivery/assignments/active` & `GET /api/v1/delivery/requests/:id`
- Enriched `pickup` object now includes audited warehouse metadata when available:
  - `warehouseId`, `warehouseName`, `address`, `city`, `state`, `pincode`
  - `latitude` (`number | null`), `longitude` (`number | null`) — sourced solely from `VendorWarehouse`; `null` when unconfigured (never fabricated).
  - `contactPerson`, `contactPhone` (authorized ONLY when `shipment.partnerId === actor.id`), `instructions`
  - `arrivedAtPickupAt` (`string | null`), `pickupConfirmedAt` (`string | null`)
- Includes capability flags:
  - `pickupVerification`: `{ otpRequired: false, qrRequired: false, geofenceConfigured: false, geofenceRadiusMeters: null, note: "Backend vendor pickup OTP/QR verification is not configured; confirmation uses partner ownership and goods checklist." }`
- Includes `pickupIssues[]` associated with this `vendorOrderId` (sanitized summary: `ticketId`, `ticketNumber`, `category`, `status`, `description`, `evidenceFileNames`, `createdAt`).
- **`deliveryOtp` remains strictly stripped.**

### 1.2 `POST /api/v1/delivery/assignments/:orderId/arrive-pickup`
- **Body:** `{ vendorOrderId?: string, lat?: number, lng?: number, note?: string }`
- **Validation:**
  - `DELIVERY_PARTNER` role -> `shipment.partnerId === actor.id` (`403 Forbidden` otherwise).
  - `shipment.status === 'ASSIGNED'` and `VendorOrder.status` not `CANCELLED` / `REJECTED` (`409 Conflict` if cancelled/already picked up).
- **Result (`200` / `201`):** Idempotent arrival timestamp (`arrivedAtPickupAt`) + `trackingEvents` entry + `order.status.updated` / `delivery.assignment.updated` Socket.IO emission to Partner, Vendor & Admin; returns updated request detail.

### 1.3 `POST /api/v1/delivery/assignments/:orderId/pickup-evidence`
- **Auth:** Partner JWT (`multipart/form-data`, `file`, field `vendorOrderId`)
- Uses `StorageService` magic-byte & 5 MB size check (JPG, PNG, WEBP, PDF stored privately under `uploads/delivery-partner-docs/` — never public directory).
- Validates ownership (`shipment.partnerId === actor.id`) before storing and returns `{ evidenceId, storageKey, fileName, mimeType, fileSize }`.
- Authorized download proxy: `GET /api/v1/delivery/assignments/:orderId/pickup-evidence/:evidenceId` (strictly checks partner ownership OR tenant admin `delivery:read`).

### 1.4 `POST /api/v1/delivery/assignments/:orderId/pickup-issue`
- **Body:** `{ vendorOrderId?: string, category: PickupIssueCategory, description: string, evidenceIds?: string[], idempotencyKey?: string }`
- Categories: `'MISSING_ITEM' | 'QUANTITY_MISMATCH' | 'DAMAGED_PACKAGING' | 'WRONG_ITEM' | 'PACKAGE_COUNT_MISMATCH' | 'OTHER_DISCREPANCY'`.
- **Guards:** Checks `shipment.partnerId === actor.id`, prevents duplicate open ticket per `idempotencyKey` or duplicate category/order submission (`409 Conflict` or idempotent replay cleanly), stores via `PlatformSupportTicketModel` (`source: 'DELIVERY_PARTNER'`), notifies Admin & Vendor, does **not** alter `VendorOrder.status` to `CANCELLED`.

### 1.5 `POST /api/v1/delivery/assignments/:orderId/pickup`
- **Body:** `{ vendorOrderId?: string, verifiedItemSkus?: string[], packageCountVerified?: boolean, note?: string }`
- **Strict Guards:**
  - `if (!shipment || shipment.partnerId !== actor.id)` -> `403 Forbidden` (`403` for unassigned or cross-partner pickup attempt!).
  - If `VendorOrder.status` or `Shipment.status` is `'CANCELLED'` or `'REJECTED'` -> `409 Conflict`.
  - If `Shipment.status` is already `'PICKED_UP'`, `'IN_TRANSIT'`, `'OUT_FOR_DELIVERY'`, or `'DELIVERED'` -> `409 Conflict` (prevents duplicate pickup confirmation!).
  - Requires `VendorOrder.status` in `['READY_FOR_PICKUP', 'READY_FOR_DISPATCH']`.
- Executes `fulfilmentLifecycleService.updateShipmentTransitStatus({ status: 'PICKED_UP', ... })`, logs verified checklist summary in `shipment.trackingEvents` / `pickupVerificationSummary`, emits `delivery.assignment.updated` to partner & admin, and returns sanitized updated assignment detail.
