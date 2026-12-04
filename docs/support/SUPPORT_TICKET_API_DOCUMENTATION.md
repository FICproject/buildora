# BUILDORA 60 – Support Ticket API Documentation

Base URL prefix: `/api/v1` (requires `x-tenant-id` header for multi-tenant scoping; defaults to `tenant-buildora-blr`).

## 1. Customer Support Endpoints (`SupportController`)
| Method | Endpoint | Auth | Purpose |
| --- | --- | --- | --- |
| `GET` | `/support/categories` | Public / Customer | Fetch active Customer categories, issue types, priorities, contact info, attachment limits, and refund policy summary |
| `GET` | `/support/tickets` | Customer Bearer JWT | List customer’s own tickets (`status`, `category`, `issueType`, `search`, `page`, `limit`), returns `data`, `statusCounts`, `meta` |
| `GET` | `/support/tickets/:id` | Customer Bearer JWT | Get single owned ticket (internal notes stripped) |
| `POST` | `/support/attachments` | Customer Bearer JWT | Upload single attachment (`file` multipart field, max 5 MB, PDF/JPG/JPEG/PNG/WEBP signature validated) |
| `GET` | `/support/attachments/:storageKey` | Customer or Admin Bearer JWT | Stream attachment if requester owns file/ticket or caller is Admin |
| `POST` | `/support/tickets` | Customer Bearer JWT | Create Customer ticket (`Idempotency-Key` supported); validates order/product/affectedQuantity ownership |
| `POST` | `/support/tickets/:id/messages` | Customer Bearer JWT | Append customer reply & optional attachments |

## 2. Vendor Support Endpoints (`VendorController`)
| Method | Endpoint | Auth | Purpose |
| --- | --- | --- | --- |
| `GET` | `/vendor/support/categories` | Vendor Bearer JWT | Fetch active Vendor categories, issue types, priorities, statuses |
| `GET` | `/vendor/support/tickets` | Vendor Bearer JWT | List vendor’s own tickets with `statusCounts` and `meta` |
| `GET` | `/vendor/support/tickets/:id` | Vendor Bearer JWT | Get single owned vendor ticket (internal notes stripped) |
| `POST` | `/vendor/support/attachments` | Vendor Bearer JWT | Upload supporting file for vendor ticket/reply |
| `GET` | `/vendor/support/attachments/:storageKey` | Vendor or Admin Bearer JWT | Stream vendor support attachment with ownership verification |
| `POST` | `/vendor/support/tickets` | Vendor Bearer JWT | Create Vendor ticket (`relatedProductId`, `relatedOrderId`, `relatedWarehouseId`, `attachments`) |
| `POST` | `/vendor/support/tickets/:id/messages` | Vendor Bearer JWT | Append vendor reply & optional attachments |

## 3. Company Admin Support Endpoints (`CompanyAdminSupportController`)
| Method | Endpoint | Permission | Purpose |
| --- | --- | --- | --- |
| `GET` | `/company-admin/support/tickets` | `support:read` | Centralized Customer + Vendor queue with `items`, 9 `kpis`, `agents`, and `meta` |
| `GET` | `/company-admin/support/tickets/:id` | `support:read` | Enriched ticket detail (`ticket`, `customerInfo`, `vendorInfo`, `orderInfo`, `productInfo`) including `INTERNAL` notes |
| `PATCH` | `/company-admin/support/tickets/:id` | `support:manage` | Update `status`, `priority`, `assignedTo`, `resolutionNote`/`resolutionSummary` with validated transitions |
| `POST` | `/company-admin/support/tickets/:id/assign` | `support:manage` | Assign/unassign Admin team member (`assignedTo`) |
| `POST` | `/company-admin/support/tickets/:id/escalate` | `support:manage` | Escalate ticket (`status = ESCALATED`, `priority = URGENT`, escalation alert) |
| `POST` | `/company-admin/support/tickets/:id/reply` | `support:manage` | Post `EXTERNAL` (public) or `INTERNAL` (Admin-only) message and optional `nextStatus` |
| `GET` | `/company-admin/support/categories` | `support:read` | List all configured categories (`sourceType` optional filter) |
| `POST` / `PUT` | `/company-admin/support/categories` (`/:id`) | `support:manage` | Create or update support category & issue types |
| `GET` | `/company-admin/support/sla-configs` | `support:read` | List priority SLA targets |
| `PUT` | `/company-admin/support/sla-configs` (`/:priority`) | `support:manage` | Update priority SLA (`targetMinutes`/`resolutionHours`, `escalationMinutes`/`firstResponseHours`) |
| `GET` | `/company-admin/support/attachments/:storageKey` | `support:read` | Stream either customer (`sup-att-*`) or vendor attachment securely |

## 4. Legacy Compatibility Endpoints (`CompanyAdminController`)
- `GET /company-admin/support-notifications`
- `PATCH /company-admin/alerts/:id/read`
- `POST /company-admin/alerts/read-all`
- `PATCH /company-admin/tickets/:id` (delegates directly to `supportService.adminUpdateTicket`)
