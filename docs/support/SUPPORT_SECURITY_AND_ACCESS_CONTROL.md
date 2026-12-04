# BUILDORA 60 – Support Security & Access Control

## 1. Authentication & Role-Based Access Control (RBAC)
| Portal / Endpoint Group | Authentication Guard | Permission / Ownership Enforcement |
| --- | --- | --- |
| Customer Support (`/api/v1/support/*`) | `requireCustomer(authHeader)` | Signed Customer Bearer JWT; strictly enforces `ticket.customerId === cust.sub` on `GET /tickets/:id`, `POST /tickets/:id/messages`, and attachment downloads |
| Vendor Support (`/api/v1/vendor/support/*`) | `resolveStrictAuthenticatedVendor(authHeader)` | Signed Vendor Bearer JWT; strictly enforces `ticket.vendorId === vendor.id` on `GET /tickets/:id`, `POST /tickets/:id/messages`, and vendor attachment downloads |
| Company Admin Support (`/api/v1/company-admin/support/*`) | `companyAdminSecurityService.verifyAccessToken(authHeader)` + `assertTenantAccess` | Enforces `'support:read'` for `GET` endpoints and `'support:manage'` for `PATCH` / `POST` / `PUT` mutations and replies |

Permission matrix (`company-admin-security.service.ts`):
- `COMPANY_OWNER`: `*` (full read + manage)
- `COMPANY_ADMIN`, `SUPPORT_MANAGER`: `support:read`, `support:manage`
- `OPERATIONS_MANAGER`: `support:read` only (mutating actions return HTTP `403 Forbidden`)
- Other specialized roles without `support:read`: receive `403 Forbidden` on Support Admin endpoints.

## 2. IDOR & Reference Validation Protections
- **Cross-Order Protection**: Customers cannot link an `orderId` belonging to another customer (`403 Forbidden`).
- **Affected Quantity & Product Validation**: Product selection and `affectedQuantity` are validated against the customer’s linked order items and quantities.
- **Cross-Account Attachment Protection**: Uploading an attachment registers `(storageKey -> ownerId)`. Attempting to attach or download another account’s `storageKey` throws `403 Forbidden`.
- **Attachment File Validation**: Both Customer and Vendor attachment uploads verify file size (`<= 5 MB`), extension allowlist (`pdf`, `jpg`, `jpeg`, `png`, `webp`), and magic-byte signature (`detectKycDocumentSignature`).
- **Authorized File Retrieval**: Attachment `GET` endpoints require Bearer JWT headers (frontends fetch via authenticated `fetch` Blob URLs instead of exposing unauthenticated public links).

## 3. Internal Admin Note Stripping
`SupportService.sanitizeTicketForRequester()` strips every message with `visibility === 'INTERNAL'` as well as admin-only properties (`internalNotes`, `isViewedByAdmin`, `escalationReason`) before any Customer or Vendor response or realtime payload leaves the server.

## 4. Audit Logging
Every ticket creation, status/priority update, agent assignment, escalation, external reply, and internal note writes a tenant-scoped entry via `companyAdminDataService.recordAuditLog(...)`.
