# BUILDORA 60 Vendor App — Phase 15 Support & Remaining API Mapping

| Domain | Method & Backend Endpoint | Purpose | Auth / Ownership Enforcement |
|---|---|---|---|
| **Help Centre / FAQs** | `GET /api/v1/faqs?category=&q=` | Fetch published Admin-managed FAQs (`dbStore.faqs`) | Tenant header `X-Tenant-ID`, `isActive !== false` |
| **Knowledge Articles** | `GET /api/v1/knowledge-hub` | Fetch published knowledge articles | Tenant header `X-Tenant-ID`, `isPublished !== false` |
| **Support Tickets List** | `GET /api/v1/vendor/support/tickets` | List vendor's own tickets | `resolveStrictAuthenticatedVendor` (`t.vendorId === vendor.id`) |
| **Support Ticket Detail** | `GET /api/v1/vendor/support/tickets/:id` | Fetch single ticket + conversation | Strict vendor ownership check (`403` / `404` otherwise) |
| **Create Support Ticket** | `POST /api/v1/vendor/support/tickets` | Create ticket + notify Admin | Strict auth, duplicate recent submission guard, validates category/priority/subject/description, persists via `PlatformSupportTicketModel` |
| **Upload Ticket Attachment** | `POST /api/v1/vendor/support/attachments` & `GET /api/v1/vendor/support/attachments/:filename` | Secure file upload & authenticated fetch | `StorageService` KYC/support doc magic-byte + size validation (`<= 5 MB`), strictly vendor-scoped |
| **Send Ticket Reply** | `POST /api/v1/vendor/support/tickets/:id/messages` | Append vendor reply & emit real-time | Rejects `CLOSED` tickets (`400`), checks `t.vendorId === vendor.id` |
| **GST Invoices** | `GET /api/v1/vendor/invoices`, `GET /api/v1/vendor/invoices/:id`, `GET /api/v1/vendor/invoices/:id/pdf` | List invoices, detail & A4 PDF bytes | Strict `vendor.id` check (`403` if foreign invoice) |
| **Returns & Inspections** | `GET /api/v1/vendor/returns`, `GET /api/v1/vendor/returns/:id`, `PUT /api/v1/vendor/returns/:id/status` | Inspect returns, refund & restock or reject | Strict `vendor.id` check + atomic inventory restock & movement log |
| **Bulk Pricing Tiers** | `GET /api/v1/vendor/products/:id/bulk-pricing`, `PUT /api/v1/vendor/products/:id/bulk-pricing` | Configure tiered B2B bulk pricing | Strict `vendor.id` ownership, validates `minQuantity >= 2` and `unitPrice < basePrice` |
| **Promotions & Offers** | `GET /api/v1/vendor/promotions`, `POST /api/v1/vendor/promotions`, `PUT /api/v1/vendor/promotions/:id/status` | Create & pause/activate promo deals | Strict `vendor.id` ownership + date/value validation |
| **New Launches** | `GET /api/v1/vendor/new-launches`, `POST /api/v1/vendor/new-launches/:id`, `DELETE /api/v1/vendor/new-launches/:id` | Spotlight products in New Launches | Hardened with `resolveStrictAuthenticatedVendor` & `prod.vendorId === vendor.id` |
| **Customers Directory** | `GET /api/v1/vendor/customers` | B2B buyers derived from vendor orders | Strict `vendor.id` order scope |
| **Product Reviews** | `GET /api/v1/vendor/reviews`, `POST /api/v1/vendor/reviews/:id/reply` | View buyer reviews & post vendor reply | Strict `vendor.id` / product ownership check |
