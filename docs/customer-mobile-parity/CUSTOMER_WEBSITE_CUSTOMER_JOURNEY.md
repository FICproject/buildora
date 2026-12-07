# BUILDORA 60 — End-to-End Customer Website Journey (Phase 0 Audit)

> **Purpose**: Documents every primary customer workflow on the Website (`apps/customer-web/src`) and compares how Mobile (`mobile/customer-app/lib`) currently handles each transition.

---

## Journey 1: Guest Landing -> Delivery Location Selection -> Storefront Browsing
1. **Website**: User lands on `/` (`HomePage`), sees active `HeroCarousel` (`Live Bengaluru Dark Store Network` + warehouse + ETA), `AnnouncementTicker`, `Deal of the Day`, `Explore Categories`, `New Launches`, `Best Sellers`, `Home Construction Calculator` / `Material Estimator` promos, `Knowledge Hub`, Testimonials, and `Footer`.
2. **Location**: Clicking header location opens `LocationModal` (`SELECT_ADDRESS` -> `SEARCH_LOCATION` autocomplete/GPS -> `LOCATION_DETAILS` interactive map pin + address form). Even non-serviceable pincodes update `useLocationStore` cleanly with `Check Serviceability` / `Delivery time calculated at checkout`.
3. **Mobile Reality**: Lands on `/` (`HomeScreen`) with location bar -> `_LocationSelectorSheet` (saved addresses + 6-digit pincode + city validation, no GPS/map pin yet; rejects non-serviceable pincode). Homepage displays `QuickCategoryStrip` -> `Deal of the Day` -> `Explore Categories` -> `New Launches` collections -> `Promotional Offers` -> `Featured Products` -> `Best Sellers` -> `Deals & Site Savings` -> Continuous Randomized Discovery Feed (omits calculator promos, Knowledge Hub section, testimonials, footer).

---

## Journey 2: Category Navigation -> Search / Filter -> Compare -> Variant / Bulk Add to Cart
1. **Website**: User uses either:
   - Header hover mega-menu / drawer -> `/categories/:slug/:subcategorySlug`, `/new-launches/:collectionSlug/:childSlug`, `/deals`, `/brands/:slug`, OR
   - `/order-materials` 3-stage contractor procurement (`Popular Shortcuts`, `Recent Categories/Materials`, `Quick Reorder`, multi-child tree checkboxes, 6 sort options).
2. On listing cards (`ProductCard`): swipes multiple product photos, opens `BulkPricingModal` to check volume discounts, opens `VariantSelectionModal` (`{N} Options`), or clicks `Add` / `- qty +`.
3. On Product Details (`/products/:slug`): inspects `ProductDeliveryInfoBar` (Free delivery threshold, ETA speed, COD/Online), Reward Points banner, Bulk Pricing, dynamic option cards/swatches/pills, inline & sticky `Add to Cart`, **`Compare Specs`** -> `/compare` (side-by-side table up to 4 items), and Policy link -> `My Orders`.
4. **Mobile Reality**: Uses Bottom Nav `Categories` tab (or Home Quick Strip) -> `CategoriesScreen` (`New Launches`, `Deals`, Main Rail -> Child Grid) -> `CategoryDetailScreen` (hierarchy landing, must tap `"View Catalogue Products"` to reach grid) -> `SearchResultsScreen` (`/products` with draft `FilterBottomSheet` + 6-sort `SortBottomSheet`). No `/order-materials`, no `/brands`, no `/compare`, no `BulkPricingModal` rendered on cards or PDP, no card multi-image gallery.

---

## Journey 3: Cart -> Address / GSTIN / Coupon -> Checkout -> Razorpay / COD -> Tracking -> Rewards & Support
1. **Website**:
   - Can inspect Cart anytime via global **`CartDrawer`** (free shipping progress bar) or **`BottomStickyCartBar`** or `/cart` (`CartPage`).
   - Inside `/cart`: applies coupons, toggles site unloading (`₹199` modal explanation), views itemized Delivery/Handling charge modals, adds GSTIN (`GstinModal` with save-to-profile flag), reviews Estimated Reward Points, and either opens direct **`CheckoutPaymentModal`** (`Pay On Delivery` or `Pay Online`) or proceeds to `/checkout` (which includes an inline `"Add New Address"` form + serviceability check).
   - Unauthenticated users clicking Checkout, Wishlist, or Protected routes see inline **`AuthModal`** (`+91` OTP) which preserves their route or replays `pendingAction` (`WISHLIST_ADD`) without losing context.
   - Post-order: tracks delivery on `/orders/:orderId/track` (11 stages + Handover OTP), checks **per-order expected/pending reward points** in `/account/orders` (waiting 3 complete days after delivery) and **credited reward balance** in `/account/wallet` (`ALL / CREDIT / DEBIT / REFUND / REWARD`), or raises item-specific support (`&productId=`, `issueTypeId`, `affectedQuantity`, `preferredContactMethod`).
2. **Mobile Reality**:
   - Cart lives at `/cart` (no `CartDrawer` or `BottomStickyCartBar`; coupon, unloading, and GSTIN inputs live only on `CheckoutScreen`; no `DeliveryChargeModal` or `HandlingChargeModal`; no inline add-address form on Checkout; no `CheckoutPaymentModal` popup from Cart).
   - Dedicated `/payment` screen launches native Razorpay SDK and shows `OrderPaymentHistorySnapshot`; `OrderTrackingScreen` adds interactive `DeliveryTrackingMap` + live Socket.IO updates + Proof of Delivery.
   - Reward integration matches business rules cleanly (`OrderDetailsScreen` / `OrderSummaryCard` + `WalletScreen`), while `SupportTicketCreateScreen` lacks sub-issue type (`issueTypeId`), `relatedProductId`, `affectedQuantity`, and `preferredContactMethod`.

---

## Journey 4: Account Dashboard, Projects, Estimators & Knowledge Hub
1. **Website**: `/account` displays live contractor KPIs, active dispatch banner, recent orders preview, plus **`ProjectsPage`** (`/account/projects` bulk material manifests -> Add All to Cart), **`MaterialEstimatorPage`**, **`HomeConstructionCalculatorPage`** (cost estimation + BOM cart add + quotation + save/load), and public **`KnowledgeHubPage`** (`/knowledge-hub/:slug`).
2. **Mobile Reality**: `/account` is a shortcut chips screen without dashboard KPIs or recent orders; Projects, Material Estimator, Home Construction Calculator, Brands Directory, Product Comparison, Serviceability Map, and About Us are **completely absent**.
