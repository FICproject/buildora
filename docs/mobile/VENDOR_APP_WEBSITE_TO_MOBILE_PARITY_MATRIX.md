# BUILDORA 60 Vendor App — Website to Mobile Feature Parity Matrix (Phase 16)

| Module / Feature | Website Route & Status | Mobile Screen & Route | Backend API Integration | Initial Audit | Final Parity Status |
|---|---|---|---|---|---|
| Vendor Authentication & OTP Login | `/login` · Verified | `VendorLoginScreen` (`/login`) | `POST /vendor/auth/login`, `/login-otp`, `/send-otp` | Complete | **Complete** |
| Vendor Registration & Pincode Lookup | `/register` · Verified | `VendorRegisterScreen` (`/register`) | `POST /vendor/registration/step1`, `/save-draft`, `GET /vendor/pincode-lookup/:pin` | Complete | **Complete** |
| Password Recovery | `/forgot-password` · Verified | `ForgotPasswordScreen` (`/forgot-password`) | `POST /vendor/auth/forgot-password/*` | Complete | **Complete** |
| KYC Wizard & Compliance Vault | `/application-status`, KYC section · Verified | `KycWizardScreen`, `VendorKycDocumentsScreen` | `POST /vendor/registration/submit`, `/vendor/kyc-documents*` | Complete | **Complete** |
| Dashboard KPIs, Charts & Shortcuts | `/dashboard` · Verified | `VendorDashboardScreen` (`/dashboard`) | `GET /vendor/dashboard/metrics`, `/charts`, `/analytics/*` | Complete | **Complete** |
| Product Listing, Search, Filter & Approval | `/products` · Verified | `VendorProductsScreen`, `VendorProductDetailScreen`, `VendorProductWizardScreen` | `GET/POST/PUT/DELETE /vendor/products*`, `/vendor/taxonomy*` | Verify SKU-BLR-6166 | **Complete** |
| Inventory & Warehouse Stock Control | `/inventory` · Verified | `VendorInventoryScreen`, `VendorInventoryDetailScreen`, `VendorWarehouseStockScreen`, `VendorStockHistoryScreen` | `GET /vendor/inventory`, `PUT /vendor/inventory/adjust`, `GET /vendor/inventory/movements` | Complete | **Complete** |
| Warehouse & Dispatch Locations | `/warehouses` · Verified | `VendorWarehousesScreen`, `VendorWarehouseDetailScreen`, `VendorWarehouseFormScreen` | `GET/POST/PUT/DELETE /vendor/warehouses*` | Complete | **Complete** |
| Order Management | `/orders` · Verified | `VendorOrdersScreen`, `VendorOrderDetailScreen` | `GET /vendor/orders*`, `POST /vendor/orders/:id/accept`, `/reject` | Complete | **Complete** |
| Order Fulfilment & Dispatch Assign | `/delivery` · Verified | `VendorFulfilmentScreen`, `VendorOrderPreparationScreen` | `POST /vendor/orders/:id/start-preparing`, `/picking`, `/packing`, `/ready-for-pickup`, `/assign-delivery` | Hardened `assertOperationalVendor` | **Complete** |
| Payments & Settlements | `/earnings` · Verified | `VendorEarningsScreen`, `VendorSettlementDetailScreen` | `GET /vendor/settlements*`, `POST /request-payout`, `PUT /vendor/profile/bank` | Complete | **Complete** |
| GST Tax Invoices & PDF | `/invoices` · Verified | `VendorInvoicesScreen` (`/invoices`) | `GET /vendor/invoices`, `GET /vendor/invoices/:id/pdf` | Complete | **Complete** |
| Returns & Inspections | `/returns` · Verified | `VendorReturnsScreen` (`/returns`) | `GET /vendor/returns`, `PUT /vendor/returns/:id/status` | Hardened ownership + suspended guard | **Complete** |
| Pricing, Bulk Tiers & Promotions | `/pricing-offers` · Verified | `VendorPricingOffersScreen` (`/pricing-offers`) | `PUT /vendor/products/:id/bulk-pricing`, `GET/POST/PUT /vendor/promotions*` | **Partial (Bulk edit missing on Mobile)** | **Complete (Fixed in Phase 16)** |
| New Launches Spotlight | `/new-launches` · Verified | `VendorNewLaunchesScreen` (`/new-launches`) | `GET/POST/DELETE /vendor/new-launches*` | Hardened ownership + suspended guard | **Complete** |
| Customers & Product Reviews | `/customers` · Verified | `VendorCustomersScreen` (`/customers`) | `GET /vendor/customers`, `GET /vendor/reviews`, `POST /vendor/reviews/:id/reply` | Hardened suspended guard | **Complete** |
| Reports & Analytics | `/reports` · Verified | `VendorReportsScreen` (`/reports`) | `GET /vendor/reports/*` | Complete | **Complete** |
| Notifications & Real-Time Updates | `/notifications` · Verified | `VendorNotificationsScreen`, `VendorNotificationDetailScreen`, `VendorNotificationPreferencesScreen` | `/notifications*`, Socket.IO `/realtime` | Complete | **Complete** |
| Profile, Logo, Settings & Security | `/business-profile`, `/settings` · Verified | `VendorProfileHubScreen`, `VendorProfileEditScreen`, `VendorSettingsScreen`, `VendorSecuritySettingsScreen` | `GET/PUT /vendor/profile`, `/profile/upload-logo`, `/settings*`, `/delivery/settings` | Complete | **Complete** |
| Support Centre, Help/FAQs & Tickets | `/support` · Verified | `VendorSupportCentreScreen`, `VendorHelpFaqsScreen`, `VendorCreateTicketScreen`, `VendorTicketDetailScreen` | `GET /faqs`, `/knowledge-hub`, `/vendor/support/tickets*`, `/attachments*` | Complete | **Complete** |
| Team & Staff RBAC | `/team` · Mock/Shared Array | Excluded cleanly | Unisolated module-level `vendorEmployees` | Backend Blocked | **Backend Blocked** |
| Dev Admin Approval Helper | `/dev-admin/vendor-approvals` | Excluded | Dev helper | Not Applicable | **Not Applicable** |
