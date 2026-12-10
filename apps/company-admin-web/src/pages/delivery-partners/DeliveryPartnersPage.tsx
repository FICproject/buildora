import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  Download,
  Eye,
  FileText,
  RefreshCw,
  RotateCcw,
  Search,
  ShieldCheck,
  XCircle,
  ZoomIn,
  ZoomOut,
} from 'lucide-react';
import { adminApi, formatDateTime } from '../../services/adminApi';
import {
  Badge,
  Button,
  Card,
  Drawer,
  Modal,
  PageHeader,
  statusBadgeVariant,
  useToastStore,
} from '../../components/ui';

type FilterOption =
  | 'ALL'
  | 'PENDING_APPROVAL'
  | 'REUPLOAD_REQUIRED'
  | 'APPROVED'
  | 'REJECTED'
  | 'ACTIVE'
  | 'SUSPENDED';

const FILTERS: { value: FilterOption; label: string }[] = [
  { value: 'ALL', label: 'All' },
  { value: 'PENDING_APPROVAL', label: 'Pending Approval' },
  { value: 'REUPLOAD_REQUIRED', label: 'Re-upload Required' },
  { value: 'APPROVED', label: 'Approved' },
  { value: 'REJECTED', label: 'Rejected' },
  { value: 'ACTIVE', label: 'Active' },
  { value: 'SUSPENDED', label: 'Suspended' },
];

const PAGE_SIZE = 10;

function formatDocStatusLabel(status?: string): string {
  const s = String(status || 'PENDING').toUpperCase();
  if (s === 'RESUBMITTED') return 'Re-uploaded – Pending Review';
  if (s === 'REUPLOAD_REQUIRED') return 'Re-upload Required';
  return s.replace(/_/g, ' ');
}

export const DeliveryPartnersPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [partners, setPartners] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<FilterOption>('ALL');
  const [page, setPage] = useState(1);

  const [selected, setSelected] = useState<any | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const [docPreview, setDocPreview] = useState<{
    title: string;
    fileName: string;
    url: string;
    mimeType: string;
  } | null>(null);
  const [zoom, setZoom] = useState(1);

  const [reasonModal, setReasonModal] = useState<{
    mode: 'DOC_REUPLOAD' | 'APP_REJECT';
    partnerId: string;
    docId?: string;
    docTitle?: string;
  } | null>(null);
  const [reasonText, setReasonText] = useState('');

  const loadList = async (silent = false) => {
    if (!silent) setLoading(true);
    try {
      const res = await adminApi.getDeliveryPartnerKycList('ALL');
      const list = Array.isArray(res) ? res : (res?.data || []);
      setPartners(list);
    } catch (err: any) {
      if (!silent) {
        pushToast({
          title: 'Failed to load Delivery Partners',
          message: err?.message,
          variant: 'error',
        });
      }
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadList();
  }, []);

  const kpis = useMemo(() => {
    let pending = 0;
    let reupload = 0;
    let approved = 0;
    let rejected = 0;
    for (const item of partners) {
      const kyc = String(item.kycStatus || item.partner?.kycStatus || '').toUpperCase();
      if (kyc === 'SUBMITTED' || kyc === 'UNDER_REVIEW') pending += 1;
      else if (kyc === 'RESUBMISSION_REQUIRED') reupload += 1;
      else if (kyc === 'APPROVED' || kyc === 'VERIFIED') approved += 1;
      else if (kyc === 'REJECTED') rejected += 1;
    }
    return {
      total: partners.length,
      pending,
      reupload,
      approved,
      rejected,
    };
  }, [partners]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return partners.filter((item) => {
      const p = item.partner || item;
      const kyc = String(item.kycStatus || p.kycStatus || '').toUpperCase();
      const acct = String(item.accountStatus || p.status || '').toUpperCase();

      if (filter === 'PENDING_APPROVAL' && kyc !== 'SUBMITTED' && kyc !== 'UNDER_REVIEW') {
        return false;
      }
      if (filter === 'REUPLOAD_REQUIRED' && kyc !== 'RESUBMISSION_REQUIRED') {
        return false;
      }
      if (filter === 'APPROVED' && kyc !== 'APPROVED' && kyc !== 'VERIFIED') {
        return false;
      }
      if (filter === 'REJECTED' && kyc !== 'REJECTED') {
        return false;
      }
      if (filter === 'ACTIVE' && acct !== 'ACTIVE' && acct !== 'APPROVED') {
        return false;
      }
      if (filter === 'SUSPENDED' && acct !== 'SUSPENDED') {
        return false;
      }

      if (q) {
        const name = String(p.fullName || '').toLowerCase();
        const phone = String(p.phone || '').toLowerCase();
        if (!name.includes(q) && !phone.includes(q)) return false;
      }
      return true;
    });
  }, [partners, filter, search]);

  const totalPages = Math.max(1, Math.ceil(filtered.length / PAGE_SIZE));
  const safePage = Math.min(page, totalPages);
  const pageItems = filtered.slice((safePage - 1) * PAGE_SIZE, safePage * PAGE_SIZE);

  useEffect(() => {
    setPage(1);
  }, [filter, search]);

  const openPartnerDetail = async (id: string) => {
    try {
      const res = await adminApi.getDeliveryPartnerKycDetail(id);
      setSelected(res?.data || res || null);
    } catch (err: any) {
      pushToast({
        title: 'Unable to load partner details',
        message: err?.message,
        variant: 'error',
      });
    }
  };

  const handleViewDoc = async (partnerId: string, doc: any) => {
    try {
      const blob = await adminApi.fetchDeliveryPartnerDocBlob(partnerId, doc.id);
      const url = URL.createObjectURL(blob);
      setZoom(1);
      setDocPreview({
        title: doc.title || doc.docType,
        fileName: doc.fileName || 'document',
        url,
        mimeType: doc.mimeType || blob.type,
      });
    } catch (err: any) {
      pushToast({ title: 'Document Preview Failed', message: err?.message, variant: 'error' });
    }
  };

  const closeDocPreview = () => {
    if (docPreview?.url) URL.revokeObjectURL(docPreview.url);
    setDocPreview(null);
    setZoom(1);
  };

  const handleApproveDoc = async (partnerId: string, doc: any) => {
    setBusyId(doc.id);
    try {
      const res = await adminApi.reviewDeliveryPartnerDocument(partnerId, doc.id, {
        status: 'APPROVED',
      });
      setSelected(res?.data || res || null);
      pushToast({ title: 'Document Approved', message: `${doc.title} marked APPROVED.` });
      void loadList(true);
    } catch (err: any) {
      pushToast({ title: 'Approval Failed', message: err?.message, variant: 'error' });
    } finally {
      setBusyId(null);
    }
  };

  const handleBulkApproveDocs = async (partnerId: string) => {
    const pendingDocs = (selected?.documents || []).filter(
      (d: any) => d.verificationStatus !== 'APPROVED'
    );
    if (pendingDocs.length === 0) return;
    setBusyId(`bulk-${partnerId}`);
    try {
      let latest: any = selected;
      for (const doc of pendingDocs) {
        const res = await adminApi.reviewDeliveryPartnerDocument(partnerId, doc.id, {
          status: 'APPROVED',
        });
        latest = res?.data || res || latest;
      }
      setSelected(latest);
      pushToast({
        title: 'Bulk Approve Complete',
        message: `${pendingDocs.length} document(s) approved.`,
      });
      void loadList(true);
    } catch (err: any) {
      pushToast({ title: 'Bulk Approve Failed', message: err?.message, variant: 'error' });
    } finally {
      setBusyId(null);
    }
  };

  const submitReasonAction = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!reasonModal || !reasonText.trim()) return;
    setBusyId(reasonModal.docId || reasonModal.partnerId);
    try {
      if (reasonModal.mode === 'DOC_REUPLOAD' && reasonModal.docId) {
        const res = await adminApi.reviewDeliveryPartnerDocument(
          reasonModal.partnerId,
          reasonModal.docId,
          { status: 'REUPLOAD_REQUIRED', rejectionReason: reasonText.trim() }
        );
        setSelected(res?.data || res || null);
        pushToast({
          title: 'Re-upload Requested',
          message: `Partner notified to re-upload ${reasonModal.docTitle || 'document'}.`,
        });
      } else {
        const res = await adminApi.verifyDeliveryPartnerApplication(reasonModal.partnerId, {
          decision: 'REJECTED',
          reason: reasonText.trim(),
        });
        setSelected(res?.data || res || null);
        pushToast({ title: 'Application Rejected', message: 'Delivery Partner notified.' });
      }
      setReasonModal(null);
      setReasonText('');
      void loadList(true);
    } catch (err: any) {
      pushToast({ title: 'Action Failed', message: err?.message, variant: 'error' });
    } finally {
      setBusyId(null);
    }
  };

  const handleApproveApplication = async (partnerId: string) => {
    setBusyId(partnerId);
    try {
      const res = await adminApi.verifyDeliveryPartnerApplication(partnerId, {
        decision: 'APPROVED',
      });
      setSelected(res?.data || res || null);
      pushToast({
        title: 'Partner Approved & Activated',
        message: 'Delivery Partner account is now ACTIVE for dispatch.',
      });
      void loadList(true);
    } catch (err: any) {
      pushToast({
        title: 'Cannot Approve Application',
        message: err?.message || 'All mandatory documents must be verified first.',
        variant: 'error',
      });
    } finally {
      setBusyId(null);
    }
  };

  const ob = selected?.onboarding || {};
  const pInfo = ob.personalInfo || selected?.personalInfo || selected?.partner || {};
  const vInfo = ob.vehicleDetails || selected?.vehicleDetails || {};
  const idInfo = ob.identityInfo || selected?.identityInfo || {};
  const dlInfo = ob.drivingLicence || selected?.drivingLicence || {};
  const bankInfo = ob.bankDetails || selected?.bankDetails || {};
  const docs: any[] = selected?.documents || [];
  const reuploadedDocs = docs.filter((d) => d.verificationStatus === 'RESUBMITTED');

  return (
    <div className="space-y-5">
      <PageHeader
        title="Delivery Partners"
        description="Manage Delivery Partner registrations, inspect KYC documents, request re-uploads, and approve accounts."
        actions={
          <Button size="sm" variant="secondary" onClick={() => void loadList()}>
            <RefreshCw className="w-3.5 h-3.5" /> Refresh
          </Button>
        }
      />

      {/* KPI Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3">
        {[
          { label: 'Total Delivery Partners', value: kpis.total, tone: 'text-[#1F1F1C]' },
          { label: 'Pending Approvals', value: kpis.pending, tone: 'text-[#315E9B]' },
          { label: 'Re-upload Required', value: kpis.reupload, tone: 'text-amber-700' },
          { label: 'Approved', value: kpis.approved, tone: 'text-emerald-700' },
          { label: 'Rejected', value: kpis.rejected, tone: 'text-red-700' },
        ].map((kpi) => (
          <div
            key={kpi.label}
            className="bg-white rounded-xl border border-[#E8E5D9] p-4 shadow-xs"
          >
            <p className="text-xs font-medium text-[#6F6E65]">{kpi.label}</p>
            <p className={`text-2xl font-extrabold mt-1 ${kpi.tone}`}>{kpi.value}</p>
          </div>
        ))}
      </div>

      {/* Partner List */}
      <Card
        title="Registered Delivery Partners"
        subtitle={`${filtered.length} partner(s) matching current filters`}
      >
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-4">
          <div className="relative w-full sm:w-72">
            <Search className="w-4 h-4 text-[#6F6E65] absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search name or mobile number..."
              className="w-full pl-9 pr-3 py-1.5 text-xs rounded-lg border border-[#D7D4C5] focus:outline-none focus:border-[#315E9B]"
            />
          </div>
          <div className="flex flex-wrap gap-1.5">
            {FILTERS.map((f) => (
              <button
                key={f.value}
                type="button"
                onClick={() => setFilter(f.value)}
                className={`px-2.5 py-1 rounded-lg text-xs font-semibold border transition ${
                  filter === f.value
                    ? 'bg-[#315E9B] text-white border-[#315E9B]'
                    : 'bg-white text-[#4B4A44] border-[#E8E5D9] hover:bg-[#F7F6F1]'
                }`}
              >
                {f.label}
              </button>
            ))}
          </div>
        </div>

        {loading ? (
          <p className="py-8 text-center text-xs text-[#6F6E65]">Loading delivery partners...</p>
        ) : pageItems.length === 0 ? (
          <p className="py-8 text-center text-xs text-[#6F6E65]">
            No delivery partners match the selected filter.
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs border-collapse">
              <thead>
                <tr className="border-b border-[#E8E5D9] text-[#6F6E65]">
                  <th className="py-2.5 pr-3 font-semibold">Partner Name</th>
                  <th className="py-2.5 pr-3 font-semibold">Mobile Number</th>
                  <th className="py-2.5 pr-3 font-semibold">City</th>
                  <th className="py-2.5 pr-3 font-semibold">Vehicle Type</th>
                  <th className="py-2.5 pr-3 font-semibold">Registration Date</th>
                  <th className="py-2.5 pr-3 font-semibold">KYC Status</th>
                  <th className="py-2.5 pr-3 font-semibold">Account Status</th>
                  <th className="py-2.5 text-right font-semibold">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9]">
                {pageItems.map((item) => {
                  const p = item.partner || item;
                  const veh = item.onboarding?.vehicleDetails || item.vehicleDetails || {};
                  const kycStatus = String(item.kycStatus || p.kycStatus || 'NOT_SUBMITTED');
                  const acctStatus = String(item.accountStatus || p.status || 'KYC_PENDING');
                  const hasResubmitted = (item.documents || []).some(
                    (d: any) => d.verificationStatus === 'RESUBMITTED'
                  );
                  return (
                    <tr key={p.id} className="hover:bg-[#FAF9F5]">
                      <td className="py-3 pr-3 font-semibold text-[#1F1F1C]">
                        <div>{p.fullName}</div>
                        {hasResubmitted && (
                          <span className="inline-block mt-0.5 text-[10px] font-bold text-amber-800 bg-amber-100 px-1.5 py-0.5 rounded">
                            Re-uploaded – Pending Review
                          </span>
                        )}
                      </td>
                      <td className="py-3 pr-3 text-[#4B4A44]">+91 {p.phone}</td>
                      <td className="py-3 pr-3 text-[#4B4A44]">{p.city || '—'}</td>
                      <td className="py-3 pr-3 text-[#4B4A44]">
                        {veh.vehicleLabel || veh.vehicleType || '—'}
                      </td>
                      <td className="py-3 pr-3 text-[#6F6E65]">
                        {formatDateTime(p.createdAt)}
                      </td>
                      <td className="py-3 pr-3">
                        <Badge variant={statusBadgeVariant(kycStatus)}>
                          {kycStatus.replace(/_/g, ' ')}
                        </Badge>
                      </td>
                      <td className="py-3 pr-3">
                        <Badge variant={statusBadgeVariant(acctStatus)}>
                          {acctStatus.replace(/_/g, ' ')}
                        </Badge>
                      </td>
                      <td className="py-3 text-right">
                        <Button size="sm" onClick={() => void openPartnerDetail(p.id)}>
                          <ShieldCheck className="w-3.5 h-3.5" /> View / Review
                        </Button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}

        {totalPages > 1 && (
          <div className="flex items-center justify-between pt-4 mt-2 border-t border-[#E8E5D9] text-xs">
            <span className="text-[#6F6E65]">
              Page {safePage} of {totalPages}
            </span>
            <div className="flex gap-2">
              <Button
                size="sm"
                variant="secondary"
                disabled={safePage <= 1}
                onClick={() => setPage((p) => Math.max(1, p - 1))}
              >
                Previous
              </Button>
              <Button
                size="sm"
                variant="secondary"
                disabled={safePage >= totalPages}
                onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
              >
                Next
              </Button>
            </div>
          </div>
        )}
      </Card>

      {/* Partner Details & Document Verification Drawer */}
      <Drawer
        open={!!selected}
        onClose={() => setSelected(null)}
        title={
          selected?.partner?.fullName
            ? `Delivery Partner • ${selected.partner.fullName}`
            : 'Delivery Partner Review'
        }
      >
        {selected && (
          <div className="space-y-4 text-xs">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 bg-[#F7F6F1] p-3.5 rounded-xl border border-[#E8E5D9]">
              <div className="space-y-1">
                <p className="font-bold text-[#315E9B]">Personal Details</p>
                <p><strong>Full Name:</strong> {pInfo.fullName || selected.partner?.fullName}</p>
                <p><strong>Mobile:</strong> +91 {selected.partner?.phone}</p>
                <p><strong>Email:</strong> {pInfo.email || selected.partner?.email || '—'}</p>
                <p><strong>DOB / Gender:</strong> {pInfo.dateOfBirth || '—'} • {pInfo.gender || '—'}</p>
              </div>
              <div className="space-y-1">
                <p className="font-bold text-[#315E9B]">Address Details</p>
                <p><strong>State / City:</strong> {pInfo.state || selected.partner?.state || '—'}, {pInfo.city || selected.partner?.city || '—'}</p>
                <p><strong>PIN Code:</strong> {pInfo.pincode || selected.partner?.pincode || '—'}</p>
                <p><strong>Full Address:</strong> {pInfo.residentialAddress || '—'}</p>
              </div>
              <div className="space-y-1">
                <p className="font-bold text-[#315E9B]">Vehicle Details</p>
                <p><strong>Vehicle Type:</strong> {vInfo.vehicleLabel || vInfo.vehicleType || '—'}</p>
                <p><strong>Registration No:</strong> {vInfo.registrationNumber || '—'}</p>
                <p><strong>Driving Licence:</strong> {dlInfo.licenceNumberMasked || '—'}</p>
                <p><strong>Licence Expiry:</strong> {dlInfo.expiryDate || '—'}</p>
              </div>
              <div className="space-y-1">
                <p className="font-bold text-[#315E9B]">Identity & Bank Status</p>
                <p><strong>Aadhaar:</strong> {idInfo.aadhaarNumberMasked || '—'}</p>
                <p><strong>PAN:</strong> {idInfo.panNumberMasked || '—'}</p>
                <p><strong>Bank:</strong> {bankInfo.bankName || '—'} ({bankInfo.accountNumberMasked || '—'})</p>
                <p><strong>IFSC:</strong> {bankInfo.ifsc || '—'}</p>
              </div>
            </div>

            {reuploadedDocs.length > 0 && (
              <div className="p-3 rounded-xl bg-amber-50 border border-amber-300 space-y-2">
                <p className="font-bold text-amber-900">
                  Re-uploaded – Pending Review ({reuploadedDocs.length})
                </p>
                {reuploadedDocs.map((doc) => {
                  const prevReason = doc.previousVersions?.[0]?.rejectionReason;
                  return (
                    <div
                      key={`reup-${doc.id}`}
                      className="bg-white p-2.5 rounded-lg border border-amber-200 flex flex-wrap items-center justify-between gap-2"
                    >
                      <div>
                        <p className="font-semibold text-[#1F1F1C]">
                          {doc.title} (v{doc.version})
                        </p>
                        {prevReason && (
                          <p className="text-amber-800">Previous Reason: {prevReason}</p>
                        )}
                        <p className="text-[#6F6E65]">
                          Re-uploaded: {formatDateTime(doc.uploadedAt)}
                        </p>
                      </div>
                      <div className="flex gap-1.5">
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => void handleViewDoc(selected.partner.id, doc)}
                        >
                          <Eye className="w-3.5 h-3.5" /> Preview
                        </Button>
                        <Button
                          size="sm"
                          disabled={busyId === doc.id}
                          onClick={() => void handleApproveDoc(selected.partner.id, doc)}
                        >
                          <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                        </Button>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}

            <div className="space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <p className="font-bold text-sm text-[#1F1F1C]">
                  KYC Documents ({docs.length})
                </p>
                {docs.some((d) => d.verificationStatus !== 'APPROVED') && (
                  <Button
                    size="sm"
                    disabled={busyId === `bulk-${selected.partner.id}`}
                    onClick={() => void handleBulkApproveDocs(selected.partner.id)}
                  >
                    <CheckCircle2 className="w-3.5 h-3.5" /> Bulk Approve
                  </Button>
                )}
              </div>
              {docs.length === 0 ? (
                <p className="text-[#6F6E65]">No documents uploaded yet.</p>
              ) : (
                docs.map((doc) => (
                  <div
                    key={doc.id}
                    className="p-3 rounded-xl border border-[#E8E5D9] bg-white space-y-2"
                  >
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <div className="flex flex-wrap items-center gap-2">
                          <FileText className="w-4 h-4 text-[#315E9B]" />
                          <span className="font-semibold text-[#1F1F1C]">{doc.title}</span>
                          <Badge variant={statusBadgeVariant(doc.verificationStatus)}>
                            {formatDocStatusLabel(doc.verificationStatus)}
                          </Badge>
                        </div>
                        <p className="text-[#6F6E65] mt-0.5">
                          v{doc.version || 1} • {doc.fileName} • {formatDateTime(doc.uploadedAt)}
                        </p>
                        {doc.rejectionReason && (
                          <p className="text-red-700 mt-0.5">Reason: {doc.rejectionReason}</p>
                        )}
                      </div>
                      <div className="flex flex-wrap gap-1.5">
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => void handleViewDoc(selected.partner.id, doc)}
                        >
                          <Eye className="w-3.5 h-3.5" /> Preview
                        </Button>
                        {doc.verificationStatus !== 'APPROVED' && (
                          <>
                            <Button
                              size="sm"
                              disabled={busyId === doc.id}
                              onClick={() => void handleApproveDoc(selected.partner.id, doc)}
                            >
                              <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                            </Button>
                            <Button
                              size="sm"
                              variant="secondary"
                              disabled={busyId === doc.id}
                              onClick={() => {
                                setReasonText('');
                                setReasonModal({
                                  mode: 'DOC_REUPLOAD',
                                  partnerId: selected.partner.id,
                                  docId: doc.id,
                                  docTitle: doc.title,
                                });
                              }}
                            >
                              <RotateCcw className="w-3.5 h-3.5" /> Request Re-upload
                            </Button>
                          </>
                        )}
                      </div>
                    </div>
                  </div>
                ))
              )}
            </div>

            <div className="pt-3 border-t border-[#E8E5D9] flex flex-wrap justify-end gap-2">
              <Button
                variant="secondary"
                disabled={busyId === selected.partner.id}
                onClick={() => {
                  setReasonText('');
                  setReasonModal({ mode: 'APP_REJECT', partnerId: selected.partner.id });
                }}
              >
                <XCircle className="w-4 h-4" /> Reject Application
              </Button>
              <Button
                variant="accent"
                disabled={busyId === selected.partner.id}
                onClick={() => void handleApproveApplication(selected.partner.id)}
              >
                <ShieldCheck className="w-4 h-4" /> Approve Application
              </Button>
            </div>
          </div>
        )}
      </Drawer>

      {/* Zoomable Document Preview & Download Modal */}
      <Modal
        open={!!docPreview}
        onClose={closeDocPreview}
        title={docPreview?.title || 'Document Preview'}
      >
        {docPreview && (
          <div className="space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              {!docPreview.mimeType.includes('pdf') ? (
                <div className="flex items-center gap-1.5">
                  <Button
                    size="sm"
                    variant="secondary"
                    onClick={() => setZoom((z) => Math.max(0.5, Number((z - 0.25).toFixed(2))))}
                  >
                    <ZoomOut className="w-3.5 h-3.5" /> Zoom Out
                  </Button>
                  <span className="text-xs font-semibold px-2">{Math.round(zoom * 100)}%</span>
                  <Button
                    size="sm"
                    variant="secondary"
                    onClick={() => setZoom((z) => Math.min(3, Number((z + 0.25).toFixed(2))))}
                  >
                    <ZoomIn className="w-3.5 h-3.5" /> Zoom In
                  </Button>
                </div>
              ) : (
                <span className="text-xs text-[#6F6E65]">{docPreview.fileName}</span>
              )}
              <a
                href={docPreview.url}
                download={docPreview.fileName}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold border border-[#E8E5D9] hover:bg-[#F7F6F1]"
              >
                <Download className="w-3.5 h-3.5" /> Download
              </a>
            </div>
            {docPreview.mimeType.includes('pdf') ? (
              <iframe
                src={docPreview.url}
                title={docPreview.title}
                className="w-full h-[65vh] rounded-lg border"
              />
            ) : (
              <div className="max-h-[65vh] overflow-auto rounded-lg border bg-[#FAF9F5] p-2 flex justify-center">
                <img
                  src={docPreview.url}
                  alt={docPreview.title}
                  style={{ transform: `scale(${zoom})`, transformOrigin: 'top center' }}
                  className="max-h-[60vh] object-contain transition-transform"
                />
              </div>
            )}
          </div>
        )}
      </Modal>

      <Modal
        open={!!reasonModal}
        onClose={() => setReasonModal(null)}
        title={
          reasonModal?.mode === 'DOC_REUPLOAD'
            ? `Request Re-upload • ${reasonModal.docTitle}`
            : 'Reject Delivery Partner Application'
        }
      >
        <form onSubmit={submitReasonAction} className="space-y-3">
          <textarea
            required
            rows={3}
            value={reasonText}
            onChange={(e) => setReasonText(e.target.value)}
            placeholder="Enter clear reason for the Delivery Partner..."
            className="w-full rounded-xl border border-[#D7D4C5] p-2.5 text-xs"
          />
          <div className="flex justify-end gap-2">
            <Button type="button" variant="secondary" onClick={() => setReasonModal(null)}>
              Cancel
            </Button>
            <Button type="submit" disabled={!reasonText.trim() || !!busyId}>
              Submit
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
