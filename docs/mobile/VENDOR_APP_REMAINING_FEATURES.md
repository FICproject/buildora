# BUILDORA 60 Vendor App — Phase 15 Remaining Features Status

All backend-ready remaining Vendor Website features identified during the Phase 15 Mandatory Audit have now been **implemented and verified**:

1. **Support Centre, Help & FAQs, Support Tickets & Communication** (`lib/features/support/`) — **Complete**
2. **GST Tax Invoices & A4 PDF Download** (`vendor_invoices_screen.dart`) — **Complete**
3. **Returns & Inspections (Approve/Refund/Restock or Reject)** (`vendor_returns_screen.dart`) — **Complete**
4. **Pricing, Bulk Tiers & Promotional Offers** (`vendor_pricing_offers_screen.dart`) — **Complete**
5. **New Launches Spotlight** (`vendor_new_launches_screen.dart`) — **Complete**
6. **Customers Directory & Product Reviews/Replies** (`vendor_customers_screen.dart`) — **Complete**
7. **Support & Remaining Route Deep Links** (`notifications_api_service.dart`, `app_router.dart`) — **Complete**

## Remaining Backend Dependency (Blocked)
- **Vendor Team & Staff RBAC (`/team`)**: Backend endpoints `@Get('team')`, `@Post('team/invite')`, `@Put('team/:id/role')`, `@Delete('team/:id')` in `vendor.controller.ts` mutate an unauthenticated module-level `vendorEmployees` array rather than a per-vendor MongoDB collection or sub-user auth table. Requires multi-user sub-account authentication & `vendorId` isolation before mobile implementation.
