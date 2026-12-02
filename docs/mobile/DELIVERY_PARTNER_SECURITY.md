# BUILDORA 60 – Delivery Partner Security, RBAC & Location Privacy Architecture

---

## 1. Current Authentication Vulnerability & Remediation

| Finding | Current Code State | Security Risk | Required Fix (Phase 3) |
| :--- | :--- | :--- | :--- |
| **Header-Only Partner Auth** | `DeliveryController.resolveAuthorizedDeliveryActor()` trusts an unsigned `x-partner-id` HTTP header matched against `companyAdminDataService.deliveryPartners` (`delivery.controller.ts` lines 50–69). | Anyone knowing a partner ID (`partner-1`) can spoof `x-partner-id` to claim/pick up orders. | Require signed Bearer JWT (`tokenType: 'DELIVERY_PARTNER'`, `role: 'DELIVERY_PARTNER'`) bound to `partner.id` & `tenantId`; allow `x-partner-id` **only** when called via authenticated `CompanyAdmin` (`delivery:manage`) during admin-assisted testing/dispatch. |
| **Missing Ownership Lock** | `markOutForDelivery` and `completePartnerDelivery` do not assert `shipment.partnerId === actor.id` (`delivery.controller.ts` lines 192–240). | One partner could update/deliver another partner's shipment by passing `orderId`. | Enforce `if (shipment.partnerId !== actor.id) throw ForbiddenException` on every transit/POD/fail/pickup call. |
| **Race Condition on Accept** | `acceptDeliveryAssignment` does not atomically lock `DispatchAssignment` (`delivery.controller.ts` lines 101–155). | Two riders accepting simultaneously could overwrite each other's assignment. | Check existing claimed `shipment.partnerId` + atomic conditional MongoDB update (`findOneAndUpdate` where `partnerId` is null/`UNASSIGNED`), returning `409 Conflict` to the second partner. |
| **Conditional OTP Check** | `confirmSiteDelivery` skips OTP verification if `shipment.deliveryOtp` is empty (`fulfilment-lifecycle.service.ts`). | Allows unauthorized completion if OTP were absent. | Require non-empty `shipment.deliveryOtp` & exact OTP match whenever `actorRole === 'DELIVERY_PARTNER'`. |

---

## 2. Role & Permission Enforcement Matrix

Enforced strictly on the NestJS backend via JWT `tokenType` + `role` claims, AND mirrored in Flutter `GoRouter` guards.

| Resource / Action | `DELIVERY_PARTNER` (Own Scope Only) | `VENDOR` | `COMPANY_ADMIN` | `CUSTOMER` |
| :--- | :--- | :--- | :--- | :--- |
| Own Profile, Vehicle & KYC Upload | **ALLOW** (own ID) | DENY (`403`) | Admin Verify/Reject | DENY |
| Admin / Vendor / Customer Portals & Users | **DENY (`403`)** | Own vendor | ALLOW | Own customer |
| Product Catalog, Pricing, Stock Qty | **DENY (`403`)** | Own products | Manage catalog | Read public |
| Vendor Order Accept / Reject / Preparing / Ready | **DENY (`403`)** | **ALLOW** (own orders) | View/Override | Read own |
| Eligible Delivery Requests (`READY_FOR_PICKUP`) | **ALLOW** (filtered by tenant, vehicle, zone) | View own dispatches | ALLOW | DENY |
| Claim Assignment (`POST /accept`, `/reject`) | **ALLOW** (if `ACTIVE` & `ONLINE` & KYC verified) | Assign fleet | ALLOW | DENY |
| Pickup / Transit / POD Deliver (`POST /pickup`, `/deliver`) | **ALLOW** (ONLY `shipment.partnerId === partner.id`) | **DENY (`403` confirmed)** | Admin override | DENY (shows OTP) |
| Partner Earnings & Payout Ledger | **READ ONLY** (own `partnerId`) | Vendor settlements | Manage settlements | DENY |
| Customer Personal Data / Payment Cards | **MASKED** (name, delivery address, instructions, call mask) | Order customer name | Full access | Own data |

---

## 3. Data Privacy & PII Protection Rules

1. **Customer Data Minimization:**
   - Partner endpoints NEVER return customer email addresses, wallet balance, payment card/Razorpay IDs, full invoice financials, or unrelated customer order history.
   - Customer delivery phone numbers are masked or routed through business-approved call actions only while the delivery is `ASSIGNED` / `PICKED_UP` / `OUT_FOR_DELIVERY` (hidden once `DELIVERED`/`COMPLETED`).
2. **Vendor Data Minimization:**
   - Partner endpoints expose ONLY `pickupWarehouseName`, `pickupAddress`, warehouse pickup coordinates (when available), authorized pickup desk phone, item SKUs/names/quantities, and package/weight instructions—never vendor cost price, margin, bank details, or unrelated warehouses.
3. **KYC & Document Access Control:**
   - Uploads validated via `StorageService` (JPEG/PNG/PDF magic-byte verification, max size cap, sanitized extensions).
   - Sensitive Aadhaar/PAN/bank account numbers encrypted at rest via `vendorSecurityService` AES-256-GCM pattern and masked in GET responses (`XXXX XXXX 1234` via `@buildora/validation`).
4. **No Dev OTP Exposure & Zero Hardcoded Secrets:**
   - No universal OTP bypass (`1234` etc.) in codebase; `ALLOW_DEV_OTP_FALLBACK` disabled in production (`NODE_ENV === 'production'`).
   - All JWT access/refresh tokens stored in `FlutterSecureStorage` on device (never `SharedPreferences` or unencrypted logs).

---

## 4. Location Privacy & OS Permissions Policy (Android & iOS)

| State | Foreground Location | Background Location | Broadcast Scope | Justification / Policy |
| :--- | :--- | :--- | :--- | :--- |
| **Offline (No Active Task)** | **STOPPED** | **STOPPED** | None | Respects battery & privacy; partner is not tracked off-duty. |
| **Online (Idle / Waiting)** | Permitted on-screen / coarse or throttled updates (>= 100m displacement) | Optional / only if disclosed & enabled by partner for proximity dispatch | Internal dispatch matcher (`tenant:partners:online`) — **NEVER** exposed to customers or vendors | Clear disclosure dialog shown before OS prompt. |
| **Active Delivery (`ASSIGNED`..`OUT_FOR_DELIVERY`)** | Active (`distanceFilter: 25m`, interval ~10s) | Active (`ACCESS_BACKGROUND_LOCATION` on Android / `Always` with blue bar on iOS) **ONLY** while assignment is active | Admin Ops + **ONLY the active order's Customer** (`customer:<id>`) | Stops automatically when delivery transitions to `DELIVERED` or `FAILED`. |
| **Revoked Permission Handling** | Graceful blocker banner explaining why location is needed to stay Online or perform active deliveries, with "Open App Settings" deep link (`permission_handler`). | — | — | App remains navigable (History, Earnings, Profile, Support work offline/without GPS). |
