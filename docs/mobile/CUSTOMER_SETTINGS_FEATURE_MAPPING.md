# BUILDORA 60 — Customer Settings Feature Mapping (Phase 15)

> **Audit Date:** 2026-12-02  
> **Primary Screen:** `RouteNames.settings` (`/settings`) -> `SettingsScreen`

---

## 1. Settings Sections Audit & Parity

| Section | Item | Backing Source | Status |
|---|---|---|---|
| **A. Personal Preferences** | **App Appearance (`Light` / `Dark` / `System`)** | `themeModeProvider` (`AppTheme.lightTheme` + `AppTheme.darkTheme`) persisted in non-sensitive `LocalCacheService` (`SharedPreferences`) | **Implemented** |
| **A. Personal Preferences** | **Language Preference** | English (`en-IN`) is the sole localized language configured in `customer-web` & `customer-app`; no backend locale switching API exists | Displayed transparently as `English (India) — Only supported language` (no fake switcher) |
| **A. Personal Preferences** | **Delivery City / Pincode Shortcut** | `appShellProvider` / `LocalCacheService` non-sensitive location (`pincode`, `city`) | Displayed as convenience summary (`pincode • city`) |
| **B. Notification Settings** | **Push, Order, Payment, Membership & Promotional Alerts** | Reuses Phase 14 `NotificationPreferencesScreen` (`/notifications/preferences`) and `notificationPreferencesProvider` (`GET/PUT /api/v1/notifications/preferences`) | **Integrated (no duplicate storage)** |
| **C. Security Settings** | **Verified Mobile OTP Authentication** | `AuthController` passwordless OTP auth; Customer schema has **no** password field | Displayed accurately as `Mobile OTP Protected` (Change Password **not** shown as unsupported) |
| **C. Security Settings** | **Change Registered Mobile Number** | `CustomerController` Dual-OTP workflow (`/customer/phone-change/*`) | **Implemented** (`/profile/change-phone`) |
| **C. Security Settings** | **Security Activity / Phone Change Audit Logs** | `GET /api/v1/customer/phone-change/audit-logs` | **Implemented** |
| **C. Security Settings** | **Biometric Authentication / Session Management List** | Backend issues stateless short-lived JWT + single refresh JTI; no `local_auth` biometric enrollment or multi-device session registry API exists | **Not simulated** (explicitly documented; Logout revokes active refresh JTI & local session) |
| **D. Privacy & Legal** | **Privacy Policy, Terms & Conditions, Shipping/Return/Refund Policies** | Approved wording from `apps/customer-web/src/pages/StaticPages.tsx` + official website link from `/api/v1/config/store` | **Implemented** (In-app Policy Viewer + Portal Link) |
| **E. Account Actions** | **Secure Sign Out** | `AuthFoundationNotifier.logout()` (confirmation -> FCM deregister -> `POST /auth/logout` -> wipe tokens/userJson/cached session/cart/address -> disconnect Socket.IO -> redirect `/login`) | **Implemented** |
| **E. Account Actions** | **Account Deletion / Deactivation** | Backend has **admin-only** soft delete (`DELETE /company-admin/customers/:id`) preserving orders/invoices; **no self-service customer deletion API** exists | Documented transparently as pending backend dependency with retention policy notice + optional Support Request (`ACCOUNT`) link; **not simulated** |
| **F. Help & Support** | **Help Centre, FAQs, My Support Tickets, Contact Support** | Phase 14 routes (`/support/help`, `/support/faqs`, `/support/tickets`, `/support`) | **Integrated** |
