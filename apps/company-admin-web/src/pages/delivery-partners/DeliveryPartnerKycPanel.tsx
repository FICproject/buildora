import React, { useEffect, useState } from 'react';
import { CheckCircle2, Eye, FileText, RefreshCw, RotateCcw, ShieldCheck, XCircle } from 'lucide-react';
import { adminApi, formatDateTime } from '../../services/adminApi';
import { Badge, Button, Card, Drawer, Modal, statusBadgeVariant, useToastStore } from '../../components/ui';

const KYC_FILTERS = [
  { value: 'ALL', label: 'All' },
  { value: 'SUBMITTED', label: 'Pending Approval' },
  { value: 'UNDER_REVIEW', label: 'Under Review' },
  { value: 'RESUBMISSION_REQUIRED', label: 'Re-upload Requested' },
  { value: 'APPROVED', label: 'Approved' },
  { value: 'REJECTED', label: 'Rejected' },
];

export const DeliveryPartnerKycPanel: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [filter, setFilter] = useState('ALL');
  const [partners, setPartners] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [selected, setSelected] = useState<any | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const [docPreview, setDocPreview] = useState<{ title: string; url: string; mimeType: string } | null>(null);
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
      const res = await adminApi.getDeliveryPartnerKycList(filter);
      setPartners(Array.isArray(res) ? res : (res?.data || []));
    } catch (err: any) {
      if (!silent) {
        pushToast({ title: 'Failed to load KYC queue', message: err?.message, variant: 'error' });
      }
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadList();
  }, [filter]);

  const openPartnerDetail = async (id: string) => {
    try {
      const res = await adminApi.getDeliveryPartnerKycDetail(id);
      setSelected(res?.data || res || null);
    } catch (err: any) {
      pushToast({ title: 'Unable to load partner details', message: err?.message, variant: 'error' });
    }
  };

  const handleViewDoc = async (partnerId: string, doc: any) => {
    try {
      const blob = await adminApi.fetchDeliveryPartnerDocBlob(partnerId, doc.id);
      const url = URL.createObjectURL(blob);
      setDocPreview({ title: doc.title || doc.docType, url, mimeType: doc.mimeType || blob.type });
    } catch (err: any) {
      pushToast({ title: 'Document Preview Failed', message: err?.message, variant: 'error' });
    }
  };

  const closeDocPreview = () => {
    if (docPreview?.url) URL.revokeObjectURL(docPreview.url);
    setDocPreview(null);
  };

  const handleApproveDoc = async (partnerId: string, doc: any) => {
    setBusyId(doc.id);
    try {
      const res = await adminApi.reviewDeliveryPartnerDocument(partnerId, doc.id, { status: 'APPROVED' });
      setSelected(res?.data || res || null);
      pushToast({ title: 'Document Approved', message: `${doc.title} marked APPROVED.` });
      void loadList(true);
    } catch (err: any) {
      pushToast({ title: 'Approval Failed', message: err?.message, variant: 'error' });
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
      const res = await adminApi.verifyDeliveryPartnerApplication(partnerId, { decision: 'APPROVED' });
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
    <Card
      title="Delivery Partner KYC Verification Requests"
      subtitle="Inspect documents, request targeted re-uploads, and approve verified fleet partners"
      action={
        <Button size="sm" variant="secondary" onClick={() => void loadList()}>
          <RefreshCw className="w-3.5 h-3.5" /> Refresh
        </Button>
      }
    >
      <div className="flex flex-wrap gap-2 mb-4">
        {KYC_FILTERS.map((f) => (
          <button
            key={f.value}
            type="button"
            onClick={() => setFilter(f.value)}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold border transition ${
              filter === f.value
                ? 'bg-[#315E9B] text-white border-[#315E9B]'
                : 'bg-white text-[#4B4A44] border-[#E8E5D9] hover:bg-[#F7F6F1]'
            }`}
          >
            {f.label}
          </button>
        ))}
      </div>

      {loading ? (
        <p className="py-8 text-center text-xs text-[#6F6E65]">Loading KYC verification requests...</p>
      ) : partners.length === 0 ? (
        <p className="py-8 text-center text-xs text-[#6F6E65]">No Delivery Partner KYC requests in this view.</p>
      ) : (
        <div className="divide-y divide-[#E8E5D9] text-xs">
          {partners.map((item) => {
            const partner = item.partner || item;
            const veh = item.vehicleDetails || {};
            const hasResubmitted = (item.documents || []).some(
              (d: any) => d.verificationStatus === 'RESUBMITTED'
            );
            return (
              <div
                key={partner.id}
                className="py-3 flex flex-wrap items-center justify-between gap-3"
              >
                <div className="min-w-0 flex-1 space-y-0.5">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-bold text-sm text-[#1F1F1C]">{partner.fullName}</span>
                    <Badge variant={statusBadgeVariant(item.kycStatus || partner.kycStatus)}>
                      {String(item.kycStatus || partner.kycStatus || 'NOT_SUBMITTED').replace(/_/g, ' ')}
                    </Badge>
                    {hasResubmitted && (
                      <Badge variant="warning">RE-UPLOADED DOC</Badge>
                    )}
                  </div>
                  <p className="text-[#6F6E65]">
                    +91 {partner.phone} • Registered {formatDateTime(partner.createdAt)}
                  </p>
                  <p className="text-[#4B4A44]">
                    {veh.vehicleLabel || veh.vehicleType || 'Vehicle pending'}
                    {veh.registrationNumber ? ` (${veh.registrationNumber})` : ''} • {partner.city}, {partner.state}
                  </p>
                </div>
                <Button size="sm" onClick={() => void openPartnerDetail(partner.id)}>
                  <ShieldCheck className="w-3.5 h-3.5" /> Review KYC
                </Button>
              </div>
            );
          })}
        </div>
      )}

      <Drawer
        open={!!selected}
        onClose={() => setSelected(null)}
        title={selected?.partner?.fullName ? `KYC Review • ${selected.partner.fullName}` : 'KYC Review'}
      >
        {selected && (
          <div className="space-y-4 text-xs">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 bg-[#F7F6F1] p-3 rounded-xl border border-[#E8E5D9]">
              <div>
                <p className="font-bold text-[#315E9B] mb-1">Partner & Address</p>
                <p><strong>Name:</strong> {pInfo.fullName || selected.partner?.fullName}</p>
                <p><strong>Mobile:</strong> +91 {selected.partner?.phone}</p>
                <p><strong>Registered:</strong> {formatDateTime(selected.partner?.createdAt)}</p>
                <p><strong>Address:</strong> {pInfo.residentialAddress || `${selected.partner?.city}, ${selected.partner?.state} - ${selected.partner?.pincode}`}</p>
              </div>
              <div>
                <p className="font-bold text-[#315E9B] mb-1">Vehicle, Identity & Bank</p>
                <p><strong>Vehicle:</strong> {vInfo.vehicleLabel || vInfo.vehicleType || '—'} ({vInfo.registrationNumber || '—'})</p>
                <p><strong>Driving Licence:</strong> {dlInfo.licenceNumberMasked || '—'} (Exp: {dlInfo.expiryDate || '—'})</p>
                <p><strong>Aadhaar / PAN:</strong> {idInfo.aadhaarNumberMasked || '—'} / {idInfo.panNumberMasked || '—'}</p>
                <p><strong>Bank:</strong> {bankInfo.bankName || '—'} ({bankInfo.accountNumberMasked || '—'} • {bankInfo.ifsc || '—'})</p>
              </div>
            </div>

            {reuploadedDocs.length > 0 && (
              <div className="p-3 rounded-xl bg-amber-50 border border-amber-300 space-y-2">
                <p className="font-bold text-amber-900">Re-uploaded Documents Ready for Verification</p>
                {reuploadedDocs.map((doc) => {
                  const prevReason = doc.previousVersions?.[0]?.rejectionReason;
                  return (
                    <div key={`reup-${doc.id}`} className="bg-white p-2.5 rounded-lg border border-amber-200 flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <p className="font-semibold text-[#1F1F1C]">{doc.title} (v{doc.version})</p>
                        {prevReason && <p className="text-amber-800">Previous Reason: {prevReason}</p>}
                        <p className="text-[#6F6E65]">Submitted: {formatDateTime(doc.uploadedAt)}</p>
                      </div>
                      <div className="flex gap-1.5">
                        <Button size="sm" variant="secondary" onClick={() => void handleViewDoc(selected.partner.id, doc)}>
                          <Eye className="w-3.5 h-3.5" /> View
                        </Button>
                        <Button size="sm" disabled={busyId === doc.id} onClick={() => void handleApproveDoc(selected.partner.id, doc)}>
                          <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                        </Button>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}

            <div className="space-y-2">
              <p className="font-bold text-sm text-[#1F1F1C]">Uploaded Documents ({docs.length})</p>
              {docs.length === 0 ? (
                <p className="text-[#6F6E65]">No documents uploaded yet.</p>
              ) : (
                docs.map((doc) => (
                  <div key={doc.id} className="p-3 rounded-xl border border-[#E8E5D9] bg-white space-y-2">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <div className="flex items-center gap-2">
                          <FileText className="w-4 h-4 text-[#315E9B]" />
                          <span className="font-semibold text-[#1F1F1C]">{doc.title}</span>
                          <Badge variant={statusBadgeVariant(doc.verificationStatus)}>
                            {String(doc.verificationStatus).replace(/_/g, ' ')}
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
                        <Button size="sm" variant="secondary" onClick={() => void handleViewDoc(selected.partner.id, doc)}>
                          <Eye className="w-3.5 h-3.5" /> View Document
                        </Button>
                        {doc.verificationStatus !== 'APPROVED' && (
                          <Button
                            size="sm"
                            disabled={busyId === doc.id}
                            onClick={() => void handleApproveDoc(selected.partner.id, doc)}
                          >
                            <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                          </Button>
                        )}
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

      <Modal open={!!docPreview} onClose={closeDocPreview} title={docPreview?.title || 'Document Preview'}>
        {docPreview && (
          <div className="space-y-3">
            {docPreview.mimeType.includes('pdf') ? (
              <iframe src={docPreview.url} title={docPreview.title} className="w-full h-[65vh] rounded-lg border" />
            ) : (
              <img src={docPreview.url} alt={docPreview.title} className="max-h-[65vh] w-full object-contain rounded-lg border" />
            )}
          </div>
        )}
      </Modal>

      <Modal
        open={!!reasonModal}
        onClose={() => setReasonModal(null)}
        title={reasonModal?.mode === 'DOC_REUPLOAD' ? `Request Re-upload • ${reasonModal.docTitle}` : 'Reject Delivery Partner Application'}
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
    </Card>
  );
};
