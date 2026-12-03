# BUILDORA 60 Vendor Mobile App — Payments & Settlements Architecture (Phase 11)

## 1. Audited End-to-End Financial Flow

1. **Customer Payment Collection (`payments.controller.ts` & `payment-ledger.service.ts`)**:
   - Online orders use Razorpay (`/api/v1/payments/razorpay/create-order` + signature verification + webhooks); wallet-funded orders debit Customer Buildora Cash Wallet (`PlatformWalletTxnModel`); Cash on Delivery (`COD`) orders settle to `PAID` on OTP-verified site delivery (`confirmSiteDelivery` / `syncVendorOrderStatusToCustomer`).
   - Multi-vendor customer checkouts (`dbStore.orders`) split cleanly into vendor-scoped `VendorOrder` records (`vord-<orderNumber>-<vendorId>` via `OrderSyncService.splitAndCreateVendorOrders`).
2. **Vendor Order Financials (`OrderSyncService.splitAndCreateVendorOrders`)**:
   - Computes vendor-specific `subtotal` (taxable sum), `gstTotal`/`gstAmount`, `commissionTotal`/`platformFee` (using `vendor.commissionRate ?? tenantCfg.paymentConfig.platformCommissionPercent`), `netPayout`, and `totalAmount`.
   - Never uses another vendor's items or the multi-vendor parent order total as vendor earnings.
3. **Earning Eligibility Lifecycle**:
   - Orders in pre-delivery states (`NEW`, `VENDOR_ACCEPTED`, `PREPARING`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`) represent pending/unsettled fulfilment value and are **not withdrawable** until delivery.
   - Upon `DELIVERED` / `COMPLETED`, `OrderSyncService.ensureDeliveredFinancials` accrues settlement eligibility and generates GST Tax Invoices (`gstInvoiceService`).
4. **Vendor Wallet & Ledger Status (Audit Finding)**:
   - Audited all modules under `services/backend/api/src`: `PlatformWalletTxnModel` (`wallet.controller.ts`) is strictly Customer Buildora Cash (`customerId`).
   - **No separate `VendorWallet` collection or vendor-wallet transaction service exists in the backend**.
   - Per Phase 11 Section 6, the mobile app does **not** reuse Customer Wallet or invent a client-side wallet collection. Instead, it displays the authoritative backend financial ledgers (`VendorOrder` earnings breakdown + `VendorSettlement` payout batches + `VendorReturn` / cancellation adjustments) and transparently communicates when dedicated vendor wallet ledgers are unavailable (`walletCapability.vendorWalletSupported: false`).
5. **Bank Registration, Admin Verification & Payout Processing**:
   - Vendors submit/update settlement bank details via `PUT /vendor/profile/bank`; account numbers are AES-256-GCM encrypted at rest (`vendorSecurityService.encryptSensitive`) and exposed masked (`maskBankAccount` -> `XXXX...1234`).
   - Any change to account number or IFSC resets `bankDetails.verificationStatus = 'PENDING'` and `isVerified = false`.
   - Company Admin reviews bank details via `PATCH /company-admin/vendors/:id/verify-bank` (`VERIFIED` or `REJECTED` with reason), generates batches (`POST /company-admin/finance/settlements/generate`), and marks payouts paid (`PATCH /company-admin/finance/settlements/:id/mark-paid` requiring UTR >= 6 chars).
   - Vendors may request payout of eligible delivered unrequested balance via `POST /vendor/settlements/request-payout` only after bank verification.
