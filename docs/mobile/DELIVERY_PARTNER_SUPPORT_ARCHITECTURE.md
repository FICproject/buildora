# BUILDORA 60 — Delivery Partner Phase 12: Support & Help Centre Architecture

## 1. Audited Backend Infrastructure & Reuse Strategy

1. **Shared Support Ticket Store (`dbStore.tickets` + `PlatformSupportTicketModel`):**
   - Phases 7 & 8 (`DeliveryPickupService`, `DeliveryCustomerService`) already persist Delivery Partner pickup/delivery incident tickets directly into `dbStore.tickets` and `PlatformSupportTicketModel` (`source: 'DELIVERY_PARTNER'`, `partnerId`, `vendorOrderId`, `orderNumber`, `ticketNumber`).
   - Company Admin Portal (`companyAdminDataService.getTenantSupportTickets(tenantId)` and `PATCH /api/v1/company-admin/tickets/:id`) already reads `dbStore.tickets` and resolves tickets.
   - **Audit Gap Resolved in Phase 12:**
     - Added partner-authenticated ticket CRUD + attachment endpoints (`/api/v1/delivery-partner/support/*`) inside existing `SupportModule` sharing `dbStore.tickets`, `PlatformSupportTicketModel`, and `uploads/support-attachments` storage validation (max 3 attachments per request, max 5 MB each, magic-byte verified `PDF/JPG/JPEG/PNG/WEBP`).
     - Updated `SupportController.onModuleInit()` so partner tickets (`source === 'DELIVERY_PARTNER'`) are also reloaded from `PlatformSupportTicketModel` on startup (not skipped by `!row.vendorId` when `partnerId` is set!).
     - Updated `CompanyAdminDataService.getTenantSupportTickets()` so multi-tenant partner/customer tickets are included by `tenantId`, and updated `CompanyAdminController.updateTicket()` (`PATCH /api/v1/company-admin/tickets/:id`) to notify the owning `DELIVERY_PARTNER` via `platformNotificationService.dispatch()`, record resolution replies into `ticket.messages[]`, and emit `support.ticket.updated` + `notification.created` over Socket.IO.

2. **Help Centre & FAQs (`ContentController`):**
   - Reuses existing published FAQ (`GET /api/v1/faqs?category=&q=`) and Knowledge Hub (`GET /api/v1/knowledge-hub`) APIs managed by Company Admin (`POST/PATCH/DELETE /company-admin/content/*`). Zero hardcoded policy text in Flutter.

3. **Strict Conversation Policy:**
   - Supports ticket-based conversation messages (`messages[]` with timestamps and optional sanitized attachments). Live WebSocket chat does not exist separately and is NOT invented.
   - Replies to `CLOSED` or `RESOLVED` tickets are blocked on both backend (`400 BadRequestException`) and Flutter UI unless reopened by Admin.
   - Partners cannot alter ticket status or priority once submitted.
