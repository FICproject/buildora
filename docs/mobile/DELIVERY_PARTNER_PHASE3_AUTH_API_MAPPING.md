# BUILDORA 60 – Delivery Partner Phase 3 Auth & Registration API Mapping

> **Phase Scope:** Phase 3 ONLY (Authentication, OTP Request/Verify, Explicit Registration, Session Restore/Refresh, Secure Logout, Role Separation, Account Status Routing).
> **Prerequisite Audit Status:** Completed before Phase 3 coding on `services/backend/api` & `mobile/delivery-app`.
> **Out of Scope (Phase 4+):** KYC document upload (Aadhaar, PAN, DL, RC, bank details), online/offline availability, live dispatch offers, pickup/delivery operations, GPS tracking, and earnings ledger.

---

## 1. Mandatory Pre-Implementation Backend Audit Findings

| Audited Area | Verified Existing File(s) | Current Reality | Phase 3 Action |
| :--- | :--- | :--- | :--- |
| **Customer Auth** | `services/backend/api/src/modules/auth/controllers/auth.controller.ts`<br>`services/backend/api/src/common/customer-auth.util.ts` | Standalone `AuthController` at `/api/v1/auth/*` with HMAC-SHA256 `CUSTOMER` / `CUSTOMER_REFRESH` JWTs, 4-digit `crypto.randomInt` OTP, HMAC challenge hashes, 5-min expiry, 30s resend cooldown, 5 sends / 10min, 5 failed verify lock, IP rate limiters, `revokedRefreshJtis`, and `vendorNotificationService.sendSms(...)`. | Reuse SMS gateway + identical crypto/rate-limit/HMAC security standards inside an **isolated** Delivery Partner auth module. Never share Customer JWT `tokenType`/`secret` or `CompanyCustomerModel`. |
| **Vendor & Admin Security** | `vendor-security.service.ts`<br>`company-admin-security.service.ts` | Separate HMAC-SHA256 JWT roles (`VENDOR`, `COMPANY_ADMIN`). | Ensure Delivery Partner endpoints reject `CUSTOMER`, `VENDOR`, `COMPANY_ADMIN` tokens, and vice-versa. |
| **Delivery Partners NestJS Module** | `services/backend/api/src/modules/delivery-partners/delivery-partners.module.ts` | Empty placeholder (`export class DeliveryPartnersModule {}`), not imported in `AppModule`. | Activate `DeliveryPartnersModule`, add `DeliveryPartnerPersistenceService` (`DeliveryPartnerProfileModel`), `DeliveryPartnerAuthController`, and import into `AppModule`. |
| **Delivery Partner MongoDB Model** | `company-admin-persistence.service.ts` (`CompanyDeliveryPartnerSchema`) | `company_delivery_partners` is an admin fleet roster table (`name`, `phone`, `vehicleType`, `zone`) without individual rider onboarding/auth fields. | Add dedicated `DeliveryPartnerProfileModel` (`delivery_partner_profiles` collection, `strict: false`, unique `id` & normalized `phone` index) synced cleanly with backend data store. |
| **Dispatch Controller Guard** | `services/backend/api/src/modules/delivery/controllers/delivery.controller.ts` | `resolveAuthorizedDeliveryActor()` verifies `COMPANY_ADMIN` JWT or falls back to unauthenticated `x-partner-id` header. | Extend `resolveAuthorizedDeliveryActor()` to verify `DELIVERY_PARTNER` Bearer JWT first (extracting verified `partnerId`, `tenantId`, and checking account status). Reject Customer/Vendor JWTs with `403`. |
| **SMS Notification Gateway** | `services/backend/api/src/modules/vendors/services/vendor-notification.service.ts` | Supports Twilio & MSG91 via `sendSms({ phone, message, otp })` and honors `STRICT_OTP_PROVIDERS` / `OTP_DELIVERY_MODE`. | Reuse `vendorNotificationService.sendSms(...)` in `DeliveryPartnerAuthController` with server-env controlled dev OTP fallback (disabled in prod/strict SMS mode; never hardcoded OTP). |

---

## 2. Phase 3 REST API Contract (`/api/v1/delivery-partner/auth`)

### Base Header Contract
- `Accept: application/json`
- `Content-Type: application/json`
- `X-Tenant-Id: tenant-blr-01` (from `AppConfig.defaultTenantId`)
- `Authorization: Bearer <accessToken>` (required for `GET /session`, optional on `POST /logout`)

---

### 2.1 `POST /api/v1/delivery-partner/auth/request-otp`
Requests a 4-digit OTP for mobile login or new partner registration.

- **Request Body:**
  ```json
  {
    "phone": "9876543210",
    "purpose": "LOGIN" // "LOGIN" | "REGISTER" (default "LOGIN")
  }
  ```
- **Validation & Security Rules:**
  - Normalizes phone (`+91` stripped -> 10 digits matching `^[6-9]\d{9}$`); invalid -> `400 Bad Request`.
  - Enforces IP rate limit (30/10min), 30s per-phone resend cooldown (`429`), max 5 requests per 10 minutes (`429`).
  - When `purpose === "LOGIN"`: returns `404 Not Found` (`"No Delivery Partner account found for this mobile number. Please register first."`) if unregistered, or `403 Forbidden` if account status is `SUSPENDED`.
  - When `purpose === "REGISTER"`: returns `409 Conflict` (`"An account with this mobile number already exists. Please login instead."`) if already registered.
- **Response (`200 OK`):**
  ```json
  {
    "success": true,
    "message": "OTP sent to +91 9876543210",
    "phone": "9876543210",
    "purpose": "LOGIN",
    "challengeToken": "<signed-or-opaque-challenge-id>",
    "expiresInSeconds": 300,
    "resendAfterSeconds": 30,
    "devMode": true,
    "devOtp": "4829" // Omitted in live SMS / production mode
  }
  ```

---

### 2.2 `POST /api/v1/delivery-partner/auth/verify-otp`
Verifies the 4-digit OTP.
- For `purpose === "LOGIN"`: issues `DELIVERY_PARTNER` access + refresh JWTs and returns authenticated partner profile + live account status.
- For `purpose === "REGISTER"`: marks phone verified and returns a short-lived signed `registrationToken` (`15 min`) used by `POST /register` so registration cannot bypass OTP ownership verification.

- **Request Body:**
  ```json
  {
    "phone": "9876543210",
    "otp": "4829",
    "challengeToken": "<challenge-id>",
    "purpose": "LOGIN"
  }
  ```
- **Validation & Security Rules:**
  - Enforces max 5 wrong OTP attempts per challenge (`429 Too Many Requests`), expiry (`401`), single-use invalidation (`401`).
  - Rejects `SUSPENDED` partners on login (`403 Forbidden`).
- **Response (`200 OK` – `purpose: "LOGIN"`):**
  ```json
  {
    "success": true,
    "message": "Verification successful.",
    "role": "DELIVERY_PARTNER",
    "token": "<jwt-access-token>",
    "refreshToken": "<jwt-refresh-token>",
    "expiresIn": 86400,
    "refreshExpiresIn": 2592000,
    "accountStatus": "KYC_PENDING",
    "partner": {
      "id": "dp-176465...",
      "fullName": "Ramesh Kumar",
      "phone": "9876543210",
      "email": "ramesh@example.com",
      "city": "Bengaluru",
      "state": "Karnataka",
      "pincode": "560001",
      "role": "DELIVERY_PARTNER",
      "status": "KYC_PENDING",
      "kycStatus": "NOT_SUBMITTED",
      "isPhoneVerified": true,
      "createdAt": "2026-12-02T06:40:00.000Z"
    }
  }
  ```
- **Response (`200 OK` – `purpose: "REGISTER"`):**
  ```json
  {
    "success": true,
    "message": "Mobile number verified. Complete registration details.",
    "phone": "9876543210",
    "phoneVerified": true,
    "registrationToken": "<signed-registration-jwt-15m>"
  }
  ```

---

### 2.3 `POST /api/v1/delivery-partner/auth/register`
Creates a new independent Delivery Partner profile after OTP verification and signs them into a `KYC_PENDING` authenticated session.

- **Request Body:**
  ```json
  {
    "fullName": "Ramesh Kumar",
    "phone": "9876543210",
    "email": "ramesh@example.com",
    "city": "Bengaluru",
    "state": "Karnataka",
    "pincode": "560001",
    "referralCode": "BLR60",
    "termsAccepted": true,
    "registrationToken": "<signed-registration-jwt-15m>"
  }
  ```
- **Validation & Security Rules:**
  - Verifies `registrationToken` (`tokenType === 'DELIVERY_PARTNER_REG'`) and ensures `token.phone === normalizedPhone`.
  - Validates `fullName` (>= 2 chars), Indian 10-digit mobile (`^[6-9]\d{9}$`), valid email if provided, non-empty `city`/`state`, 6-digit Indian PIN code (`^[1-9]\d{5}$`), and `termsAccepted === true`.
  - Enforces uniqueness across `phone` and non-empty lowercase `email` (`409 Conflict` on duplicates).
  - Persists record in `DeliveryPartnerProfileModel` (`delivery_partner_profiles`) with initial status `KYC_PENDING` and `kycStatus: 'NOT_SUBMITTED'` (does NOT collect Aadhaar/PAN/RC/Bank uploads in Phase 3; reserved for Phase 4).
  - Immediately issues `token` + `refreshToken` so user progresses cleanly into the KYC Status / Onboarding gate.

---

### 2.4 `POST /api/v1/delivery-partner/auth/refresh`
Exchanges a valid `DELIVERY_PARTNER_REFRESH` JWT for a fresh access token.

- **Request Body:** `{ "refreshToken": "<jwt>" }`
- **Security Rules:** Rejects expired tokens (`401`), revoked refresh JTIs (`401`), wrong token types (e.g. Customer/Vendor tokens -> `401`/`403`), or suspended partners (`403`).
- **Response (`200 OK`):** `{ "success": true, "token": "<new-access-jwt>", "expiresIn": 86400, "role": "DELIVERY_PARTNER" }`

---

### 2.5 `GET /api/v1/delivery-partner/auth/session`
Validates the current Bearer access token on app launch (`SplashScreen -> StartupController -> AuthSessionNotifier.restoreSession()`) and returns authoritative backend status + profile.

- **Headers:** `Authorization: Bearer <accessToken>`
- **Response (`200 OK` – Valid `DELIVERY_PARTNER` session):**
  ```json
  {
    "authenticated": true,
    "role": "DELIVERY_PARTNER",
    "accountStatus": "KYC_PENDING",
    "partner": { ... }
  }
  ```
- **Response (`200 OK` or `401` when missing/invalid/non-partner token):**
  - If Bearer token is missing/expired/invalid/wrong role -> `{ "authenticated": false }` (or `401` on protected actions), prompting silent refresh attempt or clean redirect to `/login`.

---

### 2.6 `POST /api/v1/delivery-partner/auth/logout`
Invalidates the active refresh token session on the backend.

- **Request Body:** `{ "refreshToken": "<optional-refresh-jwt>" }`
- **Response (`200 OK`):** `{ "success": true, "message": "Logged out successfully." }`

---

## 3. Delivery Partner Account Status & Flutter Route Mapping

| Backend `status` | Meaning | Flutter `AuthStatus` | Target Route Guard Destination |
| :--- | :--- | :--- | :--- |
| Unauthenticated / Expired / Wrong Role | No valid partner token | `AuthStatus.unauthenticated` | `/login` (after onboarding complete) |
| `KYC_PENDING` | Registered + phone verified, KYC not yet submitted | `AuthStatus.authenticated` + `kycPending` | `/kyc` (Phase 3 placeholder w/ Logout until Phase 4 KYC wizard) |
| `PENDING_VERIFICATION` | KYC submitted, awaiting Company Admin review | `AuthStatus.pendingVerification` | `/account-status` (Verification Under Review screen + Refresh Status + Logout) |
| `REJECTED` | Admin rejected registration/KYC | `AuthStatus.rejected` | `/account-status` (Rejection reason + Resubmit KYC info + Logout) |
| `SUSPENDED` | Admin suspended partner account | `AuthStatus.suspended` | `/account-status` (Account Suspended screen + Support contact + Logout) |
| `APPROVED` / `ACTIVE` | Verified active delivery partner | `AuthStatus.authenticated` | `/dashboard` (Phase 3 ready placeholder w/ Logout until Phase 5 Dashboard) |
