# BUILDORA 60 – Delivery Partner Mobile Application: Master Architecture & Phase 0 Audit Report

> **Document Scope:** Phase 0 Architecture, Ecosystem Audit & Gap Analysis  
> **Target App Path:** [`mobile/delivery-app`](file:///e:/Moorthy%20Project/Buildora/mobile/delivery-app) (`delivery_app`)  
> **Rule:** Independent workstream from [`mobile/customer-app`](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app); shares the existing NestJS backend ([`services/backend/api`](file:///e:/Moorthy%20Project/Buildora/services/backend/api)) and MongoDB (`buildora60`).

---

## 1. Executive Summary & Phase 0 Audit Completion Report

The Phase 0 ecosystem audit inspected:
1. **Customer Web (`apps/customer-web`)** & reference deployment details ([`render.yaml`](file:///e:/Moorthy%20Project/Buildora/render.yaml))
2. **Customer Mobile App (`mobile/customer-app`)** (`customer_app`, Flutter 3.47.2 / Dart 3.13.2)
3. **Vendor Portal (`apps/vendor-web`)** (`VendorOrdersPage`, `OrderDetailsDrawer`, `VendorWarehousesPage`, `VendorDeliveryPage`)
4. **Company Admin Portal (`apps/company-admin-web`)** (`DeliveryLogisticsPage`, `OrdersPage`, `InventoryPage`, `CompanySettingsPage`)
5. **Existing Delivery App Scaffold (`mobile/delivery-app`)** (`pubspec.yaml`, `lib/main.dart`, domain skeleton)
6. **NestJS Backend & MongoDB Models (`services/backend/api`, `packages/types`, `packages/auth`)**
7. **HomeRun Delivery Partner Public Documentation & Store Listings**

### High-Level Audit Verdict
The BUILDORA 60 ecosystem already implements the **core fulfilment lifecycle** (`FulfilmentLifecycleService`), **vendor warehouse-to-order pickup mapping**, **vehicle capacity specs** (`VEHICLE_CAPACITY_SPECS`), **4-digit site delivery OTP (`deliveryOtp`) generation & verification**, **multi-vendor suborder splitting** (`VendorOrder` inside `platform_orders` + `ShipmentRecord` inside `platform_shipments`), **serviceable pincodes**, and basic **`DeliveryController` endpoints**.

However, **five critical architectural gaps** must be resolved via minimal NestJS extensions alongside the Flutter Delivery Partner App phases:
1. **Delivery Partner Authentication & Individual Rider Identity:** `CompanyDeliveryPartnerModel` currently represents a third-party fleet agency (`name`, `code`, `contactPerson`), and [`delivery.controller.ts`](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/modules/delivery/controllers/delivery.controller.ts) authenticates riders solely via an unauthenticated `x-partner-id` header. There is no partner login, mobile OTP verification, JWT (`DELIVERY_PARTNER` role), refresh token, or KYC onboarding module (`DeliveryPartnersModule` is an empty stub).
2. **Assignment Exclusivity, Rejection, Timeout & Ownership Enforcement:** `DeliveryController` lacks `reject`, assignment timeout/expiry, atomic assignment locking against concurrent acceptances, and strict `shipment.partnerId === actor.id` ownership checks on `out-for-delivery` / `deliver`.
3. **Real-Time & Notifications for Delivery Partners:** `PlatformNotificationService` (`NotificationRecipientRole = 'CUSTOMER' | 'VENDOR' | 'ADMIN'`) and `RealtimeGateway` (`COMPANY_ADMIN | VENDOR | CUSTOMER | GUEST`) have no `DELIVERY_PARTNER` role, private Socket.IO rooms (`partner:<id>`), live GPS coordinate tracking (`delivery.location.updated`), or push triggers when an order transitions to `READY_FOR_PICKUP`.
4. **Construction Material Product Metadata & Per-Warehouse Stock Sync:** `VendorProduct` and `Product` lack first-class top-level `weightKg`, `dimensions`, `packageCount`, `eligibleVehicleTypes`, and `fragile` fields (the backend falls back to keyword/name heuristics in `estimateItemWeightKg` until vendor packing enters `totalWeightKg > 0`). Additionally, checkout/order stock reservation updates aggregate `stockCount`/`reservedStock` rather than per-warehouse `warehouseStocks[warehouseId]` maps.
5. **Partner Earnings & POD Media Upload:** No delivery fee ledger, incentive/deduction rules, COD cash-reconciliation tracking, or Proof-of-Delivery (POD) photo/signature file upload endpoint exists in `StorageService`.

---

## 2. Ecosystem Monorepo Topology & Boundary Rules

| Workstream | Directory | Current Stack & Role | Isolation Rule |
| :--- | :--- | :--- | :--- |
| **Customer Web** | `apps/customer-web` | React, Vite, Tailwind (`Inter`), Razorpay, OSM/Google Maps | Read/reference only |
| **Customer Mobile** | `mobile/customer-app` | Flutter `3.47.2`, Dart `3.13.2`, Riverpod `3.5.0`, GoRouter `18.1.5`, Dio `5.11.1` | Independent workstream — **DO NOT MODIFY** |
| **Delivery Partner Mobile** | `mobile/delivery-app` | Flutter `>=3.0.0`, placeholder `lib/main.dart` + domain skeleton | **Target implementation workspace (Phases 1–15)** |
| **Vendor Portal** | `apps/vendor-web` | React, Vite, Tailwind (Terracotta `#943D24` + Gold `#F6C453`) | Must remain unbroken |
| **Company Admin Portal** | `apps/company-admin-web` | React, Vite, Tailwind (Charcoal `#1A1A19` + Yellow `#EFD30B`) | Minimal admin dispatch/partner KYC controls only when needed |
| **Shared Packages** | `packages/types`, `packages/auth`, `packages/constants`, `packages/validation` | TypeScript monorepo contracts | Single source of truth for DTOs, `ShipmentStatus`, `OrderStatus`, `VendorOrderStatus` |
| **Backend API** | `services/backend/api` | NestJS + Mongoose (`buildora60`) + Socket.IO (`/realtime`) | Single backend; minimal extensions only where gaps exist |

---

## 3. HomeRun Delivery Partner Reference Findings & Verification Boundary

| Aspect | Verified from Public Sources (Play Store `com.homerun.delivery`, App Store `id6479133423`, `home-run.co` Privacy Policy) | Assumptions / Unavailable Private Details (Not Claimed as Verified) | BUILDORA 60 Adaptation Decision |
| :--- | :--- | :--- | :--- |
| **Domain Fit** | 60-minute quick-commerce logistics for construction/hardware materials (cement, plywood, electrical, plumbing, paints) in Bengaluru. | Exact internal dispatch scoring weights or driver pay formulas are private and undocumented. | Use HomeRun only for operational UX inspiration; all BUILDORA dispatch, vehicle weight caps, and payouts come strictly from NestJS backend rules. |
| **Core Partner Flows** | View assigned pickup/drop orders, inspect item specifics, real-time route mapping & multi-stop/clustered awareness, instant status updates synced to store/customer, digital Proof of Delivery (PoD) capture. | Exact UI layout of onboarding forms, wallet screen, or rejection cooldown timers are not publicly documented. | Design explicit multi-vendor warehouse pickup verification + 4-digit Site Handover OTP + POD photo/signature flow suited to BUILDORA's vendor-owned warehouses. |
| **Location & Privacy** | Discloses foreground + background GPS/network location collection for proximity-based order dispatch, live customer tracking, and distance/payout calculation. | Exact GPS polling cadence or battery-saving threshold is undisclosed. | Implement foreground tracking while active and strictly gated background location only while **Online** or on an **Active Delivery**, with OS permission rationale & Play Store compliance. |

> **Asset & IP Boundary:** BUILDORA 60 will NOT copy HomeRun branding, icons, proprietary assets, or source code.

---

## 4. Technology Stack & Compatibility Matrix (`mobile/delivery-app`)

Aligned directly with the SDK verified in [`mobile/customer-app`](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app) (`Flutter 3.47.2`, `Dart 3.13.2`, `sdk: '>=3.0.0 <4.0.0'`):

| Layer | Selected Package | Verified Compatibility / Role | Justification |
| :--- | :--- | :--- | :--- |
| **State Management** | `flutter_riverpod` (`^3.5.0`) | Matches `customer-app` `pubspec.lock` | Compile-safe DI, lifecycle auto-dispose, testable providers |
| **Navigation** | `go_router` (`^18.1.5`) | Matches `customer-app` | Auth/KYC/Active-task route guards, deep links from FCM/Socket |
| **Networking** | `dio` (`^5.11.1`) | Matches `customer-app` | Queued JWT refresh interceptor, upload progress for KYC/POD, retry/timeout handling |
| **Secure Storage** | `flutter_secure_storage` (`^11.2.0`) | Matches `customer-app` | Encrypted token (`accessToken`, `refreshToken`) & partner profile snapshot |
| **Local Preferences** | `shared_preferences` (`^2.5.6`) | Matches `customer-app` | Non-sensitive preferences (last map zoom, theme/reduced motion, notification prefs) |
| **Real-Time** | `socket_io_client` (`^3.1.6`) | Matches `customer-app` & NestJS `@WebSocketGateway({ namespace: '/realtime' })` | Assignment offers, cancellation, `order.ready_for_pickup`, location stream |
| **Push Notifications** | `firebase_core` (`^5.2.0`), `firebase_messaging` (`^17.1.0`) | Matches `customer-app` | Background/terminated assignment wakeups & admin alerts (graceful opt-out if Firebase not configured) |
| **Maps & Geolocation** | `google_maps_flutter`, `geolocator`, `permission_handler`, `url_launcher` (`^6.3.3`) | Verified needed in Phase 9/Phase 1; native Android/iOS keys required | Live pickup/site markers, route visualization, external Google Maps turn-by-turn handoff |
| **Media & OTP & Utils** | `cached_network_image` (`^4.0.7`), `image_picker`, `signature`, `pinput` (`^7.0.0`), `connectivity_plus` (`^7.3.2`), `intl` (`^0.20.3`), `equatable` (`^3.0.0`), `uuid` (`^4.6.0`), `google_fonts` (`^9.0.0`) | `cached_network_image`, `pinput`, `connectivity_plus`, `intl`, `equatable`, `uuid`, `google_fonts` match `customer-app`; `image_picker` & `signature` for KYC docs & POD photo/signature capture | Strictly justified by KYC doc upload & POD photo/OTP/signature workflows |
| **Testing** | `flutter_test`, `flutter_lints` (`^3.0.0`), `mocktail` (`^1.0.5`), `http_mock_adapter` (`^0.6.1`) | Matches `customer-app` | Unit, provider, widget, and Dio HTTP mock tests |

---

## 5. Flutter Project Structure (Adapted to Existing `mobile/delivery-app`)

Inspecting [`mobile/delivery-app/README.md`](file:///e:/Moorthy%20Project/Buildora/mobile/delivery-app/README.md) shows an existing domain directory layout (`lib/common`, `lib/config`, `lib/constants`, `lib/core`, `lib/features`, `lib/models`, `lib/providers`, `lib/routing`, `lib/services`, `lib/theme`, `lib/utils`). We adapt Section 14's feature structure **without creating a second project or conflicting directories**:

```text
mobile/delivery-app/
  lib/
    main.dart                      # AppBootstrap.run() entrypoint
    app.dart                       # BuildoraDeliveryApp (MaterialApp.router)
    app/
      bootstrap.dart               # Env, SecureStorage, SharedPrefs, Firebase (optional)
    config/
      app_config.dart              # --dart-define ENV/API_URL/TENANT_ID/MAPS_KEY + socketOrigin
      environment.dart             # development | staging | production
    constants/
      app_constants.dart           # Brand strings, timeouts, SLA & vehicle enum mappings
    theme/
      app_colors.dart              # Buildora family palette + Delivery high-contrast operational tokens
      app_typography.dart          # Inter via google_fonts (consistent with Customer & Web)
      app_spacing.dart             # 4/8/12/16/20/24/32 scale & radii
      app_dimensions.dart          # >=48dp touch targets, responsive breakpoints
      app_theme.dart               # Light (+ optional high-contrast/dark-cab) Material 3 theme
    routing/
      route_names.dart             # Typed route constants
      app_router.dart              # GoRouter + stateful shell for bottom tabs + full-screen Active Delivery
      route_guards.dart            # Auth + Onboarding/KYC + Active Delivery lock guards
    core/
      api/                         # api_endpoints.dart, api_interceptors.dart (JWT refresh)
      errors/                      # ApiException hierarchy (matching customer-app pattern)
      location/                    # Geolocator stream, battery/distance filter, foreground/bg gate
      maps/                        # Map markers, polyline/ETA helper, external nav launcher
      notifications/               # FCM handler + local notification routing
      permissions/                 # Location, camera, storage/photos rationale & settings prompt
      socket/                      # Socket.IO /realtime client, reconnect, room lifecycle
      storage/                     # FlutterSecureStorage (auth) + SharedPreferences (prefs)
      network/                     # BuildoraApiClient (Dio), connectivity monitor
    common/
      widgets/                     # BuildoraDeliveryLogo, large 48dp+ action buttons, swipe/hold confirm, status chips, offline banner
    shared/
      models/                      # Shared domain entities (WarehouseSummary, PackageMetadata, OrderStatus)
      providers/                   # Core Riverpod DI providers
      utils/                       # INR/distance/weight/date formatters
    features/
      splash/
      onboarding/
      auth/                        # Mobile OTP login, registration, session restoration & refresh
      kyc/                         # Personal info, vehicle info, docs upload, resubmission, admin status
      dashboard/                   # Online/Offline switch, today's metrics, pending request banner
      tasks/                       # Eligible Delivery Requests queue, accept/reject/expiry handling
      pickups/                     # Multi-location vendor warehouse navigation, item/package check, missing/damaged issue, pickup confirm
      deliveries/                  # Active Delivery hub, customer nav, OTP handover, POD photo/signature
      navigation/                  # Full-screen dual-leg map & external Maps/Waze launch
      history/                     # Completed, Cancelled, Rejected, Failed attempts with search/date filters
      earnings/                    # Daily/Weekly/Monthly ledger, per-delivery breakdown, settlements (only verified backend data)
      notifications/               # In-app notifications list & read/clear sync
      support/                     # Delivery issue categories + order-linked support tickets
      profile/                     # Partner profile, vehicle, bank summary, availability/notification prefs, logout
  test/
  integration_test/
  assets/
  android/
  ios/
```

---

## 6. Design System & Brand Alignment

| Brand Surface | Existing Primary Accent | Existing Neutrals & Ink | Font |
| :--- | :--- | :--- | :--- |
| **Customer App (`mobile/customer-app`)** | Deep Blue `#1E3A8A` + Orange `#F97316` + Commerce Green `#1E7E34` | `#F8FAFC` bg, `#0F172A` ink | `Inter` |
| **Vendor Portal (`apps/vendor-web`)** | Terracotta `#943D24` + Gold `#F6C453` | `#F8F7F5` bg, `#292524` ink | `Inter` |
| **Company Admin (`apps/company-admin-web`)** | Bright Yellow `#EFD30B` + Charcoal `#1A1A19` | `#F9F8F4` bg, `#25251F` ink | `Inter` |
| **Delivery Partner App (`mobile/delivery-app`)** | **Buildora Navy `#1E3A8A` + High-Visibility Amber-Orange `#F97316` / `#EA580C` (brand continuity) + Safety Emerald `#15803D` (Accept/Delivered) + Charcoal Slate `#0F172A` (Map overlays/Status bar)** | High-contrast `#F8FAFC` daylight bg, crisp `#FFFFFF` cards, `>= 48dp` primary action buttons | `Inter` |

Design priorities tailored for sunlight/construction-site visibility & one-handed driving breaks:
- **Bottom Navigation (5 Tabs):** `1. Home` (Dashboard & Online toggle + Available Tasks shortcut), `2. Deliveries` (Active Delivery + Assigned Queue), `3. Earnings` (Payouts & Settlements), `4. History` (Completed/Cancelled/Rejected), `5. Profile` (KYC, Vehicle, Notifications, Support, Settings).
- **Persistent Active Delivery Bar / Quick Access:** When an assignment is active (`ASSIGNED`, `PICKED_UP`, `OUT_FOR_DELIVERY`), a persistent floating/pinned **"Active Delivery — Order #..."** bar stays visible across tabs so the driver is always 1 tap away from pickup/drop navigation.
- **Reduced Motion & Low-End Android:** Animations respect `MediaQuery.disableAnimationsOf(context)`; avoid heavy blur filters over live Google Maps views; use `cached_network_image` with memory cache limits and thumbnail sizes.

