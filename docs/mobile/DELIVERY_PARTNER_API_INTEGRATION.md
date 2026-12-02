# BUILDORA 60 – Delivery Partner API Integration Matrix

> **Base Prefix:** `/api/v1` (Dev Android emulator: `http://10.0.2.2:3000/api/v1`, Dev iOS/Web: `http://localhost:3000/api/v1`, Prod: `https://buildora-vl8k.onrender.com/api/v1`)  
> **Required Tenant Header:** `x-tenant-id: <tenantId>` (default `tenant-buildora-blr`)  
> **Realtime Namespace:** `/realtime` (`Socket.IO`)

---

## 1. Existing Backend Endpoints Relevant to Delivery (Verified)

| Endpoint | Method | Controller / File | Current Auth | Current Behavior & Notes |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery/available-orders` | `GET` | `DeliveryController` (`delivery.controller.ts`) | Admin JWT (`delivery:manage`) OR `x-partner-id` (`ACTIVE`) | Returns `vendorOrders` in `READY_FOR_PICKUP` / `READY_FOR_DISPATCH` with `pickupWarehouseId`, `pickupAddress`, `deliveryAddress`, `shipment`. **Gap:** Must transition to Bearer JWT auth & filter by partner's eligible vehicle/pincodes. |
| `/api/v1/delivery/assignments/:orderId/accept` | `POST` | `DeliveryController` | Admin JWT OR `x-partner-id` | Calls `fulfilmentLifecycleService.assignDispatchVehicle(...)`. Requires `vehicleNumber`. Validates `VEHICLE_CAPACITY_SPECS`. **Gap:** No race-condition atomic lock or `409 Conflict` if already assigned. |
| `/api/v1/delivery/assignments/:orderId/pickup` | `POST` | `DeliveryController` | Admin JWT OR `x-partner-id` | Sets `ShipmentRecord` & `VendorOrder` to `PICKED_UP`. Checks `READY_FOR_PICKUP`/`READY_FOR_DISPATCH`. **Gap:** Does not verify `shipment.partnerId === actor.id`. |
| `/api/v1/delivery/assignments/:orderId/out-for-delivery` | `POST` | `DeliveryController` | Admin JWT OR `x-partner-id` | Updates status to `OUT_FOR_DELIVERY`. **Gap:** Missing partner ownership & prior `PICKED_UP` status guard. |
| `/api/v1/delivery/assignments/:orderId/deliver` | `POST` | `DeliveryController` | Admin JWT OR `x-partner-id` | Calls `confirmSiteDelivery` (checks `deliveryOtp` when present, sets `DELIVERED`, creates GST invoice & `ensureDeliveredFinancials`). **Gap:** Missing mandatory `deliveryOtp` enforcement if unset & missing ownership guard. |
| `/api/v1/company-admin/delivery/overview` | `GET` | `CompanyAdminController` | Admin JWT (`delivery:read`) | Returns `partners`, `dispatches`, `readyForDispatchOrders`, `pincodes`. |
| `/api/v1/company-admin/delivery/partners` | `POST` / `PATCH :id` | `CompanyAdminController` | Admin JWT (`delivery:manage`) | Fleet company CRUD (`CompanyDeliveryPartnerRecord`). |
| `/api/v1/company-admin/delivery/assign` | `POST` | `CompanyAdminController` | Admin JWT (`delivery:manage`) | Admin manual assignment with `validateVehicleCapacity()`. |
| `/api/v1/company-admin/delivery/assignments/:orderId/status` | `PATCH` | `CompanyAdminController` | Admin JWT (`delivery:manage`) | Admin transit update (`IN_TRANSIT`, `OUT_FOR_DELIVERY`, `DELIVERY_DELAYED`, `FAILED_ATTEMPT`, `DELIVERED`). |
| `/api/v1/company-admin/delivery/assignments/:orderId/confirm-delivery` | `POST` | `CompanyAdminController` | Admin JWT (`delivery:manage`) | Admin-assisted site OTP delivery confirmation. |
| `/api/v1/company-admin/delivery/pincodes` | `POST` / `DELETE :pincode` | `CompanyAdminController` | Admin JWT (`delivery:manage`) | Manages `ServiceableZoneModel` (`pincode`, `locality`, `etaMinutes`, `expressAvailable`). |
| `/api/v1/vendor/orders/:id/ready-for-pickup` | `POST` | `VendorController` | Vendor JWT | Marks `VendorOrder` -> `READY_FOR_PICKUP`, creates `ShipmentRecord` with 4-digit `deliveryOtp`, resolves `pickupWarehouseId`. |
| `/api/v1/orders/:idOrNumber/track` | `GET` | `OrdersController` | Customer JWT / Guest (own order) | Exposes `vendorSplits[]`, `shipments[]`, `trackingEvents[]`, `deliveryOtp` (to Customer). |
| `/api/v1/notifications/*` | `GET`/`PATCH`/`POST`/`DELETE` | `NotificationsController` | Customer/Admin/Vendor JWT | Shared notification center (`PlatformNotificationModel`). **Gap:** Needs `DELIVERY_PARTNER` token recognition. |
| `/api/v1/serviceability/pincode/:pincode` | `GET` | `ServiceabilityController` | Public | Returns serviceable localities & ETA configuration. |

---

## 2. Required Backend API Extensions (Minimal NestJS Additions in Later Phases)

All new endpoints extend the existing NestJS backend (`services/backend/api`) under `/api/v1/delivery-partner/*` (implementing the empty `DeliveryPartnersModule` + upgrading `DeliveryModule`) and `/api/v1/company-admin/delivery-partners/*`.

### A. Authentication & Session (`Phase 3`)
| Endpoint | Method | Auth | Request Payload / Params | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/auth/request-otp` | `POST` | Public (Rate-limited) | `{ phone, tenantId? }` | Generates SMS/OTP; never returns OTP in production; supports registration or login. |
| `/api/v1/delivery-partner/auth/verify-otp` | `POST` | Public | `{ phone, otp, deviceId?, fcmToken? }` | Validates OTP; issues `{ accessToken, refreshToken, partner }` (`role: 'DELIVERY_PARTNER'`, `tokenType: 'DELIVERY_PARTNER'`). |
| `/api/v1/delivery-partner/auth/refresh` | `POST` | Public (`refreshToken`) | `{ refreshToken }` | Rotates access token cleanly for `Dio` `QueuedInterceptorsWrapper`. |
| `/api/v1/delivery-partner/auth/session` | `GET` | Bearer Partner JWT | — | Returns `{ authenticated, partner, onboardingStatus, kycStatus, availabilityStatus }`. |
| `/api/v1/delivery-partner/auth/logout` | `POST` | Bearer Partner JWT | `{ refreshToken?, fcmToken? }` | Revokes session & unregisters FCM push token. |

### B. Onboarding, KYC & Admin Verification (`Phase 4`)
| Endpoint | Method | Auth | Payload / Params | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/onboarding` | `PUT` | Partner JWT | `{ fullName, email?, address, city, pincode, emergencyContact, vehicle: { type, makeModel?, registrationNumber, ownershipType }, bankDetails?: {...}, termsAccepted }` | Saves onboarding draft or submits for Admin KYC verification (`PENDING_VERIFICATION`). |
| `/api/v1/delivery-partner/kyc/upload` | `POST` | Partner JWT (`multipart/form-data`) | `docType` (`PROFILE_PHOTO`, `AADHAAR_FRONT`, `AADHAAR_BACK`, `PAN_CARD`, `DRIVING_LICENCE`, `VEHICLE_RC`, `INSURANCE`, `BANK_PROOF`, `ADDITIONAL`), `docNumber?`, `file` | Reuses `StorageService` magic-byte/size validation; increments document `version`; supports reupload for `REJECTED` / `RESUBMISSION_REQUIRED`. |
| `/api/v1/delivery-partner/kyc/status` | `GET` | Partner JWT | — | Returns overall `kycStatus`, document list with rejection reasons, and any admin-requested additional documents. |
| `/api/v1/company-admin/delivery-partners` | `GET` / `PATCH :id/verify` / `PATCH :id/kyc/:docId` / `POST :id/kyc-requests` | Admin JWT (`delivery:manage`) | Verification decision, rejection reason, or additional document request | Enables Admin to review & approve/reject individual riders and KYC documents (mirrors Admin Vendor KYC workflow). |

### C. Dashboard & Availability (`Phase 5`)
| Endpoint | Method | Auth | Payload / Params | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/dashboard` | `GET` | Partner JWT | — | Real metrics: `availabilityStatus`, `todayAssignedCount`, `activeDeliveryCount`, `completedTodayCount`, `pendingRequestsCount`, `todayEarnings`, `weeklyEarnings`, `onTimeRate`, `activeAssignmentSummary`. |
| `/api/v1/delivery-partner/availability` | `PATCH` | Partner JWT | `{ online: boolean, lat?: number, lng?: number }` | Validates `kycStatus === 'APPROVED' && status === 'ACTIVE'`. Returns `409 Conflict` if `online: false` while partner holds an active delivery in `ASSIGNED | PICKED_UP | OUT_FOR_DELIVERY`. |

### D. Assignments, Pickup, POD & History (`Phases 6–10`)
| Endpoint | Method | Auth | Payload / Params | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery/available-orders` | `GET` | Partner JWT | `?lat=&lng=` | Filters by `tenantId`, partner's verified `vehicleType` capacity vs `totalWeightKg`, serviceable pincodes, and excludes expired/already-claimed offers or offers previously rejected by this partner. |
| `/api/v1/delivery/assignments/:orderId/accept` | `POST` | Partner JWT | `{ vendorOrderId, vehicleNumber?, driverPhone? }` | **Atomic claim lock:** rejects with `409 Conflict` if `shipment.partnerId` already set or offer expired. Sets `DispatchAssignment`, `Shipment.status = 'ASSIGNED'`, returns full pickup location + customer summary. |
| `/api/v1/delivery/assignments/:orderId/reject` | `POST` | Partner JWT | `{ vendorOrderId, reason? }` | Logs rejection in `DispatchOfferLog`, removes from partner's queue, triggers backend reassignment to next eligible partner & Admin alert if none available. |
| `/api/v1/delivery/assignments/active` | `GET` | Partner JWT | — | Returns all active tasks owned by this `partnerId` (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`) with warehouse coordinates, packing details, unloading instructions, and masked contact phone. |
| `/api/v1/delivery/assignments/:orderId/arrive-pickup` | `POST` | Partner JWT | `{ vendorOrderId, lat?, lng? }` | Records arrival timestamp & coordinates at vendor pickup warehouse in `trackingEvents`. |
| `/api/v1/delivery/assignments/:orderId/pickup` | `POST` | Partner JWT | `{ vendorOrderId, verifiedItemSkus[], packageCountVerified, photoUrl?, note?, lat?, lng? }` | Enforces `shipment.partnerId === partner.id` & `ASSIGNED`/`READY_FOR_PICKUP`. Sets `PICKED_UP`. |
| `/api/v1/delivery/assignments/:orderId/arrive-customer` | `POST` | Partner JWT | `{ vendorOrderId, lat?, lng? }` | Records arrival at customer delivery site. |
| `/api/v1/delivery/assignments/:orderId/pod-upload` | `POST` | Partner JWT (`multipart/form-data`) | `kind` (`PHOTO` \| `SIGNATURE`), `file` | Validates image/PNG/JPEG via `StorageService` and returns signed/stored URL for `/deliver`. |
| `/api/v1/delivery/assignments/:orderId/deliver` | `POST` | Partner JWT | `{ vendorOrderId, otp, recipientName, proofOfDeliveryUrl?, recipientSignature?, notes?, codCollectedAmount? }` | **Strict checks:** `shipment.partnerId === partner.id`, prior status in `PICKED_UP | IN_TRANSIT | OUT_FOR_DELIVERY`, mandatory `otp === shipment.deliveryOtp`, mandatory `proofOfDeliveryUrl` when configured. Updates to `DELIVERED` & credits `DeliveryEarningLedger`. |
| `/api/v1/delivery/assignments/:orderId/fail` | `POST` | Partner JWT | `{ vendorOrderId, reasonCode, notes?, lat?, lng? }` | Records `FAILED_DELIVERY` / `FAILED_ATTEMPT` audit event without deleting history. |
| `/api/v1/delivery/assignments/history` | `GET` | Partner JWT | `?status=&from=&to=&search=&page=&limit=` | Paginated completed, cancelled, failed, and rejected tasks strictly filtered to `partner.id`. |

### E. Live Location, Earnings, Notifications & Support (`Phases 9, 11–13`)
| Endpoint | Method | Auth | Payload / Params | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/location` | `POST` | Partner JWT | `{ lat, lng, accuracy?, heading?, speed?, activeOrderId? }` | Updates partner's last coordinates & active `ShipmentRecord.lastKnownLatLng`; emits `delivery.location.updated` ONLY to Admin + the active order's customer. |
| `/api/v1/delivery-partner/earnings/summary` | `GET` | Partner JWT | `?period=daily|weekly|monthly` | Returns real earnings/incentives/deductions & settlement totals from `DeliveryEarningLedger`. |
| `/api/v1/delivery-partner/earnings/transactions` | `GET` | Partner JWT | `?page=&limit=&type=` | Paginated trip payout & settlement history. |
| `/api/v1/delivery-partner/device-token` | `PUT` | Partner JWT | `{ fcmToken, platform }` | Registers FCM token for background push notifications. |
| `/api/v1/delivery-partner/support/tickets` | `GET` / `POST` | Partner JWT | `{ category, orderId?, vendorOrderId?, subject, description, attachments? }` | Creates ticket in `PlatformSupportTicketModel` with `source: 'DELIVERY_PARTNER'`. Never alters order status directly. |

---

## 3. Real-Time Socket.IO Contract (`/realtime`)

- **Connection Handshake:** `auth: { token: partnerAccessToken, tenantId }` (or `query: { portal: 'DELIVERY_PARTNER' }` with verified JWT).
- **Rooms Joined by Server:** `partner:${partnerId}`, `tenant:${tenantId}:partner:${partnerId}`, plus `tenant:${tenantId}:partners:online` (only while `availabilityStatus === 'ONLINE'`).
- **Server → Partner Events:**
  - `delivery.request.created` (new `READY_FOR_PICKUP` offer matching vehicle & zone)
  - `delivery.request.cancelled` / `delivery.request.expired` / `delivery.request.claimed` (immediately removes from request tray)
  - `delivery.assignment.updated` (admin reassignment or cancellation)
  - `kyc.status.updated` (KYC doc verified/rejected/additional doc requested)
  - `notification.created` (partner notifications)
- **Partner → Server / Broadcast:**
  - `delivery.location.ping` (throttled ~10–15s when active or every ~30s when online & moving >50m) → server emits `delivery.location.updated` exclusively to `tenant:${tenantId}:admin` and `customer:${activeCustomerId}`.

