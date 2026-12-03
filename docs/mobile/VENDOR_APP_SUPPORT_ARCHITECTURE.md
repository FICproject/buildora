# BUILDORA 60 Vendor App — Support Centre Architecture (Phase 15)

## 1. Feature Module Layout
```text
mobile/vendor-app/lib/features/support/
├── data/
│   ├── models/
│   │   └── support_models.dart           # SupportTicket, SupportMessage, SupportAttachment, FaqEntry, KnowledgeArticle models
│   ├── support_api_service.dart          # Dio adapter for /faqs, /knowledge-hub, /vendor/support/tickets*, attachments
│   └── support_repository.dart           # Interface & Remote repository handling validation, upload, pagination/filters
└── presentation/
    ├── providers/
    │   ├── support_providers.dart        # DI providers
    │   └── support_controller.dart       # Ticket list/filter/create/reply + FAQ search/filter + Socket.IO real-time listeners
    └── screens/
        ├── vendor_support_centre_screen.dart   # Support Hub: Quick actions, Guidelines, Helpline, FAQs & Recent Tickets
        ├── vendor_help_faqs_screen.dart        # Searchable Admin-managed Help Centre & FAQ Explorer (/faqs + /knowledge-hub)
        ├── vendor_create_ticket_screen.dart    # Ticket creation form with category, priority, optional entity link & attachment
        └── vendor_ticket_detail_screen.dart    # Conversation timeline, Admin replies, attachment view, reply box (blocked if CLOSED)

mobile/vendor-app/lib/features/commerce/        # Remaining Website Feature Modules
├── data/
│   ├── models/
│   │   └── commerce_models.dart          # VendorInvoiceModel, VendorReturnModel, VendorPromotionModel, BulkTierModel, VendorCustomerModel, VendorReviewModel
│   ├── commerce_api_service.dart         # Dio adapters for invoices, returns, bulk-pricing, promotions, new-launches, customers, reviews
│   └── commerce_repository.dart
└── presentation/
    ├── providers/
    │   └── commerce_controllers.dart
    └── screens/
        ├── vendor_invoices_screen.dart       # Invoices list + tax preview bottom sheet + PDF download/share
        ├── vendor_returns_screen.dart        # Returns queue + inspection approval/restock/reject modal
        ├── vendor_pricing_offers_screen.dart # Bulk tiers + Promotions + Catalog pricing tabs
        ├── vendor_new_launches_screen.dart   # Spotlighted New Launches add/remove
        └── vendor_customers_screen.dart      # Customer directory + Reviews & Reply tabs
```

## 2. Admin Portal Synchronization & Security
- Vendor tickets stored in `PlatformSupportTicketModel` (`platform_persistence.service.ts`) are shared directly between `VendorController` (`vendorSupportTickets`) and `CompanyAdminController` (`/api/v1/admin/support-notifications` and `PATCH /api/v1/admin/tickets/:id`).
- Replies by Company Admin push normalized message objects (`id`, `sender`, `senderRole: 'ADMIN'`, `text`, `timestamp`), dispatch a persisted notification (`recipientRole: 'VENDOR'`, `type: 'SUPPORT'`, `metadata: { ticketId: ticket.id }`), and emit `support.ticket.updated` + `notification.created` via `realtimeBus`.
- Vendor replies emit `notification.created` to Admin (`realtimeBus.emitToAdmin(...)`) and reject closed tickets (`400 BadRequestException`).
