# BUILDORA 60 Vendor App — Phase 15 Mandatory Vendor Website Feature Audit

Inspected source routes & pages in `apps/vendor-web/src/App.tsx`, `apps/vendor-web/src/layouts/VendorSidebar.tsx`, and `apps/vendor-web/src/pages/**`, compared directly against `mobile/vendor-app/lib/**`.

## Complete Feature Comparison Matrix

| Vendor Website Feature / Route | Mobile App Status (Pre-Phase 15) | Required Action in Phase 15 |
|---|---|---|
| `/login`, `/register`, `/forgot-password` (Auth, OTP, Reset) | **Complete** (Phase 3) | No duplicate implementation |
| `/kyc-intro`, `/kyc-wizard`, `/registration/review`, `/application-status`, `/rejection-details`, `/account-restricted` | **Complete** (Phase 3–4) | No duplicate implementation |
| `/onboarding` | **Complete** (Phase 2) | No duplicate implementation |
| `/dashboard` (KPIs, Brand summary, Pending orders, Low stock, Settlements, Recent notifications) | **Complete** (Phase 5) | Verify shortcuts; no duplicate rebuild |
| `/products` (Catalog list, Wizard create/edit, images, drafts, approval resubmit, toggles) | **Complete** (Phase 6) | Variant/Bulk-pricing management reinforced under `/pricing-offers` |
| `/inventory` (Location stock, adjustments, low-stock, movements, alerts) | **Complete** (Phase 7) | No duplicate implementation |
| `/warehouses` (Add/edit hub, default hub, active toggle, verification status, hub inventory) | **Complete** (Phase 8) | No duplicate implementation |
| `/orders`, `/shipping`, `/quotations`, `/bulk-orders` (Orders list, details, accept/reject) | **Complete** (Phase 9) | No duplicate implementation |
| `/delivery` (Vendor Fulfilment workflow: start preparing, picking, packing, ready for pickup, dispatch assign, SLA settings) | **Complete** (Phase 10 + Phase 14 Settings SLA) | Keep existing `VendorFulfilmentScreen` (`/delivery`) |
| `/earnings` (Payments Overview, Gross/Net, Pending/Available Balance, Settlements, Withdraw, Bank Details) | **Complete** (Phase 11) | Keep existing module; link Invoices |
| `/reports` (Overview, Sales, Products, Warehouses, Cancellations/Refunds Analytics) | **Complete** (Phase 12) | No duplicate implementation |
| `/notifications`, `/notifications/preferences`, `/notifications/:id` | **Complete** (Phase 13) | Enhance deep link support for `/support/:ticketId` & `/returns`, `/invoices` |
| `/business-profile`, `/settings` (Personal/Business edit, Logo, Tax/KYC view, Security 2FA/Password, Theme, Logout) | **Complete** (Phase 14) | Support Centre link already present in Profile/Settings/More menu |
| `/support` — **Support Centre, Help/FAQs, Tickets & Replies** (`VendorSupportPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** full Support Centre + FAQ (`/api/v1/faqs`) + Create/List/Detail/Reply Tickets (`/vendor/support/tickets*`) |
| `/invoices` — **GST Tax Invoices & A4 PDF Download** (`VendorInvoicesPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** Invoice ledger, legal tax breakdown preview & PDF download (`/vendor/invoices*`) |
| `/returns` — **Returns & Inspections (Approve/Refund/Restock or Reject)** (`VendorReturnsPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** Returns list, filters, item inspection & approve/reject workflow (`/vendor/returns*`) |
| `/pricing-offers`, `/bulk-pricing`, `/promotions` — **Bulk Pricing Tiers & Promotions** (`VendorPricingOffersPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** Bulk tier editor, promotional offers list/create/pause & quick price jump (`/vendor/products/:id/bulk-pricing`, `/vendor/promotions*`) |
| `/new-launches` — **New Launches Spotlight** (`VendorNewLaunchesPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** Featured products spotlight add/remove (`/vendor/new-launches*`) |
| `/customers`, `/reviews` — **Customers Directory & Verified Reviews/Replies** (`VendorCustomersPage.tsx`) | **Missing** (`PlaceholderFeatureScreen`) | **Implement** Buyer directory + details sheet + Reviews tab with reply modal (`/vendor/customers`, `/vendor/reviews*`) |
| `/team` — **Team & RBAC Table** (`VendorSettingsPage.tsx` Tab 1 / `VendorTeamPage.tsx`) | **Blocked / Shared Backend** | Document dependency cleanly: `/vendor/team` in `vendor.controller.ts` mutates shared in-memory `vendorEmployees` without per-vendor auth/persistence isolation |
| `/dev-admin/vendor-approvals` (`DevAdminVendorApprovalPage.tsx`) | **N/A** | Dev-only Admin test helper route; excluded from production vendor mobile app |
