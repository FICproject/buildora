# BUILDORA 60 – Material Estimator Website Audit

## 1. Source Files Audited
- **Website Page:** `apps/customer-web/src/pages/MaterialEstimatorPage.tsx`
- **Website Routes:** `apps/customer-web/src/routes/index.tsx` (`/tools/material-estimator`, `/estimator`)
- **Shared Formula Engine:** `packages/utils/src/index.ts` (`MaterialEstimators`)
- **Cart / Catalog Integration:** `apps/customer-web/src/store/useCartStore.ts`, `packages/constants` (`SEED_PRODUCTS`)

---

## 2. Access Control & Authentication
- **Guest Access:** Fully public (`/tools/material-estimator` and `/estimator` render outside auth guards). Guests can switch tabs, edit measurements, and view calculated quantities without logging in.
- **Protected Actions (Mobile Parity):** Adding estimated materials directly to the persistent backend cart requires authentication (`ProductCardCoordinator.ensureAuthenticated` -> `"Sign In Required"` prompt for guests, returning safely after login).

---

## 3. Supported Material Categories, Inputs & Ranges
The website presents 5 calculator modes switched at the top of the estimator:

| Tool Key | Display Name | Input Controls & Ranges | Default Values |
| :--- | :--- | :--- | :--- |
| `CEMENT` | Cement & Concrete Slab | • Slab Length (ft): `10–100`<br>• Slab Width (ft): `10–80`<br>• Slab Thickness (inches): `4–9` | Length: `30` ft<br>Width: `20` ft<br>Thickness: `5` in |
| `PAINT` | Wall Paint & Primer | • Carpet Area (sq.ft): `400–4000` (step 50)<br>• Emulsion Coats: `1`, `2`, `3` | Carpet Area: `1200` sq.ft<br>Coats: `2` |
| `TILES` | Vitrified Tiles & Adhesive | • Room Length (ft): `8–50`<br>• Room Width (ft): `8–40`<br>• Tile Size: `24"` default (`calculateTiles` supports `tileSizeInches`) | Length: `16` ft<br>Width: `14` ft<br>Tile Size: `24" × 24"` |
| `WATERPROOF` | Terrace Waterproofing | • Terrace Length (ft): `15–100`<br>• Terrace Width (ft): `10–60` | Length: `40` ft<br>Width: `25` ft |
| `PLYWOOD` | Wardrobe Plywood | • Wardrobe Width (ft): `4–20`<br>• Wardrobe Height (ft): `4–10`<br>• Internal Depth: `2` ft fixed (`depthFt = 2`) | Width: `8` ft<br>Height: `7` ft<br>Depth: `2` ft |

---

## 4. Exact Engineering Formulas, Wastage Factors & Precision (`packages/utils/src/index.ts`)

1. **Cement & Concrete Slab (`MaterialEstimators.calculateConcrete`)**
   - `areaSqFt = lengthFt * widthFt`
   - `volumeCuFt = areaSqFt * (thicknessInches / 12)`
   - `volumeCuM = +(volumeCuFt * 0.0283168).toFixed(2)`
   - `cementBags = Math.ceil(volumeCuM * 8.2 * 1.05)` *(M20 1:1.5:3, 5% wastage)*
   - `sandTons = +(volumeCuM * 0.8 * 1.05).toFixed(1)`
   - `aggregateTons = +(volumeCuM * 1.5 * 1.05).toFixed(1)`
   - Formula rate reference in `MaterialEstimators`: `cementBags * 395 + sandTons * 1600 + aggregateTons * 1200`

2. **Wall Paint & Primer (`MaterialEstimators.calculatePaint`)**
   - `wallAreaSqFt = Math.round(carpetAreaSqFt * 3.2)`
   - `primerLitres = Math.ceil((wallAreaSqFt / 140) * 1.05)` *(5% wastage)*
   - `puttyKg = Math.ceil((wallAreaSqFt / 16) * 1.05)` *(5% wastage)*
   - `paintLitres = Math.ceil(((wallAreaSqFt * coats) / (130 * 2)) * 1.05)` *(5% wastage)*
   - Formula rate reference in `MaterialEstimators`: `primerLitres * 180 + puttyKg * 28 + paintLitres * 380`
   - Cart pack conversion: `Math.ceil(paintLitres / 20)` buckets (`20L`)

3. **Vitrified Tiles & Adhesive (`MaterialEstimators.calculateTiles`)**
   - `floorAreaSqFt = lengthFt * widthFt`
   - `tileAreaSqFt = (tileSizeInches * tileSizeInches) / 144`
   - `totalTiles = Math.ceil((floorAreaSqFt / tileAreaSqFt) * 1.1)` *(10% cutting wastage)*
   - `tileBoxes = Math.ceil(totalTiles / 4)` *(4 tiles per 2×2 box)*
   - `adhesiveBags20Kg = Math.ceil(floorAreaSqFt / 45)`
   - `groutKg = Math.ceil(floorAreaSqFt / 60)`
   - Formula rate reference in `MaterialEstimators`: `tileBoxes * 1150 + adhesiveBags20Kg * 460 + groutKg * 350`

4. **Terrace Waterproofing (`MaterialEstimators.calculateWaterproofing`)**
   - `areaSqFt = terraceLengthFt * terraceWidthFt`
   - `waterproofingCompoundKg = Math.ceil((areaSqFt / 18) * 1.08)` *(8% wastage)*
   - `fiberglassMeshSqM = Math.ceil((areaSqFt * 0.0929) * 1.1)` *(10% wastage)*
   - Formula rate reference in `MaterialEstimators`: `waterproofingCompoundKg * 290 + fiberglassMeshSqM * 65`
   - Cart pack conversion: `Math.ceil(waterproofingCompoundKg / 5)` cans (`5L`)

5. **Wardrobe Plywood (`MaterialEstimators.calculatePlywood`)**
   - `totalPanelSqFt = Math.round(2*(W*H) + 2*(H*2) + 2*(W*2) + (W*2*3))` *(6 box panels + 3 internal shelves at 2 ft depth)*
   - `plywoodSheets8x4 = Math.ceil((totalPanelSqFt / 32) * 1.15)` *(15% cutting wastage)*
   - `fevicolKg = Math.ceil(plywoodSheets8x4 * 1.5)`
   - Formula rate reference in `MaterialEstimators`: `plywoodSheets8x4 * 2850 + fevicolKg * 260`
   - Cart pack conversion: `plywoodSheets8x4` sheets + `Math.ceil(fevicolKg / 5)` packs of Fevicol

---

## 5. Cart Addition & Pricing Rules
- **Cement:** Adds `cementBags` × UltraTech Super Cement (`ultratech-super`).
- **Paint:** Adds `Math.ceil(paintLitres / 20)` × Asian Paints (`asian-paints`).
- **Tiles:** Adds **both** `tileBoxes` × Kajaria Vitrified Tiles (`kajaria`) **and** `adhesiveBags20Kg` × Roff Polymer Adhesive (`roff`).
- **Waterproofing:** Adds `Math.ceil(waterproofingCompoundKg / 5)` × Dr. Fixit (`dr-fixit`).
- **Plywood:** Adds **both** `plywoodSheets8x4` × Greenply Marine (`greenply`) **and** `Math.ceil(fevicolKg / 5)` × Fevicol Marine (`fevicol`).
- **Pricing Rule:** No static mocked storefront prices should be invented on mobile; live catalog product prices are resolved dynamically from `/api/v1/products`, with clean fallback indicator if catalog item pricing is unavailable offline.

