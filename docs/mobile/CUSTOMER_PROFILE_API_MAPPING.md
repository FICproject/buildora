# BUILDORA 60 — Customer Profile & Phone Verification API Mapping (Phase 15)

> **Audit Date:** 2026-12-02  
> **Backend Controller:** `services/backend/api/src/modules/customer/controllers/customer.controller.ts`  
> **Auth Controller:** `services/backend/api/src/modules/auth/controllers/auth.controller.ts`

---

## 1. Profile & Avatar Endpoints

| Method | Endpoint | Auth | Request / Query / Body | Response / Behaviour |
|---|---|---|---|---|
| `GET` | `/api/v1/customer/profile` | Customer JWT (`requireCustomer`) | — | Returns `{ id, name, phone, email, avatarUrl, isPhoneVerified, isEmailVerified, gstin, businessName, walletBalance, rewardPoints, status, createdAt, membership }` |
| `PUT` / `PATCH` | `/api/v1/customer/profile` | Customer JWT (`requireCustomer`) | `{ name?, email?, businessName?, gstin? }` (system fields ignored) | Validates name/email/GSTIN format, rejects duplicate email (`409`), persists to `CompanyCustomerModel`, returns updated profile + `membership` |
| `POST` | `/api/v1/customer/profile/avatar` | Customer JWT (`requireCustomer`) | Multipart `file` (JPG, PNG, WEBP <= 5 MB) | Added in Phase 15 gap fill. Magic-byte verified (`detectImageSignature`), stored on disk (`uploads/customer-avatars/`), saves URL/key (not binary) on customer record |
| `GET` | `/api/v1/customer/profile/avatar/:fileName` | Public / Image Cache Safe (`fileName` sanitized) | — | Serves validated avatar image bytes from `uploads/customer-avatars/` with strict basename traversal guard |
| `DELETE` | `/api/v1/customer/profile/avatar` | Customer JWT (`requireCustomer`) | — | Added in Phase 15 gap fill. Clears `avatarUrl` on customer record and deletes local file if owned |

---

## 2. Verified Dual-OTP Mobile Number Change Endpoints

| Method | Endpoint | Auth | Request Body | Verified Rules |
|---|---|---|---|---|
| `POST` | `/api/v1/customer/phone-change/initiate` | Customer JWT | `{ newPhone, currentPhone? }` | Validates Indian mobile `^[6-9]\d{9}$`, rejects same number and registered conflicts |
| `POST` | `/api/v1/customer/phone-change/verify-old` | Customer JWT | `{ sessionId, otp }` | Owner-checked (`session.userId === cust.sub`), max 3 attempts, 5m OTP TTL |
| `POST` | `/api/v1/customer/phone-change/verify-new` | Customer JWT | `{ sessionId, otp }` | Requires `oldVerified === true` first, max 3 attempts |
| `POST` | `/api/v1/customer/phone-change/resend` | Customer JWT | `{ sessionId, target: 'OLD' | 'NEW' }` | Enforces 30s cooldown & max 3 resends per session |
| `POST` | `/api/v1/customer/phone-change/confirm` | Customer JWT | `{ sessionId }` | Requires `oldVerified && newVerified`, persists updated phone + audit log |
| `POST` | `/api/v1/customer/phone-change/cancel` | Customer JWT | `{ sessionId }` | Cancels session cleanly if owner matches |
| `GET` | `/api/v1/customer/phone-change/audit-logs` | Customer JWT | — | Returns masked phone-change security audit events for `cust.sub` only |

---

## 3. Reused Phase 9, Phase 13 & Phase 14 Endpoints
- **Addresses (Phase 9):** `GET/POST /api/v1/customer/addresses`, `PUT/PATCH/DELETE /api/v1/customer/addresses/:id`, `PATCH /api/v1/customer/addresses/:id/default`
- **Membership (Phase 13):** `GET /api/v1/membership/status`, `GET /api/v1/membership/plans`, `GET /api/v1/membership/benefits`, `GET /api/v1/membership/history`
- **Notifications (Phase 14):** `GET/PUT /api/v1/notifications/preferences`, `DELETE /api/v1/notifications/device-token`
- **Auth Session (Phase 3):** `GET /api/v1/auth/session`, `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout`
- **Storefront Legal/Contact (Phase 14):** `GET /api/v1/config/store`, `GET /api/v1/faqs`, `POST /api/v1/contact`
