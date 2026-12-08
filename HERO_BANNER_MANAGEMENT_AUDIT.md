# BUILDORA 60 – Hero Banner Management System Audit

## 1. Existing Architecture Inventory

### 1.1 Company Admin Website (`apps/company-admin-web`)
- **Existing CMS Page**: [WebsiteContentPage.tsx](apps/company-admin-web/src/pages/WebsiteContentPage.tsx)
- **Existing Content Types**: `ANNOUNCEMENT` (Top Announcement Bar) and `BANNER` (Homepage Hero Banner).
- **Existing Capabilities**:
  - Lists all CMS blocks (`GET /api/v1/company-admin/content`) sorted by `position`.
  - Creates drafts (`POST /api/v1/company-admin/content`), edits (`PATCH /api/v1/company-admin/content/:id`), publishes (`POST /api/v1/company-admin/content/:id/publish`), unpublishes (`POST /api/v1/company-admin/content/:id/unpublish`), deletes (`DELETE /api/v1/company-admin/content/:id`).
  - Uploads single banner image via `POST /api/v1/company-admin/catalog/upload-image` (`adminApi.uploadCatalogImage`).
- **Existing Approval Pattern Reference**: [ProductApprovalsPage.tsx](apps/company-admin-web/src/pages/ProductApprovalsPage.tsx) (`PENDING_APPROVAL`, `APPROVED`, `REJECTED`, rejection reason modal, audit/version history).

### 1.2 Vendor Website (`apps/vendor-web`)
- **Gap Identified**: `apps/vendor-web` currently has no Website Content / Hero Banner Proposal page or navigation link in [VendorSidebar.tsx](apps/vendor-web/src/layouts/VendorSidebar.tsx) or [routes/index.tsx](apps/vendor-web/src/routes/index.tsx).
- **Existing Media Upload Pattern**: [ProductImagesSection.tsx](apps/vendor-web/src/components/products/ProductImagesSection.tsx) using `vendorApi.uploadProductImage` (`POST /api/v1/vendor/products/upload-image`).
- **Existing Auth Guard**: Backend [vendor.controller.ts](services/backend/api/src/modules/vendors/controllers/vendor.controller.ts) enforces `resolveStrictAuthenticatedVendor(authHeader)` + `assertOperationalVendor(vendor)` (only `APPROVED` / `ACTIVE` vendors).

### 1.3 Customer Website (`apps/customer-web`)
- **Hero Banner Container**: [HomePage.tsx](apps/customer-web/src/pages/HomePage.tsx) right column (`lg:col-span-5`) rendering [HeroCarousel.tsx](apps/customer-web/src/components/common/HeroCarousel.tsx).
- **Data Flow**:
  - Reads `useStoreConfigStore((s) => s.config)` populated from `GET /api/v1/config/store` (delegates to `companyAdminDataService.getPublishedStorefrontContent(cleanTenant)`).
  - Real-time refresh listener on Socket.IO event `content.published` in [realtime.ts](apps/customer-web/src/services/realtime.ts).
  - Utilities in [storefrontContent.ts](apps/customer-web/src/utils/storefrontContent.ts) (`filterPublishedCmsItems`, `resolveSafeCmsHref`).
- **Gaps Identified**:
  - Single `imageUrl` only; no dedicated responsive `desktopImageUrl` / `mobileImageUrl`.
  - No `approvalStatus` filtering on client/shared parser beyond `status === 'PUBLISHED'`.

### 1.4 Customer Mobile App (`mobile/customer-app`)
- **Hero Banner Container**: [home_banner_carousel.dart](mobile/customer-app/lib/features/home/presentation/widgets/home_banner_carousel.dart) rendered inside [home_screen.dart](mobile/customer-app/lib/features/home/presentation/screens/home_screen.dart).
- **Data Flow**:
  - [home_remote_datasource.dart](mobile/customer-app/lib/features/home/data/datasources/home_remote_datasource.dart) calls `GET /api/v1/config/store` (`ApiEndpoints.storeConfig`), caches in `LocalCacheService` (`5 min` TTL), and parses via `HomeBannerModel.tryFromJson`.
  - [home_providers.dart](mobile/customer-app/lib/features/home/presentation/providers/home_providers.dart) listens to `orderSocketProvider` event `content.published` -> calls `invalidateStorefrontCmsCache()` + `retryBanners()`.
- **Gaps Identified**:
  - `HomeBannerModel.tryFromJson` only excluded `DRAFT`, `INACTIVE`, `ARCHIVED` rather than requiring `status == 'PUBLISHED'` and `approvalStatus == 'APPROVED'` (when present) and schedule bounds (`startDate`/`endDate`).
  - Only read `imageUrl`; did not prefer responsive `mobileImageUrl` over `desktopImageUrl`.

### 1.5 Backend & Storage (`services/backend/api`)
- **CMS Controller**: [company-admin.controller.ts](services/backend/api/src/modules/company-admin/controllers/company-admin.controller.ts) lines 5464–5665.
- **Public Content Controller**: [content.controller.ts](services/backend/api/src/modules/content/controllers/content.controller.ts) (`GET /api/v1/content/storefront`, `Cache-Control: no-store`).
- **Storefront Config Endpoint**: [catalogue.controller.ts](services/backend/api/src/modules/catalogue/controllers/catalogue.controller.ts) (`GET /api/v1/config/store`).
- **Data & Persistence**:
  - [company-admin-data.service.ts](services/backend/api/src/modules/company-admin/services/company-admin-data.service.ts): `CompanyContentRecord` in `contentItems` `Map`, `getPublishedStorefrontContent(tenantId)`.
  - [company-admin-persistence.service.ts](services/backend/api/src/modules/company-admin/services/company-admin-persistence.service.ts): `CompanyContentModel` (`company_content_items` collection, `strict: false`).
- **Storage Service**: [storage.service.ts](services/backend/api/src/modules/vendors/services/storage.service.ts) + `@buildora/validation` (`detectImageSignature`, `extractImageDimensionsFromBuffer`) validates binary magic bytes + pixel dimensions + persists binary files in `uploads/` and `StoredBinaryFileModel` (MongoDB).
- **Realtime Bus**: [realtime-bus.ts](services/backend/api/src/modules/realtime/realtime-bus.ts) emits `content.published` to `tenant:<id>:public` and `tenant:<id>:admin`.

---

## 2. Enhancement Strategy (Reuse & Extend)
1. **Do NOT create duplicate CMS tables, parallel public endpoints, or separate upload services.** Extend existing `CompanyContentRecord` (`BANNER`), `CompanyContentModel`, `StorageService`, `CompanyAdminController`, `VendorController`, `HeroCarousel.tsx`, and `HomeBannerCarousel`.
2. **Enforce strict security & lifecycle invariants on the backend**:
   - Storefront queries (`getPublishedStorefrontContent`) only emit `BANNER` items where `status === 'PUBLISHED'`, `approvalStatus === 'APPROVED'` (or legacy admin seed backfilled as `APPROVED`), `isActive !== false`, and `startDate`/`endDate` include `now`.
   - Separate `desktopImageUrl` and `mobileImageUrl` fields (keeping `imageUrl` synced to `desktopImageUrl` for full backward compatibility).
   - Dedicated hero-banner upload validation (`JPG`, `JPEG`, `PNG`, `WEBP`, magic bytes verified, <= 2 MB, pixel dimensions & aspect ratio verified per `DESKTOP` / `MOBILE` slot).
