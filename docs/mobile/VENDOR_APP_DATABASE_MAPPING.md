# BUILDORA 60 — Vendor App Database & Collection Mapping

> **Phase 0 Deliverable (5/12)** | **Database**: MongoDB Atlas (`buildora60`) | **ORM**: Mongoose (`vendor-persistence.service.ts` & `platform-persistence.service.ts`)

---

## 1. Strict Single-Source-of-Truth Rule

The Vendor Mobile Application **must not** introduce separate vendor collections, duplicate product/order/inventory tables, or independent financial ledgers. All Flutter repositories consume the NestJS REST API, which reads and persists to the existing MongoDB Atlas collections listed below.

---

## 2. Verified MongoDB Collections & Models

| Collection Name | Mongoose Model | Persistence Service | Vendor Scope & Role |
|---|---|---|---|
| `vendors` | `VendorMongoModel` | `vendor-persistence.service.ts` | Vendor account, status (`DRAFT`, `SUBMITTED`, `UNDER_REVIEW`, `RESUBMISSION_REQUIRED`, `APPROVED`, `ACTIVE`, `REJECTED`, `SUSPENDED`), encrypted/masked KYC IDs, `businessInfo` (incl. `bankDetails`, `notificationPreferences`, `twoFactorEnabled`, `assignedDarkStoreId`), `kycDocuments`, `kycDocumentRequests`, `warehouses`, `auditLogs`, `registrationData`, `refreshToken`, `failedLoginAttempts`, `lockedUntil` |
| `platform_products` | `PlatformProductModel` | `platform-persistence.service.ts` | Vendor-owned products (`vendorId`), `tenantId`, taxonomy IDs (`mainCategoryId`, `childCategoryId`, `productTypeId`, `newLaunchCollectionId`), `sku`, `price`, `mrp`, `gstRate`, `stockCount`, `reservedStock`, `lowStockThreshold`, `warehouseStocks` map, `bulkPricing`, `variants`, `attributes`, `images`, `highlights`, `description`, `faqs`, `returnExchangePolicy`, `approvalStatus`, `isActive`, `isSuspended`, `isNewLaunch` |
| `platform_orders` | `PlatformOrderModel` | `platform-persistence.service.ts` | Stores both Customer Master Orders (`customerId`, `grandTotal`) and Vendor Split Fulfilment Orders (`vendorId`, `orderNumber`, `customerOrderId`, `status`, `items`, `subtotal`, `gstTotal`, `platformFee`, `netPayout`, `pickupWarehouseId`, `pickupAddressSnapshot`, `packingDetails`, `statusHistory`, `timeline`) |
| `platform_shipments` | `PlatformShipmentModel` | `platform-persistence.service.ts` | Shipment records per `vendorOrderId`, pickup location snapshot, `totalWeightKg`, `vehicleType`, `partnerId`, `driverName`, `vehicleNumber`, `deliveryOtp`, `status`, `trackingEvents` |
| `dispatch_assignments` | `DispatchAssignmentModel` | `platform-persistence.service.ts` | Active fleet/driver dispatch assignments keyed by `orderId` (`orderNumber`) |
| `vendor_invoices` | `VendorInvoiceModel` | `platform-persistence.service.ts` | Immutable GST Tax Invoices (`invoiceNumber`, `vendorId`, `vendorOrderId`, `orderNumber`, `supplierDetails`, `buyerDetails`, `items` with HSN/CGST/SGST/IGST, `totalAmount`, `creditNotes`) |
| `platform_warehouses` | `PlatformWarehouseModel` | `platform-persistence.service.ts` | Vendor-owned dispatch depots (`ownershipType: 'VENDOR_OWNED'`, `vendorId`, `isPrimary`, `isActive`, `pincode`, `addressSnapshot`) and tenant dark stores |
| `platform_stock_movements` | `PlatformStockMovementModel` | `platform-persistence.service.ts` | Atomic stock adjustment ledger (`vendorId`, `productId`, `warehouseId`, `type`: `INWARD`\|`DISPATCH`\|`ADJUSTMENT`\|`RETURN`\|`DAMAGED`, `quantityDelta`, `quantityBefore`, `quantityAfter`, `reason`) |
| `platform_settlements` | `PlatformSettlementModel` | `platform-persistence.service.ts` | Vendor payout cycles & on-demand payout requests (`vendorId`, `settlementNumber`, `grossRevenue`, `platformCommission`, `taxDeductions`, `netPayable`, `status`, `utr`) |
| `platform_payments` | `PlatformPaymentModel` | `platform-persistence.service.ts` | Customer payment ledger (`orderId`, `orderNumber`, `paymentMethod`, `status`, `razorpayOrderId`, `razorpayPaymentId`) |
| `platform_returns` | `PlatformReturnModel` | `platform-persistence.service.ts` | Return & inspection requests (`orderId`, `vendorId`, `items`, `status`, `restockDecision`, `totalRefundAmount`) |
| `platform_promotions` | `PlatformPromotionModel` | `platform-persistence.service.ts` | Vendor promotional discount campaigns (`vendorId`, `discountType`, `discountValue`, `startDate`, `endDate`, `status`) |
| `platform_reviews` | `PlatformReviewModel` | `platform-persistence.service.ts` | Customer product reviews & vendor replies (`productId`, `rating`, `comment`, `vendorReply`) |
| `platform_notifications` | `PlatformNotificationModel` | `platform-persistence.service.ts` | Unified notifications (`recipientRole: 'VENDOR'`, `recipientId: vendorId`, `type`, `read`, `clearedAt`, `actionUrl`) |
| `platform_notification_prefs` | `PlatformNotificationPrefModel` | `platform-persistence.service.ts` | Notification channel preferences per recipient |
| `platform_support_tickets` | `PlatformSupportTicketModel` | `platform-persistence.service.ts` | Vendor support tickets & message threads (`vendorId`, `ticketNumber`, `category`, `priority`, `status`, `messages`) |
| `main_categories`, `child_categories`, `product_types`, `new_launch_collections`, `category_field_schemas`, `desktop_navigation_items`, `catalog_brands` | Taxonomy Mongoose Models | `platform-persistence.service.ts` | Company-Admin-published 4-level taxonomy, dynamic `CategoryFieldSchema` rules, and brand catalog consumed by `GET /vendor/taxonomy` |

---

## 3. Entity Relationship Diagram

```mermaid
erDiagram
    VENDORS ||--o{ PLATFORM_WAREHOUSES : "owns (vendorId)"
    VENDORS ||--o{ PLATFORM_PRODUCTS : "lists (vendorId)"
    VENDORS ||--o{ PLATFORM_ORDERS : "fulfils splits (vendorId)"
    VENDORS ||--o{ PLATFORM_SETTLEMENTS : "receives payouts"
    VENDORS ||--o{ PLATFORM_NOTIFICATIONS : "receives alerts"
    VENDORS ||--o{ PLATFORM_SUPPORT_TICKETS : "opens tickets"
    VENDORS ||--o{ PLATFORM_PROMOTIONS : "runs promos"

    PLATFORM_PRODUCTS ||--o{ PLATFORM_STOCK_MOVEMENTS : "logs stock changes"
    PLATFORM_PRODUCTS ||--o{ PLATFORM_REVIEWS : "receives reviews"

    PLATFORM_ORDERS ||--o| PLATFORM_SHIPMENTS : "stages shipment (vendorOrderId)"
    PLATFORM_ORDERS ||--o| VENDOR_INVOICES : "issues GST invoice"
    PLATFORM_ORDERS ||--o| DISPATCH_ASSIGNMENTS : "assigns fleet partner"
    PLATFORM_ORDERS ||--o{ PLATFORM_RETURNS : "handles returns"
    PLATFORM_ORDERS }o--|| PLATFORM_PAYMENTS : "verified by payment"
```

---

## 4. Critical Schema & Storage Rules Verified

1. **No Binaries in MongoDB**: `StorageService` (`services/backend/api/src/modules/vendors/services/storage.service.ts`) stores vendor logos, KYC documents, and product images on disk (`uploads/vendor-logos`, `uploads/vendor-docs`, `uploads/product-images`) or S3 when AWS env vars are set, storing only metadata + `storageKey`/URL in MongoDB.
2. **Sensitive Field Encryption**: Aadhaar, PAN, and Bank Account numbers inside `vendors` are encrypted at rest using AES-256-GCM (`enc:v1:...`) by `VendorSecurityService` and returned masked (`aadhaarMasked`, `panMasked`, `accountNumberMasked`) to non-draft clients.
3. **Multi-Tenant Isolation**: Every query filters by both `vendorId` and `tenantId` (`tenant-buildora-blr`).
4. **In-Memory + MongoDB Hydration**: `vendor.controller.ts` maintains in-memory caches hydrated from MongoDB at startup and persisted via `upsert` / `saveVendorRecord`; if Render restarts, `resolveStrictAuthenticatedVendor` falls back to MongoDB lookup (`loadVendorById`).
