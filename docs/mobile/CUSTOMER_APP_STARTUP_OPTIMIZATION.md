# BUILDORA 60 — Customer App Startup & Location Optimization Architecture

> **Date:** 2026-12-03

---

## 1. Pre-Fix Startup Bottlenecks

| Step | Pre-Fix Implementation | Latency Impact | Problem |
|---|---|---|---|
| **1. `AppBootstrap.run`** | Awaits `SharedPreferences.getInstance()` + conditional `Firebase.initializeApp()` | Fast locally (~30-80ms), OK | Clean when `firebaseConfigured=false` |
| **2. `SplashScreen` + `StartupController`** | `Future.wait([Future.delayed(2200ms), _restoreAndCheck()])` | **2,200ms minimum + up to 20–30s network stall** | Hard-coded 2.2s splash hold **plus** blocking `GET /auth/session` (and sequential `POST /auth/refresh` + retry `GET /auth/session`) before entering Home |
| **3. Home Hydration** | Starts only after `context.go(RouteNames.home)` completes; empty `HomeSectionSlice(isLoading: true)` | Skeletons blocked on 5–7 cold HTTP calls | Returning users saw blank skeletons every launch instead of valid cached storefront slices |
| **4. Concurrent Dio Queue** | `QueuedInterceptorsWrapper` awaits `SecureStorage.getAccessToken()` per request | Sequential Keystore I/O across 7 requests | Stalled parallel Home fetches |

---

## 2. Optimized Non-Blocking Startup Sequence

1. **Immediate Local Auth Hydration:**
   - `AuthFoundationNotifier.hydrateCachedSession()` reads local `accessToken` + cached `userJson` from `SecureStorageService` in memory (< 15ms) and marks initial auth state without waiting on HTTP `/auth/session`.
   - `StartupController.initialize()` waits only a brief branded hold (`550ms`, overridable via `splashMinimumDurationProvider` and `300ms` under reduce-motion), navigates directly to Onboarding or Home, and kicks off `AuthFoundationNotifier.revalidateSessionInBackground()` asynchronously (`unawaited`).
   - If the server later reports `401` / invalid / suspended account, `clearSession()` + `markSessionExpired()` cleanly updates reactive auth state without holding the splash screen captive.

2. **Instant Stale-While-Revalidate Home Cache:**
   - `HomeNotifier.build()` hydrates cached public storefront slices (`banners`, `categories`, `newLaunches`, `deals`, `products`) + saved delivery location synchronously from `LocalCacheService` before the first Home frame paints.
   - `loadInitial()` fetches fresh API sections concurrently in the background without wiping visible cached items, preserving loaded sections even if an individual endpoint fails.

3. **Non-Blocking Location Resolution:**
   - Saved `pincode`/`city` loads synchronously from `SharedPreferences`.
   - `HomeScreen` never requests or blocks on GPS before rendering.
   - When `/config/store` returns `storeCity` and the user has not chosen a pincode yet, the top bar displays the serviceable store city context clearly (`Delivering in <city>`) while allowing manual pincode entry or authenticated saved-address switching on tap.
