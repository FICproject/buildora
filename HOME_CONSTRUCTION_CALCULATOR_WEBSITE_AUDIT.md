# BUILDORA 60 – Home Construction Calculator Website Audit

## 1. Source Files Audited
- **Website Page:** `apps/customer-web/src/pages/HomeConstructionCalculatorPage.tsx`
- **Website Routes:** `apps/customer-web/src/routes/index.tsx` (`/tools/home-construction-calculator`, `/home-construction-calculator`, `/construction-calculator`)
- **Website Service Client:** `apps/customer-web/src/services/api.ts`
- **Backend Controller & Service:** `services/backend/api/src/modules/construction-calculator/controllers/construction-calculator.controller.ts` & `services/backend/api/src/modules/construction-calculator/services/construction-calculator.service.ts`
- **Shared Engine & Types:** `packages/utils/src/index.ts` (`calculateFullConstructionEstimate`) & `packages/types/src/index.ts`

---

## 2. Backend APIs Available & Reused
Base routes under `/api/v1/construction-calculator` (no auth required for config/calculate/quotes; user-scoped projects supported):
1. `GET /api/v1/construction-calculator/config` — Returns `locations`, `propertyTypes`, `stages`, `baseRates`, `categories` (13 categories with weights, units, colors, slugs, recommended SKUs, quality specs).
2. `POST /api/v1/construction-calculator/calculate` — Validates `builtUpArea > 0`, `state`, `city` and returns `{ success, data: ConstructionCalculatorResult }`.
3. `GET /api/v1/construction-calculator/projects?userId=...` — Fetches saved construction estimates.
4. `GET /api/v1/construction-calculator/projects/:id` — Fetches single project snapshot.
5. `POST /api/v1/construction-calculator/projects` — Saves project `{ projectName, input, userId }`.
6. `PUT /api/v1/construction-calculator/projects/:id` — Updates project name or recalculates input snapshot.
7. `DELETE /api/v1/construction-calculator/projects/:id` — Deletes saved project.
8. `POST /api/v1/construction-calculator/quotes` — Submits direct trade quotation request for non-deliverable materials (`Steel`, `Bricks`, `Aggregate`, `Sand`, `Windows`, `Contractor & Labour`).

---

## 3. Input Fields, Locations, Options & Validation
- **1. State / UT & 2. City (12 States, 44 Cities with Regional Multipliers):**
  - Karnataka (`Bengaluru 1.0`, `Mysuru 0.94`, `Hubballi-Dharwad 0.91`, `Mangaluru 0.97`, `Belagavi 0.90`)
  - Maharashtra (`Mumbai 1.15`, `Pune 1.05`, `Nagpur 0.95`, `Thane 1.12`, `Nashik 0.93`)
  - Tamil Nadu (`Chennai 1.04`, `Coimbatore 0.98`, `Madurai 0.92`, `Tiruchirappalli 0.91`, `Salem 0.90`)
  - Telangana (`Hyderabad 1.02`, `Warangal 0.93`, `Nizamabad 0.90`, `Karimnagar 0.91`)
  - Delhi NCR (`New Delhi 1.10`, `Gurugram 1.12`, `Noida 1.08`, `Faridabad 1.05`, `Ghaziabad 1.04`)
  - Kerala (`Kochi 1.06`, `Thiruvananthapuram 1.02`, `Kozhikode 0.99`, `Thrissur 0.98`)
  - Gujarat (`Ahmedabad 0.96`, `Surat 0.98`, `Vadodara 0.94`, `Rajkot 0.92`)
  - Andhra Pradesh (`Visakhapatnam 0.98`, `Vijayawada 0.96`, `Guntur 0.93`, `Tirupati 0.94`)
  - West Bengal (`Kolkata 0.98`, `Siliguri 0.93`, `Howrah 0.96`)
  - Rajasthan (`Jaipur 0.96`, `Jodhpur 0.93`, `Udaipur 0.94`)
  - Punjab & Chandigarh (`Chandigarh 1.06`, `Ludhiana 0.96`, `Amritsar 0.94`)
  - Goa (`Panaji 1.08`, `Margao 1.04`)
- **3. Built-up Area:** Numeric input (`200–50000`, step `50`, default `1200`), unit toggle `Sq.Feet` (`SQ_FT`) / `Sq.Meter` (`SQ_M`), instant unit conversion on switch (`* 0.092903` / `* 10.7639`), and live conversion hint.
- **4. Property Type:** Independent House (`1.0`), Gated Villa (`1.15`), Apartment Unit (`0.95`), Commercial Building (`1.08`), Home Renovation (`0.65`).
- **5. Number of Floors:** `1` (G+0, `1.0`), `2` (G+1, `1.02`), `3` (G+2, `1.05`), `4` (G+3, `1.08`), `5` (G+4, `1.12`).
- **6. Construction Stage:** Full Turnkey (`1.0`, all 13), Earthwork & Foundation (`0.16`, 5 cats), RCC Superstructure (`0.42`, 6 cats), Masonry & Wall Construction (`0.55`, 4 cats), Slab Casting & Waterproofing (`0.65`, 5 cats), Interior & Architectural Finishing (`0.38`, 8 cats).
- **7. Global Construction Quality Tier:** `BASIC` (`₹1,650/sq.ft`, Economical), `STANDARD` (`₹2,050/sq.ft`, Recommended), `PREMIUM` (`₹2,650/sq.ft`, Luxury Turnkey).
- **8. Expandable Advanced Civil Options:**
  - `bedrooms` (`1–10`, default `3`), `bathrooms` (`1–10`, default `3`), `kitchens` (default `1`)
  - `siteCondition`: `PLAIN`, `SLOPED_ROCKY`, `BLACK_COTTON`
  - `brandPreference`: `ANY`, `ULTRATECH`, `PREMIUM_TIER`
  - Extra Inclusions: `Compound Wall (+₹1.2L)`, `Sump & Tank (+₹95K)`, `Rooftop Solar Ready (+₹75K)`, `False Ceiling (+₹85/sq.ft)`
- **Validation & Lifecycle Controls:** Validates positive `builtUpArea > 0` and non-empty `state`/`city`; explicit **Calculate Construction Cost** and **Reset** controls.

---

## 4. Outputs, Breakdown, Interactive Controls & Reports
1. **Summary Banner:** Estimated Total Cost, Cost Per Sq.Ft, Materials Share (`62%`), Labour Share (`28%`), Approvals & Arch (`total - material - labour`, `~10%`).
2. **Cost Distribution Donut Chart:** Interactive SVG donut slices & color-coded legend for included categories with `cost > 0`.
3. **13 Essential Categories:**
   - Deliverable (7, `60m Dispatch`): `cement` (14%), `tiles_flooring` (8.5%), `doors` (4%), `electrical_wiring` (7%), `paint_putty` (5.5%), `sanitaryware` (6%), `modular_kitchen` (4.5%).
   - Non-Deliverable (6, `Truckload / Partner Quote`): `steel` (15%), `bricks` (5.5%), `aggregate` (4%), `sand` (6%), `windows_grills` (4.5%), `contractor_labour` (15.5%).
4. **Customization & Actions:**
   - Filter Tabs: `All Materials (13)` vs `BUILDORA Materials (N deliverable)`.
   - Per-category quality tier override (`Basic / Standard / Premium`), `"Customized"` badge, individual `Reset` & banner `Reset all to global`.
   - Per-category `Included` / `Excluded` toggle.
   - Deliverable: `"Buy Materials"` stepper modal & 1-Click `"Add All to Cart"` banner.
   - Non-Deliverable: `"Request Quote"` modal (`POST /api/v1/construction-calculator/quotes`).
   - Reports & Persistence: `"Save Project"`, `"Saved Projects"` drawer (load & delete), `"Print PDF"`, `"Share"`.
   - Civil Engineering Methodology (IS 456, 62/28/10, Location Indexing, 60-Min Dispatch, Disclaimer) & 10 FAQs.

