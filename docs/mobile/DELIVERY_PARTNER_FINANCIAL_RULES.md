# BUILDORA 60 — Delivery Partner Phase 11: Financial Rules & Integrity Controls

## 1. Strict Domain Isolation Rules

1. **Zero Wallet Cross-Contamination:**
   - Customer Wallet (`PlatformWalletTxnModel`, `/api/v1/wallet/*`, `customerId`) belongs strictly to Customers.
   - Vendor Settlements (`PlatformSettlementModel`, `vendorSettlements`, `vendorId`) belong strictly to Vendors.
   - Delivery Partner financials (`delivery-partner/earnings/*`) MUST NEVER read, aggregate, credit, debit, or display Customer wallet or Vendor settlement rows.
2. **Fleet Partner Quote Fields (`baseCharge`, `perKmCharge`) Are NOT Partner Earnings:**
   - `CompanyDeliveryPartnerRecord` contains `baseCharge: 199` and `perKmCharge: 18` defaults on fleet records. These are Admin fleet configuration values and NOT an audited individual delivery partner payout contract; therefore, Phase 11 does NOT multiply or fabricate per-delivery payouts from those fields.

---

## 2. Authoritative Balance Definitions (Backend Single Source of Truth)

| Metric | Definition | Withdrawable / Editable from Mobile? |
| :--- | :--- | :--- |
| **Earned Amount (Period / Total)** | Sum of confirmed backend net earnings (base + incentives + bonuses - deductions/reversals) across closed eligible deliveries | Read-only (backend computed) |
| **Pending Earnings** | Earnings accrued on recently delivered/disputed orders not yet cleared into withdrawable/settled balance | Never withdrawable |
| **Available Balance** | Cleared partner funds eligible for payout/settlement once backend payout system is enabled | Read-only from Flutter |
| **Total Settled Amount** | Sum of payouts whose backend settlement status is `COMPLETED` / `PAID` | Read-only |

---

## 3. Security & Financial Integrity Enforcement

- **Auth & Ownership:** Every earnings, delivery payout, settlement, wallet, bank, and transaction query passes `requireDeliveryPartner()`, validates tenant matching (`partner.tenantId === actor.tenantId`), enforces non-suspended approved access, and filters strictly by `partnerId`. Cross-partner queries return `403 Forbidden`.
- **Masking:** Bank account numbers in API responses and UI are ALWAYS masked (`accountNumberMasked`, showing only last 4 digits). Full encrypted ciphertexts (`accountNumberEncrypted`) and payout gateway secrets are never returned to mobile clients.
- **No Client Financial Authority:** Zero arithmetic in Flutter computes commissions, TDS, incentives, or balances. Socket.IO events never mutate balances locally; they trigger an authoritative `GET` refresh from NestJS.
- **Idempotency & Immutability:** Financial transaction & settlement history endpoints are strictly read-only (`GET` only); partners cannot edit, delete, or self-approve adjustments, incentives, or payouts.
