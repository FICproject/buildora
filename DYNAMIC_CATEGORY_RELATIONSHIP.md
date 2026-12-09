# BUILDORA 60 – Dynamic Category Relationship

## 1. Hierarchy Mapping
- **Level 1 — Desktop Navigation (`DesktopNavItem` + `MainCategory`)**: Top-level navigation items (`itemType: 'MAIN_CATEGORY'`), dynamically listed in Admin Category Management's **Select Desktop Navigation** dropdown (`activeNavMainOptions`).
- **Level 2 — Main Category (`ChildCategory`)**: Created via **Add Main Category** under the selected Desktop Navigation (`mainCategoryId`), with `Display Order` (`sortOrder`) and `Status` (`isActive`).
- **Level 3 — Child Category (`ProductTypeNode`)**: Created via **Add Child Category** with cascading dropdown dependency:
  1. Select **Desktop Navigation** -> filters `taxonomy.childCategories` by `mainCategoryId` and resets the Main Category selection when changed.
  2. Select **Main Category** (`childCategoryId`).
  3. Enter **Child Category Name**, **Display Order**, and **Status**.

## 2. Lifecycle Synchronization Rules
| Action | Effect on `DesktopNavItem` | Effect on `MainCategory` | Effect on Child Categories & Products |
|---|---|---|---|
| **Create (`MAIN_CATEGORY`)** | Created & published immediately | Auto-created (or matched) & published | Ready to receive new Main & Child Categories |
| **Edit Display Name** | Updates `label` & `slug` | Syncs `name`, `slug`, and `/categories/<slug>` route | All relationships preserved intact |
| **Deactivate** | `isActive: false, isVisible: false` | `isActive: false, showInNavigation: false` | Hidden from active dropdowns & customer/vendor portals; all historical records preserved |
| **Reactivate** | `isActive: true, isVisible: true` | `isActive: true, showInNavigation: true` | Restored immediately without duplicates |
| **Delete** | Blocked if `ChildCategory` or `ProductType` dependencies exist | Removed only if 0 dependencies exist | Prevents orphaned categories and broken products |
