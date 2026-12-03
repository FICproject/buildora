# BUILDORA 60 — Backend Performance Audit & Benchmark Report

> **Date:** 2026-12-03  
> **Local Code & Build Status:** **COMPLETED AND VERIFIED**  
> **Remote Render Status:** **WAITING FOR USER APPROVAL** (local changes not yet pushed to `origin/main` / deployed to Render)

---

## 1. Audited Local Backend Changes
Inspected [main.ts](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/main.ts), [catalogue.controller.ts](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/modules/catalogue/controllers/catalogue.controller.ts), [products.controller.ts](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/modules/products/controllers/products.controller.ts), and [platform-persistence.service.ts](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/database/platform-persistence.service.ts):

1. **HTTP Gzip Compression (`main.ts`):** Wraps `res.json` for JSON bodies `>= 1024` bytes when client sends `Accept-Encoding: gzip`, setting `Content-Encoding: gzip` and `Vary: Accept-Encoding`. PDFKit streams and binary file downloads bypass `res.json` untouched.
2. **Scoped Compact View (`x-buildora-view: mobile-home` / `?view=mobile-home`):**
   - Only activates when explicitly requested via header/query param. Standard Website, Vendor, and Admin callers receive full schemas untouched.
   - `/taxonomy` omits redundant trees (`allMainCategories`, `tree`, `childCategories`, `productTypes`, `navigationSections`, `newLaunchCollections`) while preserving active/published `mainCategories` and `exploreCategories`.
   - `/new-launches`, `/deals`, `/products` strip heavy PDP-only HTML/FAQ blobs via `toCompactProductSummary` while preserving visibility checks (`isProductCustomerVisible`) and card fields.
3. **O(1) Vendor Product Lookup (`products.controller.ts`):** Replaced nested `vendorProducts.find(...)` linear scans in `isProductCustomerVisible` and `enrichStorefrontProduct` with `buildVendorProductLookup()` (`Map<string, any>`). Note: index maps belong in `products.controller.ts`, not `main.ts`.
4. **MongoDB Compound Indexes (`platform-persistence.service.ts`):** Added compound indexes for `PlatformProductSchema`, `MainCategorySchema`, `ChildCategorySchema`, `ProductTypeSchema`, and `NewLaunchCollectionSchema`.

---

## 2. Measured Payload & Endpoint Regression Results (Local Compiled `dist/main.js`, Port 3199)

| Endpoint | Standard Response (`x-tenant-id`) | Compact + `gzip` (`mobile-home`) | Wire Reduction |
|---|---|---|---|
| `GET /api/v1/config/store` | `9,186 B` (`10.32 ms`) | `2,534 B` (`4.3 ms`) | **72.4%** |
| `GET /api/v1/taxonomy` | `613,367 B` (`25.15 ms`) | `917 B` (`9.56 ms`) | **99.85%** |
| `GET /api/v1/new-launches` | `102,672 B` (`12.59 ms`) | `5,430 B` (`9.41 ms`) | **94.7%** |
| `GET /api/v1/deals` | `113,799 B` (`9.06 ms`) | `4,405 B` (`7.1 ms`) | **96.1%** |
| `GET /api/v1/products?page=1&limit=24` | `59,688 B` (`12.12 ms`) | `3,987 B` (`10.13 ms`) | **93.3%** |
| **Combined 5-Endpoint Home Transfer** | **`898,712 B`** | **`17,273 B`** | **98.1%** |

**Additional Verified Contracts:**
- `/deals` keys verified: `coupons,promotions,dealsContent,products` (`HTTP 200`, `success: true`).
- `/taxonomy`, `/taxonomy?view=mobile-home`, `/categories`, `/new-launches`, `/products?page=1&limit=10`, `/faqs` all returned `HTTP 200 ok=true`.
- Backend TypeScript build (`npm run build`) succeeded cleanly (`dist/main.js` generated). Note: `npm test` (`jest`) cannot execute in this package because `jest` is not installed in `services/backend/api/package.json`.
