# BUILDORA 60 Vendor Mobile App — Fulfilment Test Report (Phase 10)

## 1. Mandatory Scenario Coverage

| # | Scenario | Verification Method | Result |
| :- | :--- | :--- | :--- |
| 1 | Vendor accepts an eligible order | `order_validators_and_models_test.dart`, `order_repository_and_controllers_test.dart`, `verify_phase10_backend.ts` | Passed |
| 2 | Vendor rejects an order when permitted | `order_repository_and_controllers_test.dart`, `verify_phase10_backend.ts` | Passed |
| 3 | Vendor starts preparation (`PREPARING`) | `order_fulfilment_workflow_test.dart`, `verify_phase10_backend.ts` | Passed |
| 4 | Vendor completes picking & packing (`PICKING_IN_PROGRESS`, `PACKED`) | `order_fulfilment_workflow_test.dart`, `verify_phase10_backend.ts` | Passed |
| 5 | Vendor marks Ready for Pickup (`READY_FOR_PICKUP`) | `order_fulfilment_workflow_test.dart`, `verify_phase10_backend.ts` | Passed |
| 6 | Invalid status transitions blocked | `order_fulfilment_workflow_test.dart`, `verify_phase10_backend.ts` (`BadRequestException` on unaccepted `NEW` picking & ready-for-pickup) | Passed |
| 7 | Cross-vendor access isolation | `verify_phase10_backend.ts` (`ForbiddenException` when Vendor B attempts Vendor A order) | Passed |
| 8 | Inventory not deducted twice | `verify_phase10_backend.ts` (`stockReservedOnly`, repeated `releaseVendorOrderSplitStock` keeps `reservedStock == 0`) | Passed |
| 9 | Warehouse stock mapping & historical address preservation | `verify_phase10_backend.ts` (editing warehouse address after creation preserves `pickupLocation.address` on existing order) | Passed |
| 10 | Customer cancellation synchronized | `order_fulfilment_workflow_test.dart` (`CANCELLED` disables preparation/pickup transitions) & Socket.IO listener refresh | Passed |
| 11 | Multi-vendor fulfilments remain independent | `verify_phase10_backend.ts` (`PARTIALLY_ACCEPTED`, parent waits for Vendor B before `READY_FOR_DISPATCH`) & `order_screens_widget_test.dart` | Passed |
| 12 | Socket.IO updates and API fallback | `order_repository_and_controllers_test.dart` + `OrderListController` / `OrderDetailController` realtime refresh streams | Passed |
| 13 | Network failure / duplicate action prevention | `order_fulfilment_workflow_test.dart` (`Idempotency-Key` headers on `/start-preparing`, `/picking`, `/packing`, `/ready-for-pickup`) & `OrderDetailController` mutex | Passed |
| 14 | Delivery Partner eligibility triggered only by backend on Ready for Pickup | `VendorController.markOrderReadyForPickup` + `VendorFulfilmentScreen` / `VendorOrderDetailScreen` read-only partner badge | Passed |
| 15 | Vendor cannot mark Picked Up or Delivered | `order_fulfilment_workflow_test.dart` (asserts `Mark Picked Up` and `Mark Delivered` absent) & backend `/handover` `ForbiddenException` | Passed |

---

## 2. Executed Commands & Observed Outcomes

- **Flutter Formatting**:
  - `dart format .` -> `Formatted 172 files (0 changed) in 1.66 seconds.`
- **Flutter Static Analysis**:
  - `flutter analyze` -> `No issues found! (ran in 17.7s)`
- **Phase 9 + Phase 10 Order Test Suite**:
  - `flutter test test/features/orders --reporter expanded` -> `00:09 +11: All tests passed!`
- **Full Flutter Regression + Phase 10 Suite**:
  - `flutter test` -> `01:03 +134: All tests passed!` (130 Phases 1–9 tests + 4 Phase 10 tests = 134 passing, 0 skipped/failed)
- **Backend Phase 10 Integration Script (`tsx`)**:
  - `npx tsx ".../scratch/verify_phase10_backend.ts"` -> `PHASE10_BACKEND_VERIFICATION_PASSED` (exit code 0)
- **Backend TypeScript Typecheck (`npx tsc --noEmit`)**:
  - Zero errors in modified Phase 10 files (`vendor.controller.ts`, `fulfilment-lifecycle.service.ts`, `order-sync.service.ts`). Note: `npx tsc --noEmit` reported 5 pre-existing unrelated `SupportTicket` property errors in `src/modules/delivery/services/delivery-history.service.ts` (`TS2339`).

---

## 3. Bugs Discovered & Fixed During Verification

1. **`vendorConfirmPicking` rejected `'PREPARING'` orders**: When a vendor transitioned an order via `Start Preparing` (`PREPARING`) and then submitted material picking (`POST /vendor/orders/:id/picking`), `FulfilmentLifecycleService.vendorConfirmPicking` threw `BadRequestException: Picking is only valid after acceptance (current status: PREPARING)` while also erroneously allowing unaccepted `'NEW'` orders. Fixed by allowing `['VENDOR_ACCEPTED', 'ACCEPTED', 'PREPARING', 'PICKING_IN_PROGRESS', 'PROCESSING']` and removing `'NEW'`.
2. **Historical pickup address snapshot overwritten on live warehouse edits**: `resolveVendorOrderPickupContext` recalculated pickup addresses from mutable `vendorWarehouses` entries even when `pickupAddressSnapshot` was already stored, and `OrderSyncService.splitAndCreateVendorOrders` did not snapshot pickup addresses at creation. Fixed both so historical pickup addresses on created orders remain immutable when warehouse addresses are edited later.
3. **Missing `assertOperationalVendor`, `Idempotency-Key`, and `sort` on Phase 10 endpoints**: Hardened `startPreparingOrder`, `getOrderPackingSlip`, `confirmOrderPicking`, `confirmOrderPacking`, and `markOrderReadyForPickup` in `VendorController` with operational status checks, idempotency replay caching, enriched responses, and `sort=newest|oldest` on `GET /vendor/orders`.
