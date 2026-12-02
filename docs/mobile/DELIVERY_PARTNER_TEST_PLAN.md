# BUILDORA 60 – Delivery Partner Comprehensive Test Plan

> **Zero Mock-Success Rule:** Never claim end-to-end integration passes using mocked order statuses. Every backend transition and cross-portal sync must execute against the real NestJS API and MongoDB database.

---

## 1. Phase-by-Phase Test Layers

| Test Category | Tooling | Scope & Pass Criteria |
| :--- | :--- | :--- |
| **Flutter Unit Tests** | `flutter_test`, `mocktail` | Models (`fromJson`/`toJson` edge cases, missing coordinates/weights), formatters, vehicle suitability validators, state machine guard helpers. |
| **Riverpod Provider Tests** | `ProviderContainer`, `mocktail` | Auth session restoration/refresh/expiry, Availability offline-block handling (`409`), Task queue add/remove on Socket events, Active Delivery stage transitions. |
| **Widget Tests** | `flutter_test` | Onboarding/KYC upload forms, Online/Offline switch lock feedback, Pickup item checklist, 4-digit OTP `pinput` + POD validation, History filters, Empty/Error states, `>= 48dp` touch targets & reduced motion. |
| **HTTP Client / Auth Refresh Tests** | `http_mock_adapter`, `Dio` | `x-tenant-id` header injection, `401` single-flight refresh via `QueuedInterceptorsWrapper` + retry, clean session wipe on expired refresh token. |
| **Backend NestJS Integration Tests** | `tsx` scripts + `NestFactory` + MongoDB (`tools/scripts/test-delivery-partner-*.ts`) | Auth OTP/JWT, KYC lifecycle, atomic accept lock (concurrent riders -> one `200`, one `409`), vehicle weight validation, pickup/transit ownership enforcement, mandatory OTP check, earning ledger accrual. |
| **Security & Permission Tests** | `tsx` + Flutter | Cross-partner accept/deliver `403`, Vendor token blocked on `/delivery/*` `403`, Delivery Partner blocked on `/company-admin/*` & `/vendor/*` `403`, customer PII/payment masking, revoked GPS permission UI & background stop on Offline. |
| **Device / Network / Lifecycle Tests** | Android Emulator / Physical Low-End Android (`2GB–4GB RAM`) & iOS Simulator | Airplane-mode / timeout recovery during Pickup & Deliver (`idempotency-key`), app background/killed resume to Active Delivery, FCM push wakeup, GPS drain check over 30-min active route. |

---

## 2. Critical 18-Step End-to-End Integration Scenario (Live Backend Verification)

Executed before Phase 14 sign-off across Customer API, Vendor API, Delivery Partner API/App, Admin API, and MongoDB:

1. Customer places an order (`POST /orders`) with site address, coordinates, and `unloadingOptions`.
2. Vendor accepts order (`POST /vendor/orders/:id/accept`) → verify `VENDOR_ACCEPTED` & resolved `pickupWarehouseId`.
3. Vendor starts preparing & packs items (`totalWeightKg = 150 kg`, `packageCount = 3`) → verify `PREPARING` / `PACKING_IN_PROGRESS`.
4. Vendor marks `READY_FOR_PICKUP` (`POST /vendor/orders/:id/ready-for-pickup`) → verify `ShipmentRecord` created with 4-digit `deliveryOtp` and `eligiblePartnerIds` matching vehicle capacity (`>= 150 kg`; 2-Wheeler `25 kg` rider excluded!).
5. Backend selects eligible online Delivery Partner and emits `delivery.request.created`.
6. Delivery Partner A receives request; Delivery Partner B also attempts `POST /accept` simultaneously → Partner A gets `200`, Partner B gets `409 Conflict` & Socket `delivery.request.claimed` removes card.
7. Partner A views actual Vendor pickup warehouse address (`VendorWarehouse`) & coordinates, navigates, marks `arrive-pickup`.
8. Partner A verifies order items/packages (tests missing-item support report path separately) and confirms `POST /pickup`.
9. Backend updates `ShipmentRecord` & `VendorOrder` → `PICKED_UP`; Customer `GET /orders/:id/track` shows `PICKED_UP` / `DISPATCHED`; Vendor & Admin show synchronized `PICKED_UP`.
10. Partner A triggers `POST /out-for-delivery` + throttled `POST /location` GPS ping → Customer sees live `OUT_FOR_DELIVERY` & authorized rider location; unrelated customers receive no location events.
11. Partner A attempts `POST /deliver` with wrong OTP (`0000`) → `400 BadRequest` rejected cleanly.
12. Partner A captures POD photo (`POST /pod-upload`), enters customer's real 4-digit `deliveryOtp` + recipient name, submits `POST /deliver`.
13. Backend verifies OTP, marks `ShipmentRecord` & `VendorOrder` & Master `Order` → `DELIVERED`, generates GST invoice.
14. Customer `GET /orders/:id/track` immediately shows `DELIVERED` + `proofOfDeliveryUrl`.
15. Vendor `GET /vendor/orders` immediately shows `DELIVERED`.
16. Admin `GET /company-admin/delivery/overview` & `/orders` immediately show `DELIVERED`.
17. Partner A `GET /delivery/assignments/history` lists the completed trip cleanly.
18. Partner A `GET /delivery-partner/earnings/summary` reflects the exact backend-configured trip payout without client calculation.

