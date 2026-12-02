# BUILDORA 60 — Vendor App Mobile UI/UX Guidelines

> **Phase 0 Deliverable (10/12)** | **Reference Source**: `apps/vendor-web/tailwind.config.js`, `apps/vendor-web/src/index.css`, `VendorSidebar.tsx`, `VendorLoginPage.tsx`

---

## 1. Brand Identity & Color Tokens (Verified from Live `vendor-web`)

The BUILDORA 60 Vendor Portal uses a **warm Terracotta, Construction Gold, and Warm Sand** palette — **not** green/black and **not** the deprecated older blue theme.

| Token Name | Hex Value | Usage |
|---|---|---|
| `primary` | `#943D24` | Primary buttons, active tab/nav indicator, brand headers, storefront icon badge |
| `primaryDark` | `#7D331E` | Pressed button state, sidebar borders |
| `primaryLight` | `#A6482D` | Subtle hover/highlight accents |
| `primarySoft` | `#FBF3F0` | Soft tinted surfaces, KPI icon circles, unread highlights, info panels |
| `secondary` | `#F6C453` | Construction Gold — `"60"` pill badge, active sidebar pill, notification badge, featured borders |
| `secondaryDark` | `#E5B342` | Pressed gold accent |
| `secondarySoft` | `#FEF9EB` | Action-required / KYC alert banners |
| `background` | `#F8F7F5` | Warm Sand scaffold background |
| `surface` | `#FFFFFF` | Cards, bottom sheets, modals, input backgrounds |
| `textPrimary` | `#292524` | Charcoal — headings, primary body text, values |
| `textMuted` | `#78716C` | Stone — subtitles, secondary labels, metadata |
| `border` | `#E7E5E4` | Card borders, dividers, input outlines |
| `disabled` | `#A8A29E` | Disabled controls and muted icons |
| `success` | `#15966B` | Verified KYC, In Stock, Paid settlements, Delivered |
| `warning` | `#D99B16` | Low stock, Pending review, Preparing, Processing |
| `error` | `#DC4545` | Rejected, Out of stock, Destructive actions, Validation errors |

---

## 2. Typography & Formatting

- **Font Family**: `Inter` via `google_fonts` (`GoogleFonts.interTextTheme()`), matching `vendor-web`.
- **Type Scale**:
  - `displayTitle`: 22sp ExtraBold (`w800`), `-0.3` tracking (Auth & Page headers)
  - `sectionTitle`: 16sp Bold (`w700`)
  - `cardTitle`: 14sp SemiBold (`w600`)
  - `body`: 13sp Regular (`w400`), `1.4` line-height
  - `caption` / `badge`: 11sp Medium/Bold (`w500`/`w700`)
  - `mono`: `RobotoMono` / monospace for SKUs, Order IDs, GSTIN, IFSC, UTR numbers
- **Currency & Locale**: Always format INR using `NumberFormat.currency(locale: 'en_IN', symbol: '₹')` and Indian dates (`dd MMM yyyy`, `hh:mm a`).

---

## 3. Mobile-First Navigation Architecture

Do **not** cram desktop tables or a permanent sidebar onto mobile viewports. Adapt the 4 sidebar groups into a clean mobile navigation model:

### Bottom Navigation Bar (5 Destinations for `APPROVED`/`ACTIVE` Vendors)
1. **Overview** (`VendorDashboardScreen`)
2. **Orders** (`VendorOrdersScreen` — badge count = `newOrders + accepted`)
3. **Products** (`VendorProductsScreen`)
4. **Inventory** (`VendorInventoryScreen`)
5. **More** (`VendorMenuSheet` / Drawer):
   - **Warehouses** (`/warehouses`)
   - **Pricing & Offers** (`/pricing-offers`)
   - **New Launches** (`/new-launches`)
   - **Delivery & SLA** (`/delivery`)
   - **Returns & Inspections** (`/returns`)
   - **Customers & Reviews** (`/customers`)
   - **Payments & Settlements** (`/earnings`)
   - **GST Tax Invoices** (`/invoices`)
   - **Reports & Analytics** (`/reports`)
   - **Business Profile & KYC** (`/business-profile`)
   - **Settings & Team** (`/settings`)
   - **Support** (`/support`)

### Global App Bar
- Store avatar/logo + store name + live approval pill (`Active`).
- Quick search button (routes to Orders or Products search).
- Notification Bell icon with gold `#F6C453` unread count badge -> `VendorNotificationsScreen`.

---

## 4. Mobile Adaptation Patterns for Desktop Elements

| Desktop Pattern | Mobile Equivalent |
|---|---|
| **Wide Data Tables** (Orders, Products, Inventory, Settlements, Invoices, Reports) | **Structured Summary Cards** with clear top-row ID/Title + Status Badge, 2-column metric grid, and contextual action button or tap-to-open detail screen/sheet. |
| **Slide-Over Drawers** (`OrderDetailsDrawer`, `AnalyticsDrilldownDrawer`, Customer Drawer) | **Full-Screen Detail Routes** (for complex Orders) or **Draggable Bottom Sheets** (`showModalBottomSheet` with `isScrollControlled: true`). |
| **Multi-Column Wizards** (`VendorRegisterPage`, `ProductFormWizard`) | **Single-Column Stepper Pages** with sticky top progress bar (`Step X of 5`) and sticky bottom Back/Next bar respecting `MediaQuery.viewInsets` & safe area. |
| **Desktop Charts** (`OrdersOverviewCard`, `SalesOverviewCard`, `ProductBrandOverviewCard`) | **Touch-Friendly Native Charts** (`CustomPaint` or lightweight chart widgets) with horizontal scroll for multi-week series, tap-to-drilldown bottom sheets, and period chip selectors. |
| **Hover Tooltips / Dropdowns** | **Tap-triggered Bottom Sheets** and inline expandable `Info` banners. |
| **Web Loading Spinners** | **Shimmer Skeleton Cards** (`shimmer` package) + Pull-to-Refresh (`RefreshIndicator`) + explicit Retry Error Cards + Offline Connectivity Banner (`connectivity_plus`). |

---

## 5. Accessibility & Ergonomics

- Minimum **48×48dp** touch targets on all buttons, checkboxes, icon actions, and chips.
- Minimum **4.5:1** contrast ratio (dark `#292524` on `#FFFFFF`/`#F8F7F5`; `#FFFFFF` on `#943D24`; `#292524` on `#F6C453`).
- Semantic labels on all icon buttons (Bell, Search, Back, Upload, Eye/Hide Password, Delete).
- Respect system font scaling (`textScaler`) without overflowing card layouts (`Flexible`/`Expanded` + `ellipsis`).
