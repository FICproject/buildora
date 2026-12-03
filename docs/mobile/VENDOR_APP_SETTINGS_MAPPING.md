# BUILDORA 60 Vendor App — Settings Mapping (Phase 14)

## 1. Settings Categories & Functional Parity

| Settings Section | Reference (`VendorSettingsPage.tsx` & Mobile App Core) | Backend Source / Local Store | Implemented Behavior in Phase 14 |
|---|---|---|---|
| **App Appearance (Theme)** | `app_providers.dart` (`themeModeProvider`) + `app.dart` | `PreferencesService.getThemeModeName()` / `setThemeModeName()` | Segmented switcher for **Light**, **Dark**, and **System Default** applied live to `MaterialApp.router`. |
| **Notification Preferences** | Phase 13 `VendorNotificationPreferencesScreen` & `VendorSettingsPage.tsx` | `/notifications/preferences` (Phase 13 Unified Notification Service) | Direct tile showing device push readiness (`PushServiceStatus`) + opens `/notifications/preferences` for channel (`Push`, `Email`, `SMS`) & category toggles. |
| **Dispatch & Prep Settings** | `VendorSettingsPage.tsx` (`HOURS` tab) & `/vendor/delivery/settings` | `GET /vendor/delivery/settings`, `PUT /vendor/delivery/settings` | Displays & updates `dispatchCutoff`, `preparationTimeMins`, and linked dark store / pickup summary safely (blocked if vendor is suspended). |
| **Privacy & Security** | `VendorSettingsPage.tsx` (`SECURITY` tab) | `GET /vendor/settings`, `PUT /vendor/settings/security` | Separate `VendorSecuritySettingsScreen`: Change Password (current password + strong password checklist + confirm), toggle Two-Factor Authentication (`enable2FA`), inspect current JWT session & storage guarantees, and view honest session revocation notes. |
| **Legal & Policies** | `LegalPolicySheet` (Phase 3) + Flutter `showLicensePage` | Bundled policy sheets & package licenses | Opens **Terms of Partnership**, **Privacy & Data Policy**, and Open-Source Licenses cleanly. |
| **Application Info** | `package_info_plus` (`^10.2.2`) + `AppConfig` | Device `PackageInfo` + Flavor `AppConfig` | Shows actual app name, semantic version + build number, environment (`DEV/STAGING/PROD`), and active Tenant ID. |
| **Help & Support** | Phase 14 Requirement + Phase 15 `/support` bridge | `VendorHelpSupportSheet` + `RoutePaths.support` | Opens structured Help & Compliance sheet (KYC guidance, Settlement bank queries, Account closure policy, Partner Helpline contact, and "Open Support Ticket Center" route button). |
| **Account Lifecycle & Closure** | Verified Backend Policy | Backend has no self-serve deactivation/deletion endpoint | Displays clear policy card explaining account restriction/closure happens via Partner Support & Compliance review so active orders and pending payouts remain protected. |
| **Sign Out** | `AuthSessionNotifier.signOut()` | `DELETE /notifications/device-token`, `POST /vendor/auth/logout`, `FlutterSecureStorage.clearAll()` | Confirmation dialog followed by socket disconnect, FCM token deregistration, server logout call, secure token purge, and router redirect to `/login`. |

## 2. Explicit Scope Boundaries
- No fake "Clear Cache" no-op counters, fake biometric locks not backed by platform auth, or unimplemented language switchers are included.
- Team & RBAC management (`GET/POST/DELETE /vendor/team`) stays outside Mobile Phase 14 because the backend implementation does not isolate team state per vendor in persistence.
