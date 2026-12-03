# BUILDORA 60 — Customer Home Screen API & Caching Mapping

> **Date:** 2026-12-03

---

## 1. Home Screen API Endpoints & Data Flow

| Home Section | Endpoint & Method | Auth Required | Client Caching | Backend Optimization | Independent Error & Retry |
|---|---|---|---|---|---|
| **Promotional Banners & Store City** | `GET /api/v1/config/store` | No (Public) | `LocalCacheService` JSON cache (`30 min` TTL) | Gzip compression | Isolated `banners` slice (`HomeBannerCarousel`), Retry triggers `retryBanners()` only |
| **Quick Strip & Explore Categories** | `GET /api/v1/taxonomy` (`x-buildora-view: mobile-home`) | No (Public) | `LocalCacheService` JSON cache (`30 min` TTL) | Compact tree (`mainCategories` summary + `exploreCategories`), cached per tenant, gzipped (~613 KB → ~3 KB over wire) | Isolated `quickCategories` & `exploreCategories` slices, Retry triggers `retryCategories()` only |
| **New Launches Collections** | `GET /api/v1/new-launches` (`x-buildora-view: mobile-home`) | No (Public) | `LocalCacheService` JSON cache (`15 min` TTL) | Lean product projection (omits `descriptionHtml`/`faqs`), Map-indexed visibility, gzipped | Isolated `newLaunches` slice, Retry triggers `retryNewLaunches()` only |
| **Promotional Offers & Deals** | `GET /api/v1/deals` (`x-buildora-view: mobile-home`) | Optional Bearer (eligibility) | Cached only for public generic deals (`15 min` TTL) | Lean product projection + top 20 Home deals cap, gzipped | Isolated `dealOffers` & `dealProducts` slices |
| **Featured & Popular Products** | `GET /api/v1/products?page=1&limit=24` (`x-buildora-view: mobile-home`) | No (Public) | `LocalCacheService` JSON cache (`15 min` TTL) | Lean card projection, `Map`-indexed `vendorProducts` visibility check, gzipped | Isolated `featuredProducts` & `popularProducts` slices |
| **Unread Notification Count** | `GET /api/v1/notifications/unread-count` | Yes (Authenticated only) | Not cached to disk | Only invoked when `authFoundationProvider.isAuthenticated` | Silent non-blocking fallback (`0`) |
| **Default Saved Address Location** | `GET /api/v1/customer/addresses` | Yes (Authenticated only) | Last chosen pincode/city stored in `LocalCacheService` | Only invoked when authenticated & no explicit local selection exists | Non-blocking fallback stays at manual selector / store city |

---

## 2. Guardrails Preserved

- Product eligibility (`isActive`, `!isSuspended`, `approvalStatus == 'APPROVED'`, vendor `APPROVED`/`ACTIVE`, active category hierarchy) remains strictly enforced server-side.
- Cache TTL prevents permanently stale prices/availability; fresh background fetches replace cached slices cleanly.
- Non-idempotent requests (`POST`, `PUT`, `PATCH`, `DELETE`) are never retried automatically on timeout.
