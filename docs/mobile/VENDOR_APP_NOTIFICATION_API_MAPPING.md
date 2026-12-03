# BUILDORA 60 Vendor Mobile App — Notification REST API Mapping (Phase 13)

## 1. Unified Notifications Controller (`/api/v1/notifications`)

| Action | Method & Path | Auth & Isolation | Payload / Response |
| :--- | :--- | :--- | :--- |
| **List Notification Feed** | `GET /api/v1/notifications` | Bearer Vendor JWT + `X-Tenant-ID` + `X-Portal: VENDOR` | `?type=&readStatus=ALL|UNREAD|READ&search=&page=&limit=`. Returns `items`, `unreadCount`, `readCount`, `total`, `filteredTotal`, `meta`. |
| **Unread Badge Count** | `GET /api/v1/notifications/unread-count` | Strict Vendor identity (`recipientRole: 'VENDOR'`, `recipientId: vendor.id`) | `{ unreadCount }` |
| **Validate & Fetch Detail** | `GET /api/v1/notifications/:id` | Vendor ownership check via `checkAccess` (`403` cross-vendor, `404` missing) | Full normalized `UnifiedNotificationRecord` |
| **Mark Single Read** | `PATCH /api/v1/notifications/:id/read` | Strict Vendor ownership | Marks `read: true`, `isRead: true`, `readAt` |
| **Mark All Read** | `POST /api/v1/notifications/mark-all-read` | Strict Vendor recipient | Returns `{ markedCount }` |
| **Archive / Clear Single** | `DELETE /api/v1/notifications/:id` | Strict Vendor ownership | Soft-clears (`isCleared: true`, `archivedAt`, `clearedAt`) preserving audit history |
| **Clear Read** | `DELETE /api/v1/notifications/clear-read` | Strict Vendor recipient | Soft-clears already-read items only (`{ clearedCount }`) |
| **Clear All** | `DELETE /api/v1/notifications/clear-all` | Strict Vendor recipient | Soft-clears all active vendor notifications (`{ clearedCount }`) |
| **Register FCM Token** | `POST /api/v1/notifications/device-token` | Strict Vendor recipient | `{ token, platform, deviceId, appVersion }` -> `{ registered: true, fcmServerConfigured }` |
| **Deregister Token** | `DELETE /api/v1/notifications/device-token` | Strict Vendor recipient | Deactivates device token(s) on logout/session expiry |
| **Read Preferences** | `GET /api/v1/notifications/preferences` | Strict Vendor recipient | `NotificationPreferenceRecord` with channel flags, category flags, and `mandatoryFields` |
| **Update Preferences** | `PUT /api/v1/notifications/preferences` | Strict Vendor recipient | Persists allowed toggles in `PlatformNotificationPrefModel`; preserves `mandatoryFields` |

## 2. Resource Validation Endpoints Used Before Deep-Link Navigation
- Orders -> `GET /vendor/orders/:id`
- Products -> `GET /vendor/products/:id`
- Warehouses / Inventory -> `GET /vendor/warehouses` / `GET /vendor/inventory`
- Settlements -> `GET /vendor/settlements/:id`
