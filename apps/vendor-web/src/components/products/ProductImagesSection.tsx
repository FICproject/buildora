import React, { useRef, useState } from 'react';
import {
  ArrowLeft,
  ArrowRight,
  Image as ImageIcon,
  RefreshCw,
  Star,
  Trash2,
  Upload,
  AlertCircle,
} from 'lucide-react';
import { ProductImageItem } from '@buildora/types';
import {
  MIN_PRODUCT_IMAGES,
  MAX_PRODUCT_IMAGES,
  MAX_PRODUCT_IMAGE_SIZE_BYTES,
} from '@buildora/validation';
import { vendorApi } from '../../services/vendorApi';

export interface ProductImagesSectionProps {
  images: ProductImageItem[];
  primaryImageId: string;
  error?: string;
  onChange: (nextImages: ProductImageItem[], nextPrimaryId: string) => void;
}

interface UploadProgressItem {
  tempId: string;
  fileName: string;
  progress: number;
}

export const ProductImagesSection: React.FC<ProductImagesSectionProps> = ({
  images,
  primaryImageId,
  error,
  onChange,
}) => {
  const replaceInputRef = useRef<HTMLInputElement | null>(null);
  const [replacingId, setReplacingId] = useState<string | null>(null);
  const [uploads, setUploads] = useState<UploadProgressItem[]>([]);
  const [uploadError, setUploadError] = useState<string | null>(null);

  const validateClientFile = (file: File): string | null => {
    const ext = file.name.split('.').pop()?.toLowerCase() || '';
    const allowedExt = ['jpg', 'jpeg', 'png', 'webp'];
    const allowedMime = ['image/jpeg', 'image/jpg', 'image/png', 'image/webp'];
    if (!allowedExt.includes(ext) && !allowedMime.includes(file.type.toLowerCase())) {
      return `"${file.name}": Unsupported format. Allowed: JPG, JPEG, PNG, WEBP.`;
    }
    if (file.size <= 0) return `"${file.name}": Image file is empty.`;
    if (file.size > MAX_PRODUCT_IMAGE_SIZE_BYTES) {
      return `"${file.name}": Exceeds 5 MB limit.`;
    }
    return null;
  };

  const handleFilesSelected = async (fileList: FileList | null) => {
    const files = Array.from(fileList || []);
    if (files.length === 0) return;
    setUploadError(null);

    const remainingSlots = MAX_PRODUCT_IMAGES - images.length;
    if (remainingSlots <= 0) {
      setUploadError(`Maximum ${MAX_PRODUCT_IMAGES} images allowed per product.`);
      return;
    }

    const toProcess = files.slice(0, remainingSlots);
    if (files.length > remainingSlots) {
      setUploadError(
        `Only ${remainingSlots} additional slot(s) available (maximum ${MAX_PRODUCT_IMAGES} images).`
      );
    }

    let workingImages = [...images];
    let currentPrimary = primaryImageId;

    for (const file of toProcess) {
      const clientErr = validateClientFile(file);
      if (clientErr) {
        setUploadError(clientErr);
        continue;
      }

      const tempId = `up-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
      setUploads((prev) => [...prev, { tempId, fileName: file.name, progress: 5 }]);

      try {
        const uploaded = await vendorApi.uploadProductImage(file, (pct) => {
          setUploads((prev) =>
            prev.map((u) => (u.tempId === tempId ? { ...u, progress: pct } : u))
          );
        });
        if (!workingImages.some((existing) => existing.url === uploaded.url)) {
          workingImages = [
            ...workingImages,
            {
              ...uploaded,
              sortOrder: workingImages.length,
              isPrimary: workingImages.length === 0 && !currentPrimary,
            },
          ];
          if (!currentPrimary) currentPrimary = uploaded.id;
        }
        onChange(workingImages, currentPrimary);
      } catch (err: any) {
        setUploadError(err?.message || `Failed to upload ${file.name}`);
      } finally {
        setUploads((prev) => prev.filter((u) => u.tempId !== tempId));
      }
    }
  };

  const handleReplaceFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    const targetId = replacingId;
    e.target.value = '';
    setReplacingId(null);
    if (!file || !targetId) return;

    setUploadError(null);
    const clientErr = validateClientFile(file);
    if (clientErr) {
      setUploadError(clientErr);
      return;
    }

    const tempId = `rep-${Date.now()}`;
    setUploads((prev) => [...prev, { tempId, fileName: `Replacing: ${file.name}`, progress: 10 }]);
    try {
      const uploaded = await vendorApi.uploadProductImage(file, (pct) => {
        setUploads((prev) => prev.map((u) => (u.tempId === tempId ? { ...u, progress: pct } : u)));
      });
      const nextImages = images.map((img, idx) =>
        img.id === targetId
          ? {
              ...uploaded,
              isPrimary: img.id === primaryImageId,
              sortOrder: idx,
            }
          : img
      );
      const nextPrimary = targetId === primaryImageId ? uploaded.id : primaryImageId;
      onChange(nextImages, nextPrimary);
    } catch (err: any) {
      setUploadError(err?.message || 'Replacement upload failed');
    } finally {
      setUploads((prev) => prev.filter((u) => u.tempId !== tempId));
    }
  };

  const moveImage = (index: number, dir: -1 | 1) => {
    const targetIdx = index + dir;
    if (targetIdx < 0 || targetIdx >= images.length) return;
    const next = [...images];
    const [moved] = next.splice(index, 1);
    next.splice(targetIdx, 0, moved);
    onChange(
      next.map((img, i) => ({ ...img, sortOrder: i })),
      primaryImageId
    );
  };

  const removeImage = (id: string) => {
    const next = images
      .filter((img) => img.id !== id)
      .map((img, i) => ({ ...img, sortOrder: i }));
    const nextPrimary =
      primaryImageId === id ? (next[0]?.id || '') : primaryImageId;
    onChange(
      next.map((img) => ({ ...img, isPrimary: img.id === nextPrimary })),
      nextPrimary
    );
  };

  const setPrimary = (id: string) => {
    onChange(
      images.map((img) => ({ ...img, isPrimary: img.id === id })),
      id
    );
  };

  return (
    <div className="space-y-4">
      <div className="p-4 rounded-xl bg-[#F8F7F5] border border-[#E7E5E4] flex flex-wrap items-center justify-between gap-3">
        <div>
          <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24] flex items-center gap-1.5">
            <ImageIcon className="w-4 h-4" />
            <span>6. Product Images</span>
          </h4>
          <p className="text-xs font-semibold text-[#292524] mt-0.5">
            Upload {MIN_PRODUCT_IMAGES}–{MAX_PRODUCT_IMAGES} product images
          </p>
          <p className="text-[11px] text-[#78716C]">
            Supported: JPG, JPEG, PNG, WebP (min 200×200px, max 5 MB per file). Stored in object storage.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <span
            className={`px-2.5 py-1 rounded-full text-xs font-bold border ${
              images.length >= MIN_PRODUCT_IMAGES
                ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                : 'bg-amber-50 text-amber-800 border-amber-200'
            }`}
          >
            {images.length} / {MAX_PRODUCT_IMAGES} Uploaded
          </span>
          <label
            className={`inline-flex items-center gap-1.5 px-3.5 py-2 rounded-lg text-xs font-semibold cursor-pointer transition ${
              images.length >= MAX_PRODUCT_IMAGES
                ? 'bg-[#E7E5E4] text-[#78716C] cursor-not-allowed'
                : 'bg-[#943D24] hover:bg-[#7a311c] text-white shadow-xs'
            }`}
          >
            <Upload className="w-3.5 h-3.5" />
            <span>Select Images</span>
            <input
              type="file"
              data-testid="vendor-product-image-input"
              accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
              multiple
              disabled={images.length >= MAX_PRODUCT_IMAGES}
              className="hidden"
              onChange={(e) => {
                void handleFilesSelected(e.target.files);
                e.target.value = '';
              }}
            />
          </label>
        </div>
      </div>

      <input
        ref={replaceInputRef}
        type="file"
        accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
        className="hidden"
        onChange={handleReplaceFile}
      />

      {(error || uploadError) && (
        <div
          role="alert"
          className="p-3 rounded-lg bg-[#DC4545]/10 border border-[#DC4545]/25 text-[#DC4545] text-xs font-medium flex items-start gap-2"
        >
          <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
          <span>{uploadError || error}</span>
        </div>
      )}

      {uploads.length > 0 && (
        <div className="space-y-2">
          {uploads.map((up) => (
            <div
              key={up.tempId}
              className="p-2.5 rounded-lg bg-white border border-[#E7E5E4] text-xs space-y-1.5"
            >
              <div className="flex justify-between font-medium text-[#292524]">
                <span className="truncate">{up.fileName}</span>
                <span>{up.progress}%</span>
              </div>
              <div className="w-full h-1.5 bg-[#E7E5E4] rounded-full overflow-hidden">
                <div
                  className="h-full bg-[#943D24] transition-all duration-150"
                  style={{ width: `${up.progress}%` }}
                />
              </div>
            </div>
          ))}
        </div>
      )}

      {images.length === 0 ? (
        <div className="border-2 border-dashed border-[#E7E5E4] rounded-xl p-8 text-center text-xs text-[#78716C] bg-white">
          No product images uploaded yet. Upload at least {MIN_PRODUCT_IMAGES} clear photos showing packaging, finish, and labels.
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          {images.map((img, idx) => {
            const isPrimary = img.id === primaryImageId || (!primaryImageId && idx === 0);
            return (
              <div
                key={img.id}
                data-testid={`vendor-image-card-${idx}`}
                className={`rounded-xl border p-2.5 bg-white space-y-2 transition ${
                  isPrimary ? 'border-[#943D24] ring-2 ring-[#943D24]/15' : 'border-[#E7E5E4]'
                }`}
              >
                <div className="relative aspect-square rounded-lg overflow-hidden bg-[#F8F7F5] border border-[#E7E5E4]">
                  <img
                    src={img.url}
                    alt={img.fileName || `Product image ${idx + 1}`}
                    className="w-full h-full object-contain"
                  />
                  {isPrimary && (
                    <span className="absolute top-1.5 left-1.5 inline-flex items-center gap-1 px-2 py-0.5 rounded-md bg-[#943D24] text-white text-[10px] font-bold shadow-xs">
                      <Star className="w-2.5 h-2.5 fill-current" /> Primary
                    </span>
                  )}
                  <span className="absolute bottom-1.5 right-1.5 px-1.5 py-0.5 rounded bg-black/65 text-white text-[10px] font-mono">
                    #{idx + 1}
                  </span>
                </div>

                <div className="text-[11px] text-[#78716C] flex items-center justify-between gap-1">
                  <span className="truncate font-medium text-[#292524]">
                    {img.fileName || `Image ${idx + 1}`}
                  </span>
                  {img.width && img.height && (
                    <span className="shrink-0 font-mono text-[10px]">
                      {img.width}×{img.height}
                    </span>
                  )}
                </div>

                <div className="flex flex-wrap items-center justify-between gap-1 pt-1 border-t border-[#E7E5E4]">
                  <button
                    type="button"
                    onClick={() => setPrimary(img.id)}
                    disabled={isPrimary}
                    className={`px-2 py-1 rounded text-[11px] font-semibold cursor-pointer ${
                      isPrimary
                        ? 'bg-[#FBF3F0] text-[#943D24] cursor-default'
                        : 'bg-[#F8F7F5] text-[#292524] hover:bg-[#FBF3F0] hover:text-[#943D24]'
                    }`}
                  >
                    {isPrimary ? 'Primary Image' : 'Set Primary'}
                  </button>

                  <div className="flex items-center gap-1">
                    <button
                      type="button"
                      disabled={idx === 0}
                      onClick={() => moveImage(idx, -1)}
                      title="Move Left"
                      className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                    >
                      <ArrowLeft className="w-3 h-3" />
                    </button>
                    <button
                      type="button"
                      disabled={idx === images.length - 1}
                      onClick={() => moveImage(idx, 1)}
                      title="Move Right"
                      className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                    >
                      <ArrowRight className="w-3 h-3" />
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setReplacingId(img.id);
                        replaceInputRef.current?.click();
                      }}
                      title="Replace Image"
                      className="p-1 rounded border border-[#E7E5E4] text-[#315E9B] hover:bg-blue-50 cursor-pointer"
                    >
                      <RefreshCw className="w-3 h-3" />
                    </button>
                    <button
                      type="button"
                      onClick={() => removeImage(img.id)}
                      title="Remove Image"
                      className="p-1 rounded border border-[#E7E5E4] text-[#DC4545] hover:bg-rose-50 cursor-pointer"
                    >
                      <Trash2 className="w-3 h-3" />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
