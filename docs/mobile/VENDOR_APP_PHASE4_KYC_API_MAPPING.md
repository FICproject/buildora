# BUILDORA 60 — Phase 4 Vendor KYC & Business Verification API Mapping

> **Phase 4 Deliverable** | **Verified Sources**: `apps/vendor-web/src/pages/auth/*`, `apps/vendor-web/src/components/kyc/*`, `apps/company-admin-web/src/pages/VendorsPage.tsx`, `packages/validation/src/index.ts`, `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`, `services/backend/api/src/modules/vendors/services/storage.service.ts`, `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts`

---

## 1. Verified KYC, Document Upload, Review & Resubmission Endpoints

All routes are prefixed with `/api/v1` and include `X-Tenant-ID` (`tenant-buildora-blr`) and `Authorization: Bearer <vendorJwtAccessToken>`.

| Flow | Method & Path | Auth | Request / Multipart Payload | Verified Response Shape |
|---|---|---|---|---|
| **Upload Business Logo** | `POST /vendor/registration/upload-logo` | Bearer JWT | Multipart field `logo` (`.jpg`, `.jpeg`, `.png`, `.webp`, max 5 MB, magic-byte checked) | `{ success, message, logoUrl, logoMetadata }` |
| **Upload KYC Document** | `POST /vendor/registration/upload-doc-file` | Bearer JWT | Multipart field `document` (`.pdf`, `.jpg`, `.jpeg`, `.png`, `.webp`, max 5 MB, magic-byte checked) + `type`, `title`, `identificationNumber?` | `{ success, message, document }` (`storageKey`, `mimeType`, `fileSize`, `identificationNumberMasked`, `verificationStatus: 'PENDING'`) |
| **Save KYC Draft** | `PUT /vendor/registration/save-draft` | Bearer JWT | `{ vendorId?, currentStep, wizardData }` | `{ success, message, currentStep, vendor }` |
| **Final KYC Submission** | `POST /vendor/registration/submit` | Bearer JWT | `{ vendorId?, wizardData }` (full 5-step payload) | `{ success, message, applicationId, status: 'SUBMITTED', token, refreshToken, expiresIn, redirectTo, vendor }` |
| **Fetch KYC & App Status** | `GET /vendor/registration/status` | Bearer JWT | — | `{ success, status, applicationId, submittedAt, rejectionReason, resubmissionReason, suspendedReason, approvedAt, registrationStep, storeName, legalName, email, phone, logoUrl, maskedPan, maskedAadhaar, maskedBankAcc, gstStatus, gstin, gstApplicationNumber, msmeStatus, udyamNumber, msmeApplicationNumber, bankVerificationStatus, kycDocuments[], kycDocumentRequests[], additionalDocumentRequests[], kycSummary, auditLogs[], updatedAt, redirectTo }` |
| **List Own KYC Docs** | `GET /vendor/kyc-documents` | Bearer JWT | — | `{ success, documents[], kycDocumentRequests[], additionalDocumentRequests[], kycSummary }` |
| **Doc Version History** | `GET /vendor/kyc-documents/:docId/history` | Bearer JWT | — | `{ success, document, previousVersions[], auditHistory[] }` |
| **Stream Own Private Doc** | `GET /vendor/kyc-documents/:docId/file` | Bearer JWT | Optional query `?download=true` | Binary stream (`Content-Type`, `Content-Disposition`, `Cache-Control: no-store, private`) |
| **Replace / Fulfil Admin Request** | `POST /vendor/profile/kyc-documents/replace` (alias `POST /vendor/kyc-documents/submit`) | Bearer JWT | Multipart field `document` + `type`, `title`, `docId?`, `requestId?`, `identificationNumber?` | `{ success, message, document, vendor }` (archives old version into `previousVersions[]`) |
| **Resubmit Application** | `POST /vendor/registration/resubmit` | Bearer JWT | `{ notes? }` (allowed only when `REJECTED` or `RESUBMISSION_REQUIRED`) | `{ success, message, status: 'SUBMITTED', redirectTo, vendor }` |

---

## 2. Verified KYC Field & Document Rules (`@buildora/validation` & `vendor.controller.ts`)

### A. Personal, Business & Address (Prefilled from Phase 3 + Logo & Dispatch Hubs)
- **Personal**: `ownerName` (2–100 chars, no digits), `email`, `phone` (10 digits `^[6-9][0-9]{9}$`). *(No DOB or separate residential address exists in backend schema).*
- **Business**: `legalBusinessName` (2–150), `storeName` (2–100), `businessType` (`MANUFACTURER`, `DISTRIBUTOR`, `WHOLESALER`, `DEALER`, `RETAILER`, `OTHER`), `businessRegistrationType` (`PRIVATE_LIMITED`, `PUBLIC_LIMITED`, `LLP`, `PARTNERSHIP`, `PROPRIETORSHIP`, `OTHER`), `yearOfEstablishment?` (`1800..currentYear`), `website?`, `description?`, `logoUrl?` / `logoMetadata?`.
- **Address & Vendor-Owned Dispatch Locations**: `pincode` (`^[1-9][0-9]{5}$`), `country` (`India`), `state`, `district`, `city`, `area`, `completeAddress` (5–250), `warehouses[]` (unique `warehouseName` >= 2 chars, `locationSource: 'registeredBusinessAddress'`, `isPrimary`, `isActive`). If empty, backend auto-creates default pickup location from registered address.

### B. Identity, Tax & Business Documents (Step 4)
1. **Aadhaar**: `aadhaarNumber` (`^[2-9][0-9]{11}$`, rejects repeated digits) + **`AADHAAR_CARD`** (or `AUTHORIZED_ID`) upload (**Required**). Masked as `XXXX XXXX 1234`.
2. **PAN**: `pan` (`^[A-Z]{5}[0-9]{4}[A-Z]$`, 4th char `[CPHFATBLJG]`) + **`PAN_CARD`** upload (**Required**). Masked as `ABCXXXXXXF`.
3. **GST**: `gstStatus` (`REGISTERED` | `NOT_REGISTERED` | `APPLIED`):
   - `REGISTERED`: `gstin` (`^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$`, valid Indian state code `01–38, 97, 99`, Mod-36 checksum warning) + **`GST_CERTIFICATE`** (**Required**).
   - `APPLIED`: `gstApplicationNumber?` (6–35 chars `[A-Z0-9-/]`) + **`GST_ACKNOWLEDGEMENT`** (Optional).
   - `NOT_REGISTERED`: No GSTIN or GST certificate required.
4. **MSME / Udyam**: `msmeStatus` (`REGISTERED` | `NOT_REGISTERED` | `APPLIED`):
   - `REGISTERED`: `udyamNumber` (`^UDYAM-[A-Z]{2}-[0-9]{2}-[0-9]{7}$`) + **`UDYAM_CERTIFICATE`** (or `MSME_CERTIFICATE`) (**Required**).
   - `APPLIED`: `msmeApplicationNumber?` + **`MSME_ACKNOWLEDGEMENT`** (Optional).
   - `NOT_REGISTERED`: Optional.
5. **Business Entity Proof**: **`BUSINESS_REGISTRATION`** (Trade License / Incorporation Certificate) — **Required** when `isTradeLicenseRequired(businessRegistrationType)` (all 6 constitution types).

### C. Bank & Settlement Details + Declaration (Step 5)
- `accountHolderName` (Beneficiary Name, 2–100 chars, no digits)
- `bankName` (2–80 chars, >= 2 letters)
- `accountNumber` (`^[0-9]{9,18}$`, rejects repeated digits) + `confirmAccountNumber` (must match)
- `ifsc` (`^[A-Z]{4}0[A-Z0-9]{6}$`)
- `accountType` (`CURRENT` | `SAVINGS`)
- **`CANCELLED_CHEQUE`** upload (Bank Passbook / Cancelled Cheque — **Required**)
- `termsAccepted` + `privacyAccepted` (**Required**)

---

## 3. Verified Backend Statuses & Company Admin Portal Integration

| Backend Status | Meaning | Mobile Destination & Capabilities |
|---|---|---|
| `DRAFT` | KYC not submitted yet | `KycIntroScreen` (`/kyc-intro`) / `KycWizardScreen` (`/kyc-wizard`) / `RegistrationReviewScreen` (`/registration/review`) |
| `SUBMITTED` | Submitted, awaiting Admin review | `ApplicationStatusScreen` (`/application-status`) with read-only summary, live doc status, View/Download, Replace pending doc |
| `UNDER_REVIEW` | Admin opened application for review | `ApplicationStatusScreen` (`/application-status`) with live document status & Admin requests |
| `RESUBMISSION_REQUIRED` | Admin requested corrections / rejected a doc | `ApplicationStatusScreen` or `RejectionDetailsScreen` (`/rejection-details`): view remarks, replace rejected docs, upload requested additional docs, edit KYC wizard, resubmit |
| `REJECTED` | Admin rejected application | `RejectionDetailsScreen` (`/rejection-details`): view rejection reason, replace docs / edit KYC wizard, enter clarification notes, `POST /vendor/registration/resubmit` |
| `APPROVED` / `ACTIVE` | Admin approved KYC & business | Full authorized Vendor Portal (`/dashboard`) |
| `SUSPENDED` / `DISABLED` | Admin suspended account | `AccountRestrictedScreen` (`/account-restricted`) |

### Admin Portal Sync (`CompanyAdminController` & `AdminVendorApprovalController`)
- Mobile submissions write to `vendorRecords` & MongoDB `vendors` via `VendorController`, emit `vendor.application.submitted` via `RealtimeBus`, and dispatch `ADMIN` notifications.
- Company Admin Portal (`apps/company-admin-web/src/pages/VendorsPage.tsx`) lists submissions, previews private documents via `GET /company-admin/vendors/:id/documents/:docId/file`, verifies/rejects individual documents, requests additional documents (`POST /company-admin/vendors/:id/kyc-requests`), approves (`PATCH /company-admin/vendors/:id/approve`), rejects (`PATCH /company-admin/vendors/:id/reject`), or requests correction (`PATCH /company-admin/vendors/:id/request-correction`).
- Real-time updates reach the Vendor Mobile App over `/realtime` (`vendor.application.approved`, `vendor.application.rejected`, `vendor.document.reviewed`, `vendor.kyc.request_created`, `vendor.document.uploaded`) and via `GET /vendor/registration/status`.
