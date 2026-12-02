# BUILDORA 60 – Delivery Partner Mobile Application (`buildora_delivery_partner`)

Independent Flutter mobile application for BUILDORA 60 delivery partners (`Android` & `iOS`), integrating with the existing NestJS backend ([`services/backend/api`](file:///e:/Moorthy%20Project/Buildora/services/backend/api)) and MongoDB (`buildora60`).

> **Current Stage:** Phase 1 Complete (Technical Foundation, Design System, Dio/Storage/Socket/Firebase/GoRouter/Riverpod Scaffolding).  
> **Phase 0 Docs:** See [`docs/mobile/README.md`](file:///e:/Moorthy%20Project/Buildora/docs/mobile/README.md).

## Platform Identifiers
- **Project Name:** `buildora_delivery_partner`
- **Display Name:** `BUILDORA 60 Delivery Partner`
- **Android `applicationId`:** `com.buildora.buildora_delivery_partner`
- **iOS `PRODUCT_BUNDLE_IDENTIFIER`:** `com.buildora.buildoraDeliveryPartner`

## Folder Architecture
- `lib/main.dart` — Minimal entry delegating to `AppBootstrap.run()`
- `lib/app/`
  - `app.dart`, `bootstrap.dart`
  - `config/` — `AppConfig`, `AppEnvironment` (`--dart-define` `APP_ENV`, `API_BASE_URL`, `TENANT_ID`, `FIREBASE_CONFIGURED`, `ENABLE_DEBUG_LOGS`)
  - `router/` — `app_router.dart`, `route_paths.dart`, `route_names.dart`, `route_guards.dart`
  - `theme/` — `app_colors.dart`, `app_text_styles.dart`, `app_spacing.dart`, `app_radius.dart`, `app_dimensions.dart`, `app_theme.dart`
- `lib/core/`
  - `api/` — Centralized `ApiClient` (Dio), `DeliveryAuthInterceptor`, `ApiEndpoints`, `ApiResponse`, `ApiError`
  - `auth/` — `AuthSessionNotifier`, `AuthSessionState`, `TokenStorage`
  - `constants/` — `AppConstants`
  - `errors/` — Sealed `AppException` hierarchy & `ErrorMapper`
  - `network/` — `NetworkInfo` (`connectivity_plus`)
  - `notifications/` — `NotificationService` (`firebase_core` / `firebase_messaging` gated setup)
  - `socket/` — `SocketService` & `SocketConfig` (`/realtime` namespace, lazy non-auto connect)
  - `storage/` — `SecureStorageService` (`flutter_secure_storage`) & `LocalStorageService` (`shared_preferences`)
  - `utils/` — `AppLogger` (redacts secrets/tokens/PII), `Validators`, `DateTimeUtils`
  - `widgets/` — `AppButton`, `AppTextField`, `AppPhoneField`, `AppDropdownField`, `AppDatePickerField`, `AppFileUploadPlaceholder`, `AppCard`, `AppStatusBadge`, `AppLoadingIndicator`, `AppSkeletonBox`, `AppEmptyView`, `AppErrorView`, `AppDialog`, `AppSnackBar`, `AppScaffold`, `AppBottomNavFoundation`
- `lib/shared/` — `core_providers.dart`, `BuildoraDeliveryLogo`, `ModulePlaceholderScreen`
- `lib/features/` — Feature module placeholders (`auth`, `dashboard`, `pickups`, `deliveries`, `earnings`, `navigation`, `tasks`, `profile`, etc.)
- `test/` & `integration_test/` — Unit, widget, Riverpod, Dio mock, and bootstrap integration tests

## Local Verification Commands
```powershell
flutter pub get
dart format lib test integration_test
flutter analyze
flutter test
```
