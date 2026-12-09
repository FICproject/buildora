# Admin Websites (`apps/company-admin-web`, `apps/platform-admin-web`) – Responsive Report

## 1. Scope Note
- `apps/platform-admin-web` is currently an unimplemented scaffold (`export {};` placeholders only).
- All active Admin & Super Admin functionality resides in `apps/company-admin-web`.

## 2. Shared Foundation & Issues Fixed (`apps/company-admin-web`)
1. **Shared CSS** ([index.css](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/index.css)): Added `.responsive-container`, `.table-responsive-wrap`, and `.touch-target`.
2. **Warehouse Form Modal Bug** ([WarehouseFormModal.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/components/WarehouseFormModal.tsx)): Fixed `maxWidth="lg"` (invalid Tailwind class) to `maxWidth="max-w-lg"`, and changed `sm:grid-cols-5` to `sm:grid-cols-2 md:grid-cols-3` so fields aren't squeezed to ~85px.
3. **Settings GST Grid Bug** ([TeamSupportSettingsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/pages/TeamSupportSettingsPage.tsx)): Changed `col-span-2` on Allowed GST Slabs to `sm:col-span-2` so `Default GST Rate` and `Vendor TDS Deduction` stack single-column on `<640px`.
4. **Banner Mobile Preview** ([WebsiteContentPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/pages/WebsiteContentPage.tsx)): Changed `w-[340px]` to `w-full max-w-[340px]` to prevent modal overflow on `<392px`.
5. **Support Reply Mode Toggle** ([AdminSupportTicketsPage.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/pages/AdminSupportTicketsPage.tsx)): Added `flex-wrap max-w-full` to the reply visibility switcher.
6. **Inventory Detail Drawer** ([ProductInventoryDetailDrawer.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/components/ProductInventoryDetailDrawer.tsx)): Changed `grid-cols-2` to `grid-cols-1 sm:grid-cols-2` and `grid-cols-3` to `grid-cols-1 xs:grid-cols-3`.
7. **Drawer Backdrop Dismissal** ([ui/index.tsx](file:///e:/Moorthy%20Project/Buildora/apps/company-admin-web/src/components/ui/index.tsx)): Added `onClick={onClose}` on `Drawer` backdrop.

## 3. Build Status
- `npm run build` in `apps/company-admin-web` failed on a pre-existing unrelated type error in `src/pages/GlobalLogsPage.tsx(474,34): error TS2322: Type '"neutral"' is not assignable to type 'BadgeVariant'`. None of the modified responsive files reported TypeScript errors.
