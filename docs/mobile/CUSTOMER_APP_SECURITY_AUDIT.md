# BUILDORA 60 — Customer Mobile App Security Audit (Phase 16)

> **Audit Date:** 2026-12-02

---

## 1. Security Controls Verified

### 1.1 Authentication & Credential Storage
- **Encrypted Token Storage:** `SecureStorageService` stores `buildora_customer_access_token`, `buildora_customer_refresh_token`, and `buildora_customer_user_json` in `FlutterSecureStorage`.
- **Non-Sensitive Storage (`LocalCacheService`):** Stores only onboarding flag, default pincode/city, search history, guest cart prior to merge, `selectedAddressId` (cleared on logout), and UI `themeMode`.
- **Refresh & Session Expiry:** `BuildoraAuthRefreshInterceptor` (`QueuedInterceptorsWrapper`) refreshes tokens cleanly once and invokes `clearSession()` + `onSessionExpired()` when refresh fails.
- **Route Guards:** `AppRouteGuards` enforces authentication across `/addresses`, `/checkout`, `/payment`, `/wallet`, `/membership/history`, `/orders`, `/notifications`, `/support/tickets`, `/support/new`, `/profile`, and `/settings`.

### 1.2 Authorization & Cross-Customer Isolation (Backend)
- Audited `CustomerController`, `OrdersController`, `PaymentsController`, `WalletController`, `SupportController`, `NotificationsController`:
  - All private endpoints invoke `requireCustomer(authHeader)` and derive `cust.sub` strictly from the verified JWT payload—never trusting client-supplied customer IDs.
  - Cross-customer access to orders, payment history, phone-change sessions, support tickets, support attachments, and notifications throws `ForbiddenException` (`403`) or `NotFoundException` (`404`).

### 1.3 Payment & Webhook Security
- **Zero Payment Secrets in Flutter:** Static scan confirms zero occurrences of `rzp_live_`, `key_secret`, or webhook secrets across `mobile/customer-app/lib/`.
- **Backend Verification (`PaymentsController`):**
  - `POST /api/v1/payments/razorpay/webhook` requires `RAZORPAY_WEBHOOK_SECRET` and `x-razorpay-signature`, computing HMAC-SHA256 over `req.rawBody` and comparing with `crypto.timingSafeEqual` (`timingSafeHexEqual`).
  - Duplicate webhooks are rejected cleanly using `processedWebhookEvents`.
  - Checkout and membership pricing always originate from server calculations (`payableAmount`).

### 1.4 Data, Logging & Mobile Hardening
- **Log Redaction:** `AppLogger` is disabled when `kReleaseMode` is true and recursively redacts keys (`authorization`, `password`, `otp`, `devotp`, `devotphint`, `token`, `accesstoken`, `refreshtoken`, `razorpay_signature`, `razorpaysignature`, `keysecret`, `secret`, `phone`).
- **URL Validation:** `BuildoraNetworkImage.isValidRemoteUrl` permits only `http`/`https` URLs with valid hosts; `CustomerPushNotificationService.resolveRouteFromPayload` blocks external URI schemes and path traversal (`..`).
- **Android Hardening Applied in Phase 16:**
  - Updated [AndroidManifest.xml](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/android/app/src/main/AndroidManifest.xml) to explicitly set `android:allowBackup="false"`, preventing Android Auto Backup of local app data.
  - Verified no `usesCleartextTraffic="true"` exists in `src/main/AndroidManifest.xml` (Android 9+ blocks cleartext HTTP by default in release builds).
  - Verified `AppConfig` production mode resolves to HTTPS (`https://buildora-vl8k.onrender.com/api/v1`).

---

## 2. Open Security / Pre-Release Items for Phase 17
1. **Android Release Signing Config:** `android/app/build.gradle.kts` currently references `signingConfigs.getByName("debug")` in `buildTypes.release`. Must be replaced with a production upload keystore (`key.properties` kept out of git) in Phase 17 before Play Store release.
2. **Code Shrinking / R8 (`isMinifyEnabled`):** Configure R8 shrinking and ProGuard rules in Phase 17 release preparation.
3. **Firebase Credentials Provisioning:** Provide genuine `google-services.json`, `GoogleService-Info.plist`, and backend `FIREBASE_SERVICE_ACCOUNT_JSON` if FCM push notifications are enabled in production.
4. **S3 Persistence for Support Attachments & Customer Avatars:** Currently stored on local server filesystem (`uploads/support-attachments/`, `uploads/customer-avatars/`); configure S3/CloudFront storage for multi-instance stateless cloud deployments.
