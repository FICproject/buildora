# BUILDORA 60 — Delivery Partner Phase 11: Settlement & Bank Payout Workflow

## 1. Audited Bank Account Registration & Verification Workflow

Reusing existing Phase 4 implementation (`delivery-partner-kyc.util.ts` & `DeliveryPartnerKycController`):
1. **Registration during Onboarding/KYC (`PUT /api/v1/delivery-partner/onboarding`):**
   - Partner submits `bankDetails`: `accountHolderName`, `bankName`, `accountNumber`, `ifsc`, `accountType` (`SAVINGS | CURRENT`).
   - Backend validates IFSC, account number format (`validateBankAccount`, `validateIFSC`, `validateBankName`), encrypts full account number (`vendorSecurityService.encryptSensitive`), and stores `accountNumberMasked` (only last 4 digits exposed).
   - Partner uploads `BANK_PROOF` (Cancelled Cheque / Bank Passbook Copy) via `POST /api/v1/delivery-partner/kyc/upload`.
2. **Admin Verification (`CompanyAdminDeliveryPartnersController`):**
   - Admin reviews `BANK_PROOF` (`PATCH /api/v1/company-admin/delivery-partners/:id/kyc/:docId`) and approves/rejects overall partner KYC (`PATCH /api/v1/company-admin/delivery-partners/:id/verify`).
   - On rejection, partner receivesSocket event `delivery_partner.kyc.updated` + rejection reason and can re-upload / correct details while `canPartnerEditKyc === true`.
3. **Post-Approval Bank Account Lock:**
   - Once KYC is approved (`APPROVED` / `VERIFIED`), `bankDetails` are locked (`409 Conflict` on self-service edit). Any future change requires an approved support/Admin bank verification workflow.

---

## 2. Settlement & Payout Workflow Audit

| Workflow Question | Audited Findings in BUILDORA 60 |
| :--- | :--- |
| Does a Delivery Partner Settlement collection exist? | **No.** `PlatformSettlementModel` (`platform_settlements`) is Vendor-only (`vendorId`). |
| Does RazorpayX / Partner Bank Transfer / UPI Payout exist? | **No.** `PaymentsController` & `razorpay.util.ts` handle incoming customer checkout payments and refunds only. |
| Does manual Partner withdrawal or automatic scheduled payout exist? | **Neither exists yet.** Therefore Flutter renders no withdrawal CTA and displays an explicit unavailable notice. |
| Supported Settlement States (Future Ready Model) | `PENDING` -> `PROCESSING` -> `COMPLETED` \| `FAILED` \| `REVERSED`. |

---

## 3. Target End-to-End Settlement Flow (When Ledger & Payouts Are Enabled)

1. Delivery reaches `DELIVERED` -> Backend computes verified earning entry in `PENDING` or `AVAILABLE` state (respecting cancellation/dispute hold rules).
2. Scheduled cron or Company Admin Finance triggers settlement batch -> Status becomes `PENDING` / `PROCESSING` and ledger entries lock as `SETTLING`.
3. Payout rail (NEFT/IMPS/RazorpayX) completes -> Settlement transitions to `COMPLETED` with masked destination bank, processed timestamp, and bank/UTR reference.
4. On bank failure (`FAILED`) or bank bounce (`REVERSED`), backend records exact failure reason and reverses/credits back partner available balance atomically — never on client side.
