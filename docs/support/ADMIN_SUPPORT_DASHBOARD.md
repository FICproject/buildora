# BUILDORA 60 – Centralized Admin Support Dashboard

## 1. Navigation & Access (`apps/company-admin-web`)
In `AdminLayout.tsx`, **Support & Alerts** exposes two sub-views:
- **Support Tickets** (`/support/tickets`, `/support/tickets/:ticketId`) — rendered by `AdminSupportTicketsPage.tsx`
- **Alerts & Templates** (`/support`) — rendered by `SupportNotificationsPage` (`TeamSupportSettingsPage.tsx`), with quick links directly into `/support/tickets/:id`.

## 2. Queue KPIs & Filtering (`GET /api/v1/company-admin/support/tickets`)
Top KPI strip displays live clickable counts:
1. `Total Tickets`
2. `New`
3. `Open`
4. `In Progress`
5. `Waiting Customer`
6. `Waiting Vendor`
7. `Escalated`
8. `Resolved`
9. `Overdue SLA`

Supported filters:
- Party source (`ALL`, `CUSTOMER`, `VENDOR`)
- Workflow status (`NEW`, `OPEN`, `IN_PROGRESS`, `WAITING_FOR_CUSTOMER`, `WAITING_FOR_VENDOR`, `ESCALATED`, `RESOLVED`, `CLOSED`, `REOPENED`)
- Priority (`URGENT`, `HIGH`, `NORMAL`, `LOW`)
- Category, Assigned Agent (`ALL`, `UNASSIGNED`, or active team member), Created/Updated date, Overdue flag, and text search (`ticketNumber`, subject, order number, customer/vendor/product name).

## 3. Ticket Workspace (`GET /api/v1/company-admin/support/tickets/:id`)
Opening a ticket automatically marks it viewed by Admin (`isViewedByAdmin = true`; `NEW` transitions to `OPEN`) and presents:
- **Requester Details**: Customer profile or Vendor store details (`customerInfo` / `vendorInfo`).
- **Linked Order, Split & Product Context**: Order summary link to `/orders?q=...`, sub-order fulfilment split (`orderInfo.subOrder`), product name & `affectedQuantity`, and warehouse context.
- **Refund Policy Flag**: If `refundRequested = true`, highlights `refundStatus` (`PENDING_REVIEW`) and reminds Admins to process eligible refunds manually via Payments & Finance.
- **Action Bar (`support:manage`)**:
  - Assign to any active tenant Admin team member (`POST .../assign`, including quick `Assign to Me`)
  - Change workflow status (`PATCH ...`) or priority
  - **Resolve Ticket** modal (records `resolutionSummary`)
  - **Escalate** modal (`POST .../escalate`, forces `ESCALATED` + `URGENT` + Admin escalation alert)
  - **Close** & **Reopen** controls.
- **Dual Reply Composer (`POST .../reply`)**:
  - **Public Reply (`visibility: 'EXTERNAL'`)**: Visible to Customer/Vendor, dispatches requester notification & optional automatic transition (`WAITING_FOR_CUSTOMER` / `WAITING_FOR_VENDOR` / `IN_PROGRESS` / `RESOLVED`).
  - **Internal Admin Note (`visibility: 'INTERNAL'`)**: Highlighted inside yellow `INTERNAL ONLY` cards in the Admin thread and strictly omitted from Customer/Vendor API responses.
- **Categories & SLA Configurator**: View all Customer & Vendor categories and tune priority SLA `targetMinutes` & `escalationMinutes` via `PUT /api/v1/company-admin/support/sla-configs/:priority`.
