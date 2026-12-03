# BUILDORA 60 Vendor Mobile App — Notifications & Real-Time Architecture (Phase 13)

## 1. Audited Infrastructure Reuse
- **Backend Notification Service**: `PlatformNotificationService` (`services/backend/api/src/modules/notifications/platform-notification.service.ts`) backed by `PlatformNotificationModel`, `PlatformNotificationPrefModel`, and `PlatformDeviceTokenModel` (`platform-persistence.service.ts`), paired with `VendorNotificationService` for SendGrid/Resend email & Twilio/MSG91 SMS delivery.
- **Unified REST Controller**: `NotificationsController` (`@Controller('api/v1/notifications')`) alongside `VendorController` legacy parity endpoints (`/api/v1/vendor/notifications`).
- **Socket.IO Realtime Gateway**: `RealtimeGateway` (`/realtime`) & `RealtimeBus` (`realtime-bus.ts`) authenticating vendor JWT tokens (`portal: 'VENDOR'`) into isolated rooms `vendor:<vendorId>` and `tenant:<tenantId>:vendor:<vendorId>`.
- **Firebase Cloud Messaging (FCM) Status (Verified)**:
  - **Missing Native/Server Credentials**: Neither `google-services.json`, `GoogleService-Info.plist`, nor `firebase_core` / `firebase_messaging` packages exist in `mobile/vendor-app`, and `FIREBASE_SERVICE_ACCOUNT_JSON` / `FCM_SERVER_KEY` push dispatch is not wired in `PlatformNotificationService.dispatch`.
  - **Safe Seam Built**: `PushNotificationService` (`lib/core/notifications/firebase_push_service.dart`) initializes non-blockingly (`PushServiceStatus.unconfigured` when native Firebase files are absent), defines foreground/background/terminated tap streams (`PushNotificationMessage`), declares `POST_NOTIFICATIONS` readiness in `AndroidManifest.xml`, and integrates `POST /api/v1/notifications/device-token` and `DELETE /api/v1/notifications/device-token` cleanup on logout whenever an external/device push token is present.

## 2. Flutter Module Architecture (`lib/features/notifications/`)
- `data/models/notification_models.dart`: Immutable models (`NotificationCategory`, `NotificationSeverity`, `NotificationReadFilter`, `VendorNotificationItem`, `NotificationFeedPage`, `NotificationPreferencesModel`, `NotificationDeepLinkTarget`).
- `data/notifications_api_service.dart`: Dio REST transport targeting `/api/v1/notifications*` with `X-Portal: VENDOR` header, plus backend ownership verification helpers before deep-link navigation.
- `data/notifications_repository.dart`: Repository contract & implementation delegating feed fetch, detail ownership check, mark-read, mark-all-read, soft-clear/archive, preferences sync, and FCM token registration/deregistration.
- `presentation/providers/notifications_controller.dart` & `notifications_providers.dart`: Riverpod controller managing unread count badge, category & read-status filters, date grouping, pagination, Socket.IO `notification.created` + domain event sync with TTL deduplication, push-tap navigation queue, and preference updates.
- `presentation/screens/vendor_notifications_screen.dart`: Dedicated Notification Centre (`All`/`Unread`/`Read`, 8 category chips, Today/Yesterday/Earlier date groups, search, pull-to-refresh, pagination, Mark Read / Mark All Read / Clear Read / Clear All with confirmation dialogs).
- `presentation/screens/vendor_notification_detail_screen.dart`: Full announcement/notification detail view & verified deep-link resolver.
- `presentation/screens/vendor_notification_preferences_screen.dart`: Backend-synced channel & category preferences respecting `mandatoryFields` + OS notification status card.

## 3. Security & Isolation Guarantees
- Zero direct MongoDB access or cross-vendor topic subscription.
- Deep-link navigation verifies the target resource (`GET /vendor/orders/:id`, `GET /vendor/products/:id`, `GET /vendor/warehouses`, `GET /vendor/settlements/:id`, or `GET /notifications/:id`) before opening destination routes so expired or unauthorized IDs fail safely.
- Notification payloads never store or surface raw bank account numbers, OTPs, auth tokens, or full customer personal details.
