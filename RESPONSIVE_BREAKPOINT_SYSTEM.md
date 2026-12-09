# BUILDORA 60 – Responsive Breakpoint & Design System

## 1. Web Breakpoints (`apps/customer-web`, `apps/vendor-web`, `apps/company-admin-web`)

All three React + Tailwind CSS web portals use a unified breakpoint scale in `tailwind.config.js`:

| Token | Min Width | Target Devices / Layouts |
|---|---:|---|
| Base (unprefixed) | `0px–374px` | Small Mobile (`320–359px`) |
| `xs:` | `375px` | Standard Mobile (`360–389px`) & Large Mobile (`390–479px`) |
| `sm:` | `640px` | Small Tablet (`480–767px`) |
| `md:` | `768px` | Tablet (`768–1023px`) |
| `lg:` | `1024px` | Small Laptop (`1024–1279px`) |
| `xl:` | `1280px` | Standard Laptop (`1280–1439px`) |
| `2xl:` | `1536px` | Large Laptop (`1440–1919px`), Wide (`1920–2559px`), Ultra-Wide (`2560px+`) |

### Web Layout & CSS Standards
- **Viewport Overflow Guard**: `html, body, #root` use `overflow-x: clip; max-width: 100%;` (preserving `position: sticky`) and `min-height: 100dvh`.
- **Fluid Media & Inputs**: `img, video { max-width: 100%; }` and `input, select, textarea { min-width: 0; max-width: 100%; }`.
- **Safe Area Support**: `<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover" />` and `.safe-pb` utility (`padding-bottom: max(0.75rem, env(safe-area-inset-bottom))`).
- **Tables**: Every data table is wrapped in `.table-responsive-wrap` / `overflow-x-auto` with explicit `min-w-[...]` or `whitespace-nowrap` cells to prevent squashed columns, and drawers/modals cap internal table widths or allow clean horizontal scroll.
- **Modals & Drawers**: Use `max-h-[90dvh]` (not `vh` alone), `w-full max-w-*`, `overflow-y-auto` body, body scroll lock, and `Escape` dismissal.
- **Prebuilt Responsive CSS Utilities** (added to each app's `src/index.css`):
  - `.responsive-container` — fluid padding (`px-3 sm:px-4 md:px-6 lg:px-8`) and centered `max-w-[1600px]` / `max-w-[1680px]` container.
  - `.touch-target` — minimum `44px × 44px` hit area for mobile interactive controls.
  - `.no-scrollbar` — clean hidden scrollbar utility for horizontal chip/tab strips and sidebars.

---

## 2. Flutter Breakpoints & Responsive Utilities (`mobile/customer-app`, `mobile/vendor-app`, `mobile/delivery-app`)

### Screen Size Categories
| Category | Logical Width | Columns (Product / KPI Grid) | Horizontal Padding |
|---|---:|---:|---:|
| Small Phone | `< 360dp` (e.g., `320×568`) | `2` (or `1` for wide cards) | `12dp` |
| Standard / Large Phone | `360–599dp` (e.g., `360×640`, `390×844`, `430×932`) | `2` | `16dp` |
| Tablet Portrait | `600–899dp` (e.g., `600×960`, `768×1024`) | `3` | `24dp` |
| Tablet Landscape / Large | `>= 900dp` (e.g., `1024×768`) | `4` | `32dp` |

### Flutter Shared Responsive Rules
1. **Text Scale Adaptation (`MediaQuery.textScalerOf(context)`)**:
   - Never hardcode fixed `height` on cards/carousels containing text without scaling by `textScale` or using intrinsic height (`MainAxisSize.min` / `ConstrainedBox(minHeight: ...)`).
   - Grids with fixed `mainAxisExtent` or `childAspectRatio` must scale `mainAxisExtent` by `textScaler.scale(1.0).clamp(1.0, 1.45)` or use `LayoutBuilder` to compute safe proportions.
2. **Safe Area & System UI**:
   - Root `MaterialApp` / `bootstrap` configures `SystemChrome.setSystemUIOverlayStyle` consistently.
   - Every standalone `Scaffold` wraps its body in `SafeArea` (or uses `AppScaffold` / `SliverSafeArea`) and wraps `bottomNavigationBar` in `SafeArea(top: false)`.
3. **Keyboard & Dialogs**:
   - All `AlertDialog`s and `showModalBottomSheet` forms wrap `Column(mainAxisSize: MainAxisSize.min)` in `SingleChildScrollView` and respect `MediaQuery.viewInsetsOf(context).bottom` + `useSafeArea: true`.
4. **Overflow-Proof Rows & AppBars**:
   - Long text inside `Row` / `AppBar.title` uses `Expanded` or `Flexible` with `maxLines` and `TextOverflow.ellipsis`.
   - Label-value rows use `LayoutBuilder` or `Flexible` flex ratios (`flex: 2` / `flex: 3`) instead of rigid `SizedBox(width: 132+)` on `< 360dp` screens.
