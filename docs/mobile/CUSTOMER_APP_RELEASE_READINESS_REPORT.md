# BUILDORA 60 — Customer Mobile App Release Readiness Report (Phase 16)

> **Assessment Date:** 2026-12-02  
> **Scope Boundary:** Phase 16 Stabilization & Production Readiness Validation ONLY (Phase 17 Play Store release signing, keystore generation, and store submission intentionally NOT started).

---

## 1. Release Readiness Summary Matrix

| Area | Status | Verified Result |
|---|---|---|
| **Module Feature Coverage (Phases 1–15)** | **Ready (Code)** | All 15 feature modules implemented, wired via GoRouter + Riverpod, and verified across 19 automated test suites |
| **Automated Test Suite (`flutter test`)** | **Passed** | **127 / 127 tests passed** (`00:25 +127: All tests passed!`) |
| **Static Analysis (`flutter analyze --no-fatal-infos`)** | **Passed** | **0 errors, 0 warnings** (`17 info` notices remaining) |
| **Code Formatting (`dart format .`)** | **Passed** | `259 files` formatted cleanly |
| **Backend TypeScript Build (`npm run build`)** | **Passed** | Exited `0` in `services/backend/api` (`dist/main.js` generated) |
| **Debug Android APK (`flutter build apk --debug`)** | **Passed** | Built `build\app\outputs\flutter-apk\app-debug.apk` in `112.9s` (exit code `0`) |
| **Release Android APK (`flutter build apk --release`)** | **Blocked (Host Policy)** | Font tree-shaking (`98.3%` reduction) and `app.dill` compilation passed; Gradle task `:app:compileFlutterBuildRelease` blocked by Windows Application Control policy executing `C:\src\flutter\bin\cache\artifacts\engine\android-arm-release\windows-x64\gen_snapshot.EXE` |
| **Physical Device / Live Infra E2E QA** | **Pending (Environment)** | Only `chrome` and `edge` detected by `flutter devices`; no physical Android/iOS device, emulator, live Firebase credentials, or Redis instance attached here |

---

## 2. Production Hardening & Pre-Phase-17 Checklist

### Completed in Phase 16
1. Verified zero embedded secrets (`rzp_live_`, `key_secret`, Firebase service account keys) in `mobile/customer-app/lib/`.
2. Confirmed `AppLogger` disables console output in release builds (`kReleaseMode`) and redacts sensitive fields (`authorization`, `password`, `otp`, `devotp`, `devotphint`, `token`, `accesstoken`, `refreshtoken`, `razorpay_signature`, `razorpaysignature`, `keysecret`, `secret`, `phone`).
3. Disabled Android Auto Backup by adding `android:allowBackup="false"` in `mobile/customer-app/android/app/src/main/AndroidManifest.xml`.
4. Added `AppConfig.isHttpsConfigured` (`mobile/customer-app/lib/config/app_config.dart`) so staging/production builds can assert HTTPS transport.
5. Bounded image memory/disk cache sizes in `BuildoraNetworkImage` (`memCacheWidth`, `memCacheHeight`, `maxWidthDiskCache: 1200`) and migrated remaining uncached `Image.network` thumbnails in checkout and order cards to `BuildoraNetworkImage`.
6. Closed real-time Socket.IO event synchronization gaps (`order.ready_for_pickup`, `delivery.partner.assigned`, `membership.updated`) across `OrderSocketService`, `CustomerOrdersNotifier`, and `MembershipNotifier`.
7. Verified backend Razorpay webhook signature verification (`x-razorpay-signature` HMAC-SHA256 over `req.rawBody` via `timingSafeHexEqual`) and idempotency deduplication (`processedWebhookEvents`).

### Deferred to Phase 17 (Release Preparation & Deployment)
1. **Release Signing Configuration (`android/app/build.gradle.kts`):** Currently configured with `signingConfigs.getByName("debug")` in `buildTypes.release`. Generate/attach production keystore and configure `key.properties` before Play Store upload.
2. **Release Build Host Permission:** Run `flutter build apk --release` / `flutter build appbundle --release` on an authorized CI runner or workstation where Windows Application Control permits executing Flutter's `gen_snapshot.EXE`.
3. **Production Environment Flags:** Configure `--dart-define` values (`API_BASE_URL` with `https://`, `TENANT_ID`, `FIREBASE_CONFIGURED=true`) along with Android `google-services.json` and backend Firebase Admin credentials if remote FCM delivery is enabled in production.
4. **Live Physical Device & Gateway Staging Sign-Off:** Execute the manual device cases in `docs/mobile/CUSTOMER_APP_END_TO_END_TEST_PLAN.md` (Razorpay checkout live sandbox sheet, OTP SMS/autofill, foreground/background/terminated FCM tap deep linking, and cold-start frame timings) on physical Android/iOS hardware.
5. **Redis / BullMQ / S3 Decision:** Confirm whether production scale requires provisioning Redis/BullMQ and S3/CloudFront (currently not configured in `services/backend/api/package.json`).

---

## 3. Go / No-Go Verdict

- **Automated Software & Integration Readiness:** **GO** — All 15 feature phases pass regression (`127 / 127` tests, `0` analyzer errors/warnings, debug APK built, backend compiles cleanly).
- **Play Store / Production Ship Verdict:** **NO-GO until Phase 17** — Blocked exclusively on environment/release-engineering steps: host `gen_snapshot.EXE` execution policy, release keystore signing (`signingConfigs`), physical device hardware QA, and production environment configuration (`https://`, FCM credentials).
