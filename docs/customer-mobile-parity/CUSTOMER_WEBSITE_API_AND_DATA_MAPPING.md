# BUILDORA 60 — Customer Website vs Mobile API & Data Mapping (Phase 0 Audit)

> **Backend Base Path**: `/api/v1` (`services/backend/api/src`)  
> **Website Service Layer**: `apps/customer-web/src/services/api.ts`, `locationService.ts`, `realtime.ts`  
> **Mobile Service Layer**: `mobile/customer-app/lib/core/api/api_endpoints.dart` & Feature DataSources

---

## 1. Public Storefront, Catalogue, Search & Promotions

| Endpoint | Method | Website Consumer | Mobile Consumer & Data Mapping Status |
|---|---|---|---|
| `/config/store` | `GET` | `useStoreConfigStore`, `HeroCarousel`, `AnnouncementTicker`, `ProductDeliveryInfoBar`, `Footer` | **MATCHED** (`HomeRemoteDataSource.fetchStorefrontConfig` parses `banners`, `announcements`, `city`, omitting deleted/draft/expired items; gap: Mobile `ProductCard` & `ProductDetails` do not read `deliveryConfig.freeShippingThreshold` / `paymentConfig.codEnabled`) |
| `/taxonomy` | `GET` | `Header` mega-menu, `HomePage`, `OrderMaterialsPage` | **MATCHED** (`HomeRemoteDataSource`, `CategoriesRemoteDataSource`) |
| `/categories`, `/categories/:slug` | `GET` | `CategoryPage`, `ProductListingPage`, `SmartSearchBar` | **PARTIALLY MATCHED** (`CategoriesRemoteDataSource.fetchCategoryDetail` uses `/categories/:slug`; lacks legacy slug alias lookup prior to request) |
| `/brands` | `GET` | `BrandsPage`, `SmartSearchBar` | **MISSING CALLER** (`ApiEndpoints.brands = '/brands'` declared in `api_endpoints.dart` but unused) |
| `/products` | `GET` | `HomePage`, `ProductListingPage`, `CategoryPage`, `OrderMaterialsPage`, `BrandsPage`, `SearchPage` | **PARTIALLY MATCHED** (Mobile uses `HomeRemoteDataSource`, `SearchRemoteDataSource`; gap: Mobile `CatalogProductModel` in `search_models.dart` fails to parse `rewardPointsPerUnit`, `bulkPricing`, `images[]` gallery list, `variants.length`, `specifications` subtitle) |
| `/products/:slug` | `GET` | `ProductDetailPage`, `VariantSelectionModal` (`BulkPricingModal`) | **MATCHED** (`ProductRemoteDataSource.fetchProductDetail`; parses `bulkPricing` into `ProductDetailModel`, though UI does not render it) |
| `/filters` | `GET` | `CategoryPage`, `ProductListingPage`, `OrderMaterialsPage`, `NewLaunchesPage` | **MATCHED** (`FilterRemoteDataSource.fetchFilters`; passes active filters & tracks `filterConfigVersion`; gap: `NewLaunchCollectionScreen` does not call `/filters` or pass spec/price filters) |
| `/search?q=` | `GET` | *(Website filters client-side in `SmartSearchBar`/`SearchPage`)* | **MATCHED (Mobile-enhanced)** (`SearchRemoteDataSource.fetchSuggestions`) |
| `/new-launches`, `/new-launches/:slug` | `GET` | `Header` mega-menu, `NewLaunchesPage` | **PARTIALLY MATCHED** (`NewLaunchesRemoteDataSource`; Mobile collection screen ignores `minPrice`/`maxPrice` & `specs` filters) |
| `/deals`, `/deals/:idOrCode`, `/offers/validate` | `GET` / `POST` | `DealsPage` (`/deals` only) | **MATCHED (Mobile-enhanced)** (`HomeRemoteDataSource`, `DealsRemoteDataSource`, `OfferDetailScreen`) |
| `/knowledge-hub`, `/knowledge-hub/:slug` | `GET` | `HomePage`, `KnowledgeHubPage` | **PARTIALLY MATCHED** (`SupportRemoteDataSource` maps to `/support/guides/:slug`; omits cover image/tags/date/related articles in UI) |
| `/faqs` | `GET` | `StaticPages.FaqPage` | **MATCHED** (`SupportRemoteDataSource` -> `HelpCentreScreen`) |
| `/contact` | `POST` | `StaticPages.ContactPage` | **MATCHED** (`SupportRemoteDataSource.submitContactInquiry` inside `SupportHomeScreen`) |
| `/construction-calculator/*` | `GET`/`POST`/`DELETE` | `HomeConstructionCalculatorPage` (`save/load/delete/quotation`) | **MISSING IN MOBILE** |

---

## 2. Location, Serviceability & Customer Addresses

| Endpoint | Method | Website Consumer | Mobile Consumer & Data Mapping Status |
|---|---|---|---|
| `/serviceability/check?pincode=` | `GET` | `useLocationStore.checkAndSetPincode` (with `checkBengaluruServiceability` fallback) | Unused (`ApiEndpoints.serviceabilityCheck` defined only) |
| `/serviceability/pincode/:pincode` | `GET` | *(Uses Postal lookup on vendor/check elsewhere)* | **MATCHED** (`AddressRemoteDataSource.lookupAndCheckPincode`; resolves city, state, district, localities, `isServiceable`, `etaMinutes`, `etaText`, `deliveryCharge`) |
| `/serviceability/bengaluru-zones` | `GET` | `StaticPages.PolicyPage('SERVICEABILITY')` | **MISSING IN MOBILE** (`ApiEndpoints.bengaluruZones` defined but unused) |
| `/customer/addresses`, `/:id`, `/:id/default` | `GET`/`POST`/`PUT`/`DELETE`/`PATCH` | `LocationModal`, `AddressesPage`, `CheckoutPage` | **MATCHED** (`AddressRemoteDataSource`; gap: Mobile `CustomerAddress` / `AddressInputPayload` omit `latitude`/`longitude` from GPS/map) |

---

## 3. Cart, Checkout, Coupons & Razorpay Payments

| Endpoint | Method | Website Consumer | Mobile Consumer & Data Mapping Status |
|---|---|---|---|
| `/cart` | `GET` | `useCartStore` | **MATCHED** |
| `/cart` (PUT) vs `/cart/items` (`POST`/`PATCH`/`DELETE`) | `PUT` / REST | Web uses `PUT /cart`; Mobile uses `/cart/items` | **MATCHED (Compatible REST pattern)** |
| `/cart/merge`, `/cart/validate`, `/cart/calculate` | `POST` | `useCartStore` | **MATCHED** |
| `/coupons/validate` | `POST` | `CartPage`, `CheckoutPage` | **MATCHED** (`CheckoutRemoteDataSource`) |
| `/checkout/validate` | `POST` | `CartPage` (`CheckoutPaymentModal`), `CheckoutPage` | **MATCHED** (`CheckoutRemoteDataSource`) |
| `/orders` | `POST` | `CheckoutPaymentModal`, `CheckoutPage` | **MATCHED** |
| `/payments/razorpay/config`, `/order`, `/verify`, `/fail`, `/reconcile/:orderId` | `GET`/`POST` | `CheckoutPaymentModal`, `CheckoutPage`, `WalletPage` | **MATCHED** (`PaymentRemoteDataSource`) |
| `/payments/order/:orderId` | `GET` | *(Not used on Web)* | **MATCHED (Mobile-enhanced)** (`PaymentRemoteDataSource`) |

---

## 4. Auth, Profile, Orders, Wallet, Projects, Notifications & Support

| Endpoint | Method | Website Consumer | Mobile Consumer & Data Mapping Status |
|---|---|---|---|
| `/auth/request-otp`, `/verify-otp`, `/refresh`, `/session`, `/logout` | `POST`/`GET` | `useAuthStore`, `AuthModal` | **MATCHED** |
| `/customer/profile` (`GET`/`PUT`) | `GET`/`PUT` | `ProfilePage` | **MATCHED** |
| `/customer/profile/avatar` (`POST`/`DELETE`) | `POST`/`DELETE` | *(Not used on Web)* | **MATCHED (Mobile-enhanced)** |
| `/customer/phone-change/*` (`initiate`, `verify-old`, `verify-new`, `resend`, `confirm`, `cancel`, `audit-logs`) | `POST`/`GET` | `ChangePhoneNumberModal` | **MATCHED** |
| `/customer/wishlist`, `/add`, `/remove`, `/merge`, `/move-to-cart` | `GET`/`POST`/`DELETE` | `useWishlistStore` | **MATCHED** |
| `/orders`, `/orders/:id/details`, `/track`, `/cancel-eligibility`, `/cancel`, `/return`, `/report-issue`, `/invoices/:invoiceId/pdf`, `/summary/pdf` | `GET`/`POST` | `OrdersPage`, `OrderTrackingPage` | **MATCHED** |
| `/wallet`, `/wallet/transactions`, `/wallet/topup/order`, `/wallet/topup/verify` | `GET`/`POST` | `WalletPage` | **MATCHED** (`WalletRemoteDataSource`) |
| `/customer/rewards` (orders/wallet integration) | `GET` | Integrated in `OrdersPage` & `WalletPage` | **MATCHED** (`OrdersScreen`, `OrderDetailsScreen`, `WalletScreen`) |
| `/customer/projects` / `useProjectStore` | `GET`/`POST`/`PUT`/`DELETE` | `ProjectsPage` | **MISSING IN MOBILE** |
| `/notifications`, `/unread-count`, `/read-all`, `/:id/read`, `/:id`, `/clear-read`, `/preferences`, `/device-token` | `GET`/`PATCH`/`POST`/`DELETE` | `NotificationsPage` (subset) | **MATCHED (Mobile superset)** |
| `/support/categories`, `/tickets`, `/tickets/:id`, `/messages`, `/attachments` | `GET`/`POST` | `SupportPage` | **PARTIALLY MATCHED** (Mobile omits `issueTypeId`, `relatedProductId`, `affectedQuantity`, `preferredContactMethod` in ticket creation payload) |
| `/membership/*` | `GET`/`POST` | *(Absent on Web)* | **MOBILE-ONLY** |
