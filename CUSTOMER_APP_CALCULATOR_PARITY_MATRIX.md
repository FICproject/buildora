# BUILDORA 60 – Customer Website vs Customer Mobile App Calculator Parity Matrix

## 1. Navigation & Guest Access Parity

| Feature | Website Behavior | Previous Mobile State | Target Mobile Parity Implementation |
| :--- | :--- | :--- | :--- |
| Account Menu Integration | Tools accessible via Header, Home, Footer | Missing from Account Tab menu (`Overview`..`Sign Out`) | Inserted **Material Estimator** & **Home Construction Calculator** right after **Site Addresses** and before **Buildora Wallet** |
| Guest Browse & Calculate | Public access to open & calculate | Open route, no quick shortcuts for guest account tab | Guest can open & calculate from Account Guest Hub, Home, or deep links; non-auth report/PDF actions open cleanly |
| Protected Actions Gate | Cart / Saved / Account gated | Cart gated; no saved projects/quote backend | Saving/Loading account calculations & Add-to-Cart trigger `"Sign In Required"` modal and redirect back post-login |

---

## 2. Material Estimator Parity Matrix

| Capability | Website (`MaterialEstimatorPage.tsx`) | Previous Mobile (`MaterialEstimatorScreen`) | Upgraded Mobile Parity |
| :--- | :--- | :--- | :--- |
| Categories | Cement, Paint, Tiles, Waterproofing, Plywood (5) | Same 5 | Exact 5 matching tabs & engineering keys |
| Range & Direct Input | Sliders (`10-100`, `10-80`, etc.) | Sliders only (with mismatched min/max on Tiles/Waterproof/Ply) | Exact Website ranges (`8-50`, `15-100`, `4-20`, etc.) **+ Numeric keyboard TextFields + Sliders + Validation + Reset** |
| Quantities & Wastage | `calculateConcrete`, `calculatePaint`, `calculateTiles`, `calculateWaterproofing`, `calculatePlywood` | Same formulas, missing `Total Tiles` & `Approx Buckets/Cans` detail | Exact quantity parity + wastage notes + surface/volume/box/bag counts |
| Multi-SKU Add to Cart | Tiles adds Tiles + Roff; Plywood adds Plywood + Fevicol | Added only primary SKU (missed Roff & Fevicol) | Matches Website: adds Tiles + Adhesive, Plywood + Fevicol, with live catalog lookup |
| Live Pricing Source | Catalog SKUs | Static formula numbers only | Live backend `/api/v1/products` SKU pricing lookup + loading/retry/unavailable state + optional reference cost breakdown |

---

## 3. Home Construction Calculator Parity Matrix

| Capability | Website (`HomeConstructionCalculatorPage.tsx`) | Previous Mobile (`HomeConstructionCalculatorScreen`) | Upgraded Mobile Parity |
| :--- | :--- | :--- | :--- |
| Backend Engine API | `GET /config`, `POST /calculate`, `/projects`, `POST /quotes` | **None** — local-only Dart static calc | Reuses `GET /api/v1/construction-calculator/config`, `POST /api/v1/construction-calculator/calculate`, `/projects`, `POST /quotes` with parity fallback & Retry on network failure |
| Locations Coverage | 12 States, 44 Cities + `%` multiplier badges | Only 7 States / 19 Cities, no multiplier label | Exact 12 States, 44 Cities hydrated from `/config` + multiplier indicators |
| Area Input & Conversion | Numeric field (`200-50000`), Sq.Ft/Sq.M switch, conversion hint | Slider only (`400-8000`), no hint, no validation | Numeric keyboard TextField + `Sq.Ft`/`Sq.M` converter + live hint + min/max validation |
| Quality Tier & Workflow | 3 rate cards (`₹1,650`, `₹2,050`, `₹2,650`), Calculate + Reset | Plain ChoiceChips, instant-only | 3 rate cards (`₹1,650`/`₹2,050`/`₹2,650`), **Calculate** CTA + **Reset**, loading/error/retry states |
| Advanced Civil Options | Bedrooms, Bathrooms, Kitchens, Site Soil Condition, Brand Group, 4 Inclusions | Only 4 inclusion FilterChips | Full expandable **Advanced Civil Options** section |
| Cost Chart & Filters | Interactive Donut Chart + All (13) vs BUILDORA Materials (7) filter | None | Custom-painted interactive **Donut Chart** + `All (13)` / `BUILDORA Materials (7)` toggle |
| Per-Category Controls | Quality override (`Basic/Standard/Premium`), Customized badge, Reset, Include/Exclude | Include/Exclude checkbox only | Full per-category quality selector + `"Customized"` badge + single/all Reset + Include/Exclude |
| Commerce & Partner Quote | `"Buy Materials"` stepper modal, 1-Click `"Add All to Cart"`, `"Request Quote"` modal | Navigates away to Material Estimator | In-screen `"Buy Materials"` stepper sheet + `"Add All to Cart"` + `"Request Quote"` modal (`POST /quotes`) |
| Reports & Saved Estimates | Save Project, Saved Projects drawer (Load/Delete), Print PDF, Share | None | Real offline `.pdf` BOQ export & viewer/share via `SharePlus`, Save/Load/Delete projects (auth-gated) |
| Engineering Info & FAQs | 4 IS 456 cards, Disclaimer, 10 FAQs | None | Collapsible Engineering Methodology, Disclaimer & 10 FAQs accordion |

