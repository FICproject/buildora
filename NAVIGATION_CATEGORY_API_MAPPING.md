# BUILDORA 60 – Navigation & Category API Mapping

## 1. Admin Endpoints (`CompanyAdminController` -> `TaxonomyService`)
- `GET /company-admin/catalog/taxonomy`: Returns `desktopNavigation`, `mainCategories`, `childCategories`, and `productTypes`.
- `POST /company-admin/catalog/navigation`: Calls `createDesktopNavItem(tenantId, payload)`. Auto-creates/links `MainCategory` for `MAIN_CATEGORY` items when `mainCategoryId` is omitted; emits `taxonomy.published` and `navigation.updated` via `realtimeBus.emitPublic(...)`.
- `PATCH /company-admin/catalog/navigation/:id`: Calls `updateDesktopNavItem(tenantId, id, payload)`. Syncs label, slug, order, active/visible state to linked `MainCategory`; emits `taxonomy.published` and `navigation.updated`.
- `DELETE /company-admin/catalog/navigation/:id`: Calls `deleteDesktopNavItem(tenantId, id)`. Rejects deletion with `400 BadRequestException` if linked Main/Child Categories exist; cleans up empty backing `MainCategory` when 0 dependencies exist; emits `taxonomy.published` and `navigation.updated`.
- `POST /company-admin/catalog/child-categories`: Creates Admin "Main Category" (`ChildCategory`) under `mainCategoryId`.
- `POST /company-admin/catalog/product-types`: Creates Admin "Child Category" (`ProductTypeNode`) under `mainCategoryId` + `childCategoryId`.

## 2. Consumer Endpoints (Customer & Vendor Portals)
- **Customer Website & Customer Mobile App** (`GET /taxonomy` & `GET /categories`): Uses `getPublishedDesktopNavigation(tenantId, false)` and `getPublishedTaxonomy(tenantId)` — excludes any `DesktopNavItem` or `MainCategory` where `isActive === false` or `showInNavigation === false`.
- **Vendor Website & Vendor Mobile App** (`GET /vendor/taxonomy`): Filters `mainCategories` using `m.isActive !== false && taxonomyService.isMainCategoryActiveForPortals(tenantId, m.id)` and `desktopNavigation` via `getPublishedDesktopNavigation(tenantId, false)`.
