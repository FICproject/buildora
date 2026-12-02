# VENDOR PRODUCT VALIDATION RULES — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `packages/validation/src/index.ts` (Lines 1220–1542)
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts` (`normalizeAndValidateRichFields`, `createProduct`, `updateProduct`)

All Flutter validators mirror the backend `@buildora/validation` rules identically, while Draft saves (`isDraft: true`) allow incomplete fields until submitted for approval.

---

## 1. Authoritative Limits & Constants

| Rule | Exact Constant / Limit | Applies When |
| --- | --- | --- |
| Minimum product images | `3` (`MIN_PRODUCT_IMAGES`) | Required on Submit (`!isDraft`); optional in Draft |
| Maximum product images | `8` (`MAX_PRODUCT_IMAGES`) | Always (Draft & Submit) |
| Max image file size | `5 MB` (`5 * 1024 * 1024` bytes) | Upload |
| Allowed image formats | `JPG`, `JPEG`, `PNG`, `WEBP` (verified by magic bytes + extension) | Upload |
| Allowed image dimensions | `200 × 200` px min, `6000 × 6000` px max (`extractImageDimensionsFromBuffer`) | Upload & client pre-check |
| Placeholder URLs | Rejected (`/via\.placeholder|placeholder\.com|data:image\/svg/i`) | Always |
| Highlights count | Min `1` (Submit), Max `15` (`MAX_PRODUCT_HIGHLIGHTS`) | Submit enforces `>= 1` |
| Single highlight length | Max `160` chars (`MAX_HIGHLIGHT_LENGTH`) | Always |
| Rich description plain text | Non-empty on Submit, Max `5000` plain-text chars (`MAX_PRODUCT_DESCRIPTION_CHARS`) | Submit enforces non-empty |
| Product FAQs count | `0..20` (`MAX_PRODUCT_FAQS`) | Always |
| FAQ question length | Max `200` chars (`MAX_FAQ_QUESTION_LENGTH`), non-empty if FAQ row added | Always |
| FAQ answer length | Max `1000` chars (`MAX_FAQ_ANSWER_LENGTH`), non-empty if FAQ row added | Always |
| Return/Exchange window days | `2` min (`PLATFORM_MIN_RETURN_WINDOW_DAYS`), `30` max (`PLATFORM_MAX_RETURN_WINDOW_DAYS`) | Required when policy allows Return and/or Exchange |
| Mandatory 48h protection floor | `damagedWrongItemOverride = true` (`PLATFORM_MANDATORY_PROTECTION_NOTE`: Customers may ALWAYS report wrong, damaged, defective, or missing items within 48 hours of delivery regardless of `NO_RETURN_NO_EXCHANGE`) | Enforced automatically & shown to vendor |
| Pricing integrity | `price > 0`, `mrp > 0`, `price <= mrp` | Always |
| Variant pricing integrity | Variant `price > 0`, `mrp >= price`, `stockCount >= 0` | When variants defined |
| Bulk tiers | `minQty >= 2` (or unique positive integer), `price > 0`, `price <= basePrice` | When bulk tiers defined |
| Inventory & MOQ | `stockCount >= 0`, `lowStockThreshold >= 0`, `moq >= 1` | Always |
| Product Name | `>= 2` chars | Always |
| SKU | `>= 2` chars, unique within vendor + tenant (`409 ConflictException`) | Always |
| GST Rate | Valid slab from `taxonomy.config.gstSlabs` (default `[0, 5, 12, 18, 28]`) | Always |
| Dynamic Category Fields | Required `CategoryFieldSchema` fields (`isRequired == true`), numeric `min`/`max`, option membership | Submit (`!isDraft`) |
