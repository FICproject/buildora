# VENDOR PRODUCT API MAPPING — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `apps/vendor-web/src/services/vendorApi.ts`

---

## 1. Endpoint Inventory

All endpoints use base URL `/api/v1` (via `ApiClient`) and require `Authorization: Bearer <accessToken>` (`AuthInterceptor` auto-attaches token and handles single-flight refresh on `401`).

| Purpose | Method & Path | Query / Headers | Response Wrapper | Notes |
| --- | --- | --- | --- | --- |
| Fetch active taxonomy & config | `GET /vendor/taxonomy` | `Cache-Control: no-store` | `{ success, data: { mainCategories, childCategories, productTypes, newLaunchCollections, fieldSchemas, filterConfigs, publishMetadata, warehouses, brands, config } }` | Supplies dynamic categories, GST slabs, delivery speeds, warehouses, brands |
| Fetch category dynamic fields | `GET /vendor/taxonomy/fields/:childCategoryId` | `?productTypeId=&newLaunchCollectionId=` | `{ success, data: CategoryFieldSchema[], filterConfigVersion }` | Refreshed when category / product type / new launch collection changes |
| Upload single product image | `POST /vendor/products/upload-image` | `multipart/form-data` (`image`), max `5 MB` | `{ success, data: { url, publicId, width, height, bytes, format } }` | Validates magic bytes & dimensions (`200..6000 px`) server-side |
| List vendor products | `GET /vendor/products` | `?status=&category=&search=&page=&limit=` | `{ success, total, page?, limit?, totalPages?, data: Product[] }` | Scoped strictly to authenticated vendor |
| Fetch single vendor product | `GET /vendor/products/:id` | Path `:id` (id or SKU) | `{ success, data: Product }` | Returns full rich fields, `rejectionHistory`, `versionHistory`, `pendingRevision`, `auditLogs` |
| Create product (Draft or Submit) | `POST /vendor/products` | Header `Idempotency-Key: <uuid>` | `{ success, message, data: Product }` | Prevents duplicate product creation on retry/double-tap |
| Update / Resubmit / Toggle active | `PUT /vendor/products/:id` | JSON body (`isActive`, `isDraft`, catalog fields) | `{ success, pendingApproval?, message, data: Product }` | Stages `pendingRevision` if `APPROVED` + catalog edit; preserves `rejectionHistory` on `REJECTED` resubmit |
| Delete product | `DELETE /vendor/products/:id` | Path `:id` | `{ success, message }` | Removes from vendor catalog, customer catalog, and MongoDB |
| Update bulk pricing tiers | `PUT /vendor/products/:id/bulk-pricing` | `{ bulkPricing: [...] }` | `{ success, message, data: Product }` | Optional standalone bulk pricing update endpoint |
| Update variant matrix | `PUT /vendor/products/:id/variants` | `{ variants: [...] }` | `{ success, message, data: Product }` | Optional standalone variant matrix update endpoint |

---

## 2. Create / Update Payload Contract

```json
{
  "name": "Polycab FR PVC Insulated Copper Wire 90m",
  "sku": "SKU-BLR-6166",
  "brand": "Polycab",
  "brandId": "brand-polycab",
  "mainCategoryId": "mc-electrical",
  "childCategoryId": "cc-wires-cables",
  "productTypeId": "pt-fr-wire",
  "newLaunchCollectionId": null,
  "price": 1850,
  "mrp": 2400,
  "gstRate": 18,
  "hsnCode": "8544",
  "unit": "Coil",
  "packSize": "90 Meter",
  "stockCount": 120,
  "lowStockThreshold": 15,
  "moq": 1,
  "warehouseId": "wh-blr-01",
  "warehouseLocation": "Bengaluru Peenya Hub",
  "deliverySpeedAvailable": ["60-min Express", "Standard Same-Day"],
  "codAvailable": true,
  "categoryAttributes": {
    "conductor_material": "Electrolytic Copper",
    "core_size": "2.5 sq.mm"
  },
  "specifications": {
    "Voltage Grade": "1100V"
  },
  "attributes": [
    { "name": "Size", "values": ["1.5 sq.mm", "2.5 sq.mm"] }
  ],
  "variants": [
    { "id": "v1", "label": "2.5 sq.mm", "sku": "SKU-BLR-6166-25", "price": 1850, "mrp": 2400, "stockCount": 120 }
  ],
  "bulkPricing": [
    { "minQty": 10, "price": 1750 }
  ],
  "imageItems": [
    { "id": "pimg-1", "url": "https://.../img1.jpg", "width": 1000, "height": 1000, "fileSize": 184210, "sortOrder": 0 }
  ],
  "images": ["https://.../img1.jpg", "https://.../img2.jpg", "https://.../img3.jpg"],
  "primaryImageId": "pimg-1",
  "highlights": ["99.97% pure electrolytic copper", "Flame retardant PVC insulation"],
  "shortDescription": "IS:694 certified FR PVC house wire 90m coil.",
  "description": "Plain text description...",
  "descriptionHtml": "<p>Formatted <strong>HTML</strong> description...</p>",
  "faqs": [
    { "id": "faq-1", "question": "Is it ISI marked?", "answer": "Yes, IS:694 certified." }
  ],
  "returnExchangePolicy": {
    "policyType": "RETURN_AND_EXCHANGE",
    "returnWindowDays": 7,
    "exchangeWindowDays": 7,
    "conditions": ["Unused original coil with seal intact"],
    "pickupAvailable": true,
    "damagedWrongItemOverride": true
  },
  "isDraft": false,
  "enforceCategoryFields": true
}
```
