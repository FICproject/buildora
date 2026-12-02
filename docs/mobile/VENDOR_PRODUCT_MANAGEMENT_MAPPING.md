# VENDOR PRODUCT MANAGEMENT MAPPING — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `apps/vendor-web/src/pages/products/VendorProductsPage.tsx`
> - `apps/vendor-web/src/store/useVendorProductStore.ts`
> - `apps/company-admin-web/src/pages/ProductApprovalsPage.tsx`
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts`
> - `docs/mobile/VENDOR_APP_PRODUCT_AND_INVENTORY_WORKFLOW.md`

---

## 1. Feature Parity Overview

The Flutter Vendor Mobile App Product Management module (`/products`, `/products/new`, `/products/:productId`, `/products/:productId/edit`) implements direct parity with the BUILDORA 60 Vendor Website (`VendorProductsPage.tsx`) without altering business rules:

| Vendor Website Capability | Flutter Vendor App Equivalent | Backend Endpoint | Notes |
| --- | --- | --- | --- |
| Product list scoped to authenticated vendor | `VendorProductsScreen` (`/products`) | `GET /vendor/products` | Supports `?status=`, `?category=`, `?search=`, `?page=`, `?limit=` |
| Status filter chips/tabs (`ALL`, `DRAFT`, `PENDING_APPROVAL`, `APPROVED` (`ACTIVE`/`INACTIVE`), `REJECTED`, `OUT_OF_STOCK`, `SUSPENDED`) | Horizontal filter bar + category filter sheet + sort selector | `GET /vendor/products?status=...` | Honors Dashboard drilldown query params (`?status=`, `?brand=`, `?action=new`) |
| Product summary row/card (image, SKU, name, brand, hierarchy, price/MRP, stock badge, status badge) | `ProductListCard` inside `VendorProductsScreen` | `GET /vendor/products` | Displays `categoryHierarchyActive` warning if category was deactivated post-approval |
| Quick visibility toggle (`Active <-> Inactive`) for `APPROVED` non-suspended products | Toggle switch on approved card & detail screen | `PUT /vendor/products/:id` (`{ isActive }`) | Backend `updateProduct` fixed to honor `isActive` on `APPROVED` products |
| Delete owned product (`DELETE /vendor/products/:id`) | Delete confirmation dialog -> repository delete | `DELETE /vendor/products/:id` | Enforces ownership (`prod.vendorId === vendor.id`) |
| Product Detail & Approval Audit view | `VendorProductDetailScreen` (`/products/:productId`) | `GET /vendor/products/:id` | Shows rejection remarks, `rejectionHistory[]`, `pendingRevision` badge, `versionHistory[]` |
| 5-Step Add / Edit Product Wizard | `VendorProductWizardScreen` (`/products/new`, `/products/:productId/edit`) | `GET /vendor/taxonomy`, `GET /vendor/taxonomy/fields/:id`, `POST /vendor/products`, `PUT /vendor/products/:id` | Sends `Idempotency-Key` header on creation; supports Draft save & Submit for Approval |
| Dynamic Admin Category Hierarchy & Attributes | Cascading pickers + `DynamicCategoryFieldsSection` | `GET /vendor/taxonomy`, `GET /vendor/taxonomy/fields/:childCategoryId` | Re-fetches schema on `childCategoryId`, `productTypeId`, `newLaunchCollectionId` change |
| Product Image Upload (3–8 photos) | `ProductImagesEditor` using `VendorFileUploadService` | `POST /vendor/products/upload-image` | Enforces JPG/PNG/WEBP, <=5 MB, 200..6000 px dimensions, primary photo selection & reorder |
| Real-time status & taxonomy sync | Socket.IO `/realtime` listener (`product.approved`, `product.rejected`, `product.submitted`, `product.suspended`, `taxonomy.published`) | Socket.IO `/realtime` | Refreshes product list, detail & taxonomy cache automatically |

---

## 2. Investigated Historical Defect Audit (`SKU-BLR-6166` / `electrical wires and cables`)

As required by the Phase 6 audit, we inspected the entire pipeline from Vendor submission -> MongoDB/store persistence -> Company Admin `ProductApprovalsPage` -> Customer catalog sync:

1. **Prefix Verification**: `SKU-BLR-<4digits>` matches the default auto-SKU generator in `VendorProductsPage.tsx` (`SKU-BLR-${Math.floor(1000 + Math.random() * 9000)}`).
2. **Backend Submission & Admin Retrieval Check**:
   - `VendorController.createProduct` (`vendor.controller.ts`) sets `approvalStatus = isDraft ? 'DRAFT' : 'PENDING_APPROVAL'`, assigns `tenantId = vendor.tenantId || DEFAULT_TENANT_ID`, persists to `PlatformProductModel`, and emits `product.submitted`.
   - `CompanyAdminController.listProductApprovals` (`GET /company-admin/products/approvals`) queries `companyAdminDataService.getTenantProducts(tenantId)` and filters using `isProductPendingApproval(p)` (`approvalStatus === 'PENDING_APPROVAL' || revisionStatus === 'PENDING_APPROVAL' || hasPendingChanges === true`).
   - Approved products with `pendingRevision` staged edits also appear in Admin Approvals.
3. **Verified Residual Bugs Found & Fixed in `vendor.controller.ts`**:
   - **Bug A (`updateProduct` `isActive` toggle ignored)**: `updateProduct` destructured `isActive: _ignoreActive` out of `body` and unconditionally wrote `existing.isActive = existing.approvalStatus === 'APPROVED' ? existing.isActive !== false : false;`, preventing vendors from toggling `isActive` (`Active` <-> `Inactive`) on already-`APPROVED` products. **Fixed** so approved non-suspended products honor `Boolean(requestedIsActive)` while unapproved products stay `isActive: false`.
   - **Bug B (`deleteProduct` array re-binding)**: `deleteProduct` reassigned `vendorProducts = vendorProducts.filter(...)`, breaking shared module bindings instead of mutating in place via `splice`. **Fixed** to splice in place.
   - **Bug C (Missing operational/suspension guard on image upload / detail / update / delete)**: `uploadVendorProductImage`, `getProductById`, `updateProduct`, and `deleteProduct` did not call `assertOperationalVendor(vendor)`, and `createProduct` only checked `!isDraft` rather than blocking suspended/disabled accounts from creating drafts. **Fixed** so suspended/deactivated or non-approved vendors are consistently blocked.

---

## 3. Navigation & Access Control Boundaries

- Operational vendor check: Only `APPROVED` / `ACTIVE` vendors may enter `/products`, `/products/new`, `/products/:productId`, `/products/:productId/edit` (`RouteGuards`). Pending/Rejected/Draft/Suspended KYC accounts remain restricted to KYC/status screens.
- Phase 6 strictly excludes bulk Warehouse CRUD (Phase 8), dedicated Inventory ledger adjustment endpoints (`POST /vendor/inventory/adjust`, Phase 7), Orders (Phase 9), Fulfilment (Phase 10), and Settlements (Phase 11).
