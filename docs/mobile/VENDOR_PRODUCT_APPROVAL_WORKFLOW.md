# VENDOR PRODUCT APPROVAL WORKFLOW — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts`
> - `apps/company-admin-web/src/pages/ProductApprovalsPage.tsx`

---

## 1. Approval States & Transitions

| `approvalStatus` | `isActive` | `isSuspended` | `revisionStatus` | Display Status (`resolveVendorProductDisplayStatus`) | Meaning & Permitted Vendor Actions |
| --- | --- | --- | --- | --- | --- |
| `DRAFT` | `false` | `false` | `NONE` / null | `DRAFT` | Hidden from Admin Approvals & Customer Storefront. Can edit freely, upload images, Save Draft, Submit for Approval, or Delete. |
| `PENDING_APPROVAL` | `false` | `false` | `NONE` | `PENDING_APPROVAL` | Visible in Admin `ProductApprovalsPage`. Hidden from Customer Storefront until approved. Vendor can view details, adjust draft fields (remains `PENDING_APPROVAL`), or Delete. Vendor **cannot** self-approve (`approvalStatus` stripped server-side). |
| `APPROVED` | `true` | `false` | `NONE` / `APPROVED` | `ACTIVE` (or `OUT_OF_STOCK` if `stockCount == 0`) | Live on Customer Storefront. Vendor can toggle `isActive` (`Active <-> Inactive`), update `stockCount`, or submit catalog edits (creates staged `pendingRevision`). |
| `APPROVED` | `false` | `false` | `NONE` | `INACTIVE` | Hidden from Customer Storefront voluntarily by vendor. Can toggle back to `isActive: true` without Admin re-approval. |
| `APPROVED` | `true` / `false` | `false` | `PENDING_APPROVAL` | `ACTIVE` / `INACTIVE` + **Revision Pending** badge | Live version stays visible to customers while edited fields sit in `pendingRevision` (`hasPendingChanges: true`) awaiting Admin review. |
| `REJECTED` | `false` | `false` | `NONE` | `REJECTED` | Admin rejected product with `rejectionReason`. Preserves `rejectionHistory[]`. Vendor edits and submits -> transitions to `PENDING_APPROVAL`, clears current `rejectionReason`, pushes old remark into `rejectionHistory[]`, and emits `product.submitted`. |
| `ANY` | `false` | `true` | `ANY` | `SUSPENDED` | Suspended by Company Admin (`suspensionReason`). Product disabled (`isActive: false`); vendor cannot re-enable visibility until Admin unsuspend action. |

---

## 2. Security & Integrity Guarantees

1. **Zero Self-Approval**:
   - `VendorController.createProduct` forces `approvalStatus = isDraft ? 'DRAFT' : 'PENDING_APPROVAL'` and `isActive = false`.
   - `VendorController.updateProduct` strips `approvalStatus`, `approvedBy`, `approvedAt`, `rejectedBy`, `rejectedAt`, `isSuspended`, `pendingRevision` from request body.
   - Flutter never exposes Approve/Reject buttons and never sends `approvalStatus: 'APPROVED'`.
2. **Account Status Gate**:
   - Only `APPROVED` / `ACTIVE` vendors can submit products for approval (`!isDraft` fails `403` otherwise) and access `GET/PUT/DELETE /vendor/products` or `POST /vendor/products/upload-image`.
   - `SUSPENDED` / `DISABLED` vendors are blocked across all product endpoints (`403 ACCOUNT_SUSPENDED`).
3. **Cross-Vendor & Multi-Tenant Isolation**:
   - All product endpoints verify `prod.vendorId === vendor.id` (403 on cross-vendor edit/delete; 404 on cross-vendor detail lookup).
   - Taxonomy & Admin queue are scoped by `vendor.tenantId || DEFAULT_TENANT_ID`.
4. **Inactive Category Guard**:
   - Creating or resubmitting (`DRAFT` / `REJECTED`) with an inactive main/child/type category returns `400 BadRequestException`. Existing `APPROVED` products remain visible in Vendor App with an amber `Category Inactive` banner.
5. **Real-Time Event Synchronization**:
   - Socket.IO `/realtime` room events: `product.submitted`, `product.approved`, `product.rejected`, `product.suspended`, `inventory.updated`, `taxonomy.published`.
