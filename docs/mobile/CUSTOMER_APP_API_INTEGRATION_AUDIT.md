# BUILDORA 60 — Customer Mobile App API Integration Audit (Phase 16)

> **Audit Date:** 2026-12-02  
> **Client Config:** `lib/core/api/api_endpoints.dart` + `lib/core/network/dio_client.dart`  
> **Backend API:** `services/backend/api/src/` (`@buildora/backend-api`)

---

## 1. Cross-Check of Verified Endpoint Alignment

| Domain | App Endpoint(s) | Backend Controller | Audit Result |
|---|---|---|---|
| **Auth** | `/auth/request-otp`, `/auth/verify-otp`, `/auth/refresh`, `/auth/session`, `/auth/logout` | `AuthController` | Aligned (`token`/`refreshToken`/`user` schema verified) |
| **Profile & Phone Change** | `/customer/profile`, `/customer/profile/avatar`, `/customer/phone-change/*` | `CustomerController` | Aligned (`PUT/PATCH/GET`, duplicate-email 409, magic-byte avatar validation, dual-OTP session audit) |
| **Addresses & Wishlist** | `/customer/addresses*`, `/customer/wishlist*` | `CustomerController` | Aligned (PIN regex, ownership enforced) |
| **Catalogue & Search** | `/taxonomy`, `/navigation`, `/categories*`, `/brands`, `/filters`, `/products*`, `/search` | `CatalogueController`, `ProductsController` | Aligned (active/approved product visibility server-filtered) |
| **Cart & Checkout** | `/cart*`, `/coupons/validate`, `/serviceability/*`, `/checkout/validate` | `CartController`, `CheckoutController` | Aligned (server pricing & stock revalidation) |
| **Payments** | `/payments/razorpay/config`, `/order`, `/verify`, `/fail`, `/reconcile/:orderId`, `/order/:orderId`, `/refund/:orderId` | `PaymentsController` | Aligned (HMAC verification + webhook idempotency) |
| **Wallet** | `/wallet`, `/wallet/transactions*`, `/wallet/eligibility`, `/wallet/topup/*` | `WalletController` | Aligned |
| **Orders & Tracking** | `/orders*`, `/orders/:id/track`, `/details`, `/invoices*`, `/cancel*`, `/refunds`, `/returns`, `/return`, `/report-issue` | `OrdersController` | Aligned (parent order + `vendorSplits` + `shipments` + PDF invoice download) |
| **Membership, Deals & New Launches** | `/membership/*`, `/deals*`, `/offers/validate`, `/new-launches*` | `MembershipController`, `PromotionsController`, `CatalogueController` | Aligned |
| **Notifications & Support** | `/notifications*`, `/support/categories`, `/support/tickets*`, `/support/attachments*`, `/faqs`, `/knowledge-hub*`, `/contact`, `/config/store` | `NotificationsController`, `SupportController`, `ContentController` | Aligned |

---

## 2. Issues Found & Fixed During Phase 16 Audit
- **Socket.IO Customer Event Coverage:** Backend emits `membership.updated`, `order.ready_for_pickup`, and `delivery.partner.assigned` to customer rooms, which `SocketIoOrderClient._subscribedEvents` and `MembershipNotifier` / `CustomerOrdersNotifier` now subscribe to and handle cleanly.
- **No Contract Drift Remaining:** All DTO parsers (`OrderModels`, `CartModels`, `MembershipModels`, `NotificationModels`, `SupportModels`, `ProfileRepository`) align with backend NestJS response shapes.
