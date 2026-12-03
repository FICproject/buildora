# BUILDORA 60 Vendor App — Parity Gap Analysis & Bug Log (Phase 16)

## 1. Bugs & Parity Gaps Discovered During Phase 16 Audit

### BUG-P16-01 (Severity: P0 – Security / Authorization)
- **Affected Application:** NestJS Backend API (`services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`)
- **Module:** Commerce, Fulfilment & Returns Authorization
- **Description:** Several mutation endpoints (`PUT /vendor/products/:id/bulk-pricing`, `PUT /vendor/orders/:id/status`, `POST /vendor/orders/:id/assign-delivery`, `PUT /vendor/returns/:id/status`, `POST /vendor/promotions`, `PUT /vendor/promotions/:id/status`, `POST /vendor/new-launches/:id`, `DELETE /vendor/new-launches/:id`, `POST /vendor/reviews/:id/reply`) verified JWT auth via `resolveStrictAuthenticatedVendor` without invoking `assertOperationalVendor(vendor)`, and several returned `404` instead of `403 ForbiddenException` when accessed with an ID belonging to a different vendor.
- **Root Cause:** Operational suspension guard was applied consistently across Orders/Inventory/Warehouses/Reports/Settlements, but omitted on Commerce/Promotions/Returns/Bulk Pricing helpers.
- **Fix Implemented:** Added `assertOperationalVendor(vendor)` on all listed operational mutation endpoints and added explicit `403 ForbiddenException` when referencing a resource owned by another vendor.
- **Status:** Fixed & verified by live `verify_phase16_parity_backend.ts`.

### BUG-P16-02 (Severity: P1 – Functional Parity Gap)
- **Affected Application:** Vendor Mobile App (`mobile/vendor-app/lib/features/commerce/presentation/screens/vendor_pricing_offers_screen.dart`)
- **Module:** Pricing & Offers (`Bulk Tiers` tab)
- **Description:** Unlike `apps/vendor-web/src/pages/pricing/VendorPricingOffersPage.tsx` (lines 89–150) where vendors can Add Tiers, Remove Tiers, and edit `minQuantity` / `discountPercentage` with validation (`minQuantity >= 2`, `1%..50%`, increasing quantity), the initial Phase 15 mobile `VendorPricingOffersScreen` displayed read-only bulk tier rows without inline quantity/discount editors or Add/Remove buttons.
- **Root Cause:** Simplified summary cards were created initially without full interactive tier controls.
- **Fix Implemented:** Added full Add Tier, Remove Tier, inline `minQuantity` & `discountPercentage` editors, live computed `unitPrice`, and exact web-parity validation (`minQuantity >= 2`, `1% <= discount <= 50%`, ascending tier quantities, `unitPrice < basePrice`).
- **Status:** Fixed & verified in `phase16_complete_parity_suite_test.dart`.

## 2. Historical Defect Audit (`SKU-BLR-6166` / `Electrical Wires and Cables`)
- Inspected `VendorController.createProduct`, `VendorController.submitProduct`, `CompanyAdminController.listProductApprovals`, `CompanyAdminController.approveProduct`, and `syncVendorProductToCustomerCatalog`.
- Executed live end-to-end test in `verify_phase16_parity_backend.ts` creating/submitting an Electrical Wires product (`SKU-BLR-6166`), verifying `PENDING_APPROVAL` hides it from Customer catalog and exposes it in Admin `GET /company-admin/products/approvals?status=PENDING_APPROVAL`, then approving via `PATCH /company-admin/products/:id/approve` and confirming live visibility in both Vendor API and Customer Storefront `GET /api/v1/products`.
- **Result:** Passed with zero synchronization regressions.

## 3. Documented Backend Dependency (Cannot Be Resolved Without New Multi-User Backend Design)
- **Team & Staff RBAC (`/team`)**: Existing `/vendor/team*` endpoints mutate a shared module-level `vendorEmployees` array in memory rather than isolating team records per `vendorId` and persisting sub-user credentials/sessions in MongoDB. Deferred cleanly per Phase 16 strict scope rule (do not fabricate fake per-vendor RBAC).
