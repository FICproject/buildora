# BUILDORA 60 — Vendor App Product & Inventory Workflow Specification

> **Phase 0 Deliverable (8/12)** | **Audited Sources**: `VendorProductsPage.tsx`, `VendorInventoryPage.tsx`, `VendorPricingOffersPage.tsx`, `VendorNewLaunchesPage.tsx`, `Product*.tsx`, `vendor.controller.ts`

---

## 1. Product Creation & Edit Wizard (5 Steps / 11 Sections)

The Vendor Website implements a 5-step product wizard covering 11 structured sections (`VendorProductsPage.tsx`). The mobile app must preserve every field, dynamic schema, and validation rule:

| Step | Sections | Fields & Rules | APIs |
|---|---|---|---|
| **Step 1** | **2. Category & Product Type** | Cascading hierarchy from published Company Admin taxonomy: `Desktop Navigation` -> `Main Category` -> `Child Category` -> `Product Type` -> Optional `New Launch Collection`. Changing `Child Category` or `Product Type` fetches dynamic attribute schemas. | `GET /vendor/taxonomy`, `GET /vendor/taxonomy/fields/:childCategoryId` |
| **Step 2** | **1. Basic Info + 3. Brand, Specs & Variants** | `Product Name *`, Searchable `Brand *` (supports "+ Add Custom Brand"), `Short Overview / Subtitle`, Dynamic `CategoryFieldSchema` attributes (`text`, `number`, `select`, `multiselect`, `boolean`, required flags), plus **Variants Mode**: Option Groups (`name`, `uiType`, comma-separated `optionsStr`, template chips) -> Cartesian **Variant Matrix** (`sku`, `price`, `mrp`, `stock`, `attributes`). | Uses loaded `fieldSchemas` |
| **Step 3** | **4. Pricing & Tax + 5. Live Stock** | `SKU *`, `Pack / Unit *`, `MRP (₹) *`, `Selling Price (₹) *` (must satisfy `price <= mrp`), `GST Rate (%) *` (configured slabs `0/5/12/18/28%`), `MOQ`, `Available Stock *`, `Low Stock Alert Threshold`, `Dispatch Warehouse` selector, `Delivery Speeds` (`ASAP_60`, `STANDARD`), Quick Bulk Tiers (`10+ units %`, `50+ units %`). | Uses `taxonomy.config` & `warehouses` |
| **Step 4** | **6. Images + 7. Highlights + 8. Description + 9. FAQs + 10. Return Policy** | • **Images**: 1–8 images (`JPG`, `JPEG`, `PNG`, `WEBP`, 200×200–6000×6000px, max 5 MB), set primary, reorder, replace, delete.<br>• **Highlights**: Bullet list up to `MAX_PRODUCT_HIGHLIGHTS`, `MAX_HIGHLIGHT_LENGTH`, reorder up/down.<br>• **Description ***: Rich formatted description (`<h2>`, `<h3>`, `<p>`, `<ul>`, `<ol>`, `<b>`, `<i>`, `<u>`), sanitized server-side.<br>• **FAQs**: Q&A pairs (`MAX_PRODUCT_FAQS`), reorder/delete.<br>• **Return & Exchange Policy ***: `RETURN_AND_EXCHANGE`, `RETURN_ONLY`, `EXCHANGE_ONLY`, `NO_RETURN_NO_EXCHANGE`; mandatory platform protection floor; return/exchange window days (`PLATFORM_MIN_RETURN_WINDOW_DAYS`..`MAX`), eligibility conditions, accepted reasons chips, product condition & packaging requirements. | `POST /vendor/products/upload-image` |
| **Step 5** | **11. Preview & Submit** | Full review of Sections 1–10; actions: `Save as Draft` (`approvalStatus: 'DRAFT'`) or `Submit for Approval` / `Save & Submit Update` (`PENDING_APPROVAL`, resubmits `REJECTED` products). Sends `Idempotency-Key` UUID on creation. | `POST /vendor/products`, `PUT /vendor/products/:id` |

---

## 2. Product Approval & Visibility Lifecycle

```mermaid
stateDiagram-v2
    [*] --> DRAFT: Save as Draft
    [*] --> PENDING_APPROVAL: Submit for Approval
    DRAFT --> PENDING_APPROVAL: Submit
    PENDING_APPROVAL --> APPROVED: Company Admin Approves
    PENDING_APPROVAL --> REJECTED: Company Admin Rejects (Reason)
    REJECTED --> PENDING_APPROVAL: Vendor Edits & Resubmits
    APPROVED --> SUSPENDED: Admin Suspends (isSuspended=true)
```

- **Storefront Visibility Rule**: A product appears on Customer Web/App **only** when `approvalStatus === 'APPROVED'`, `isActive === true`, `isSuspended !== true`, and its category hierarchy is active.
- **Active / Inactive Toggle**: Vendors can toggle `isActive` on `APPROVED` products directly from the catalog list (`PUT /vendor/products/:id`).

---

## 3. Bulk Pricing, Promotions & New Launches

- **Bulk Pricing Tiers** (`VendorPricingOffersPage` / `PUT /vendor/products/:id/bulk-pricing`):
  - Each tier requires `minQuantity >= 2`, strictly ascending `minQuantity` across tiers, and `discountPercentage` in `1..50%`. `unitPrice` is computed as `round(basePrice * (1 - discountPct / 100))`.
- **Promotions** (`GET/POST /vendor/promotions`, `PUT /vendor/promotions/:id/status`):
  - Supports `PERCENTAGE` or `FLAT` discounts with `startDate`, `endDate`, `bannerText`, and `ACTIVE` / `SCHEDULED` toggle.
- **New Launches** (`GET/POST/DELETE /vendor/new-launches`):
  - Allows vendors to spotlight eligible catalog products in the New Launches collection.
- **Bulk Import / Export**:
  - `POST /vendor/products/bulk-import` (`{ products }`) and `GET /vendor/products/export` (`{ count, data }`), adapted on mobile with `file_picker` and `share_plus`.

---

## 4. Inventory Management & Stock Adjustment Rules

Verified in `vendor.controller.ts` (`GET /inventory`, `POST /inventory/adjust`, `GET /inventory/movements`):

1. **Real-Time Stock Calculation**:
   - `stockCount`: Physical on-hand units.
   - `reservedStock`: Units allocated to open/unfulfilled orders.
   - `availableStock = max(0, stockCount - reservedStock)`.
   - Status derivation: `availableStock === 0` -> `OUT_OF_STOCK`; `availableStock <= lowStockThreshold` -> `LOW_STOCK`; otherwise `IN_STOCK`.
2. **Stock Adjustment Guards (`POST /vendor/inventory/adjust`)**:
   - Supports `ADD`, `SUBTRACT`, and `SET`.
   - **No Negative Stock**: `SUBTRACT` where `quantity > stockCount` fails with `400 Bad Request`.
   - **Reserved Stock Floor**: Resulting `after` count cannot be `< reservedStock` (`400 Bad Request`).
   - **Atomic Ledger & Sync**: Updates `PlatformProductModel`, syncs customer catalog `inStock` flag, inserts `PlatformStockMovementModel` (`INWARD` / `ADJUSTMENT` / `DISPATCH` / `RETURN` / `DAMAGED`), emits `inventory.updated` via Socket.IO, and dispatches `STOCK` notification if `after <= lowStockThreshold`.
3. **Three Mobile Inventory Views**:
   - **Stock Levels**: Search, Status filter (`ALL`, `IN_STOCK`, `LOW_STOCK`, `OUT_OF_STOCK`), `Adjust` bottom sheet with live `Current -> Updated` preview.
   - **Warehouse-wise Stock**: Per-warehouse SKU count, available units, and alert count.
   - **Stock History**: Chronological movement ledger with delta (`+50` / `-10`), post-balance, and reason.
