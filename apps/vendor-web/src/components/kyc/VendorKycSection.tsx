import React, { useEffect, useState } from 'react';
import {
  FileText,
  ExternalLink,
  Download,
  UploadCloud,
  AlertTriangle,
  CheckCircle2,
  Clock,
  History,
  X,
  Eye,
  PlusCircle,
  Loader2,
  Calendar,
} from 'lucide-react';
import {
  detectKycDocumentSignature,
  MAX_KYC_DOC_SIZE_BYTES,
  validateKycDocumentMetadata,
} from '@buildora/validation';
import { vendorApi } from '../../services/vendorApi';
import { Badge, Button } from '../common';
import { toast } from '../../store/useToastStore';

interface VendorKycSectionProps {
  documents: any[];
  requests?: any[];
  kycSummary?: any;
  onRefresh: () => Promise<void> | void;
  compact?: boolean;
}

function formatDateTimeShort(iso?: string): string {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleString('en-IN', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

function getKycBadgeProps(rawStatus?: string): {
  label: string;
  variant: 'success' | 'warning' | 'danger' | 'info' | 'neutral';
} {
  const s = String(rawStatus || 'PENDING').toUpperCase();
  if (s === 'VERIFIED' || s === 'APPROVED') return { label: 'VERIFIED', variant: 'success' };
  if (s === 'REJECTED') return { label: 'REJECTED', variant: 'danger' };
  if (s === 'RESUBMISSION_REQUIRED') return { label: 'RESUBMISSION REQUIRED', variant: 'danger' };
  if (s === 'UNDER_REVIEW') return { label: 'UNDER REVIEW', variant: 'info' };
  if (s === 'RESUBMITTED') return { label: 'SUBMITTED (v2+)', variant: 'info' };
  if (s === 'SUBMITTED' || s === 'PENDING') return { label: 'SUBMITTED', variant: 'warning' };
  if (s === 'NOT_UPLOADED' || s === 'ACTION_REQUIRED') {
    return { label: 'NOT UPLOADED', variant: 'danger' };
  }
  return { label: s.replace(/_/g, ' '), variant: 'neutral' };
}

function needsIdNumberByType(docType?: string): boolean {
  return ['PAN_CARD', 'AADHAAR_CARD', 'AUTHORIZED_ID', 'GST_CERTIFICATE', 'CANCELLED_CHEQUE'].includes(
    String(docType || '').toUpperCase()
  );
}

export const VendorKycSection: React.FC<VendorKycSectionProps> = ({
  documents = [],
  requests = [],
  kycSummary,
  onRefresh,
  compact = false,
}) => {
  // Active upload / replacement dialog state
  const [uploadTarget, setUploadTarget] = useState<{
    mode: 'REPLACE_DOC' | 'ADDITIONAL_REQUEST';
    doc?: any;
    request?: any;
    title: string;
    type: string;
    docNumberRequired: boolean;
    docNumberOptional: boolean;
    currentMaskedId?: string;
    rejectionReason?: string;
    instructions?: string;
  } | null>(null);

  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [docNumberInput, setDocNumberInput] = useState('');
  const [fileError, setFileError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  // Expanded history toggle per document id
  const [expandedHistoryIds, setExpandedHistoryIds] = useState<Record<string, boolean>>({});
  const [openingDocKey, setOpeningDocKey] = useState<string | null>(null);
  const [viewerDoc, setViewerDoc] = useState<{
    id: string;
    title: string;
    fileName: string;
    mimeType: string;
    url: string;
  } | null>(null);

  useEffect(() => {
    return () => {
      if (previewUrl) URL.revokeObjectURL(previewUrl);
    };
  }, [previewUrl]);

  useEffect(() => {
    return () => {
      if (viewerDoc?.url) URL.revokeObjectURL(viewerDoc.url);
    };
  }, [viewerDoc]);

  const openReplaceModal = (doc: any) => {
    if (previewUrl) URL.revokeObjectURL(previewUrl);
    setSelectedFile(null);
    setPreviewUrl(null);
    setDocNumberInput('');
    setFileError(null);
    setUploadTarget({
      mode: doc.requestId ? 'ADDITIONAL_REQUEST' : 'REPLACE_DOC',
      doc,
      title: doc.title || doc.name || doc.type,
      type: doc.type || 'OTHER',
      docNumberRequired: false,
      docNumberOptional: needsIdNumberByType(doc.type) || Boolean(doc.identificationNumberMasked),
      currentMaskedId: doc.identificationNumberMasked,
      rejectionReason: doc.rejectionReason,
      instructions: doc.additionalInstructions,
    });
  };

  const openAdditionalUploadModal = (req: any) => {
    if (previewUrl) URL.revokeObjectURL(previewUrl);
    setSelectedFile(null);
    setPreviewUrl(null);
    setDocNumberInput('');
    setFileError(null);
    const linkedDoc = req.document || documents.find((d: any) => d.id === req.latestDocumentId || d.requestId === req.id);
    setUploadTarget({
      mode: 'ADDITIONAL_REQUEST',
      request: req,
      doc: linkedDoc,
      title: req.documentName,
      type: 'OTHER',
      docNumberRequired: Boolean(req.documentNumberRequired) && !linkedDoc?.identificationNumberMasked,
      docNumberOptional: Boolean(req.documentNumberRequired),
      currentMaskedId: linkedDoc?.identificationNumberMasked,
      rejectionReason: linkedDoc?.rejectionReason || req.rejectionReason,
      instructions: linkedDoc?.additionalInstructions || req.instructions,
    });
  };

  const closeUploadModal = () => {
    if (submitting) return;
    if (previewUrl) URL.revokeObjectURL(previewUrl);
    setPreviewUrl(null);
    setSelectedFile(null);
    setFileError(null);
    setUploadTarget(null);
  };

  const handleFilePicked = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setFileError(null);

    const metaCheck = validateKycDocumentMetadata(file.type, file.size, file.name);
    if (!metaCheck.isValid) {
      setFileError(metaCheck.error || 'Unsupported file type or file size exceeds 5 MB.');
      e.target.value = '';
      return;
    }

    if (file.size > MAX_KYC_DOC_SIZE_BYTES) {
      setFileError('KYC document file size must not exceed 5 MB.');
      e.target.value = '';
      return;
    }

    try {
      const headerSlice = await file.slice(0, 16).arrayBuffer();
      const detected = detectKycDocumentSignature(new Uint8Array(headerSlice));
      if (!detected) {
        setFileError('Invalid file content. Please attach a genuine PDF, JPG, JPEG, PNG, or WEBP file.');
        e.target.value = '';
        return;
      }
    } catch {
      // Proceed to server-side magic byte verification if browser slice unavailable
    }

    if (previewUrl) URL.revokeObjectURL(previewUrl);
    setSelectedFile(file);
    setPreviewUrl(URL.createObjectURL(file));
  };

  const handleSubmitUpload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!uploadTarget || !selectedFile || submitting) return;
    setFileError(null);

    if (uploadTarget.docNumberRequired && !docNumberInput.trim()) {
      setFileError(`Please enter the document number for "${uploadTarget.title}".`);
      return;
    }

    setSubmitting(true);
    try {
      await vendorApi.replaceKycDocumentFile(
        selectedFile,
        uploadTarget.type,
        uploadTarget.title,
        docNumberInput.trim() || undefined,
        {
          ...(uploadTarget.doc?.id ? { docId: uploadTarget.doc.id } : {}),
          ...(uploadTarget.request?.id || uploadTarget.doc?.requestId
            ? { requestId: uploadTarget.request?.id || uploadTarget.doc?.requestId }
            : {}),
        }
      );
      toast.success(`"${uploadTarget.title}" submitted for Admin verification.`);
      closeUploadModal();
      await onRefresh();
    } catch (err: any) {
      const msg = err?.message || 'Document upload failed.';
      setFileError(msg);
      toast.error(msg);
    } finally {
      setSubmitting(false);
    }
  };

  const closeViewerModal = () => {
    setViewerDoc((prev) => {
      if (prev?.url) URL.revokeObjectURL(prev.url);
      return null;
    });
  };

  const handleViewOrDownloadDoc = async (
    docId: string,
    download = false,
    fileName?: string,
    meta?: { title?: string; mimeType?: string }
  ) => {
    const actionKey = `${docId}:${download ? 'dl' : 'view'}`;
    if (openingDocKey === actionKey) return;
    setOpeningDocKey(actionKey);
    try {
      const blob = await vendorApi.fetchOwnKycDocumentBlob(docId, download);
      if (!blob || blob.size === 0) {
        throw new Error('The requested document file is empty or unavailable.');
      }
      const url = URL.createObjectURL(blob);
      const resolvedFileName = fileName || 'kyc-document';
      const resolvedMime =
        blob.type && blob.type !== 'application/octet-stream'
          ? blob.type
          : meta?.mimeType ||
            (resolvedFileName.toLowerCase().endsWith('.pdf') ? 'application/pdf' : 'image/jpeg');

      if (download) {
        const a = document.createElement('a');
        a.href = url;
        a.download = resolvedFileName;
        document.body.appendChild(a);
        a.click();
        a.remove();
        setTimeout(() => URL.revokeObjectURL(url), 5000);
      } else {
        setViewerDoc((prev) => {
          if (prev?.url) URL.revokeObjectURL(prev.url);
          return {
            id: docId,
            title: meta?.title || resolvedFileName,
            fileName: resolvedFileName,
            mimeType: resolvedMime,
            url,
          };
        });
      }
    } catch (err: any) {
      toast.error(err?.message || 'Unable to access KYC document.');
    } finally {
      setOpeningDocKey((cur) => (cur === actionKey ? null : cur));
    }
  };

  const activeRequests = requests.filter(
    (r: any) =>
      !r?.isCancelled &&
      !['CANCELLED', 'WITHDRAWN'].includes(String(r?.status || '').toUpperCase())
  );
  const coreDocs = documents.filter((d: any) => !d.isAdditionalDocument && !d.requestId);
  const verifiedCount = kycSummary?.verifiedCount ?? coreDocs.filter((d) => String(d.verificationStatus).toUpperCase() === 'VERIFIED').length;
  const totalRequired = kycSummary?.totalApplicable ?? kycSummary?.totalRequired ?? coreDocs.length;
  const rejectedCount =
    kycSummary?.rejectedCount ??
    documents.filter(
      (d) => !d.isRequestCancelled && String(d.verificationStatus).toUpperCase() === 'REJECTED'
    ).length;
  const missingRequestsCount = activeRequests.filter((r) => r.status === 'NOT_UPLOADED').length;

  const renderVersionHistory = (doc: any) => {
    const prevVersions: any[] = Array.isArray(doc?.previousVersions) ? doc.previousVersions : [];
    const auditHistory: any[] = Array.isArray(doc?.auditHistory) ? doc.auditHistory : [];
    if (prevVersions.length === 0 && auditHistory.length === 0) return null;

    const isExpanded = Boolean(expandedHistoryIds[doc.id]);
    return (
      <div className="pt-2 border-t border-dashed border-[#E7E5E4]">
        <button
          type="button"
          onClick={() =>
            setExpandedHistoryIds((prev) => ({ ...prev, [doc.id]: !prev[doc.id] }))
          }
          className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-[#5E5946] hover:text-[#943D24] cursor-pointer"
        >
          <History className="w-3.5 h-3.5" />
          <span>
            {isExpanded ? 'Hide' : 'View'} Version &amp; Verification History (v{doc.version || 1}
            {prevVersions.length > 0 ? ` • ${prevVersions.length} archived` : ''})
          </span>
        </button>

        {isExpanded && (
          <div className="mt-2 space-y-1.5 bg-[#F8F7F5] rounded-lg p-2.5 border border-[#E7E5E4]">
            {prevVersions.length > 0 && (
              <div className="space-y-1">
                <p className="text-[10px] font-bold uppercase tracking-wider text-[#78716C]">
                  Previous Document Versions
                </p>
                {prevVersions.map((pv: any) => (
                  <div
                    key={pv.id}
                    className="flex flex-wrap items-center justify-between gap-2 text-[11px] bg-white px-2.5 py-1.5 rounded border border-[#E7E5E4]"
                  >
                    <div className="min-w-0 flex-1">
                      <span className="font-mono font-semibold text-[#292524]">
                        v{pv.version || 1}
                      </span>{' '}
                      <span className="text-[#292524]">{pv.fileName}</span>
                      <span className="text-[#78716C]">
                        {' '}
                        • Uploaded {formatDateTimeShort(pv.uploadedAt)}
                      </span>
                      {pv.rejectionReason && (
                        <p className="text-rose-700 text-[10px] mt-0.5">
                          Rejected: {pv.rejectionReason}
                        </p>
                      )}
                    </div>
                    <div className="flex items-center gap-2 shrink-0">
                      <Badge variant={getKycBadgeProps(pv.verificationStatus).variant} size="sm">
                        {getKycBadgeProps(pv.verificationStatus).label}
                      </Badge>
                      <button
                        type="button"
                        onClick={() =>
                          handleViewOrDownloadDoc(pv.id, false, pv.fileName, {
                            title: `${doc.title || doc.name || doc.type} (v${pv.version || 1})`,
                            mimeType: pv.mimeType,
                          })
                        }
                        disabled={openingDocKey === `${pv.id}:view`}
                        className="text-[11px] font-semibold text-[#943D24] hover:underline cursor-pointer disabled:opacity-60"
                      >
                        {openingDocKey === `${pv.id}:view` ? 'Opening...' : 'View'}
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            )}

            {auditHistory.length > 0 && (
              <div className="space-y-1 pt-1">
                <p className="text-[10px] font-bold uppercase tracking-wider text-[#78716C]">
                  Activity Timeline
                </p>
                {auditHistory.map((h: any, idx: number) => (
                  <div
                    key={h.id || idx}
                    className="flex flex-wrap items-center justify-between gap-2 text-[11px] text-[#57534E]"
                  >
                    <span>
                      <strong className="text-[#292524]">
                        {h.version ? `v${h.version} ` : ''}
                        {String(h.action || '').replace(/_/g, ' ')}
                      </strong>
                      {h.notes ? ` — ${h.notes}` : ''}
                    </span>
                    <span className="text-[10px] text-[#78716C]">
                      {formatDateTimeShort(h.timestamp)}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
      </div>
    );
  };

  return (
    <div className="space-y-5">
      {/* Overall KYC Progress Summary */}
      <div className="flex flex-wrap items-center justify-between gap-2 p-3 rounded-xl bg-[#F8F7F5] border border-[#E7E5E4]">
        <div className="flex items-center gap-2 text-xs">
          {kycSummary?.isFullyVerified ? (
            <CheckCircle2 className="w-4 h-4 text-emerald-600 shrink-0" />
          ) : rejectedCount > 0 || missingRequestsCount > 0 ? (
            <AlertTriangle className="w-4 h-4 text-rose-600 shrink-0" />
          ) : (
            <Clock className="w-4 h-4 text-amber-600 shrink-0" />
          )}
          <span className="font-semibold text-[#292524]">
            Overall KYC Progress: {verifiedCount}/{totalRequired} Mandatory Verified
          </span>
          {rejectedCount > 0 && (
            <span className="px-2 py-0.5 rounded-full bg-rose-100 text-rose-800 text-[10px] font-bold">
              {rejectedCount} Rejected – Action Required
            </span>
          )}
          {missingRequestsCount > 0 && (
            <span className="px-2 py-0.5 rounded-full bg-amber-100 text-amber-900 text-[10px] font-bold">
              {missingRequestsCount} Requested Document Pending
            </span>
          )}
        </div>
        {typeof kycSummary?.optionalRequestedCount === 'number' &&
          kycSummary.optionalRequestedCount > 0 && (
            <span className="text-[11px] text-[#78716C]">
              +{kycSummary.optionalRequestedCount} optional requested document(s)
            </span>
          )}
      </div>

      {/* Section 1: Original / Core KYC Documents */}
      <div className="space-y-2">
        <div className="flex items-center justify-between">
          <h4 className="text-xs font-bold uppercase tracking-wider text-[#78716C]">
            Submitted Registration &amp; Compliance Documents
          </h4>
        </div>

        {coreDocs.length === 0 ? (
          <div className="p-4 rounded-xl border border-dashed border-[#E7E5E4] bg-[#F8F7F5] text-xs text-[#78716C] text-center">
            No KYC documents uploaded yet.
          </div>
        ) : (
          <div className="space-y-2.5">
            {coreDocs.map((doc: any, idx: number) => {
              const rawStatus = String(doc.verificationStatus || doc.status || 'PENDING').toUpperCase();
              const dispStatus = doc.displayStatus || rawStatus;
              const isRejected = rawStatus === 'REJECTED' || rawStatus === 'RESUBMISSION_REQUIRED';
              const badge = getKycBadgeProps(isRejected ? rawStatus : dispStatus);

              return (
                <div
                  key={doc.id || idx}
                  className={`p-3.5 rounded-xl border text-xs space-y-2.5 transition-colors ${
                    isRejected
                      ? 'border-rose-300 bg-rose-50/40'
                      : 'border-[#E7E5E4] bg-white'
                  }`}
                >
                  {isRejected && (
                    <div className="p-2.5 rounded-lg bg-rose-100/80 border border-rose-300 text-rose-900 space-y-1">
                      <div className="flex items-center justify-between gap-2 flex-wrap">
                        <span className="font-bold flex items-center gap-1.5 text-xs">
                          <AlertTriangle className="w-4 h-4 text-rose-700 shrink-0" />
                          Document Rejected – Action Required
                        </span>
                        {doc.rejectedAt || doc.reviewedAt ? (
                          <span className="text-[11px] text-rose-800">
                            Rejected on {formatDateTimeShort(doc.rejectedAt || doc.reviewedAt)}
                          </span>
                        ) : null}
                      </div>
                      {doc.rejectionReason && (
                        <p className="text-[11px]">
                          <strong>Rejection Reason:</strong> {doc.rejectionReason}
                        </p>
                      )}
                      {doc.additionalInstructions && (
                        <p className="text-[11px]">
                          <strong>Admin Instructions:</strong> {doc.additionalInstructions}
                        </p>
                      )}
                    </div>
                  )}

                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="flex items-start gap-2.5 min-w-0 flex-1">
                      <FileText className="w-4 h-4 text-[#943D24] shrink-0 mt-0.5" />
                      <div className="min-w-0 space-y-0.5">
                        <p className="font-semibold text-[#292524]">
                          {doc.title || doc.name || doc.type}{' '}
                          <span className="text-[10px] font-mono text-[#78716C]">
                            v{doc.version || 1}
                          </span>
                        </p>
                        <p className="text-[11px] text-[#57534E] truncate">
                          File: <span className="font-medium text-[#292524]">{doc.fileName}</span>
                          {doc.fileSize
                            ? ` • ${Math.max(1, Math.round(doc.fileSize / 1024))} KB`
                            : ''}
                          {doc.identificationNumberMasked
                            ? ` • ID: ${doc.identificationNumberMasked}`
                            : ''}
                        </p>
                        <p className="text-[11px] text-[#78716C]">
                          Uploaded: {formatDateTimeShort(doc.uploadedAt)}
                          {doc.reviewedAt ? ` • Reviewed: ${formatDateTimeShort(doc.reviewedAt)}` : ''}
                        </p>
                      </div>
                    </div>

                    <div className="flex flex-wrap items-center gap-2 shrink-0">
                      <Badge variant={badge.variant} size="sm">
                        {badge.label}
                      </Badge>
                      <button
                        type="button"
                        onClick={() =>
                          handleViewOrDownloadDoc(doc.id, false, doc.fileName, {
                            title: doc.title || doc.name || doc.type,
                            mimeType: doc.mimeType,
                          })
                        }
                        disabled={openingDocKey === `${doc.id}:view`}
                        className="inline-flex items-center gap-1 px-2 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#943D24] hover:bg-[#F8F7F5] cursor-pointer disabled:opacity-60"
                      >
                        {openingDocKey === `${doc.id}:view` ? (
                          <Loader2 className="w-3 h-3 animate-spin" />
                        ) : (
                          <Eye className="w-3 h-3" />
                        )}{' '}
                        View
                      </button>
                      {!compact && (
                        <button
                          type="button"
                          onClick={() =>
                            handleViewOrDownloadDoc(doc.id, true, doc.fileName, {
                              title: doc.title || doc.name || doc.type,
                              mimeType: doc.mimeType,
                            })
                          }
                          disabled={openingDocKey === `${doc.id}:dl`}
                          className="inline-flex items-center gap-1 px-2 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#57534E] hover:bg-[#F8F7F5] cursor-pointer disabled:opacity-60"
                        >
                          {openingDocKey === `${doc.id}:dl` ? (
                            <Loader2 className="w-3 h-3 animate-spin" />
                          ) : (
                            <Download className="w-3 h-3" />
                          )}{' '}
                          Download
                        </button>
                      )}
                      {isRejected ? (
                        <button
                          type="button"
                          onClick={() => openReplaceModal(doc)}
                          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-[#943D24] text-white text-[11px] font-bold hover:bg-[#7D331E] cursor-pointer shadow-xs"
                        >
                          <UploadCloud className="w-3.5 h-3.5" /> Upload New Document
                        </button>
                      ) : rawStatus !== 'VERIFIED' ? (
                        <button
                          type="button"
                          onClick={() => openReplaceModal(doc)}
                          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#5E5946] hover:text-[#943D24] cursor-pointer"
                        >
                          Replace
                        </button>
                      ) : null}
                    </div>
                  </div>

                  {!compact && renderVersionHistory(doc)}
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Section 2: Dynamic Additional Documents Requested by Admin */}
      {activeRequests.length > 0 && (
        <div className="space-y-2.5 pt-2 border-t border-[#E7E5E4]">
          <div className="flex items-center justify-between">
            <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24] flex items-center gap-1.5">
              <PlusCircle className="w-3.5 h-3.5" />
              Additional Documents Requested by Admin ({activeRequests.length})
            </h4>
          </div>

          <div className="space-y-2.5">
            {activeRequests.map((req: any) => {
              const linkedDoc =
                req.document ||
                documents.find((d: any) => d.id === req.latestDocumentId || d.requestId === req.id);
              const rawStatus = String(
                linkedDoc?.verificationStatus || req.status || 'NOT_UPLOADED'
              ).toUpperCase();
              const isNotUploaded = rawStatus === 'NOT_UPLOADED' || !linkedDoc;
              const isRejected = rawStatus === 'REJECTED' || rawStatus === 'RESUBMISSION_REQUIRED';
              const badge = getKycBadgeProps(
                isNotUploaded
                  ? 'NOT_UPLOADED'
                  : isRejected
                    ? rawStatus
                    : linkedDoc?.displayStatus || rawStatus
              );

              return (
                <div
                  key={req.id}
                  className={`p-3.5 rounded-xl border text-xs space-y-2.5 ${
                    isRejected
                      ? 'border-rose-300 bg-rose-50/40'
                      : isNotUploaded
                        ? 'border-amber-300 bg-amber-50/40'
                        : 'border-[#E7E5E4] bg-white'
                  }`}
                >
                  {isRejected && (
                    <div className="p-2.5 rounded-lg bg-rose-100/80 border border-rose-300 text-rose-900 space-y-1">
                      <div className="flex items-center justify-between gap-2 flex-wrap">
                        <span className="font-bold flex items-center gap-1.5">
                          <AlertTriangle className="w-4 h-4 text-rose-700 shrink-0" />
                          Document Rejected – Action Required
                        </span>
                        {(linkedDoc?.rejectedAt || linkedDoc?.reviewedAt || req.reviewedAt) && (
                          <span className="text-[11px] text-rose-800">
                            Rejected on{' '}
                            {formatDateTimeShort(
                              linkedDoc?.rejectedAt || linkedDoc?.reviewedAt || req.reviewedAt
                            )}
                          </span>
                        )}
                      </div>
                      {(linkedDoc?.rejectionReason || req.rejectionReason) && (
                        <p className="text-[11px]">
                          <strong>Rejection Reason:</strong>{' '}
                          {linkedDoc?.rejectionReason || req.rejectionReason}
                        </p>
                      )}
                      {(linkedDoc?.additionalInstructions || req.additionalInstructions) && (
                        <p className="text-[11px]">
                          <strong>Admin Instructions:</strong>{' '}
                          {linkedDoc?.additionalInstructions || req.additionalInstructions}
                        </p>
                      )}
                    </div>
                  )}

                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="space-y-1 min-w-0 flex-1">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-bold text-[#292524]">{req.documentName}</span>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[10px] font-bold border ${
                            req.isMandatory !== false
                              ? 'bg-amber-100 text-amber-900 border-amber-300'
                              : 'bg-slate-100 text-slate-700 border-slate-200'
                          }`}
                        >
                          {req.isMandatory !== false ? 'Mandatory' : 'Optional'}
                        </span>
                        {req.documentNumberRequired && (
                          <span className="px-2 py-0.5 rounded-full text-[10px] font-semibold bg-blue-50 text-blue-800 border border-blue-200">
                            Doc Number Required
                          </span>
                        )}
                        {linkedDoc?.version && (
                          <span className="text-[10px] font-mono text-[#78716C]">
                            v{linkedDoc.version}
                          </span>
                        )}
                      </div>

                      {req.description && (
                        <p className="text-[11px] text-[#57534E]">{req.description}</p>
                      )}
                      {req.reasonForRequest && (
                        <p className="text-[11px] text-[#57534E]">
                          <strong>Reason for Request:</strong> {req.reasonForRequest}
                        </p>
                      )}
                      {req.instructions && (
                        <p className="text-[11px] text-[#92400E] bg-[#FFFBEB] border border-[#FDE68A] rounded-lg px-2.5 py-1.5">
                          <strong>Admin Instructions:</strong> {req.instructions}
                        </p>
                      )}

                      <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-[#78716C]">
                        <span>Requested: {formatDateTimeShort(req.requestedAt)}</span>
                        {req.dueDate && (
                          <span className="inline-flex items-center gap-1 font-semibold text-amber-900">
                            <Calendar className="w-3 h-3" /> Due: {req.dueDate}
                          </span>
                        )}
                      </div>

                      {linkedDoc && (
                        <div className="text-[11px] text-[#57534E] pt-0.5">
                          Submitted File:{' '}
                          <span className="font-medium text-[#292524]">{linkedDoc.fileName}</span>
                          {linkedDoc.identificationNumberMasked
                            ? ` • ID: ${linkedDoc.identificationNumberMasked}`
                            : ''}
                          {' • '}Uploaded: {formatDateTimeShort(linkedDoc.uploadedAt)}
                          {linkedDoc.reviewedAt
                            ? ` • Reviewed: ${formatDateTimeShort(linkedDoc.reviewedAt)}`
                            : ''}
                        </div>
                      )}
                    </div>

                    <div className="flex flex-wrap items-center gap-2 shrink-0">
                      <Badge variant={badge.variant} size="sm">
                        {isNotUploaded ? 'ACTION REQUIRED' : badge.label}
                      </Badge>
                      {linkedDoc && (
                        <>
                          <button
                            type="button"
                            onClick={() =>
                              handleViewOrDownloadDoc(linkedDoc.id, false, linkedDoc.fileName, {
                                title: req.documentName || linkedDoc.title || linkedDoc.fileName,
                                mimeType: linkedDoc.mimeType,
                              })
                            }
                            disabled={openingDocKey === `${linkedDoc.id}:view`}
                            className="inline-flex items-center gap-1 px-2 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#943D24] hover:bg-[#F8F7F5] cursor-pointer disabled:opacity-60"
                          >
                            {openingDocKey === `${linkedDoc.id}:view` ? (
                              <Loader2 className="w-3 h-3 animate-spin" />
                            ) : (
                              <Eye className="w-3 h-3" />
                            )}{' '}
                            View
                          </button>
                          {!compact && (
                            <button
                              type="button"
                              onClick={() =>
                                handleViewOrDownloadDoc(linkedDoc.id, true, linkedDoc.fileName, {
                                  title: req.documentName || linkedDoc.title || linkedDoc.fileName,
                                  mimeType: linkedDoc.mimeType,
                                })
                              }
                              disabled={openingDocKey === `${linkedDoc.id}:dl`}
                              className="inline-flex items-center gap-1 px-2 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#57534E] hover:bg-[#F8F7F5] cursor-pointer disabled:opacity-60"
                            >
                              {openingDocKey === `${linkedDoc.id}:dl` ? (
                                <Loader2 className="w-3 h-3 animate-spin" />
                              ) : (
                                <Download className="w-3 h-3" />
                              )}{' '}
                              Download
                            </button>
                          )}
                        </>
                      )}
                      {isNotUploaded || isRejected ? (
                        <button
                          type="button"
                          onClick={() => openAdditionalUploadModal(req)}
                          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-[#943D24] text-white text-[11px] font-bold hover:bg-[#7D331E] cursor-pointer shadow-xs"
                        >
                          <UploadCloud className="w-3.5 h-3.5" />{' '}
                          {isRejected ? 'Upload New Document' : 'Upload Document'}
                        </button>
                      ) : rawStatus !== 'VERIFIED' ? (
                        <button
                          type="button"
                          onClick={() => openAdditionalUploadModal(req)}
                          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#5E5946] hover:text-[#943D24] cursor-pointer"
                        >
                          Replace
                        </button>
                      ) : null}
                    </div>
                  </div>

                  {!compact && linkedDoc && renderVersionHistory(linkedDoc)}
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* Upload / Replacement Modal (with validation, doc number capture, and live file preview) */}
      {uploadTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-5 bg-black/55 backdrop-blur-[1px]">
          <div className="bg-white border border-[#E7E5E4] rounded-2xl w-full max-w-xl max-h-[90dvh] flex flex-col shadow-2xl overflow-hidden">
            <div className="px-4 sm:px-5 py-3.5 bg-[#F8F7F5] border-b border-[#E7E5E4] flex items-center justify-between gap-3">
              <div>
                <h3 className="text-sm font-bold text-[#292524]">
                  {uploadTarget.doc
                    ? `Upload Replacement Document: ${uploadTarget.title}`
                    : `Upload Requested Document: ${uploadTarget.title}`}
                </h3>
                <p className="text-[11px] text-[#78716C]">
                  Accepted formats: PDF, JPG, JPEG, PNG, or WEBP (max 5 MB)
                </p>
              </div>
              <button
                type="button"
                onClick={closeUploadModal}
                className="p-1.5 rounded-lg text-[#78716C] hover:text-[#292524] hover:bg-[#E7E5E4]/60 cursor-pointer"
                aria-label="Close upload dialog"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <form onSubmit={handleSubmitUpload} className="p-4 sm:p-5 space-y-4 overflow-y-auto text-xs">
              {(uploadTarget.rejectionReason || uploadTarget.instructions) && (
                <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 space-y-1">
                  {uploadTarget.rejectionReason && (
                    <p>
                      <strong>Rejection Reason:</strong> {uploadTarget.rejectionReason}
                    </p>
                  )}
                  {uploadTarget.instructions && (
                    <p>
                      <strong>Admin Instructions:</strong> {uploadTarget.instructions}
                    </p>
                  )}
                  {uploadTarget.doc?.fileName && (
                    <p className="text-[11px] text-rose-700">
                      Previous File: {uploadTarget.doc.fileName} (v{uploadTarget.doc.version || 1})
                    </p>
                  )}
                </div>
              )}

              {(uploadTarget.docNumberRequired || uploadTarget.docNumberOptional) && (
                <div>
                  <label className="block text-xs font-semibold text-[#292524] mb-1">
                    Document Number{' '}
                    {uploadTarget.docNumberRequired ? (
                      <span className="text-rose-600">*</span>
                    ) : (
                      <span className="text-[#78716C] font-normal">(Optional if unchanged)</span>
                    )}
                  </label>
                  <input
                    type="text"
                    required={uploadTarget.docNumberRequired}
                    value={docNumberInput}
                    onChange={(e) => setDocNumberInput(e.target.value)}
                    placeholder={
                      uploadTarget.currentMaskedId
                        ? `Current on file: ${uploadTarget.currentMaskedId} — enter updated number if corrected`
                        : 'Enter document / certificate number'
                    }
                    className="w-full px-3 py-2 text-xs border border-[#E7E5E4] rounded-lg focus:outline-none focus:border-[#943D24]"
                  />
                </div>
              )}

              <div>
                <label className="block text-xs font-semibold text-[#292524] mb-1.5">
                  Select File <span className="text-rose-600">*</span>
                </label>
                <label className="flex flex-col items-center justify-center p-4 border-2 border-dashed border-[#D6D3D1] hover:border-[#943D24] rounded-xl bg-[#F8F7F5] cursor-pointer transition-colors">
                  <UploadCloud className="w-6 h-6 text-[#943D24] mb-1" />
                  <span className="font-semibold text-[#292524]">
                    {selectedFile ? selectedFile.name : 'Click to choose PDF, JPG, JPEG, PNG, or WEBP'}
                  </span>
                  {selectedFile ? (
                    <span className="text-[11px] text-[#78716C] mt-0.5">
                      {(selectedFile.size / 1024).toFixed(1)} KB • Ready to preview &amp; submit
                    </span>
                  ) : (
                    <span className="text-[11px] text-[#78716C] mt-0.5">Maximum file size: 5 MB</span>
                  )}
                  <input
                    type="file"
                    accept=".pdf,.jpg,.jpeg,.png,.webp,application/pdf,image/jpeg,image/png,image/webp"
                    onChange={handleFilePicked}
                    className="hidden"
                  />
                </label>
              </div>

              {previewUrl && selectedFile && (
                <div className="border border-[#E7E5E4] rounded-xl overflow-hidden bg-[#F8F7F5]">
                  <div className="px-3 py-1.5 border-b border-[#E7E5E4] flex items-center justify-between text-[11px] font-semibold text-[#57534E]">
                    <span>Document Preview</span>
                    <span>{selectedFile.type}</span>
                  </div>
                  {selectedFile.type === 'application/pdf' ? (
                    <iframe
                      title="Selected KYC PDF Preview"
                      src={previewUrl}
                      className="w-full h-56 bg-white"
                    />
                  ) : (
                    <div className="p-2 flex items-center justify-center max-h-56 overflow-auto bg-white">
                      <img
                        src={previewUrl}
                        alt={selectedFile.name}
                        className="max-h-52 object-contain rounded"
                      />
                    </div>
                  )}
                </div>
              )}

              {fileError && (
                <div className="p-2.5 rounded-lg bg-rose-50 border border-rose-200 text-rose-700 font-medium text-[11px]">
                  {fileError}
                </div>
              )}

              <div className="flex items-center justify-end gap-2 pt-2 border-t border-[#E7E5E4]">
                <Button type="button" variant="secondary" size="sm" onClick={closeUploadModal}>
                  Cancel
                </Button>
                <Button
                  type="submit"
                  variant="primary"
                  size="sm"
                  disabled={!selectedFile || submitting}
                  isLoading={submitting}
                  leftIcon={submitting ? <Loader2 className="w-3.5 h-3.5 animate-spin" /> : <UploadCloud className="w-3.5 h-3.5" />}
                >
                  Submit for Verification
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Authenticated Document Preview Modal (PDF & Images) */}
      {viewerDoc && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-2.5 sm:p-5 bg-black/60 backdrop-blur-[1px]"
          onClick={closeViewerModal}
        >
          <div
            className="bg-white border border-[#E7E5E4] rounded-2xl w-full max-w-3xl max-h-[92dvh] flex flex-col shadow-2xl overflow-hidden"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="px-4 py-3 bg-[#F8F7F5] border-b border-[#E7E5E4] flex items-center justify-between gap-3">
              <div className="min-w-0">
                <h3 className="text-sm font-bold text-[#292524] truncate">{viewerDoc.title}</h3>
                <p className="text-[11px] text-[#78716C] truncate">
                  {viewerDoc.fileName} • {viewerDoc.mimeType}
                </p>
              </div>
              <div className="flex items-center gap-2 shrink-0">
                <a
                  href={viewerDoc.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg border border-[#E7E5E4] bg-white text-[11px] font-semibold text-[#57534E] hover:bg-[#F8F7F5]"
                >
                  <ExternalLink className="w-3 h-3" /> New Tab
                </a>
                <a
                  href={viewerDoc.url}
                  download={viewerDoc.fileName}
                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-[#943D24] text-white text-[11px] font-semibold hover:bg-[#7D331E]"
                >
                  <Download className="w-3 h-3" /> Download
                </a>
                <button
                  type="button"
                  onClick={closeViewerModal}
                  className="p-1.5 rounded-lg text-[#78716C] hover:text-[#292524] hover:bg-[#E7E5E4]/60 cursor-pointer"
                  aria-label="Close document viewer"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>
            </div>
            <div className="flex-1 min-h-[300px] bg-[#F8F7F5] flex items-center justify-center p-3 sm:p-4 overflow-auto">
              {viewerDoc.mimeType === 'application/pdf' ||
              viewerDoc.fileName.toLowerCase().endsWith('.pdf') ? (
                <iframe
                  src={viewerDoc.url}
                  title={viewerDoc.fileName}
                  className="w-full h-[68dvh] rounded-lg border border-[#E7E5E4] bg-white"
                />
              ) : (
                <img
                  src={viewerDoc.url}
                  alt={viewerDoc.fileName}
                  className="max-h-[68dvh] max-w-full object-contain rounded-lg border border-[#E7E5E4] bg-white"
                />
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
