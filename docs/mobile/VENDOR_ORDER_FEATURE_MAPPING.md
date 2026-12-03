# VENDOR ORDER FEATURE MAPPING — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `apps/vendor-web/src/pages/orders/VendorOrdersPage.tsx`
> - `apps/vendor-web/src/pages/orders/OrderDetailsDrawer.tsx`
> - `apps/vendor-web/src/store/useVendorOrderStore.ts`
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service.ts`

---

## 1. Feature Parity Matrix

| Vendor Website Feature (`VendorOrdersPage.tsx` / `OrderDetailsDrawer.tsx`) | Flutter Vendor App Module (`/orders/...`) | Backend Endpoint | Phase Boundary |
| --- | --- | --- | --- |
| Order KPI Dashboard (`Total`, `New`, `Accepted`, `Preparing`, `Ready for Pickup`, `Picked Up`, `Out for Delivery`, `Delivered`, `Rejected`, `Cancelled`) | `OrderKpiGrid` inside `VendorOrdersScreen` | `GET /vendor/orders` (`summaryCounts`) | Phase 9 |
| Status tabs & filters (`ALL`, `NEW`, `ACCEPTED`, `PREPARING`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `REJECTED`, `CANCELLED`, `REJECTED_CANCELLED`) | Filter chips + payment/date filters + search (`orderNumber`, `id`, `customerName`, `item.name`, `sku`) + pagination | `GET /vendor/orders` | Phase 9 |
| Order Details sections A–E (Order Info, Customer Delivery Address, Vendor-Scoped Items + Tax breakdown, Live Stock & Reservation Status, Assigned Warehouse Pickup Location, Vertical Status Timeline) | `VendorOrderDetailScreen` (`/orders/:orderId`) | `GET /vendor/orders/:id` | Phase 9 |
| Accept Order + confirmation + stock/payment guard | Confirmation dialog in `VendorOrderDetailScreen` / card quick action | `POST /vendor/orders/:id/accept` | Phase 9 |
| Reject Order + reason + stock/refund sync | Reject dialog/sheet requiring valid reason (`>= 3` chars) | `POST /vendor/orders/:id/reject` | Phase 9 |
| Real-time Socket.IO sync (`order.created`, `order.status.updated`, `payment.status.updated`, `order.ready_for_pickup`, `delivery.partner.assigned`) | `OrderListController` & `OrderDetailController` Socket.IO listeners | Socket.IO `/realtime` | Phase 9 |
| Order Preparation, Picking, Packing, Ready for Pickup, Packing Slip, Driver Handover | Deep-link placeholder indicator only (implemented in Phase 10) | Deferred to Phase 10 | Excluded from Phase 9 |

---

## 2. Backend Gaps Discovered & Fixed During Audit

1. **Missing `assertOperationalVendor(vendor)` on `GET /vendor/orders/:id`, `POST /vendor/orders/:id/accept`, `POST /vendor/orders/:id/reject`**: Enforced consistently with `GET /vendor/orders`.
2. **Idempotency-Key support on Accept & Reject (`POST /vendor/orders/:id/accept`, `/reject`)**: Prevents false errors on mobile network retries while preserving state-machine integrity against conflicting double-actions.
3. **Distinct `rejectedCount` / `cancelledCount` KPIs & Multi-Vendor Context**: Added separate `rejectedCount` and `cancelledCount` to `summaryCounts` (keeping `rejectedCancelled` intact), plus `parentOrderTotal`, `isMultiVendorOrder`, `discountAmount`, `shippingCharges`, and `deliveryInstructions` inside `enrichVendorOrder`.
