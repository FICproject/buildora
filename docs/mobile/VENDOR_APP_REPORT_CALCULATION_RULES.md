# BUILDORA 60 Vendor Mobile App — Report Calculation & Aggregation Rules (Phase 12)

## 1. Multi-Vendor Isolation & Deduplication
- All order-derived metrics (`Sales`, `Orders`, `Revenue`, `Product Performance`, `Warehouse Sales`, `Cancellations`) filter strictly to `o.vendorId === vendor.id` and matching `tenantId`, deduplicating by `${o.orderNumber}::${o.vendorId}`.
- **Parent Order Rule**: Never use `masterOrder.totalAmount` (`parentOrderTotal`) as the vendor's sales or revenue. All calculations read strictly from the vendor's own suborder split (`o.subtotal`, `o.gstAmount`, `o.totalAmount`, `o.platformFee`, `o.netPayout`).

## 2. Distinct Financial Definitions (Aligned with Phase 11)
1. **Gross Sales (Taxable Sales)**: Sum of `o.subtotal` across non-cancelled, non-rejected vendor order splits in the selected reporting period.
2. **Gross Order Value (Gross Revenue / Customer Split Value)**: Sum of `o.totalAmount` (`subtotal + gstAmount + shippingCharges - discountAmount`) across active vendor order splits in the selected reporting period.
3. **Platform Commission**: Backend-configured per-vendor (`vendor.commissionRate`) or tenant (`tenantCfg.paymentConfig.platformCommissionPercent`) fee (`o.platformFee ?? o.commissionTotal ?? Math.round(subtotal * commissionRatePercent / 100)`).
4. **Tax Deductions (TDS)**: `Math.round(subtotal * tdsRatePercent / 100)` using `tenantCfg.taxConfig.tdsRate`.
5. **Refund Deductions**: Sum of `totalRefundAmount` across return requests with `status` in `APPROVED | COMPLETED | REFUNDED`.
6. **Eligible Vendor Earnings**: Delivered/Completed vendor orders net of commission, TDS, and completed refund deductions (`totalEligibleEarnings`). Orders still in `NEW`..`OUT_FOR_DELIVERY` stay in `holdingPendingDeliveryEarnings`.
7. **Pending Settlement vs. Completed Settlement**: `PENDING`/`PROCESSING` batches vs. `PAID` batches from `VendorSettlement`. `FAILED`/`REVERSED` payouts never deduct `availableBalance` and are never shown as settled.

## 3. Order, Cancellation & Refund Rules
- **Valid Sales Orders**: Orders excluding `CANCELLED` and `REJECTED` statuses.
- **Cancellation vs. Rejection vs. Refund**:
  - Cancelled (`status === 'CANCELLED'`) and Rejected (`status === 'REJECTED'`) orders are tracked distinctly from `VendorReturn` requests.
  - Only orders with explicit `refundStatus` (`INITIATED`, `PROCESSING`, `REFUNDED`/`COMPLETED`, `FAILED`) or return requests are counted under refund lifecycles. Unpaid COD cancellations are marked `NOT_APPLICABLE` (never classified as a completed refund).

## 4. Product Performance Rules
- **Product Catalog Counts**: Calculated over all `vendorProducts` owned by `vendor.id` (`activeProducts`, `approvedProducts`, `pendingApprovalProducts`, `rejectedProducts`, `draftProducts`).
- **Units Sold, Orders & Sales Amount**: Aggregated strictly from non-cancelled, non-rejected `VendorOrder.items` matched by `productId` / `sku` (proportional to `o.subtotal` when line totals differ from suborder taxable subtotal). No invented ranking thresholds or arbitrary "low-performing" flags are fabricated client-side.

## 5. Inventory & Warehouse-Wise Rules
- Physical stock (`stockCount`), `reservedStock`, and `availableStock = max(0, stockCount - reservedStock)` come from `GET /vendor/inventory` and location allocations (`warehouseAllocations`) for warehouses strictly owned by `vendor.id`.
- Warehouse orders & sales count only suborders whose `pickupWarehouseId` matches that warehouse, preserving historical references cleanly without guessing multi-warehouse splits.
