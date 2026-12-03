# VENDOR ORDER ACCEPTANCE RULES — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts` (`vendorAcceptOrder`)
> - `apps/vendor-web/src/pages/orders/OrderDetailsDrawer.tsx`

---

## 1. Preconditions Enforced Server & Client-Side

1. **Account Status**: `assertOperationalVendor(vendor)` — only active `APPROVED` vendors can accept orders.
2. **Ownership**: `vo.vendorId === vendor.id` and tenant ID match.
3. **Eligible Status**: Current raw status must be in `['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED']` and `stockReservationConfirmed` must be false. Cancelled, Rejected, or already-Accepted orders cannot be accepted.
4. **Payment Gate**:
   - `COD` orders can be accepted while `paymentStatus == 'PENDING'`.
   - Online payment orders (`RAZORPAY`, `WALLET`, `UPI`, etc.) are **blocked** from acceptance if `paymentStatus` is `PENDING`, `FAILED`, or `CANCELLED`.
5. **Live Stock Gate**:
   - Every item's `stockReservationStatus` must not be `INSUFFICIENT` or `UNAVAILABLE` (`FulfilmentLifecycleService` verifies live `availableUnreserved >= qty` or existing valid checkout reservation).
   - On success, atomically sets `status = 'VENDOR_ACCEPTED'`, `stockReservationConfirmed = true`, snapshots `pickupWarehouseId`, `pickupWarehouseName`, and `pickupAddressSnapshot`, recomputes the parent master order status, emits `order.status.updated` / `inventory.updated`, and dispatches Customer & Vendor notifications.
6. **Idempotency**: Flutter sends a unique `Idempotency-Key` header per confirmation dialog and prevents double-taps (`isMutating`).
