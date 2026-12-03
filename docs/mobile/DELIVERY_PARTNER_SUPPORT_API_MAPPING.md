# BUILDORA 60 — Delivery Partner Phase 12: Support & Help Centre API Mapping

| Endpoint | Method | Auth | Request / Query | Response & Rules |
| :--- | :--- | :--- | :--- | :--- |
| `/api/v1/faqs` | `GET` | Public + `x-tenant-id` | `?category=&q=` | Returns active Admin-published FAQs (`isActive !== false`). |
| `/api/v1/knowledge-hub` | `GET` | Public + `x-tenant-id` | — | Returns published Help Centre guides (`isPublished !== false`). |
| `/api/v1/delivery-partner/support/categories` | `GET` | Partner JWT | — | Returns partner ticket categories (`ACCOUNT`, `KYC`, `ASSIGNMENT`, `PICKUP`, `DELIVERY`, `NAVIGATION`, `EARNINGS`, `TECHNICAL`, `OTHER`), allowed statuses (`OPEN`, `IN_PROGRESS`, `RESOLVED`, `CLOSED`), attachment rules, & tenant support contacts. |
| `/api/v1/delivery-partner/support/tickets` | `GET` | Partner JWT | `?status=&category=&search=&from=&to=&page=&limit=` | Paginated tickets where `ticket.partnerId === partner.id` (includes Phase 7/8 delivery issue tickets & Phase 12 tickets). |
| `/api/v1/delivery-partner/support/tickets/:id` | `GET` | Partner JWT | — | Returns full ticket thread (`403` if owned by another partner/customer, `404` if missing). |
| `/api/v1/delivery-partner/support/tickets` | `POST` | Partner JWT | `{ category, subject, description, orderId?, vendorOrderId?, priority?, attachments?, idempotencyKey? }` (+ `Idempotency-Key` header) | Validates order/assignment ownership if supplied, prevents duplicate submissions (idempotency key + 15s dedup), persists to `PlatformSupportTicketModel`, notifies Admin. Returns `{ success, duplicatePrevented?, data }`. |
| `/api/v1/delivery-partner/support/tickets/:id/messages` | `POST` | Partner JWT | `{ message, attachments? }` | Appends `DELIVERY_PARTNER` reply. Rejects `CLOSED` / `RESOLVED` tickets (`400 BadRequestException`), notifies Admin over Socket.IO. |
| `/api/v1/delivery-partner/support/attachments` | `POST` | Partner JWT | `multipart/form-data` (`file`) | Magic-byte verified (`PDF`, `JPG`, `JPEG`, `PNG`, `WEBP`, <= 5 MB). Tracks uploader ownership. |
| `/api/v1/delivery-partner/support/attachments/:storageKey` | `GET` | Partner JWT / Admin JWT | — | Downloads attachment ONLY if Admin or owning `partnerId`. Cross-partner download throws `403`. |
