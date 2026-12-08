# BUILDORA 60 – Hero Banner Image Specifications

All Hero Banner dimensions are derived directly from the measured rendered containers in the Customer Website and Customer Mobile App.

## 1. Measured Target Containers

| Surface | Source Component | Rendered Size & Ratio | Crop Behavior |
| :--- | :--- | :--- | :--- |
| **Customer Website** (Desktop & Tablet Right Hero Card) | [HomePage.tsx](apps/customer-web/src/pages/HomePage.tsx) (`lg:col-span-5`) + [HeroCarousel.tsx](apps/customer-web/src/components/common/HeroCarousel.tsx) | `min-h-[280px] sm:min-h-[310px] lg:h-[340px] xl:h-[360px]`; `aspect-[4/3] sm:aspect-[16/10] lg:aspect-auto` (~`540–620 × 340–360 px` on desktop) -> **`16:10` / `~1.67:1`** | `w-full h-full object-cover` with left-to-right & bottom-to-top dark contrast scrims |
| **Customer Mobile App** (Home Banner Carousel) | [home_banner_carousel.dart](mobile/customer-app/lib/features/home/presentation/widgets/home_banner_carousel.dart) (`_BannerSlideCard`) | Full-bleed width inside `16 px` screen horizontal margin (~`328–398 px` width on mobile viewports) × fixed **`196 px` height** -> **`1.67:1` to `2.03:1` (center ~`1.80:1` / `16:9`)** | `BoxFit.cover` inside `StackFit.expand` with left-to-right gradient overlay |

---

## 2. Official Asset Specifications

| Spec Parameter | **Desktop Hero Banner (`desktopImageUrl`)** | **Mobile Hero Banner (`mobileImageUrl`)** |
| :--- | :--- | :--- |
| **Target Surface** | Customer Website (`apps/customer-web`) | Customer Mobile App (`mobile/customer-app`) |
| **Recommended Resolution** | **`1280 × 800 px`** (`16:10` Retina 2x) | **`1080 × 600 px`** (`9:5` / `1.80:1`, 3x DPR) |
| **Aspect Ratio Target** | **`16:10`** (`1.60:1`) | **`16:9` – `1.8:1`** |
| **Accepted Aspect Ratio Range** | **`1.40 : 1` to `1.95 : 1`** | **`1.50 : 1` to `2.15 : 1`** |
| **Minimum Resolution** | **`800 × 500 px`** | **`720 × 400 px`** |
| **Maximum Resolution** | `3840 × 2400 px` | `2560 × 1440 px` |
| **Allowed Formats** | **WebP** (Preferred), **JPEG**, **PNG** | **WebP** (Preferred), **JPEG**, **PNG** |
| **Maximum File Size** | **2 MB** (`2,097,152 bytes`; recommended <= `450 KB`) | **2 MB** (`2,097,152 bytes`; recommended <= `300 KB`) |
| **Color Profile** | sRGB | sRGB |
| **Text-Safe Overlay Zone** | Both Web and Mobile place a left-aligned dark gradient (`slate-950` / `brandBlue950` 90% -> 40%) behind the Badge, Headline, Subtitle, and CTA button; keep key visual subjects centered/right-weighted and keep **top 12% & left 45%** clear of baked-in small text or logos. | Same: reserve **left 55%** for crisp white text contrast and **44 px** side margin when carousel arrows appear. |

---

## 3. Server & Client Validation Rules

1. **Format Verification**: Client checks MIME + file extension (`image/webp`, `image/jpeg`, `image/png`); Backend verifies binary magic bytes via `detectImageSignature` (never trusts file extensions alone).
2. **Dimension Extraction & Enforcement**:
   - Browser reads natural pixel `width` and `height` via `Image` / `createImageBitmap` before upload for instant feedback.
   - Backend extracts pixel dimensions directly from uploaded binary headers via `@buildora/validation` `extractImageDimensionsFromBuffer` and enforces minimum dimensions and aspect ratio bounds per variant (`DESKTOP` vs `MOBILE`), returning descriptive `400 Bad Request` messages if rejected.
3. **Fallback Behavior**:
   - **Customer Website**: Uses `desktopImageUrl` -> falls back to `imageUrl` -> falls back to `publishedPayload.imageUrl` -> gradient fallback if missing/failed.
   - **Customer Mobile App**: Uses `mobileImageUrl` -> falls back to `desktopImageUrl` -> falls back to `imageUrl` -> gradient fallback if missing/failed.
