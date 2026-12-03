# BUILDORA 60 Vendor Mobile App — Financial API & Realtime Mapping (Phase 11)

## 1. REST Endpoints Used

| Capability | Method & Endpoint | Controller Handler | Auth / Security | Notes |
| :--- | :--- | :--- | :--- | :--- |
| Financial Summary, Order Ledger & Refund Adjustments | `GET /vendor/settlements/summary` | `VendorController.getSettlementsSummary` | Strict vendor JWT + `assertOperationalVendor` | Supports `?period=all|today|7d|month|custom&dateFrom=&dateTo=`. Returns masked bank details (`accountNumberMasked`), zero raw encrypted numbers. |
| Settlement History Feed | `GET /vendor/settlements` | `VendorController.getSettlements` | Strict vendor JWT + `assertOperationalVendor` | Supports `?status=&search=&dateFrom=&dateTo=&page=&limit=`. Returns vendor-scoped `data` + pagination metadata. |
| Settlement Detail | `GET /vendor/settlements/:id` | `VendorController.getSettlementById` | Strict vendor JWT + `assertOperationalVendor` + vendor ownership check | Returns full breakdown, UTR/reference, payment mode, masked destination bank, failure/reversal reason if any. |
| Request Settlement Payout | `POST /vendor/settlements/request-payout` | `VendorController.requestSettlementPayout` | Strict vendor JWT + `assertOperationalVendor` + Verified Bank + `Idempotency-Key` | Server computes authoritative eligible balance; rejects requests exceeding available balance or duplicate idempotent submissions. |
| Register / Update Bank Details | `PUT /vendor/profile/bank` | `VendorController.updateVendorBankDetails` | Strict vendor JWT | Encrypts account number at rest, masks response (`accountNumberMasked`), resets verification to `PENDING` on change. |

## 2. Socket.IO Events (`/realtime`)

- `settlement.status.updated`: Emitted on vendor payout request, Admin batch generation, Admin mark-paid, or failure/reversal updates.
- `payment.status.updated`: Emitted when Razorpay payment verification or refund updates occur.
- `order.status.updated`: Emitted on delivery completion (`ensureDeliveredFinancials`) or cancellation/rejection refund triggers.
- `vendor.document.reviewed`: Emitted when Company Admin verifies or rejects bank account details (`bankVerificationStatus`).
- **Rule**: Socket events only trigger an authoritative REST refresh (`GET /vendor/settlements/summary` + `GET /vendor/settlements`); the mobile client never computes or mutates confirmed balances from socket payloads alone.
