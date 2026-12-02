# BUILDORA 60 — Vendor App Authentication & Security Specification

> **Phase 0 Deliverable (6/12)** | **Audited Services**: `VendorSecurityService`, `VendorController`, `NotificationsController`, `RealtimeGateway`, `@buildora/validation`

---

## 1. Authentication Flows Supported

### 1.1 Password Login (`POST /api/v1/vendor/auth/login`)
- **Identifier**: Registered business email OR 10-digit Indian mobile starting with `6–9` (optionally prefixed with `+91`).
- **Password Verification**: Constant-time PBKDF2-SHA512 (`10,000` iterations, 16-byte random salt, `"salt:hash"`).
- **Lockout Policy**:
  - 5 consecutive failed password attempts within a 15-minute sliding window lock the account for **15 minutes** (persisted via `failedLoginAttempts` & `lockedUntil` in MongoDB).
  - Returns HTTP `429 Too Many Requests` with `code: 'ACCOUNT_LOCKED'`, `minutesRemaining`.
  - Mobile UI must show an immediate `"Unlock via Forgot Password OTP"` CTA when `code == 'ACCOUNT_LOCKED'`.
- **Tokens Issued**:
  - `token` (Access JWT): HS256 signed with `JWT_SECRET`, `exp` = **7 days** (`86400 * 7` seconds), payload `{ sub: vendorId, email, iss: 'buildora-60', iat, exp }`.
  - `refreshToken`: Opaque `rf_<64 hex chars>` persisted on the `vendors` document.

### 1.2 OTP Login (`POST /vendor/auth/send-otp` + `POST /vendor/auth/login-otp`)
- `send-otp` with `type: 'LOGIN'` validates that the vendor exists and is **not `SUSPENDED`** (returns `403` if suspended).
- Generates a 6-digit CSPRNG OTP (`crypto.randomInt`), stores SHA-256 hash with **10-minute expiry**, **60-second resend cooldown**, max **5 requests / 15 min**, max **4 verification attempts**.
- `login-otp` verifies and consumes the single-use OTP, clears failed login lockouts, and returns `{ token, refreshToken, status, redirectTo, vendor }`.

### 1.3 Forgot Password (`POST /vendor/auth/forgot-password/send-otp` + `/reset`)
- Sends `PASSWORD_RESET` OTP to registered email or mobile.
- Resets password after enforcing complexity: **min 8 chars, 1 uppercase, 1 lowercase, 1 digit, 1 special char** (`!@#$%^&*...`), plus `newPassword === confirmPassword`.
- Clears account lockout (`failedLoginAttempts = 0`, `lockedUntil = 0`), logs `PASSWORD_RESET` audit entry, and dispatches security notification.

### 1.4 5-Step Registration Wizard (`POST /vendor/registration/step1` -> `save-draft` -> `submit`)
- Step 1 verifies Email OTP (`REGISTRATION_EMAIL`) and Mobile OTP (`REGISTRATION_MOBILE`) inline and creates a `DRAFT` vendor account with a session JWT + `refreshToken`.
- Steps 2–5 save progress via `PUT /vendor/registration/save-draft`.
- Final submission (`POST /vendor/registration/submit`) transitions status to `SUBMITTED` and generates `applicationId`.

### 1.5 Token Refresh & Session Verification
- On protected screen navigation or app resume, call `GET /api/v1/vendor/auth/me` to verify live backend `status` rather than trusting cached status.
- On HTTP `401` (for non-auth endpoints), Dio `QueuedInterceptor` performs a single-flight `POST /vendor/auth/refresh` with `{ refreshToken }`, updates `FlutterSecureStorage`, and replays queued requests. If refresh fails, wipe tokens and route to `/login`.
- Logout (`POST /vendor/auth/logout`) revokes `refreshToken` server-side, disconnects Socket.IO `/realtime`, and clears `FlutterSecureStorage`.

---

## 2. Vendor Account Status State Machine & Routing Guard

Mirrors `ProtectedRoute.tsx` (`getVendorRedirect`) and `vendor.controller.ts` (`getVendorRedirectUrl`):

```mermaid
stateDiagram-v2
    [*] --> DRAFT: Step 1 Registration
    DRAFT --> SUBMITTED: Submit Application
    SUBMITTED --> UNDER_REVIEW: Admin Opens Review
    UNDER_REVIEW --> APPROVED: Admin Approves
    UNDER_REVIEW --> RESUBMISSION_REQUIRED: Admin Requests Changes
    UNDER_REVIEW --> REJECTED: Admin Rejects
    RESUBMISSION_REQUIRED --> SUBMITTED: Vendor Edits & Resubmits
    REJECTED --> SUBMITTED: Vendor Edits & Resubmits
    APPROVED --> ACTIVE: Operational
    APPROVED --> SUSPENDED: Admin Suspends
    ACTIVE --> SUSPENDED: Admin Suspends
```

| `vendor.status` | Allowed Mobile Destinations | Dashboard / Catalog / Orders Access |
|---|---|---|
| `DRAFT` | `VendorRegistrationWizardScreen` | **Blocked** |
| `SUBMITTED`, `UNDER_REVIEW` | `ApplicationStatusScreen` | **Blocked** |
| `RESUBMISSION_REQUIRED` | `ApplicationStatusScreen`, `VendorRegistrationWizardScreen`, `RejectionRevisionScreen` | **Blocked** |
| `REJECTED` | `ApplicationStatusScreen`, `RejectionRevisionScreen` | **Blocked** |
| `SUSPENDED` | `AccountRestrictedScreen` | **Blocked** |
| `APPROVED`, `ACTIVE` | Full Vendor Portal (`Dashboard`, `Orders`, `Products`, `Inventory`, `Warehouses`, `Earnings`, `Invoices`, `Reports`, `Profile`, `Settings`, `Support`) | **Allowed** |

---

## 3. Data Protection, Encryption & File Upload Security

1. **Secure Token Storage**:
   - Store `accessToken` and `refreshToken` exclusively in `flutter_secure_storage` (Android Keystore / iOS Keychain). Never store tokens in `SharedPreferences` or plain files.
   - Cached non-sensitive vendor summary (store name, status) may live in `SharedPreferences` for fast UI boot, always overwritten by `GET /vendor/auth/me`.
2. **PII & Financial Masking**:
   - Backend encrypts Aadhaar, PAN, and Bank Account numbers at rest with **AES-256-GCM** (`enc:v1:<iv>:<tag>:<ciphertext>`) and masks them (`XXXX XXXX 1234`, `AB***1234F`, `••••1234`) in `serializeVendorProfile()`.
   - Mobile logs (`Dio` `LogInterceptor` or crash reporters) **must never** log `Authorization` headers, `refreshToken`, `password`, `aadhaarNumber`, `pan`, `accountNumber`, or OTP codes.
3. **File Upload Validation (Client + Server Parity)**:
   - **Logo & Product Images**: Only `.jpg`, `.jpeg`, `.png`, `.webp`, max **5 MB** (`5 * 1024 * 1024` bytes); product images require **200×200px to 6000×6000px**; backend verifies binary magic bytes.
   - **KYC Documents**: Only `.pdf`, `.jpg`, `.jpeg`, `.png`, `.webp`, max **5 MB**; backend verifies magic bytes and stores securely outside public static paths (`GET /vendor/kyc-documents/:docId/file` requires Bearer auth + vendor ownership check).
4. **Vendor Ownership & Cross-Tenant Isolation**:
   - All `/vendor/*` endpoints call `resolveStrictAuthenticatedVendor(authHeader)` and filter by `vendor.id` and `vendor.tenantId`. Cross-vendor access returns `403 Forbidden`.
   - Frontend route guards are UX conveniences only; backend guards remain authoritative.
5. **Team RBAC Gap Note**:
   - `VendorSettingsPage` / `VendorTeamPage` manage 7 `VendorRole` definitions (`VENDOR_OWNER`, `VENDOR_ADMIN`, `CATALOG_MANAGER`, `INVENTORY_MANAGER`, `ORDER_MANAGER`, `FINANCE_MANAGER`, `SUPPORT_STAFF`) and permissions via `/vendor/team/*`.
   - However, `VendorController` currently authenticates vendor-entity JWTs (`sub: vendorId`) rather than individual employee accounts. Mobile will preserve the full Team RBAC management UI (`GET/POST/PUT/DELETE /vendor/team/*` + audit logs) while documenting that employee-level login tokens are not yet issued by the backend.
