# BUILDORA 60 — Customer App API Timeout & Error Root Cause Analysis

> **Audit Date:** 2026-12-03

---

## 1. Root Causes of Repeated Home Screen Timeout Errors

In the reported mobile screenshot, **Location Selection / RefreshIndicator**, **Promotional Banners**, **Explore Categories**, **New Launches**, and **Featured Products** failed simultaneously with `"Request timed out. Please check your connection and retry."`.

### Primary Root Causes

1. **Physical Device Defaulting to Android Emulator Loopback (`10.0.2.2:3000`) — P0:**
   - In `lib/config/app_config.dart`, running a debug build without `--dart-define=ENV=staging` or `--dart-define=API_URL=...` resolved `defaultTargetPlatform == TargetPlatform.android` to `http://10.0.2.2:3000/api/v1`.
   - `10.0.2.2` only routes on an Android Virtual Device emulator. On physical Android hardware (e.g., Infinix X670), every concurrent Home request stalls in TCP connect until `connectTimeout` (`20s`) expires, throwing `DioExceptionType.connectionTimeout`.

2. **Undifferentiated Timeout Error Mapping (`lib/core/network/api_exceptions.dart`) — P0:**
   - `mapDioException()` mapped `connectionTimeout`, `sendTimeout`, and `receiveTimeout` identically to `'Request timed out. Please check your connection and retry.'`.
   - When the Render free-tier service (`render.yaml` `plan: free`) cold-started after idle sleep (~30–50s) or took long to compute heavy responses, the UI misattributed server latency to the user's network connection.

3. **Uncompressed 925 KB Home JSON + Redundant `O(N*M)` Backend Computation — P1:**
   - `services/backend/api/src/main.ts` had no HTTP gzip compression middleware.
   - `GET /api/v1/taxonomy` returned `613,065 bytes` (5 overlapping representations of the category tree + `newLaunchCollections`) even though `HomeRemoteDataSource.fetchCategories()` only consumes `mainCategories` and `exploreCategories`.
   - `isProductCustomerVisible()` and `enrichStorefrontProduct()` in `products.controller.ts` each ran linear `vendorProducts.find(...)` scans per product on every request, and `buildTaxonomyData()` recomputed all counts synchronously on every `/taxonomy` request.

4. **`QueuedInterceptorsWrapper` Request Serialization (`lib/core/api/api_interceptors.dart`) — P1:**
   - `BuildoraAuthRefreshInterceptor` extended `QueuedInterceptorsWrapper`, forcing all concurrent Home `GET` requests through a serialized request queue awaiting `FlutterSecureStorage.getAccessToken()` (Android Keystore I/O) one-by-one.
   - Multiple concurrent `401` responses had no shared single-flight refresh `Completer`.

5. **Duplicate Error Banners & Missing Section Retry Isolation — P1:**
   - `HomeScreen` rendered individual error boxes inside Banners, Explore Categories, New Launches, and Featured Products **and** added a redundant `globalNetworkError` banner at the top when all failed.
   - Rapid taps on Retry were not deduplicated per section (`inFlight`), and `HomeNotifier` did not recover automatically when `connectivity_plus` transitioned back online.

---

## 2. Targeted Fixes Applied

| Area | Change Summary |
|---|---|
| **Backend Compression & Caching** | Added Node `zlib.gzip` response middleware in `services/backend/api/src/main.ts`, `Map` indexing for `vendorProducts`, short-lived tenant response cache with admin/vendor mutation invalidation, and `x-buildora-view: mobile-home` compact projections for `/taxonomy`, `/new-launches`, `/deals`, `/products` |
| **MongoDB Compound Indexes** | Added compound indexes (`tenantId`, `isActive`, `approvalStatus`, `sortOrder`, `mainCategoryId`, `childCategoryId`) in `platform-persistence.service.ts` |
| **Dio & Auth Storage** | Added in-memory access-token caching in `SecureStorageService`, switched interceptor to `InterceptorsWrapper` + single-flight `Completer` 401 refresh lock, calibrated timeouts (`12s` connect / `20s` receive), and added controlled 1x idempotent `GET`-only transient retry |
| **Error Classification** | Separated `TimeoutKind` (`connection` vs `receive`) and clear non-blaming user messages in `api_exceptions.dart` |
| **Home Caching & UX** | Added stale-while-revalidate Home section persistence in `LocalCacheService` (30-min TTL), per-section retry debounce guard, connectivity restore auto-retry, removal of stacked duplicate error banners, and non-blocking city/pincode hydration |
