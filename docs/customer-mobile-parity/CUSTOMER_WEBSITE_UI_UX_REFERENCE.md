# BUILDORA 60 — Customer Website UI/UX Reference (Phase 0 Audit)

> **Purpose**: Captures exact design tokens, badge copy, pricing hierarchy, layout patterns, and error/loading/empty states from `apps/customer-web/src` to preserve 100% visual & behavioral brand consistency on Mobile (`mobile/customer-app/lib/theme/*`).

---

## 1. Visual Identity & Color Semantics

- **Brand Primary Navy (`brand-blue-900` / `950`)**: `#0F172A` / `#1E3A8A` (`AppColors.brandBlue900`) — Hero gradients, active nav pills, `BulkPricingModal` header, primary brand headings.
- **Brand Action Orange (`brand-orange-500` / `600`)**: `#F97316` (`AppColors.brandOrange500`) — `60` brand accent, Deal of the Day badge, location highlight icon, Cart pill on Website, `Order Materials` CTA.
- **Commerce Action Green (`#1e7e34`)**: Outlined `Add`, `{N} Options`, `Add to Cart`, `Go to Cart`, and `QuantityControl` / `CartQuantitySelector` borders & buttons (`AppColors.actionGreen`).
- **Semantic Accents**:
  - **Discount Badge on ProductCard**: Blue pill `Save {discount}%` (PDP option cards: `{discount}% OFF`).
  - **Reward Points Banner**: Warm Amber (`bg-amber-50`, `border-amber-200`, gold Coins icon).
  - **Bulk Best-Tier Highlight**: Sky Blue (`bg-sky-100`, `text-sky-800`, `border-sky-200`).
  - **Cashback / Verification**: Emerald (`bg-emerald-50`, `text-emerald-800`).
  - **60-Min Express Dispatch**: Lightning Bolt `⚡ 60 Mins` (`brand-orange-500` icon + bold slate text).

---

## 2. Information Hierarchy Standards

1. **Product Card Copy & Pricing Conventions**:
   - Price first (`₹395`), strikethrough MRP (`₹440`), followed immediately by `(Incl GST)`.
   - Bulk tier affordance (`Bulk price ₹X >`) positioned cleanly right beneath price when `bulkPricing.length > 0`.
   - 2-line product title, then trust/delivery strip (`Assured 1% cashback`, `Free Delivery on ₹{freeThreshold}+`, reward points `+{pts} pts` when configured), then spec tag (`Grade` / `Dimensions` / `unit`) paired with `⚡ 60 Mins`.
   - Single primary green CTA (`Out of Stock` / `{N} Options` / `Add` / `- qty +`) fixed to bottom of card.
2. **Product Details Copy & Hierarchy**:
   - `ProductDeliveryInfoBar` sits right above Brand & Product Name (Free Delivery threshold badge + ETA speed + Cash/Online Payment).
   - Pricing shows strikethrough MRP -> Selling Price -> `{discount}% OFF` -> `Incl GST Shipping calculated at checkout.` -> Reward Points banner -> Bulk Price Trigger.
   - Attribute selectors pick visual mode from `uiType` (`cards`, `pills`, `color_swatches`, `dropdown`, `radio`), highlighting active card in warm amber (`#f59e0b` border + soft `#fef9c3` fill).
   - Inline CTA & Sticky Bottom Action Bar stay synchronized with Cart quantity, MOQ, Bulk Discount applied banner, Stock cap warning, and Compare Specs action.
3. **Homepage Section Headings & Rules**:
   - Use **`Best Sellers`** without `"Contractor"` prefix or subtitle.
   - **`Deal of the Day`** appears directly above **`Explore Categories`**, framed in a soft orange highlight container, showing countdown timer **only when supported by real backend expiry dates**, and hidden completely (zero empty box) when no active deal exists.
   - CMS Banners and Announcement bars filter strictly for `PUBLISHED` / active / non-expired items (`status === 'PUBLISHED'`, `startDate <= now <= endDate`).

---

## 3. State Handling Standards (Mobile Requirement Across All Screens)

- **Loading States**: Shimmer skeletons sized cleanly to final card/grid geometry (never blank white screens).
- **Empty States**: Actionable empty message with clear escape CTA (e.g., `"Open Full Catalogue"`, `"Clear All Filters"`, `"Browse Materials"`).
- **Error States**: Section-isolated Retry buttons (failure in one Homepage or Filter section never blanks working sections or already loaded paginated items).
- **Responsive Breakpoints**: Every screen, grid, filter bar, modal, bottom sheet, and text chip must render cleanly with **zero RenderFlex overflows** across compact phones (`320x640`), standard phones (`360–390x844`), and tablets (`800x1100+`).
