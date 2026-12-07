# BUILDORA 60 — Customer Website Page & Route Inventory (Phase 0 Audit)

> **Router Source**: `apps/customer-web/src/routes/index.tsx`  
> **Mobile Router Reference**: `mobile/customer-app/lib/routing/app_router.dart`, `route_names.dart`

---

## 1. Public Storefront Routes (`PublicStoreLayout`)

| Route Pattern | Website Page Component | Purpose | Mobile Route Equivalent | Mobile Status |
|---|---|---|---|---|
| `/` | `HomePage` | Storefront landing page (Hero, Ticker, Deals, Categories, New Launches, Best Sellers, Calculator promos, Knowledge Hub, Testimonials, Footer) | `/` (`HomeScreen`) | **PARTIALLY MATCHED** |
| `/order-materials` | `OrderMaterialsPage` | Stage 1 procurement hub (search, popular shortcuts, main categories, recent cats/products, quick reorder) | — | **MISSING** |
| `/order-materials/:mainSlug` | `OrderMaterialsPage` | Stage 2 child category selector for a main department | — | **MISSING** |
| `/order-materials/:mainSlug/:childSlug` | `OrderMaterialsPage` | Stage 3 multi-category tree filter + product grid | — | **MISSING** |
| `/products` | `ProductListingPage` | Full catalogue listing with horizontal filter bar & sorting | `/products` (`SearchResultsScreen`) | **PARTIALLY MATCHED** |
| `/products/:slug` | `ProductDetailPage` | Product Details Page (gallery, variants, bulk pricing, accordions, compare, related) | `/products/:slug` (`ProductDetailsScreen`) | **PARTIALLY MATCHED** |
| `/categories/:slug` | `CategoryPage` | Main or child category landing + filtered product grid | `/categories/:slug` (`CategoryDetailScreen`) | **PARTIALLY MATCHED** |
| `/categories/:slug/:subcategorySlug` | `CategoryPage` | Nested subcategory / product type filtered view | — (uses `/products?...`) | **PARTIALLY MATCHED** |
| `/search` | `SearchPage` | Full search results page for `?q=...` | `/search` (`SearchScreen` -> `/products?search=...`) | **MATCHED (Enhanced on Mobile)** |
| `/new-launches` | `NewLaunchesPage` | All New Launch collections + filterable launch products grid | `/new-launches` (`NewLaunchesScreen`) | **PARTIALLY MATCHED** |
| `/new-launches/:collectionSlug` | `NewLaunchesPage` | Collection campaign detail with shortcuts + horizontal filters | `/new-launches/:slug` (`NewLaunchCollectionScreen`) | **PARTIALLY MATCHED** |
| `/new-launches/:collectionSlug/:childSlug` | `NewLaunchesPage` | Collection filtered by child category | — | **MISSING** |
| `/brands` | `BrandsPage` | Authorized Manufacturer Directory grid | — (`ApiEndpoints.brands` unused) | **MISSING** |
| `/brands/:slug` | `BrandsPage` | Brand detail banner + brand product catalog | — (redirects to `/products?brand=...`) | **MISSING** |
| `/deals`, `/offers` | `DealsPage` | Active coupons & discounted promotional materials | `/deals`, `/deals/:idOrCode` (`/offers` alias absent) | **MATCHED (alias `/offers` missing)** |
| `/tools/home-construction-calculator`, `/home-construction-calculator`, `/construction-calculator` | `HomeConstructionCalculatorPage` | Turnkey cost calculator, IS 456 breakdown, BOM buy, quote modal, save/load | — | **MISSING** |
| `/tools/material-estimator`, `/estimator` | `MaterialEstimatorPage` | 5 material calculators (Concrete, Paint, Tiles, Waterproofing, Plywood) + Add to Cart | — | **MISSING** |
| `/cart` | `CartPage` | Shopping cart with coupons, unloading, GSTIN, Bill Details, direct checkout modal | `/cart` (`CartScreen`) | **PARTIALLY MATCHED** |
| `/wishlist` | `WishlistPage` | Saved materials list (`ProtectedRouteGate` on Web) | `/wishlist` (`WishlistScreen`, tab) | **MATCHED** |
| `/compare` | `ComparePage` | Side-by-side comparison of up to 4 products | — | **MISSING** |
| `/knowledge-hub`, `/knowledge-hub/:slug` | `KnowledgeHubPage` | Construction guides hub & article detail viewer | `/support/guides`, `/support/guides/:slug` | **PARTIALLY MATCHED** |
| `/orders/:orderId/track` | `OrderTrackingPage` (`ProtectedRouteGate`) | Live order tracking timeline, OTP & delivery info | `/orders/:orderId/track` (`OrderTrackingScreen`) | **MATCHED** |
| `/about` | `AboutPage` (`StaticPages.tsx`) | About BUILDORA 60 company overview | — | **MISSING** |
| `/contact` | `ContactPage` (`StaticPages.tsx`) | Headquarters info + contact inquiry submission (`POST /contact`) | Inline inside `/support` (`SupportHomeScreen`) | **PARTIALLY MATCHED** |
| `/faq` | `FaqPage` (`StaticPages.tsx`) | Searchable FAQ directory | `/support/faqs`, `/support/help` | **MATCHED** |
| `/shipping-policy` | `PolicyPage` (`SHIPPING`) | Shipping Policy | `/legal/shipping` (`LegalPolicyScreen`) | **MATCHED** |
| `/return-policy` | `PolicyPage` (`RETURN`) | Return Policy | `/legal/return` (`LegalPolicyScreen`) | **MATCHED** |
| `/refund-policy`, `/cancellation-policy` | `PolicyPage` (`REFUND`) | Refund & Cancellation Policy | `/legal/refund` (`LegalPolicyScreen`) | **MATCHED** |
| `/privacy-policy` | `PolicyPage` (`PRIVACY`) | Privacy Policy | `/legal/privacy` (`LegalPolicyScreen`) | **MATCHED** |
| `/terms-and-conditions`, `/payment-information` | `PolicyPage` (`TERMS`) | Terms & Payment Information (`/payment-information` route absent on Mobile) | `/legal/terms` (`LegalPolicyScreen`) | **PARTIALLY MATCHED** |
| `/serviceability` | `PolicyPage` (`SERVICEABILITY`) | Pincode Serviceability Map & Zones information | — | **MISSING** |
| `*` | `NotFoundPage` | 404 fallback page | GoRouter error fallback | **MATCHED** |

---

## 2. Checkout Flow Routes (`CheckoutLayout`)

| Route Pattern | Website Page Component | Purpose | Mobile Route Equivalent | Mobile Status |
|---|---|---|---|---|
| `/checkout` | `CheckoutPage` (`ProtectedRouteGate`) | Delivery address selection + inline add address, coupon, GSTIN, itemized summary, COD / Razorpay online payment | `/checkout` (`CheckoutScreen`), `/payment` (`PaymentScreen`) | **PARTIALLY MATCHED** |

---

## 3. Customer Account Routes (`CustomerAccountLayout`)

| Route Pattern | Website Page Component | Purpose | Mobile Route Equivalent | Mobile Status |
|---|---|---|---|---|
| `/account` | `AccountDashboardPage` | Account KPI dashboard (Wallet, Orders, Active Dispatches, Wishlist), active dispatch banner, recent orders, quick cards | `/account` (`_AccountSessionScreen` in `app_router.dart`) | **PARTIALLY MATCHED** (Mobile lacks dashboard KPIs & recent orders preview) |
| `/account/profile` | `ProfilePage` | Personal info, GST details (`businessName`, `gstin`), Phone change trigger | `/profile`, `/profile/edit`, `/profile/change-phone` | **MATCHED** |
| `/account/orders`, `/account/orders/:orderId`, `/orders`, `/orders/:orderId` | `OrdersPage` | Orders history, detail view, reward points status, per-item Get Support, Report Issue, Cancel, Return, PDFs | `/orders` (`OrdersScreen`), `/orders/:orderId` (`OrderDetailsScreen`) | **PARTIALLY MATCHED** |
| `/account/addresses` | `AddressesPage` | Saved site addresses CRUD (Add, Set Default, Deliver Here, Delete) | `/addresses`, `/addresses/new`, `/addresses/edit/:id` | **MATCHED (Mobile adds Edit)** |
| `/account/wallet` | `WalletPage` | Buildora Wallet balance, credited/pending reward summary, Razorpay top-up, 5-tab ledger (`ALL/CREDIT/DEBIT/REFUND/REWARD`) | `/wallet`, `/wallet/topup`, `/wallet/transactions`, `/wallet/transactions/:id` | **PARTIALLY MATCHED** (`REWARD` filter tab missing in transactions filter chips) |
| `/account/wishlist` | `WishlistPage` | Saved Materials inside account sidebar | `/wishlist` | **MATCHED** |
| `/account/notifications` | `NotificationsPage` | Notifications center, Mark Read, Clear All | `/notifications`, `/notifications/preferences` | **MATCHED (Mobile adds Preferences & per-item Delete)** |
| `/account/projects`, `/account/projects/:projectId`, `/projects`, `/projects/:orderId` tree | `ProjectsPage` | Project Shopping Lists, material manifest & 1-click Add All to Cart | — | **MISSING** |
| `/account/support`, `/account/support/:ticketId`, `/support/*` | `SupportPage` | Support ticket hub (7 status filters, create with `issueTypeId` / `relatedProductId` / `preferredContactMethod`, replies, attachments) | `/support`, `/support/tickets`, `/support/new`, `/support/tickets/:ticketId` | **PARTIALLY MATCHED** |
| `/account/security` | `SecurityPage` | Security PIN, SMS 2FA toggle, Active Site Sessions list (local mock on Web) | `/settings` (explicitly states passwords/PINs not used) | **NOT APPLICABLE / DIFFERENT PARADIGM** |

---

## 4. Mobile-Only Existing Routes (Retain Cleanly)

- `/splash`, `/onboarding`, `/login`, `/otp`, `/register` (Auth flow routes vs Web `AuthModal`).
- `/categories` (`CategoriesScreen` persistent bottom tab).
- `/membership`, `/membership/plans`, `/membership/benefits`, `/membership/history`, `/membership/history/:id` (`features/membership` suite).
- `/settings` (`SettingsScreen` — theme mode, language, privacy, account deactivation info).
- `/legal/data-usage`.
