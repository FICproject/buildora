# BUILDORA 60 – End-to-End Customer-to-Vendor-to-Delivery-Partner Order Workflow

> **Fulfilment Principle:** BUILDORA 60 does **not** own vendor stock or vendor warehouses. Every pickup originates at the actual **vendor-owned dispatch warehouse** resolved from backend stock/fulfilment mapping.

---

## 1. End-to-End 15-Step Fulfilment Sequence

```mermaid
sequenceDiagram
    autonumber
    actor Customer as Customer (Web/App)
    participant API as NestJS Backend + MongoDB
    actor Vendor as Vendor (Vendor Portal)
    actor Rider as Delivery Partner (Flutter App)
    actor Admin as Company Admin (Admin Portal)

    Customer->>API: POST /orders (or Razorpay verify) with Address (+lat/lng, unloadingOptions)
    API->>API: Create Master Order + VendorOrder suborders (vord-orderNum-vendorId)
    API-->>Vendor: Socket order.created + Notification

    Vendor->>API: POST /vendor/orders/:id/accept
    API->>API: Transition VendorOrder -> VENDOR_ACCEPTED, bind eligible pickupWarehouseId
    Vendor->>API: POST /vendor/orders/:id/start-preparing (+ /picking, /packing with totalWeightKg)
    Vendor->>API: POST /vendor/orders/:id/ready-for-pickup (verified items/qty + warehouseId)

    API->>API: Create ShipmentRecord + 4-digit deliveryOtp (sent to Customer), match vehicle capacity & pincode
    API-->>Rider: Socket delivery.request.created + FCM Push (Eligible Online Partners)
    API-->>Admin: Update Ready-for-Dispatch Queue

    Rider->>API: POST /delivery/assignments/:orderId/accept (atomic claim lock)
    API-->>Rider: 200 Assigned + Warehouse Pickup Address/Coords + Packing Summary
    API-->>Rider: Socket delivery.request.claimed to all other eligible riders (remove card)
    API-->>Customer: Socket delivery.partner.assigned (Partner name, vehicle, 4-digit OTP)

    Rider->>API: Navigate -> POST /arrive-pickup -> Verify Order & Packages -> POST /pickup
    API->>API: Transition Shipment & VendorOrder -> PICKED_UP; rollup Master Order

    Rider->>API: Navigate -> POST /out-for-delivery + Live Location Pings (throttled GPS)
    API-->>Customer: Real-time OUT_FOR_DELIVERY + Authorized Active Partner Location

    Rider->>API: Arrive -> Collect 4-digit deliveryOtp + POD Photo/Sig -> POST /deliver
    API->>API: Validate OTP & Ownership -> DELIVERED, GST Invoice PDF, Vendor Financials, Rider Earning Ledger
    API-->>Customer: Synchronized DELIVERED
    API-->>Vendor: Synchronized DELIVERED
    API-->>Admin: Synchronized DELIVERED
```

---

## 2. Multi-Vendor Warehouse & Multi-Split Resolution Rules

1. **Multi-Vendor Orders:** When a customer cart contains products from Vendor A and Vendor B, `orderSyncService` creates one Master `Order` (`ORD-...`) and two separate `VendorOrder` suborders (`vord-<orderNum>-<vendorA>`, `vord-<orderNum>-<vendorB>`). Each suborder progresses independently through Vendor fulfilment and generates its own `ShipmentRecord`, `DispatchAssignment`, and `deliveryOtp`.
2. **Multi-Warehouse Vendors:** A single vendor can own multiple `PlatformWarehouseModel` locations (`vendorWarehouses`).
   - `fulfilmentLifecycleService.resolveVendorOrderPickupContext()` checks `vp.warehouseStocks[warehouseId]` across active vendor warehouses.
   - When the vendor clicks **Mark Ready for Pickup**, the selected `pickupWarehouseId` and `pickupAddressSnapshot` are stamped onto `VendorOrder` and `ShipmentRecord`.
   - The Delivery Partner App displays **this exact warehouse name, address, pickup instructions, and coordinates**—never a default/hardcoded warehouse.
3. **Pickup Verification Guardrails:**
   - Partner cannot confirm pickup without verifying the Order ID / SKU package checklist (`bagCount`, `boxCount`, `bundleCount`, `pieceCount`, `totalWeightKg`).
   - If items are missing or damaged at pickup, the partner raises a `PRODUCT_MISSING` / `PRODUCT_DAMAGED` issue linked to `vendorOrderId` rather than mutating vendor stock or product quantities.
4. **Heavy/Construction Material Vehicle Suitability:**
   - Backend `validateVehicleCapacity(vehicleType, totalWeightKg)` enforces `VEHICLE_CAPACITY_SPECS`:
     - `TWO_WHEELER`: `<= 25 kg`
     - `MINI_TRUCK`: `<= 800 kg`
     - `TATA_ACE`: `<= 1,000 kg`
     - `PICKUP_VEHICLE`: `<= 1,500 kg`
     - `LIGHT_COMMERCIAL_VEHICLE`: `<= 3,500 kg`
     - `HEAVY_GOODS_VEHICLE`: `<= 12,000 kg`
   - Incompatible offers are hidden or blocked by the backend before acceptance.

---

## 3. Verified Workflow Gaps to Address During Integration

| Gap Area | Current Code Behavior | Resolution Plan |
| :--- | :--- | :--- |
| **Per-Warehouse Stock Sync** | `orderSyncService` decrements `stockCount`/`reservedStock` at product level without decrementing `warehouseStocks[pickupWarehouseId]`. | Update `commitReservedOrderStock` / pickup warehouse resolution when vendor marks `READY_FOR_PICKUP` so multi-warehouse eligibility stays accurate. |
| **Dispatch Offer Timeout & Reject** | No rejection or expiry tracking exists for `available-orders`. | Add `DispatchOfferLog` (`offeredAt`, `expiresAt`, `rejectedByPartnerIds[]`) so rejected/expired requests fall back smoothly to other online partners or Admin escalation. |
| **Master Order Partial Delivery Rollup** | `computeMasterOrderStatus()` already computes `PARTIALLY_DISPATCHED` / `PARTIALLY_DELIVERED` across splits. | Ensure Delivery Partner actions always specify `vendorOrderId` alongside `orderNumber` so multi-vendor splits never cross-collide. |
