# BUILDORA 60 — Customer App Performance Test & Benchmark Report

> **Date:** 2026-12-03

---

## 1. Pre-Fix vs. Post-Fix Backend API Benchmarks

### 1.1 Before Fix — Live Uncompressed Render Free Instance (`https://buildora-vl8k.onrender.com/api/v1`)
| Endpoint | Pre-Fix Latency | Pre-Fix Payload Size |
|---|---|---|
| `/health` | `306 ms` | `891 B` |
| `/config/store` | `250 ms` | `15,868 B` |
| `/taxonomy` | `891 ms` | `613,065 B` |
| `/new-launches` | `495 ms` | `105,316 B` |
| `/deals` | `244 ms` | `127,922 B` |
| `/products?page=1&limit=24` | `296 ms` | `62,529 B` |
| **Total Home Storefront Data** | — | **`924,700 B`** |

### 1.2 After Fix — Local Compiled Backend (`dist/main.js`, `Full` vs. `x-buildora-view: mobile-home` + `gzip`)
| Endpoint | Full Response (Web-Compatible) | Compact Uncompressed | Compact + Gzip Wire | Size Reduction (Wire vs Full) |
|---|---|---|---|---|
| `/config/store` | `9,186 B` (`10.32 ms`) | `9,186 B` | **`2,534 B`** (`4.3 ms`) | **72.4%** |
| `/taxonomy` | `613,367 B` (`25.15 ms`) | `3,991 B` | **`917 B`** (`9.56 ms`) | **99.85%** |
| `/new-launches` | `102,672 B` (`12.59 ms`) | `29,447 B` | **`5,430 B`** (`9.41 ms`) | **94.7%** |
| `/deals` | `113,799 B` (`9.06 ms`) | `21,457 B` | **`4,405 B`** (`7.1 ms`) | **96.1%** |
| `/products?page=1&limit=24` | `59,688 B` (`12.12 ms`) | `20,553 B` | **`3,987 B`** (`10.13 ms`) | **93.3%** |
| **Total Home Transfer** | **`898,712 B`** | **`84,634 B`** | **`17,273 B`** | **98.1%** |

*(Note: Customer Web / standard callers without `x-buildora-view: mobile-home` receive unchanged full JSON payloads, compressed via `gzip` whenever `Accept-Encoding: gzip` is present.)*

---

## 2. Startup & Runtime Optimization Comparison

| Metric / Behavior | Before Fix | After Fix |
|---|---|---|
| **Splash Minimum Hold (`BuildoraMotion.splashDuration`)** | `2,200 ms` fixed | `550 ms` (`300 ms` reduced-motion) |
| **Splash `/auth/session` Wait** | Blocking indefinitely up to `connectTimeout` + `receiveTimeout` (20–30s+) | Local token hydration `< 15 ms` + bounded `1,200 ms` wait in Splash with background async completion |
| **Returning User Home Render** | Empty skeletons (`isLoading: true`) waiting for all 5 APIs | Instant synchronous hydration from `LocalCacheService` (`isLoading: false` on cached slices) + background refresh |
| **Physical Device Debug API Default (`ENV` omitted)** | `http://10.0.2.2:3000/api/v1` (Emulator-only; `20s` timeout on phones) | Defaults to HTTPS staging (`https://buildora-vl8k.onrender.com/api/v1`); explicit `ENV=development` or `API_URL` still targets local |
| **Dio Concurrent Interceptor Queue** | `QueuedInterceptorsWrapper` (serial Keystore read per request) | Concurrent `InterceptorsWrapper` + in-memory `SecureStorageService` token cache + single-flight `Completer` 401 refresh lock |
| **Transient Read Recovery** | Zero retry | Controlled 1x `GET`-only retry (`250 ms` backoff) on `connectionTimeout`/`receiveTimeout`/`connectionError`/`502`/`503`/`504` |
| **All-Section Timeout UX** | Multiple duplicate `"Request timed out..."` boxes stacked | Single unified top banner with `Retry All` (`home_global_error_banner`) and section-isolated retry otherwise |

---

## 3. Automated Test, Static Analysis & Build Verification

- **Formatter:** `dart format .` → `260 files (0 changed) in 1.68 seconds`
- **Analyzer:** `flutter analyze --no-fatal-infos` → **0 errors, 0 warnings** (`17` pre-existing `info` notices)
- **Flutter Automated Suite (`flutter test`):** **133 / 133 tests passed in 32 seconds** across all 20 `test/*_test.dart` files (including 6 new automated tests in `test/home_performance_timeout_test.dart`).
- **Backend Build:** `npm run build` (`services/backend/api`) → Exited `0`, generated `dist/main.js`.

---

## 4. Remaining Environment / Live Checks Not Executed Here

- **Physical Android Phone Re-Run:** `adb devices -l` returned empty after wireless disconnect during final verification; deploy updated APK/run with `flutter run -d <DEVICE_ID>` on the Infinix X670 over Wi-Fi/4G to observe live startup and Home render on hardware (and deploy updated backend `services/backend/api` to Render to activate `gzip` + `x-buildora-view: mobile-home` on staging/production).
- **Render Free-Tier Idle Sleep:** Render `plan: free` still sleeps after 15 minutes of inactivity unless kept warm or upgraded to an always-on instance; the first wake-up hit after idle sleep can still trigger a cold start exceeding typical requests, now mitigated gracefully by 1x transient GET retry and accurate timeout messaging.
