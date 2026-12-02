# BUILDORA 60 — Vendor Mobile Application Master Architecture

> **Phase 0 Deliverable (1/12)** | **Target App**: `mobile/vendor-app` | **Reference Source**: `apps/vendor-web` & `services/backend/api`

---

## 1. Executive Summary & Ecosystem Isolation

BUILDORA 60 operates a multi-application monorepo (`Turborepo` + `pnpm`) powered by a shared NestJS + MongoDB Atlas (`buildora60`) backend. The new **Vendor Mobile Application** (`mobile/vendor-app`) is an independent Flutter application providing complete functional, workflow, data, and business-rule parity with the existing React/TypeScript **Vendor Website** (`apps/vendor-web`).

### Monorepo Application & Identifier Isolation

| Application | Directory | Technology | Android `applicationId` / iOS Bundle ID | Status |
|---|---|---|---|---|
| **Customer Website** | `apps/customer-web` | React + Vite + TS | N/A | Active (Untouched) |
| **Vendor Website** | `apps/vendor-web` | React + Vite + TS | N/A | Primary Parity Reference |
| **Company Admin Portal** | `apps/company-admin-web` | React + Vite + TS | N/A | Active (Untouched) |
| **Customer Mobile App** | `mobile/customer-app` | Flutter + Dart | `com.buildora.customer_app` / `com.buildora.customerApp` | Independent (Untouched) |
| **Delivery Partner App** | `mobile/delivery-app` | Flutter + Dart | `com.buildora.buildora_delivery_partner` / `com.buildora.buildoraDeliveryPartner` | Independent (Untouched) |
| **Vendor Mobile App** | `mobile/vendor-app` | Flutter + Dart | **`com.buildora.vendor_app`** / **`com.buildora.vendorApp`** | **New Independent App** |
| **Backend Monolith** | `services/backend/api` | NestJS + Mongoose | N/A | Single Source of Truth |

> [!IMPORTANT]
> **Strict Isolation Guarantee**: Development of `mobile/vendor-app` must never modify, overwrite, or disrupt `mobile/customer-app`, `mobile/delivery-app`, `apps/vendor-web`, `apps/customer-web`, or `apps/company-admin-web`. All data is served from the existing NestJS backend and MongoDB Atlas collections.

---

## 2. Verified Technology & Flutter Environment

### Local Flutter Toolchain (Verified)
- **Flutter SDK**: `3.47.2` (channel `stable`)
- **Dart SDK**: `3.13.2`
- **DevTools**: `2.60.0`
- **Existing Scaffold**: `mobile/vendor-app/pubspec.yaml` (`name: vendor_app`, `sdk: '>=3.0.0 <4.0.0'`, `flutter_lints: ^3.0.0`)

### Core Packages (Aligned with `mobile/customer-app` & `mobile/delivery-app`)

| Concern | Package | Version (Verified in Sibling Apps) | Purpose |
|---|---|---|---|
| **State Management** | `flutter_riverpod` | `^3.5.0` | Providers, `AsyncNotifier`, reactive feature state |
| **Routing & Guards** | `go_router` | `^18.1.5` | Declarative deep-linkable routes + auth/status redirects |
| **HTTP Client** | `dio` | `^5.11.1` | Centralized REST client, interceptors, multipart uploads, PDF download |
| **Secure Token Storage** | `flutter_secure_storage` | `^11.2.0` | Encrypted storage for JWT access & refresh tokens |
| **Local Preferences** | `shared_preferences` | `^2.5.6` | Cached non-sensitive preferences, onboarding flags |
| **Real-Time Events** | `socket_io_client` | `^3.1.6` | Connects to NestJS `/realtime` Socket.IO namespace |
| **Image Caching** | `cached_network_image` | `^4.0.7` | Product thumbnails, store logo, brand logos |
| **Typography** | `google_fonts` | `^9.0.0` | `Inter` font family matching `apps/vendor-web` |
| **Formatting** | `intl` | `^0.20.3` | `en_IN` INR currency (`₹`) and date formatting |
| **Connectivity** | `connectivity_plus` | `^7.3.2` | Offline detection and graceful network recovery |
| **OTP Input** | `pinput` | `^7.0.0` | 6-digit OTP verification UI |
| **Loading Shimmer** | `shimmer` | `^4.0.0` | Skeleton loading states for lists & KPIs |
| **External Links / Share** | `url_launcher`, `share_plus`, `path_provider` | `^6.3.3`, `^13.3.1`, `^2.1.6` | GST Invoice PDF viewing/sharing, helpline `tel:` / `mailto:` |
| **File & Image Pickers** | `image_picker`, `file_picker` | Compatible latest | Product images (JPG/PNG/WEBP), Logo, KYC docs (PDF/Images), CSV import |
| **Testing** | `mocktail`, `http_mock_adapter` | `^1.0.5`, `^0.6.1` | Unit, provider, repository, and Dio interceptor testing |
| **Push (Conditional)** | `firebase_core`, `firebase_messaging` | `^5.2.0`, `^17.1.0` | **Deferred/Conditional** — backend currently has no FCM integration |

> [!NOTE]
> **Firebase / FCM Audit Finding**: A repository-wide search of `services/backend/api/src` confirmed **zero** Firebase Admin SDK, FCM dispatch, or device push-token registration endpoints exist yet. Therefore, real-time notifications in Phase 1–13 will use the verified Socket.IO `/realtime` gateway and REST polling (`GET /api/v1/vendor/notifications`), with `firebase_core` / `firebase_messaging` only wired if backend FCM credentials and token registration endpoints are provisioned.

---

## 3. System Architecture Diagram

```mermaid
flowchart LR
    subgraph VendorMobile ["mobile/vendor-app (Flutter + Riverpod + GoRouter)"]
        UI["Feature Screens & Design System\n(Terracotta #943D24 + Gold #F6C453)"]
        State["Riverpod Notifiers & Controllers"]
        Repo["Domain Repositories"]
        Net["DioClient (Auth + Retry + Warmup)"]
        SIO["RealtimeSocketService (/realtime)"]
        Sec["FlutterSecureStorage (JWT + Refresh)"]
    end

    subgraph NestBackend ["services/backend/api (NestJS Monolith :3000)"]
        VC["VendorController\n(/api/v1/vendor/*)"]
        NC["NotificationsController\n(/api/v1/notifications/*)"]
        FLS["FulfilmentLifecycleService"]
        VAS["VendorAnalyticsService"]
        VSS["VendorSecurityService"]
        STG["StorageService (Local / S3)"]
        RGW["RealtimeGateway (/realtime)"]
    end

    subgraph DataLayer ["MongoDB Atlas (buildora60)"]
        VCol[("vendors")]
        PCol[("platform_products, tax/categories")]
        OCol[("platform_orders, platform_shipments,\ndispatch_assignments, vendor_invoices")]
        WCol[("platform_warehouses,\nplatform_stock_movements")]
        FCol[("platform_settlements, platform_returns,\nplatform_notifications, platform_support_tickets")]
    end

    UI --> State --> Repo
    Repo --> Net
    State --> SIO
    Net <--> Sec
    Net -->|HTTPS + Bearer + X-Tenant-ID| VC
    Net -->|HTTPS + Bearer + X-Tenant-ID| NC
    SIO <-->|WebSocket / Polling| RGW
    VC --> FLS
    VC --> VAS
    VC --> VSS
    VC --> STG
    VC --> VCol
    VC --> PCol
    FLS --> OCol
    VC --> WCol
    VC --> FCol
```

---

## 4. Environment & Configuration Strategy

Extracted from `apps/vendor-web/src/config/index.ts` and `render.yaml`:

| Environment | API Base URL | Socket.IO Origin | Default Tenant ID |
|---|---|---|---|
| **Local Dev (Web/iOS Sim)** | `http://localhost:3000/api/v1` | `http://localhost:3000` | `tenant-buildora-blr` |
| **Local Dev (Android Emulator)** | `http://10.0.2.2:3000/api/v1` | `http://10.0.2.2:3000` | `tenant-buildora-blr` |
| **Production (Render)** | `https://buildora-vl8k.onrender.com/api/v1` | `https://buildora-vl8k.onrender.com` | `tenant-buildora-blr` |

- Configured via `--dart-define=API_BASE_URL=...` and `--dart-define=DEFAULT_TENANT_ID=tenant-buildora-blr` (zero secrets in source code).
- **Render Free-Tier Warmup**: Mirror `warmupBackend()` from `apps/vendor-web/src/services/apiClient.ts` by issuing a non-blocking `GET /health` request on Splash/Login screen mount with `requestTimeout: 65s` and `uploadTimeout: 75s` to tolerate Render cold starts.

---

## 5. Proposed Flutter Directory Structure (`mobile/vendor-app/lib/`)

Adapts the existing placeholder folders in `mobile/vendor-app/lib/` into a clean, scalable feature-first architecture without duplicate layers:

```text
lib/
├── app/
│   └── vendor_app.dart                 # MaterialApp.router + Riverpod root + Realtime lifecycle
├── core/
│   ├── config/
│   │   └── app_config.dart             # --dart-define env config (API URL, tenant, timeouts)
│   ├── constants/
│   │   ├── api_endpoints.dart          # All /vendor/* and /notifications/* endpoint constants
│   │   └── validation_constants.dart   # Regexes & limits mirroring @buildora/validation
│   ├── errors/
│   │   ├── app_exception.dart          # Typed ApiException, NetworkException, AuthLockoutException
│   │   └── error_mapper.dart           # DioException -> user-friendly vendor message mapper
│   ├── network/
│   │   ├── dio_client.dart             # Dio setup, X-Tenant-ID, GET dedup, transient 502-504 retry
│   │   └── auth_interceptor.dart       # Bearer token injection + single-flight 401 refresh replay
│   ├── storage/
│   │   ├── secure_storage_service.dart # Access token, refresh token (FlutterSecureStorage)
│   │   └── preferences_service.dart    # Cached non-sensitive vendor summary & UI prefs
│   ├── socket/
│   │   └── realtime_service.dart       # Socket.IO /realtime client + typed event stream + dedup
│   ├── routing/
│   │   ├── app_routes.dart             # Route path constants
│   │   └── app_router.dart             # GoRouter + status-based redirect guard
│   ├── theme/
│   │   ├── app_colors.dart             # Exact #943D24 / #F6C453 / #F8F7F5 palette
│   │   ├── app_typography.dart         # Inter typography scale
│   │   └── app_theme.dart              # ThemeData, InputDecoration, Card/Button styles
│   ├── utils/
│   │   ├── formatters.dart             # INR currency, Indian dates, PII masking helpers
│   │   └── validators.dart             # Full parity with @buildora/validation (GSTIN Mod-36, PAN, etc.)
│   └── widgets/                        # Shared UI kit (buttons, cards, badges, skeletons, sheets)
├── features/
│   ├── splash/                         # Cold-start warmup + session bootstrap
│   ├── auth/                           # Login (Password & OTP), Forgot Password, Status gates
│   ├── registration/                   # 5-step Registration Wizard + Review + Resubmission
│   ├── onboarding/                     # 4-step Post-approval Onboarding Wizard
│   ├── kyc/                            # KYC document viewer, history, replacement & admin requests
│   ├── dashboard/                      # KPI grid, interactive charts, drilldown, action queues
│   ├── products/                       # Catalog list, 5-step/11-section Wizard, variants, approvals
│   ├── inventory/                      # Stock levels, warehouse stock, adjust modal, movement ledger
│   ├── warehouses/                     # Vendor-owned pickup depots CRUD + primary toggle
│   ├── orders/                         # Order list, 8 summary tabs, filters, OrderDetailsSheet
│   ├── fulfilment/                     # Accept, Reject, Start Preparing, Picking/Packing, Ready for Pickup
│   ├── pricing_offers/                 # Bulk pricing tiers, promotions, product/variant pricing
│   ├── new_launches/                   # Featured new launches management
│   ├── returns/                        # Return requests & inspection/restock workflow
│   ├── earnings/                       # Settlements, payout summary, request payout, UTR details
│   ├── invoices/                       # GST Tax Invoices list, immutable preview, A4 PDF download
│   ├── reports/                        # Sales, Brands, Orders, Products, Inventory, Settlements + CSV export
│   ├── customers/                      # B2B/B2C customer directory + product reviews & replies
│   ├── notifications/                  # Notification center, category & read filters, clear actions
│   ├── profile/                        # Business profile, logo upload, GST/MSME, bank details
│   ├── settings/                       # Team RBAC (7 roles), 2FA/password, notif prefs, hours
│   └── support/                        # Support tickets list, creation, real-time reply thread
└── main.dart
```

---

## 6. Key Audit Findings & Architectural Decisions

1. **Brand Identity Correction**: Older documentation (`docs/vendor-portal/vendor-implementation-progress.md`) referenced an older Navy/Blue palette (`#0f172a` / `#2563eb`). Inspection of current `apps/vendor-web/tailwind.config.js` and `index.css` confirms the live brand identity is **Terracotta (`#943D24`) + Construction Gold (`#F6C453`) + Warm Sand (`#F8F7F5`)**. The mobile app must use this current live identity.
2. **Authoritative Order Fulfilment Separation**: `vendor.controller.ts` explicitly throws `403 Forbidden` if a vendor attempts to mark an order `PICKED_UP`, `DISPATCHED`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`, or `DELIVERED`, or calls `/orders/:id/handover`. Legacy UI buttons in `VendorDashboardPage.tsx` (`Dispatch`) and `VendorDeliveryPage.tsx` (`Assign Delivery`, `Mark Delivered`) violate this backend rule. Mobile will strictly implement the authoritative flow (`Accept -> Start Preparing -> Ready for Pickup`) and display live read-only Delivery Partner tracking.
3. **Notifications Endpoint Mismatch**: `apps/vendor-web` calls `PATCH /vendor/notifications/:id/read`, `PATCH /vendor/notifications/read-all`, and `DELETE /vendor/notifications/*`, whereas `vendor.controller.ts` only implements `PUT /vendor/notifications/:id/read` and `PUT /vendor/notifications/read-all`. Meanwhile, `notifications.controller.ts` (`/api/v1/notifications`) implements `PATCH`, `POST mark-all-read`, and `DELETE` for vendor JWTs. Mobile will align with `/api/v1/notifications` (or documented minimal backend alignment on `/vendor/notifications`).
4. **Vendor-Owned Pickup Warehouses**: BUILDORA 60 does not store vendor goods in platform-owned warehouses. Orders map to vendor-owned pickup locations (`platform_warehouses` where `ownershipType === 'VENDOR_OWNED'`), falling back to the vendor's registered business address (`vwh-addr-<vendorId>`) if no custom warehouse exists.
