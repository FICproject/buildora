# VENDOR ORDER PAYMENT MAPPING — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` (`enrichVendorOrder`)
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`

---

## 1. Payment Method, Status & Visibility Rules

| Field | Values Observed in Backend | Meaning in Vendor App |
| --- | --- | --- |
| `paymentMethod` | `COD`, `RAZORPAY`, `ONLINE`, `UPI`, `CARD`, `NETBANKING`, `WALLET` | How customer is paying BUILDORA 60 |
| `paymentStatus` | `PENDING`, `AUTHORIZED`, `PAID` / `CAPTURED`, `FAILED`, `CANCELLED`, `REFUNDED`, `PARTIALLY_REFUNDED`, `REFUND_INITIATED` | Customer payment state |
| `refundStatus` | `REFUND_INITIATED`, `REFUNDED`, `PARTIALLY_REFUNDED`, null | Refund status for rejected/cancelled prepaid orders |

---

## 2. Safeguards

1. **Acceptance Lock**: Non-COD orders with `paymentStatus` in `['PENDING', 'FAILED', 'CANCELLED']` are locked against vendor acceptance both in `VendorController` (`BadRequestException`) and Flutter UI.
2. **Credential Safety**: Razorpay keys, gateway tokens, signatures, and settlement ledgers are never exposed or mutated in Phase 9.
3. **Customer Payment vs Settlement Separation**: Displays customer order payment status clearly as informational context; vendor payout settlements remain separate (Phase 11).
