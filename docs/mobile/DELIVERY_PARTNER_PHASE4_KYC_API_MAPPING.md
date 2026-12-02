# BUILDORA 60 – Delivery Partner Phase 4 KYC & Verification API & Field Mapping

> **Phase Scope:** Phase 4 ONLY (KYC Onboarding Entry, KYC Introduction, Personal Info Prefill/Extension, Identity Docs, Driving Licence, Vehicle Details aligned with `VEHICLE_CAPACITY_SPECS`, Bank Details with masking & AES-256-GCM encryption, Private Document Upload, Draft Save & Final Submission, Status Tracking, Rejection & Versioned Resubmission, Admin Verification API Sync).
> **Out of Scope (Phase 5+):** Online/Offline availability toggle, Dashboard operational metrics, Delivery Request queue, Pickup/Delivery POD, Live GPS tracking, Earnings Ledger.

---

## 1. Mandatory Pre-Implementation Audit Summary

| Area | Audited Source | Verified Findings | Phase 4 Implementation Plan |
| :--- | :--- | :--- | :--- |
| **File Storage & Validation** | `services/backend/api/src/modules/vendors/services/storage.service.ts`<br>`packages/validation/src/index.ts` | `MAX_KYC_DOC_SIZE_BYTES = 5 MB`; `ALLOWED_KYC_DOC_MIME_TYPES` = `pdf, jpg, jpeg, png, webp`; `detectKycDocumentSignature()` validates magic bytes; stores private binary files on disk / S3 (never binary inside MongoDB). | Add `uploadPartnerKycDocument()` + `getPartnerDocumentFilePath()` in `StorageService` writing privately to `uploads/delivery-partner-docs/` (or S3 `delivery-partner-docs/`), returning private reference IDs/keys served **only** via authenticated partner/admin routes. |
| **Encryption & Masking** | `vendor-security.service.ts` (`encryptSensitive`/`decryptSensitive`)<br>`@buildora/validation` | AES-256-GCM encryption (`enc:v1:...`), `validateAadhaar`, `validatePAN`, `validateIFSC`, `validateBankAccount`, `validateBankName`, `maskAadhaar`, `maskPan`, `maskBankAccount`. | Encrypt Aadhaar, PAN, Driving Licence number, and Bank Account number at rest via `vendorSecurityService`; return masked values (`XXXX XXXX 1234`, `ABXXX1234F`, `XXXXXX7890`) in GET/review APIs. |
| **Vehicle Types & Capacity** | `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts` (`VEHICLE_CAPACITY_SPECS`) | Official fleet classes: `TWO_WHEELER` (`25 kg`), `MINI_TRUCK` (`800 kg`), `TATA_ACE` (`1,000 kg`), `PICKUP_VEHICLE` (`1,500 kg`), `LIGHT_COMMERCIAL_VEHICLE` (`3,500 kg`), `HEAVY_GOODS_VEHICLE` (`12,000 kg`). | Serve `VEHICLE_CAPACITY_SPECS` from backend `GET /kyc/requirements`; reject unsupported vehicle types on backend and disallow selecting unsupported types in Flutter. |
| **Partner Profile Model** | `delivery-partner-persistence.service.ts` (`DeliveryPartnerProfileModel`) | Phase 3 stores `id`, `tenantId`, `fullName`, `phone`, `email`, `city`, `state`, `pincode`, `status`, `kycStatus`. | Extend `DeliveryPartnerProfileModel` (`strict: false`) cleanly with `personalInfo`, `identityInfo`, `drivingLicence`, `vehicleDetails`, `bankDetails`, `kycDocuments[]`, `kycDocumentRequests[]`, `kycSubmittedAt`, `kycReviewedAt`, `kycReviewedBy`, `rejectionReason`, `kycRemarks`. |
| **Admin Portal Verification** | `company-admin.controller.ts`<br>`apps/company-admin-web/src/pages/CustomersLogisticsPage.tsx` | `CustomersLogisticsPage` renders company-managed `CompanyDeliveryPartner` fleet records (`/delivery/overview`); individual partner KYC approval endpoints (`/company-admin/delivery-partners/*`) were not yet implemented. | Implemented authenticated Company Admin backend endpoints (`/api/v1/company-admin/delivery-partners/*`) with `delivery:read`/`delivery:manage` RBAC, wired `DeliveryPartnersModule` in `AppModule`, and synced approved partners into `CompanyDeliveryPartnerModel` (`ACTIVE`). Web UI table in `apps/company-admin-web` remains a pending portal dependency (`apps/company-admin-web/src/pages/delivery-partners/index.ts`). |

---

## 2. Backend KYC Status State Machine

Aligned cleanly across `DeliveryPartnerProfileModel.status` & `kycStatus`:

| Overall `status` | `kycStatus` | Meaning | Flutter Destination |
| :--- | :--- | :--- | :--- |
| `KYC_PENDING` | `NOT_STARTED` / `NOT_SUBMITTED` | Phone verified, KYC wizard not started | `/kyc` → KYC Introduction screen |
| `KYC_PENDING` | `DRAFT` | Partial onboarding/upload saved | `/kyc` → Resume KYC at saved/incomplete step |
| `PENDING_VERIFICATION` | `SUBMITTED` | Partner submitted complete KYC | `/account-status` (or `/kyc/status`) → Submitted |
| `PENDING_VERIFICATION` | `UNDER_REVIEW` | Admin opened / actively verifying KYC | `/account-status` → Under Review |
| `APPROVED` / `ACTIVE` | `APPROVED` (`VERIFIED`) | Admin approved KYC; ready for dispatch phase | `/dashboard` |
| `REJECTED` | `REJECTED` | Admin rejected KYC with reason & rejected fields/docs | `/account-status` → View Reason + `"Fix & Resubmit KYC"` (`/kyc`) |
| `KYC_PENDING` / `REJECTED` | `RESUBMISSION_REQUIRED` | Admin requested additional/corrected docs | `/kyc` / `/kyc/status` → Resubmit requested/rejected items |
| `SUSPENDED` | `SUSPENDED` | Account restricted by Admin | `/account-status` → Suspended (read-only + Support + Logout) |

*Note:* Partners **never** self-approve `kycStatus = 'APPROVED'` or `status = 'ACTIVE'`. Only Company Admin RBAC (`delivery:manage`) can set `APPROVED`, `REJECTED`, `RESUBMISSION_REQUIRED`, or `SUSPENDED`.

---

## 3. Delivery Partner KYC Endpoints (`/api/v1/delivery-partner`)

All endpoints require `Authorization: Bearer <DELIVERY_PARTNER_ACCESS_TOKEN>` verified by `requireDeliveryPartner()`, isolating access strictly to `token.partnerId`.

### 3.1 `GET /api/v1/delivery-partner/kyc/requirements` & `GET /api/v1/delivery-partner/kyc/status`
- Returns:
  - `partner`: sanitized partner summary & registration prefill (`fullName`, `phone`, `email`, `city`, `state`, `pincode`).
  - `accountStatus`, `kycStatus`, `submissionVersion`, `submissionHistory[]`, `submittedAt`, `updatedAt`, `reviewedAt`, `rejectionReason`, `adminRemarks`, `canEdit`, `canSubmit`, `canResubmit`.
  - `requirements`:
    - `estimatedProcessingTime`: `null` (none configured server-side — Flutter does not invent SLA promises).
    - `uploadLimits`: `{ maxFileSizeBytes: 5242880, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'] }`.
    - `vehicleCatalog`: derived from `VEHICLE_CAPACITY_SPECS` (`code`, `label`, `maxWeightKg`, `suitability`, `requiresDrivingLicence`, `allowedLicenceCategories`).
    - `requiredDocumentTypes` & conditional rules.
  - `onboarding`: current saved `personalInfo`, `identityInfo` (with masked Aadhaar/PAN), `drivingLicence`, `vehicleDetails`, `bankDetails` (masked account number), `termsAccepted`.
  - `documents`: array of uploaded `DeliveryPartnerKycDocumentDto` (latest per `docType`, previous versions count, masked numbers, verification status `PENDING | APPROVED | REJECTED`, `rejectionReason`, private `downloadPath`, NEVER exposing raw filesystem path or public S3 URL).
  - `additionalRequests`: admin-requested follow-up documents (`requestId`, `documentName`, `instructions`, `isMandatory`, `status`, `rejectionReason`).

### 3.2 `PUT /api/v1/delivery-partner/onboarding`
Saves KYC draft (`mode: "DRAFT"`) or submits complete KYC for Admin verification (`mode: "SUBMIT"`).
- **Editable Guard:** Allowed only when `kycStatus` is in `NOT_STARTED | NOT_SUBMITTED | DRAFT | REJECTED | RESUBMISSION_REQUIRED`. Returns `409 Conflict` / `403` when `SUBMITTED`, `UNDER_REVIEW`, `APPROVED`, or `SUSPENDED`.
- **Body:**
  ```json
  {
    "mode": "DRAFT", // "DRAFT" | "SUBMIT"
    "personalInfo": {
      "fullName": "Ramesh Kumar",
      "dateOfBirth": "1994-06-15",
      "gender": "MALE",
      "residentialAddress": "24, 3rd Cross, Peenya 2nd Stage",
      "state": "Karnataka",
      "district": "Bengaluru Urban",
      "city": "Bengaluru",
      "pincode": "560058"
    },
    "identityInfo": {
      "aadhaarNumber": "234567890123", // optional on subsequent save if already encrypted
      "panNumber": "ABCDE1234F"
    },
    "drivingLicence": {
      "licenceNumber": "KA0120180012345",
      "holderName": "Ramesh Kumar",
      "issueDate": "2018-04-10",
      "expiryDate": "2038-04-09",
      "category": "LMV"
    },
    "vehicleDetails": {
      "vehicleType": "TATA_ACE",
      "registrationNumber": "KA01AB1234",
      "makeModel": "Tata Ace Gold Diesel",
      "ownershipType": "OWNED"
    },
    "bankDetails": {
      "accountHolderName": "Ramesh Kumar",
      "bankName": "State Bank of India",
      "accountNumber": "123456789012",
      "ifsc": "SBIN0001234",
      "accountType": "SAVINGS"
    },
    "termsAccepted": true
  }
  ```
- **Validation Rules (enforced strictly on `mode === "SUBMIT"` and format-checked on `"DRAFT"` when provided):**
  - Age >= 18 from `dateOfBirth`.
  - Valid Aadhaar (`validateAadhaar`), PAN (`validatePAN`), PIN (`^[1-9]\d{5}$`), Bank Account (`validateBankAccount`), IFSC (`validateIFSC`), Vehicle Type in `VEHICLE_CAPACITY_SPECS`, Driving Licence expiry > today & `expiryDate > issueDate`, and Driving Licence `category` compatible with the selected vehicle's `allowedLicenceCategories`.
  - Mandatory uploaded docs check on `SUBMIT`: `PROFILE_PHOTO`, `AADHAAR_FRONT`, `AADHAAR_BACK`, `PAN_CARD`, `DRIVING_LICENCE_FRONT`, `VEHICLE_RC`, `BANK_PROOF`, and any pending mandatory `additionalRequests`.
  - No `REJECTED` doc left unreplaced when resubmitting!
  - On `SUBMIT`: increments `submissionVersion` & appends to `kycSubmissionHistory[]`, transitions `status -> 'PENDING_VERIFICATION'`, `kycStatus -> 'SUBMITTED'`, records `kycSubmittedAt` and Company Audit Log `PARTNER_KYC_SUBMITTED`, emits realtime event `delivery_partner.kyc.updated` to Admin.

### 3.3 `POST /api/v1/delivery-partner/kyc/upload`
- `multipart/form-data`: `docType`, optional `docNumber`, optional `requestId`, `file`.
- Supported `docType`: `PROFILE_PHOTO`, `AADHAAR_FRONT`, `AADHAAR_BACK`, `PAN_CARD`, `DRIVING_LICENCE_FRONT`, `DRIVING_LICENCE_BACK`, `VEHICLE_RC`, `INSURANCE`, `POLLUTION_CERTIFICATE`, `BANK_PROOF`, `ADDITIONAL`.
- Rejects when locked (`SUBMITTED` / `UNDER_REVIEW` / `APPROVED` / `SUSPENDED`) or when attempting to overwrite an already `APPROVED` document (`409 Conflict`), while permitting replacement of `REJECTED` or `PENDING` documents when status allows resubmission.
- Validates file size <= 5 MB, extension + magic bytes via `StorageService`, archives previous version into `previousVersions[]` (`version + 1`), encrypts optional `docNumber` at rest, returns sanitized metadata (never exposes public URLs).

### 3.4 `DELETE /api/v1/delivery-partner/kyc/documents/:docId`
- Permits removing an uploaded draft document **only** before final KYC submission (`NOT_STARTED | NOT_SUBMITTED | DRAFT`). Disallowed after submission or for approved docs (`409` / `403`).

### 3.5 `GET /api/v1/delivery-partner/kyc/documents/:docId/file`
- Strictly authenticates Bearer `DELIVERY_PARTNER` JWT and checks `doc` belongs to `token.partnerId`. Streams private stored binary file via `StorageService.getPartnerDocumentFilePath()`.

---

## 4. Company Admin Verification Endpoints (`/api/v1/company-admin/delivery-partners`)

Protected by `companyAdminSecurityService.verifyAccessToken` + `delivery:read` / `delivery:manage` permission + `tenantId` isolation:
1. `GET /api/v1/company-admin/delivery-partners`: Lists tenant Delivery Partner profiles + KYC status summary.
2. `GET /api/v1/company-admin/delivery-partners/:id`: Detailed review view with masked sensitive numbers + document list.
3. `GET /api/v1/company-admin/delivery-partners/:id/kyc/:docId/file`: Authenticated Admin private document preview stream.
4. `PATCH /api/v1/company-admin/delivery-partners/:id/kyc/:docId`: Per-document Admin decision (`APPROVED` | `REJECTED` + `rejectionReason`).
5. `POST /api/v1/company-admin/delivery-partners/:id/kyc-requests`: Request additional or replacement document (`documentName`, `instructions`, `isMandatory`).
6. `PATCH /api/v1/company-admin/delivery-partners/:id/verify`: Overall Admin decision (`UNDER_REVIEW` | `APPROVED` | `REJECTED` | `RESUBMISSION_REQUIRED` | `SUSPENDED`, `reason`, `remarks`). On `APPROVED`: updates profile to `status: 'APPROVED'`, `kycStatus: 'APPROVED'`, and upserts into `CompanyDeliveryPartnerModel` / `companyAdminDataService.deliveryPartners` (`ACTIVE`, mapped `vehicleTypes` + `servicePincodes`), emits `kyc.status.updated` realtime event!
