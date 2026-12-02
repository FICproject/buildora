# BUILDORA 60 — Phase 3 Vendor Authentication & Registration API Mapping

> **Phase 3 Deliverable** | **Reference Sources**: `apps/vendor-web/src/pages/auth/*`, `apps/vendor-web/src/services/vendorApi.ts`, `packages/validation/src/index.ts`, `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`, `services/backend/api/src/modules/vendors/services/vendor-security.service.ts`

---

## 1. Verified Authentication & Session Endpoints

All routes are prefixed with `/api/v1` and require `X-Tenant-ID` (default `tenant-buildora-blr`).

| Flow | Method & Path | Auth | Verified Request Payload | Verified Response Shape |
|---|---|---|---|---|
| **Password Login** | `POST /vendor/auth/login` | Public | `{ identifier, password, rememberMe? }` | `{ success, message, token, refreshToken, expiresIn, status, redirectTo, vendor }` |
| **Request OTP** | `POST /vendor/auth/send-otp` | Public | `{ identifier, type: 'REGISTRATION_EMAIL' \| 'REGISTRATION_MOBILE' \| 'LOGIN' \| 'PASSWORD_RESET' }` | `{ success, message, cooldownSeconds: 60, deliveryProvider, devOtpHint? }` |
| **Verify OTP** | `POST /vendor/auth/verify-otp` | Public | `{ identifier, type, otp }` | `{ success, message, isVerified }` |
| **OTP Login** | `POST /vendor/auth/login-otp` | Public | `{ identifier, otp }` | `{ success, message, token, refreshToken, expiresIn, status, redirectTo, vendor }` |
| **Forgot Password Send OTP** | `POST /vendor/auth/forgot-password/send-otp` | Public | `{ identifier }` | `{ success, message, cooldownSeconds: 60, devOtpHint? }` |
| **Forgot Password Reset** | `POST /vendor/auth/forgot-password/reset` | Public | `{ identifier, otp, newPassword, confirmPassword }` | `{ success, message }` |
| **Session Prefill / Verify** | `GET /vendor/auth/me` | Bearer JWT | — | `{ success, status, redirectTo, vendor }` |
| **Refresh Token** | `POST /vendor/auth/refresh` | Public | `{ refreshToken }` (or `x-refresh-token` header) | `{ success, token, refreshToken, expiresIn, status, redirectTo, vendor }` |
| **Logout** | `POST /vendor/auth/logout` | Optional Bearer | — | `{ success, message }` |

### Error Codes & Security Rules (Verified in `vendor.controller.ts` & `vendor-security.service.ts`)
- **OTP Rules**: 6-digit CSPRNG numeric code (`crypto.randomInt`), **10-minute** expiry, **60-second** resend cooldown, max **5** requests per 15-minute window (`429`), max **4** verification attempts per code.
- **Lockout Rules**: 5 consecutive failed password attempts within 15 minutes lock the account for 15 minutes (`429 ACCOUNT_LOCKED` with `minutesRemaining`).
- **Auth Error Codes**: `401 ACCOUNT_NOT_REGISTERED`, `401 PASSWORD_RESET_REQUIRED`, `401 INVALID_CREDENTIALS`, `403 SUSPENDED` (on `send-otp` for suspended accounts), `404` on unknown identifier for `send-otp` / `forgot-password/send-otp`, `400` duplicate email/phone on registration (`status !== 'DRAFT'`).
- **Website Parity Notes**:
  - Email verification is inline 6-digit OTP (`REGISTRATION_EMAIL`) during Registration Step 1; there is no separate email verification link flow.
  - Referral code is not part of the backend registration schema and is intentionally omitted.

---

## 2. Verified Phase 3 Registration & Pincode Lookup Endpoints

> Detailed KYC document collection & bank proof upload belong to **Phase 4**. Phase 3 covers Steps 1–3 (`step1` + `save-draft` + `pincode-lookup`).

| Step | Method & Path | Auth | Verified Request Payload | Verified Response Shape |
|---|---|---|---|---|
| **Step 1 Account Creation + Draft JWT** | `POST /vendor/registration/step1` | Public | `{ ownerName, email, phone, password, confirmPassword }` | `{ success, message, vendorId, step: 2, token, refreshToken, expiresIn, vendor }` (`status: 'DRAFT'`) |
| **Save Registration Draft (Steps 2–3)** | `PUT /vendor/registration/save-draft` | Bearer JWT | `{ vendorId?, currentStep, wizardData }` (`legalBusinessName`, `storeName`, `businessType`, `businessRegistrationType`, `yearOfEstablishment?`, `website?`, `description?`, `pincode`, `state`, `district`, `city`, `area`, `completeAddress`, `termsAccepted`, `privacyAccepted`) | `{ success, message, currentStep, vendor }` |
| **Smart Postal Pincode Lookup** | `GET /vendor/pincode-lookup/:pincode` | Public | Path param 6-digit pincode (`^[1-9][0-9]{5}$`) | `{ success, pincode, country, state, city, district, localities[] }` |

---

## 3. JWT Token Structure & Role Isolation Notes

- **JWT Payload (`VendorSecurityService.generateTokens`)**: `{ sub: vendorId, email, iss: 'buildora-60', iat, exp }` (`7d` expiry, HS256).
- **Refresh Token**: Opaque `rf_<64 hex chars>` stored in MongoDB / memory (`vendor.refreshToken`).
- **Role Isolation**:
  - Backend vendor routes validate solely via `resolveStrictAuthenticatedVendor` against vendor collections (`vendors`), separate from Customer (`/customer/*`), Delivery Partner (`/delivery-partners/*`), and Admin (`/company-admin/*`) services.
  - Note: Individual employee RBAC tokens are not issued by the backend (`VendorRole` applies only to `/vendor/team/*` management records). Mobile client validates JWT issuer/claims (`sub`, `iss == 'buildora-60'`, rejecting explicit non-vendor `role`/`portal` claims if ever supplied) and delegates authoritative access control to backend guards.

---

## 4. Verified Vendor Account Statuses & Redirect Matrix

| Backend `vendor.status` | `VendorAccountStatus` | Mobile Access & Target Route |
|---|---|---|
| `DRAFT` | `draft` | Registration Wizard (`/register`) or Draft Status Summary (`/application-status`) — Operational portal blocked |
| `SUBMITTED`, `UNDER_REVIEW` | `pendingReview` | Application Status Screen (`/application-status`) — Operational portal blocked |
| `RESUBMISSION_REQUIRED` | `needsChanges` | Application Status (`/application-status`) or Revision Draft (`/register`) — Operational portal blocked |
| `REJECTED` | `rejected` | Rejection Details (`/rejection-details`) — Operational portal blocked |
| `SUSPENDED` | `suspended` | Account Restricted Screen (`/account-restricted`) — Operational portal blocked (`403` on OTP send) |
| `APPROVED`, `ACTIVE` | `approved` | Full Authorized Vendor Portal (`/dashboard`) |
