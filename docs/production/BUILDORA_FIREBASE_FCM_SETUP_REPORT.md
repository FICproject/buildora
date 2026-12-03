# BUILDORA 60 — Firebase Cloud Messaging (FCM) Setup & Audit Report

> **Date:** 2026-12-03  
> **Status:** **BLOCKED BY CONFIGURATION** (Client code & backend token registry implemented; Firebase project credentials & config files not supplied)

---

## 1. Audited Implementation State

### Mobile App (`mobile/customer-app`)
- **Packages Configured (`pubspec.yaml`):** `firebase_core: ^5.2.0`, `firebase_messaging: ^17.1.0`.
- **Android Application ID (`android/app/build.gradle.kts`):** `com.buildora.customer_app`.
- **Initialization Guard (`lib/app/bootstrap.dart`):** Initializes `Firebase.initializeApp()` strictly when `config.firebaseConfigured == true` (`--dart-define=FIREBASE_CONFIGURED=true`). Defaults to `false` so builds do not crash without Firebase config files.
- **FCM Service (`lib/core/notifications/customer_push_notification_service.dart`):** Implements permission prompts, foreground presentation, `getToken()`, `onTokenRefresh` -> `POST /api/v1/notifications/device-token`, `getInitialMessage()`, `onMessage`, `onMessageOpenedApp`, safe deep-link route validation, and logout cleanup (`DELETE /api/v1/notifications/device-token`).

### Backend (`services/backend/api`)
- Device token endpoints verified in `NotificationsController` (`POST /api/v1/notifications/device-token`, `DELETE /api/v1/notifications/device-token`) persisting tokens in `PlatformDeviceTokenModel`.
- `firebase-admin` SDK is **NOT** installed in `services/backend/api/package.json`.

---

## 2. Exact Missing Configuration / Blockers
1. `mobile/customer-app/android/app/google-services.json` is missing.
2. Google Services Gradle plugin (`com.google.gms.google-services`) is not applied in `android/app/build.gradle.kts` / `settings.gradle.kts`.
3. `mobile/customer-app/ios/Runner/GoogleService-Info.plist` (plus Apple APNs key in Firebase Console) is missing if shipping iOS.
4. `firebase-admin` dependency and `FIREBASE_SERVICE_ACCOUNT_JSON` (or GCP service account env vars) are missing in `services/backend/api` to dispatch actual remote push payloads when the app is backgrounded or terminated.
5. Note: In-app notifications (`GET /api/v1/notifications`) and Socket.IO (`/realtime`) remain active and tested, **but do not substitute for remote FCM wakes when the app is terminated**.

---

## 3. Required Steps Once Approved & Credentials Supplied
1. Add `google-services.json` (git-ignored) matching `com.buildora.customer_app` and apply the Google Services Gradle plugin.
2. Install `firebase-admin` in `services/backend/api` and load credentials via `FIREBASE_SERVICE_ACCOUNT_JSON` env var only.
3. Build with `--dart-define=FIREBASE_CONFIGURED=true` and run live foreground, background, terminated-tap, and token-rotation tests on hardware.
