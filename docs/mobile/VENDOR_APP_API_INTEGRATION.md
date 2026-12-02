# BUILDORA 60 — Vendor App Backend API & Real-Time Integration Specification

> **Phase 0 Deliverable (4/12)** | **Audited Controllers**: `VendorController` (`@Controller('api/v1/vendor')`) & `NotificationsController` (`@Controller('api/v1/notifications')`) | **Gateway**: `RealtimeGateway` (`/realtime`)

---

## 1. Global HTTP Contract

- **Base URL**:
  - Dev: `http://localhost:3000/api/v1` (Android Emulator: `http://10.0.2.2:3000/api/v1`)
  - Prod: `https://buildora-vl8k.onrender.com/api/v1`
- **Mandatory Headers**:
  - `Content-Type: application/json` (except `multipart/form-data` uploads)
  - `X-Tenant-ID: tenant-buildora-blr` (from `DEFAULT_TENANT_ID`)
  - `Authorization: Bearer <accessToken>` (all protected endpoints)
  - `Idempotency-Key: <uuid>` (recommended on `POST /vendor/products`)
- **Health Warmup**: `GET /api/v1/health` (unauthenticated; wakes sleeping Render container on app start).

---

## 2. Verified REST Endpoints (`services/backend/api`)

### A. Authentication & Session (`/vendor/auth/*`)
| Method | Path | Auth | Request Body | Response Highlights |
|---|---|---|---|---|
| `POST` | `/vendor/auth/send-otp` | Public | `{ identifier, type: 'REGISTRATION_EMAIL' \| 'REGISTRATION_MOBILE' \| 'LOGIN' \| 'PASSWORD_RESET' }` | `{ success, message, cooldownSeconds: 60, deliveryProvider, devOtpHint? }` |
| `POST` | `/vendor/auth/verify-otp` | Public | `{ identifier, type, otp }` | `{ success, message, isVerified }` |
| `POST` | `/vendor/auth/login` | Public | `{ identifier, password, rememberMe? }` | `{ success, token, refreshToken, expiresIn, status, redirectTo, vendor }` (429 `ACCOUNT_LOCKED` after 5 failures) |
| `POST` | `/vendor/auth/login-otp` | Public | `{ identifier, otp }` | `{ success, token, refreshToken, expiresIn, status, redirectTo, vendor }` |
| `POST` | `/vendor/auth/forgot-password/send-otp` | Public | `{ identifier }` | `{ success, cooldownSeconds, devOtpHint? }` |
| `POST` | `/vendor/auth/forgot-password/reset` | Public | `{ identifier, otp, newPassword, confirmPassword }` | `{ success, message }` |
| `GET` | `/vendor/auth/me` | Bearer | — | `{ success, status, redirectTo, vendor }` |
| `POST` | `/vendor/auth/refresh` | Public | `{ refreshToken }` (or `x-refresh-token` header) | `{ success, token, refreshToken, expiresIn, status, redirectTo, vendor }` |
| `POST` | `/vendor/auth/logout` | Optional Bearer | — | `{ success, message }` (clears persisted `refreshToken`) |

### B. Registration Wizard, Pincode & KYC (`/vendor/registration/*`, `/vendor/kyc-documents*`, `/vendor/onboarding`)
| Method | Path | Auth | Request / Multipart | Response Highlights |
|---|---|---|---|---|
| `POST` | `/vendor/registration/step1` | Public | `{ ownerName, email, phone, password, confirmPassword }` | `{ success, token, refreshToken, vendor }` (`DRAFT`) |
| `PUT` | `/vendor/registration/save-draft` | Bearer | `{ vendorId?, wizardData, currentStep }` | `{ success, vendor }` |
| `POST` | `/vendor/registration/submit` | Bearer | `{ vendorId?, wizardData }` | `{ success, applicationId, token, vendor }` (`SUBMITTED`) |
| `GET` | `/vendor/registration/status` | Bearer | — | `{ applicationId, status, storeName, kycDocuments, kycDocumentRequests, kycSummary, rejectionReason, ... }` |
| `GET` | `/vendor/registration/application/:applicationId` | Bearer | — | Application status + summary |
| `POST` | `/vendor/registration/resubmit` | Bearer | `{ notes? }` | Resubmits `RESUBMISSION_REQUIRED` / `REJECTED` vendor |
| `GET` | `/vendor/pincode-lookup/:pincode` | Public | — | `{ success, pincode, country, state, city, district, localities }` |
| `POST` | `/vendor/registration/upload-logo` | Bearer | Multipart field `logo` | `{ success, logoUrl, logoMetadata }` |
| `POST` | `/vendor/profile/upload-logo` | Bearer | Multipart field `logo` | `{ success, logoUrl, logoMetadata, vendor }` |
| `POST` | `/vendor/registration/upload-doc-file` | Bearer | Multipart `document` + `type`, `title`, `identificationNumber?` | `{ success, document }` |
| `GET` | `/vendor/kyc-documents` | Bearer | — | `{ documents, kycDocumentRequests, additionalDocumentRequests, kycSummary }` |
| `POST` | `/vendor/profile/kyc-documents/replace` | Bearer | Multipart `document` + `type`, `title`, `docId?`, `requestId?`, `identificationNumber?` | `{ success, document, vendor }` |
| `GET` | `/vendor/kyc-documents/:docId/history` | Bearer | — | `{ document, previousVersions, auditHistory }` |
| `GET` | `/vendor/kyc-documents/:docId/file` | Bearer | Query `?download=true` | Binary PDF / Image stream (`Content-Disposition`) |
| `PUT` | `/vendor/onboarding` | Bearer | `{ business?, bank?, categories? }` | `{ success, data: VendorProfile }` |

### C. Dashboard & Analytics (`/vendor/dashboard/*`, `/vendor/analytics/*`, `/vendor/reports/*`)
| Method | Path | Auth | Query Params | Response Highlights |
|---|---|---|---|---|
| `GET` | `/vendor/dashboard/metrics` | Bearer | `period` (`7d`, `30d`, `90d`, `monthly`) | KPI totals |
| `GET` | `/vendor/dashboard/charts` | Bearer | `period` | Sales trend & breakdown |
| `GET` | `/vendor/analytics/overview` | Bearer | `ordersFilter`, `salesFilter` (`daily\|weekly\|monthly\|yearly`), `ordersStartDate`, `ordersEndDate`, `salesStartDate`, `salesEndDate` | `{ kpis, ordersOverview, salesOverview, productBrandOverview, topBrandsBySales }` |
| `GET` | `/vendor/analytics/bucket-details` | Bearer | `startIso`, `endIso`, `metric` (`orders\|sales`), `page`, `limit` | `{ total, totalRevenue, items }` |
| `GET` | `/vendor/analytics/brands` | Bearer | `status` (`ALL\|ACTIVE\|INACTIVE`), `period`, `startDate`, `endDate`, `search`, `page`, `limit` | `{ total, items }` |
| `GET` | `/vendor/reports/sales` | Bearer | `period`, `category` | `{ totalRevenue, totalOrders, averageOrderValue, dailySummary, topCategories }` |

### D. Taxonomy, Products, Bulk Pricing, Promotions & New Launches
| Method | Path | Auth | Details |
|---|---|---|---|
| `GET` | `/vendor/taxonomy` | Bearer | Returns `{ mainCategories, childCategories, productTypes, newLaunchCollections, desktopNavigation, fieldSchemas, warehouses, brands, config }` |
| `GET` | `/vendor/taxonomy/fields/:childCategoryId` | Bearer | Query `productTypeId`, `newLaunchCollectionId` -> dynamic `CategoryFieldSchema[]` |
| `POST` | `/vendor/products/upload-image` | Bearer | Multipart `image` (JPG/PNG/WEBP, 200×200–6000×6000px, max 5MB) -> `ProductImageItem` |
| `GET` | `/vendor/products` | Bearer | Query `category`, `status`, `search` -> `{ success, total, data: VendorProduct[] }` |
| `GET` | `/vendor/products/:id` | Bearer | Single `VendorProduct` |
| `POST` | `/vendor/products` | Bearer | Create product (`DRAFT` or `PENDING_APPROVAL`); supports `Idempotency-Key` |
| `PUT` | `/vendor/products/:id` | Bearer | Update product / toggle `isActive` / resubmit rejected product |
| `DELETE` | `/vendor/products/:id` | Bearer | Delete owned product |
| `POST` | `/vendor/products/bulk-import` | Bearer | `{ products: Partial<VendorProduct>[] }` |
| `GET` | `/vendor/products/export` | Bearer | `{ count, data }` |
| `PUT` | `/vendor/products/:id/variants` | Bearer | `{ variants, attributes }` |
| `GET/PUT` | `/vendor/products/:id/bulk-pricing` | Bearer | `{ bulkPricing: BulkPriceTier[] }` |
| `GET` | `/vendor/bulk-pricing/all` | Bearer | All products with bulk tiers |
| `GET/POST` | `/vendor/promotions` | Bearer | List / create `VendorPromotion` |
| `PUT` | `/vendor/promotions/:id/status` | Bearer | `{ status }` |
| `GET` | `/vendor/new-launches` | Bearer | List vendor new-launch products |
| `POST/DELETE` | `/vendor/new-launches/:id` | Bearer | Add/remove product in New Launches |

### E. Inventory & Warehouses
| Method | Path | Auth | Details |
|---|---|---|---|
| `GET` | `/vendor/inventory` | Bearer | Live stock, `reservedStock`, `availableStock`, `lowStockThreshold`, `warehouseStocks`, `status` |
| `POST` | `/vendor/inventory/adjust` | Bearer | `{ productId, adjustmentType: 'ADD'\|'SUBTRACT'\|'SET', quantity, reason, warehouseId?, movementType?, referenceNumber? }` |
| `GET` | `/vendor/inventory/movements` | Bearer | Query `productId?` -> `VendorStockMovement[]` |
| `GET` | `/vendor/warehouses` | Bearer | `{ data: VendorWarehouse[], darkStores }` |
| `POST` | `/vendor/warehouses` | Bearer | `{ name, address, city, state, pincode, contactPerson?, phone?, isPrimary? }` |
| `PUT` | `/vendor/warehouses/:id` | Bearer | Update owned warehouse (ownership enforced) |
| `DELETE` | `/vendor/warehouses/:id` | Bearer | Delete or auto-deactivate (`deactivatedInstead: true`) if referenced in orders/shipments |

### F. Orders, Fulfilment & Delivery Settings
| Method | Path | Auth | Details |
|---|---|---|---|
| `GET` | `/vendor/orders` | Bearer | Query `status`, `search`, `paymentStatus`, `paymentMethod`, `date`, `dateFrom`, `dateTo`, `page`, `limit` -> `{ total, page, limit, totalPages, summaryCounts, data }` |
| `GET` | `/vendor/orders/:id` | Bearer | Enriched order (items, stock reservation, pickupLocation, eligiblePartnersCount, deliveryPartner, shipment, invoice) |
| `POST` | `/vendor/orders/:id/accept` | Bearer | `{ note? }` -> `VENDOR_ACCEPTED` |
| `POST` | `/vendor/orders/:id/reject` | Bearer | `{ reason }` (min 3 chars) -> `REJECTED` |
| `POST` | `/vendor/orders/:id/start-preparing` | Bearer | `{ note? }` -> `PREPARING` |
| `POST` | `/vendor/orders/:id/picking` | Bearer | `{ pickedItems?, notes? }` -> `PICKING_IN_PROGRESS` |
| `POST` | `/vendor/orders/:id/packing` | Bearer | `{ totalWeightKg, bagCount?, boxCount?, ..., markReadyForDispatch?, warehouseId? }` |
| `POST` | `/vendor/orders/:id/ready-for-pickup` | Bearer | `{ warehouseId?, confirmItemsPrepared, confirmQuantitiesVerified, notes? }` -> `READY_FOR_PICKUP` + shipment creation |
| `POST` | `/vendor/orders/:id/ready-for-dispatch` | Bearer | Alias of `ready-for-pickup` |
| `GET` | `/vendor/orders/:id/packing-slip` | Bearer | Packing slip payload |
| `PUT` | `/vendor/orders/:id/status` | Bearer | **Forbidden (`403`)** for `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`, `DELIVERED`, `COMPLETED` |
| `POST` | `/vendor/orders/:id/handover` | Bearer | **Always `403 Forbidden`** (Delivery Partner confirmation required) |
| `GET` | `/vendor/dispatches` | Bearer | Read-only dispatch tracking list |
| `GET/PUT` | `/vendor/delivery/settings` | Bearer | `{ assignedDarkStoreId, preparationTimeMins, dispatchCutoff }` |

### G. Returns, Settlements, Invoices, Customers, Profile, Settings, Support & Notifications
| Domain | Endpoints |
|---|---|
| **Returns** | `GET /vendor/returns?status=`, `GET /vendor/returns/:id`, `PUT /vendor/returns/:id/status` (`{ status, restockDecision?, rejectionReason? }`) |
| **Settlements** | `GET /vendor/settlements`, `GET /vendor/settlements/summary`, `POST /vendor/settlements/request-payout` (`{ amount? }`) |
| **Invoices** | `GET /vendor/invoices`, `GET /vendor/invoices/:id`, `GET /vendor/invoices/:id/pdf` (binary PDF) |
| **Customers & Reviews** | `GET /vendor/customers`, `GET /vendor/reviews`, `POST /vendor/reviews/:id/reply` (`{ message }`) |
| **Profile & Settings** | `GET/PUT /vendor/profile`, `PUT /vendor/profile/bank`, `GET /vendor/settings`, `PUT /vendor/settings/security`, `PUT /vendor/settings/notifications` |
| **Team RBAC** | `GET /vendor/team`, `POST /vendor/team/invite`, `PUT /vendor/team/:id/role`, `DELETE /vendor/team/:id`, `GET /vendor/team/audit-logs` |
| **Support** | `GET/POST /vendor/support/tickets`, `POST /vendor/support/tickets/:id/messages` |
| **Notifications** | `GET /vendor/notifications`, `PUT /vendor/notifications/:id/read`, `PUT /vendor/notifications/read-all` **AND** Unified `NotificationsController` (`/api/v1/notifications`: `GET /`, `GET /unread-count`, `PATCH /:id/read`, `POST /mark-all-read`, `DELETE /clear-read`, `DELETE /clear-all`, `DELETE /:id`, `GET/PUT /preferences` with `x-portal: VENDOR`) |

---

## 3. Socket.IO `/realtime` Contract

Verified in `services/backend/api/src/modules/realtime/realtime.gateway.ts` & `realtime-bus.ts`:

- **Namespace**: `<SOCKET_ORIGIN>/realtime`
- **Transports**: `['websocket', 'polling']`
- **Handshake Auth**:
  ```json
  {
    "token": "<vendorJwtAccessToken>",
    "tenantId": "tenant-buildora-blr",
    "portal": "VENDOR"
  }
  ```
- **Rooms Auto-Joined**: `public`, `tenant:<tenantId>:public`, `vendor:<vendorId>`, `tenant:<tenantId>:vendor:<vendorId>`
- **Verified Server -> Client Events**:
  - `realtime:connected` / `realtime:error`
  - **Account & KYC**: `vendor.application.approved`, `vendor.application.rejected`, `vendor.document.reviewed`, `vendor.kyc.request_created`, `vendor.document.uploaded`
  - **Catalog & Inventory**: `product.approved`, `product.rejected`, `product.suspended`, `product.updated`, `inventory.updated`, `taxonomy.published`, `navigation.updated`, `category.updated`, `childCategory.updated`, `productType.updated`, `filters.updated`, `newLaunches.updated`, `pricing.updated`
  - **Orders & Dispatch**: `order.created`, `order.status.updated`, `order.ready_for_pickup`, `delivery.partner.assigned`, `payment.status.updated`
  - **Finance & Alerts**: `settlement.status.updated`, `notification.created`, `settings.updated`, `serviceability.updated`
- **Client Deduplication**: Replicate `apps/vendor-web/src/services/realtime.ts` TTL deduplication (`3000ms` for `order.created`, `1200–1500ms` for status/pickup/assignment/payment updates) because `RealtimeBus` emits to both `vendor:<id>` and `tenant:<t>:vendor:<id>`.

---

## 4. Documented Backend Gaps & Minimal Compatible Recommendations

1. **Notifications Filtering & Clear Parity**:
   - *Gap*: `VendorNotificationStore` in `vendor-web` calls `GET /vendor/notifications?type=&readStatus=`, `PATCH /vendor/notifications/:id/read`, `PATCH /vendor/notifications/read-all`, and `DELETE /vendor/notifications/{id|clear-read|clear-all}`, which are not implemented on `VendorController` (only `GET`, `PUT /:id/read`, `PUT /read-all` exist there).
   - *Resolution*: Mobile can either call `/api/v1/notifications/*` (with `x-portal: VENDOR` and client-side `type`/`readStatus` filtering) OR add minimal compatible `type`/`readStatus` query support + `PATCH`/`DELETE` routes on `VendorController` delegating to `platformNotificationService`.
2. **Product List Pagination**:
   - *Gap*: `GET /vendor/products` currently returns the entire `vendorProducts` array without `page`/`limit`.
   - *Resolution*: Support optional `?page=&limit=` in a future non-breaking backend enhancement if vendor catalogs exceed a few hundred SKUs; keep unpaginated compatibility for `vendor-web`.
3. **Firebase FCM Push Notifications**:
   - *Gap*: No device push token endpoint (`POST /vendor/notifications/device-token`) or Firebase Admin push dispatch exists in `services/backend/api`.
   - *Resolution*: Real-time updates rely on Socket.IO `/realtime` in foreground + periodic refresh; defer FCM until backend push dispatch is implemented.
