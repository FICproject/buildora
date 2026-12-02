# BUILDORA 60 — Vendor Mobile App Master Test Plan

> **Phase 0 Deliverable (11/12)** | **Testing Tools**: `flutter_test`, `integration_test`, `mocktail`, `http_mock_adapter`

---

## 1. Test Pyramid & Quality Gates

Every implementation phase must include automated tests, `flutter analyze`, and `flutter test` passing with zero errors before phase sign-off.

| Layer | Scope | Tools | Target Coverage |
|---|---|---|---|
| **Unit Tests** | Validators (`@buildora/validation` parity), JSON model serialization, formatters, stock/tier calculation helpers, Dio interceptors, error mapper | `flutter_test`, `mocktail`, `http_mock_adapter` | 100% on validators, auth interceptors, and state transitions |
| **State / Riverpod Tests** | `AuthNotifier`, `OrdersNotifier`, `ProductsNotifier`, `InventoryNotifier`, `NotificationsNotifier`, `SettlementsNotifier` | `ProviderContainer` + mocked repositories | All happy paths, error states, 401 refresh, deduplication |
| **Widget Tests** | Login (Password/OTP), 5-step Registration, Status Gate screens, Product 5-step Wizard, Order Action Sheets, Inventory Adjust Sheet, KYC Upload Card | `flutter_test` (`WidgetTester`) | All forms, validation errors, disabled/enabled guards, empty/loading/error states |
| **API Contract Tests** | Verify request URLs, headers (`X-Tenant-ID`, `Authorization`, `Idempotency-Key`), multipart fields, and response parsing against NestJS DTOs | `http_mock_adapter` | 100% of endpoints in `VENDOR_APP_API_INTEGRATION.md` |
| **Security & Isolation Tests** | Token storage isolation, PII log redaction, 403 vendor-dispatch guard, account lockout UI, 401 token purge | `flutter_test`, `mocktail` | Mandatory security gate before Phase 17 sign-off |
| **E2E Parity & Cross-App Flow** | Live NestJS + MongoDB Atlas flow across Customer App/Web -> Vendor Mobile App -> Delivery Partner App -> Company Admin | `integration_test` / manual device QA | Full 16-step live verification |

---

## 2. Critical Business Rule & Edge-Case Test Matrix

### A. Authentication, Registration & Security
- Password login with valid email / 10-digit mobile / `+91` mobile -> redirects by `vendor.status` (`APPROVED`/`ACTIVE` -> `/dashboard`, `SUBMITTED`/`UNDER_REVIEW` -> `/application-status`, `RESUBMISSION_REQUIRED`/`REJECTED` -> status/revision, `SUSPENDED` -> `/account-restricted`, `DRAFT` -> `/register`).
- 5 failed logins -> HTTP `429 ACCOUNT_LOCKED` displays unlock via Forgot Password OTP CTA.
- Single-flight `401` refresh: 3 concurrent requests receiving `401` trigger **only 1** `POST /vendor/auth/refresh` call and replay all 3; failed refresh clears `FlutterSecureStorage` and routes to `/login`.
- Validators match `@buildora/validation`: GSTIN (15-char + Mod-36 checksum warning), PAN (4th char entity code), Aadhaar (12 digits starting 2–9, non-repeating), Udyam (`UDYAM-XX-00-0000000`), IFSC (`AAAA0BBBBBB`), Bank Account (9–18 digits), Password (8+ chars, upper, lower, digit, special), File checks (<= 5MB, valid extension/MIME).

### B. Product & Inventory Parity
- Product Wizard enforces: `price <= mrp`, return policy mandatory floor, 1–8 images, required dynamic category attributes from `/vendor/taxonomy/fields/:id`, `Idempotency-Key` sent on create.
- Rejected product edit & resubmit transitions UI feedback cleanly; Active/Inactive toggle restricted appropriately.
- Inventory adjustment blocks `SUBTRACT > stockCount` and blocks `SET < reservedStock`, updating `availableStock = max(0, stockCount - reservedStock)`.

### C. Warehouses & Order Fulfilment
- Primary warehouse cannot be deleted; historical warehouse deletion gracefully surfaces `deactivatedInstead` message.
- Order Accept disabled/blocked when non-COD payment is `PENDING`/`FAILED`/`CANCELLED` or any item has `stockReservationStatus == INSUFFICIENT`.
- Order Reject requires reason >= 3 chars.
- Ready for Pickup requires BOTH confirmation checkboxes checked and an active stocked warehouse selected.
- **Negative Guard**: Verify NO UI control exists for vendor to mark `PICKED_UP`, `DISPATCHED`, `OUT_FOR_DELIVERY`, or `DELIVERED`, or assign drivers directly.

### D. Financial, Invoices, Notifications & Realtime
- Settlement KPIs & payout totals strictly reflect backend `/vendor/settlements/summary` values (zero client-side commission/TDS recalculation).
- GST Invoice A4 PDF downloads via authenticated Bearer request and opens/shares cleanly.
- Socket.IO `/realtime` deduplicates duplicate `order.created` / `order.status.updated` events within TTL window and ignores events from non-matching `tenantId`.

---

## 3. End-to-End Cross-App Verification Scenario

1. Register new vendor (Steps 1–5) -> verify `DRAFT` -> upload KYC docs -> Submit -> verify `ApplicationStatusScreen` (`SUBMITTED`).
2. Approve vendor via Company Admin -> verify Socket.IO `vendor.application.approved` live updates Vendor Mobile App to Dashboard.
3. Add pickup warehouse -> create product (5 steps) -> Approve product via Admin -> verify `APPROVED` + `ACTIVE`.
4. Adjust stock (`ADD` 100 units) -> verify movement ledger entry.
5. Place order from Customer Web/App -> verify `order.created` arrives in Vendor Mobile App (`NEW`).
6. Vendor taps `Accept Order` -> `Start Preparing` -> `Mark Ready for Pickup` (selecting warehouse + 2 checkboxes).
7. Delivery Partner Mobile App picks up & delivers with OTP -> verify Vendor Mobile App updates live to `PICKED_UP` -> `OUT_FOR_DELIVERY` -> `DELIVERED` and GST Tax Invoice PDF becomes downloadable.
8. Verify `/vendor/settlements/summary` updates and `Request Payout` creates `PROCESSING` settlement record.
