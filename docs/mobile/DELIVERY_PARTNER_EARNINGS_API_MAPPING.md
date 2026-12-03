# BUILDORA 60 — Delivery Partner Phase 11: Earnings & Settlements API Mapping

All endpoints require a valid Delivery Partner Bearer JWT (`DELIVERY_PARTNER_ROLE`), matching `tenantId` (`x-tenant-id`), active non-suspended status, and approved KYC (`APPROVED` / `VERIFIED`). Zero endpoints trust client-supplied balances, rates, or settlement statuses.

---

## 1. Integrated Phase 11 Endpoints (`services/backend/api`)

| Endpoint | Method | Backing Controller / Service | Current Production Behavior |
| :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/earnings/summary` | `GET` | `DeliveryPartnerEarningsController` (`DeliveryPartnerEarningsService`) | Queries `?period=daily\|weekly\|monthly&from=&to=`. Returns `configured: false` + real null balances + live `bankAccount` masked snapshot + explicit capability flags (`walletSupported`, `withdrawalSupported`, `automaticSettlementSupported`, `incentivesSupported`). If Admin/backend populates ledger records later, aggregates real sums (`today`, `week`, `month`, `totalEarned`, `pending`, `available`, `settled`). |
| `/api/v1/delivery-partner/earnings/deliveries` | `GET` | `DeliveryPartnerEarningsController` | Reuses `DeliveryHistoryService` for completed/closed deliveries owned by partner (`?from=&to=&status=&page=&limit=`). Shows `partnerEarning: null` & `financialStatus: 'UNCONFIGURED'` until tariff ledger exists; renders backend components (`base`, `incentive`, `bonus`, `deduction`, `net`) only when present. |
| `/api/v1/delivery-partner/earnings/wallet` | `GET` | `DeliveryPartnerEarningsController` | Queries `?page=&limit=&from=&to=&type=`. Returns `supported: false`, `unavailableReason`, and empty `transactions: []` until a Delivery Partner Wallet is provisioned. Does NOT read Customer Wallet (`platform_wallet_txns`). |
| `/api/v1/delivery-partner/earnings/settlements` | `GET` | `DeliveryPartnerEarningsController` | Queries `?status=&search=&from=&to=&page=&limit=`. Returns `supported: false` / empty list (`items: []`) without fabricating UTRs or batches. |
| `/api/v1/delivery-partner/earnings/settlements/:id` | `GET` | `DeliveryPartnerEarningsController` | Enforces partner ownership (`403` cross-partner / `404` when unavailable). |
| `/api/v1/delivery-partner/earnings/transactions` | `GET` | `DeliveryPartnerEarningsController` | Unified immutable transaction ledger (`?type=&from=&to=&page=&limit=`). Read-only; returns empty list with capability notice while unconfigured. |
| `/api/v1/delivery-partner/earnings/incentives` | `GET` | `DeliveryPartnerEarningsController` | Returns `supported: false`, `activeCampaigns: []`, `completedIncentives: []`, `unavailableReason` without invented targets or rewards. |
| `/api/v1/delivery-partner/kyc/status` | `GET` | Existing `DeliveryPartnerKycController` | Authoritative source for masked bank account (`bankDetails`) & `BANK_PROOF` KYC verification status. |
| `/api/v1/delivery-partner/onboarding` | `PUT` | Existing `DeliveryPartnerKycController` | Allows updating bank details ONLY while `canPartnerEditKyc(partner) === true` (before KYC approval). |

---

## 2. Proposed Endpoints Requiring Backend Financial Engine Approval (Not Implemented Yet)

| Proposed Endpoint | Method | Purpose | Blocking Prerequisite |
| :--- | :--- | :--- | :--- |
| `/api/v1/delivery-partner/earnings/withdraw` | `POST` | Request partner payout with idempotency key & min/max limits | Requires Partner Wallet, payout tariff, RazorpayX / bank rail integration |
| `/api/v1/delivery-partner/bank-account/update-request` | `POST` | Post-KYC OTP-verified bank account change request with Admin approval | Requires OTP bank verification flow & Admin Partner Bank review API |
| `/api/v1/company-admin/delivery-partners/finance/*` | `GET`/`POST`/`PATCH` | Admin tariff config, ledger adjustment, partner settlement batch generation & UTR payout | Requires Admin Portal UI + `DeliveryEarningLedgerModel` |
| `/api/v1/payments/webhooks/razorpay-payouts` | `POST` | Webhook reconciliation (`payout.processed`, `payout.failed`, `payout.reversed`) | Requires RazorpayX credentials & webhook signature validation |
