# BUILDORA 60 – Delivery Partner Eligibility Rules (Phase 6)

> **Source of Truth:** Backend (`fulfilment-lifecycle.service.ts`, `delivery.controller.ts`, `delivery-partner-dashboard.controller.ts`)

---

## 1. Eligibility Checks Required to View & Accept New Delivery Requests

| Rule | Verified Backend Condition | Rejection Behavior on Violation |
| :--- | :--- | :--- |
| **Role & Token** | Valid `DELIVERY_PARTNER` Bearer JWT (`tokenType === 'DELIVERY_PARTNER'`, `role === 'DELIVERY_PARTNER'`), tenant matches `x-tenant-id`. | `401 Unauthorized` / `403 Forbidden` |
| **Account Status** | `partner.status` is `'APPROVED'` or `'ACTIVE'` (never `SUSPENDED`, `INACTIVE`, `REJECTED`, `KYC_PENDING`, `PENDING_VERIFICATION`). | `403 Forbidden` |
| **KYC Verification** | `partner.kycStatus` is `'APPROVED'` or `'VERIFIED'`. | `403 Forbidden` |
| **Online Availability** | `partner.availabilityStatus === 'ONLINE'` (cannot accept while `OFFLINE` or already `BUSY`). | `403 Forbidden` (`OFFLINE`) / `409 Conflict` (`BUSY` / active assignment) |
| **Active Delivery Limit** | `activeDeliveries === 0` (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`). | `409 Conflict`: Partner must finish active assignment first. |
| **Vehicle Details** | Valid KYC-verified `vehicleDetails.vehicleType` & `registrationNumber`. | `403 Forbidden` |
| **Weight Capacity** | `loadTotalWeightKg <= partner.vehicleDetails.maxWeightKg` (using verified `VEHICLE_CAPACITY_SPECS`: Two-Wheeler `25 kg`, Mini Truck `800 kg`, Tata Ace `1,000 kg`, Pickup `1,500 kg`, LCV `3,500 kg`, HGV `12,000 kg`). | Excluded from eligible requests tray; `400 Bad Request` on `/accept`. |
| **Serviceable Location** | Tenant match (`partner.tenantId === vendorOrder.tenantId`), plus fleet `servicePincodes` filter when explicitly configured (or tenant-city riders synced on KYC approval). | Filtered by backend matching helper `matchEligibleDeliveryPartners`. |
| **Offer & Fulfilment State** | `VendorOrder.status` in `['READY_FOR_PICKUP', 'READY_FOR_DISPATCH']`, `ShipmentRecord.partnerId == null`, not expired (`expiresAt`), not rejected by this partner. | `400` / `409` / `410 Gone` |

---

## 2. Flutter Enforcement Posture

- Flutter checks eligibility locally only to present clear pre-check UX (e.g., disabled Accept or explanatory inline banner when Offline / active delivery / expired), while **always delegating authoritative validation and atomic claiming to NestJS**.
- Never trusts or overrides eligibility locally.
