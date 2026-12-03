# VENDOR WAREHOUSE VERIFICATION RULES — BUILDORA 60 MOBILE APP (PHASE 8)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts` (`@Get('warehouses')`, `@Post/Patch/Delete` returning `403 read-only`)

---

## 1. Verification Status & Security Boundaries

1. **Source of Truth**:
   - Vendors are prohibited from modifying verification metadata (`verificationStatus`, `verifiedBy`, `verifiedAt`, `rejectionReason`, `needsManualReview`). Both Flutter (`RemoteWarehouseRepository`) and NestJS (`VendorController`) strip these keys from write requests.
   - Company Admin Portal (`CompanyAdminController`) displays vendor warehouses in its directory (`GET /company-admin/warehouses`) while keeping Vendor Portal as the owner for warehouse CRUD.
2. **Supported Verification States on Mobile**:
   - `APPROVED` (default for verified vendor-owned dispatch depots when `needsManualReview === false`)
   - `PENDING_VERIFICATION` (displayed with Amber status badge & pending banner if backend flags `verificationStatus: 'PENDING_VERIFICATION'` or `needsManualReview === true`)
   - `REJECTED` (displayed with Danger badge, server `rejectionReason`, and `Edit & Resubmit` workflow that clears the stale remark on resubmission without setting `APPROVED`)
3. **Operational Dispatch Eligibility**:
   - `FulfilmentLifecycleService.resolveVendorPickupWarehouse(..., { requireActive: true })` blocks inactive/deactivated warehouses from being used for new pickups or dispatches.
