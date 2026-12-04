# BUILDORA 60 – Support Ticket System Architecture

## 1. Overview
BUILDORA 60 uses a **centralized, multi-party support ticket platform** connecting three portals through a single NestJS backend service (`SupportService`) and shared persistence schemas:

- **Customer Support Center** (`apps/customer-web`): Accessible at `/support`, `/support/:ticketId`, `/account/support`, `/account/support/:ticketId`, and directly from order/item rows in `OrdersPage.tsx`.
- **Vendor Support Center** (`apps/vendor-web`): Accessible at `/support` and `/support/:ticketId`.
- **Company Admin Centralized Support Desk** (`apps/company-admin-web`): Accessible at `/support/tickets`, `/support/tickets/:ticketId`, and alerts/templates at `/support`.

## 2. Backend Module Layout
| Layer | File | Responsibility |
| --- | --- | --- |
| Core Service | `services/backend/api/src/modules/support/services/support.service.ts` | Unified ticket CRUD, configurable categories & SLAs, status transition guardrails, order/product/vendor validation, `INTERNAL` vs `EXTERNAL` filtering, alert/notification dispatch, audit logging |
| Customer Controller | `services/backend/api/src/modules/support/controllers/support.controller.ts` | `/api/v1/support/*` endpoints (JWT customer auth, attachment upload/download, ticket create/list/detail/reply) |
| Vendor Controller | `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` | `/api/v1/vendor/support/*` endpoints (strict vendor JWT auth, category listing, ticket create/list/detail/reply, attachment upload/download) |
| Admin Controller | `services/backend/api/src/modules/company-admin/controllers/company-admin-support.controller.ts` | `/api/v1/company-admin/support/*` endpoints (`support:read` / `support:manage` RBAC, KPIs, multi-filter queue, assign, escalate, resolve/close/reopen, external/internal replies, category & SLA configuration, attachment viewer) |
| Legacy Notifications Compatibility | `services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts` | `/api/v1/company-admin/support-notifications`, `/alerts/:id/read`, `/alerts/read-all`, `/tickets/:id` (delegated to `supportService`) |
| Persistence Schemas | `services/backend/api/src/database/platform-persistence.service.ts` | `PlatformSupportTicketModel`, `PlatformSupportCategoryModel`, `PlatformSupportSlaConfigModel` |

## 3. High-Level Request & Event Flow
```mermaid
flowchart LR
  CW["Customer Web\n/support & /account/orders"] -->|REST + JWT| SC["SupportController\n/api/v1/support/*"]
  VW["Vendor Web\n/support"] -->|REST + JWT| VC["VendorController\n/api/v1/vendor/support/*"]
  CA["Company Admin Web\n/support/tickets"] -->|REST + Admin JWT| AC["CompanyAdminSupportController\n/api/v1/company-admin/support/*"]

  SC --> SS["SupportService"]
  VC --> SS
  AC --> SS

  SS --> MDB[("MongoDB\nplatform_support_tickets\nplatform_support_categories\nplatform_support_sla_configs")]
  SS --> PNB["PlatformNotificationService\n+ Admin Bell Alerts"]
  SS --> RT["RealtimeBus (Socket.IO /realtime)\nsupport.ticket.created\nsupport.ticket.updated"]
```

## 4. Design Invariants
1. **Single Source of Truth**: Customer and Vendor tickets normalize to `UnifiedSupportTicket` (`sourceType: 'CUSTOMER' | 'VENDOR' | 'DELIVERY_PARTNER'`) and persist to `PlatformSupportTicketModel` while syncing in-memory buckets (`dbStore.tickets`, `vendorSupportTickets`) for backward-compatible mobile APIs.
2. **Strict Party Isolation**: Customers only see their own tickets; Vendors only see their own tickets; Company Admins see tenant-scoped Customer + Vendor tickets.
3. **Internal Note Protection**: Messages with `visibility: 'INTERNAL'` are removed by `supportService.sanitizeTicketForRequester()` before any Customer or Vendor API response or Socket.IO payload is emitted.
4. **Financial Safety**: Raising a refund-related ticket flags `isRefundRequest` / `refundRequested = true` and `refundStatus = 'PENDING_REVIEW'`, displays policy guidance, and never mutates order status, payment status, or triggers automated refunds.
