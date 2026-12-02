# VENDOR PRODUCT FORM FIELD MAPPING — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `apps/vendor-web/src/pages/products/VendorProductsPage.tsx` (Steps 1–5 / 11 Sections)
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` (`POST /vendor/products`, `PUT /vendor/products/:id`)

---

## 1. 5-Step Product Wizard Mapping

| Step | Web Section(s) | Fields | Flutter Control | Backend Payload Keys | Required? |
| --- | --- | --- | --- | --- | --- |
| **Step 1: Basic Info** | Category, Name, SKU, Brand, Description, Short Description | `mainCategoryId` / `mainCategorySlug` | Dynamic dropdown (`MainCategoryNode`) | `mainCategoryId`, `mainCategorySlug` | Yes (non-draft) |
| **Step 1** | Child Category | `childCategoryId` / `categorySlug` | Cascading dropdown filtered by `mainCategoryId` | `childCategoryId`, `categorySlug`, `categoryId` | Yes (non-draft) |
| **Step 1** | Product Type (Subcategory) | `productTypeId` / `productTypeSlug` | Cascading dropdown filtered by `childCategoryId` | `productTypeId`, `productTypeSlug`, `subcategorySlug` | When types exist |
| **Step 1** | New Launches Collection | `newLaunchCollectionId` | Optional dropdown from `taxonomy.newLaunchCollections` (`isActive == true`) | `newLaunchCollectionId`, `isNewLaunch` | No |
| **Step 1** | Product Name | `name` | Text field (auto-generates URL slug on backend) | `name` | Yes (`>= 2` chars) |
| **Step 1** | SKU | `sku` | Text field + `Auto SKU` button (`SKU-BLR-XXXX`) | `sku` | Yes (`>= 2` chars, unique per vendor+tenant) |
| **Step 1** | Brand | `brand`, `brandId` | Dropdown/autocomplete from `taxonomy.brands` + custom text fallback | `brand`, `brandId` | Yes (non-draft) |
| **Step 1** | Unit & Pack Size | `unit`, `packSize` | Unit chip/dropdown (`Bag`, `Box`, `Piece`, `Kg`, `Sq.Ft`, `Meter`, `Bundle`, `Set`, `Litre`, `Sheet`, `Pair`) + Pack Size text | `unit`, `packSize` | `unit` required |
| **Step 2: Attributes & Variants** | Dynamic Category Fields | `categoryAttributes` (`Record<string, any>`) | Rendered dynamically from `GET /vendor/taxonomy/fields/:childCategoryId` (`dropdown`, `multiselect`, `checkbox`, `textarea`, `number`, `text`, plus `unit`, `min`, `max`, `placeholder`, `options`) | `categoryAttributes`, `enforceCategoryFields: true` | Required fields marked `isRequired: true` |
| **Step 2** | Option Groups & Variant Matrix | `attributes`, `variants` | Dynamic option group builder (`Name` + comma/chip values) + `Generate Matrix` -> per-variant `skuSuffix`, `price`, `mrp`, `stockCount`, `weightGrams` | `attributes`, `variants` | No (optional) |
| **Step 2** | Custom Key-Value Specifications | `specifications` | Key/value pairs merged with `categoryAttributes` | `specifications` | No |
| **Step 2** | Applications / Usage Tags | `applications` | Multi-tag chip input | `applications` | No |
| **Step 3: Pricing & Stock** | Selling Price (`price`) & MRP (`mrp`) | `price`, `mrp` | Decimal currency inputs (INR `en_IN`) + computed discount % preview | `price`, `mrp` | Yes (`> 0`, `price <= mrp`) |
| **Step 3** | GST Slab & HSN Code | `gstRate`, `hsnCode` | Segmented/dropdown from `taxonomy.config.gstSlabs` (`0`, `5`, `12`, `18`, `28`) + HSN text (`4–8` digits) | `gstRate`, `hsnCode` | `gstRate` required |
| **Step 3** | Stock Quantity, Low Stock Alert & MOQ | `stockCount`, `lowStockThreshold`, `moq` | Integer steppers/inputs | `stockCount`, `lowStockThreshold`, `moq` | `stockCount >= 0`, `moq >= 1` |
| **Step 3** | Warehouse / Dispatch Hub | `warehouseId`, `warehouseLocation` | Dropdown from `taxonomy.warehouses` (read-only selection in Phase 6) | `warehouseId`, `warehouseLocation` | Optional if vendor has warehouses |
| **Step 3** | Bulk Tier Pricing | `bulkPricing[]` | Dynamic rows (`minQty`, `pricePerUnit`) | `bulkPricing` | Optional |
| **Step 3** | Delivery Speeds & Cash on Delivery | `deliverySpeedAvailable`, `codAvailable` | Multi-chip selector from `taxonomy.config.supportedSpeeds` + toggle (`codAvailable`) | `deliverySpeedAvailable`, `codAvailable` | At least 1 speed recommended |
| **Step 4: Media, Highlights, FAQs & Policy** | Product Images | `imageItems`, `images`, `primaryImageId` | Upload queue (Camera/Gallery), Set Primary star, Reorder up/down, Remove | `imageItems`, `images`, `primaryImageId` | **3 to 8** required for submission (exempt in Draft) |
| **Step 4** | Product Highlights | `highlights[]` | Dynamic bullet list (`Add`, `Remove`, `160` chars max each) | `highlights` | **1 to 15** required for submission |
| **Step 4** | Rich Description & Short Summary | `shortDescription`, `description`, `descriptionHtml` | Short summary field + rich description editor / HTML preview (max 5000 plain-text chars) | `shortDescription`, `description`, `descriptionHtml` | Non-empty plain text required (`<= 5000` chars) |
| **Step 4** | Product FAQs | `faqs[]` | Repeatable rows (`question` max 200 chars, `answer` max 1000 chars), max 20 | `faqs` | Optional (each row complete if present) |
| **Step 4** | Return & Exchange Policy | `returnExchangePolicy` | `policyType` (`RETURN_AND_EXCHANGE`, `RETURN_ONLY`, `EXCHANGE_ONLY`, `NO_RETURN_NO_EXCHANGE`), `returnWindowDays` (`2..30`), `exchangeWindowDays`, `conditions`, `pickupAvailable` + mandatory 48h platform floor notice banner | `returnExchangePolicy` | Required |
| **Step 5: Review & Submit** | Full Preview & Governance Confirmation | All fields summary | Preview card (as shown to customers & Admin) + two CTAs: `Save Draft` / `Submit for Approval` | `isDraft: true` vs `isDraft: false` + `Idempotency-Key` header | Review before submission |

---

## 2. Dynamic `CategoryFieldSchema` Types Handled

From `GET /vendor/taxonomy/fields/:childCategoryId`:
- `text`: Single-line `TextFormField`
- `textarea`: Multi-line `TextFormField`
- `number`: Numeric keyboard (`decimal: true`), enforcing optional `min` / `max` and displaying `unit` suffix
- `dropdown` / `select`: Searchable dropdown of `options[]`
- `multiselect`: Multi-select filter chips / bottom-sheet checkboxes storing `List<String>`
- `checkbox` / `boolean`: `SwitchListTile` / `CheckboxListTile` storing `bool`
