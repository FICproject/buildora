# BUILDORA 60 — Delivery Partner Phase 13: Account Security & Lifecycle

## 1. Authentication & Session Architecture
- **Active Auth Method:** Mobile OTP Authentication (`POST /api/v1/delivery-partner/auth/request-otp` & `verify-otp`).
- **Token Lifecycle:**
  - Short-lived access JWT (`DELIVERY_PARTNER_ACCESS_TTL_SEC = 24h`) + refresh JWT (`DELIVERY_PARTNER_REFRESH_TTL_SEC = 30d`, unique `jti`).
  - Stored exclusively in encrypted device keystore via `FlutterSecureStorage` (`TokenStorage`), never in `SharedPreferences` or logs (`AppLogger.sanitize` redacts JWTs, OTPs, and secrets).
  - Pre-logout cleanup hooks (`beforeLogoutHooksProvider`) execute `DELETE /api/v1/notifications/device-token` while the access JWT is valid, followed by `POST /api/v1/delivery-partner/auth/logout` (refresh token revocation) and `tokenStorage.clearSession()`.
  - Expired refresh tokens clear local session state (`markSessionExpired()`) and `RouteGuards` immediately redirects protected routes to `/login`.

## 2. Capabilities Audit (Supported vs Missing Backend Endpoints)
| Security / Lifecycle Capability | Backend Status | Phase 13 App Handling |
|---------------------------------|----------------|-----------------------|
| Mobile OTP Sign-In verification status | Supported (`isPhoneVerified`, `lastLoginAt`, `termsAcceptedAt`) | Displayed in Privacy & Security screen with verified mobile mask/value. |
| Current Device Secure Logout | Supported (`POST /delivery-partner/auth/logout` + `DELETE /notifications/device-token`) | Confirmation dialog -> pre-logout FCM deregistration -> backend refresh `jti` revocation -> `FlutterSecureStorage` clear -> controller state resets (`Dashboard`, `Notifications`, `Support`, `Profile`, `Earnings`). |
| Password Login / Change Password | **Not Supported** (no password hash in `DeliveryPartnerProfileSchema` or auth controller) | Clearly documented as "Passwordless Mobile OTP Account"; no fake password form displayed. |
| Active Device Session List / Logout All Devices | **Not Supported** (stateless HS256 JWT + single `revokedRefreshJtis` set, no session registry collection) | Documented honestly in Privacy & Security screen with current session token details and single-device secure logout. |
| Self-Service Account Deactivation / Deletion | **Not Supported** (no self-service deactivate/delete endpoint; retention & active shipment/ledger audit controlled by Admin) | Displays operational/legal retention notice (`SUSPENDED` / `INACTIVE` controlled by Company Admin; pending deliveries/settlements must clear first) and provides CTA to submit a Support Request via `/support/new`. No fake local delete button. |

## 3. Account Status & Operational Synchronization
- Reads authoritative `status` (`KYC_PENDING`, `PENDING_VERIFICATION`, `APPROVED`, `ACTIVE`, `REJECTED`, `INACTIVE`, `SUSPENDED`) and `kycStatus` on Profile screen load, app resume (`WidgetsBindingObserver`), and Socket.IO (`delivery_partner.kyc.updated`, `delivery_partner.availability.updated`).
- If Admin suspends or marks a partner inactive, `Dashboard`, `Availability`, `Deliveries`, and `Profile` edits immediately enforce backend lockouts (`403 Forbidden`) and route guards honor `AuthStatus.suspended` cleanly.
