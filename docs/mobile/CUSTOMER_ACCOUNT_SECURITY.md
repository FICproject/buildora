# BUILDORA 60 — Customer Account Security & Privacy Architecture (Phase 15)

> **Audit Date:** 2026-12-02

---

## 1. Authentication & Credential Storage Rules
- **Token Storage:** `accessToken`, `refreshToken`, and serialized user summary are stored exclusively in encrypted platform keystore/keychain via `SecureStorageService` (`FlutterSecureStorage`). Never logged via `AppLogger` or stored in `SharedPreferences`.
- **Non-Sensitive Storage (`LocalCacheService`):** Stores only `onboardingCompleted`, `selectedPincode`, `selectedCity`, `selectedAddressId` (cleared on logout), `searchHistory`, and UI appearance `themeMode` (`light`/`dark`/`system`). Never stores personal emails, GSTINs, tokens, or OTPs.
- **Session Expiry Handling:** `BuildoraAuthRefreshInterceptor` refreshes expired JWTs automatically and triggers `onSessionExpired` -> `AuthFoundationNotifier.markSessionExpired()` if refresh fails, bouncing protected routes (`/profile`, `/settings`, `/addresses`, `/notifications`) to `/login`.

---

## 2. Backend Ownership & Validation Controls
- **Identity Authority:** Every customer endpoint resolves `cust = requireCustomer(authHeader)` from the signed JWT (`cust.sub`), ignoring client-supplied IDs for authorization.
- **Cross-Customer Isolation:**
  - Customer A cannot read or mutate Customer B's profile (`GET/PUT /customer/profile`).
  - Customer A cannot read/edit/delete/set-default Customer B's addresses (`GET/PUT/PATCH/DELETE /customer/addresses/:id`).
  - Customer A cannot access or confirm Customer B's Dual-OTP phone-change session (`ForbiddenException` on `session.userId !== cust.sub`).
- **System-Managed Field Protection:** `id`, `status`, `walletBalance`, `rewardPoints`, `createdAt`, `isPhoneVerified`, `isEmailVerified`, and `membership` are ignored if sent in `PUT/PATCH /customer/profile`.
- **Profile Image Security:**
  - `POST /customer/profile/avatar` verifies binary magic bytes via `detectImageSignature` (JPG/PNG/WEBP only) and size <= 5 MB.
  - Binary files are stored on disk storage (`uploads/customer-avatars/`), while MongoDB (`company_customers`) persists only the sanitized URL (`avatarUrl`).
  - Path traversal is blocked using `path.basename()` sanitization on avatar retrieval.

---

## 3. Secure Logout Lifecycle
When the user confirms logout from Settings or Account:
1. Deregister device FCM push token (`DELETE /api/v1/notifications/device-token`) if registered.
2. Revoke refresh token JTI on the backend (`POST /api/v1/auth/logout`).
3. Disconnect Socket.IO `/realtime` connection cleanly (`orderSocketProvider`).
4. Wipe `accessToken`, `refreshToken`, and `userJson` from `SecureStorageService`.
5. Clear customer-scoped local cache (`clearGuestCart()`, `clearSelectedAddressId()`, shell counters `cartCount = 0`, `unreadNotifications = 0`) while keeping non-sensitive app preferences (`onboardingCompleted`, `themeMode`, location defaults).
6. Clear in-memory Riverpod states via `authFoundationProvider` listeners (`profile`, `addresses`, `cart`, `checkout`, `wallet`, `orders`, `membership`, `notifications`, `support`, `wishlist`) and navigate to `RouteNames.login` (from Settings) preventing access back into protected screens.

---

## 4. Account Deletion / Deactivation Dependency Notice
- **Verified Backend Support:** `CompanyAdminController` supports admin-initiated customer soft deletion (`isDeleted: true`, `deletedAt`, `status: 'DELETED'`), preserving historical orders, GST invoices, payment ledger transactions, and wallet audit records.
- **Missing Backend Endpoint:** No customer self-service deletion or deactivation endpoint (`DELETE /api/v1/customer/account` or `POST /api/v1/customer/account/deletion-request`) currently exists in `CustomerController` or `AuthController`.
- **Implementation Decision:** Per Phase 15 security rules, the mobile app documents this backend dependency honestly, explains data retention for orders/payments/GST invoices using verified policy language, and offers an authenticated Support Request shortcut (`category: ACCOUNT`) instead of faking local deletion.
