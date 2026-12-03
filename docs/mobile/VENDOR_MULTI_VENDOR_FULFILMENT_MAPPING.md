# VENDOR MULTI-VENDOR FULFILMENT MAPPING — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts` (`recomputeAndBroadcastMasterOrder`)

---

## 1. Parent Order vs Vendor Split Isolation

When a customer purchases items from Vendors A, B, and C in a single checkout:
- Backend creates 1 parent `Order` (`master`, identified by `orderNumber`) and 3 separate `VendorOrder` splits (`vo.id`, `vo.vendorId = vendorId`, `vo.items = vendorItemsOnly`).
- `GET /vendor/orders` & `GET /vendor/orders/:id`:
  - Deduplicate and filter `vendorOrders` strictly by `o.vendorId === vendor.id && o.tenantId === tenantId`.
  - Compute `subtotal`, `gstAmount`, `discountAmount`, `shippingCharges`, and `totalAmount` strictly from **that vendor's fulfilment split** — never showing combined multi-vendor order revenue as the vendor's revenue.
  - Provide `parentOrderTotal` & `isMultiVendorOrder` strictly as labelled read-only context when a customer checkout spans multiple suppliers.
- Accepting, rejecting, or cancelling `Vendor A`'s fulfilment affects only `Vendor A`'s split + `Vendor A`'s dispatch warehouse + `Vendor A`'s stock, and triggers `recomputeAndBroadcastMasterOrder` server-side to aggregate the customer-facing parent order state (`PARTIALLY_ACCEPTED`, `PARTIALLY_CANCELLED`, etc.).
