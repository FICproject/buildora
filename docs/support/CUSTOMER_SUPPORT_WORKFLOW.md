# BUILDORA 60 – Customer Support Workflow

## 1. Entry Points (`apps/customer-web`)
Customers can access Support through:
- Account navigation: `/account/support` and `/account/support/:ticketId`
- Direct support routes: `/support`, `/support/:ticketId`, `/support/tickets`, `/support/tickets/:ticketId`
- Order List cards (`apps/customer-web/src/pages/OrdersPage.tsx`): **Get Support** button linking to `/account/support?orderId=<orderId>&new=1`
- Order Detail footer and individual itemized product rows (`OrdersPage.tsx`): **Get Support on Order** and per-item **Get Support** linking with `orderId` & `productId` pre-populated.

## 2. Support Center Features (`apps/customer-web/src/pages/SupportPage.tsx`)
- **Status Tabs & Live Counts**: `My Support Tickets` (`ALL`), `Open`, `In Progress`, `Needs Info` (`WAITING_FOR_CUSTOMER`), `Resolved`, `Closed`, `Recently Updated`.
- **Help Search**: Filter tickets across ticket numbers, order numbers, categories, product names, and descriptions.
- **No Demo Data**: `useSupportStore.ts` syncs exclusively from `/api/v1/support/tickets` without pre-seeded fake tickets.

## 3. Ticket Creation Workflow
1. Client loads categories, issue types, contact metadata, and refund policy summary from `GET /api/v1/support/categories`.
2. Customer selects **Category** (A–F: Order Related, Product Related, Refund & Payment, Delivery Related, Account & Technical, Feedback & Other) and dependent **Issue Type**.
3. If the category or issue type relates to refunds/returns/payment reversals, a policy notice banner states that refunds undergo specialist review and are not auto-approved on submission.
4. Customer can optionally attach a real order from `useOrderStore`, choose a specific product item from that order, and enter **Affected Quantity** (`1 .. orderedQuantity`).
5. Customer sets **Priority** (`LOW`, `NORMAL`, `HIGH`, `URGENT`), **Preferred Contact Method** (`IN_APP`, `PHONE`, `WHATSAPP`, `EMAIL`), Subject, Description, and up to 3 evidence attachments (`PDF`, `JPG`, `JPEG`, `PNG`, `WEBP`, max 5 MB each uploaded via `POST /api/v1/support/attachments`).
6. Submitting sends `POST /api/v1/support/tickets` with idempotency protection against double submissions.

## 4. Conversation & Lifecycle Tracking
- Selecting a ticket fetches `GET /api/v1/support/tickets/:id` showing SLA target due time, linked order link (`/account/orders/:orderNumber`), linked product/quantity, attachments (fetched as authenticated Blobs via `GET /api/v1/support/attachments/:storageKey`), resolution summary, and message thread.
- Replying calls `POST /api/v1/support/tickets/:id/messages` (supports text and attachments). If the ticket was `WAITING_FOR_CUSTOMER`, `RESOLVED`, or `OPEN`, a customer reply automatically moves status to `IN_PROGRESS` (or `REOPENED` if previously resolved).
- Real-time Socket.IO event `support.ticket.updated` updates the thread live without page reload.
