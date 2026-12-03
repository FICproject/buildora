# BUILDORA 60 Vendor App — Business Profile Field Mapping (Phase 14)

Source comparison between `apps/vendor-web/src/pages/profile/VendorBusinessProfilePage.tsx`, `serializeVendorProfile` (`vendor.controller.ts`), and Flutter `VendorProfileEditScreen` / `VendorProfileHubScreen`.

## 1. Personal & Contact Information
| Field | Backend Path | Editable? | Validation Rule |
|---|---|---|---|
| Owner / Authorized Contact Name | `name`, `businessInfo.contactPerson` | Yes | Required, 2–100 chars (`VendorValidators.validateName`) |
| Registered Email | `email`, `businessInfo.email` | Yes | Valid email RFC subset (`VendorValidators.validateEmail`) |
| Registered Phone | `phone`, `businessInfo.phone` | Yes | Valid 10-digit Indian mobile 6–9 (`VendorValidators.validateIndianMobile`) |
| Email Verified / Phone Verified | `isEmailVerified`, `isPhoneVerified` | Read-only | Backend-controlled verification flags |

## 2. Business & Store Identity
| Field | Backend Path | Editable? | Validation Rule |
|---|---|---|---|
| Business Logo | `logoUrl`, `logoMetadata` | Yes (Upload / Remove) | JPG, JPEG, PNG, WEBP <= 5 MB (`KycValidators.detectImageSignature` + `POST /vendor/profile/upload-logo`; remove via `PUT /vendor/profile` `{ logoUrl: '', logoMetadata: null }`) |
| Store Display Name | `storeName`, `businessInfo.storeName` | Yes | Required (`VendorValidators.validateStoreName`) |
| Legal Business Name | `businessInfo.businessName`, `registrationData.legalBusinessName` | Yes | Required (`VendorValidators.validateLegalBusinessName`) |
| Business Constitution / Registration Type | `businessInfo.businessRegistrationType`, `businessInfo.businessType` | Yes | Optional trimmed text |
| Year of Establishment | `businessInfo.yearOfEstablishment` | Yes | Optional 4-digit year (`1900..currentYear`) |
| Website URL | `businessInfo.website` | Yes | Optional valid `http://` or `https://` URL |
| Business & Inventory Capabilities | `businessInfo.description` | Yes | Optional multi-line description |

## 3. Registered Business Address
| Field | Backend Path | Editable? | Validation Rule |
|---|---|---|---|
| Street / Building Address | `businessInfo.address.building` & `.street` | Yes | Trimmed street/building text |
| City | `businessInfo.address.city` | Yes | Trimmed city text |
| State | `businessInfo.address.state` | Yes | Trimmed state text |
| Country | `businessInfo.address.country` | Yes | Defaults to `India` |
| Pincode | `businessInfo.address.pincode` | Yes | Optional or valid 6-digit Indian pincode (`^[1-9][0-9]{5}$`) |

## 4. Compliance Identifiers & KYC Status (Strictly Read-Only in Profile)
| Field | Backend Path | Sensitivity / Masking | Status Display |
|---|---|---|---|
| Vendor Approval Status | `status`, `applicationId`, `submittedAt`, `approvedAt`, `rejectionReason`, `resubmissionReason`, `suspendedReason` | Read-only | `AccountStatusCard` + status pill |
| Aadhaar | `aadhaarMasked` | Masked (`XXXX-XXXX-1234`) — raw value never returned | Read-only in Compliance card |
| PAN | `panMasked` | Masked (`XXXXX1234X`) — raw value never returned | Read-only in Compliance card |
| GST Status & GSTIN / App Ref | `gstStatus`, `businessInfo.gstin`, `gstApplicationNumber` | Verified/registered string | Read-only in Compliance card |
| MSME / Udyam Status & Number | `msmeStatus`, `udyamNumber`, `msmeApplicationNumber` | Verified/registered string | Read-only in Compliance card |
| KYC Documents & Requests | `kycDocuments`, `kycDocumentRequests`, `kycSummary` | Served via signed authenticated `/vendor/kyc-documents/:docId/file` | Delegated to `VendorKycSectionWidget` |

## 5. Linked External Modules (Non-Duplicated)
- **Warehouses & Dispatch Hubs**: Rendered as read-only warehouse summary cards (`warehouses[]` with primary/active/verification status) + button **"Manage Warehouses"** → `RoutePaths.warehouses` (Phase 8).
- **Bank Account Details**: Rendered as masked summary (`accountHolderName`, `bankName`, `accountNumberMasked`, `ifsc`, `accountType`, `verificationStatus`, `rejectionReason`) + button **"Manage in Payments"** → `RoutePaths.earnings` (Phase 11).
