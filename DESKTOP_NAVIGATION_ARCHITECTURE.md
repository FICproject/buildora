# BUILDORA 60 – Desktop Navigation Architecture

## 1. Root Cause of the Previous Gap
- In the previous implementation, creating a `MAIN_CATEGORY` Desktop Navigation item (`CatalogProductsPage.tsx` & `TaxonomyService.createDesktopNavItem`) required selecting an *already-existing* `MainCategory` (`mainCategoryId`).
- Admins could not create a standalone new Desktop Navigation item for Category Management without an existing `MainCategory`, and `CUSTOM_LINK` items were excluded from Category Management (`activeNavMainOptions`), so newly added navigation items never appeared in Category Management's `Select Desktop Navigation` dropdown.
- Furthermore, editing or deactivating a `DesktopNavItem` did not synchronize `name`, `slug`, `isActive`, `showInNavigation`, or `sortOrder` back to its linked `MainCategory`.

## 2. Single Source of Truth Architecture
```
DesktopNavItem (itemType: 'MAIN_CATEGORY')
    └── linked 1:1 via mainCategoryId ──> MainCategory (backing top-level bucket)
                                              └── ChildCategory (Admin "Main Category")
                                                    └── ProductTypeNode (Admin "Child Category")
                                                          └── Products
```
- **Main Category Navigation (`MAIN_CATEGORY`)**: Automatically creates (or links by slug/name) a backing `MainCategory` when created without `mainCategoryId`, and synchronizes rename, display order, activation, deactivation, and dependency-checked removal.
- **Custom Navigation Link (`CUSTOM_LINK`)**: Validated internal (`/path`) or external (`https://...`) route; kept completely separate from the product category hierarchy (`mainCategoryId = undefined`).
