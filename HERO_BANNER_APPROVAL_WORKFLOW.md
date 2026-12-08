# BUILDORA 60 – Hero Banner Approval Workflow & Security Model

## 1. Roles & Permissions

| Actor | Capabilities | Server-Side Enforcement |
| :--- | :--- | :--- |
| **Company Admin** | Create/edit/publish/unpublish/delete platform banners (auto-`APPROVED`); review Vendor Banner Approval Queue (`Approve`, `Reject` with reason, `Request Changes` with feedback, `Publish` / `Unpublish`); reorder `position`, toggle `isActive`, edit schedules; view full audit history. | `requireAdmin(authHeader, 'content:publish', headerTenantId)` |
| **Vendor (Verified / Operational)** | Create draft or submit Hero Banner proposals (`PENDING`); view **only their own** vendor banners (`vendorId === vendor.id`); upload/replace Desktop + Mobile banner images; view approval status, rejection reason, or change-request notes; edit and resubmit `DRAFT`, `CHANGES_REQUESTED`, `REJECTED`, or `APPROVED`/`PUBLISHED` banners (editing an `APPROVED`/`PUBLISHED` banner automatically reverts `approvalStatus` to `PENDING` and `status` to `DRAFT` until Admin re-approves); delete own unapproved drafts. | `resolveStrictAuthenticatedVendor(authHeader)` + `assertOperationalVendor(vendor)` + ownership check (`item.vendorId === vendor.id`) |
| **Customer (Web & Mobile)** | Read-only access to live, active, within-schedule `APPROVED` + `PUBLISHED` banners via `GET /api/v1/content/storefront` and `GET /api/v1/config/store`. | Public endpoints return strictly filtered `getPublishedStorefrontContent(tenantId)` |

---

## 2. Lifecycle & Status Transitions

Two coordinated status dimensions govern every `BANNER`:
- **`approvalStatus`**: `'DRAFT' | 'PENDING' | 'APPROVED' | 'REJECTED' | 'CHANGES_REQUESTED'`
- **`status`** (publication state): `'DRAFT' | 'PUBLISHED' | 'UNPUBLISHED'`

### Valid Workflows

#### A. Admin-Authored Banners
1. Admin creates banner -> `submittedByRole: 'ADMIN'`, `approvalStatus: 'APPROVED'`, `status: 'DRAFT'` (or `'PUBLISHED'` on explicit Publish).
2. Admin can directly `PUBLISHED` / `UNPUBLISHED`, reorder `position`, toggle `isActive`, or edit without external approval.

#### B. Vendor-Submitted Banner Proposals
```
[Vendor Saves Draft]
   └── approvalStatus: DRAFT, status: DRAFT
          │
          ▼ (Vendor submits for review)
[PENDING] (approvalStatus: PENDING, status: DRAFT, submittedAt set)
   ├──▶ Admin: Approve (& optionally Publish immediately)
   │       └── approvalStatus: APPROVED, status: PUBLISHED (or DRAFT until Publish), reviewedBy, reviewedAt
   │
   ├──▶ Admin: Request Changes (mandatory notes)
   │       └── approvalStatus: CHANGES_REQUESTED, status: DRAFT, changeRequestNotes, reviewedBy
   │              └── Vendor edits & resubmits ──▶ PENDING
   │
   └──▶ Admin: Reject (mandatory reason)
           └── approvalStatus: REJECTED, status: DRAFT, rejectionReason, reviewedBy
                  └── Vendor edits & resubmits ──▶ PENDING
```

### Mandatory Security Guardrails
1. **No Self-Approval**: Vendor endpoints ignore/strip client-supplied `approvalStatus: 'APPROVED'` or `status: 'PUBLISHED'`. Submitting a proposal forces `approvalStatus = 'PENDING'` and `status = 'DRAFT'`.
2. **Edit Invalidation Rule**: If a vendor edits an `APPROVED` or `PUBLISHED` banner, the server immediately resets `approvalStatus = 'PENDING'`, `status = 'DRAFT'`, clears `publishedAt`, and records an audit entry (`REAPPROVAL_REQUIRED_ON_VENDOR_EDIT`), removing it from the customer storefront until Admin re-approves.
3. **Mandatory Review Reasons**: Admin `reject` requires non-empty `reason`; Admin `request-changes` requires non-empty `notes`.
4. **CTA Destination Allowlist for Vendors**: Vendor-submitted banners may only target approved storefront routes (`/products`, `/deals`, `/new-launches`, `/categories/:slug`, `/order-materials`, `/bulk-quote`, or vendor store catalogue filter paths `/products?vendorId=...`). Arbitrary external `http://` phishing links, `javascript:` URIs, or admin routes are rejected on both client and backend.
5. **Audit Trail**: Every banner carries `auditHistory[]` recording `{ action, actorId, actorName, actorRole, timestamp, fromApprovalStatus, toApprovalStatus, fromStatus, toStatus, reasonOrNotes }` AND writes to global `CompanyAuditLog` + `platformNotificationService` + `realtimeBus`.
