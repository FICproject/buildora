# BUILDORA 60 – Support System Verification & Test Cases

All automated E2E backend API + RBAC + IDOR + realtime Socket.IO verification tests were executed against the compiled NestJS backend (`services/backend/api/dist/main.js` on isolated port `3105`) and all 4 monorepo builds passed.

## 1. Build Verification Results
- `services/backend/api`: `npm run build` (`tsc && node scripts/write-prod-entry.mjs`) — Exit Code `0`
- `apps/customer-web`: `npm run build` (`tsc && vite build`) — Exit Code `0`
- `apps/vendor-web`: `npm run build` (`tsc && vite build`) — Exit Code `0`
- `apps/company-admin-web`: `npm run build` (`tsc && vite build`) — Exit Code `0`

## 2. Executed End-to-End Integration Test Cases
| Test ID | Scenario | Expected & Verified Result |
| --- | --- | --- |
| `SUP-01` | Customer category & policy bootstrap (`GET /support/categories`) | Returns `200`, 6 Customer categories (`scat-cust-*`) with nested issue types + refund policy notice |
| `SUP-02` | Customer attachment upload (`POST /support/attachments`) | Validates PNG signature (`<= 5 MB`), returns `201` with `sup-att-*.png` storageKey |
| `SUP-03` | Cross-customer order linking prevention (`POST /support/tickets`) | Customer 2 attempting to link Customer 1's order receives `403 Forbidden` |
| `SUP-04` | Customer Refund ticket creation + order preservation + idempotency | Creates ticket (`201`), sets `refundRequested: true`, `refundStatus: 'PENDING_REVIEW'`, preserves original order status; retry with same `Idempotency-Key` returns `duplicatePrevented: true` with original ticket ID |
| `SUP-05` | Immediate Admin notification & realtime Socket.IO alert | Admin socket receives `support.ticket.created` and `/company-admin/support-notifications` contains alert for new `ticketNumber` |
| `SUP-06` | Cross-customer IDOR isolation (`GET /tickets/:id`, `POST /messages`, `GET /attachments/:key`) | Customer 2 receives `403 Forbidden` on all three operations |
| `SUP-07` | Admin RBAC read-only guard | `OPERATIONS_MANAGER` (`ops@buildora.in`) can `GET /company-admin/support/tickets` (`200`), receives `403` on `POST .../reply` |
| `SUP-08` | Internal Admin Note isolation (Customer) | Admin (`support@buildora.in`) posts `INTERNAL` note (`201`); Customer `GET /support/tickets/:id` omits the `INTERNAL` note completely |
| `SUP-09` | Customer full workflow & Socket.IO updates | Assign -> `WAITING_FOR_CUSTOMER` -> Customer reply (`IN_PROGRESS`) -> `RESOLVED` -> `CLOSED` -> `REOPENED` all pass and emit `support.ticket.updated` to Customer socket |
| `SUP-10` | Vendor category & attachment upload (`GET /vendor/support/categories`, `POST /vendor/support/attachments`) | Returns `200` with 7 Vendor categories (`scat-vnd-*`) and `201` on attachment upload |
| `SUP-11` | Vendor ticket submission + Admin alert + `INTERNAL` note isolation | Vendor creates ticket (`201`), Admin receives Socket.IO alert, Admin posts `INTERNAL` + `EXTERNAL` (`WAITING_FOR_VENDOR`); Vendor `GET` strips `INTERNAL` note; Vendor reply returns ticket to `IN_PROGRESS` and emits `support.ticket.updated` |
| `SUP-12` | Centralized Admin KPIs, filters, SLA update & attachment retrieval | `/company-admin/support/tickets` KPI totals and `?sourceType=VENDOR` filter work accurately; `PUT /company-admin/support/sla-configs/URGENT` updates `targetMinutes`; Admin downloads Customer attachment with `200` |
