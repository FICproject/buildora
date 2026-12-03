# BUILDORA 60 — Delivery Partner Phase 13: Profile API Mapping

## 1. Audited & Integrated Backend Endpoints

| Method | Endpoint | Auth / Guard | Reuse Source | Purpose |
|--------|----------|--------------|--------------|---------|
| `GET` | `/api/v1/delivery-partner/profile` | `DELIVERY_PARTNER` JWT + tenant check | `deliveryPartnerPersistenceService`, `sanitizePartnerKycResponse`, `getBankAccountSnapshot` | Returns unified profile, personal details, vehicle details, KYC status, masked bank summary, authenticated photo download path, auth security metadata, availability summary, and server capability flags. Available across `KYC_PENDING`, `PENDING_VERIFICATION`, `APPROVED`, `ACTIVE`, `REJECTED`, and `SUSPENDED` (read-only) states. |
| `PATCH` | `/api/v1/delivery-partner/profile` | `DELIVERY_PARTNER` JWT + tenant check + non-suspended/non-inactive | `deliveryPartnerPersistenceService.updatePartner`, `findByEmail`, `isValidEmailAddress`, `isValidIndianPincode` | Updates permitted personal fields (`email`, `residentialAddress`, `district`, `city`, `state`, `pincode`, plus `fullName` only while KYC is editable pre-approval). Explicitly rejects verified/locked identity fields (`409 Conflict` / `400 Bad Request`). |
| `POST` | `/api/v1/delivery-partner/profile/photo` | `DELIVERY_PARTNER` JWT + non-suspended + multipart `file` | `storageService.uploadPartnerKycDocument` (`MAX_KYC_DOC_SIZE_BYTES = 5 MB`) | Validates magic bytes (`JPG`, `PNG`, `WEBP` only), stores image via `storageService` (S3 or private local object storage), updates `PROFILE_PHOTO` version history in `kycDocuments`, and logs admin audit entry. |
| `DELETE` | `/api/v1/delivery-partner/profile/photo` | `DELIVERY_PARTNER` JWT + editable KYC draft | `storageService.deletePartnerDocumentFile` | Allowed **only** while KYC status is `NOT_STARTED`, `NOT_SUBMITTED`, or `DRAFT`. Blocked (`409 Conflict`) once KYC is submitted/approved because `PROFILE_PHOTO` is mandatory. |
| `GET` | `/api/v1/delivery-partner/profile/photo/file` | `DELIVERY_PARTNER` JWT + strict owner check | `storageService.getPartnerDocumentFilePath` | Private, `Cache-Control: private, no-store` streaming of owner's `PROFILE_PHOTO`. |
| `GET` | `/api/v1/delivery-partner/kyc/status` | `DELIVERY_PARTNER` JWT | Existing Phase 4 endpoint | Document verification statuses, rejection feedback, additional Admin document requests, and resubmission eligibility. |
| `GET` | `/api/v1/delivery-partner/earnings/bank-account` | `DELIVERY_PARTNER` JWT + `APPROVED` | Existing Phase 11 endpoint | Masked payout bank account + bank proof verification status (fallback/synced seamlessly with `/profile`). |
| `GET/PUT` | `/api/v1/notifications/preferences` | `DELIVERY_PARTNER` JWT | Existing Phase 12 endpoint | Manages optional notification toggles while enforcing mandatory `inApp` & `orderUpdates`. |
| `POST` | `/api/v1/delivery-partner/auth/logout` | Refresh token payload | Existing Phase 3 endpoint | Revokes refresh token `jti` on logout after FCM device token deregistration. |

## 2. Field Editability & Verification Matrix

| Field | Editable Pre-Approval (`DRAFT` / `REJECTED`) | Editable Post-Approval (`APPROVED` / `ACTIVE`) | Backend Validation & Policy |
|-------|----------------------------------------------|-----------------------------------------------|-----------------------------|
| `phone` | Locked (`409`) | Locked (`409`) | Primary OTP authentication identity; no mobile-change OTP flow exists. |
| `fullName` | Editable (`PATCH /profile` or KYC) | Locked (`409`) | Locked after KYC approval because Aadhaar/PAN/Licence verification depends on legal name match. |
| `dateOfBirth`, `gender` | Editable via KYC onboarding | Locked (`409`) | Verified age 18+ & identity requirement in Phase 4 KYC. |
| `email` | Editable | Editable | Format validated (`isValidEmailAddress`), duplicate partner email blocked (`409 Conflict`). |
| `residentialAddress`, `district`, `city`, `state`, `pincode` | Editable | Editable | City/State >= 2 chars, Residential Address >= 5 chars, valid 6-digit Indian PIN code. |
| `aadhaar`, `pan`, `drivingLicence`, `vehicleDetails`, `bankDetails` | Editable via Phase 4 KYC workflow only | Locked (`409`) | Verification-sensitive financial/compliance data; requires Admin KYC review. |
| `profilePhoto` | Upload, replace & delete (in draft) | Replace only (`409` on delete) | `JPG`/`PNG`/`WEBP`, max 5 MB, magic-byte validated, never stored raw in MongoDB. |
