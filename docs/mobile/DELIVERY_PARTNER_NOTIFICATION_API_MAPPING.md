# BUILDORA 60 — Delivery Partner Phase 12: Notification & Push API Mapping

All endpoints below are served by `NotificationsController` (`services/backend/api/src/modules/notifications/notifications.controller.ts`) under `/api/v1/notifications` with `Authorization: Bearer <partnerAccessToken>` and `x-tenant-id`.

| Endpoint | Method | Query / Body | Response & Rules |
| :--- | :--- | :--- | :--- |
| `/api/v1/notifications` | `GET` | `?readStatus=ALL\|UNREAD\|READ&type=&search=&page=&limit=` | Returns paginated notifications strictly filtered to `recipientRole='DELIVERY_PARTNER'`, `recipientId=partnerId`, `tenantId`, plus `unreadCount`, `readCount`, `total`, `meta`. |
| `/api/v1/notifications/unread-count` | `GET` | — | Returns `{ unreadCount }`. |
| `/api/v1/notifications/:id/read` | `PATCH` | — | Marks single notification read (`404` if non-existent or belongs to another account). |
| `/api/v1/notifications/mark-all-read` | `POST` | — | Marks all active unread notifications for partner read (`{ markedCount }`). |
| `/api/v1/notifications/clear-read` | `DELETE` | — | Soft-clears read notifications for partner (`isCleared: true`, `archivedAt`). |
| `/api/v1/notifications/:id` | `DELETE` | — | Soft-clears single notification owned by partner (`404` if not owned). |
| `/api/v1/notifications/preferences` | `GET` | — | Loads backend preferences + `mandatoryFields` (`['inApp', 'orderUpdates']`). |
| `/api/v1/notifications/preferences` | `PUT` | `{ push, email, sms, settlementUpdates, announcements, promotions, stockAlerts }` | Updates configurable preferences; backend enforces `inApp: true` & `orderUpdates: true`. |
| `/api/v1/notifications/device-token` | `POST` | `{ token, platform, deviceId?, appVersion? }` | Upserts active device token deduplicated by token hash; reports `fcmServerConfigured`. |
| `/api/v1/notifications/device-token` | `DELETE` | `{ token? }` or `?token=` | Deactivates token(s) cleanly during logout without deleting other users' tokens. |

---

## Notification Category & Navigation Mapping

| Backend `type` / `actionUrl` / `metadata` | Validated Target Screen | Refresh Behavior |
| :--- | :--- | :--- |
| `ORDER` with `/delivery-requests` or `metadata.requestId` | `RoutePaths.deliveryRequests` or `RoutePaths.deliveryRequestDetail` | Fetches latest assignment/request state from backend (`deliveryRequestsControllerProvider`) |
| `ORDER` with `/pickup` or active `vendorOrderId` | `RoutePaths.pickup?id=...` or `RoutePaths.activeDelivery?id=...` | Validates assignment still active (`historyDetailFor` fallback if completed/cancelled) |
| `SETTLEMENT` / `PAYMENT` (`/earnings`, `/settlements`) | `RoutePaths.earnings` or `RoutePaths.settlementHistory` | Refreshes authoritative earnings summary/settlements from backend |
| `VENDOR_ONBOARDING` / `ACCOUNT` (`/kyc`) | `RoutePaths.kycStatus` | Refreshes partner session/KYC status |
| `SUPPORT` (`metadata.ticketId`) | `RoutePaths.supportTicketDetailFor(ticketId)` | Loads ticket conversation & latest Admin status from backend |
| Unknown / Expired / Cross-role target | `RoutePaths.notifications` | Gracefully shows inline notice instead of crashing or opening unauthorized route |
