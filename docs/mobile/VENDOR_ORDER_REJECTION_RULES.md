# VENDOR ORDER REJECTION RULES — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts` (`vendorRejectOrder`)
> - `apps/vendor-web/src/pages/orders/VendorOrdersPage.tsx`

---

## 1. Pre-Pickup Rejection & Restoration Workflow

1. **When Permitted**: Only for pre-pickup statuses (`NEW`, `ORDER_PLACED`, `PAYMENT_VERIFIED`, `VENDOR_ACCEPTED`, `ACCEPTED`, `PREPARING`, `READY_FOR_PICKUP`). Rejected once `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`, `DELIVERED`, `COMPLETED`, `REJECTED`, or `CANCELLED`.
2. **Reason Validation**: Backend requires a trimmed rejection reason of **minimum 3 characters**. Flutter displays standard quick reasons aligned with vendor workflows (`Insufficient stock at dispatch yard`, `Unable to meet delivery window`, `Damaged batch discovered during verification`, `Outside serviceable transport reach`) plus custom text input.
3. **Side Effects Handled Strictly by Backend**:
   - Releases reserved or deducted stock back to product/warehouse balances (`releaseStockForVendorOrder`, guarded idempotently by `stockReleased`).
   - Initiates `refundStatus = 'REFUND_INITIATED'` if online payment was `PAID` (never marks gateway refund settled prematurely).
   - Recomputes parent multi-vendor order state via `recomputeAndBroadcastMasterOrder`.
   - Cancels any active Delivery Partner offers via `deliveryDispatchOfferService.handleOrderCancelled`.
   - Emits `order.status.updated` & dispatches Customer/Vendor/Admin notifications.
4. **Idempotency**: Flutter attaches `Idempotency-Key` header on `POST /vendor/orders/:id/reject` and blocks double submission.
