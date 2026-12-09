import React, { useEffect, useState, useCallback } from 'react';
import { useSearchParams } from 'react-router-dom';
import {
  Search,
  CheckCircle2,
  XCircle,
  AlertCircle,
  PauseCircle,
  PlayCircle,
  FileText,
  Store,
  Eye,
  Download,
  History,
  X,
  Users,
  Clock,
  FileCheck2,
  Ban,
  ChevronLeft,
  ChevronRight,
  ShieldCheck,
  Plus,
  Calendar,
} from 'lucide-react';
import { adminApi, formatINR, formatDateTime } from '../services/adminApi';
import { KycDocumentPreviewModal } from '../components/KycDocumentPreviewModal';
import {
  PageHeader,
  Card,
  Badge,
  Button,
  Drawer,
  Modal,
  EmptyState,
  statusBadgeVariant,
  useToastStore,
} from '../components/ui';

function formatUniqueAddressParts(parts: Array<string | undefined | null>): string {
  const seen = new Set<string>();
  const unique: string[] = [];
  for (const raw of parts) {
    for (const seg of String(raw || '').split(',')) {
      const clean = seg.trim().replace(/\s+/g, ' ');
      if (!clean) continue;
      const key = clean.toLowerCase();
      if (seen.has(key)) continue;
      seen.add(key);
      unique.push(clean);
    }
  }
  return unique.join(', ');
}

function formatVendorRegisteredAddress(vendor: any): string {
  if (!vendor) return '—';
  const addr = vendor.address || vendor.businessInfo?.address || {};
  const city = String(addr.city || vendor.city || '').trim();
  const district = String(addr.district || vendor.district || '').trim();
  const state = String(addr.state || vendor.state || '').trim();
  const pincode = String(addr.pincode || vendor.pincode || '').trim();

  const regionSeen = new Set<string>();
  const regionParts: string[] = [];
  for (const part of [city, district, state, pincode]) {
    const clean = String(part || '').trim().replace(/\s+/g, ' ');
    if (!clean) continue;
    const key = clean.toLowerCase();
    if (regionSeen.has(key)) continue;
    regionSeen.add(key);
    regionParts.push(clean);
  }

  const building = String(addr.building || '').trim();
  const area = String(addr.area || '').trim();
  const rawStreet = String(addr.street || '').trim();
  const street = rawStreet && (!area || rawStreet.toLowerCase() !== area.toLowerCase()) ? rawStreet : '';

  const hasStructured = Boolean(building || street || area);
  const sourcePremise = hasStructured
    ? [building, street, area]
    : [String(vendor.fullAddress || '')];

  const premiseSeen = new Set<string>();
  const premiseParts: string[] = [];
  for (const raw of sourcePremise) {
    for (const seg of String(raw || '').split(',')) {
      const clean = seg.trim().replace(/\s+/g, ' ');
      if (!clean) continue;
      const key = clean.toLowerCase();
      if (premiseSeen.has(key) || regionSeen.has(key)) continue;
      premiseSeen.add(key);
      premiseParts.push(clean);
    }
  }

  return [...premiseParts, ...regionParts].join(', ') || '—';
}

const DOC_REJECTION_REASONS = [
  'Document is unclear or blurred.',
  'Document is expired.',
  'Incorrect document uploaded.',
  'Document number does not match registration details.',
  'Document is incomplete.',
  'Other.',
];

const VENDOR_TABS = [
  { id: 'ALL', label: 'All Vendors', countKey: 'ALL' },
  { id: 'SUBMITTED', label: 'New Applications', countKey: 'SUBMITTED' },
  { id: 'PENDING_VERIFICATION', label: 'Pending Approvals', countKey: 'PENDING_VERIFICATION' },
  { id: 'RESUBMISSION_REQUIRED', label: 'Correction Requested', countKey: 'RESUBMISSION_REQUIRED' },
  { id: 'APPROVED', label: 'Approved Vendors', countKey: 'APPROVED' },
  { id: 'REJECTED', label: 'Rejected', countKey: 'REJECTED' },
  { id: 'SUSPENDED', label: 'Suspended', countKey: 'SUSPENDED' },
  { id: 'DRAFT', label: 'Draft / Incomplete', countKey: 'DRAFT' },
];

export const VendorsPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [searchParams] = useSearchParams();
  const initialStatus = searchParams.get('status') || 'ALL';
  const initialVendorId = searchParams.get('vendorId') || '';

  const [statusFilter, setStatusFilter] = useState(initialStatus);
  const [searchInput, setSearchInput] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [sortBy, setSortBy] = useState<'newest' | 'oldest' | 'updated'>('newest');
  const [page, setPage] = useState(1);
  const limit = 10;

  const [vendors, setVendors] = useState<any[]>([]);
  const [summary, setSummary] = useState({
    totalVendors: 0,
    newApplications: 0,
    pendingKyc: 0,
    documentsAwaitingVerification: 0,
    approvedVendors: 0,
    rejectedOrSuspendedVendors: 0,
  });
  const [tabCounts, setTabCounts] = useState<Record<string, number>>({});
  const [meta, setMeta] = useState({ total: 0, page: 1, limit: 10, totalPages: 1 });
  const [loading, setLoading] = useState(true);

  const [detailOpen, setDetailOpen] = useState(false);
  const [selectedDetail, setSelectedDetail] = useState<any>(null);
  const [previewDoc, setPreviewDoc] = useState<any | null>(null);

  const [approveConfirmVendor, setApproveConfirmVendor] = useState<any | null>(null);
  const [approving, setApproving] = useState(false);

  const [actionModal, setActionModal] = useState<{
    type: 'REJECT' | 'CORRECTION' | 'SUSPEND' | 'DOC_REJECT' | 'BANK_REJECT';
    vendor: any;
    doc?: any;
  } | null>(null);
  const [selectedCorrectionDocId, setSelectedCorrectionDocId] = useState('');
  const [selectedRejectionPreset, setSelectedRejectionPreset] = useState('');
  const [reasonText, setReasonText] = useState('');
  const [additionalInstructions, setAdditionalInstructions] = useState('');

  // Dynamic "+ Request Additional Document" modal state
  const [requestDocVendor, setRequestDocVendor] = useState<any | null>(null);
  const [reqDocName, setReqDocName] = useState('');
  const [reqDescription, setReqDescription] = useState('');
  const [reqReason, setReqReason] = useState('');
  const [reqNumRequired, setReqNumRequired] = useState(false);
  const [reqIsMandatory, setReqIsMandatory] = useState(true);
  const [reqInstructions, setReqInstructions] = useState('');
  const [reqDueDate, setReqDueDate] = useState('');
  const [submittingRequest, setSubmittingRequest] = useState(false);

  // Confirm removal/cancellation of Admin-requested additional document
  const [removeDocConfirm, setRemoveDocConfirm] = useState<{
    vendor: any;
    requestId: string;
    documentName: string;
    isMandatory: boolean;
    hasUploadedDoc: boolean;
    docStatus?: string;
  } | null>(null);
  const [removingDocRequest, setRemovingDocRequest] = useState(false);

  // Sync ?status= or ?vendorId= URL parameters
  useEffect(() => {
    const stParam = searchParams.get('status');
    if (stParam && stParam !== statusFilter) {
      setStatusFilter(stParam);
      setPage(1);
    }
  }, [searchParams]);

  // 300ms live debounced search
  useEffect(() => {
    const timer = setTimeout(() => {
      const cleaned = searchInput.trim();
      setDebouncedSearch(cleaned);
      setPage(1);
    }, 300);
    return () => clearTimeout(timer);
  }, [searchInput]);

  const loadVendors = useCallback(async () => {
    setLoading(true);
    try {
      const res = await adminApi.getVendorsDirectory({
        status: statusFilter,
        search: debouncedSearch,
        sort: sortBy,
        page,
        limit,
      });
      setVendors(res?.items || []);
      if (res?.summary) setSummary(res.summary);
      if (res?.tabCounts) setTabCounts(res.tabCounts);
      if (res?.meta) setMeta(res.meta);
    } catch (err: any) {
      pushToast({ title: 'Failed to load vendors', message: err.message, variant: 'error' });
    } finally {
      setLoading(false);
    }
  }, [statusFilter, debouncedSearch, sortBy, page]);

  useEffect(() => {
    void loadVendors();
  }, [loadVendors]);

  useEffect(() => {
    if (initialVendorId) {
      void openVendorDetail(initialVendorId);
    }
  }, [initialVendorId]);

  useEffect(() => {
    const onRealtime = () => {
      void loadVendors();
      if (detailOpen && selectedDetail?.vendor?.id) {
        void openVendorDetail(selectedDetail.vendor.id);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [loadVendors, detailOpen, selectedDetail?.vendor?.id]);

  const openVendorDetail = async (id: string) => {
    try {
      const res = await adminApi.getVendorDetail(id);
      setSelectedDetail(res);
      setDetailOpen(true);
    } catch (err: any) {
      pushToast({ title: 'Error', message: err.message, variant: 'error' });
    }
  };

  const confirmApproveVendor = async () => {
    if (!approveConfirmVendor) return;
    setApproving(true);
    try {
      await adminApi.approveVendor(approveConfirmVendor.id, {
        notes: 'Approved after KYC & Business Profile Review',
      });
      pushToast({
        title: 'Vendor Approved',
        message: `${approveConfirmVendor.businessName} is now active.`,
      });
      const vid = approveConfirmVendor.id;
      setApproveConfirmVendor(null);
      await loadVendors();
      if (detailOpen && selectedDetail?.vendor?.id === vid) {
        await openVendorDetail(vid);
      }
    } catch (err: any) {
      pushToast({ title: 'Approval Blocked', message: err.message, variant: 'error' });
    } finally {
      setApproving(false);
    }
  };

  const handleActivate = async (v: any) => {
    try {
      await adminApi.activateVendor(v.id);
      pushToast({ title: 'Vendor Activated', message: `${v.businessName} re-activated.` });
      await loadVendors();
      if (detailOpen) await openVendorDetail(v.id);
    } catch (err: any) {
      pushToast({ title: 'Action Failed', message: err.message, variant: 'error' });
    }
  };

  const handleVerifyDoc = async (
    vendorId: string,
    docId: string,
    status: 'VERIFIED' | 'REJECTED' | 'UNDER_REVIEW',
    notesOrPayload?: string | { reason?: string; additionalInstructions?: string }
  ) => {
    try {
      await adminApi.verifyVendorDocument(vendorId, docId, status, notesOrPayload);
      pushToast({
        title:
          status === 'UNDER_REVIEW'
            ? 'Document Marked Under Review'
            : `Document ${status === 'VERIFIED' ? 'Verified' : 'Rejected'}`,
      });
      await Promise.all([openVendorDetail(vendorId), loadVendors()]);
      const reasonStr =
        typeof notesOrPayload === 'string' ? notesOrPayload : notesOrPayload?.reason;
      const instrStr =
        typeof notesOrPayload === 'string' ? undefined : notesOrPayload?.additionalInstructions;
      setPreviewDoc((prev: any) =>
        prev && prev.id === docId
          ? {
              ...prev,
              verificationStatus: status,
              status,
              rejectionReason: status === 'REJECTED' ? reasonStr : undefined,
              additionalInstructions: status === 'REJECTED' ? instrStr : undefined,
            }
          : prev
      );
    } catch (err: any) {
      pushToast({ title: 'Failed', message: err.message, variant: 'error' });
    }
  };

  const handleDownloadDoc = async (vendorId: string, doc: any) => {
    try {
      const { blob, fileName } = await adminApi.fetchVendorDocumentBlob(vendorId, doc.id, true);
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = doc.fileName || fileName;
      document.body.appendChild(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
      pushToast({ title: 'Download Started', message: doc.fileName || fileName });
    } catch (err: any) {
      pushToast({ title: 'Download Failed', message: err.message, variant: 'error' });
    }
  };

  const openRejectDocModal = (vendor: any, doc: any) => {
    setSelectedRejectionPreset('');
    setReasonText('');
    setAdditionalInstructions('');
    setActionModal({ type: 'DOC_REJECT', vendor, doc });
  };

  const openRequestDocModal = (vendor: any) => {
    setReqDocName('');
    setReqDescription('');
    setReqReason('');
    setReqNumRequired(false);
    setReqIsMandatory(true);
    setReqInstructions('');
    setReqDueDate('');
    setRequestDocVendor(vendor);
  };

  const submitRequestDocModal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!requestDocVendor || submittingRequest) return;
    if (reqDocName.trim().length < 2) {
      pushToast({
        title: 'Document Name Required',
        message: 'Please enter a valid document name (at least 2 characters).',
        variant: 'error',
      });
      return;
    }
    setSubmittingRequest(true);
    try {
      await adminApi.requestAdditionalKycDocument(requestDocVendor.id, {
        documentName: reqDocName.trim(),
        description: reqDescription.trim() || undefined,
        reasonForRequest: reqReason.trim() || undefined,
        documentNumberRequired: reqNumRequired,
        isMandatory: reqIsMandatory,
        instructions: reqInstructions.trim() || undefined,
        dueDate: reqDueDate.trim() || undefined,
      });
      pushToast({
        title: 'Additional Document Requested',
        message: `"${reqDocName.trim()}" has been requested and synced to the Vendor Portal.`,
      });
      const vid = requestDocVendor.id;
      setRequestDocVendor(null);
      await Promise.all([openVendorDetail(vid), loadVendors()]);
    } catch (err: any) {
      pushToast({ title: 'Request Failed', message: err.message, variant: 'error' });
    } finally {
      setSubmittingRequest(false);
    }
  };

  const handleConfirmRemoveAdditionalDoc = async () => {
    if (!removeDocConfirm || removingDocRequest) return;
    setRemovingDocRequest(true);
    try {
      const { vendor: targetVendor, requestId } = removeDocConfirm;
      await adminApi.removeAdditionalKycRequest(targetVendor.id, requestId);
      setRemoveDocConfirm(null);
      pushToast({
        title: 'Document Request Removed',
        message: 'Additional document request removed successfully.',
      });
      await Promise.all([openVendorDetail(targetVendor.id), loadVendors()]);
    } catch (err: any) {
      pushToast({
        title: 'Removal Failed',
        message: err?.message || 'Unable to remove additional document request.',
        variant: 'error',
      });
    } finally {
      setRemovingDocRequest(false);
    }
  };

  const handleVerifyBank = async (
    vendorId: string,
    status: 'VERIFIED' | 'REJECTED',
    notes?: string
  ) => {
    try {
      await adminApi.verifyVendorBank(vendorId, status, notes);
      pushToast({ title: `Bank Account ${status}` });
      await Promise.all([openVendorDetail(vendorId), loadVendors()]);
    } catch (err: any) {
      pushToast({ title: 'Failed', message: err.message, variant: 'error' });
    }
  };

  const openRejectBankModal = (vendor: any) => {
    setReasonText('');
    setActionModal({ type: 'BANK_REJECT', vendor });
  };

  const openCorrectionModal = (vendor: any) => {
    setReasonText('');
    setSelectedCorrectionDocId('');
    setActionModal({ type: 'CORRECTION', vendor });
  };

  const submitReasonModal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!actionModal) return;
    try {
      if (actionModal.type === 'DOC_REJECT' && actionModal.doc) {
        const finalReason =
          reasonText.trim() ||
          (selectedRejectionPreset && selectedRejectionPreset !== 'Other.' ? selectedRejectionPreset : '');
        if (!finalReason) {
          pushToast({
            title: 'Rejection Reason Required',
            message: 'Please select or enter a clear rejection reason.',
            variant: 'error',
          });
          return;
        }
        await handleVerifyDoc(actionModal.vendor.id, actionModal.doc.id, 'REJECTED', {
          reason: finalReason,
          additionalInstructions: additionalInstructions.trim() || undefined,
        });
        setActionModal(null);
        setSelectedRejectionPreset('');
        setReasonText('');
        setAdditionalInstructions('');
        return;
      }
      if (actionModal.type === 'BANK_REJECT') {
        await handleVerifyBank(actionModal.vendor.id, 'REJECTED', reasonText.trim());
        setActionModal(null);
        setReasonText('');
        return;
      }
      if (actionModal.type === 'REJECT') {
        await adminApi.rejectVendor(actionModal.vendor.id, reasonText.trim());
        pushToast({ title: 'Vendor Rejected' });
      } else if (actionModal.type === 'CORRECTION') {
        await adminApi.requestVendorCorrection(actionModal.vendor.id, {
          reason: reasonText.trim(),
          ...(selectedCorrectionDocId ? { docId: selectedCorrectionDocId } : {}),
        });
        pushToast({ title: 'Correction Requested', variant: 'info' });
      } else if (actionModal.type === 'SUSPEND') {
        await adminApi.suspendVendor(actionModal.vendor.id, reasonText.trim());
        pushToast({ title: 'Vendor Suspended', variant: 'warning' });
      }
      setActionModal(null);
      setReasonText('');
      await loadVendors();
      if (detailOpen) await openVendorDetail(actionModal.vendor.id);
    } catch (err: any) {
      pushToast({ title: 'Error', message: err.message, variant: 'error' });
    }
  };

  const selectTab = (nextStatus: string) => {
    setStatusFilter(nextStatus);
    setPage(1);
  };

  const summaryCards = [
    {
      label: 'Total Vendors',
      value: summary.totalVendors,
      icon: <Users className="w-4 h-4" />,
      tone: 'bg-[#F2F0E8] text-[#25251F]',
      filter: 'ALL',
    },
    {
      label: 'New Applications',
      value: summary.newApplications,
      icon: <Store className="w-4 h-4" />,
      tone: 'bg-[#FFFBEB] text-[#B45309]',
      filter: 'SUBMITTED',
    },
    {
      label: 'Pending KYC',
      value: summary.pendingKyc,
      icon: <Clock className="w-4 h-4" />,
      tone: 'bg-[#FEFCE8] text-[#1A1A19] border border-[#EFD30B]/60',
      filter: 'PENDING_VERIFICATION',
    },
    {
      label: 'Docs Awaiting Review',
      value: summary.documentsAwaitingVerification,
      sublabel: 'pending KYC docs',
      icon: <FileCheck2 className="w-4 h-4" />,
      tone: 'bg-[#F2F0E8] text-[#25251F]',
      filter: 'PENDING_VERIFICATION',
    },
    {
      label: 'Approved Vendors',
      value: summary.approvedVendors,
      icon: <CheckCircle2 className="w-4 h-4" />,
      tone: 'bg-[#ECFDF5] text-[#16845B]',
      filter: 'APPROVED',
    },
    {
      label: 'Rejected / Suspended',
      value: summary.rejectedOrSuspendedVendors,
      icon: <Ban className="w-4 h-4" />,
      tone: 'bg-[#FEF2F2] text-[#DC4444]',
      filter: 'REJECTED_OR_SUSPENDED',
    },
  ];

  // Build chronological document verification history for drawer Section D
  const chronologicalDocHistory = React.useMemo(() => {
    const docs: any[] = selectedDetail?.vendor?.documents || [];
    const reqs: any[] = selectedDetail?.vendor?.additionalDocumentRequests || [];
    const entries: Array<{
      id: string;
      docTitle: string;
      docType: string;
      fileName: string;
      version?: number;
      event: string;
      timestamp: string;
      actor?: string;
      reason?: string;
      instructions?: string;
      status: string;
      versionDoc?: any;
    }> = [];

    for (const r of reqs) {
      if (r.requestedAt) {
        entries.push({
          id: `${r.id}-req`,
          docTitle: r.documentName,
          docType: 'ADDITIONAL_REQUESTED',
          fileName: r.isMandatory !== false ? 'Mandatory Request' : 'Optional Request',
          event: 'Additional Document Requested',
          timestamp: r.requestedAt,
          actor: r.requestedByName || r.requestedBy,
          reason: r.reasonForRequest || r.description,
          instructions: r.instructions,
          status: r.document ? r.displayStatus || r.status : r.isCancelled ? 'CANCELLED' : 'NOT_UPLOADED',
        });
      }
      if (r.isCancelled || ['CANCELLED', 'WITHDRAWN'].includes(String(r.status || '').toUpperCase())) {
        entries.push({
          id: `${r.id}-cancelled`,
          docTitle: r.documentName,
          docType: 'ADDITIONAL_REQUESTED',
          fileName: r.document
            ? `${r.document.fileName} (Preserved in Archive)`
            : r.isMandatory !== false
              ? 'Mandatory Request Withdrawn'
              : 'Optional Request Withdrawn',
          event: 'Additional Document Request Cancelled',
          timestamp: r.cancelledAt || r.updatedAt || r.requestedAt,
          actor: r.cancelledByName || r.cancelledBy || 'Company Admin',
          reason: r.cancellationReason || r.reasonForRequest,
          status: 'CANCELLED',
          versionDoc: r.document || undefined,
        });
      }
    }

    for (const d of docs) {
      if (d.uploadedAt) {
        entries.push({
          id: `${d.id}-up`,
          docTitle: d.title || d.type,
          docType: d.type,
          fileName: d.fileName,
          version: d.version || 1,
          event:
            Array.isArray(d.previousVersions) && d.previousVersions.length > 0
              ? 'Replacement Uploaded'
              : 'Initial Upload',
          timestamp: d.uploadedAt,
          status:
            Array.isArray(d.previousVersions) && d.previousVersions.length > 0
              ? 'SUBMITTED'
              : d.verificationStatus === 'PENDING'
                ? 'SUBMITTED'
                : d.verificationStatus || 'SUBMITTED',
          versionDoc: d.isRequestCancelled ? d : undefined,
        });
      }
      if (d.reviewedAt) {
        entries.push({
          id: `${d.id}-rev`,
          docTitle: d.title || d.type,
          docType: d.type,
          fileName: d.fileName,
          version: d.version || 1,
          event:
            d.verificationStatus === 'REJECTED'
              ? 'Admin Rejected'
              : d.verificationStatus === 'UNDER_REVIEW'
                ? 'Marked Under Review'
                : 'Admin Verified',
          timestamp: d.reviewedAt,
          actor: d.reviewedBy,
          reason: d.rejectionReason,
          instructions: d.additionalInstructions,
          status: d.verificationStatus,
        });
      }
      for (const pv of d.previousVersions || []) {
        if (pv.uploadedAt) {
          entries.push({
            id: `${pv.id}-prev-up`,
            docTitle: d.title || d.type,
            docType: d.type,
            fileName: pv.fileName,
            version: pv.version || 1,
            event: 'Initial / Previous Upload',
            timestamp: pv.uploadedAt,
            status: pv.verificationStatus || 'PENDING',
            versionDoc: { ...pv, type: d.type, title: `${d.title || d.type} (v${pv.version || 1})`, isHistoricalVersion: true },
          });
        }
        if (pv.reviewedAt || pv.replacedAt) {
          entries.push({
            id: `${pv.id}-prev-rev`,
            docTitle: d.title || d.type,
            docType: d.type,
            fileName: pv.fileName,
            version: pv.version || 1,
            event:
              pv.verificationStatus === 'REJECTED'
                ? 'Previous Version Rejected'
                : 'Previous Version Replaced',
            timestamp: pv.reviewedAt || pv.replacedAt,
            actor: pv.reviewedBy,
            reason: pv.rejectionReason,
            instructions: pv.additionalInstructions,
            status: pv.verificationStatus || 'REJECTED',
            versionDoc: { ...pv, type: d.type, title: `${d.title || d.type} (v${pv.version || 1})`, isHistoricalVersion: true },
          });
        }
      }
    }

    return entries.sort(
      (a, b) => new Date(b.timestamp || 0).getTime() - new Date(a.timestamp || 0).getTime()
    );
  }, [selectedDetail]);

  return (
    <div className="space-y-5 pb-8">
      {/* Header + Live Debounced Search */}
      <PageHeader
        title="Vendor Management"
        description="Manage vendor registrations, review KYC documents, and monitor vendor verification status."
        actions={
          <div className="relative w-full md:w-80 lg:w-96">
            <Search className="w-4 h-4 text-[#6F6E65] absolute left-3 top-2.5 pointer-events-none" />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Search by name, email, phone, GSTIN, Aadhaar or address..."
              className="w-full pl-9 pr-8 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B] text-[#25251F]"
            />
            {searchInput && (
              <button
                type="button"
                onClick={() => setSearchInput('')}
                className="absolute right-2.5 top-2 text-[#6F6E65] hover:text-[#25251F] cursor-pointer"
                title="Clear search"
                aria-label="Clear search"
              >
                <X className="w-4 h-4" />
              </button>
            )}
          </div>
        }
      />

      {/* Compact Summary Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-6 gap-3">
        {summaryCards.map((card) => {
          const isActive = statusFilter === card.filter;
          return (
            <button
              key={card.label}
              type="button"
              onClick={() => selectTab(card.filter)}
              className={`text-left bg-white border rounded-xl p-3.5 shadow-card transition-all cursor-pointer ${
                isActive
                  ? 'border-[#EFD30B] ring-1 ring-[#EFD30B]/40'
                  : 'border-[#E8E5D9] hover:border-[#EFD30B]'
              }`}
            >
              <div className="flex items-center justify-between gap-2">
                <span className="text-[11px] font-medium text-[#6F6E65] truncate">{card.label}</span>
                <div className={`w-7 h-7 rounded-lg flex items-center justify-center shrink-0 ${card.tone}`}>
                  {card.icon}
                </div>
              </div>
              <div className="flex items-baseline gap-1.5 mt-1.5">
                <p className="text-xl font-bold text-[#25251F]">{card.value}</p>
                {'sublabel' in card && card.sublabel && (
                  <span className="text-[10px] text-[#6F6E65] truncate">{card.sublabel}</span>
                )}
              </div>
            </button>
          );
        })}
      </div>

      {/* Filter Tabs + Sorting Control */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {VENDOR_TABS.map((t) => {
            const count = tabCounts[t.countKey];
            const active = statusFilter === t.id;
            return (
              <button
                key={t.id}
                type="button"
                onClick={() => selectTab(t.id)}
                className={`px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors cursor-pointer flex items-center gap-1.5 ${
                  active
                    ? 'bg-[#EFD30B] text-[#1A1A19] font-semibold border-[#EFD30B] shadow-sm'
                    : 'bg-white text-[#25251F] border-[#E8E5D9] hover:bg-[#F2F0E8]'
                }`}
              >
                <span>{t.label}</span>
                {typeof count === 'number' && (
                  <span
                    className={`px-1.5 py-0.2 rounded text-[10px] font-bold ${
                      active ? 'bg-white/25 text-white' : 'bg-[#F2F0E8] text-[#25251F]'
                    }`}
                  >
                    {count}
                  </span>
                )}
              </button>
            );
          })}
        </div>

        <div className="flex flex-wrap items-center gap-2 w-full sm:w-auto shrink-0">
          <label htmlFor="vendor-sort" className="text-xs text-[#6F6E65] font-medium">
            Sort:
          </label>
          <select
            id="vendor-sort"
            value={sortBy}
            onChange={(e) => {
              setSortBy(e.target.value as any);
              setPage(1);
            }}
            className="w-full sm:w-auto max-w-full px-3 py-1.5 text-xs bg-white border border-[#E8E5D9] rounded-lg text-[#25251F] focus:outline-none focus:border-[#EFD30B]"
          >
            <option value="newest">Newest KYC Application First</option>
            <option value="oldest">Oldest First</option>
            <option value="updated">Recently Updated</option>
          </select>
        </div>
      </div>

      {/* Improved Vendor List Table */}
      <Card noPadding>
        {loading && vendors.length === 0 ? (
          <div className="py-12 text-center text-xs text-[#6F6E65]">Loading vendor directory...</div>
        ) : vendors.length === 0 ? (
          <EmptyState
            icon={<Store className="w-5 h-5" />}
            title="No matching vendors found"
            description="No vendor records match your active status filter or search query."
            action={
              (searchInput || statusFilter !== 'ALL') && (
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    setSearchInput('');
                    setDebouncedSearch('');
                    setStatusFilter('ALL');
                    setPage(1);
                  }}
                >
                  Reset Filters
                </Button>
              )
            }
          />
        ) : (
          <>
            <div className="overflow-x-auto rounded-t-xl">
              <table className="w-full min-w-[920px] text-left border-collapse">
                <thead>
                  <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                    <th className="py-3 px-4">Vendor / Business</th>
                    <th className="py-3 px-3">Contact Details</th>
                    <th className="py-3 px-3">GSTIN</th>
                    <th className="py-3 px-3">Location</th>
                    <th className="py-3 px-3">KYC Progress</th>
                    <th className="py-3 px-3">Application Date</th>
                    <th className="py-3 px-3">Last Updated</th>
                    <th className="py-3 px-3">Status</th>
                    <th className="py-3 px-4 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E8E5D9] text-xs bg-white">
                  {vendors.map((v) => {
                    const verifiedCount = v.kycSummary?.verifiedCount ?? 0;
                    const totalReq = v.kycSummary?.totalRequired ?? 4;
                    const appDate = v.applicationSubmittedAt || v.submittedAt;
                    const docUpdatedDate = v.lastDocumentUploadedAt || v.lastKycUpdatedAt || v.updatedAt;

                    return (
                      <tr key={v.id} className="hover:bg-[#FEFCE8] transition-colors">
                        <td className="py-3 px-4">
                          <p className="font-semibold text-[#25251F]">{v.businessName}</p>
                          <p className="text-[11px] text-[#6F6E65]">{v.contactPerson || '—'}</p>
                        </td>
                        <td className="py-3 px-3">
                          <p className="text-[#25251F]">{v.email}</p>
                          <p className="text-[11px] text-[#6F6E65]">{v.phone || '—'}</p>
                        </td>
                        <td className="py-3 px-3 font-mono text-[#25251F]">
                          {v.gstin || 'Pending'}
                        </td>
                        <td className="py-3 px-3">
                          <p className="text-[#25251F]">
                            {formatUniqueAddressParts([v.city, v.state]) || '—'}
                          </p>
                          {v.pincode && (
                            <p className="text-[11px] text-[#6F6E65] font-mono">{v.pincode}</p>
                          )}
                        </td>
                        <td className="py-3 px-3">
                          <Badge
                            variant={
                              verifiedCount >= totalReq
                                ? 'success'
                                : (v.kycSummary?.rejectedCount || 0) > 0
                                  ? 'error'
                                  : 'warning'
                            }
                          >
                            {verifiedCount}/{totalReq} Documents Verified
                          </Badge>
                          {(v.kycSummary?.uploadedCount ?? 0) > 0 && verifiedCount < totalReq && (
                            <p className="text-[10px] text-[#6F6E65] mt-0.5">
                              {v.kycSummary.uploadedCount}/{totalReq} uploaded
                            </p>
                          )}
                        </td>
                        <td className="py-3 px-3 whitespace-nowrap text-[#25251F]">
                          {appDate ? formatDateTime(appDate) : <span className="text-[#6F6E65]">Not submitted</span>}
                        </td>
                        <td className="py-3 px-3 whitespace-nowrap text-[#6F6E65]">
                          {docUpdatedDate ? formatDateTime(docUpdatedDate) : '—'}
                        </td>
                        <td className="py-3 px-3">
                          <Badge variant={statusBadgeVariant(v.approvalStatus)}>
                            {String(v.approvalStatus || '').replace(/_/g, ' ')}
                          </Badge>
                        </td>
                        <td className="py-3 px-4 text-right whitespace-nowrap">
                          <Button
                            size="sm"
                            variant={
                              ['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW'].includes(v.approvalStatus)
                                ? 'primary'
                                : 'outline'
                            }
                            onClick={() => openVendorDetail(v.id)}
                          >
                            {['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW', 'RESUBMISSION_REQUIRED'].includes(
                              v.approvalStatus
                            )
                              ? 'Review'
                              : 'Inspect'}
                          </Button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Pagination Bar */}
            <div className="px-4 py-3 border-t border-[#E8E5D9] bg-[#F9F8F4] rounded-b-xl flex flex-wrap items-center justify-between gap-3 text-xs text-[#6F6E65]">
              <span>
                Showing <strong className="text-[#25251F]">{vendors.length}</strong> of{' '}
                <strong className="text-[#25251F]">{meta.total}</strong> vendor(s)
              </span>
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant="outline"
                  disabled={meta.page <= 1}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                >
                  <ChevronLeft className="w-3.5 h-3.5" /> Prev
                </Button>
                <span className="font-medium text-[#25251F]">
                  Page {meta.page} of {meta.totalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={meta.page >= meta.totalPages}
                  onClick={() => setPage((p) => Math.min(meta.totalPages, p + 1))}
                >
                  Next <ChevronRight className="w-3.5 h-3.5" />
                </Button>
              </div>
            </div>
          </>
        )}
      </Card>

      {/* Detailed Vendor Profile / KYC Review Panel */}
      <Drawer
        open={detailOpen}
        onClose={() => setDetailOpen(false)}
        title={selectedDetail?.vendor?.businessName || 'Vendor KYC Review'}
        subtitle={[
          `GST: ${
            selectedDetail?.vendor?.gstStatus === 'REGISTERED'
              ? selectedDetail?.vendor?.gstin || 'Pending'
              : selectedDetail?.vendor?.gstStatus === 'APPLIED'
                ? 'Applied'
                : 'Not Registered'
          }`,
          formatUniqueAddressParts([selectedDetail?.vendor?.city, selectedDetail?.vendor?.state]),
        ]
          .filter(Boolean)
          .join(' • ')}
      >
        {selectedDetail && (() => {
          const v = selectedDetail.vendor;
          const idSummary = v.identificationSummary || {};
          const kycSummary = v.kycSummary || {};
          const slots: any[] = kycSummary.slots || [];
          const docs: any[] = v.documents || [];
          const missingApplicableSlots = slots.filter(
            (s) => s.applicable !== false && s.status === 'NOT_UPLOADED'
          );
          const bankProofDoc = v.bankAccount?.proofDocumentId
            ? docs.find((d) => d.id === v.bankAccount.proofDocumentId)
            : docs.find((d) => d.type === 'CANCELLED_CHEQUE');

          return (
          <div className="space-y-6">
            {/* Section A: Business Information */}
            <div className="p-4 border border-[#E8E5D9] rounded-xl bg-[#F9F8F4] space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2.5">
                <h4 className="text-sm font-semibold text-[#25251F]">A. Business Information</h4>
                <Badge variant={statusBadgeVariant(v.approvalStatus)}>
                  {String(v.approvalStatus || '').replace(/_/g, ' ')}
                </Badge>
              </div>
              <dl className="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-2.5 text-xs">
                <div>
                  <dt className="text-[#6F6E65]">Business Name</dt>
                  <dd className="font-semibold text-[#25251F]">{v.businessName}</dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Contact Person</dt>
                  <dd className="font-semibold text-[#25251F]">{v.contactPerson || '—'}</dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Registered Email</dt>
                  <dd className="font-medium text-[#25251F] break-all">{v.email}</dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Phone Number</dt>
                  <dd className="font-medium text-[#25251F]">{v.phone || '—'}</dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Business Type</dt>
                  <dd className="font-medium text-[#25251F]">
                    {v.vendorType || '—'}
                    {v.businessRegistrationType ? ` (${v.businessRegistrationType})` : ''}
                  </dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Registration Date</dt>
                  <dd className="font-medium text-[#25251F]">{formatDateTime(v.createdAt)}</dd>
                </div>
                <div className="sm:col-span-2">
                  <dt className="text-[#6F6E65]">Registered Address</dt>
                  <dd className="font-medium text-[#25251F]">
                    {formatVendorRegisteredAddress(v)}
                  </dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">City / District / State / Pincode</dt>
                  <dd className="font-medium text-[#25251F]">
                    {formatUniqueAddressParts([v.city, v.district, v.state, v.pincode]) || '—'}
                  </dd>
                </div>
                <div>
                  <dt className="text-[#6F6E65]">Latest KYC Application Date</dt>
                  <dd className="font-semibold text-[#25251F]">
                    {v.applicationSubmittedAt
                      ? formatDateTime(v.applicationSubmittedAt)
                      : 'Draft / Not submitted'}
                  </dd>
                </div>
              </dl>

              {/* Identification Information */}
              <div className="pt-3 border-t border-[#E8E5D9] space-y-2.5">
                <h5 className="text-xs font-semibold text-[#25251F]">Identification Information</h5>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
                  <div className="p-2.5 rounded-lg bg-white border border-[#E8E5D9] flex items-center justify-between gap-2">
                    <div>
                      <p className="text-[11px] text-[#6F6E65]">PAN Number (Masked)</p>
                      <p className="font-mono font-semibold text-[#25251F]">
                        {idSummary.panMasked || v.panMasked || 'Not Provided'}
                      </p>
                    </div>
                    <Badge variant={statusBadgeVariant(idSummary.panDocStatus || 'NOT_UPLOADED')}>
                      {String(idSummary.panDocStatus || 'NOT_UPLOADED').replace(/_/g, ' ')}
                    </Badge>
                  </div>

                  <div className="p-2.5 rounded-lg bg-white border border-[#E8E5D9] flex items-center justify-between gap-2">
                    <div>
                      <p className="text-[11px] text-[#6F6E65]">Aadhaar Number (Masked)</p>
                      <p className="font-mono font-semibold text-[#25251F]">
                        {idSummary.aadhaarMasked || v.aadhaarMasked || 'Not Provided'}
                      </p>
                    </div>
                    <Badge variant={statusBadgeVariant(idSummary.aadhaarDocStatus || 'NOT_UPLOADED')}>
                      {String(idSummary.aadhaarDocStatus || 'NOT_UPLOADED').replace(/_/g, ' ')}
                    </Badge>
                  </div>

                  <div className="p-2.5 rounded-lg bg-white border border-[#E8E5D9] flex items-center justify-between gap-2">
                    <div className="min-w-0">
                      <p className="text-[11px] text-[#6F6E65]">
                        GST Status:{' '}
                        <span className="font-semibold text-[#25251F]">
                          {v.gstStatus === 'REGISTERED'
                            ? 'REGISTERED'
                            : v.gstStatus === 'APPLIED'
                              ? 'APPLIED FOR REGISTRATION'
                              : 'NOT REGISTERED'}
                        </span>
                      </p>
                      <p className="font-mono font-semibold text-[#25251F] truncate">
                        {v.gstStatus === 'REGISTERED'
                          ? `GSTIN: ${v.gstin || 'Not Provided'}`
                          : v.gstStatus === 'APPLIED'
                            ? `Ref: ${v.gstApplicationNumber || 'Not Provided'}`
                            : 'Not Applicable'}
                      </p>
                    </div>
                    <Badge variant={statusBadgeVariant(idSummary.gstDocStatus || 'NOT_APPLICABLE')}>
                      {String(idSummary.gstDocStatus || 'NOT_APPLICABLE').replace(/_/g, ' ')}
                    </Badge>
                  </div>

                  <div className="p-2.5 rounded-lg bg-white border border-[#E8E5D9] flex items-center justify-between gap-2">
                    <div className="min-w-0">
                      <p className="text-[11px] text-[#6F6E65]">
                        MSME Status:{' '}
                        <span className="font-semibold text-[#25251F]">
                          {v.msmeStatus === 'REGISTERED'
                            ? 'YES – REGISTERED'
                            : v.msmeStatus === 'APPLIED'
                              ? 'APPLIED'
                              : 'NOT REGISTERED'}
                        </span>
                      </p>
                      <p className="font-mono font-semibold text-[#25251F] truncate">
                        {v.msmeStatus === 'REGISTERED'
                          ? `Udyam: ${v.udyamNumber || 'Not Provided'}`
                          : v.msmeStatus === 'APPLIED'
                            ? `Ref: ${v.msmeApplicationNumber || 'Not Provided'}`
                            : 'Not Applicable'}
                      </p>
                    </div>
                    <Badge variant={statusBadgeVariant(idSummary.msmeDocStatus || 'NOT_APPLICABLE')}>
                      {String(idSummary.msmeDocStatus || 'NOT_APPLICABLE').replace(/_/g, ' ')}
                    </Badge>
                  </div>
                </div>
              </div>
            </div>

            {/* Section B: KYC Verification Progress */}
            <div className="p-4 border border-[#E8E5D9] rounded-xl bg-white space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h4 className="text-sm font-semibold text-[#25251F]">B. KYC Verification Progress</h4>
                <div className="flex items-center gap-2 flex-wrap">
                  {(kycSummary.optionalRequestedCount || 0) > 0 && (
                    <span className="text-[11px] text-[#6F6E65]">
                      +{kycSummary.optionalRequestedCount} optional requested
                    </span>
                  )}
                  <Badge
                    variant={
                      kycSummary.isFullyVerified ||
                      ((kycSummary.totalApplicable || 0) > 0 &&
                        (kycSummary.verifiedCount || 0) >= (kycSummary.totalApplicable || 0) &&
                        (kycSummary.rejectedCount || 0) === 0 &&
                        (kycSummary.pendingCount || 0) === 0)
                        ? 'success'
                        : 'warning'
                    }
                  >
                    Overall Progress: {kycSummary.verifiedCount || 0}/
                    {kycSummary.totalApplicable ?? kycSummary.totalRequired ?? 0} Mandatory Verified
                  </Badge>
                </div>
              </div>
              <div className="grid grid-cols-2 sm:grid-cols-5 gap-2 text-[11px]">
                <div className="p-2 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                  <span className="text-[#6F6E65] block">Total Mandatory</span>
                  <strong className="text-[#25251F]">{kycSummary.totalApplicable ?? 0}</strong>
                </div>
                <div className="p-2 rounded-lg bg-[#ECFDF5] border border-[#16845B]/20">
                  <span className="text-[#16845B] block">Verified</span>
                  <strong className="text-[#16845B]">{kycSummary.verifiedCount ?? 0}</strong>
                </div>
                <div className="p-2 rounded-lg bg-[#FFFBEB] border border-[#B45309]/20">
                  <span className="text-[#B45309] block">Pending Review</span>
                  <strong className="text-[#B45309]">{kycSummary.pendingCount ?? 0}</strong>
                </div>
                <div className="p-2 rounded-lg bg-[#FEF2F2] border border-[#DC4444]/20">
                  <span className="text-[#DC4444] block">Rejected</span>
                  <strong className="text-[#DC4444]">{kycSummary.rejectedCount ?? 0}</strong>
                </div>
                <div className="p-2 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                  <span className="text-[#6F6E65] block">Not Applicable</span>
                  <strong className="text-[#25251F]">{kycSummary.notApplicableCount ?? 0}</strong>
                </div>
              </div>
              <div className="divide-y divide-[#E8E5D9] border border-[#E8E5D9] rounded-lg text-xs">
                {slots.map((slot: any) => (
                  <div key={slot.type} className="px-3 py-2 flex flex-wrap items-center justify-between gap-2">
                    <div className="min-w-0 flex-1 flex items-center gap-1.5 flex-wrap">
                      <span className="font-medium text-[#25251F]">{slot.title}</span>
                      {slot.isAdditionalDocument && (
                        <span className="px-1.5 py-0.5 rounded bg-[#FEFCE8] border border-[#EFD30B] text-[10px] font-semibold text-[#1A1A19]">
                          {slot.isMandatory ? 'Additional • Mandatory' : 'Additional • Optional'}
                        </span>
                      )}
                      {slot.identificationMasked && (
                        <span className="font-mono text-[11px] text-[#6F6E65]">
                          ({slot.identificationMasked})
                        </span>
                      )}
                    </div>
                    <Badge
                      variant={
                        slot.status === 'NOT_APPLICABLE'
                          ? 'default'
                          : statusBadgeVariant(slot.status)
                      }
                    >
                      {String(slot.status || '').replace(/_/g, ' ')}
                    </Badge>
                  </div>
                ))}
              </div>
            </div>

            {/* Section C: KYC & Compliance Documents */}
            <div className="space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h4 className="text-sm font-semibold text-[#25251F]">C. KYC &amp; Compliance Documents</h4>
                <Button
                  size="sm"
                  variant="primary"
                  onClick={() => openRequestDocModal(v)}
                >
                  <Plus className="w-3.5 h-3.5" /> Request Additional Document
                </Button>
              </div>

              {(() => {
                const isReqCancelled = (r: any) =>
                  Boolean(r?.isCancelled) ||
                  ['CANCELLED', 'WITHDRAWN'].includes(String(r?.status || '').toUpperCase());
                const activeAdditionalReqs = (v.additionalDocumentRequests || []).filter(
                  (r: any) => !isReqCancelled(r)
                );
                const activeDocs = docs.filter((doc: any) => {
                  const linkedReq = doc.requestId
                    ? (v.additionalDocumentRequests || []).find((r: any) => r.id === doc.requestId)
                    : null;
                  if (doc.isRequestCancelled || (linkedReq && isReqCancelled(linkedReq))) {
                    return false;
                  }
                  return true;
                });
                const unuploadedAdditionalReqs = activeAdditionalReqs.filter((r: any) => !r.document);

                if (
                  activeDocs.length === 0 &&
                  missingApplicableSlots.length === 0 &&
                  unuploadedAdditionalReqs.length === 0
                ) {
                  return (
                    <p className="text-xs text-[#6F6E65] p-3 border border-[#E8E5D9] rounded-lg">
                      No KYC documents uploaded yet.
                    </p>
                  );
                }

                return (
                  <div className="space-y-2.5">
                    {activeDocs.map((doc: any) => {
                      const docStatus = doc.displayStatus || doc.verificationStatus || doc.status || 'SUBMITTED';
                      const rawVerStatus = String(doc.verificationStatus || doc.status || 'SUBMITTED').toUpperCase();
                      const prevVersions: any[] = Array.isArray(doc.previousVersions)
                        ? doc.previousVersions
                        : [];
                      const linkedReq = doc.requestId
                        ? (v.additionalDocumentRequests || []).find((r: any) => r.id === doc.requestId)
                        : null;
                      const isAdminAdditionalReq = Boolean((doc.isAdditionalDocument || doc.requestId) && (linkedReq?.id || doc.requestId));
                      const resolvedRequestId = linkedReq?.id || doc.requestId;

                      return (
                        <div
                          key={doc.id}
                          className={`p-3.5 border rounded-xl text-xs bg-white space-y-2.5 transition-colors ${
                            rawVerStatus === 'REJECTED'
                              ? 'border-[#DC4444]/40 bg-[#FEF2F2]/30'
                              : 'border-[#E8E5D9] hover:border-[#EFD30B]'
                          }`}
                        >
                          <div className="flex flex-wrap items-start justify-between gap-2">
                            <button
                              type="button"
                              onClick={() => setPreviewDoc(doc)}
                              className="flex items-start gap-2.5 text-left min-w-0 flex-1 group cursor-pointer"
                              title="Click to inspect uploaded KYC document"
                            >
                              <div className="w-8 h-8 rounded-lg bg-[#F2F0E8] border border-[#E8E5D9] flex items-center justify-center text-[#25251F] shrink-0">
                                <FileText className="w-4 h-4" />
                              </div>
                              <div className="min-w-0">
                                <div className="flex items-center gap-1.5 flex-wrap">
                                  <p className="font-semibold text-[#25251F]">
                                    {doc.title || doc.type}
                                    {doc.version ? (
                                      <span className="ml-1.5 text-[10px] font-mono text-[#6F6E65]">
                                        v{doc.version}
                                      </span>
                                    ) : null}
                                  </p>
                                  {(doc.isAdditionalDocument || doc.requestId) && (
                                    <span className="px-1.5 py-0.5 rounded bg-[#FEFCE8] border border-[#EFD30B] text-[10px] font-bold text-[#1A1A19]">
                                      Additional Requested • {doc.isMandatory !== false ? 'Mandatory' : 'Optional'}
                                    </span>
                                  )}
                                </div>
                                <p className="text-[#6F6E65] truncate">
                                  File: <span className="font-medium text-[#25251F]">{doc.fileName}</span>
                                  {doc.fileSize
                                    ? ` • ${Math.max(1, Math.round(doc.fileSize / 1024))} KB`
                                    : ''}
                                  {doc.identificationNumberMasked
                                    ? ` • Linked ID: ${doc.identificationNumberMasked}`
                                    : ''}
                                </p>
                                <p className="text-[11px] text-[#6F6E65]">
                                  Uploaded: {doc.uploadedAt ? formatDateTime(doc.uploadedAt) : '—'}
                                  {doc.reviewedAt ? ` • Reviewed: ${formatDateTime(doc.reviewedAt)}` : ''}
                                  {linkedReq?.dueDate ? ` • Due: ${linkedReq.dueDate}` : ''}
                                </p>
                              </div>
                            </button>
                            <div className="flex items-center gap-1.5 shrink-0">
                              <Badge variant={statusBadgeVariant(docStatus)}>
                                {String(docStatus).replace(/_/g, ' ')}
                              </Badge>
                              {isAdminAdditionalReq && resolvedRequestId && (
                                <button
                                  type="button"
                                  data-testid={`remove-additional-doc-${resolvedRequestId}`}
                                  title="Remove Document Request"
                                  aria-label="Remove Document Request"
                                  onClick={(e) => {
                                    e.stopPropagation();
                                    setRemoveDocConfirm({
                                      vendor: v,
                                      requestId: resolvedRequestId,
                                      documentName: doc.title || linkedReq?.documentName || 'Additional Document',
                                      isMandatory: doc.isMandatory !== false,
                                      hasUploadedDoc: true,
                                      docStatus: rawVerStatus,
                                    });
                                  }}
                                  className="p-1 rounded-md text-[#6F6E65] hover:text-[#DC4444] hover:bg-[#FEF2F2] transition-colors cursor-pointer"
                                >
                                  <X className="w-3.5 h-3.5" />
                                </button>
                              )}
                            </div>
                          </div>

                          {rawVerStatus === 'REJECTED' && (doc.rejectionReason || doc.additionalInstructions) && (
                            <div className="px-3 py-2 rounded-lg bg-[#FEF2F2] border border-[#DC4444]/25 text-[11px] text-[#DC4444] space-y-0.5">
                              {doc.rejectionReason && (
                                <p>
                                  <span className="font-semibold">Rejection Reason:</span> {doc.rejectionReason}
                                </p>
                              )}
                              {doc.additionalInstructions && (
                                <p className="text-[#92400E]">
                                  <span className="font-semibold">Instructions:</span> {doc.additionalInstructions}
                                </p>
                              )}
                            </div>
                          )}

                          <div className="flex flex-wrap items-center gap-1.5 pt-1 border-t border-[#E8E5D9]">
                            <Button size="sm" variant="primary" onClick={() => setPreviewDoc(doc)}>
                              <Eye className="w-3.5 h-3.5" /> View Document
                            </Button>
                            <Button
                              size="sm"
                              variant="outline"
                              onClick={() => handleDownloadDoc(v.id, doc)}
                            >
                              <Download className="w-3.5 h-3.5" /> Download
                            </Button>
                            {rawVerStatus !== 'VERIFIED' && rawVerStatus !== 'APPROVED' && (
                              <Button
                                size="sm"
                                variant="success"
                                onClick={() => handleVerifyDoc(v.id, doc.id, 'VERIFIED')}
                              >
                                Verify
                              </Button>
                            )}
                            {rawVerStatus !== 'UNDER_REVIEW' &&
                              rawVerStatus !== 'VERIFIED' &&
                              rawVerStatus !== 'APPROVED' &&
                              rawVerStatus !== 'REJECTED' && (
                                <Button
                                  size="sm"
                                  variant="outline"
                                  onClick={() => handleVerifyDoc(v.id, doc.id, 'UNDER_REVIEW')}
                                >
                                  Under Review
                                </Button>
                              )}
                            {rawVerStatus !== 'VERIFIED' &&
                              rawVerStatus !== 'APPROVED' &&
                              rawVerStatus !== 'REJECTED' && (
                                <Button
                                  size="sm"
                                  variant="danger"
                                  onClick={() => openRejectDocModal(v, doc)}
                                >
                                  Reject
                                </Button>
                              )}
                          </div>

                          {prevVersions.length > 0 && (
                            <div className="pt-2 border-t border-dashed border-[#E8E5D9] space-y-1">
                              <p className="text-[11px] font-semibold text-[#6F6E65] flex items-center gap-1">
                                <History className="w-3 h-3" /> Previous Submissions ({prevVersions.length})
                              </p>
                              {prevVersions.map((pv: any) => (
                                <div
                                  key={pv.id}
                                  className="flex flex-wrap items-center justify-between gap-2 text-[11px] bg-[#F9F8F4] px-2.5 py-1.5 rounded-lg"
                                >
                                  <div className="min-w-0 truncate">
                                    <span className="font-mono font-semibold text-[#6F6E65] mr-1">
                                      v{pv.version || 1}
                                    </span>
                                    <span className="font-medium text-[#25251F]">{pv.fileName}</span>
                                    {pv.rejectionReason && (
                                      <span className="text-[#DC4444]"> — {pv.rejectionReason}</span>
                                    )}
                                  </div>
                                  <div className="flex items-center gap-1.5 shrink-0">
                                    <Badge variant={statusBadgeVariant(pv.verificationStatus)}>
                                      {pv.verificationStatus}
                                    </Badge>
                                    <button
                                      type="button"
                                      onClick={() =>
                                        setPreviewDoc({
                                          ...pv,
                                          type: doc.type,
                                          title: `${doc.title || doc.type} (v${pv.version || 1} Archive)`,
                                          isHistoricalVersion: true,
                                        })
                                      }
                                      className="text-[#315E9B] hover:underline font-medium cursor-pointer"
                                    >
                                      View Previous Document
                                    </button>
                                  </div>
                                </div>
                              ))}
                            </div>
                          )}
                        </div>
                      );
                    })}

                    {/* Unuploaded Dynamic Additional Document Requests */}
                    {unuploadedAdditionalReqs.map((req: any) => (
                      <div
                        key={`req-${req.id}`}
                        className="p-3.5 border border-dashed border-[#D97706]/50 rounded-xl text-xs bg-[#FFFBEB]/60 space-y-1.5"
                      >
                        <div className="flex flex-wrap items-start justify-between gap-2">
                          <div className="min-w-0 flex-1 space-y-0.5">
                            <div className="flex items-center gap-1.5 flex-wrap">
                              <p className="font-semibold text-[#25251F]">{req.documentName}</p>
                              <span className="px-1.5 py-0.5 rounded bg-[#FEFCE8] border border-[#EFD30B] text-[10px] font-bold text-[#1A1A19]">
                                Requested • {req.isMandatory !== false ? 'Mandatory' : 'Optional'}
                              </span>
                              {req.documentNumberRequired && (
                                <span className="px-1.5 py-0.5 rounded bg-[#EFF6FF] border border-[#BFDBFE] text-[10px] font-semibold text-[#315E9B]">
                                  Doc Number Required
                                </span>
                              )}
                            </div>
                            {req.description && (
                              <p className="text-[11px] text-[#6F6E65]">{req.description}</p>
                            )}
                            {req.reasonForRequest && (
                              <p className="text-[11px] text-[#6F6E65]">
                                <span className="font-semibold">Reason:</span> {req.reasonForRequest}
                              </p>
                            )}
                            {req.instructions && (
                              <p className="text-[11px] text-[#92400E]">
                                <span className="font-semibold">Instructions:</span> {req.instructions}
                              </p>
                            )}
                            <p className="text-[11px] text-[#6F6E65]">
                              Requested by {req.requestedByName || req.requestedBy} •{' '}
                              {formatDateTime(req.requestedAt)}
                              {req.dueDate ? ` • Due: ${req.dueDate}` : ''}
                            </p>
                          </div>
                          <div className="flex items-center gap-1.5 shrink-0">
                            <Badge variant="warning">NOT UPLOADED / ACTION REQUIRED</Badge>
                            <button
                              type="button"
                              data-testid={`remove-additional-doc-${req.id}`}
                              title="Remove Document Request"
                              aria-label="Remove Document Request"
                              onClick={() =>
                                setRemoveDocConfirm({
                                  vendor: v,
                                  requestId: req.id,
                                  documentName: req.documentName,
                                  isMandatory: req.isMandatory !== false,
                                  hasUploadedDoc: false,
                                })
                              }
                              className="p-1 rounded-md text-[#6F6E65] hover:text-[#DC4444] hover:bg-[#FEF2F2] transition-colors cursor-pointer"
                            >
                              <X className="w-3.5 h-3.5" />
                            </button>
                          </div>
                        </div>
                      </div>
                    ))}

                    {missingApplicableSlots
                      .filter((slot: any) => !slot.isAdditionalDocument)
                      .map((slot: any) => (
                        <div
                          key={`missing-${slot.type}`}
                          className="p-3 border border-dashed border-[#E8E5D9] rounded-xl text-xs bg-[#F9F8F4] flex flex-wrap items-center justify-between gap-2"
                        >
                          <div className="min-w-0 flex-1">
                            <p className="font-semibold text-[#25251F]">{slot.title}</p>
                            <p className="text-[11px] text-[#6F6E65]">Not Uploaded</p>
                          </div>
                          <Badge variant="warning">Not Uploaded</Badge>
                        </div>
                      ))}
                  </div>
                );
              })()}
            </div>

            {/* Section D: Document Verification History */}
            <div>
              <h4 className="text-sm font-semibold text-[#25251F] mb-2">D. Document Verification History</h4>
              {chronologicalDocHistory.length === 0 ? (
                <p className="text-xs text-[#6F6E65] p-3 border border-[#E8E5D9] rounded-lg">
                  No document verification history recorded yet.
                </p>
              ) : (
                <div className="divide-y divide-[#E8E5D9] border border-[#E8E5D9] rounded-xl bg-white text-xs">
                  {chronologicalDocHistory.map((h) => (
                    <div key={h.id} className="p-3 flex flex-wrap items-start justify-between gap-2">
                      <div className="space-y-0.5 min-w-0 flex-1">
                        <p className="font-semibold text-[#25251F] flex items-center gap-1.5 flex-wrap">
                          {h.version ? (
                            <span className="px-1.5 py-0.5 rounded bg-[#F2F0E8] font-mono text-[10px] text-[#25251F]">
                              v{h.version}
                            </span>
                          ) : null}
                          <span>
                            {h.event}: {h.docTitle}
                          </span>
                        </p>
                        <p className="text-[#6F6E65]">
                          {h.fileName}
                          {h.actor ? ` • By ${h.actor}` : ''}
                        </p>
                        {h.reason && (
                          <p className="text-[#DC4444] font-medium">Reason: {h.reason}</p>
                        )}
                        {h.instructions && (
                          <p className="text-[#92400E]">Instructions: {h.instructions}</p>
                        )}
                      </div>
                      <div className="text-left sm:text-right shrink-0 space-y-1">
                        <p className="text-[11px] text-[#6F6E65]">{formatDateTime(h.timestamp)}</p>
                        <div className="flex items-center sm:justify-end gap-2">
                          <Badge variant={statusBadgeVariant(h.status)}>
                            {String(h.status || '').replace(/_/g, ' ')}
                          </Badge>
                          {h.versionDoc && (
                            <button
                              type="button"
                              onClick={() => setPreviewDoc(h.versionDoc)}
                              className="text-[11px] text-[#315E9B] hover:underline font-medium cursor-pointer"
                            >
                              View
                            </button>
                          )}
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Section E: Settlement Bank Account */}
            <div>
              <h4 className="text-sm font-semibold text-[#25251F] mb-2">E. Settlement Bank Account</h4>
              {v.bankAccount ? (
                <div className="p-3.5 border border-[#E8E5D9] rounded-xl text-xs space-y-2.5 bg-[#F9F8F4]">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <p>
                      <span className="text-[#6F6E65]">Beneficiary Name:</span>{' '}
                      <span className="font-semibold text-[#25251F]">
                        {v.bankAccount.accountHolderName || '—'}
                      </span>
                    </p>
                    <Badge
                      variant={
                        v.bankAccount.isVerified
                          ? 'success'
                          : v.bankAccount.verificationStatus === 'REJECTED'
                            ? 'error'
                            : 'warning'
                      }
                    >
                      {v.bankAccount.isVerified
                        ? 'Bank Verified'
                        : v.bankAccount.verificationStatus === 'REJECTED'
                          ? 'Bank Rejected'
                          : 'Pending Bank Verification'}
                    </Badge>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    <p>
                      <span className="text-[#6F6E65]">Bank Name:</span>{' '}
                      <span className="font-semibold text-[#25251F]">
                        {v.bankAccount.bankName || '—'}
                      </span>
                    </p>
                    <p>
                      <span className="text-[#6F6E65]">IFSC Code:</span>{' '}
                      <span className="font-mono font-semibold text-[#25251F]">
                        {v.bankAccount.ifsc || v.bankAccount.ifscCode || '—'}
                      </span>
                    </p>
                    <p>
                      <span className="text-[#6F6E65]">Account Number (Masked):</span>{' '}
                      <span className="font-mono text-[#25251F]">
                        {v.bankAccount.accountNumberMasked || '—'}
                      </span>
                    </p>
                    <p>
                      <span className="text-[#6F6E65]">Passbook / Cancelled Cheque:</span>{' '}
                      <span className="font-medium text-[#25251F]">
                        {bankProofDoc?.fileName || v.bankAccount.proofFileName || 'Not Uploaded'}
                      </span>
                    </p>
                  </div>

                  {v.bankAccount.verificationStatus === 'REJECTED' && v.bankAccount.rejectionReason && (
                    <div className="px-3 py-2 rounded-lg bg-[#FEF2F2] border border-[#DC4444]/25 text-[11px] text-[#DC4444]">
                      <span className="font-semibold">Bank Rejection Reason:</span>{' '}
                      {v.bankAccount.rejectionReason}
                    </div>
                  )}

                  <div className="flex flex-wrap items-center gap-1.5 pt-2 border-t border-[#E8E5D9]">
                    {bankProofDoc && (
                      <>
                        <Button size="sm" variant="primary" onClick={() => setPreviewDoc(bankProofDoc)}>
                          <Eye className="w-3.5 h-3.5" /> View Document
                        </Button>
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => handleDownloadDoc(v.id, bankProofDoc)}
                        >
                          <Download className="w-3.5 h-3.5" /> Download
                        </Button>
                      </>
                    )}
                    {!v.bankAccount.isVerified && (
                      <Button
                        size="sm"
                        variant="success"
                        onClick={() => handleVerifyBank(v.id, 'VERIFIED')}
                      >
                        Verify Bank Account
                      </Button>
                    )}
                    {!v.bankAccount.isVerified &&
                      String(v.bankAccount.verificationStatus || '').toUpperCase() !== 'VERIFIED' &&
                      v.bankAccount.verificationStatus !== 'REJECTED' && (
                        <Button
                          size="sm"
                          variant="danger"
                          onClick={() => openRejectBankModal(v)}
                        >
                          Reject Bank
                        </Button>
                      )}
                  </div>
                </div>
              ) : (
                <p className="text-xs text-[#6F6E65] p-3 border border-[#E8E5D9] rounded-lg">
                  Bank settlement details not provided yet.
                </p>
              )}
            </div>

            {/* Section F: Vendor Business Summary */}
            <div>
              <h4 className="text-sm font-semibold text-[#25251F] mb-2">F. Vendor Business Summary</h4>
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 text-xs">
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-white">
                  <p className="text-[11px] text-[#6F6E65]">Total Products</p>
                  <p className="text-base font-bold text-[#25251F]">
                    {selectedDetail.metrics?.totalProducts || 0}
                  </p>
                </div>
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-white">
                  <p className="text-[11px] text-[#6F6E65]">Approved / Live SKUs</p>
                  <p className="text-base font-bold text-[#16845B]">
                    {selectedDetail.metrics?.liveProducts || 0}
                  </p>
                </div>
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-white">
                  <p className="text-[11px] text-[#6F6E65]">Pending Product Approvals</p>
                  <p className="text-base font-bold text-[#B45309]">
                    {selectedDetail.metrics?.pendingProductApprovals || 0}
                  </p>
                </div>
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-white">
                  <p className="text-[11px] text-[#6F6E65]">Total Orders</p>
                  <p className="text-base font-bold text-[#25251F]">
                    {selectedDetail.metrics?.totalOrders || 0}
                  </p>
                </div>
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-white">
                  <p className="text-[11px] text-[#6F6E65]">Completed Orders</p>
                  <p className="text-base font-bold text-[#16845B]">
                    {selectedDetail.metrics?.completedOrders || 0}
                  </p>
                </div>
                <div className="p-3 border border-[#E8E5D9] rounded-lg bg-[#F2F0E8]">
                  <p className="text-[11px] text-[#6F6E65]">Pending Settlements</p>
                  <p className="text-base font-bold text-[#25251F]">
                    {formatINR(selectedDetail.metrics?.pendingSettlementAmount)}
                  </p>
                </div>
              </div>
            </div>

            {/* KYC Review Actions Footer */}
            <div className="pt-4 border-t border-[#E8E5D9] flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap gap-2">
                {selectedDetail.vendor.approvalStatus !== 'APPROVED' &&
                  selectedDetail.vendor.approvalStatus !== 'DRAFT' && (
                    <Button
                      size="sm"
                      variant="success"
                      onClick={() => setApproveConfirmVendor(selectedDetail.vendor)}
                    >
                      <CheckCircle2 className="w-3.5 h-3.5" /> Approve Vendor
                    </Button>
                  )}
                {selectedDetail.vendor.approvalStatus !== 'APPROVED' && (
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => openCorrectionModal(selectedDetail.vendor)}
                  >
                    <AlertCircle className="w-3.5 h-3.5" /> Request Correction
                  </Button>
                )}
                {selectedDetail.vendor.approvalStatus !== 'REJECTED' &&
                  selectedDetail.vendor.approvalStatus !== 'APPROVED' && (
                    <Button
                      size="sm"
                      variant="danger"
                      onClick={() => {
                        setReasonText('');
                        setActionModal({ type: 'REJECT', vendor: selectedDetail.vendor });
                      }}
                    >
                      <XCircle className="w-3.5 h-3.5" /> Reject Vendor
                    </Button>
                  )}
              </div>
              <div>
                {selectedDetail.vendor.approvalStatus === 'APPROVED' ? (
                  <Button
                    size="sm"
                    variant="danger"
                    onClick={() => {
                      setReasonText('');
                      setActionModal({ type: 'SUSPEND', vendor: selectedDetail.vendor });
                    }}
                  >
                    <PauseCircle className="w-3.5 h-3.5" /> Suspend Vendor
                  </Button>
                ) : selectedDetail.vendor.approvalStatus === 'SUSPENDED' ? (
                  <Button
                    size="sm"
                    variant="success"
                    onClick={() => handleActivate(selectedDetail.vendor)}
                  >
                    <PlayCircle className="w-3.5 h-3.5" /> Re-Activate Vendor
                  </Button>
                ) : null}
              </div>
            </div>
          </div>
          );
        })()}
      </Drawer>

      {/* Approve Vendor Confirmation Dialog */}
      <Modal
        open={Boolean(approveConfirmVendor)}
        onClose={() => !approving && setApproveConfirmVendor(null)}
        title="Confirm Vendor Approval"
      >
        {approveConfirmVendor && (
          <div className="space-y-4 text-xs">
            <div className="flex items-start gap-2.5 p-3 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
              <ShieldCheck className="w-5 h-5 text-[#16845B] shrink-0 mt-0.5" />
              <div className="space-y-1">
                <p className="font-semibold text-[#25251F]">
                  Approve {approveConfirmVendor.businessName}?
                </p>
                <p className="text-[#6F6E65]">
                  Verified KYC progress: {approveConfirmVendor.kycSummary?.verifiedCount || 0}/
                  {approveConfirmVendor.kycSummary?.totalApplicable ??
                    approveConfirmVendor.kycSummary?.totalRequired ??
                    0}{' '}
                  applicable documents verified. GST:{' '}
                  <span className="font-mono">
                    {approveConfirmVendor.gstStatus === 'REGISTERED'
                      ? approveConfirmVendor.gstin || 'Pending'
                      : approveConfirmVendor.gstStatus === 'APPLIED'
                        ? 'Applied'
                        : 'Not Registered'}
                  </span>
                  .
                </p>
              </div>
            </div>

            {(approveConfirmVendor.kycSummary?.rejectedCount || 0) > 0 && (
              <div className="p-3 rounded-lg bg-[#FEF2F2] border border-[#DC4444]/30 text-[#DC4444] font-medium">
                Warning: This vendor has rejected KYC documents. Replace or verify rejected documents before approving.
              </div>
            )}
            {(approveConfirmVendor.kycSummary?.notUploadedCount || 0) > 0 && (
              <div className="p-3 rounded-lg bg-[#FFFBEB] border border-[#FDE68A] text-[#B45309] font-medium">
                Warning: {approveConfirmVendor.kycSummary.notUploadedCount} mandatory KYC / requested document(s) have not been uploaded yet.
              </div>
            )}

            <div className="flex flex-wrap justify-end gap-2">
              <Button
                type="button"
                variant="outline"
                disabled={approving}
                onClick={() => setApproveConfirmVendor(null)}
              >
                Cancel
              </Button>
              <Button
                type="button"
                variant="success"
                disabled={
                  approving ||
                  (approveConfirmVendor.kycSummary?.rejectedCount || 0) > 0 ||
                  (approveConfirmVendor.kycSummary?.notUploadedCount || 0) > 0
                }
                onClick={confirmApproveVendor}
              >
                {approving ? 'Approving...' : 'Confirm & Approve Vendor'}
              </Button>
            </div>
          </div>
        )}
      </Modal>

      {/* Reason / Reject Document / Request Correction Modal */}
      <Modal
        open={Boolean(actionModal)}
        onClose={() => setActionModal(null)}
        title={
          actionModal?.type === 'DOC_REJECT'
            ? 'Reject KYC Document'
            : actionModal?.type === 'BANK_REJECT'
              ? 'Reject Bank Account Verification'
              : actionModal?.type === 'REJECT'
                ? 'Reject Vendor Application'
                : actionModal?.type === 'CORRECTION'
                  ? 'Request Document / Profile Correction'
                  : 'Suspend Vendor Account'
        }
      >
        <form onSubmit={submitReasonModal} className="space-y-4">
          <p className="text-xs text-[#6F6E65]">
            Target Vendor: <strong className="text-[#25251F]">{actionModal?.vendor?.businessName}</strong>
          </p>

          {actionModal?.type === 'DOC_REJECT' ? (
            <>
              <div>
                <label className="block text-xs font-semibold text-[#25251F] mb-1">
                  Document Name
                </label>
                <input
                  type="text"
                  readOnly
                  value={actionModal.doc?.title || actionModal.doc?.type || ''}
                  className="w-full px-3 py-2 text-xs bg-[#F9F8F4] border border-[#E8E5D9] rounded-lg text-[#25251F] font-semibold"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[#25251F] mb-1.5">
                  Rejection Reason <span className="text-[#DC4444]">*</span>
                </label>
                <div className="flex flex-wrap gap-1.5 mb-2">
                  {DOC_REJECTION_REASONS.map((preset) => {
                    const selected = selectedRejectionPreset === preset;
                    return (
                      <button
                        key={preset}
                        type="button"
                        onClick={() => {
                          setSelectedRejectionPreset(preset);
                          if (preset !== 'Other.') {
                            setReasonText(preset);
                          } else {
                            setReasonText('');
                          }
                        }}
                        className={`px-2.5 py-1 rounded-full text-[11px] font-medium border transition-colors cursor-pointer ${
                          selected
                            ? 'bg-[#1A1A19] text-white border-[#1A1A19]'
                            : 'bg-[#F9F8F4] text-[#25251F] border-[#E8E5D9] hover:border-[#EFD30B]'
                        }`}
                      >
                        {preset}
                      </button>
                    );
                  })}
                </div>
                <textarea
                  required
                  rows={2}
                  value={reasonText}
                  onChange={(e) => setReasonText(e.target.value)}
                  className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
                  placeholder="Select a preset above or enter custom rejection reason..."
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-[#25251F] mb-1">
                  Additional Instructions (Optional)
                </label>
                <textarea
                  rows={2}
                  value={additionalInstructions}
                  onChange={(e) => setAdditionalInstructions(e.target.value)}
                  className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
                  placeholder="e.g., Please upload both front and back pages as a single clear PDF..."
                />
              </div>
            </>
          ) : (
            <>
              {actionModal?.type === 'CORRECTION' &&
                Array.isArray(actionModal.vendor?.documents) &&
                actionModal.vendor.documents.length > 0 && (
                  <div>
                    <label className="block text-xs font-semibold text-[#25251F] mb-1">
                      Document Requiring Correction (Optional)
                    </label>
                    <select
                      value={selectedCorrectionDocId}
                      onChange={(e) => setSelectedCorrectionDocId(e.target.value)}
                      className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
                    >
                      <option value="">General Profile / Multiple Documents</option>
                      {actionModal.vendor.documents.map((d: any) => (
                        <option key={d.id} value={d.id}>
                          {d.title || d.type} ({d.fileName})
                        </option>
                      ))}
                    </select>
                  </div>
                )}

              <div>
                <label className="block text-xs font-semibold text-[#25251F] mb-1">
                  Reason / Instructions (visible to vendor)
                </label>
                <textarea
                  required
                  rows={3}
                  value={reasonText}
                  onChange={(e) => setReasonText(e.target.value)}
                  className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
                  placeholder="Provide clear audit reason or required corrections..."
                />
              </div>
            </>
          )}

          <div className="flex justify-end gap-2">
            <Button type="button" variant="outline" onClick={() => setActionModal(null)}>
              Cancel
            </Button>
            <Button
              type="submit"
              variant={
                actionModal?.type === 'REJECT' ||
                actionModal?.type === 'DOC_REJECT' ||
                actionModal?.type === 'BANK_REJECT'
                  ? 'danger'
                  : 'primary'
              }
            >
              {actionModal?.type === 'DOC_REJECT' ? 'Submit Rejection' : 'Confirm Action'}
            </Button>
          </div>
        </form>
      </Modal>

      {/* Request Additional Document Modal */}
      <Modal
        open={Boolean(requestDocVendor)}
        onClose={() => !submittingRequest && setRequestDocVendor(null)}
        title="Request Additional KYC Document"
      >
        <form onSubmit={submitRequestDocModal} className="space-y-3.5 text-xs">
          <p className="text-[#6F6E65]">
            Vendor: <strong className="text-[#25251F]">{requestDocVendor?.businessName}</strong>
          </p>

          <div>
            <label className="block font-semibold text-[#25251F] mb-1">
              Document Name <span className="text-[#DC4444]">*</span>
            </label>
            <input
              type="text"
              required
              value={reqDocName}
              onChange={(e) => setReqDocName(e.target.value)}
              placeholder="e.g., Factory Ownership Certificate, ISO 9001 Certificate"
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div>
            <label className="block font-semibold text-[#25251F] mb-1">
              Document Description (Optional)
            </label>
            <input
              type="text"
              value={reqDescription}
              onChange={(e) => setReqDescription(e.target.value)}
              placeholder="e.g., Upload proof of factory ownership or lease agreement"
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div>
            <label className="block font-semibold text-[#25251F] mb-1">
              Why This Document Is Required (Optional)
            </label>
            <input
              type="text"
              value={reqReason}
              onChange={(e) => setReqReason(e.target.value)}
              placeholder="e.g., Required for manufacturer verification & plant audit"
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">
                Document Number Required
              </label>
              <select
                value={reqNumRequired ? 'YES' : 'NO'}
                onChange={(e) => setReqNumRequired(e.target.value === 'YES')}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
              >
                <option value="NO">No</option>
                <option value="YES">Yes</option>
              </select>
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">
                Requirement Type
              </label>
              <select
                value={reqIsMandatory ? 'MANDATORY' : 'OPTIONAL'}
                onChange={(e) => setReqIsMandatory(e.target.value === 'MANDATORY')}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
              >
                <option value="MANDATORY">Mandatory</option>
                <option value="OPTIONAL">Optional</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block font-semibold text-[#25251F] mb-1">
              Instructions for Vendor (Optional)
            </label>
            <textarea
              rows={2}
              value={reqInstructions}
              onChange={(e) => setReqInstructions(e.target.value)}
              placeholder="e.g., Upload a clear and valid signed certificate in PDF or image format."
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div>
            <label className="block font-semibold text-[#25251F] mb-1 flex items-center gap-1.5">
              <Calendar className="w-3.5 h-3.5 text-[#6F6E65]" />
              Submission Due Date (Optional)
            </label>
            <input
              type="date"
              value={reqDueDate}
              onChange={(e) => setReqDueDate(e.target.value)}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div className="flex justify-end gap-2 pt-2 border-t border-[#E8E5D9]">
            <Button
              type="button"
              variant="outline"
              disabled={submittingRequest}
              onClick={() => setRequestDocVendor(null)}
            >
              Cancel
            </Button>
            <Button type="submit" variant="primary" disabled={submittingRequest}>
              {submittingRequest ? 'Submitting Request...' : 'Submit Request'}
            </Button>
          </div>
        </form>
      </Modal>

      {/* Remove Additional Document Request Confirmation Modal */}
      <Modal
        open={Boolean(removeDocConfirm)}
        onClose={() => !removingDocRequest && setRemoveDocConfirm(null)}
        title="Remove Additional Document Request"
      >
        {removeDocConfirm && (
          <div className="space-y-4 text-xs">
            <div className="flex items-start gap-2.5 p-3 rounded-lg bg-[#FEF2F2]/70 border border-[#DC4444]/25">
              <AlertCircle className="w-5 h-5 text-[#DC4444] shrink-0 mt-0.5" />
              <div className="space-y-1">
                <p className="font-semibold text-[#25251F]">
                  Are you sure you want to remove this additional document request?
                </p>
                <p className="text-[#6F6E65]">
                  Requested Document:{' '}
                  <strong className="text-[#25251F]">{removeDocConfirm.documentName}</strong>{' '}
                  ({removeDocConfirm.isMandatory ? 'Mandatory' : 'Optional'})
                </p>
                {removeDocConfirm.hasUploadedDoc && (
                  <p className="text-[11px] text-[#6F6E65]">
                    This request already has a submitted document ({removeDocConfirm.docStatus}).
                    Removing the request will safely cancel it from active vendor requirements
                    while preserving the uploaded file and full verification history in Section D &amp; Audit Logs.
                  </p>
                )}
              </div>
            </div>

            <div className="flex flex-wrap justify-end gap-2">
              <Button
                type="button"
                variant="outline"
                disabled={removingDocRequest}
                onClick={() => setRemoveDocConfirm(null)}
              >
                Cancel
              </Button>
              <Button
                type="button"
                variant="danger"
                data-testid="confirm-remove-additional-doc-btn"
                disabled={removingDocRequest}
                onClick={handleConfirmRemoveAdditionalDoc}
              >
                {removingDocRequest ? 'Removing...' : 'Remove'}
              </Button>
            </div>
          </div>
        )}
      </Modal>

      {/* Secure KYC Document Preview Modal */}
      <KycDocumentPreviewModal
        open={Boolean(previewDoc)}
        onClose={() => setPreviewDoc(null)}
        vendorId={selectedDetail?.vendor?.id || ''}
        vendorName={selectedDetail?.vendor?.businessName}
        doc={previewDoc}
        onVerify={(doc) => handleVerifyDoc(selectedDetail.vendor.id, doc.id, 'VERIFIED')}
        onRequestReject={(doc) => openRejectDocModal(selectedDetail.vendor, doc)}
        onDownload={(doc) => handleDownloadDoc(selectedDetail.vendor.id, doc)}
      />
    </div>
  );
};
