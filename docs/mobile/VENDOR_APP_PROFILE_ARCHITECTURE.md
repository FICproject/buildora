# BUILDORA 60 Vendor Mobile App — Profile & Settings Architecture (Phase 14)

## 1. Objective & Scope Boundary
Phase 14 implements the **Vendor Profile and Settings** module inside the independent Flutter Vendor Mobile Application (`mobile/vendor-app`), maintaining strict functional parity with the BUILDORA 60 Vendor Website (`VendorBusinessProfilePage.tsx`, `VendorSettingsPage.tsx`) and NestJS backend (`vendor.controller.ts`) without duplicating KYC, Warehouse, Bank/Settlement, Auth/Session, or Notification Preference subsystems.

### Non-Duplication Reuse Matrix
| Capability | Single Source of Truth / Existing Phase | Phase 14 Integration Pattern |
|---|---|---|
| Vendor Auth & Session (`authMe`, `logout`, JWT tokens) | `AuthRepository`, `AuthSessionNotifier`, `FlutterSecureStorage` (Phase 1–3) | Refresh via `/vendor/profile` + `authSessionProvider`, sign out via `authSessionProvider.notifier.signOut()` |
| KYC Documents Vault & Replacement | `KycRepository`, `KycStatusController`, `VendorKycSectionWidget` (Phase 4) | Embed / link KYC Vault & read-only tax/compliance badges directly inside Profile & KYC Hub |
| Warehouses & Dispatch Addresses | `VendorWarehousesScreen` & `/vendor/warehouses` (Phase 8) | Read-only registered warehouse/dispatch summary cards + deep link to `/warehouses` |
| Bank Account & Settlements | `VendorEarningsScreen` & `PUT /vendor/profile/bank` (Phase 11) | Masked settlement bank card (`****1234`, IFSC, verification status) + deep link to `/earnings` |
| Notification Preferences | `VendorNotificationPreferencesScreen` & `/notifications/preferences` (Phase 13) | Navigation entry from both Profile & Settings (`RoutePaths.notificationPreferences`) |
| Theme Persistence | `ThemeModeNotifier` (`themeModeProvider`) + `PreferencesService` (Phase 1–2) | Real-time `Light / Dark / System` selector inside App Settings (`VendorSettingsScreen`) |
| Legal Policies & Account Status | `LegalPolicySheet` & `AccountStatusCard` (Phase 3) | Reused directly inside App Settings & Profile Account Status views |

## 2. Clean Architecture Folder Layout
```text
mobile/vendor-app/lib/features/profile/
├── data/
│   ├── models/
│   │   └── vendor_profile_models.dart        # Immutable Profile, BusinessInfo, Address, BankSummary, SecuritySettings, DeliverySettings models
│   ├── profile_api_service.dart              # Dio API adapter for /vendor/profile, /vendor/profile/upload-logo, /vendor/settings*, /vendor/delivery/settings
│   └── profile_repository.dart               # Repository interface + Remote implementation mapping ApiClient responses safely
└── presentation/
    ├── providers/
    │   ├── profile_providers.dart            # Riverpod DI providers for ProfileApiService, ProfileRepository, ProfileController
    │   └── profile_controller.dart           # Notifier managing profile load, update, logo upload/remove, security update, delivery SLA update
    ├── screens/
    │   ├── vendor_profile_hub_screen.dart    # Main Business Profile overview, status banner, quick links, Bank/Warehouse/KYC cards
    │   ├── vendor_profile_edit_screen.dart   # Editable Personal, Store, Business Registration, and Registered Address form + Logo upload/remove
    │   └── vendor_kyc_documents_screen.dart  # Dedicated KYC & Compliance Summary screen wrapping VendorKycSectionWidget
    └── widgets/
        └── vendor_logo_picker_card.dart      # Logo preview + ImagePicker + upload/remove actions

mobile/vendor-app/lib/features/settings/
└── presentation/
    ├── screens/
    │   ├── vendor_settings_screen.dart       # Settings Hub: Appearance (ThemeMode), Notifications link, Security link, Dispatch SLA, App Info, Policies, Help, Logout
    │   └── vendor_security_settings_screen.dart # Change Password (PBKDF2 verified), 2FA SMS OTP toggle, Current Session security & honest Account Closure policy
    └── widgets/
        └── vendor_help_support_sheet.dart    # Partner Support guidance, deactivation/compliance escalation policy, FAQ, and Phase 15 ticket route link
```

## 3. Navigation Topology (`GoRouter`)
- `/business-profile` (`RouteNames.businessProfile`) → `VendorProfileHubScreen`
- `/business-profile/edit` (`RouteNames.businessProfileEdit`) → `VendorProfileEditScreen`
- `/business-profile/kyc` (`RouteNames.businessProfileKyc`) → `VendorKycDocumentsScreen`
- `/settings` (`RouteNames.settings`) → `VendorSettingsScreen`
- `/settings/security` (`RouteNames.securitySettings`) → `VendorSecuritySettingsScreen`
- Existing links preserved:
  - `/notifications/preferences` (`RouteNames.notificationPreferences`)
  - `/warehouses` (`RouteNames.warehouses`)
  - `/earnings` (`RouteNames.earnings`)
  - `/kyc-wizard` (`RouteNames.kycWizard`)
  - `/support` (`RouteNames.support`)

## 4. State & Security Boundaries
1. **No client-side spoofing of approval/KYC state**: Profile edits never mutate `status`, `kycSummary`, `gstin`, `panMasked`, `aadhaarMasked`, `udyamNumber`, or bank verification flags locally. All returned state comes strictly from `serializeVendorProfile` on the backend.
2. **Suspended / Disabled Guard**: `SUSPENDED` and `DISABLED` accounts can view profile/settings/compliance reasons and log out cleanly, while backend mutation endpoints (`PUT /vendor/profile`, `POST /vendor/profile/upload-logo`, `PUT /vendor/profile/bank`, `PUT /vendor/settings/security`, `PUT /vendor/settings/notifications`, `PUT /vendor/delivery/settings`) enforce non-restricted status cleanly and return explicit 403/400 errors.
3. **No unbacked UI controls**: Features absent on backend (vendor membership tiers, self-serve account deletion, multi-device session revocation, multi-language localization packs) are **not** faked with dummy buttons; instead transparent policy and capability notices are shown.
