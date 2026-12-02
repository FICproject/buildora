# BUILDORA 60 — Vendor App Order & Fulfilment Workflow Specification

> **Phase 0 Deliverable (7/12)** | **Audited Services**: `FulfilmentLifecycleService`, `VendorController`, `DeliveryController`, `OrderDetailsDrawer.tsx`

---

## 1. End-to-End BUILDORA 60 Fulfilment Sequence

```mermaid
sequenceDiagram
    autonumber
    actor C as Customer (Web/App)
    participant API as NestJS Backend + FulfilmentLifecycleService
    actor V as Vendor (Mobile App)
    actor DP as Delivery Partner (Mobile App)

    C->>API: Place Order (Razorpay / UPI / Wallet / COD)
    API->>API: Split Master Order into VendorOrder(s) & reserve stock
    API-->>V: Socket.IO "order.created" + In-App Notification
    V->>API: POST /vendor/orders/:id/accept
    Note right of API: Checks payment (blocks unpaid non-COD) & stock -> VENDOR_ACCEPTED
    API-->>C: Master status -> VENDOR_ACCEPTED / PARTIALLY_ACCEPTED
    V->>API: POST /vendor/orders/:id/start-preparing
    Note right of API: Status -> PREPARING (optional /picking & /packing steps)
    V->>API: POST /vendor/orders/:id/ready-for-pickup (warehouseId, 2 confirmations)
    Note right of API: Validates active pickup warehouse + mapped stock,<br/>creates PlatformShipment, matches eligible Delivery Partners
    API-->>V: Socket.IO "order.ready_for_pickup"
    API-->>DP: Available order appears in /delivery/available-orders
    DP->>API: POST /delivery/assignments/:id/accept (vehicleNumber, vehicleType)
    API-->>V: Socket.IO "delivery.partner.assigned"
    DP->>API: POST /delivery/assignments/:id/pickup
    Note right of API: Status -> PICKED_UP
    DP->>API: POST /delivery/assignments/:id/out-for-delivery
    Note right of API: Status -> OUT_FOR_DELIVERY
    DP->>API: POST /delivery/assignments/:id/deliver (OTP + PoD)
    Note right of API: Status -> DELIVERED, generates GST Invoice & triggers settlement ledger
```

---

## 2. Authoritative Order Status State Machine & Actor Permissions

### Status Buckets (`normalizeVendorStatusBucket` in `vendor.controller.ts`)

| UI Tab / Bucket | Backend Raw Statuses Included | Permitted Vendor Actions | Who Controls Next Transition |
|---|---|---|---|
| **NEW** | `NEW`, `ORDER_PLACED`, `PAYMENT_VERIFIED`, `PAYMENT_PENDING` | `Accept Order` (`POST /accept`), `Reject Order` (`POST /reject`) | **Vendor** |
| **ACCEPTED** | `VENDOR_ACCEPTED`, `ACCEPTED`, `CONFIRMED` | `Start Preparing` (`POST /start-preparing`), `Reject Order` (`POST /reject`), `Confirm Picking` (`POST /picking`) | **Vendor** |
| **PREPARING** | `PREPARING`, `PICKING_IN_PROGRESS`, `PACKING_IN_PROGRESS`, `PROCESSING`, `PACKED` | `Mark Ready for Pickup` (`POST /ready-for-pickup`), `Confirm Packing` (`POST /packing`) | **Vendor** |
| **READY_FOR_PICKUP** | `READY_FOR_PICKUP`, `READY_FOR_DISPATCH` | *Read-only* ("Waiting for Delivery Partner collection") | **Delivery Partner / Dispatch Admin** |
| **PICKED_UP** | `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT` | *Read-only* + View/Download GST Tax Invoice | **Delivery Partner** |
| **OUT_FOR_DELIVERY** | `OUT_FOR_DELIVERY` | *Read-only* + View/Download GST Tax Invoice | **Delivery Partner** |
| **DELIVERED** | `DELIVERED`, `COMPLETED` | *Read-only* + View/Download GST Tax Invoice | **Terminal** (Returns handled separately) |
| **REJECTED_CANCELLED** | `REJECTED`, `CANCELLED` | *Read-only* (shows rejection reason / refund status) | **Terminal** |

```mermaid
stateDiagram-v2
    [*] --> NEW
    NEW --> VENDOR_ACCEPTED: Vendor Accept
    NEW --> REJECTED: Vendor Reject (Reason >= 3 chars)
    VENDOR_ACCEPTED --> PREPARING: Vendor Start Preparing
    VENDOR_ACCEPTED --> REJECTED: Vendor Reject
    PREPARING --> READY_FOR_PICKUP: Vendor Ready for Pickup (2 Checks + Warehouse)
    READY_FOR_PICKUP --> PICKED_UP: Delivery Partner Pickup (403 for Vendor)
    PICKED_UP --> OUT_FOR_DELIVERY: Delivery Partner Out for Delivery (403 for Vendor)
    OUT_FOR_DELIVERY --> DELIVERED: Delivery Partner Confirm w/ OTP & PoD (403 for Vendor)
```

---

## 3. Hard Business Rules & Guardrails

1. **Vendor Cannot Self-Dispatch or Mark Delivered**:
   - `PUT /vendor/orders/:id/status` throws `403 Forbidden` for `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`, `DELIVERED`, `COMPLETED`.
   - `POST /vendor/orders/:id/handover` always throws `403 Forbidden`.
   - Therefore, the Flutter app **must not** show "Assign Delivery", "Dispatch", or "Mark Delivered" buttons to vendors (resolving the legacy UI bug present in `VendorDashboardPage.tsx` and `VendorDeliveryPage.tsx`).
2. **Pre-Acceptance Validation Gates**:
   - **Payment Gate**: If `paymentMethod !== 'COD'` and `paymentStatus` is `PENDING`, `FAILED`, or `CANCELLED`, acceptance is blocked (button disabled in UI + `400 Bad Request` on server).
   - **Stock Gate**: If any line item has `stockReservationStatus` `INSUFFICIENT` or `UNAVAILABLE`, acceptance is blocked until inventory is reconciled or the vendor rejects the order.
3. **Mandatory Confirmation on Ready for Pickup**:
   - `POST /vendor/orders/:id/ready-for-pickup` requires `confirmItemsPrepared: true`, `confirmQuantitiesVerified: true`, and an active `warehouseId` with sufficient mapped stock (when multi-warehouse stock mapping is enabled).
4. **Multi-Vendor Split Preservation**:
   - A single customer checkout spanning multiple vendors creates one master `Order` and multiple vendor-scoped `VendorOrder` records.
   - Vendors only see their own items, taxable subtotal, GST total, and payout values. `recomputeAndBroadcastMasterOrder` aggregates sibling `VendorOrder` statuses (`PARTIALLY_ACCEPTED`, `PARTIALLY_DISPATCHED`, `PARTIALLY_DELIVERED`) for the customer.
5. **Cancellation / Rejection Refund Rule**:
   - Vendor rejection releases reserved stock immediately and sets `refundStatus = 'REFUND_INITIATED'` on `PAID` non-COD orders; actual gateway refund execution remains backend/admin-controlled.
