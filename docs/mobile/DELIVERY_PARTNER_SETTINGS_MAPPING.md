# BUILDORA 60 — Delivery Partner Phase 13: Settings & Preferences Mapping

## 1. Notification Preferences (Integrated with Phase 12)
- Managed via `NotificationPreferencesScreen` (`/notifications/preferences`) backed by `GET/PUT /api/v1/notifications/preferences`.
- **Mandatory Operational Policies:** `inApp` and `orderUpdates` remain locked (`true`) by backend (`PlatformNotificationService.updatePreferences`) so dispatch assignments and delivery status updates cannot be silenced silently.
- **Configurable Channels:** `push` (FCM), `email`, `sms`, `settlementUpdates`, `supportUpdates`, `kycUpdates`, `marketing`.
- **OS Permission Awareness:** Checks notification permission status via `permission_handler` (`Permission.notification.status`) and directs the partner to Android/iOS OS settings (`openAppSettings()`) if OS notifications are disabled.

## 2. App Settings (Persisted Locally via `SharedPreferences`)
| Setting | Key / Provider | Supported Values | Persistence & Behavior |
|---------|----------------|------------------|------------------------|
| Theme Mode | `themeModeProvider` (`AppConstants.prefThemeModeKey`) | `ThemeMode.light` (Outdoor High-Contrast), `ThemeMode.dark` (Night Cab), `ThemeMode.system` (Device Default) | Persisted in `LocalStorageService`; immediately updates `MaterialApp.router.themeMode` across the entire app using `AppTheme.lightTheme` and `AppTheme.darkTheme`. |
| Language Preference | `localeCodeProvider` (`AppConstants.prefLocaleCodeKey`) | `'en'` (`English`) | Persisted in `LocalStorageService`. Additional regional languages are **not** hardcoded because `flutter_localizations` / `.arb` translations are not implemented yet. |
| Notification Permission Status | `Permission.notification` | Device OS permission state + link to Notification Preferences & App OS Settings | Explains impact on background dispatch alerts when denied. |
| App Version & Build | `packageInfoProvider` (`package_info_plus` + `appVersionProvider` fallback) | `version` (`0.1.0`) + `buildNumber` (`1`) | Read dynamically from platform bundle metadata. |
| Privacy Policy & Terms | Built-in BUILDORA 60 Delivery Partner Policy modal | Delivery Partner Terms, GPS Tracking Privacy, OTP POD & Secure Storage disclosure | Matches the exact registration disclosure wording from `RegistrationScreen` + `/register`. |
| Open-Source Licences | Flutter `showLicensePage` | Flutter & Dart package notices | Accessible cleanly from App Settings. |

## 3. Unsupported Settings Documented Honestly
- **Multi-language UI translation bundles** (`hi`, `kn`, `ta`, etc.): Not implemented in `pubspec.yaml` / `l10n`. Only `English (en)` is active; unsupported language selectors are intentionally omitted.
- **Per-partner availability auto-online schedules**: Availability stays strictly manual and operational-gate protected via Phase 5 (`PATCH /delivery-partner/availability`).
