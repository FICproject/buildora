# BUILDORA 60 – Delivery Pickup Exception & Issue Handling (Phase 7)

---

## 1. Supported Pickup Discrepancy Categories

- `MISSING_ITEM`: Item listed on vendor order is missing at dispatch bay.
- `QUANTITY_MISMATCH`: Loaded quantity differs from ordered quantity.
- `DAMAGED_PACKAGING`: Material packaging is torn, broken, or moisture-damaged prior to loading.
- `WRONG_ITEM`: Wrong SKU/grade/brand staged for loading.
- `PACKAGE_COUNT_MISMATCH`: Packed bag/box/bundle count does not match `packingDetails`.
- `OTHER_DISCREPANCY`: Warehouse delay, access restriction, or overweight discrepancy vs. assigned vehicle capacity.

---

## 2. Exception Rules & Escalation Behavior

1. **Order Integrity:** Reporting a pickup issue logs a `PlatformSupportTicketModel` record linked to `vendorOrderId`, `orderNumber`, `shipmentId`, `vendorId`, and `partnerId`, and dispatches notifications to **Company Admin** and the **Vendor**.
2. **No Auto-Cancellation by Rider:** A Delivery Partner **cannot** mutate or cancel customer orders, vendor stock, or ordered item quantities via issue reporting. Admin / Vendor workflows handle cancellations or rescheduling.
3. **No Fabricated Compensation / Penalty Rules:** UI and backend do not invent compensation, penalty deductions, or auto-payouts on pickup issues.
4. **Vehicle Capacity Guard:** Existing `VEHICLE_CAPACITY_SPECS` remains enforced backend-side; overweight discrepancies can be escalated via `OTHER_DISCREPANCY` without bypassing vehicle limits.
5. **Cancellation / Reassignment Recovery:** If Customer, Vendor, or Admin cancels or reassigns the shipment prior to `PICKED_UP`, `delivery.request.cancelled` / `delivery.assignment.updated` updates the partner app immediately and blocks pickup confirmation cleanly.
