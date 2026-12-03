# BUILDORA 60 — Delivery Partner Phase 11: Earnings & Settlements Architecture

## 1. Mandatory Pre-Implementation Audit Findings

An exhaustive audit of `services/backend/api`, `apps/company-admin-web`, `mobile/delivery-app`, and existing `docs/mobile/` documents established the exact state of Delivery Partner financials in BUILDORA 60:

### A. Verified Existing Capabilities
1. **Partner Bank Account Registration & Encryption (`DeliveryPartnerKycController` / `delivery-partner-kyc.util.ts`):**
   - `DeliveryPartnerProfileRecord.bankDetails` stores `accountHolderName`, `bankName`, `accountNumberEncrypted` (`vendorSecurityService.encryptSensitive`), `accountNumberMasked` (`maskBankAccount`), `ifsc`, and `accountType` (`SAVINGS | CURRENT`).
   - Validation uses shared `@buildora/validation` (`validateBankAccount`, `validateIFSC`, `validateBankName`).
   - Uploaded proof (`BANK_PROOF` — Cancelled Cheque / Bank Passbook Copy) undergoes versioned storage and Company Admin review (`PATCH /api/v1/company-admin/delivery-partners/:id/kyc/:docId`).
   - Once KYC is approved (`kycStatus === 'APPROVED'`), `canPartnerEditKyc()` locks self-service bank edits (`409 Conflict`).
2. **Existing Dashboard Financial Contract (`DeliveryPartnerDashboardController`):**
   - `GET /api/v1/delivery-partner/dashboard` returns `earnings: { configured: false, currency: 'INR', todayEarnings: null, weeklyEarnings: null, availableBalance: null, settlementStatus: null, unavailableReason: 'Earnings & settlement ledger will be enabled in Phase 11.' }`.
3. **Existing Phase 10 Delivery History Contract (`DeliveryHistoryService`):**
   - `GET /api/v1/delivery/assignments/history` & `/:id` return `metrics: { distanceKm: null, estimatedMinutes: null, partnerEarning: null, partnerEarningConfigured: false, unavailableReason: '...' }`.
4. **Fleet Partner Quote Fields (`CompanyDeliveryPartnerModel`):**
   - `companyAdminDataService.deliveryPartners` stores `baseCharge` and `perKmCharge` for Admin fleet records (populated with `199` and `18` defaults on rider KYC approval). Audit confirmed these are Admin fleet/dispatch defaults, **not** an active individual rider payout formula, incentive schedule, or commission rule.

### B. Audited Missing Backend Capabilities (Do Not Fabricate)
| Financial Capability | Current Backend Status | Handling in Phase 11 |
| :--- | :--- | :--- |
| Delivery Partner Earning Ledger (`DeliveryEarningLedgerModel`) | **Missing** (no collection or accrual hook in `fulfilmentLifecycleService.confirmSiteDelivery`) | Backend exposes `configured: false` + honest reason; renders real values only if ledger entries exist. No client-side calculation. |
| Delivery Partner Wallet (`delivery_partner_wallet_txns`) | **Missing** (`PlatformWalletTxnModel` is Customer-only `customerId`) | Documented for approval; strictly isolated from Customer & Vendor wallets (`walletSupported: false`). |
| Delivery Partner Settlements (`delivery_partner_settlements`) | **Missing** (`PlatformSettlementModel` in `FinanceReportsPage.tsx` is Vendor-only `vendorId`) | Settlement history UI integrates with `GET /api/v1/delivery-partner/earnings/settlements`, showing empty/unconfigured guidance without fake batches. |
| Manual Withdrawals / Automatic Payouts / RazorpayX | **Missing** (`PaymentsController` handles Customer checkout & refunds only) | `withdrawalSupported: false`, `automaticSettlementSupported: false`; **no fake withdrawal button** rendered. |
| Incentive / Bonus Campaigns Engine | **Missing** | `incentivesSupported: false`; zero invented targets, expiry dates, or bonus amounts. |
| Admin Portal Delivery Finance Controls | **Missing** (`FinanceReportsPage.tsx` manages Vendor settlements only) | Proposed below; no unauthorized self-approval routes added to mobile app. |

---

## 2. Clean Architecture (`mobile/delivery-app/lib/features/earnings`)

```
lib/features/earnings/
 ├── domain/
 │   ├── entities/earnings_entities.dart       # Financial capabilities, overview, delivery earnings, breakdown, wallet, settlements, transactions, incentives, masked bank info
 │   └── repositories/earnings_repository.dart
 ├── data/
 │   ├── models/earnings_models.dart           # Null-safe parser supporting both unconfigured & backend-populated responses
 │   ├── datasources/earnings_remote_datasource.dart
 │   └── repositories/earnings_repository_impl.dart
 └── presentation/
     ├── providers/earnings_providers.dart     # EarningsController, filters, pagination, Socket.IO refresh fallback, logout reset
     ├── widgets/
     │   ├── earnings_overview_section.dart    # Earned / Pending / Available / Settled cards + unconfigured notice
     │   ├── masked_bank_account_card.dart     # Masked bank details + KYC proof badge + KYC deep link when editable
     │   ├── delivery_earning_tile.dart        # Delivery-wise breakdown + link to Phase 10 History Detail
     │   └── capability_notice_card.dart       # Transparent status card for disabled wallet/withdrawal/incentives
     └── screens/
         ├── earnings_dashboard_screen.dart    # Replaces RoutePaths.earnings placeholder
         ├── settlement_history_screen.dart    # Searchable, filterable, paginated settlements (RoutePaths.settlementHistory)
         └── settlement_detail_screen.dart     # Read-only settlement breakdown & failure reason (RoutePaths.settlementDetail)
```

---

## 3. Proposed Backend Schema & Service Additions (For Future Approval)

When approved for production payout enablement, the following Mongoose collections should be added in `services/backend/api` (never mixing Customer or Vendor collections):
1. `delivery_partner_tariff_configs`: tenant-scoped vehicle-type base pay, distance per-km slabs, weight bonus slabs, peak hours, GST/TDS applicability, and settlement schedule.
2. `delivery_partner_earnings` (`DeliveryEarningLedgerModel`): immutable per-`vendorOrderId` financial ledger (`partnerId`, `tenantId`, `shipmentId`, `baseEarning`, `incentive`, `bonus`, `deduction`, `netEarning`, `components[]`, `status: 'PENDING' | 'AVAILABLE' | 'SETTLING' | 'SETTLED' | 'REVERSED'`).
3. `delivery_partner_wallet_txns`: immutable credit/debit/adjustment/reversal entries strictly keyed by `partnerId` and `tenantId`.
4. `delivery_partner_settlements`: Admin-triggered or scheduled payout batches referencing ledger IDs, masked bank snapshot, UTR/RazorpayX payout ID, and failure/reversal reasons.
5. `delivery_partner_incentives`: Admin-configured campaigns & per-partner progress records.
