# BUILDORA 60 — Customer Mobile App End-to-End Test Plan (Phase 16)

> **Date:** 2026-12-02

---

## 1. Business Workflows Covered

### Workflow A — Customer Registration / OTP Login to COD Purchase
1. Launch app (`SplashScreen` → Onboarding persisted).
2. Request OTP (`POST /api/v1/auth/request-otp`) and verify OTP (`POST /api/v1/auth/verify-otp`).
3. Store `accessToken` and `refreshToken` strictly in `SecureStorageService`.
4. Browse categories/search → add item to wishlist/cart (`POST /api/v1/cart/items`).
5. Validate checkout (`POST /api/v1/checkout/validate`) with saved serviceability address.
6. Place COD order (`POST /api/v1/orders`) with `idempotencyKey`.
7. Verify order renders under `OrdersScreen` / `OrderDetailsScreen`.
- **Automated Evidence:** `phase3_auth_test.dart`, `phase8_cart_wishlist_test.dart`, `phase9_address_checkout_test.dart`, `phase16_e2e_integration_security_test.dart` (`Workflow A & F`).

### Workflow B & C — Multi-Vendor Order, Vendor Fulfilment & Delivery Partner Lifecycle
1. Customer places an order spanning multiple vendors (`vendorSplits`).
2. `OrderDetailsController` displays separate per-vendor statuses (`DELIVERED` vs `PREPARING`) and vendor pickup hub metadata.
3. Vendor updates fulfilment (`order.ready_for_pickup` / `order.status.updated`).
4. `SocketIoOrderClient` receives customer-scoped Socket.IO events (`customer:<id>`), filters `customerId` ownership, and triggers `OrderDetailsController.load(silent: true)` & `CustomerOrdersNotifier.refreshSilently()`.
5. Delivery partner completes dropoff and records Proof of Delivery (`deliveredAt`, `recipientName`).
- **Automated Evidence:** `phase12_orders_tracking_test.dart`, `phase16_e2e_integration_security_test.dart` (`Workflows B & C`).

### Workflow D — Payment Failure, Pending State & Recovery
1. Backend creates Razorpay order (`POST /api/v1/payments/razorpay/order`) with server-calculated `payableAmount`.
2. Simulated Razorpay failure/cancellation invokes `POST /api/v1/payments/razorpay/fail` without creating duplicate orders.
3. Retry reuses existing `buildoraOrderId`.
4. Backend webhook (`POST /api/v1/payments/razorpay/webhook`) validates HMAC-SHA256 over `req.rawBody` via `timingSafeHexEqual` and deduplicates repeated webhook `x-razorpay-event-id` via `processedWebhookEvents`.
- **Automated Evidence:** `phase10_razorpay_payments_test.dart` + backend audit of `services/backend/api/src/modules/payments/controllers/payments.controller.ts`.

### Workflow E — Membership Purchase & Activation
1. Customer views plans (`GET /api/v1/membership/plans`) and benefits (`GET /api/v1/membership/benefits`).
2. Creates Razorpay order (`POST /api/v1/membership/purchase/create-order`).
3. Verifies payment (`POST /api/v1/membership/purchase/verify`) — frontend never unlocks tiers locally.
4. `MembershipNotifier` listens to `membership.updated` Socket.IO event and refreshes active tier/expiry.
- **Automated Evidence:** `phase13_membership_deals_launches_test.dart`, `phase16_e2e_integration_security_test.dart` (`Workflow E`).

### Workflow F — Order Support Request & Updates
1. From `OrderDetailsScreen` or `OrderTrackingScreen`, customer opens Support Ticket Creation pre-filled with `orderId` and `category`.
2. Submits ticket with `idempotency-key` (`POST /api/v1/support/tickets`).
3. Views ticket under `/support/tickets` and receives updates upon `notification.created` (`type: SUPPORT`).
- **Automated Evidence:** `phase14_notifications_support_test.dart`, `phase16_e2e_integration_security_test.dart` (`Workflow A & F`).

---

## 2. Live Ecosystem Matrix (Staging/Device Execution Required Before Store Release)
| Integration Target | Automated Mocked Verification | Live Runtime Status |
|---|---|---|
| NestJS API (`dist/main.js`) | Compiled & typechecked (`tsc`) | Requires live server + `MONGODB_URI` run |
| Razorpay Live / Test Gateway SDK | `RazorpayPaymentService` mock callbacks | Requires physical Android device + live `rzp_test_`/`rzp_live_` keys |
| Firebase Cloud Messaging | `FcmGateway` mocked & guarded (`FIREBASE_CONFIGURED=false`) | Pending `google-services.json`, `GoogleService-Info.plist`, & `firebase-admin` |
| Redis / BullMQ | Audited `package.json` | Not installed/configured in `services/backend/api` |
| Physical Android Device / Emulator | `flutter devices` detected Chrome/Edge only | Pending USB Android device / AVD runner |
