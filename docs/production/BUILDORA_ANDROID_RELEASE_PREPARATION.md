# BUILDORA 60 — Android Release Signing & Build Preparation Report

> **Date:** 2026-12-03  
> **Status:** **BLOCKED BY CONFIGURATION** (Keystore generation waiting on approval; Windows Application Control blocks `gen_snapshot.EXE` release AOT compiler on this workstation)

---

## 1. Current Android Release Audit (`mobile/customer-app/android/app/build.gradle.kts`)
- **Application ID:** `com.buildora.customer_app`
- **Version:** `0.1.0+1` (`flutter.versionName` / `flutter.versionCode` from `pubspec.yaml`)
- **Backup Hardening:** `android:allowBackup="false"` set in `android/app/src/main/AndroidManifest.xml`.
- **Release Build Signing:** Currently `buildTypes.release` uses `signingConfigs.getByName("debug")` (cannot be uploaded to Google Play Store).
- **`.gitignore` Updated:** Added `*.jks`, `*.keystore`, `android/key.properties`, `android/app/google-services.json`, and `ios/Runner/GoogleService-Info.plist` to [mobile/customer-app/.gitignore](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/.gitignore).

---

## 2. Host Compiler Blocker (`gen_snapshot.EXE`)
- `flutter build apk --debug` succeeded cleanly (`26.0s`, installed & verified on Infinix X670).
- `flutter build apk --release` fails during Gradle `:app:compileFlutterBuildRelease` at:
  `ProcessException: An Application Control policy has blocked this file (C:\src\flutter\bin\cache\artifacts\engine\android-arm-release\windows-x64\gen_snapshot.EXE)`.
- This is a Windows security policy block on executing AOT compiler binaries on this machine, not a Dart/Flutter compilation defect.

---

## 3. Release Signing & Clean Runner Checklist (Waiting for Approval)
1. **Confirm Keystore History:** Verify whether an existing upload keystore exists before generating a new `upload-keystore.jks` (never overwrite an existing Play-enrolled keystore).
2. **Generate Upload Keystore (Upon Approval Only):**
   ```bash
   keytool -genkey -v -keystore android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias buildora_upload
   ```
   Back up keystore & passwords offline/secret vault; create local `android/key.properties` (git-ignored) and wire `signingConfigs.create("release")` in `build.gradle.kts`.
3. **Run Release Builds on Policy-Permitted CI / Clean Workstation:**
   ```bash
   flutter clean
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   flutter build appbundle --release
   ```
