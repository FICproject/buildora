# VENDOR PRODUCT IMAGE MANAGEMENT — BUILDORA 60 MOBILE APP (PHASE 6)

> **Primary References Audited:**
> - `apps/vendor-web/src/components/products/ProductImagesSection.tsx`
> - `packages/validation/src/index.ts` (`extractImageDimensionsFromBuffer`)
> - `services/backend/api/src/modules/vendors/services/storage.service.ts`
> - `mobile/vendor-app/lib/core/storage/file_upload_models.dart`

---

## 1. Upload & Validation Pipeline

1. **Image Acquisition (Mobile)**:
   - Supports Gallery selection (`FilePicker` / `ImagePicker`) and Camera capture where platform permits.
   - Multiple files can be queued up to remaining capacity (`8 - currentImages.length`).
2. **Pre-Upload Client Validation (`ProductImageValidator`)**:
   - Extension & Magic Bytes: Only JPEG (`FF D8 FF`), PNG (`89 50 4E 47`), and WEBP (`RIFF....WEBP`) accepted.
   - File Size: `0 < bytes <= 5 * 1024 * 1024` (5 MB).
   - Dimensions: Dart binary header parser inspects SOF markers (JPEG), IHDR (PNG), and VP8/VP8L/VP8X (WEBP) to verify `200 <= width <= 6000` and `200 <= height <= 6000` before uploading over mobile data.
3. **Multipart Upload (`VendorFileUploadService`)**:
   - Uses `VendorUploadTarget.productImage` -> `POST /vendor/products/upload-image` with multipart field `image`.
   - Tracks upload progress (`0.0..1.0`) per queued item and supports retry on transient network error without clearing already-uploaded photos.
   - Stores server-returned `{ url, publicId, width, height, bytes, format }` into `ProductImageItem`.
4. **Gallery Management Rules**:
   - Minimum `3` images and Maximum `8` images (`3..8`).
   - First item or explicit `primaryImageId` acts as primary listing thumbnail (`images[0]` synced with primary selection so legacy storefront surfaces always show the primary photo first).
   - Vendor can reorder images (Move Up / Move Down / Make Primary) and remove any uploaded image.
   - Deduplication: Duplicate image URLs are rejected/collapsed cleanly before submission.
   - Zero placeholders: `via.placeholder`, `placeholder.com`, and `data:image/svg` URLs are rejected client- and server-side.
