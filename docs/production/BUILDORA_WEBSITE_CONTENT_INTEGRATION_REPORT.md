# BUILDORA 60 — Admin Website Content Integration Report

> **Date:** 2026-12-03  
> **Status:** **COMPLETED AND VERIFIED** (Backend, Customer Website & Customer Mobile App unit/widget/build + live Infinix X670 announcement/banner smoke test)

---

## 1. Audited Admin Content Schema & Backend Contract
Admin → Website Content (`apps/company-admin-web/src/pages/WebsiteContentPage.tsx`) manages 5 CMS content types stored in `CompanyContentRecord` (`status: 'DRAFT' | 'PUBLISHED' | 'UNPUBLISHED'`, `position`, optional `startDate`/`endDate`, `badge`, `title`, `subtitle`, `ctaLabel`, `ctaUrl`, `imageUrl`, `publishedPayload`):

| # | Admin Label | Backend `contentType` | `/config/store` Field | Customer Web Target | Customer Mobile Target | Status |
|---|---|---|---|---|---|---|
| 1 | Homepage Hero Banner | `BANNER` | `content.banners` | `HeroCarousel.tsx` | `HomeBannerCarousel` | **COMPLETED AND VERIFIED** |
| 2 | Top Announcement Bar | `ANNOUNCEMENT` | `content.announcements` | `Header.tsx` (top dismissible strip) | `HomeAnnouncementBar` in `HomeScreen` | **COMPLETED AND VERIFIED** |
| 3 | Featured Deal Block | `DEAL` | `content.deals` & `/deals` `dealsContent` | `FeaturedDealBlocksSection` in `HomePage.tsx` & `DealsPage.tsx` | `HomeCmsDealBlocksSection` in `HomeScreen` & `DealsScreen` | **COMPLETED AND VERIFIED** |
| 4 | New Launch Highlight | `NEW_LAUNCH` | `content.newLaunches` | `NewLaunchHighlightsSection` in `HomePage.tsx` | `HomeCmsNewLaunchHighlights` in `HomeScreen` | **COMPLETED AND VERIFIED** |
| 5 | Custom Homepage Section | `HOMEPAGE_SECTION` | `content.sections` | `CustomHomepageSections` in `HomePage.tsx` | `HomeCmsCustomSections` in `HomeScreen` | **COMPLETED AND VERIFIED** |

---

## 2. Backend Changes (`services/backend/api`)
- Extended `GET /api/v1/deals` in [catalogue.controller.ts](file:///e:/Moorthy%20Project/Buildora/services/backend/api/src/modules/catalogue/controllers/catalogue.controller.ts#L966-L976) to return `dealsContent: companyAdminDataService.getPublishedStorefrontContent(cleanTenant).deals` cleanly alongside existing `coupons`, `promotions`, and `products` (resolving the contract gap with `apps/customer-web/src/services/api.ts`).
- `company-admin.controller.ts` continues publishing/unpublishing/deleting via `realtimeBus.emitPublic('content.published', ...)` and serving published schedule-filtered blocks via `/api/v1/config/store` and `/api/v1/content/storefront`.

---

## 3. Customer Website Changes (`apps/customer-web`)
- Added shared filtering/sorting/URL safety utility [storefrontContent.ts](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/utils/storefrontContent.ts) (`filterPublishedCmsItems`, `resolveSafeCmsHref`).
- Added reusable CMS renderers [CmsContentBlocks.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/CmsContentBlocks.tsx) (`FeaturedDealBlocksSection`, `NewLaunchHighlightsSection`, `CustomHomepageSections`).
- Integrated Top Announcement Bar in [Header.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/components/common/Header.tsx), Deal Blocks / New Launch Highlights / Custom Homepage Sections in [HomePage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/HomePage.tsx), and `dealsContent` rendering in [DealsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/customer-web/src/pages/DealsPage.tsx).
- Verified `npm run build` (`tsc && vite build`) exited `0` (`dist/assets/index-*.js` built in `5.37s`).

---

## 4. Customer Mobile App Changes (`mobile/customer-app`)
- Added `HomeCmsBlock`, `HomeStorefrontCmsContent`, `HomeCmsBlockModel`, and `HomeStorefrontCmsContentModel` in [home_entities.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/domain/entities/home_entities.dart) and [home_models.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/data/models/home_models.dart).
- Updated [home_remote_datasource.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/data/datasources/home_remote_datasource.dart), [home_providers.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/presentation/providers/home_providers.dart), and [order_socket_service.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/core/realtime/order_socket_service.dart) to hydrate all CMS blocks from `/config/store` (and disk cache), dismiss announcements cleanly, and refresh on `content.published` Socket.IO events.
- Added [home_cms_sections.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/presentation/widgets/home_cms_sections.dart), integrated into [home_screen.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/home/presentation/screens/home_screen.dart), and wired `dealsContent` into [deal_entities.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/deals/domain/entities/deal_entities.dart), [deal_models.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/deals/data/models/deal_models.dart), and [deals_screen.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/lib/features/deals/presentation/screens/deals_screen.dart).
- Added [cms_website_content_test.dart](file:///e:/Moorthy%20Project/Buildora/mobile/customer-app/test/cms_website_content_test.dart); full Flutter test suite (`136 / 136`) passed, and live announcement bar + hero banner verified rendered on Infinix X670 (`192.168.0.156:44121`).
