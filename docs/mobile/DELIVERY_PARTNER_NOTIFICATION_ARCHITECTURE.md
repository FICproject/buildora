# BUILDORA 60 — Delivery Partner Phase 12: Notification & FCM Architecture

## 1. Audited Infrastructure Findings

1. **Shared NestJS Notification Backend (`NotificationsController` & `PlatformNotificationService`):**
   - `NotificationsController` (`/api/v1/notifications`) already authenticates `DELIVERY_PARTNER` tokens via `verifyDeliveryPartnerAccessToken`.
   - Collections reused (`strict: false`): `platform_notifications` (`PlatformNotificationModel`), `platform_notification_prefs` (`PlatformNotificationPrefModel`), `platform_device_tokens` (`PlatformDeviceTokenModel`).
   - Supported Notification Types (`UnifiedNotificationType`): `ORDER`, `VENDOR_ONBOARDING`, `SETTLEMENT`, `PAYMENT`, `SUPPORT`, `ACCOUNT`, `SYSTEM`, `STOCK`, `PRODUCT`, `MEMBERSHIP`, `DEAL`.
   - **Audit Fixes Applied in Phase 12:**
     - `PlatformNotificationService.dispatch()` now emits `realtimeBus.emitToDeliveryPartner(record.recipientId, 'notification.created', { notification: record }, tenantId)` for `DELIVERY_PARTNER` recipients (previously only emitted for `ADMIN`, `VENDOR`, `CUSTOMER`).
     - `normalizePreferenceRecord()` enforces mandatory operational fields for `DELIVERY_PARTNER`: `inApp: true` and `orderUpdates: true` (`mandatoryFields: ['inApp', 'orderUpdates']`) so partners cannot disable critical dispatch notifications.
     - `listForRecipient()` supports optional `search` query substring filtering alongside `readStatus`, `type`, `page`, and `limit`.

2. **Firebase Cloud Messaging (FCM) Audit Status:**
   - Flutter dependencies: `firebase_core: ^5.2.0` and `firebase_messaging: ^17.1.0` are installed, with `AppConfig.firebaseConfigured` defaulting to `false`.
   - **Missing Credentials (Blocked for Production Push Sending):**
     - `google-services.json` (Android) / `GoogleService-Info.plist` (iOS) are not provisioned in `mobile/delivery-app`.
     - Server-side `firebase-admin` / `FIREBASE_SERVICE_ACCOUNT_JSON` / `FCM_SERVER_KEY` are not provisioned in `services/backend/api` (`POST /notifications/device-token` returns `fcmServerConfigured: false`).
   - **What Is Implemented Safely in Phase 12:**
     - Declared `POST_NOTIFICATIONS` permission in `AndroidManifest.xml` (Android 13+).
     - Upgraded `NotificationService` to support permission requests, device token registration (`POST /notifications/device-token`), token refresh re-registration, foreground/background/terminated message callbacks, logout token deregistration (`DELETE /notifications/device-token`), and safe no-op skipping when `FIREBASE_CONFIGURED=false`.
     - Client never relies on notification payloads as authoritative state: notification tap validates ownership/destination route and triggers backend refresh.

3. **Real-Time Socket.IO Synchronization (`/realtime`):**
   - Subscribes to `notification.created`, `delivery.request.created`, `delivery.request.cancelled`, `delivery.request.expired`, `delivery.assignment.updated`, `order.status.updated`, `delivery_partner.kyc.updated`, and `support.ticket.updated` for the authenticated partner room.
   - Deduplicates incoming notification IDs and reconciles reconnect gaps with `GET /api/v1/notifications`.
