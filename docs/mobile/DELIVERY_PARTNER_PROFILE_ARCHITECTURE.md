# BUILDORA 60 — Delivery Partner Phase 13: Profile & Settings Architecture

## 1. Objective & Design Principles
Phase 13 delivers a production-ready **Profile & Settings** module inside the independent Flutter **BUILDORA 60 Delivery Partner Mobile Application** (`mobile/delivery-app`), integrated strictly with the existing NestJS modular monolith (`services/backend/api`), MongoDB persistence (`DeliveryPartnerProfileModel`), secure file storage (`storageService`), notifications (`PlatformNotificationService`), KYC workflow (`DeliveryPartnerKycController`), earnings/bank status (`DeliveryPartnerEarningsService`), and support system (`DeliveryPartnerSupportController`).

### Non-Negotiable Architectural Rules
1. **Single Source of Truth:** Profile identity, verification status, vehicle capacity specs, bank masks, and account lifecycle states originate strictly from the NestJS backend (`delivery_partner_profiles` + `storageService`).
2. **Zero Duplicate Workflows:**
   - KYC forms, uploads, and resubmissions reuse Phase 4 (`/kyc`, `/kyc-status`).
   - Bank verification & payouts reuse Phase 11 (`GET /delivery-partner/earnings/bank-account` & `buildMaskedBankAccount`).
   - Notification preferences & device tokens reuse Phase 12 (`/notifications/preferences`, `/notifications/device-token`).
   - FAQs & ticket creation reuse Phase 12 (`/support`, `/support/help`, `/support/new`).
   - Availability transitions stay strictly governed by Phase 5 (`PATCH /delivery-partner/availability`).
3. **Verification Lock Integrity:** Identity-bound attributes (`phone`, `dateOfBirth`, `gender`, `fullName` post-approval, Aadhaar, PAN, Driving Licence, Bank Details, Vehicle Details) cannot be mutated outside Admin-reviewed verification workflows.
4. **Honest Unsupported Controls:** Password authentication, multi-device session listing, non-English translations, and self-service account deletion/deactivation are **not** backed by backend endpoints and are documented honestly rather than mocked with fake UI controls.

## 2. Backend Integration Architecture
- **Controller:** `DeliveryPartnerProfileController` (`/api/v1/delivery-partner/profile/*`) registered in `DeliveryPartnersModule`.
- **Reused Persistence & Utilities:**
  - `deliveryPartnerPersistenceService` (`DeliveryPartnerProfileModel`, collection `delivery_partner_profiles`)
  - `sanitizePartnerKycResponse`, `canPartnerEditKyc`, `PARTNER_VEHICLE_CATALOG` (`delivery-partner-kyc.util.ts`)
  - `storageService.uploadPartnerKycDocument`, `storageService.getPartnerDocumentFilePath`, `storageService.deletePartnerDocumentFile`
  - `deliveryPartnerEarningsService.getBankAccountSnapshot` (masked bank projection usable across pending and approved KYC states)
  - `companyAdminDataService.recordAuditLog`
  - `realtimeBus` (`delivery_partner.kyc.updated`, `delivery_partner.availability.updated`)

## 3. Flutter Clean Architecture Layers (`lib/features/profile/`)
- **Domain:**
  - `domain/entities/profile_entities.dart` (`PartnerProfileSnapshot`, `ProfilePersonalDetails`, `ProfileVehicleSummary`, `ProfileKycSummary`, `ProfileBankSummary`, `ProfileSecuritySummary`, `ProfileCapabilities`)
  - `domain/repositories/profile_repository.dart`
- **Data:**
  - `data/models/profile_models.dart` (defensive JSON mapping, masked value preservation)
  - `data/datasources/profile_remote_datasource.dart` (Dio calls to `/delivery-partner/profile*`)
  - `data/repositories/profile_repository_impl.dart`
- **Presentation:**
  - `presentation/providers/profile_providers.dart` (`ProfileController` managing fetch/refresh, permitted updates, multipart photo upload/preview/remove, auth-session logout reset, Socket.IO status sync, and app-resume refresh)
  - Screens:
    - `ProfileDashboardScreen` (`/profile` — replaces Phase 13 placeholder)
    - `PersonalInformationScreen` (`/profile/personal-info`)
    - `EditProfileScreen` (`/profile/edit`)
    - `VehicleDetailsScreen` (`/profile/vehicle`)
    - `BankAccountDetailsScreen` (`/profile/bank-account`)
    - `AppSettingsScreen` (`/settings` — replaces Phase 13 placeholder)
    - `PrivacySecurityScreen` (`/profile/security`)
  - Cross-module Navigation Reuse:
    - KYC & Documents -> `/kyc-status` & `/kyc`
    - Notification Settings -> `/notifications/preferences`
    - Help & Support -> `/support`, `/support/help`, `/support/new`
