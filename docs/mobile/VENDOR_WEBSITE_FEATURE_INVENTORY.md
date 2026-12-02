# BUILDORA 60 — Vendor Website Complete Feature Inventory

> **Phase 0 Deliverable (2/12)** | **Audited Source**: `apps/vendor-web/src/**` | **Total Modules Audited**: 23

This document catalogs every route, navigation item, page, tab, modal, drawer, filter, search, table, action, and validation rule present in `apps/vendor-web`.

---

## 1. Routes & Navigation Structure (`apps/vendor-web/src/routes/index.tsx`)

### A. Public, Authentication & Account Status Routes
| Route | Component | Layout | Access / Behavior |
|---|---|---|---|
| `/login` | `VendorLoginPage` | Standalone split-screen | Password + OTP login, Forgot Password modal, Dev-only quick accounts drawer |
| `/register`, `/vendor/register` | `VendorRegisterPage` | `VendorAuthLayout` | 5-step Vendor Registration Wizard (`?step=1..5&returnTo=review`) |
| `/forgot-password` | `VendorForgotPasswordPage` | `VendorAuthLayout` | 3-step OTP password recovery (`REQUEST_OTP` -> `VERIFY_AND_RESET` -> `SUCCESS`) |
| `/registration/review`, `/registration/review/:applicationId`, `/vendor/registration/review*` | `VendorReviewPage` | `VendorAuthLayout` | Final 5-section summary preview + declaration checkbox + submit |
| `/application-status`, `/application-status/:applicationId` | `VendorApplicationStatusPage` | `VendorAuthLayout` | Live status card (`SUBMITTED`, `UNDER_REVIEW`, `RESUBMISSION_REQUIRED`, `REJECTED`, `APPROVED`, `SUSPENDED`), KYC doc status & re-upload |
| `/rejection-details` | `VendorRejectionPage` | `VendorAuthLayout` | Rejection reason display + clarification notes + resubmit / edit wizard |
| `/account-restricted` | `VendorRestrictedPage` | `VendorAuthLayout` | Suspended account notice + Toll-free & email escalation links |
| `/dev-admin/vendor-approvals` | `DevAdminVendorApprovalPage` | Standalone | **DEV-ONLY** (`!import.meta.env.PROD`); excluded from production Vendor Mobile App |

### B. Protected Vendor Portal Routes (`ProtectedRoute` — requires `APPROVED` or `ACTIVE` status)
| Group (`VendorSidebar`) | Route(s) | Page Component | Page Title |
|---|---|---|---|
| **Overview** | `/dashboard` | `VendorDashboardPage` | Overview |
| **Catalog & Stock** | `/products` | `VendorProductsPage` | Products |
| **Catalog & Stock** | `/inventory` | `VendorInventoryPage` | Inventory |
| **Catalog & Stock** | `/warehouses` | `VendorWarehousesPage` | Warehouses |
| **Orders & Dispatch** | `/orders`, `/shipping` | `VendorOrdersPage` | Orders |
| **Orders & Dispatch** | `/quotations`, `/quotations/*`, `/bulk-orders` | Redirect to `/orders` | Orders |
| **Orders & Dispatch** | `/pricing-offers`, `/bulk-pricing` | `VendorPricingOffersPage` (`BULK_TIERS`) | Pricing & Offers |
| **Orders & Dispatch** | `/promotions` | `VendorPricingOffersPage` (`PROMOTIONS`) | Pricing & Offers |
| **Orders & Dispatch** | `/delivery` | `VendorDeliveryPage` | Delivery & Dispatch |
| **Orders & Dispatch** | `/customers` | `VendorCustomersPage` (`DIRECTORY`) | Customers |
| **Orders & Dispatch** | `/reviews` | `VendorCustomersPage` (`REVIEWS`) | Customers |
| **Finance & Account** | `/earnings` | `VendorEarningsPage` | Payments & Settlements |
| **Finance & Account** | `/invoices` | `VendorInvoicesPage` | Payments & Settlements |
| **Finance & Account** | `/reports` | `VendorReportsPage` | Reports & Analytics |
| **Finance & Account** | `/notifications` | `VendorNotificationsPage` | Notifications |
| **Finance & Account** | `/support` | `VendorSupportPage` | Support |
| **Finance & Account** | `/business-profile` | `VendorBusinessProfilePage` | Business Profile |
| **Finance & Account** | `/onboarding` | `VendorOnboardingPage` | Business Profile |
| **Finance & Account** | `/settings`, `/team` | `VendorSettingsPage` (`TEAM`) | Settings |
| **Secondary (Unlisted in Sidebar)** | `/returns` | `VendorReturnsPage` | Returns |
| **Secondary (Unlisted in Sidebar)** | `/new-launches` | `VendorNewLaunchesPage` | New Launches |

### C. Global Chrome (`VendorAppLayout` & `VendorHeader`)
- **Sidebar (`VendorSidebar.tsx`)**: Collapsible on desktop, drawer on mobile; displays `Orders` badge (`newOrders + accepted`) and `Notifications` badge (`unreadCount`); footer shows store name, email, and Sign Out button.
- **Header (`VendorHeader.tsx`)**:
  - Quick Search bar (shown on `/dashboard`, `/products`, `/orders`, `/inventory`): prefixes `ORD`/`BLD` route to `/orders?search=...`, otherwise `/products?search=...`.
  - Notification Bell dropdown: shows latest 4 notifications, unread badge, `Mark all read`, `View All` (`/notifications`), click item marks read & navigates to `actionUrl`.
  - Help icon -> `/support`.
  - Profile Dropdown -> `Business Profile`, `Settings`, `Sign Out`.
- **Action Required Banner (`VendorAppLayout.tsx`)**: Dismissible amber banner when `vendor.status === 'DRAFT' || 'PENDING_VERIFICATION'` linking to `/onboarding`.

---

## 2. Detailed Feature Inventory by Module

### Module A: Vendor Authentication & Status Routing
1. **Password Login (`VendorLoginPage`)**: Identifier (email or 10-digit mobile/+91), password with show/hide toggle, Forgot Password link, `ACCOUNT_LOCKED` (429) prompt to unlock via Forgot Password OTP.
2. **OTP Login (`VendorLoginPage`)**: Identifier input, `Send OTP` button with 60s cooldown, 6-digit OTP field, dev OTP hint banner (when backend exposes `devOtpHint`), `Verify and Login`.
3. **Forgot Password (`VendorForgotPasswordPage` + Login modal)**: 3 steps — request OTP by identifier, enter 6-digit OTP + new password with live 5-rule strength checklist (min 8 chars, uppercase, lowercase, digit, special char) + confirm password, success screen.
4. **Session Lifecycle (`useVendorAuthStore` + `apiClient`)**: Stores JWT + refresh token + cached profile; verifies `/vendor/auth/me` on protected route mount/navigation; auto-refreshes `401` via `/vendor/auth/refresh` (single-flight); dispatches logout on refresh failure; pings `/health` on auth mount.
5. **Status Gate Pages**:
   - `VendorApplicationStatusPage`: Refresh button, status explanation card (`SUBMITTED`, `UNDER_REVIEW`, `RESUBMISSION_REQUIRED`, `REJECTED`, `APPROVED`, `SUSPENDED`), admin reason card, copyable Application ID, store logo, masked phone, `VendorKycSection` (compact mode with real-time Socket.IO refresh), `Edit & Resubmit Application` CTA, `Go to Vendor Dashboard` CTA, `Sign Out`.
   - `VendorRejectionPage`: Compliance feedback card, 3 resolution guidelines, mandatory clarification notes textarea, `Edit Registration Wizard`, `Resubmit Application`.
   - `VendorRestrictedPage`: Suspension reason, compliance explanation, `tel:18006028453`, `mailto:compliance@buildora.in`, Store ID, `Sign Out`.

### Module B: 5-Step Vendor Registration Wizard & 4-Step Onboarding
1. **`VendorRegisterPage` (5 Steps)**:
   - **Step 1 (Account Info)**: Owner Full Name, Business Email + inline Send/Verify Email OTP, 10-digit Indian Mobile + inline Send/Verify Mobile OTP, Password + Confirm Password with strength rules -> `POST /vendor/registration/step1` (returns draft JWT).
   - **Step 2 (Business Info)**: Legal Business Name, Store Display Name, Business Type (`MANUFACTURER`, `DISTRIBUTOR`, `WHOLESALER`, `DEALER`, `RETAILER`, `OTHER`), Business Registration Type (`PRIVATE_LIMITED`, `PUBLIC_LIMITED`, `LLP`, `PARTNERSHIP`, `PROPRIETORSHIP`, `OTHER`), Year of Establishment, Website URL, Capabilities Description, Logo Upload (JPG/PNG/WEBP <= 5MB + magic-byte check -> `POST /vendor/registration/upload-logo`).
   - **Step 3 (Address & Dispatch Hubs)**: 6-digit Pincode with auto-lookup (`GET /vendor/pincode-lookup/:pincode` + India Post fallback), State, District, City, Locality selector / manual address toggle, Complete Registered Address, plus Multi-Warehouse list (`Add Warehouse` / `Remove Warehouse` inline).
   - **Step 4 (KYC & Tax Documents)**: Aadhaar (12 digits, masked toggle), PAN (10 chars), GST Status (`REGISTERED` / `NOT_REGISTERED` / `APPLIED`) + GSTIN (Mod-36 checksum warning) or ARN, MSME Status (`REGISTERED` / `NOT_REGISTERED` / `APPLIED`) + Udyam or Application Ref, conditional Trade License requirement (`isTradeLicenseRequired`), Upload cards (`AADHAAR_CARD`, `PAN_CARD`, `GST_CERTIFICATE`, `GST_ACKNOWLEDGEMENT`, `UDYAM_CERTIFICATE`, `MSME_ACKNOWLEDGEMENT`, `BUSINESS_REGISTRATION`, `AUTHORIZED_ID`, etc.) via `POST /vendor/registration/upload-doc-file` (PDF/JPG/PNG/WEBP <= 5MB) with in-app document preview modal.
   - **Step 5 (Bank & Compliance)**: Account Beneficiary Name, Bank Name, Account Number + Confirm Account Number (masked toggle), 11-char IFSC, Account Type (`CURRENT` / `SAVINGS`), Cancelled Cheque upload (`CANCELLED_CHEQUE`), Terms & Privacy checkboxes -> `PUT /vendor/registration/save-draft` -> `/registration/review`.
   - **Draft Resume & Step Return**: Auto-hydrates saved draft or `RESUBMISSION_REQUIRED` data; supports `?step=N&returnTo=review`.
2. **`VendorOnboardingPage` (4 Steps Post-Approval/Draft)**:
   - Step 1: Legal Name, Trade Name, GSTIN, PAN.
   - Step 2: Warehouse Street, City, Pincode, Primary Tenant Dark Store Hub selector.
   - Step 3: Beneficiary Name, Bank Name, Account Number, IFSC.
   - Step 4: Multi-select Supply Categories (from `/vendor/taxonomy`) + Summary Review -> `PUT /vendor/onboarding`.

### Module C: Vendor Dashboard (`VendorDashboardPage`)
1. **Header**: Title, subtitle, `Refresh` button (reloads analytics, orders, inventory, settlements, notifications).
2. **Row 1 — 6 KPI Cards**:
   - `Total Orders` (with growth %) -> `/orders`
   - `Total Sales` (₹ with growth %) -> `/reports`
   - `Total Products` (with growth %) -> `/products`
   - `Total Brands` (gold-highlighted border) -> `/reports?tab=BRANDS`
   - `Active Products` -> `/products?status=ACTIVE`
   - `Low Stock` -> `/inventory?status=LOW_STOCK`
3. **Row 2 — Interactive Analytics Charts**:
   - `OrdersOverviewCard`: `daily` / `weekly` / `monthly` / `yearly` granularity + custom start/end dates; bar click opens `AnalyticsDrilldownDrawer` (`GET /vendor/analytics/bucket-details`).
   - `SalesOverviewCard`: `daily` / `weekly` / `monthly` / `yearly` + custom dates; point click opens `AnalyticsDrilldownDrawer`.
4. **Row 3 — Catalog & Brand Insights**:
   - `ProductBrandOverviewCard`: Two interactive SVG donuts (Active vs Inactive Products, Active vs Inactive Brands) navigating to filtered lists.
   - `TopBrandsCard`: Ranked top brands by sales revenue; clicking navigates to `/products?brand=...`.
5. **Row 4 — Action Queues**:
   - `Orders Requiring Action`: Filters `NEW`, `ACCEPTED`, `READY_FOR_DISPATCH`; quick `Accept`, `Mark Ready`, and legacy `Dispatch` (note: `Dispatch` hits backend `403` guard!).
   - `Low Stock Alerts`: Lists `LOW_STOCK`/`OUT_OF_STOCK` items with `Restock` button (`/inventory?status=LOW_STOCK`).
6. **Row 5 — Recent Feeds**:
   - `Recent Orders` (5 rows), `Recent Payments` (5 rows), `Important Notifications` (4 items with click-to-mark-read & navigate).

### Module D: Product Management (`VendorProductsPage`)
1. **Catalog List & Filters**: Search (name, SKU, brand), Category dropdown, Status dropdown (`ALL`, `ACTIVE`, `INACTIVE`, `DRAFT`, `PENDING_APPROVAL`, `REJECTED`, `SUSPENDED`, `LOW_STOCK`, `OUT_OF_STOCK`), Brand filter (`?brand=`), Pagination, Refresh, Export CSV/JSON, Bulk Import modal (CSV/JSON upload), `Add Product`.
2. **Product Row Actions**: Approval status badge (`DRAFT`, `PENDING_APPROVAL`, `APPROVED`, `REJECTED`, `SUSPENDED` + rejection reason tooltip/banner), Active/Inactive toggle (`PUT /vendor/products/:id`), Edit (opens 5-step wizard), Delete (`ConfirmDialog` -> `DELETE /vendor/products/:id`).
3. **5-Step / 11-Section Add & Edit Product Wizard Modal**:
   - **Step 1 (Section 2 — Category & Product Type)**: Cascading selectors from `/vendor/taxonomy` (Desktop Navigation -> Main Category -> Child Category -> Product Type -> Optional New Launch Collection).
   - **Step 2 (Sections 1 & 3 — Basic Info, Brand, Specs & Variants)**: Product Name, Searchable Brand selector (with "+ Add Custom Brand"), Short Overview/Subtitle, Dynamic Category Attributes loaded from `/vendor/taxonomy/fields/:childCategoryId`, Simple vs Variant mode, Option Groups builder + template chips + Variant Matrix Generator (SKU, Price, MRP, Stock, Attribute map per variant).
   - **Step 3 (Sections 4 & 5 — Pricing, Tax & Stock)**: SKU, Pack/Unit, MRP, Selling Price (`<= MRP`), GST Rate slab (`0/5/12/18/28%`), MOQ, Available Stock, Low Stock Threshold, Dispatch Warehouse selector, Delivery Speed checkboxes (`ASAP_60`, `STANDARD`), Quick Bulk Tier discounts (`10+` & `50+` units).
   - **Step 4 (Sections 6–10 — Rich Media & Policies)**:
     - `ProductImagesSection`: 1–8 images (JPG/PNG/WEBP, min 200×200px, max 5MB), upload progress bar, set primary, reorder left/right, replace, delete.
     - `ProductRichContentSection`: Product Highlights list (add, reorder, max chars), Rich HTML Description editor (Bold/Italic/Underline/H2/H3/UL/OL/Clear Formatting, char counter), Product FAQs list (question/answer, reorder, delete).
     - `ProductReturnPolicySection`: 4 policy options (`RETURN_AND_EXCHANGE`, `RETURN_ONLY`, `EXCHANGE_ONLY`, `NO_RETURN_NO_EXCHANGE`), mandatory platform protection notice, return/exchange window days, eligibility conditions, accepted reasons chips, condition & packaging requirements, additional instructions, live preview.
   - **Step 5 (Section 11 — Preview & Submit)**: Full summary preview, `Save as Draft`, `Submit for Approval` / `Save & Submit Update` (uses `Idempotency-Key` header on create).

### Module E: Inventory Management (`VendorInventoryPage`)
1. **4 Summary KPIs**: Available Stock, Reserved Stock, Low Stock Items (clickable filter), Out of Stock (clickable filter).
2. **3 Tabs**:
   - `STOCK`: Search (name, SKU, category), Status dropdown (`ALL`, `IN_STOCK`, `LOW_STOCK`, `OUT_OF_STOCK`), paginated table (Product, SKU, Available, Reserved, Threshold, Status, `Adjust`).
   - `WAREHOUSES`: Warehouse-wise stock summary cards (SKUs, Available Units, Alerts).
   - `HISTORY`: Stock movement ledger (`GET /vendor/inventory/movements` — Date, Product/SKU, Type `INWARD`/`RETURN`/`DAMAGED`/`ADJUSTMENT`/`DISPATCH`, Quantity Delta, Balance After, Reason).
3. **Stock Adjustment Modal**: Adjustment Type (`ADD`, `SUBTRACT`, `SET`), Quantity, Reason, live Current vs Updated Stock preview -> `POST /vendor/inventory/adjust`.

### Module F: Warehouse Management (`VendorWarehousesPage`)
1. **Warehouse Cards**: Lists vendor-owned depots (`GET /vendor/warehouses`), showing Name, Pincode, Active badge, Address, Contact Person, Phone, Stock units, `Primary` badge, Edit & Delete (disabled on primary).
2. **Add / Edit Warehouse Modal**: Warehouse Name, Address, City, State, 6-digit Pincode, Manager Name, Manager Phone, `Set as Primary Warehouse` checkbox -> `POST/PUT /vendor/warehouses`.
3. **Delete Confirmation**: `DELETE /vendor/warehouses/:id` (backend auto-deactivates instead of deleting if referenced by historical orders/shipments).

### Module G: Order Management & Fulfilment (`VendorOrdersPage` + `OrderDetailsDrawer` + `VendorDeliveryPage`)
1. **8 Summary Cards + 9 Status Tabs**: `ALL`, `NEW`, `ACCEPTED`, `PREPARING`, `READY_FOR_PICKUP`, `PICKED_UP`, `OUT_FOR_DELIVERY`, `DELIVERED`, `REJECTED_CANCELLED`.
2. **Search & Filters**: Debounced search (Order #, customer, product, SKU), Status select, Date picker, Payment Status (`ALL`, `PAID`, `PENDING`, `FAILED`, `CANCELLED`, `REFUNDED`), Payment Method (`ALL`, `COD`, `RAZORPAY`, `UPI`, `CARD`, `NETBANKING`), `Reset Filters`, Pagination.
3. **Order Table & Actions**: 8 columns + `OrderDetailsDrawer` containing:
   - Status-driven Action Bar (`Accept Order`, `Reject Order`, `Start Preparing`, `Mark Ready for Pickup`; read-only banner for `READY_FOR_PICKUP` and post-pickup statuses).
   - Live inventory sufficiency warning & non-COD unpaid blocking warning.
   - **Section A**: Order Information (ID, Date, Vendor Order Ref, Status, Payment Status + Refund Status, Payment Method).
   - **Section B**: Customer Information (Name, Phone, Full Delivery Address, Pincode/City/State).
   - **Section C**: Ordered Products (Vendor Items Only — image, name, SKU, brand, variant/selected attributes, qty/unit, unit price, GST, line total, taxable subtotal, GST total, Vendor Order Total).
   - **Section D**: Live Stock & Reservation Status per item (`RESERVED`, `DEDUCTED`, `RELEASED`, `INSUFFICIENT`, `UNAVAILABLE`).
   - **Pickup Location & Delivery Partner Integration cards** (warehouse details + assigned rider/vehicle/partner or eligible partner count).
   - **Section E**: 8-step Vertical Order Timeline (`Order Placed` -> `Vendor Accepted` -> `Preparing` -> `Ready for Pickup` -> `Delivery Partner Assigned` -> `Picked Up` -> `Out for Delivery` -> `Delivered`, plus terminal `Rejected` / `Cancelled`).
   - **Section F**: GST Tax Invoice preview + `Download PDF` (`GET /vendor/invoices/:id/pdf`).
4. **Action Modals**:
   - **Reject Modal**: Mandatory reason (>= 3 chars) -> `POST /vendor/orders/:id/reject`.
   - **Ready for Pickup Modal**: Pickup warehouse selector (highlights eligible warehouses with mapped stock), mandatory checkboxes (`confirmItemsPrepared`, `confirmQuantitiesVerified`), optional notes -> `POST /vendor/orders/:id/ready-for-pickup`.
5. **Delivery & Dispatch Page (`VendorDeliveryPage`)**:
   - Tab `DISPATCH` & `HISTORY`: Dispatch tracking table (`GET /vendor/dispatches`). *(Note: Legacy "Assign Delivery" & "Mark Delivered" buttons conflict with backend `403` guards).*
   - Tab `SETTINGS`: Preparation Lead Time (mins), Daily Dispatch Cutoff Time, Primary Tenant Fulfillment Hub selector (`GET/PUT /vendor/delivery/settings`).

### Module H: Pricing, Bulk Tiers, Promotions & New Launches
1. **`VendorPricingOffersPage`** (also covers `/bulk-pricing` and `/promotions`):
   - **Tab `BULK_TIERS`**: Product selector, Base Price/MRP/Unit summary, dynamic Quantity Discount Tiers (`minQuantity >= 2`, `discountPercentage 1..50%`, auto-calculated `unitPrice`, strictly ascending quantities) -> `PUT /vendor/products/:id/bulk-pricing`.
   - **Tab `PROMOTIONS`**: Promo cards with status toggle (`ACTIVE`/`SCHEDULED`), Create Promotional Offer modal (Title, Description, `%`/`₹` Discount, Start/End dates, Offer Tagline) -> `GET/POST /vendor/promotions`, `PUT /vendor/promotions/:id/status`.
   - **Tab `PRICING`**: Read-only product & variant pricing matrix linking to `/products?search=...`.
2. **`VendorNewLaunchesPage`**: Grid of featured new-launch products, `Add Product` modal (eligible catalog products), remove confirmation (`GET/POST/DELETE /vendor/new-launches`).

### Module I: Returns & Inspections (`VendorReturnsPage`)
1. Status tabs (`ALL`, `REQUESTED`, `INSPECTION_PENDING`, `REFUNDED`, `REJECTED`), search (Order #, customer, SKU).
2. Return cards showing items, condition badge, refund total, `Inspect Return` button.
3. Inspection Modal: `Restock into Inventory` checkbox + optional rejection reason -> `Approve & Refund` (`REFUNDED`) or `Reject` (`REJECTED`) via `PUT /vendor/returns/:id/status`.

### Module J: Payments, Settlements & GST Invoices
1. **`VendorEarningsPage`**:
   - 4 Financial KPIs (`Total Sales`, `Available Balance`, `Pending Settlements`, `Completed Settlements`) from `/vendor/settlements/summary`.
   - Verified Bank Account card + `Request Payout` button (`POST /vendor/settlements/request-payout`).
   - Settlement & Transaction History table (`GET /vendor/settlements`) with click-to-open Settlement Details Modal (Order count, Gross Sales, Platform Commission, TDS/Tax deductions, Net Payout, UTR Reference, Print Receipt).
2. **`VendorInvoicesPage`**:
   - Immutable GST Tax Invoices ledger (`GET /vendor/invoices` — Invoice # / FY, Order #, Buyer & GSTIN, Supply Type Inter/Intra-State, Taxable, GST, Total, Status).
   - Legal Invoice Preview Modal (Supplier & Buyer details, HSN itemized breakdown, CGST/SGST/IGST, Amount in Words, Credit Notes) + `Download A4 PDF` (`GET /vendor/invoices/:id/pdf`).

### Module K: Reports & Analytics (`VendorReportsPage`)
1. Date range selector (`7d`, `30d`, `90d` / `monthly`), `Export CSV` button.
2. 4 Summary KPIs (Total Revenue, Total Orders, Average Order Value, Low/Out of Stock).
3. 6 Report Tabs: `SALES` (Daily Sales Trend bar chart + Category Breakdown progress bars), `BRANDS` (Filterable `ALL`/`ACTIVE`/`INACTIVE` + search + paginated brand contribution table), `ORDERS` (Order summary table), `PRODUCTS` (Top Performing Categories), `INVENTORY` (Inventory Health Report), `SETTLEMENTS` (Settlements Summary).

### Module L: Customers & Reviews (`VendorCustomersPage`)
1. **Tab `DIRECTORY`**: Search by name/company/pincode, customer table (Orders, Total Spend), Customer Details Drawer (Phone, Email, City/Pincode, GSTIN, Orders, Spend).
2. **Tab `REVIEWS`**: Average rating header, verified purchase review cards, star ratings, existing vendor reply or `Reply to Review` modal (`POST /vendor/reviews/:id/reply`).

### Module M: Notifications (`VendorNotificationsPage`)
1. Toolbar actions: `Mark All as Read`, `Clear Read Notifications`, `Clear All Notifications` (with `ConfirmDialog`).
2. Filters: Category tabs (`ALL`, `ORDER`, `STOCK`, `SETTLEMENT`) + Read status pills (`ALL`, `UNREAD`, `READ`).
3. Notification rows: Unread indicator dot & badge, relative/short timestamp, single `Mark as Read`, single `Clear` (with `ConfirmDialog`), tap row marks read & navigates to `actionUrl`.

### Module N: Business Profile, Settings, Team RBAC & Support
1. **`VendorBusinessProfilePage`**:
   - Business Logo upload/replace/remove (`POST /vendor/profile/upload-logo`, `PUT /vendor/profile`).
   - Editable Business Info (Store Name, Legal Name, Owner Name, Email, Phone, Constitution, Year Established, Website, Capabilities, Registered Address).
   - Read-only Masked Compliance IDs (Aadhaar, PAN, GST Status/GSTIN/ARN, MSME Status/Udyam/Ref) + full `VendorKycSection` (View, Download, Replace, Version & Audit History, Admin Additional Document Requests upload).
   - Editable Bank Details (`PUT /vendor/profile/bank` — resets verification to `PENDING` if account/IFSC changes).
   - Registered Warehouses summary linking to `/warehouses`.
2. **`VendorSettingsPage`**:
   - **Tab `TEAM`**: Team members table (`GET /vendor/team`), `Invite Member` modal (7 roles: `VENDOR_OWNER`, `VENDOR_ADMIN`, `CATALOG_MANAGER`, `INVENTORY_MANAGER`, `ORDER_MANAGER`, `FINANCE_MANAGER`, `SUPPORT_STAFF` + 6 granular permissions), Revoke member (`DELETE /vendor/team/:id`). *(Note: `VendorTeamPage.tsx` also contains a `Security Audit Trail` tab via `GET /vendor/team/audit-logs`, though `/team` routes to `VendorSettingsPage`.)*
   - **Tab `SECURITY`**: SMS 2FA toggle + Change Password (`PUT /vendor/settings/security`).
   - **Tab `NOTIFICATIONS`**: 4 preference toggles (`smsDispatch`, `whatsappDispatch`, `emailSettlement`, `stockWarning`) -> `PUT /vendor/settings/notifications`.
   - **Tab `HOURS`**: Read-only Operating Hours & Prep Lead Time / Cutoff summary.
3. **`VendorSupportPage`**:
   - Split Ticket List + Conversation Thread (`GET /vendor/support/tickets`, `POST /vendor/support/tickets/:id/messages`), Partner Helpline (`1800-419-6060`, Mon–Sat 8 AM–8 PM), `New Ticket` modal (Subject, 6 Categories, 4 Priorities, Description -> `POST /vendor/support/tickets`).
