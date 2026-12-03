# VENDOR LOW STOCK ALERT RULES — BUILDORA 60 MOBILE APP (PHASE 7)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `services/backend/api/src/modules/orders/services/order-sync.service.ts`
> - `apps/vendor-web/src/pages/inventory/VendorInventoryPage.tsx`

---

## 1. Threshold Source of Truth

- Thresholds come strictly from each product's `lowStockThreshold` persisted by Product Creation/Admin Catalog (`PlatformProductModel`), defaulting on the backend to `10` only when undefined on legacy entries.
- Flutter NEVER hardcodes threshold numbers or triggers duplicate local alerts.

## 2. Alert Derivation & Notification Events

1. **Out of Stock (`OUT_OF_STOCK`, Critical / Danger)**:
   - `availableStock <= 0` (`max(0, stockCount - reservedStock) == 0`).
   - Backend dispatches `STOCK` notification (`severity: 'CRITICAL'`, `title: "Out of Stock: <Name>"`, `actionUrl: '/inventory'`).
2. **Low Stock (`LOW_STOCK`, Warning)**:
   - `0 < availableStock <= product.lowStockThreshold`.
   - Backend dispatches `STOCK` notification (`severity: 'WARNING'`, `title: "Low Stock Alert: <Name>"`, `actionUrl: '/inventory'`).
3. **Real-Time Refresh**:
   - Socket.IO `/realtime` `inventory.updated` & `notification.created` automatically trigger inventory list, detail, and KPI refresh in `InventoryController` and `DashboardController`.
4. **Dedicated Alert Routes**:
   - `/inventory?status=LOW_STOCK` (Low Stock quick filter & dedicated section/view)
   - `/inventory?status=OUT_OF_STOCK` (Out of Stock quick filter & dedicated section/view)
   - Tapping any alerted SKU opens `/inventory/:productId` with immediate per-warehouse stock restock action.
