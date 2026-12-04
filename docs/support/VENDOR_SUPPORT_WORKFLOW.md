# BUILDORA 60 – Vendor Support Workflow

## 1. Overview & Entry Point (`apps/vendor-web`)
Authenticated Active/Approved Vendors access partner support at `/support` and `/support/:ticketId` (`apps/vendor-web/src/pages/support/VendorSupportPage.tsx`).

## 2. Dashboard Capabilities
- **Status Filter Tabs**: `All Tickets`, `Open`, `In Progress`, `Waiting for Admin`, `Action Needed` (`WAITING_FOR_VENDOR`), `Resolved`, `Closed`, `Recently Updated`.
- **Category & Keyword Filtering**: Filter by configured Vendor categories and search across ticket numbers, order numbers, SKUs/products, and warehouse names.

## 3. Vendor Categories & Issue Types (`GET /api/v1/vendor/support/categories`)
Structured Vendor support categories:
- **A. Account & Onboarding** (`KYC_VERIFICATION`, `BANK_ACCOUNT_UPDATE`, `GST_COMPLIANCE`, `PROFILE_CHANGES`)
- **B. Product & Catalog** (`PRODUCT_APPROVAL_DELAY`, `PRODUCT_REJECTION_CLARIFICATION`, `CATEGORY_MAPPING_ISSUE`, `BULK_UPLOAD_ERROR`)
- **C. Orders & Fulfillment** (`ORDER_DISPATCH_ISSUE`, `ORDER_CANCELLATION_DISPUTE`, `RETURN_PICKUP_PROBLEM`, `DAMAGED_RETURN_DISPUTE`)
- **D. Payments & Settlements** (`PAYOUT_DELAY`, `COMMISSION_DISCREPANCY`, `INVOICE_TDS_ISSUE`, `BANK_SETTLEMENT_FAILURE`)
- **E. Dark Store & Inventory** (`STOCK_SYNC_ERROR`, `LOW_STOCK_DISCREPANCY`, `WAREHOUSE_PICKUP_ISSUE`)
- **F. Delivery & Logistics** (`DELIVERY_PARTNER_NO_SHOW`, `VEHICLE_ALLOCATION_ISSUE`, `WEIGHT_OR_DAMAGE_CLAIM`)
- **G. Technical & Platform** (`DASHBOARD_LOGIN_ISSUE`, `APP_API_ERROR`, `PORTAL_BUG_REPORT`)

## 4. Raising & Managing Tickets
1. Vendor opens **Raise New Support Ticket**, chooses Category + Issue Type, Priority (`LOW`, `NORMAL`, `HIGH`, `URGENT`), Preferred Contact Method (`IN_APP`, `PHONE`, `EMAIL`), and optional linked **Product** (`vendorApi.getProducts()`), **Order** (`vendorApi.getOrders()`), or **Warehouse** (`vendorApi.getWarehouses()`).
2. Vendor can upload up to 3 supporting documents/screenshots (`POST /api/v1/vendor/support/attachments`, max 5 MB each).
3. `POST /api/v1/vendor/support/tickets` creates the unified ticket, notifies Company Admin immediately (alert bell + notification + Socket.IO `support.ticket.created`), and stores audit metadata.
4. Vendor views Company Admin public replies and replies via `POST /api/v1/vendor/support/tickets/:id/messages`. Internal Admin investigation notes are stripped server-side (`sanitizeTicketForRequester`).
5. Socket.IO listener in `apps/vendor-web/src/services/realtime.ts` listens for `support.ticket.updated` and refreshes the ticket thread automatically.
