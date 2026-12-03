# BUILDORA 60 Vendor Mobile App — Commission, Tax & Deduction Rules (Phase 11)

## 1. Authoritative Rate Configuration

1. **Platform Commission Rate (`commissionRatePercent`)**:
   - Precedence: `vendor.commissionRate` (per-vendor rate configurable by Company Admin during onboarding approval) -> fallback `tenantCfg.paymentConfig.platformCommissionPercent` (configured per tenant in `company-admin-data.service.ts`: `6%` on default Bengaluru tenant, `7%` on alternate tenant, or tenant setting).
   - Mobile client displays the rate returned by the backend summary (`commissionRatePercent`) and never invents or calculates commission rates locally.
2. **TDS / Tax Deduction Rate (`tdsRatePercent`)**:
   - Sourced from `tenantCfg.taxConfig.tdsRate ?? 1` (`1%` TDS per Section 194-O e-commerce operator withholding configured in `company-admin-data.service.ts`).
3. **Gross vs. Net Distinction**:
   - **Gross Order Value**: Customer-facing order split total (`totalAmount`, inclusive of GST + shipping - discounts).
   - **Gross Sales (Taxable Sales)**: Taxable subtotal (`subtotal`) across active non-cancelled, non-rejected vendor order splits.
   - **Platform Commission**: Backend-computed commission (`order.platformFee ?? order.commissionTotal` or `Math.round(subtotal * commissionRatePercent / 100)`).
   - **Tax Deductions (TDS)**: `Math.round(subtotal * tdsRatePercent / 100)`.
   - **Refund / Cancellation Adjustments**: Rejected/cancelled order splits release reserved inventory and exclude the order from eligible vendor earnings; completed returns (`vendorReturns` with `COMPLETED`/`APPROVED` refund) deduct refunded values cleanly.
   - **Eligible Vendor Earnings**: Net payable across `DELIVERED` / `COMPLETED` orders only (`netPayout - tds`). Orders still in preparation or transit remain in `holdingPendingDeliveryEarnings` until site delivery is confirmed.
   - **Available Settlement Balance**: `Math.max(0, totalEligibleEarnings - pendingPayout - completedPayout)`.
