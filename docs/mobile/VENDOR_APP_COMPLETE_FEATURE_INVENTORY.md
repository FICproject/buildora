# BUILDORA 60 Vendor App — Complete Feature Inventory (Phase 16)

Complete inventory audited directly from source code across `apps/vendor-web/src/App.tsx`, `apps/vendor-web/src/layouts/VendorSidebar.tsx`, `apps/vendor-web/src/pages/**`, and `mobile/vendor-app/lib/**`.

## 1. Authentication, Registration & Lifecycle Gates (Phases 2–4)
1. **Splash & Startup Warmup** (`SplashScreen`, `/splash`)
2. **First-Time Onboarding Tour** (`OnboardingScreen`, `/welcome-onboarding`)
3. **Password Login & OTP Login** (`VendorLoginScreen`, `/login`)
4. **Forgot Password & OTP Reset** (`ForgotPasswordScreen`, `/forgot-password`)
5. **Registration Wizard Steps 1–5 + Draft Save** (`VendorRegisterScreen`, `KycWizardScreen`, `/register`, `/kyc-wizard`)
6. **KYC Document Vault, Replace, Upload & History** (`VendorKycSectionWidget`, `VendorKycDocumentsScreen`, `/kyc-intro`, `/business-profile/kyc`)
7. **Status Hold, Rejection Appeals & Suspension Restriction Gates** (`ApplicationStatusScreen`, `RejectionDetailsScreen`, `AccountRestrictedScreen`, `RegistrationReviewScreen`)

## 2. Core Operations & Storefront Commerce (Phases 5–10 & 15)
8. **Vendor Dashboard & Analytics Summary** (`VendorDashboardScreen`, `/dashboard`)
9. **Product Catalog, Search, Filters & Details** (`VendorProductsScreen`, `VendorProductDetailScreen`, `/products`, `/products/:productId`)
10. **Product Wizard (Create, Edit, Draft, Submit, Resubmit, Images, Specs, Variants, Highlights, FAQs)** (`VendorProductWizardScreen`, `/products/new`, `/products/:productId/edit`)
11. **Inventory Control, Warehouse Stock & Stock Movement Ledger** (`VendorInventoryScreen`, `VendorInventoryDetailScreen`, `VendorWarehouseStockScreen`, `VendorStockHistoryScreen`, `/inventory*`)
12. **Warehouse & Dispatch Location Management** (`VendorWarehousesScreen`, `VendorWarehouseDetailScreen`, `VendorWarehouseFormScreen`, `/warehouses*`)
13. **Pricing, Bulk Tiers & Promotional Offers** (`VendorPricingOffersScreen`, `/pricing-offers`)
14. **New Launches Spotlight** (`VendorNewLaunchesScreen`, `/new-launches`)
15. **Order Queue, Details, Accept & Reject** (`VendorOrdersScreen`, `VendorOrderDetailScreen`, `/orders*`)
16. **Order Fulfilment Pipeline (Prepare -> Picking -> Packing -> Ready for Pickup & Dispatch Assignment)** (`VendorFulfilmentScreen`, `VendorOrderPreparationScreen`, `/delivery`, `/orders/:orderId/prepare`)
17. **Returns & Inspections (Approve/Refund/Restock or Reject)** (`VendorReturnsScreen`, `/returns`)
18. **Customer Directory & Product Reviews/Replies** (`VendorCustomersScreen`, `/customers`)

## 3. Finance, Reporting, Notifications, Profile & Support (Phases 11–15)
19. **Payments, Balances, Commissions, Withdrawals & Masked Bank Details** (`VendorEarningsScreen`, `VendorSettlementDetailScreen`, `/earnings*`)
20. **GST Tax Invoices & A4 PDF Download** (`VendorInvoicesScreen`, `/invoices`)
21. **Reports & Analytics (Overview, Sales, Orders, Revenue, Products, Inventory, Warehouses, Cancellations/Refunds, Export)** (`VendorReportsScreen`, `/reports`)
22. **Notifications Inbox, Filters, Preferences & Verified Deep Links + Socket.IO Realtime** (`VendorNotificationsScreen`, `VendorNotificationDetailScreen`, `VendorNotificationPreferencesScreen`, `/notifications*`)
23. **Business Profile Hub, Logo Upload/Remove & Personal/Business Editor** (`VendorProfileHubScreen`, `VendorProfileEditScreen`, `/business-profile*`)
24. **App Settings (Light/Dark/System Theme, Dispatch SLA, App Info, Legal Policies, Licenses) & Privacy/Security (2FA, Change Password, Session/Closure Policy, Sign Out)** (`VendorSettingsScreen`, `VendorSecuritySettingsScreen`, `/settings*`)
25. **Support Centre, Admin-Managed Help/FAQs, Ticket Create/List/Detail/Attachments/Replies** (`VendorSupportCentreScreen`, `VendorHelpFaqsScreen`, `VendorCreateTicketScreen`, `VendorTicketDetailScreen`, `/support*`)

## 4. Blocked or Excluded Items
26. **Vendor Team & Staff RBAC (`/team`, `/settings` Tab 1)** — **Backend Blocked** (backend `/vendor/team*` endpoints in `vendor.controller.ts` mutate a shared module-level array without per-vendor isolation or sub-user authentication).
27. **Dev Admin Approval Helper (`/dev-admin/vendor-approvals`)** — **Not Applicable to Mobile** (internal web dev/QA test shortcut excluded from mobile production build).
