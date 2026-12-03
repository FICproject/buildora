# VENDOR ORDER TEST PLAN — BUILDORA 60 MOBILE APP (PHASE 9)

## 1. Automated Verification Coverage

1. **`test/features/orders/order_validators_and_models_test.dart`**:
   - JSON parsing for `VendorOrderModel`, `OrderSummaryCounts`, `OrderItemModel`, `OrderPickupLocation`, `OrderDeliveryAddress`, `OrderDeliveryPartner`, `OrderTimelineEntry`, `OrderStatusHistoryEntry`.
   - Business rules (`OrderValidators`): `canAccept` (blocks `PENDING/FAILED/CANCELLED` online payment, blocks `INSUFFICIENT`/`UNAVAILABLE` stock, blocks terminal or already-accepted orders), `canReject` (blocks post-pickup and terminal states, enforces min 3-char reason).
   - Multi-vendor calculation separation: verifies vendor `totalAmount` vs `parentOrderTotal` flag.
2. **`test/features/orders/order_repository_and_controllers_test.dart`**:
   - Security: `RemoteOrderRepository` verifies `Idempotency-Key` headers on `acceptOrder` and `rejectOrder`.
   - `OrderListController`: verifies KPI counts, status filtering (`NEW`, `ACCEPTED`, `PREPARING`, `REJECTED`, `CANCELLED`), payment filtering, search, pagination, and Socket.IO `order.created`, `order.status.updated`, `payment.status.updated` live deduplicated updates.
   - `OrderDetailController`: verifies load, concurrent double-accept lock (`isMutating`), reject validation & refresh, cancellation blocking accept/reject actions.
3. **`test/features/orders/order_screens_widget_test.dart`**:
   - `VendorOrdersScreen`: KPI grid counts & tap-to-filter navigation, search bar, payment/status filters, multi-vendor order card badges, tap to open details.
   - `VendorOrderDetailScreen`: Sections A–E (Order Info, Customer Delivery Address & instructions, Vendor-scoped Products + Tax/Pricing breakdown distinguishing parent order total, Live Stock Reservation status, Assigned Dispatch Location, Delivery Assignment status, Vertical Status Timeline), Accept Order confirmation dialog, and Reject Order reason sheet.
   - Strict Phase 9 scope check: zero Preparation/Picking/Ready-for-Pickup/Handover/Settlement buttons rendered.
4. **Backend (`services/backend/api`) & Regression**:
   - `npx tsc --noEmit` exit `0`, plus `dart format .`, `flutter analyze`, and full `flutter test` across Phases 1–9.
