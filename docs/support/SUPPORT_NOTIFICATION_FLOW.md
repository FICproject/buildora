# BUILDORA 60 – Support Notification & Realtime Flow

## 1. Notification Channels
Whenever a Customer or Vendor creates or updates a ticket, `SupportService` coordinates three synchronized notification mechanisms:

1. **Company Admin Bell Alerts** (`companyAdminDataService.notificationAlerts`):
   - `pushAdminBellAlert()` prepends an unread alert entry (`id`, `tenantId`, `type: 'SUPPORT_ESCALATION'`, `title`, `message`, `severity`, `ticketId`, `isRead: false`, `link: '/support/tickets?ticketId=...'`).
   - Surfaced directly in the top notification bell badge (`AdminLayout.tsx`) and `/support` (`SupportNotificationsPage`).

2. **Unified Platform Notifications** (`PlatformNotificationService`):
   - Admin notification dispatched with deduplication key (`dedupKey: 'new-ticket-admin-<id>'` or `'new-ticket-vendor-admin-<id>'`), action URL `/support/tickets?ticketId=<id>`, and persisted via `PlatformNotificationModel`.
   - Requester confirmation notification sent to `customerId` (linking to `/support/<id>`) or `vendorId` (linking to `/support?ticketId=<id>`).
   - Admin **External Reply** (`visibility === 'EXTERNAL'`) or **Status Transition** (`RESOLVED`, `CLOSED`, `WAITING_FOR_*`) dispatches a requester notification + real-time update. **Internal Notes (`visibility === 'INTERNAL'`) never notify Customers or Vendors.**

3. **Socket.IO Realtime Events (`/realtime` namespace via `RealtimeBus`)**:
   - `support.ticket.created` -> emitted to `tenant:<tenantId>:admin` immediately when Customer or Vendor creates a ticket. `AdminLayout.tsx` triggers an immediate toast popup & badge refresh, while `AdminSupportTicketsPage.tsx` refreshes the ticket queue.
   - `support.ticket.updated` -> emitted to Admin room + scoped `customer:<customerId>` or `vendor:<vendorId>` room upon status change, assignment, or public reply.
   - `notification.created` -> emitted for notification bell / inbox syncing across portals.
