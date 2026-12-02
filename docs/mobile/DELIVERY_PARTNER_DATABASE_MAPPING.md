# BUILDORA 60 – Delivery Partner Database & Schema Mapping

> **Database Engine:** MongoDB (`buildora60`) via Mongoose (`services/backend/api`)  
> **Core Principle:** Reuse all existing collections (`platform_orders`, `platform_shipments`, `dispatch_assignments`, `company_delivery_partners`, `platform_warehouses`, `vendors`, `platform_products`, `platform_notifications`, `platform_support_tickets`, `company_audit_logs`, `serviceable_zones`). Do NOT create duplicate order, customer, vendor, or warehouse collections.

---

## 1. Existing vs Planned MongoDB Collections Audit

| Collection Name | Mongoose Model & File | Current Role & Verified Fields | Phase 1–14 Required Extension (Minimal / Backwards-Compatible) |
| :--- | :--- | :--- | :--- |
| `platform_orders` | `PlatformOrderModel` ([`platform-persistence.service.ts`](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/database/platform-persistence.service.ts)) | Stores **both** Master Customer `Order` (`dbStore.orders`) and Vendor SubOrders `VendorOrder` (`vord-<orderNum>-<vendorId>`, `vendorId` set). Holds `deliveryAddress`, `unloadingOptions`, `pickupWarehouseId`, `pickupAddressSnapshot`, `packingDetails`, `deliveryOtp`. | Keep unified collection (`strict: false`). Ensure `deliveryAddress.latitude` & `deliveryAddress.longitude` pass cleanly through checkout -> `VendorOrder`. |
| `platform_shipments` | `PlatformShipmentModel` (`platform-persistence.service.ts`) | Tracks per-VendorOrder `ShipmentRecord`: `id`, `orderId`, `orderNumber`, `vendorOrderId`, `vendorId`, `tenantId`, `status`, `partnerId`, `driverName`, `vehicleType`, `vehicleNumber`, `pickupWarehouseId`, `pickupAddress`, `siteAddress`, `packageCount`, `totalWeightKg`, `deliveryOtp`, `proofOfDeliveryUrl`, `recipientSignature`, `trackingEvents[]`, `eligiblePartnerIds[]`. | Add optional `pickupCoordinates: { lat, lng }`, `dropCoordinates: { lat, lng }`, `lastKnownCoordinates: { lat, lng, updatedAt }`, `offerExpiresAt`, `pickedUpAt`, `arrivedPickupAt`, `arrivedCustomerAt`, `podPhotoUrl`, `deliveryPayoutAmount`. |
| `dispatch_assignments` | `DispatchAssignmentModel` (`platform-persistence.service.ts`) | Keyed uniquely by `orderId` (actually stores `vendorOrderId` or `orderNumber`); mirrors `companyAdminDataService.dispatchAssignments`. Status: `'ASSIGNED' | 'PICKED_UP' | 'IN_TRANSIT' | 'DELIVERED' | 'FAILED'`. | Key cleanly by `vendorOrderId` when multi-vendor splits exist so Vendor A and Vendor B can be assigned independent delivery partners cleanly; add `rejectedPartnerIds[]` / `offerExpiresAt`. |
| `company_delivery_partners` | `CompanyDeliveryPartnerModel` (`company-admin-persistence.service.ts`) | Fleet partner records (`id`, `tenantId`, `name`, `code`, `contactPerson`, `phone`, `vehicleTypes[]`, `servicePincodes[]`, `activeDeliveries`, `completedDeliveries`, `onTimeRate`, `status`, `baseCharge`, `perKmCharge`). | Keep existing fleet records intact; extend or pair with `DeliveryPartnerProfileModel` (`delivery_partner_profiles`) for individual rider authentication (`phone`, `role: 'DELIVERY_PARTNER'`, `availabilityStatus`, `kycStatus`, `kycDocuments[]`, `vehicleDetails`, `lastLocation`, `fcmTokens[]`, `fleetPartnerId?`). |
| `platform_warehouses` | `PlatformWarehouseModel` (`platform-persistence.service.ts`) | Vendor-owned pickup locations (`id`, `tenantId`, `vendorId`, `name`, `address`, `city`, `state`, `pincode`, `contactPerson`, `phone`, `isPrimary`, `isActive`). | Add optional `latitude`, `longitude`, `pickupInstructions` so pickup map navigation uses verified coordinates when set. |
| `platform_products` | `PlatformProductModel` (`platform-persistence.service.ts`) | Catalog products (`warehouseId`, `warehouseStocks`, `warehouseReservedStocks`, `unit`, `specifications`, `variants`). | Add first-class package metadata fields on `VendorProduct`/`Product`: `weightKg?`, `dimensionsCm?: { length, width, height }`, `packageCount?`, `eligibleVehicleTypes?`, `isFragile?`, `handlingInstructions?`. Also sync `warehouseStocks[warehouseId]` during reservation/commit. |
| `serviceable_zones` | `ServiceableZoneModel` (`platform-persistence.service.ts`) | Admin-configured serviceable pincodes (`pincode`, `locality`, `city`, `etaMinutes`, `expressAvailable`, `isActive`). | Reuse directly for partner eligibility zone filtering. |
| `delivery_partner_earnings` *(NEW - Phase 11)* | `DeliveryEarningLedgerModel` | *Does not exist yet.* | Records per-shipment `basePay`, `distancePay`, `heavyWeightBonus`, `incentive`, `deduction`, `netPayout`, `codCollected`, `settlementId`, `status` (`PENDING` \| `PROCESSING` \| `PAID`) strictly from backend-configured tariff rules. |
| `platform_notifications` | `PlatformNotificationModel` | Notification inbox (`recipientRole`, `recipientId`, `type`, `title`, `message`, `isRead`, `actionUrl`, `metadata`). | Expand `recipientRole` to include `'DELIVERY_PARTNER'`. |
| `platform_support_tickets` | `PlatformSupportTicketModel` | Support tickets (`id`, `source`, `orderId`, `vendorOrderId`, `category`, `messages[]`, `status`). | Support `source: 'DELIVERY_PARTNER'`, `partnerId`, `shipmentId`, and load tickets on `SupportController` startup. |
| `company_audit_logs` | `CompanyAuditLogModel` | Tenant-isolated audit trail (`actorId`, `actorRole`, `action`, `module`, `entityType`, `entityId`, `details`). | Log `PARTNER_LOGIN`, `PARTNER_KYC_*`, `PARTNER_AVAILABILITY_*`, `ASSIGNMENT_ACCEPTED/REJECTED`, `PICKUP_CONFIRMED`, `DELIVERY_OTP_VERIFIED`, `DELIVERY_FAILED`. |

---

## 2. Entity Relationship Diagram

```mermaid
erDiagram
    CUSTOMER ||--o{ MASTER_ORDER : places
    MASTER_ORDER ||--|{ VENDOR_SUBORDER : splits_into
    VENDOR ||--o{ VENDOR_SUBORDER : fulfils
    VENDOR ||--|{ VENDOR_WAREHOUSE : owns
    VENDOR_WAREHOUSE ||--o{ VENDOR_PRODUCT : stores_stock
    VENDOR_SUBORDER }o--|| VENDOR_WAREHOUSE : pickup_from
    VENDOR_SUBORDER ||--o| SHIPMENT_RECORD : generates
    VENDOR_SUBORDER ||--o| DISPATCH_ASSIGNMENT : assigns
    DELIVERY_PARTNER ||--o{ DISPATCH_ASSIGNMENT : claims
    DELIVERY_PARTNER ||--o{ SHIPMENT_RECORD : transports
    DELIVERY_PARTNER ||--o{ PARTNER_KYC_DOC : submits
    DELIVERY_PARTNER ||--o{ DELIVERY_EARNING_LEDGER : earns
    SHIPMENT_RECORD ||--o| DELIVERY_EARNING_LEDGER : credits
    DELIVERY_PARTNER ||--o{ PLATFORM_NOTIFICATION : receives
    DELIVERY_PARTNER ||--o{ SUPPORT_TICKET : raises

    MASTER_ORDER {
        string id PK
        string orderNumber UK
        string customerId
        string status
        object deliveryAddress
        object unloadingOptions
    }
    VENDOR_SUBORDER {
        string id PK
        string orderNumber FK
        string vendorId FK
        string pickupWarehouseId FK
        string status
        object packingDetails
        string deliveryOtp
    }
    SHIPMENT_RECORD {
        string id PK
        string vendorOrderId FK
        string partnerId FK
        string status
        string vehicleType
        number totalWeightKg
        number packageCount
        string deliveryOtp
        string proofOfDeliveryUrl
    }
    DELIVERY_PARTNER {
        string id PK
        string tenantId
        string phone UK
        string role
        string kycStatus
        string availabilityStatus
        string vehicleType
        string vehicleNumber
        number maxCapacityKg
    }
```
