# BUILDORA 60 Vendor App — Account Security & Privacy Architecture (Phase 14)

## 1. Authentication, Token Storage & Session Hygiene
- **Storage Isolation**:
  - Access JWT, Refresh JWT, and `vendorId` live exclusively in `FlutterSecureStorage` (`SecureStorageKeys`), backed by Android Keystore / EncryptedSharedPreferences and iOS Keychain.
  - Only non-sensitive UI preferences (`themeMode`, `tenantId`, `compactView`, `onboardingCompleted`, `pushOptInRequested`) live in `SharedPreferences`.
  - Passwords (`currentPassword`, `newPassword`, `confirmPassword`) exist only inside short-lived `TextEditingController` state on `VendorSecuritySettingsScreen` and are cleared & disposed cleanly on unmount or submission success.
- **Session Metadata Inspection**:
  - `VendorJwtInspector.tryReadExpiry` extracts token issuance/expiration metadata from the stored JWT without mutating claims or logging raw tokens.
- **Sign Out & Push Cleanup**:
  - `AuthSessionNotifier.signOut()` disconnects Socket.IO (`/realtime`), deregisters the FCM token (`DELETE /notifications/device-token`), revokes server `refreshToken` (`POST /vendor/auth/logout`), clears `FlutterSecureStorage`, and returns the app cleanly to `/login`.

## 2. Sensitive Field Masking & Mutability Controls
| Sensitive Asset | Backend Storage | API Response Representation | Mobile UI Policy |
|---|---|---|---|
| Password | PBKDF2 hash (`passwordHash`) | Never returned | Verified on server (`verifyPassword`) when changing password (`PUT /vendor/settings/security`) |
| Bank Account Number | AES encrypted (`vendorSecurityService.encryptSensitive`) | Masked (`XXXXXX1234`) | Read-only masked summary in Profile; edited only in Phase 11 Bank/Settlement flow |
| Aadhaar Number | AES encrypted | Masked (`XXXX-XXXX-1234`) | Read-only masked display in Compliance section |
| PAN Number | AES encrypted | Masked (`XXXXX1234X`) | Read-only masked display in Compliance section |
| GSTIN & Udyam | Verified business strings | Masked/formatted compliance identifiers | Read-only in Profile; documents managed in KYC Vault (`/vendor/kyc-documents`) |

## 3. Hardened Backend Security Rules Verified/Enforced in Phase 14
1. **Password Change Validation (`PUT /vendor/settings/security`)**:
   - Rejects unauthenticated callers (`401`).
   - Rejects `SUSPENDED` / `DISABLED` vendors from changing security settings (`403`).
   - Validates `currentPassword` using `vendorSecurityService.verifyPassword`, rejects missing `passwordHash` cleanly, enforces strong password policy (`validatePassword`), rejects setting the exact same password as current password, and writes an entry into `vendor.auditLogs` (`PASSWORD_CHANGED` / `TWO_FACTOR_UPDATED`).
2. **Profile Update Hardening (`PUT /vendor/profile`)**:
   - Rejects `SUSPENDED` / `DISABLED` accounts from mutating business details (`403`).
   - Validates optional `website` (http/https URL) and optional `yearOfEstablishment` (`1900..currentYear`), alongside existing email, Indian mobile, and 6-digit pincode validation.
   - Prevents overwriting compliance/tax identifiers or account status (`status`, `gstin`, `pan`, `aadhaarNumber`, `udyamNumber`) via `PUT /vendor/profile`.
3. **Upload Protection (`POST /vendor/profile/upload-logo`)**:
   - Enforces `SUSPENDED` / `DISABLED` guard, 5 MB file limit, and image magic-byte validation (`StorageService.uploadVendorLogo`) on server and `KycValidators.detectImageSignature` on mobile.
