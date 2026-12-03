# BUILDORA 60 – Delivery Partner Pickup Feature Mapping (Phase 7)

> **Scope:** Phase 7 ONLY (Active Assignment Pickup Workspace, Exact Vendor Dispatch Warehouse Display, Pickup Navigation Launch, Backend Arrival Checkpoint, Honest Verification Capability Disclosure, Goods Collection Checklist, Pickup Issue & Evidence Reporting, Idempotent Goods Pickup Confirmation, Cross-Portal Sync).

---

## 1. Audited Feature-to-Backend Mapping

| Feature | Flutter Component | Backend Endpoint / Data Source | Verified Rules & Constraints |
| :--- | :--- | :--- | :--- |
| **Active Pickup Workspace** | `PickupScreen` + `PickupController` | `GET /api/v1/delivery/assignments/active` & `GET /api/v1/delivery/requests/:id` | Shows ONLY accepted/active assignments (`ASSIGNED` / `PICKED_UP` pre-Phase 8) owned by the authenticated partner (`partnerId` from JWT). |
| **Vendor Dispatch Warehouse** | Pickup Location Card | `VendorOrder.pickupWarehouseId`, `pickupWarehouseName`, `pickupAddressSnapshot`, `VendorWarehouse.latitude` / `longitude` | Uses exact vendor-owned warehouse linked to `vendorOrderId`; falls back safely to vendor snapshot address ONLY when warehouse coords are absent. |
| **Pickup Navigation** | Navigation Action Row (`url_launcher`) | `pickup.latitude`, `pickup.longitude`, formatted `pickup.address` | Launches external Maps (`geo:` / `maps.google.com`) using real coordinates if present, or formatted address intent cleanly. Never invents coordinates, ETA, or route distance, and never runs background GPS tracking. |
| **Arrival at Pickup** | `Confirm Arrival at Pickup` CTA | `POST /api/v1/delivery/assignments/:orderId/arrive-pickup` | Records backend arrival timestamp (`arrivedAtPickupAt`), foreground optional coords (`lat`, `lng`), and tracking event without changing order status to `PICKED_UP` and without hardcoding geofence radius. |
| **Pickup Verification (OTP / QR)** | Honest Verification Status Card | Not configured on Vendor Portal / Backend (`pickupVerificationSupported: false`) | **Audited truth:** Backend has `deliveryOtp` for **Phase 8 customer delivery only**; Vendor Portal does not issue pickup OTP or QR codes. UI explicitly informs the partner and never simulates fake OTP/QR checks. |
| **Goods Collection Checklist** | Interactive SKU & Package Checklist | `items[]` + `packingDetails` (`packageCount`, `bagCount`, `boxCount`, `bundleCount`, `pieceCount`, `palletCount`, `totalWeightKg`, `dimensions`, `fragileHandling`, `loadingRequirements`) | Partner checks off ordered items & package count before enabling pickup confirmation. Order items/quantities remain strictly read-only. |
| **Pickup Issue Reporting** | `ReportPickupIssueSheet` | `POST /api/v1/delivery/assignments/:orderId/pickup-issue` + `POST /api/v1/delivery/assignments/:orderId/pickup-evidence` | Uses existing `PlatformSupportTicketModel` (`source: 'DELIVERY_PARTNER'`) + `StorageService` magic-byte/5MB validation. Prevents duplicate active submissions and NEVER auto-cancels the order. |
| **Confirm Goods Pickup** | Confirmation Dialog + CTA | `POST /api/v1/delivery/assignments/:orderId/pickup` | Verifies partner ownership (`shipment.partnerId === actor.id`), assignment active (`ASSIGNED`), non-cancelled, and transitions `ShipmentRecord` & `VendorOrder` -> `PICKED_UP`, synced across Customer, Vendor, Admin & Partner. |

---

## 2. Explicit Scope Boundary (Deferred to Phases 8–12)
- **Phase 8:** Customer site arrival, 4-digit `deliveryOtp` validation, Proof of Delivery photo/signature upload, `DELIVERED` / `FAILED_ATTEMPT`.
- **Phase 9:** Continuous background GPS pings & embedded interactive turn-by-turn map tracking.
- **Phase 10–12:** Full historical log screen, Earnings/Settlements ledger, Support Tickets hub.
