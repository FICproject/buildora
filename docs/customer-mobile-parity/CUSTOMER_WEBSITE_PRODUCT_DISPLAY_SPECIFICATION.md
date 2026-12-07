# BUILDORA 60 — Customer Website Product Display & Product Card Specification (Phase 0 Audit)

> **Website Reference**: `apps/customer-web/src/components/common/ProductCard.tsx`, `BulkPriceTrigger.tsx`, `BulkPricingModal.tsx`, `VariantSelectionModal.tsx`  
> **Mobile Reference**: `mobile/customer-app/lib/common/widgets/product_card.dart`, `features/cart/presentation/providers/product_card_actions.dart`, `quick_variant_picker_sheet.dart`

---

## 1. Visual Hierarchy of Customer Website Product Card (`ProductCard.tsx`)

1. **Image Container (`aspect-square`)**:
   - Displays `product.images[currentImageIndex]` (`object-contain`, padded inside white card).
   - **Multi-image Carousel**: When `images.length > 1`, supports left/right swipe on touchscreens, prev/next chevrons on desktop hover, and bottom-right pagination dots (`View image {idx + 1}`).
   - **Out-of-Stock Overlay**: Centered `Out of Stock` red pill over translucent backdrop when `!product.inStock`.
   - **Top-Left Discount Badge**: Blue pill `Save {product.discount}%` shown strictly when `product.discount > 0`.
   - **Top-Right Wishlist Toggle**: Heart icon (`rose-600` filled when wishlisted). For guests, triggers `requireAuth` (`WISHLIST_ADD`) so post-login replays the wishlist toggle automatically.
2. **Pricing Row**:
   - Selling Price (`formatCurrency(product.price)`, bold dark slate).
   - Original Price (`formatCurrency(product.mrp)`, strikethrough, shown only when `product.mrp > product.price`).
   - Tax Note: Inline `(Incl GST)` label alongside price.
3. **Bulk Price Link (`BulkPriceTrigger.tsx`)**:
   - Shown only when `product.bulkPricing` has >= 1 tier.
   - Displays interactive link (`Bulk price ₹{lowestTierPrice} >`) opening **`BulkPricingModal`**.
   - **BulkPricingModal Behavior**: Sorts tiers ascending by `minQuantity`, renders bulleted rows `"Buy {minQuantity}+ at ₹{unitPrice}/unit {discountPercentage}% OFF"`, highlights highest-quantity best tier with sky-blue pill styling, explains automatic volume discount application in cart.
4. **Product Title**:
   - 2-line clamped clickable link navigating to `/products/${product.slug}`.
5. **Cashback & Free Delivery Badges Row**:
   - `Assured 1% cashback` pill (`emerald-50` / `emerald-800`).
   - `Free Delivery on ₹{freeThreshold}+` using dynamic `storeConfig.deliveryConfig.freeShippingThreshold ?? 1000`.
6. **Specification Subtitle & Delivery Promise Row**:
   - Left (truncated): First available specification from `product.specifications['Grade']`, `['Tile Dimensions']`, `['Thickness']`, `['Standard']`, falling back to `product.unit`.
   - Right (fixed): `⚡ 60 Mins` badge when `product.deliverySpeedAvailable?.includes('ASAP_60')`.
7. **Primary Action Area (4 Mutual-Exclusion States)**:
   - **Out of Stock**: `!product.inStock || product.stockCount <= 0 || (hasMultipleVariants && allVariantsOutOfStock)` -> disabled `Out of Stock` button.
   - **Multi-Variant (`variants.length > 1`)**: Green outlined button `{product.variants.length} Options` + circular green badge showing total quantity of this product across all variants in cart. Clicking opens **`VariantSelectionModal`**.
   - **Single Variant in Cart (`singleCartQty > 0`)**: Green inline `QuantityControl` stepper (`- {qty} +`), enforcing min `0` (removes on `1 -> 0`) and max `product.stockCount`.
   - **Single Variant not in Cart**: Green outlined `Add` button (`addItem(product, 1, singleVariant)`).

---

## 2. Customer Website Variant Selection Modal (`VariantSelectionModal.tsx`)

Opened whenever the user taps `{N} Options` on a multi-variant `ProductCard`:
- **Header**: Truncated Product Name + Close button.
- **Variant Rows**: For each variant `v`:
  - Square thumbnail (`v.image || product.images[0]`).
  - Variant Name (`v.name`).
  - Pricing: Strikethrough MRP (when `v.mrp > v.price`), Selling Price, green `Save ₹{v.mrp - v.price}` badge (when discounted).
  - Stock Status: `{v.stock} units available` (or `In Stock`) vs red `Out of Stock`.
  - Right Action: Disabled `Out of Stock`, OR inline `QuantityControl` (`- qty +`) if already in cart, OR `Add` button (`+` icon + text).
- **Modal Footer**: Displays dynamic `{gstRate}% GST` note on left and `60-Min Site Delivery` note on right.

---

## 3. Product Card Parity Gaps in Customer Mobile (`BuildoraProductCard`)

| Gap ID | Website Behavior | Current Mobile Behavior | Action Required for Parity |
|---|---|---|---|
| **PC-01** | Multi-image swipe carousel + pagination dots when `images.length > 1` | Renders single `imageUrl` only (`HomeProduct` & `CatalogProductItem` only hold `String imageUrl`) | Add `List<String> imageUrls` to `HomeProduct`, `CatalogProductItem`, `SearchSuggestionProduct` models; add optional swipe/dots gallery to `BuildoraProductCard` when `imageUrls.length > 1`. |
| **PC-02** | `(Incl GST)` text next to selling price/MRP | Omitted | Add subtle `(Incl GST)` label alongside price without breaking card height/overflow on 320px/2-col grids. |
| **PC-03** | `BulkPriceTrigger` (`Bulk price ₹X >`) -> `BulkPricingModal` | `bulkPricing` not parsed on listing models (`HomeProduct`, `CatalogProductItem`) and no modal exists | Parse `bulkPricing` on listing entities & models; add compact `Bulk price ₹X >` trigger + reusable `BuildoraBulkPricingSheet` modal. |
| **PC-04** | Multi-variant button shows `{N} Options` + variant cart badge + full `VariantSelectionModal` (image, `Save ₹X`, unit stock, GST footer) | Shows generic `SELECT OPTION`; `QuickVariantPickerSheet` omits variant thumbnail, `Save ₹X` chip, unit stock text, and GST footer; `CatalogProductModel` doesn't even parse variant count from list summary reliably | Parse `variantCount` (`variants.length`) + show `{N} Options` (or `Select Option` fallback when unknown); upgrade `QuickVariantPickerSheet` with variant thumbnail, `Save ₹X`, stock count, and `{gstRate}% GST • 60-Min Site Delivery` footer. |
| **PC-05** | `Free Delivery on ₹{freeThreshold}+` & `Assured 1% cashback` / Reward points | Mobile shows `Per $unit • +$rewardPointsPerUnit pts` (which aligns with Buildora's real Product Reward Points spec), but omits `Free Delivery on ₹X+` threshold and `CatalogProductModel` fails to parse `rewardPointsPerUnit`! | Fix `CatalogProductModel` (`search_models.dart`) to parse `rewardPointsPerUnit`; add compact `Free Delivery on ₹{threshold}+` micro-label sourced from store config; keep real `+N pts` reward points when `> 0`. |
| **PC-06** | Spec subtitle (`Grade` / `Tile Dimensions` / `Thickness` / `Standard` / `unit`) | Displays only `Per $unit` | Parse `specifications` / `specSubtitle` in listing models and surface compactly alongside `Per $unit`. |
| **PC-07** | Multi-variant card checks if ALL variants are out of stock to show `Out of Stock` state | Checks only top-level `availableStock <= 0` | Parse `allVariantsOutOfStock` from `variants` in `HomeProductModel` & `CatalogProductModel` so cards never mislead customers with an active button when every variant has 0 stock. |
| **PC-08** | Consistent rating pill across card callers | `HomeDiscoveryFeed` & `StorefrontProductGrid` omit `rating`, while `HomeProductSection` renders rating below the card | Unify `BuildoraProductCard` callers (`StorefrontProductGrid`, `HomeDiscoveryFeedSliverGrid`, `HomeProductSection`, `SearchResultsScreen`) to pass & display consistent rating/reward/image/bulk props. |
