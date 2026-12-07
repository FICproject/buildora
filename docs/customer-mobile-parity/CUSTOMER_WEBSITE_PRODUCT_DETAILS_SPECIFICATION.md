# BUILDORA 60 — Customer Website Product Details Specification (Phase 0 Audit)

> **Website Reference**: `apps/customer-web/src/pages/ProductDetailPage.tsx`, `ProductDeliveryInfoBar.tsx`, `ProductInfoAccordion.tsx`, `BulkPricingModal.tsx`  
> **Mobile Reference**: `mobile/customer-app/lib/features/products/**/*`

---

## 1. Data Loading & Live Synchronization

- **Endpoint**: `GET /api/v1/products/:slug` (falls back on Web to catalog lookup if slug resolution misses), plus `GET /api/v1/products?category={categorySlug}` for Related Products.
- **Events on Website**: Re-fetches on `buildora:realtime:catalog`, window `focus`, `visibilitychange`, and `BroadcastChannel('buildora_product_sync')`.
- **Variant Resolution (`resolveOptionAvailability`, `findVariantForAttributes`)**:
  - Selects first option of every attribute on mount, or first variant's attributes.
  - Supports exact match -> reverse exact match -> highest-score match among available variants (`isAvailable !== false && status !== 'INACTIVE'`).
  - Tracks per-combination validity (`isCombinationValid`), effective `price`, `mrp`, `discount`, `stock`, `inStock`, `moq`, and `rewardPointsPerUnit` (`variant.rewardPointsPerUnit ?? product.rewardPointsPerUnit`).

---

## 2. Complete Section-by-Section Website PDP Anatomy

1. **Breadcrumbs**: `Home > Catalog > {product.category} > {product.name}`.
2. **Left Column — Gallery & Guarantees**:
   - Primary image prioritized (`primaryImageId` / `imageItems.isPrimary` first).
   - Square main frame with click-to-zoom (`scale-150`), `Enlarge Preview` button -> Lightbox modal with image counter (`1 / N`), prev/next chevrons, top-left `{activeDiscount}% OFF` badge, top-right Wishlist heart button (`requireAuth` pending replay).
   - Horizontal thumbnail selector (`gap-2`).
   - 2 Trust Badges below thumbnails:
     - `100% Brand Certified Fresh Stock` (`ShieldCheck`)
     - `Instant B2B GST ITC Invoicing` (`Building2`)
3. **Right Column — Quick Info Bar (`ProductDeliveryInfoBar.tsx`)**:
   - **Above Brand/Title**:
     - `Free Delivery` on orders above `{freeThreshold}` (`categoryAttributes.freeDeliveryThreshold || storeConfig.deliveryConfig.freeShippingThreshold || DEFAULT_FREE_DELIVERY_THRESHOLD`).
     - Dynamic Estimated Delivery Time using active `useLocationStore`: unserviceable -> `'Delivery time calculated at checkout'`; `ASAP_60` -> `'{etaMinutes} Mins'`; `EXPRESS_90` -> `'90 Mins'`; `SCHEDULED` -> `'Scheduled Delivery'`; `NEXT_DAY` -> `'Tomorrow'`; `STANDARD` -> `'2-3 Days'`.
     - Dynamic Payment Method eligibility: unserviceable -> `'Payment options at checkout'`; `codEnabled && product.price <= codMax` -> `'Pay on Delivery'`; else `'Online Payment (UPI / Card)'`.
4. **Brand, Title, Pricing, Reward Points & Bulk Pricing**:
   - Clickable Brand header -> `/brands/{product.brandSlug}`.
   - Full Product Title (`h1`).
   - Price row: Strikethrough MRP, Large Selling Price, `{activeDiscount}% OFF` emerald badge.
   - Tax line: `Incl GST Shipping calculated at checkout.`
   - **Reward Points Banner** (`data-testid="pdp-reward-points-banner"`): Shown when `activeRewardPointsPerUnit > 0` (`Earn {total} Reward Points ({perUnit} pts × {qty}) • Credited to Wallet 3 days after successful delivery`).
   - **Bulk Price Trigger**: Shown when `product.bulkPricing?.length > 0` (`Bulk price ₹X >` opening `BulkPricingModal`).
5. **Dynamic Attribute & Variant Presentation Engine**:
   - 5 UI types: `cards` (with top-right `{cardDiscount}% OFF`, MRP/price, `Unavailable`, `Out of Stock`), `pills`, `color_swatches` (with hex/color-name lookup), `dropdown` (with `(Unavailable)` / `(Out of Stock)` option labels), `radio`.
   - Fallback grid of variant cards when `product.variants.length > 1` with no `attributes`.
   - Clicking an option updates active image to `matched.image` if present. Even unavailable options remain selectable in `pills`/`dropdown`/`radio` so fallback resolution runs and displays a clear amber warning box.
6. **Add to Cart, Quantity, Alerts & Compare Specs**:
   - Inline CTA row (mirrors sticky bottom bar):
     - Unavailable Combination -> disabled `Selected Option Unavailable` button + amber guidance alert box.
     - Out of Stock -> disabled `Out of Stock` button + amber restock alert box.
     - In Cart -> full-width `QuantityControl` (`- {qty} +`), green **Bulk discount applied** callout (`{bulkDiscountPercentage}% off ({effectiveUnitPrice} / {unit})`), amber **Maximum available stock ({effectiveStock}) in cart** alert.
     - Not in Cart -> green `Add to Cart` button (`minOrderQty` enforcement) + `Minimum order quantity: {moq} {unit}` note if `moq > 1`.
   - Stock limit or cart sync error inline `role="alert"` banner.
   - **`Compare Specs`** button (`useCompareStore.addItem`, toggles `'In Comparison'` + transient alert banner).
7. **Product Info Accordions (`ProductInfoAccordion.tsx`)**:
   - **Product Highlights**: Bulleted highlights + fallback copy if empty.
   - **Product Description & Safety**: `shortDescription`, sanitized HTML `descriptionHtml` (tags: `p, br, b, strong, i, em, u, h2, h3, h4, ul, ol, li`), plain `description` fallback, 2-col **Key Applications** grid, **Installation & Usage Tips**, **Safety & Handling Instructions** (amber box).
   - **Product Specifications**: Key-value specification rows merging & deduplicating `Brand`, `Product Type`, `Pack Size / Unit`, `SKU / Item Code`, `Warranty`, `Certifications`, `specifications`, and `categoryAttributes`.
   - **Frequently Asked Questions**: Expandable FAQ list (first item expanded by default; fallback message if empty).
   - **Return & Exchange Policy**: `policyType` badge, return/exchange window boxes + conditions, accepted reasons tags, product/packaging condition requirements, additional instructions, mandatory platform protection note + **`Go to My Orders ->`** link (`/account/orders`).
8. **Related Materials**: Up to 4 `ProductCard`s in the same category + `View All ->` link (`/categories/{product.categorySlug}`).
9. **Fixed Bottom Sticky Bar (`pdp-sticky-action-bar`)**: Visible across all viewport widths when available & in stock (`Price` + `Add to Cart` OR `- qty +` + `Go to Cart`).

---

## 3. Customer Mobile PDP Parity Gaps (`mobile/customer-app/lib/features/products`)

| Gap ID | Website PDP Feature | Current Mobile Status | Parity Classification |
|---|---|---|---|
| **PDP-01** | `BulkPricingTier` modal (`BulkPriceTrigger` + `BulkPricingModal`) | `ProductDetail.bulkPricing` is parsed in model, **never rendered** in UI | **MISSING** |
| **PDP-02** | `ProductDeliveryInfoBar` above title: Free delivery threshold (`₹X+`), granular 5-speed ETA (`ASAP_60`/`EXPRESS_90`/`SCHEDULED`/`NEXT_DAY`/`STANDARD`), Payment mode (`Pay on Delivery` vs `Online Payment`) | Shows only `60-Min Express Dispatch` boolean, `Delivering to {city} ({pin}) — {etaText}`, and stock/vendor row; omits Free Delivery threshold, 4 extra speed labels, and Pay on Delivery / Online eligibility | **PARTIALLY MATCHED** |
| **PDP-03** | `Compare Specs` button + `/compare` workflow (`max 4` products) | Absent from PDP & app | **MISSING** |
| **PDP-04** | Inline `Add to Cart` / Qty stepper, inline **Bulk Discount Applied** message, inline **MOQ note**, inline **Max Stock / Unavailable / OOS** warning banner inside PDP body | Only present inside sticky bottom bar (no inline CTA/bulk-discount/unavailable banner inside body scroll area) | **PARTIALLY MATCHED** |
| **PDP-05** | `100% Brand Certified Fresh Stock` & `Instant B2B GST ITC Invoicing` badges below gallery + inline prev/next gallery arrows + Wishlist on image corner | Trust badges omitted; prev/next image arrows omitted; wishlist on sticky bar | **PARTIALLY MATCHED** |
| **PDP-06** | Option / Variant cards show `{discount}% OFF` badge; clicking unavailable pill still allows attribute switch with warning | `ProductVariantSelector` omits `{discount}% OFF` pill on option/direct variant cards and disables uncombinable chips (`onSelected: null`) | **PARTIALLY MATCHED** |
| **PDP-07** | Mandatory protection box `Go to My Orders ->` link + `Related Materials` `View All ->` link | Both navigation links missing in `ProductReturnPolicySection` and `RelatedProductsHorizontalSection` | **PARTIALLY MATCHED** |
| **PDP-08** | Brand header navigates to `/brands/:slug` | Navigates to `/products?brand=...` (Brands screen missing) | **PARTIALLY MATCHED** |
| **PDP-09** | Realtime catalog/socket sync while viewing PDP (`content.published` / `catalog.updated`) | Only manual Refresh + pull-to-refresh + location-change refresh; no WebSocket catalog listener on PDP | **PARTIALLY MATCHED** |
| **PDP-10** | Safe fallback content when Highlights/Specs/FAQs empty (plus 1st FAQ expanded by default) | Mobile hides empty Highlights/Specs/FAQs and starts all FAQs collapsed | **INTENTIONAL / MINOR** (keep clean mobile hide when empty OR align FAQ 1 open-by-default & policy link) |
