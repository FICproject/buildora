# BUILDORA 60 — Customer Mobile App Phase 14: API & Event Mapping Document

> **Audit Date:** 2026-12-02  
> **Scope:** Notifications (FCM + Socket.IO + In-App + Preferences) & Customer Support (Tickets, Conversations, FAQs, Help Centre, Contact Channels, Order Support)  
> **Source of Truth:** `services/backend/api` (NestJS + MongoDB Atlas), `apps/customer-web`, `apps/company-admin-web`, `mobile/customer-app` Phases 1–13.

---

## 1. Existing Notification Architecture Audit

### 1.1 Backend Controller & Service
- **Controller:** `services/backend/api/src/modules/notifications/notifications.controller.ts` (`@Controller('api/v1/notifications')`, registered in `RealtimeModule`)
- **Service:** `services/backend/api/src/modules/notifications/platform-notification.service.ts` (`PlatformNotificationService`)
- **MongoDB Models:** `PlatformNotificationModel` (`platform_notifications`), `PlatformNotificationPrefModel` (`platform_notification_prefs`) in `services/backend/api/src/database/platform-persistence.service.ts`
- **Caller Auth:** `resolveCaller` verifies Customer JWT via `verifyCustomerToken(authHeader)` -> `{ tenantId, role: 'CUSTOMER', recipientId: customer.sub }`

### 1.2 Verified Notification REST Endpoints
| Method | Route | Purpose | Auth |
|---|---|---|---|
| `GET` | `/api/v1/notifications` | List notifications (newest first); supports `unreadOnly`, `readStatus`, `type`, `page`, `limit` | Customer JWT |
| `GET` | `/api/v1/notifications/unread-count` | Returns `{ unreadCount: number }` | Customer JWT |
| `PATCH` | `/api/v1/notifications/:id/read` | Mark single notification as read (ownership enforced) | Customer JWT |
| `POST` | `/api/v1/notifications/mark-all-read` | Mark all active notifications read | Customer JWT |
| `DELETE` | `/api/v1/notifications/:id` | Clear/archive a single notification (`isCleared: true`) | Customer JWT |
| `DELETE` | `/api/v1/notifications/clear-read` | Clear/archive all read notifications | Customer JWT |
| `DELETE` | `/api/v1/notifications/clear-all` | Clear/archive all notifications | Customer JWT |
| `GET` | `/api/v1/notifications/preferences` | Fetch customer notification preferences | Customer JWT |
| `PUT` | `/api/v1/notifications/preferences` | Update customer notification preferences | Customer JWT |
| `POST` | `/api/v1/notifications/device-token` | Register/update FCM device token for authenticated customer (added in Phase 14 backend gap fill) | Customer JWT |
| `DELETE` | `/api/v1/notifications/device-token` | Deregister FCM device token on logout (added in Phase 14 backend gap fill) | Customer JWT |

### 1.3 Verified Notification Payload Schema (`UnifiedNotificationRecord`)
```json
{
  "id": "unotif-1733130000000-1234",
  "tenantId": "tenant-buildora-blr",
  "recipientRole": "CUSTOMER",
  "recipientId": "cust-9876543210",
  "type": "ORDER | PAYMENT | SUPPORT | MEMBERSHIP | DEAL | ACCOUNT | SYSTEM",
  "title": "Vendor Accepted #BLD-2026-8941",
  "message": "Your order was accepted by the vendor and will be prepared soon.",
  "severity": "INFO | SUCCESS | WARNING | CRITICAL",
  "read": false,
  "isRead": false,
  "isCleared": false,
  "actionUrl": "/orders/BLD-2026-8941",
  "metadata": {
    "orderNumber": "BLD-2026-8941",
    "transactionId": "..."
  },
  "deliveryStatus": {
    "inApp": "DELIVERED",
    "email": "DELIVERED | FAILED | SKIPPED_NOT_CONFIGURED | DISABLED",
    "sms": "DELIVERED | FAILED | SKIPPED_NOT_CONFIGURED | DISABLED"
  },
  "createdAt": "2026-12-02T09:00:00.000Z",
  "readAt": "2026-12-02T09:05:00.000Z"
}
```

### 1.4 Verified Backend Customer Notification Dispatches
| Business Workflow | Trigger Location | `type` | `actionUrl` |
|---|---|---|---|
| Order placed (COD / Full Wallet) | `payment-ledger.service.ts` | `ORDER` | `/orders/:orderNumber` |
| Razorpay payment verified | `payment-ledger.service.ts` | `PAYMENT` | `/orders/:orderNumber` |
| Wallet applied / restored / refund | `payment-ledger.service.ts` | `PAYMENT` | `/account/wallet` |
| Wallet top-up credited | `payment-ledger.service.ts` | `PAYMENT` | `/account/wallet` |
| Order cancelled by customer | `orders.controller.ts` | `ORDER` | `/orders/:orderNumber` |
| Vendor accepted / rejected / preparing / ready for pickup | `fulfilment-lifecycle.service.ts` | `ORDER` | `/orders/:orderNumber` |
| Delivery partner assigned / picked up / out for delivery / delivered | `fulfilment-lifecycle.service.ts` | `ORDER` | `/orders/:orderNumber/track` or `/orders` |
| Membership activated | `membership.service.ts` | `PAYMENT` (with `actionUrl: '/membership'`) | `/membership` |
| Support ticket status updated by Admin | `company-admin.controller.ts` | `SUPPORT` | `/support` |

### 1.5 Notification Preferences (`NotificationPreferenceRecord`)
- **Existing fields:** `id`, `tenantId`, `role`, `userId`, `inApp`, `email`, `sms`, `orderUpdates`, `stockAlerts` (vendor), `settlementUpdates` (vendor), `promotions`, `updatedAt`.
- **Phase 14 Customer-compatible fields:** `push`, `paymentUpdates`, `membershipUpdates`, `announcements`, `mandatoryFields` (`['inApp', 'orderUpdates', 'paymentUpdates']`).
- **Business Rule:** Essential transactional alerts (`inApp`, `orderUpdates`, `paymentUpdates`) are mandatory for customer order and payment integrity and remain locked `true` on the backend for `CUSTOMER` role. Optional channels (`push`, `email`, `sms`) and optional categories (`membershipUpdates`, `promotions`, `announcements`) are user-configurable.

---

## 2. Firebase Cloud Messaging (FCM) & Socket.IO Audit

### 2.1 Firebase Configuration Status
- **Flutter Dependencies Present:** `firebase_core: ^5.2.0`, `firebase_messaging: ^17.1.0` in `mobile/customer-app/pubspec.yaml`.
- **Feature Flag:** `AppConfig.firebaseConfigured` (`--dart-define=FIREBASE_CONFIGURED=true|false`, default `false`).
- **Missing Firebase Project Artifacts (Gap):**
  - `mobile/customer-app/android/app/google-services.json` is **NOT** present.
  - `mobile/customer-app/ios/Runner/GoogleService-Info.plist` is **NOT** present.
  - `com.google.gms.google-services` Gradle plugin is **NOT** applied in `android/app/build.gradle.kts`.
  - `firebase-admin` SDK and `FIREBASE_SERVICE_ACCOUNT_JSON` are **NOT** configured on `services/backend/api`.
- **Implementation Policy:**
  - Never invent credentials or claim FCM server push is live without provisioning Firebase credentials.
  - When `FIREBASE_CONFIGURED=true` is supplied with real Firebase config files, the Flutter app initializes `Firebase.initializeApp()`, requests permission, obtains & refreshes the FCM token, registers/deregisters via `/api/v1/notifications/device-token`, and handles foreground, background, and terminated launch notification taps with deduplication.
  - When `FIREBASE_CONFIGURED=false` (default), FCM initialization is skipped safely with zero crash, and real-time foreground delivery uses the verified Socket.IO `/realtime` gateway and REST polling.

### 2.2 Verified Socket.IO Events (`/realtime` namespace)
- **Gateway:** `services/backend/api/src/modules/realtime/realtime.gateway.ts`
- **Customer Auth Handshake:** `{ token, tenantId, portal: 'CUSTOMER' }` -> joins `customer:<id>` and `tenant:<tenantId>:customer:<id>`.
- **Verified Customer Events (`realtime-bus.ts`):**
  - `notification.created` -> `{ event, timestamp, tenantId, customerId, notification: UnifiedNotificationRecord }`
  - `order.created`
  - `order.status.updated`
  - `payment.status.updated`
  - `wallet.balance.updated`
  - `membership.updated`
- **Note on Support Chat Socket Events:** Backend does **NOT** emit a customer-facing `support.message.created` Socket.IO event when admins reply (only `notification.created` with `type: 'SUPPORT'` on status change). Customer app uses `POST /api/v1/support/tickets/:id/messages` + `GET /api/v1/support/tickets/:id` refresh and refreshes on `notification.created` (`SUPPORT`).

---

## 3. Customer Support & Help Centre Audit

### 3.1 Verified Support REST Endpoints
| Method | Route | Purpose | Auth |
|---|---|---|---|
| `GET` | `/api/v1/support/categories` | Verified ticket categories, priorities, attachment limits (added in Phase 14) | Customer JWT (or public metadata) |
| `GET` | `/api/v1/support/tickets` | List customer's own tickets; supports `status`, `category`, `search`, `page`, `limit` | Customer JWT |
| `GET` | `/api/v1/support/tickets/:id` | Get single ticket + conversation thread (owner-checked `403`/`404`) | Customer JWT |
| `POST` | `/api/v1/support/tickets` | Create ticket (`category`, `subject`, `description`, `priority`, optional `orderId`, `paymentId`, `membershipTransactionId`, `attachments`, `idempotencyKey`) | Customer JWT |
| `POST` | `/api/v1/support/tickets/:id/messages` | Post customer reply (owner-checked; blocked if `status === 'CLOSED'`) | Customer JWT |
| `POST` | `/api/v1/support/attachments` | Upload verified ticket attachment (PDF/JPG/PNG/WEBP <= 5MB, magic-byte checked) | Customer JWT |
| `GET` | `/api/v1/support/attachments/:storageKey` | Authorized download/view of ticket attachment (owner/admin only) | Customer/Admin JWT |
| `POST` | `/api/v1/orders/:idOrNumber/report-issue` | Report order delivery/material issue (`DAMAGED`, `MISSING_ITEM`, `WRONG_MATERIAL`, `OTHER`) | Customer JWT |

### 3.2 Ticket Statuses, Categories & Priorities (`packages/types/src/index.ts`)
- **Statuses:** `OPEN`, `IN_PROGRESS`, `RESOLVED`, `CLOSED`
- **Categories:** `ORDER`, `PRODUCT`, `PAYMENT`, `DELIVERY`, `REFUND`, `ACCOUNT`, `OTHER`
- **Customer-Selectable Priorities on Creation:** `LOW`, `MEDIUM`, `HIGH` (customers cannot assign internal agents or modify ticket status/priority after creation)
- **Conversation Senders:** `CUSTOMER`, `SUPPORT_AGENT`

### 3.3 FAQ, Knowledge Hub & Official Contact Config
| Method | Route | Purpose | Source |
|---|---|---|---|
| `GET` | `/api/v1/faqs` | Active FAQs (`id, category, question, answer`), optional `?category=` & `?q=` | `ContentController` |
| `GET` | `/api/v1/knowledge-hub` | Published engineering & help guides (`KnowledgeArticle[]`) | `ContentController` |
| `GET` | `/api/v1/knowledge-hub/:slug` | Single guide article detail | `ContentController` |
| `POST` | `/api/v1/contact` | Submit direct support inquiry (`name, phone, email, subject, message`) | `ContentController` |
| `GET` | `/api/v1/config/store` | Authoritative `supportPhone`, `supportEmail`, `websiteUrl`, `legalName`, `city`, `state`, `deliveryConfig.standardEtaText` | `CatalogueController` |

### 3.4 Customer-Web Reference Parity
- Reference screens inspected:
  - `apps/customer-web/src/pages/NotificationsPage.tsx` & `NotificationPopover.tsx`
  - `apps/customer-web/src/pages/SupportPage.tsx`
  - `apps/customer-web/src/pages/StaticPages.tsx` (`FaqPage`, `ContactPage`)
  - `apps/customer-web/src/pages/KnowledgeHubPage.tsx`

---

## 4. Identified Backend Gaps Resolved in Phase 14
1. **Ticket MongoDB Hydration:** `dbStore.tickets` was previously upserted to `PlatformSupportTicketModel` on write, but never loaded on backend startup (`OnModuleInit`). Fixed in `SupportController`.
2. **Closed Ticket Reply Guard:** `POST /api/v1/support/tickets/:id/messages` previously allowed posting to `CLOSED` tickets. Fixed to enforce `status !== 'CLOSED'`.
3. **Order Ownership Validation on Ticket Creation:** `POST /api/v1/support/tickets` now validates that a supplied `orderId` belongs to the authenticated customer and prevents duplicate rapid submissions via `idempotencyKey`.
4. **Support Attachments & Categories Metadata:** Added `GET /api/v1/support/categories`, `POST /api/v1/support/attachments`, and authorized `GET /api/v1/support/attachments/:storageKey`.
5. **Notification Pagination, Preferences Fields & FCM Token Persistence:** Added optional `page`/`limit`/`type`/`readStatus` on `GET /api/v1/notifications`, customer preference fields (`push`, `paymentUpdates`, `membershipUpdates`, `announcements` + transactional lock), and `POST`/`DELETE /api/v1/notifications/device-token` with `PlatformDeviceTokenModel`.
6. **Bug Fix in Existing Flutter `CustomerPushNotificationService.fetchNotifications()`:** Fixed response parsing from `raw['notifications']` (non-existent) to `raw['items']`.
