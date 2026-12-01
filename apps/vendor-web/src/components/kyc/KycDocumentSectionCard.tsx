import React from 'react';
import { Eye, FileText, Loader2, RefreshCw, Trash2, UploadCloud } from 'lucide-react';
import { VendorKycDocument } from '@buildora/types';

export interface KycDocumentSectionCardProps {
  title: string;
  documentTypeLabel?: string;
  children: React.ReactNode;
  testId?: string;
}

/**
 * Unified container for each KYC / Tax document section in Vendor Registration Step 4.
 * Arranges section header, optional number/status fields, and document upload strictly vertically.
 */
export const KycDocumentSectionCard: React.FC<KycDocumentSectionCardProps> = ({
  title,
  documentTypeLabel,
  children,
  testId,
}) => {
  return (
    <section
      data-testid={testId}
      className="w-full p-4 sm:p-5 rounded-2xl border border-[#E7E5E4] bg-[#FAF7F4] space-y-4"
    >
      <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-[#E7E5E4]">
        <h4 className="text-xs sm:text-sm font-bold text-[#292524] leading-snug">{title}</h4>
        {documentTypeLabel && (
          <span className="px-2.5 py-1 rounded-lg bg-white border border-[#E7E5E4] text-[10px] font-bold text-[#5E5946] whitespace-nowrap shrink-0">
            {documentTypeLabel}
          </span>
        )}
      </div>

      <div className="space-y-4">{children}</div>
    </section>
  );
};

export interface KycDocumentUploadFieldProps {
  docType: VendorKycDocument['type'];
  title: string;
  uploaded?: VendorKycDocument;
  required: boolean;
  errorMessage?: string;
  helperText?: string;
  isUploadingThis: boolean;
  isAnyUploading: boolean;
  uploadProgress: number;
  onUpload: () => void;
  onPreview: (doc: VendorKycDocument) => void;
  onRemove: (doc: VendorKycDocument) => void;
}

function getUploadStatusBadge(
  uploaded: VendorKycDocument | undefined,
  required: boolean
): { label: string; className: string } {
  if (!uploaded) {
    return {
      label: required ? 'Required' : 'Optional',
      className: required
        ? 'bg-[#FBF3F0] text-[#943D24] border border-[#943D24]/20'
        : 'bg-[#F8F7F5] text-[#78716C] border border-[#E7E5E4]',
    };
  }
  const st = String(uploaded.verificationStatus || '').toUpperCase();
  if (st === 'VERIFIED' || st === 'APPROVED') {
    return {
      label: 'Approved',
      className: 'bg-emerald-50 text-emerald-700 border border-emerald-200',
    };
  }
  if (st === 'REJECTED') {
    return {
      label: 'Rejected',
      className: 'bg-rose-50 text-rose-700 border border-rose-200',
    };
  }
  return {
    label: 'Pending Review',
    className: 'bg-amber-50 text-amber-700 border border-amber-200',
  };
}

/**
 * Full-width KYC document upload area with clear status badge, filename truncation safety,
 * upload progress bar, rejection feedback, and aligned Preview / Replace / Remove controls.
 */
export const KycDocumentUploadField: React.FC<KycDocumentUploadFieldProps> = ({
  docType,
  title,
  uploaded,
  required,
  errorMessage,
  helperText = 'PDF, JPG, JPEG, or PNG (Max 5 MB)',
  isUploadingThis,
  isAnyUploading,
  uploadProgress,
  onUpload,
  onPreview,
  onRemove,
}) => {
  const statusBadge = getUploadStatusBadge(uploaded, required);
  const prevCount = Array.isArray(uploaded?.previousVersions) ? uploaded.previousVersions.length : 0;

  return (
    <div
      data-testid={`kyc-upload-field-${docType}`}
      className="w-full p-3.5 sm:p-4 rounded-xl border border-[#E7E5E4] bg-white space-y-3"
    >
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="min-w-0 flex-1 space-y-0.5">
          <div className="text-xs font-bold text-[#292524] leading-snug">
            {title} {required ? '*' : '(Optional)'}
          </div>
          <p className="text-[11px] text-[#78716C]">{helperText}</p>
        </div>
        <span
          className={`px-2.5 py-0.5 rounded-md text-[10px] font-bold whitespace-nowrap shrink-0 ${statusBadge.className}`}
        >
          {statusBadge.label}
        </span>
      </div>

      {uploaded?.verificationStatus === 'REJECTED' && uploaded.rejectionReason && (
        <div className="text-[11px] text-rose-700 bg-rose-50 border border-rose-200 rounded-xl px-3 py-2 leading-relaxed">
          <strong className="font-bold">Rejected:</strong> {uploaded.rejectionReason}
        </div>
      )}

      {isUploadingThis && (
        <div className="space-y-1.5">
          <div className="flex items-center justify-between text-[11px] font-semibold text-[#943D24]">
            <span className="inline-flex items-center gap-1.5">
              <Loader2 className="w-3.5 h-3.5 animate-spin" />
              Uploading {title}...
            </span>
            <span>{uploadProgress || 50}%</span>
          </div>
          <div className="w-full h-1.5 rounded-full bg-[#FBF3F0] overflow-hidden">
            <div
              className="h-full bg-[#943D24] transition-all duration-200"
              style={{ width: `${Math.min(100, Math.max(15, uploadProgress || 50))}%` }}
            />
          </div>
        </div>
      )}

      {uploaded ? (
        <div className="w-full p-3 rounded-xl bg-[#F8F7F5] border border-[#E7E5E4] flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
          <div className="flex items-center gap-2.5 min-w-0 flex-1">
            <div className="w-8 h-8 rounded-lg bg-[#FBF3F0] border border-[#E7E5E4] text-[#943D24] flex items-center justify-center shrink-0">
              <FileText className="w-4 h-4" />
            </div>
            <div className="min-w-0 flex-1">
              <p
                className="text-xs font-semibold text-[#292524] truncate"
                title={uploaded.fileName}
              >
                {uploaded.fileName}
              </p>
              <div className="flex flex-wrap items-center gap-x-2 gap-y-0.5 text-[11px] text-[#78716C]">
                {uploaded.fileSize > 0 && (
                  <span>{Math.max(1, Math.round(uploaded.fileSize / 1024))} KB</span>
                )}
                {uploaded.version && uploaded.version > 1 && (
                  <span>• Version {uploaded.version}</span>
                )}
                {prevCount > 0 && (
                  <span>• {prevCount} prior submission(s) saved</span>
                )}
              </div>
            </div>
          </div>

          <div className="flex flex-wrap sm:flex-nowrap items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={() => onPreview(uploaded)}
              className="px-2.5 py-1.5 rounded-lg border border-[#E7E5E4] bg-white hover:bg-[#FAF7F4] text-[11px] font-semibold text-[#292524] inline-flex items-center gap-1 cursor-pointer transition-colors"
            >
              <Eye className="w-3.5 h-3.5" />
              <span>Preview</span>
            </button>
            <button
              type="button"
              disabled={isAnyUploading}
              onClick={onUpload}
              className="px-2.5 py-1.5 rounded-lg border border-[#943D24]/30 bg-white hover:bg-[#FBF3F0] text-[11px] font-semibold text-[#943D24] inline-flex items-center gap-1 cursor-pointer disabled:opacity-50 transition-colors"
            >
              <RefreshCw className="w-3 h-3" />
              <span>Replace</span>
            </button>
            <button
              type="button"
              onClick={() => onRemove(uploaded)}
              title="Remove document"
              aria-label={`Remove ${title}`}
              className="px-2.5 py-1.5 rounded-lg border border-[#E7E5E4] bg-white hover:bg-rose-50 hover:border-rose-200 text-[11px] font-semibold text-[#78716C] hover:text-rose-600 inline-flex items-center gap-1 cursor-pointer transition-colors"
            >
              <Trash2 className="w-3.5 h-3.5" />
              <span>Remove</span>
            </button>
          </div>
        </div>
      ) : (
        <button
          type="button"
          disabled={isAnyUploading}
          onClick={onUpload}
          className="w-full py-3.5 px-4 rounded-xl border border-dashed border-[#943D24]/40 text-[#943D24] text-xs font-bold bg-[#FBF3F0]/50 hover:bg-[#FBF3F0] flex items-center justify-center gap-2 cursor-pointer disabled:opacity-60 transition-colors"
        >
          {isUploadingThis ? (
            <>
              <Loader2 className="w-4 h-4 animate-spin" />
              <span>Uploading ({uploadProgress || 50}%)...</span>
            </>
          ) : (
            <>
              <UploadCloud className="w-4 h-4 text-[#943D24]" />
              <span>Upload {title}</span>
            </>
          )}
        </button>
      )}

      {errorMessage && (
        <p className="text-[11px] text-rose-600 font-medium">{errorMessage}</p>
      )}
    </div>
  );
};
