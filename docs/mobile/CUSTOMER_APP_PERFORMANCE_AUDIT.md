# BUILDORA 60 — Customer Mobile App Performance Audit

> **Audit Date:** 2026-12-03  
> **Scope:** Application Startup, Network Stack (`Dio`), Home Screen Loading, Location Hydration, State Management, Image Delivery, and NestJS Backend Storefront Endpoints (`services/backend/api`)

---

## 1. Executive Summary of Findings

Inspected `mobile/customer-app` and `services/backend/api` following the live mobile device timeout screenshot showing repeated `"Request timed out. Please check your connection and retry."` errors across Location, Promotional Banners, Explore Categories, New Launches, and Featured Products.

Six concrete root causes were identified (1 P0, 4 P1, 1 P2):

| Bug ID | Severity | Area | Root Cause | Responsibility |
|---|---|---|---|---|
| **BUG-01** | **P0** | Environment & Timeout Mapping | Physical Android debug builds without `--dart-define=ENV=...` defaulted to emulator-only `http://10.0.2.2:3000/api/v1` (hanging 20s per call); Render free-tier cold start + undifferentiated `TimeoutException` message blamed user connectivity on every timeout | Flutter (`app_config.dart`, `api_exceptions.dart`) |
| **BUG-02** | **P1** | Startup & Splash | `StartupController.initialize()` waited for `BuildoraMotion.splashDuration` (`2200ms`) AND synchronously blocked navigation on network `GET /auth/session` (plus up to 2 sequential refresh calls) before leaving `SplashScreen` | Flutter (`startup_controller.dart`, `auth_foundation_notifier.dart`, `basic_animations.dart`) |
| **BUG-03** | **P1** | Dio Queue & Keystore I/O | `BuildoraAuthRefreshInterceptor` extended `QueuedInterceptorsWrapper`, serializing concurrent requests behind `FlutterSecureStorage.getAccessToken()` Android Keystore I/O with no single-flight 401 refresh lock and no controlled transient `GET` retry | Flutter (`api_interceptors.dart`, `secure_storage_service.dart`, `dio_client.dart`) |
| **BUG-04** | **P1** | Backend Payload & Query Scans | Live `/taxonomy` sent **613,065 bytes** (4x duplicate category trees); total Home JSON was **924,700 bytes uncompressed** (no gzip middleware in `main.ts`), plus `O(N*M)` `vendorProducts.find` linear scans in `isProductCustomerVisible` & `enrichStorefrontProduct` and missing compound MongoDB product/category indexes | Backend (`main.ts`, `catalogue.controller.ts`, `products.controller.ts`, `platform-persistence.service.ts`) + Flutter (`home_remote_datasource.dart`) |
| **BUG-05** | **P1** | Home Cache, Duplicate Banners & Location | Zero disk cache for public Home slices (`banners`, `categories`, `newLaunches`, `deals`, `products`); redundant `globalNetworkError` banner stacked above 3 section error cards; no in-flight per-section retry guard; no reconnect auto-recovery on `connectivity_plus` restore; full `cartProvider`/`wishlistProvider` watches triggering whole-carousel rebuilds | Flutter (`local_cache_service.dart`, `home_providers.dart`, `home_screen.dart`, `home_product_section.dart`) |
| **BUG-06** | **P2** | Splash Animation & Skeleton Stability | Fixed 2.2s minimum splash hold and minor layout height differences between Home skeleton placeholders and loaded carousels | Flutter (`splash_screen.dart`, `home_*` widgets) |

---

## 2. Live Pre-Fix Measurements (Observed 2026-12-03)

Measured directly against `https://buildora-vl8k.onrender.com/api/v1` (warm instance, uncompressed):

| Endpoint | HTTP Status | Pre-Fix Latency | Pre-Fix Payload Size |
|---|---|---|---|
| `GET /api/v1/health` | `200` | `306 ms` | `891 B` |
| `GET /api/v1/config/store` | `200` | `250 ms` | `15,868 B` |
| `GET /api/v1/taxonomy` | `200` | `891 ms` | **`613,065 B`** |
| `GET /api/v1/new-launches` | `200` | `495 ms` | **`105,316 B`** |
| `GET /api/v1/deals` | `200` | `244 ms` | **`127,922 B`** |
| `GET /api/v1/products?page=1&limit=24` | `200` | `296 ms` | `62,529 B` |
| **Combined Home Storefront Payload** | — | — | **`924,700 B` (~903 KiB uncompressed)** |

Breakdown of `GET /api/v1/taxonomy` redundant keys:
- `mainCategories`: `117,169` chars
- `allMainCategories`: `117,169` chars *(100% duplicate)*
- `tree`: `117,169` chars *(100% duplicate)*
- `childCategories`: `114,405` chars *(duplicate of nested children)*
- `productTypes`: `48,386` chars *(duplicate of nested types)*
- `newLaunchCollections`: `46,320` chars *(unused by Home Categories)*
- `navigationSections`: `32,991` chars
- `exploreCategories`: `21,921` chars
- `brands`: `3,724` chars
- `desktopNavigation`: `2,407` chars

*(See [CUSTOMER_APP_API_TIMEOUT_ANALYSIS.md](file:///e:/Moorthy%20Project/Buildora/docs/mobile/CUSTOMER_APP_API_TIMEOUT_ANALYSIS.md), [CUSTOMER_APP_STARTUP_OPTIMIZATION.md](file:///e:/Moorthy%20Project/Buildora/docs/mobile/CUSTOMER_APP_STARTUP_OPTIMIZATION.md), and [CUSTOMER_APP_PERFORMANCE_TEST_REPORT.md](file:///e:/Moorthy%20Project/Buildora/docs/mobile/CUSTOMER_APP_PERFORMANCE_TEST_REPORT.md) for full post-fix benchmarks: `898.7 KB` -> `17.3 KB` gzipped mobile Home transfer and `133 / 133` passing Flutter tests.)*
