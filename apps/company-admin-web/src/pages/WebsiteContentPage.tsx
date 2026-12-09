import React, { useEffect, useMemo, useState } from 'react';
import {
  Globe,
  Eye,
  UploadCloud,
  BookOpen,
  Plus,
  CheckCircle2,
  XCircle,
  MessageSquareWarning,
  Monitor,
  Smartphone,
  Clock,
  ArrowUp,
  ArrowDown,
  History,
  Image as ImageIcon,
} from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import { PageHeader, Card, Badge, Button, Modal, statusBadgeVariant, useToastStore } from '../components/ui';

const ALLOWED_WEBSITE_CONTENT_TYPES = new Set(['ANNOUNCEMENT', 'BANNER']);

const BANNER_SPEC_RULES = {
  DESKTOP: {
    label: 'Desktop Hero Banner',
    recommended: '1280 × 800 px (16:10)',
    minWidth: 800,
    minHeight: 500,
    maxWidth: 3840,
    maxHeight: 2400,
    minRatio: 1.4,
    maxRatio: 1.95,
    aspectLabel: '16:10 (1.40:1 – 1.95:1)',
  },
  MOBILE: {
    label: 'Mobile Hero Banner',
    recommended: '1080 × 600 px (16:9 / 1.8:1)',
    minWidth: 720,
    minHeight: 400,
    maxWidth: 2560,
    maxHeight: 1440,
    minRatio: 1.5,
    maxRatio: 2.15,
    aspectLabel: '16:9 / 1.8:1 (1.50:1 – 2.15:1)',
  },
} as const;

const MAX_BANNER_BYTES = 2 * 1024 * 1024;

function validateClientBannerFile(
  file: File,
  variant: 'DESKTOP' | 'MOBILE'
): Promise<{ width: number; height: number }> {
  return new Promise((resolve, reject) => {
    const ext = file.name.split('.').pop()?.toLowerCase() || '';
    const allowedExt = ['jpg', 'jpeg', 'png', 'webp'];
    const allowedMime = ['image/jpeg', 'image/jpg', 'image/png', 'image/webp'];
    if (!allowedExt.includes(ext) && !allowedMime.includes(file.type.toLowerCase())) {
      reject(new Error(`Unsupported format "${file.name}". Allowed: WebP, JPEG, PNG.`));
      return;
    }
    if (file.size <= 0) {
      reject(new Error('Image file is empty.'));
      return;
    }
    if (file.size > MAX_BANNER_BYTES) {
      reject(new Error('Banner image file size must not exceed 2 MB.'));
      return;
    }

    const spec = BANNER_SPEC_RULES[variant];
    const objectUrl = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      URL.revokeObjectURL(objectUrl);
      const { naturalWidth: w, naturalHeight: h } = img;
      if (w < spec.minWidth || h < spec.minHeight) {
        reject(
          new Error(
            `${spec.label} (${w}×${h}px) is below minimum resolution (${spec.minWidth}×${spec.minHeight}px; recommended ${spec.recommended}).`
          )
        );
        return;
      }
      if (w > spec.maxWidth || h > spec.maxHeight) {
        reject(new Error(`${spec.label} (${w}×${h}px) exceeds max resolution (${spec.maxWidth}×${spec.maxHeight}px).`));
        return;
      }
      const ratio = w / h;
      if (ratio < spec.minRatio || ratio > spec.maxRatio) {
        reject(
          new Error(
            `${spec.label} aspect ratio (${ratio.toFixed(2)}:1) must be within ${spec.aspectLabel}. Recommended: ${spec.recommended}.`
          )
        );
        return;
      }
      resolve({ width: w, height: h });
    };
    img.onerror = () => {
      URL.revokeObjectURL(objectUrl);
      reject(new Error('Unable to decode image file. Please choose a valid JPG, PNG, or WebP image.'));
    };
    img.src = objectUrl;
  });
}

const INITIAL_CONTENT_FORM = {
  contentType: 'BANNER',
  title: '',
  subtitle: '',
  badge: '',
  ctaLabel: '',
  ctaUrl: '/products',
  desktopImageUrl: '',
  mobileImageUrl: '',
  imageUrl: '',
  startDate: '',
  endDate: '',
  position: 1,
  isActive: true,
};

export const WebsiteContentPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [tab, setTab] = useState<'CMS' | 'APPROVALS' | 'KNOWLEDGE' | 'FAQS'>('CMS');
  const [cmsFilter, setCmsFilter] = useState<'ALL' | 'BANNER' | 'ANNOUNCEMENT'>('ALL');
  const [approvalFilter, setApprovalFilter] = useState<'PENDING' | 'CHANGES_REQUESTED' | 'REJECTED' | 'APPROVED' | 'ALL'>('PENDING');
  const [items, setItems] = useState<any[]>([]);
  const [knowledge, setKnowledge] = useState<{ articles: any[]; faqs: any[] }>({
    articles: [],
    faqs: [],
  });
  const [previewItem, setPreviewItem] = useState<any>(null);
  const [previewMode, setPreviewMode] = useState<'DESKTOP' | 'MOBILE'>('DESKTOP');
  const [auditItem, setAuditItem] = useState<any>(null);
  const [createModal, setCreateModal] = useState(false);
  const [editingContentId, setEditingContentId] = useState<string | null>(null);
  const [form, setForm] = useState(INITIAL_CONTENT_FORM);
  const [uploadingSlot, setUploadingSlot] = useState<'DESKTOP' | 'MOBILE' | null>(null);

  const [reviewActionModal, setReviewActionModal] = useState<{
    mode: 'REJECT' | 'CHANGES_REQUESTED';
    item: any;
  } | null>(null);
  const [reviewNotes, setReviewNotes] = useState('');
  const [submittingReview, setSubmittingReview] = useState(false);

  const [khModal, setKhModal] = useState(false);
  const [editingKhId, setEditingKhId] = useState<string | null>(null);
  const [khForm, setKhForm] = useState({
    title: '',
    category: 'Structural Engineering',
    summary: '',
    content: '',
    imageUrl: '',
  });

  const [faqModal, setFaqModal] = useState(false);
  const [editingFaqId, setEditingFaqId] = useState<string | null>(null);
  const [faqForm, setFaqForm] = useState({
    question: '',
    answer: '',
    category: 'Delivery & Pricing',
  });

  const loadData = async () => {
    const [cms, kh] = await Promise.all([adminApi.getContent(), adminApi.getKnowledgeHub()]);
    setItems(cms || []);
    setKnowledge(kh || { articles: [], faqs: [] });
  };

  useEffect(() => {
    loadData();
  }, []);

  const handlePublish = async (id: string) => {
    try {
      await adminApi.publishContent(id);
      pushToast({
        title: 'Published to Customer Website & Mobile App',
        message: 'Storefront `/api/v1/content/storefront` and `/api/v1/config/store` now serve this update.',
      });
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Publish Failed', message: err.message, variant: 'error' });
    }
  };

  const handleUnpublish = async (id: string) => {
    try {
      await adminApi.unpublishContent(id);
      pushToast({ title: 'Unpublished from Storefront', variant: 'info' });
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Unpublish Failed', message: err.message, variant: 'error' });
    }
  };

  const handleApproveVendorBanner = async (item: any, publishNow: boolean) => {
    try {
      await adminApi.approveContent(item.id, { publishNow });
      pushToast({
        title: publishNow ? 'Vendor Banner Approved & Published' : 'Vendor Banner Approved',
        message: publishNow
          ? `"${item.title}" is now live on Customer Website & Mobile App.`
          : `"${item.title}" approved as ready to publish.`,
      });
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Approval Failed', message: err.message, variant: 'error' });
    }
  };

  const handleUploadBannerFile = async (file: File | undefined, variant: 'DESKTOP' | 'MOBILE') => {
    if (!file) return;
    setUploadingSlot(variant);
    try {
      const dims = await validateClientBannerFile(file, variant);
      const uploaded = await adminApi.uploadBannerImage(file, variant);
      setForm((prev) => ({
        ...prev,
        ...(variant === 'DESKTOP'
          ? { desktopImageUrl: uploaded.url, imageUrl: uploaded.url }
          : { mobileImageUrl: uploaded.url }),
      }));
      pushToast({
        title: `${variant === 'DESKTOP' ? 'Desktop' : 'Mobile'} Banner Uploaded`,
        message: `${dims.width}×${dims.height}px verified and stored.`,
      });
    } catch (err: any) {
      pushToast({ title: 'Banner Image Invalid', message: err.message, variant: 'error' });
    } finally {
      setUploadingSlot(null);
    }
  };

  const handleMoveBannerOrder = async (item: any, direction: -1 | 1) => {
    const banners = items
      .filter((x) => x.contentType === 'BANNER')
      .sort((a, b) => Number(a.position ?? 999) - Number(b.position ?? 999));
    const idx = banners.findIndex((b) => b.id === item.id);
    const swapIdx = idx + direction;
    if (idx < 0 || swapIdx < 0 || swapIdx >= banners.length) return;
    const reordered = [...banners];
    const [moved] = reordered.splice(idx, 1);
    reordered.splice(swapIdx, 0, moved);
    try {
      await adminApi.reorderContent(reordered.map((b) => b.id));
      pushToast({ title: 'Banner Display Order Updated' });
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Reorder Failed', message: err.message, variant: 'error' });
    }
  };

  const visibleContentItems = useMemo(() => {
    return items
      .filter((item) => ALLOWED_WEBSITE_CONTENT_TYPES.has(String(item?.contentType || '').toUpperCase()))
      .filter((item) => (cmsFilter === 'ALL' ? true : item.contentType === cmsFilter));
  }, [items, cmsFilter]);

  const vendorBannerSubmissions = useMemo(() => {
    return items
      .filter((item) => item.contentType === 'BANNER' && (item.submittedByRole === 'VENDOR' || Boolean(item.vendorId)))
      .filter((item) =>
        approvalFilter === 'ALL'
          ? true
          : String(item.approvalStatus || 'PENDING').toUpperCase() === approvalFilter
      );
  }, [items, approvalFilter]);

  const pendingVendorBannerCount = useMemo(
    () =>
      items.filter(
        (item) =>
          item.contentType === 'BANNER' &&
          (item.submittedByRole === 'VENDOR' || Boolean(item.vendorId)) &&
          String(item.approvalStatus || '').toUpperCase() === 'PENDING'
      ).length,
    [items]
  );

  return (
    <div className="space-y-5">
      <PageHeader
        title="Website Content & Hero Banner CMS"
        description="Manage Desktop & Mobile Hero Banners, approve vendor banner proposals, and sync announcement bars to Customer Website & Mobile App."
        actions={
          <div className="flex flex-wrap gap-2">
            <Button size="sm" variant={tab === 'CMS' ? 'primary' : 'outline'} onClick={() => setTab('CMS')}>
              <Globe className="w-4 h-4" /> Storefront Blocks
            </Button>
            <Button size="sm" variant={tab === 'APPROVALS' ? 'primary' : 'outline'} onClick={() => setTab('APPROVALS')}>
              <Clock className="w-4 h-4" /> Vendor Banner Queue
              {pendingVendorBannerCount > 0 && (
                <span className="ml-1.5 px-1.5 py-0.5 text-[10px] font-bold rounded-full bg-[#D97706] text-white">
                  {pendingVendorBannerCount}
                </span>
              )}
            </Button>
            <Button size="sm" variant={tab === 'KNOWLEDGE' ? 'primary' : 'outline'} onClick={() => setTab('KNOWLEDGE')}>
              <BookOpen className="w-4 h-4" /> Knowledge Hub
            </Button>
            <Button size="sm" variant={tab === 'FAQS' ? 'primary' : 'outline'} onClick={() => setTab('FAQS')}>
              FAQs
            </Button>
            <Button
              size="sm"
              variant="accent"
              onClick={() => {
                if (tab === 'CMS' || tab === 'APPROVALS') {
                  setEditingContentId(null);
                  setForm({
                    ...INITIAL_CONTENT_FORM,
                    contentType: 'BANNER',
                    position: items.filter((x) => x.contentType === 'BANNER').length + 1,
                  });
                  setCreateModal(true);
                } else if (tab === 'KNOWLEDGE') {
                  setEditingKhId(null);
                  setKhForm({ title: '', category: 'Structural Engineering', summary: '', content: '', imageUrl: '' });
                  setKhModal(true);
                } else {
                  setEditingFaqId(null);
                  setFaqForm({ question: '', answer: '', category: 'Delivery & Pricing' });
                  setFaqModal(true);
                }
              }}
            >
              <Plus className="w-4 h-4" /> {tab === 'CMS' || tab === 'APPROVALS' ? 'New Hero Banner / Block' : tab === 'KNOWLEDGE' ? 'New Article' : 'New FAQ'}
            </Button>
          </div>
        }
      />

      {tab === 'CMS' ? (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3 bg-[#FAF9F5] border border-[#E8E5D9] rounded-xl px-4 py-3 text-xs">
            <div className="flex flex-wrap items-center gap-2">
              <span className="font-semibold text-[#25251F]">Filter:</span>
              {(['ALL', 'BANNER', 'ANNOUNCEMENT'] as const).map((f) => (
                <button
                  key={f}
                  type="button"
                  onClick={() => setCmsFilter(f)}
                  className={`px-2.5 py-1 rounded-lg font-medium border transition ${
                    cmsFilter === f
                      ? 'bg-[#23438F] text-white border-[#23438F]'
                      : 'bg-white text-[#6F6E65] border-[#E8E5D9] hover:border-[#23438F]'
                  }`}
                >
                  {f === 'ALL' ? 'All Blocks' : f === 'BANNER' ? 'Hero Banners' : 'Announcements'}
                </button>
              ))}
            </div>
            <div className="flex flex-wrap items-center gap-3 text-[11px] text-[#6F6E65]">
              <span className="inline-flex items-center gap-1">
                <Monitor className="w-3.5 h-3.5 text-[#23438F]" /> Desktop: <strong className="text-[#25251F]">1280×800px</strong> (16:10, ≤2 MB)
              </span>
              <span className="inline-flex items-center gap-1">
                <Smartphone className="w-3.5 h-3.5 text-[#F97316]" /> Mobile: <strong className="text-[#25251F]">1080×600px</strong> (16:9 / 1.8:1, ≤2 MB)
              </span>
            </div>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
            {visibleContentItems.map((item) => {
              const desktopImg = item.desktopImageUrl || item.imageUrl;
              const mobileImg = item.mobileImageUrl || desktopImg;
              const approvalBadge = String(item.approvalStatus || 'APPROVED').toUpperCase();
              const isBanner = item.contentType === 'BANNER';
              const isApproved = approvalBadge === 'APPROVED';

              return (
                <Card
                  key={item.id}
                  title={item.title}
                  subtitle={`${isBanner ? 'Homepage Hero Banner' : 'Top Announcement Bar'} • Slot #${item.position} • ${
                    item.vendorName ? `Vendor: ${item.vendorName}` : 'Platform Admin'
                  } • Updated ${formatDateTime(item.updatedAt)}`}
                  action={
                    <div className="flex items-center gap-1.5 flex-wrap justify-end">
                      {isBanner && (
                        <Badge variant={statusBadgeVariant(approvalBadge)}>
                          {approvalBadge}
                        </Badge>
                      )}
                      <Badge variant={statusBadgeVariant(item.status)}>{item.status}</Badge>
                    </div>
                  }
                >
                  {isBanner && (desktopImg || mobileImg) && (
                    <div className="grid grid-cols-2 gap-2 mb-2.5">
                      <div className="rounded-lg overflow-hidden border border-[#E8E5D9] bg-slate-900 relative">
                        {desktopImg ? (
                          <img src={desktopImg} alt={`${item.title} Desktop`} className="w-full h-24 object-cover" />
                        ) : (
                          <div className="h-24 flex items-center justify-center text-[10px] text-white/60">No Desktop Asset</div>
                        )}
                        <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                          Desktop
                        </span>
                      </div>
                      <div className="rounded-lg overflow-hidden border border-[#E8E5D9] bg-slate-900 relative">
                        {mobileImg ? (
                          <img src={mobileImg} alt={`${item.title} Mobile`} className="w-full h-24 object-cover" />
                        ) : (
                          <div className="h-24 flex items-center justify-center text-[10px] text-white/60">No Mobile Asset</div>
                        )}
                        <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                          Mobile
                        </span>
                      </div>
                    </div>
                  )}

                  <p className="text-xs text-[#6F6E65] mb-2">{item.subtitle}</p>
                  {(item.startDate || item.endDate || item.isActive === false) && (
                    <p className="text-[11px] text-[#6F6E65] mb-2">
                      {item.isActive === false ? 'Inactive • ' : ''}
                      {item.startDate ? `Start: ${String(item.startDate).slice(0, 10)} ` : ''}
                      {item.endDate ? `• End: ${String(item.endDate).slice(0, 10)}` : ''}
                    </p>
                  )}
                  <div className="flex flex-wrap items-center justify-between gap-2 pt-3 border-t border-[#E8E5D9]">
                    <span className="text-[11px] font-mono text-[#6F6E65] break-all min-w-0">
                      {item.ctaLabel || item.ctaUrl
                        ? `CTA: ${item.ctaLabel || '—'} → ${item.ctaUrl || '—'}`
                        : item.badge
                          ? `Label: ${item.badge}`
                          : 'No CTA configured'}
                    </span>
                    <div className="flex flex-wrap gap-1.5">
                      {isBanner && (
                        <>
                          <Button size="sm" variant="outline" title="Move Up" onClick={() => handleMoveBannerOrder(item, -1)}>
                            <ArrowUp className="w-3.5 h-3.5" />
                          </Button>
                          <Button size="sm" variant="outline" title="Move Down" onClick={() => handleMoveBannerOrder(item, 1)}>
                            <ArrowDown className="w-3.5 h-3.5" />
                          </Button>
                        </>
                      )}
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => {
                          setPreviewMode('DESKTOP');
                          setPreviewItem(item);
                        }}
                      >
                        <Eye className="w-3.5 h-3.5" /> Preview
                      </Button>
                      <Button size="sm" variant="outline" onClick={() => setAuditItem(item)}>
                        <History className="w-3.5 h-3.5" /> Audit
                      </Button>
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => {
                          setEditingContentId(item.id);
                          setForm({
                            contentType: item.contentType === 'BANNER' ? 'BANNER' : 'ANNOUNCEMENT',
                            title: item.title || '',
                            subtitle: item.subtitle || '',
                            badge: item.badge || '',
                            ctaLabel: item.ctaLabel || '',
                            ctaUrl: item.ctaUrl || '',
                            desktopImageUrl: item.desktopImageUrl || item.imageUrl || '',
                            mobileImageUrl: item.mobileImageUrl || item.desktopImageUrl || item.imageUrl || '',
                            imageUrl: item.imageUrl || '',
                            startDate: item.startDate ? String(item.startDate).slice(0, 10) : '',
                            endDate: item.endDate ? String(item.endDate).slice(0, 10) : '',
                            position: Number(item.position || 1),
                            isActive: item.isActive !== false,
                          });
                          setCreateModal(true);
                        }}
                      >
                        Edit
                      </Button>
                      {item.status !== 'PUBLISHED' ? (
                        isApproved ? (
                          <Button size="sm" variant="success" onClick={() => handlePublish(item.id)}>
                            <UploadCloud className="w-3.5 h-3.5" /> Publish
                          </Button>
                        ) : (
                          <Button size="sm" variant="success" onClick={() => handleApproveVendorBanner(item, true)}>
                            <CheckCircle2 className="w-3.5 h-3.5" /> Approve & Publish
                          </Button>
                        )
                      ) : (
                        <Button size="sm" variant="outline" onClick={() => handleUnpublish(item.id)}>
                          Unpublish
                        </Button>
                      )}
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={async () => {
                          try {
                            await adminApi.deleteContent(item.id);
                            pushToast({ title: 'Block Deleted' });
                            loadData();
                          } catch (err: any) {
                            pushToast({ title: 'Delete Failed', message: err.message, variant: 'error' });
                          }
                        }}
                      >
                        Del
                      </Button>
                    </div>
                  </div>
                </Card>
              );
            })}
          </div>
        </div>
      ) : tab === 'APPROVALS' ? (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center gap-2 bg-[#FAF9F5] border border-[#E8E5D9] rounded-xl px-4 py-3 text-xs">
            <span className="font-semibold text-[#25251F]">Queue Filter:</span>
            {(['PENDING', 'CHANGES_REQUESTED', 'REJECTED', 'APPROVED', 'ALL'] as const).map((statusKey) => (
              <button
                key={statusKey}
                type="button"
                onClick={() => setApprovalFilter(statusKey)}
                className={`px-2.5 py-1 rounded-lg font-medium border transition ${
                  approvalFilter === statusKey
                    ? 'bg-[#23438F] text-white border-[#23438F]'
                    : 'bg-white text-[#6F6E65] border-[#E8E5D9] hover:border-[#23438F]'
                }`}
              >
                {statusKey.replace('_', ' ')}
              </button>
            ))}
          </div>

          {vendorBannerSubmissions.length === 0 ? (
            <Card title="No Vendor Banner Proposals">
              <p className="text-xs text-[#6F6E65] py-4">
                No vendor-submitted hero banners match the selected approval filter.
              </p>
            </Card>
          ) : (
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
              {vendorBannerSubmissions.map((item) => {
                const desktopImg = item.desktopImageUrl || item.imageUrl;
                const mobileImg = item.mobileImageUrl || desktopImg;
                const appr = String(item.approvalStatus || 'PENDING').toUpperCase();
                return (
                  <Card
                    key={item.id}
                    title={item.title}
                    subtitle={`Vendor: ${item.vendorName || item.vendorId} • Submitted ${formatDateTime(item.submittedAt || item.updatedAt)}`}
                    action={
                      <div className="flex items-center gap-1.5">
                        <Badge variant={statusBadgeVariant(appr)}>
                          {appr}
                        </Badge>
                        <Badge variant={statusBadgeVariant(item.status)}>{item.status}</Badge>
                      </div>
                    }
                  >
                    <div className="grid grid-cols-2 gap-2 mb-3">
                      <div className="rounded-lg overflow-hidden border border-[#E8E5D9] bg-slate-900 relative">
                        {desktopImg ? (
                          <img src={desktopImg} alt="Desktop proposal" className="w-full h-28 object-cover" />
                        ) : (
                          <div className="h-28 flex items-center justify-center text-[10px] text-white/60">Missing Desktop</div>
                        )}
                        <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                          Desktop (Web)
                        </span>
                      </div>
                      <div className="rounded-lg overflow-hidden border border-[#E8E5D9] bg-slate-900 relative">
                        {mobileImg ? (
                          <img src={mobileImg} alt="Mobile proposal" className="w-full h-28 object-cover" />
                        ) : (
                          <div className="h-28 flex items-center justify-center text-[10px] text-white/60">Missing Mobile</div>
                        )}
                        <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                          Mobile (App)
                        </span>
                      </div>
                    </div>

                    <p className="text-xs text-[#6F6E65] mb-1.5">{item.subtitle || 'No subtitle'}</p>
                    <p className="text-[11px] font-mono text-[#6F6E65] mb-2">
                      CTA: {item.ctaLabel || 'Explore'} → {item.ctaUrl || '/products'} • Slot #{item.position}
                    </p>
                    {item.rejectionReason && (
                      <div className="mb-2 p-2 rounded bg-red-50 border border-red-200 text-[11px] text-red-700">
                        <strong>Rejection Reason:</strong> {item.rejectionReason}
                      </div>
                    )}
                    {item.changeRequestNotes && (
                      <div className="mb-2 p-2 rounded bg-amber-50 border border-amber-200 text-[11px] text-amber-800">
                        <strong>Change Request Notes:</strong> {item.changeRequestNotes}
                      </div>
                    )}

                    <div className="flex flex-wrap gap-1.5 pt-3 border-t border-[#E8E5D9]">
                      <Button size="sm" variant="outline" onClick={() => setPreviewItem(item)}>
                        <Eye className="w-3.5 h-3.5" /> Preview
                      </Button>
                      <Button size="sm" variant="outline" onClick={() => setAuditItem(item)}>
                        <History className="w-3.5 h-3.5" /> History
                      </Button>
                      {appr !== 'APPROVED' && (
                        <>
                          <Button size="sm" variant="success" onClick={() => handleApproveVendorBanner(item, true)}>
                            <CheckCircle2 className="w-3.5 h-3.5" /> Approve & Publish
                          </Button>
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => {
                              setReviewNotes('');
                              setReviewActionModal({ mode: 'CHANGES_REQUESTED', item });
                            }}
                          >
                            <MessageSquareWarning className="w-3.5 h-3.5" /> Request Changes
                          </Button>
                          <Button
                            size="sm"
                            variant="danger"
                            onClick={() => {
                              setReviewNotes('');
                              setReviewActionModal({ mode: 'REJECT', item });
                            }}
                          >
                            <XCircle className="w-3.5 h-3.5" /> Reject
                          </Button>
                        </>
                      )}
                      {appr === 'APPROVED' && item.status !== 'PUBLISHED' && (
                        <Button size="sm" variant="success" onClick={() => handlePublish(item.id)}>
                          <UploadCloud className="w-3.5 h-3.5" /> Publish Live
                        </Button>
                      )}
                      {appr === 'APPROVED' && item.status === 'PUBLISHED' && (
                        <Button size="sm" variant="outline" onClick={() => handleUnpublish(item.id)}>
                          Unpublish
                        </Button>
                      )}
                    </div>
                  </Card>
                );
              })}
            </div>
          )}
        </div>
      ) : tab === 'KNOWLEDGE' ? (
        <Card title="Knowledge Hub Articles & Guides">
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(knowledge.articles || []).map((art) => (
              <div key={art.id} className="py-3 flex flex-wrap justify-between items-start gap-3 sm:gap-4">
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-[#25251F] break-words">{art.title}</p>
                  <p className="text-[#6F6E65] mt-0.5 break-words">{art.summary}</p>
                </div>
                <div className="flex flex-wrap items-center gap-2 shrink-0">
                  <Badge variant="info">{art.category}</Badge>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      setEditingKhId(art.id);
                      setKhForm({
                        title: art.title || '',
                        category: art.category || 'Structural Engineering',
                        summary: art.summary || '',
                        content: art.content || '',
                        imageUrl: art.imageUrl || '',
                      });
                      setKhModal(true);
                    }}
                  >
                    Edit
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={async () => {
                      await adminApi.deleteKnowledgeArticle(art.id);
                      pushToast({ title: 'Article Deleted' });
                      loadData();
                    }}
                  >
                    Del
                  </Button>
                </div>
              </div>
            ))}
          </div>
        </Card>
      ) : (
        <Card title="Customer & Trade FAQs" subtitle="Published dynamically on Storefront Help / Static pages">
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(knowledge.faqs || []).map((faq: any) => (
              <div key={faq.id} className="py-3 flex flex-wrap justify-between items-start gap-3 sm:gap-4">
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-[#25251F] break-words">{faq.question}</p>
                  <p className="text-[#6F6E65] mt-0.5 break-words">{faq.answer}</p>
                </div>
                <div className="flex flex-wrap items-center gap-1.5 shrink-0">
                  <Badge variant="info">{faq.category || 'General'}</Badge>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      setEditingFaqId(faq.id);
                      setFaqForm({ question: faq.question || '', answer: faq.answer || '', category: faq.category || 'Delivery & Pricing' });
                      setFaqModal(true);
                    }}
                  >
                    Edit
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={async () => {
                      await adminApi.deleteFaq(faq.id);
                      pushToast({ title: 'FAQ Removed' });
                      loadData();
                    }}
                  >
                    Del
                  </Button>
                </div>
              </div>
            ))}
          </div>
        </Card>
      )}

      {/* Storefront Preview Modal */}
      <Modal
        open={Boolean(previewItem)}
        onClose={() => setPreviewItem(null)}
        title="Customer Website & Mobile Hero Preview"
      >
        {previewItem && (
          <div className="space-y-4">
            {previewItem.contentType === 'BANNER' && (
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant={previewMode === 'DESKTOP' ? 'primary' : 'outline'}
                  onClick={() => setPreviewMode('DESKTOP')}
                >
                  <Monitor className="w-3.5 h-3.5" /> Desktop Website
                </Button>
                <Button
                  size="sm"
                  variant={previewMode === 'MOBILE' ? 'primary' : 'outline'}
                  onClick={() => setPreviewMode('MOBILE')}
                >
                  <Smartphone className="w-3.5 h-3.5" /> Mobile App
                </Button>
              </div>
            )}

            <div
              className={`relative rounded-2xl overflow-hidden bg-slate-900 text-white ${
                previewItem.contentType === 'BANNER'
                  ? previewMode === 'DESKTOP'
                    ? 'aspect-[16/10] w-full'
                    : 'w-full max-w-[340px] mx-auto h-[196px]'
                  : 'p-5'
              }`}
            >
              {previewItem.contentType === 'BANNER' && (
                <>
                  {(previewMode === 'DESKTOP'
                    ? previewItem.desktopImageUrl || previewItem.imageUrl
                    : previewItem.mobileImageUrl || previewItem.desktopImageUrl || previewItem.imageUrl) && (
                    <img
                      src={
                        previewMode === 'DESKTOP'
                          ? previewItem.desktopImageUrl || previewItem.imageUrl
                          : previewItem.mobileImageUrl || previewItem.desktopImageUrl || previewItem.imageUrl
                      }
                      alt={previewItem.title}
                      className="absolute inset-0 w-full h-full object-cover"
                    />
                  )}
                  <div className="absolute inset-0 bg-gradient-to-r from-slate-950/90 via-slate-950/50 to-transparent" />
                </>
              )}
              <div className="relative z-10 h-full p-5 flex flex-col justify-between space-y-2">
                <div>
                  {previewItem.badge && (
                    <span className="inline-block px-2.5 py-0.5 rounded-full bg-[#EFD30B] text-[#1A1A19] text-[10px] font-bold uppercase mb-2">
                      {previewItem.badge}
                    </span>
                  )}
                  <h3 className="text-lg font-bold leading-snug">{previewItem.title}</h3>
                  {previewItem.subtitle && <p className="text-xs text-white/80 line-clamp-2 mt-1">{previewItem.subtitle}</p>}
                </div>
                {previewItem.ctaLabel && (
                  <div>
                    <span className="inline-block px-3.5 py-1.5 rounded-lg bg-[#F97316] text-white text-xs font-semibold">
                      {previewItem.ctaLabel} →
                    </span>
                  </div>
                )}
              </div>
            </div>

            <div className="flex justify-end gap-2">
              <Button variant="outline" onClick={() => setPreviewItem(null)}>
                Close
              </Button>
              {previewItem.status !== 'PUBLISHED' && (
                <Button
                  variant="success"
                  onClick={() => {
                    if (previewItem.approvalStatus && previewItem.approvalStatus !== 'APPROVED') {
                      handleApproveVendorBanner(previewItem, true);
                    } else {
                      handlePublish(previewItem.id);
                    }
                    setPreviewItem(null);
                  }}
                >
                  {previewItem.approvalStatus && previewItem.approvalStatus !== 'APPROVED'
                    ? 'Approve & Publish'
                    : 'Publish to Customer Web & App'}
                </Button>
              )}
            </div>
          </div>
        )}
      </Modal>

      {/* Audit History Modal */}
      <Modal
        open={Boolean(auditItem)}
        onClose={() => setAuditItem(null)}
        title={`Audit History: ${auditItem?.title || ''}`}
      >
        {auditItem && (
          <div className="space-y-3 text-xs">
            <div className="max-h-72 overflow-y-auto divide-y divide-[#E8E5D9]">
              {(auditItem.auditHistory || []).length === 0 ? (
                <p className="py-4 text-[#6F6E65]">No audit events recorded yet.</p>
              ) : (
                (auditItem.auditHistory || []).map((entry: any) => (
                  <div key={entry.id || entry.timestamp} className="py-2.5 space-y-0.5">
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-semibold text-[#25251F]">{entry.action}</span>
                      <span className="text-[11px] text-[#6F6E65]">{formatDateTime(entry.timestamp)}</span>
                    </div>
                    <p className="text-[11px] text-[#6F6E65]">
                      Actor: {entry.actorName || entry.actorId} ({entry.actorRole})
                    </p>
                    {entry.notes && <p className="text-[11px] text-[#25251F]">{entry.notes}</p>}
                  </div>
                ))
              )}
            </div>
            <div className="flex justify-end">
              <Button variant="outline" onClick={() => setAuditItem(null)}>
                Close
              </Button>
            </div>
          </div>
        )}
      </Modal>

      {/* Reject / Request Changes Reason Modal */}
      <Modal
        open={Boolean(reviewActionModal)}
        onClose={() => {
          setReviewActionModal(null);
          setReviewNotes('');
        }}
        title={
          reviewActionModal?.mode === 'REJECT'
            ? 'Reject Vendor Hero Banner'
            : 'Request Changes for Vendor Hero Banner'
        }
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (!reviewActionModal || !reviewNotes.trim()) return;
            setSubmittingReview(true);
            try {
              if (reviewActionModal.mode === 'REJECT') {
                await adminApi.rejectContent(reviewActionModal.item.id, reviewNotes.trim());
                pushToast({ title: 'Vendor Banner Rejected' });
              } else {
                await adminApi.requestContentChanges(reviewActionModal.item.id, reviewNotes.trim());
                pushToast({ title: 'Change Request Sent to Vendor' });
              }
              setReviewActionModal(null);
              setReviewNotes('');
              loadData();
            } catch (err: any) {
              pushToast({ title: 'Action Failed', message: err.message, variant: 'error' });
            } finally {
              setSubmittingReview(false);
            }
          }}
          className="space-y-3 text-xs"
        >
          <p className="text-[#6F6E65]">
            Banner: <strong className="text-[#25251F]">{reviewActionModal?.item?.title}</strong>
          </p>
          <textarea
            required
            rows={4}
            placeholder={
              reviewActionModal?.mode === 'REJECT'
                ? 'Provide a clear reason for rejection (sent to Vendor)...'
                : 'Describe required image, text, or CTA updates (sent to Vendor)...'
            }
            value={reviewNotes}
            onChange={(e) => setReviewNotes(e.target.value)}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2">
            <Button type="button" variant="outline" onClick={() => setReviewActionModal(null)}>
              Cancel
            </Button>
            <Button
              type="submit"
              variant={reviewActionModal?.mode === 'REJECT' ? 'danger' : 'primary'}
              disabled={submittingReview || !reviewNotes.trim()}
            >
              {submittingReview
                ? 'Submitting...'
                : reviewActionModal?.mode === 'REJECT'
                  ? 'Confirm Reject'
                  : 'Send Change Request'}
            </Button>
          </div>
        </form>
      </Modal>

      {/* Content Block Create/Edit Modal */}
      <Modal
        open={createModal}
        onClose={() => {
          setCreateModal(false);
          setEditingContentId(null);
        }}
        title={editingContentId ? 'Edit Website Content Block' : 'Create Hero Banner / Content Block'}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            try {
              const isBanner = form.contentType === 'BANNER';
              const payload = {
                ...form,
                position: Math.max(1, Number(form.position || 1)),
                badge: form.badge.trim(),
                ctaLabel: form.ctaLabel.trim(),
                ctaUrl: form.ctaUrl.trim(),
                desktopImageUrl: isBanner ? form.desktopImageUrl.trim() : '',
                mobileImageUrl: isBanner ? (form.mobileImageUrl.trim() || form.desktopImageUrl.trim()) : '',
                imageUrl: isBanner ? (form.desktopImageUrl.trim() || form.imageUrl.trim()) : '',
                startDate: form.startDate || undefined,
                endDate: form.endDate || undefined,
                isActive: form.isActive,
              };
              if (editingContentId) {
                await adminApi.updateContentDraft(editingContentId, payload);
                pushToast({ title: 'Content Block Updated' });
              } else {
                await adminApi.createContent(payload);
                pushToast({ title: 'Draft Saved', message: 'Preview or publish when ready.' });
              }
              setCreateModal(false);
              setEditingContentId(null);
              loadData();
            } catch (err: any) {
              pushToast({ title: 'Save Failed', message: err.message, variant: 'error' });
            }
          }}
          className="space-y-3 text-xs"
        >
          <select
            value={form.contentType}
            onChange={(e) => setForm({ ...form, contentType: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="BANNER">Homepage Hero Banner</option>
            <option value="ANNOUNCEMENT">Top Announcement Bar</option>
          </select>
          <input
            required
            placeholder={
              form.contentType === 'ANNOUNCEMENT'
                ? 'Announcement message / headline'
                : 'Banner headline / title'
            }
            value={form.title}
            onChange={(e) => setForm({ ...form, title: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <textarea
            placeholder="Subtitle / supporting text (optional)"
            value={form.subtitle}
            onChange={(e) => setForm({ ...form, subtitle: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <input
              placeholder="Promotional label (e.g. EXPRESS 60-MIN)"
              value={form.badge}
              onChange={(e) => setForm({ ...form, badge: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              type="number"
              min={1}
              placeholder="Display order / priority (1 = first)"
              value={form.position}
              onChange={(e) => setForm({ ...form, position: Number(e.target.value || 1) })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <input
              placeholder="CTA Button Label (e.g. Order Materials Now)"
              value={form.ctaLabel}
              onChange={(e) => setForm({ ...form, ctaLabel: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              placeholder="CTA Target Route (e.g. /products, /deals)"
              value={form.ctaUrl}
              onChange={(e) => setForm({ ...form, ctaUrl: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>

          {form.contentType === 'BANNER' && (
            <div className="space-y-3 p-3 rounded-xl bg-[#FAF9F5] border border-[#E8E5D9]">
              <div className="flex items-center justify-between">
                <span className="font-semibold text-[#25251F] flex items-center gap-1.5">
                  <ImageIcon className="w-3.5 h-3.5 text-[#23438F]" /> Responsive Hero Banner Assets
                </span>
                <label className="inline-flex items-center gap-1.5 text-[11px] font-medium text-[#25251F]">
                  <input
                    type="checkbox"
                    checked={form.isActive}
                    onChange={(e) => setForm((prev) => ({ ...prev, isActive: e.target.checked }))}
                  />
                  Active
                </label>
              </div>

              {/* Desktop Asset */}
              <div className="space-y-1.5">
                <div className="flex items-center justify-between text-[11px]">
                  <span className="font-medium text-[#25251F]">Desktop Banner (Customer Website)</span>
                  <span className="text-[#6F6E65]">1280×800px (16:10, min 800×500, ≤2 MB)</span>
                </div>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                  <input
                    placeholder="Desktop Image URL"
                    value={form.desktopImageUrl}
                    onChange={(e) => setForm({ ...form, desktopImageUrl: e.target.value, imageUrl: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                  <input
                    type="file"
                    accept=".webp,.jpg,.jpeg,.png,image/webp,image/jpeg,image/png"
                    disabled={uploadingSlot === 'DESKTOP'}
                    onChange={(e) => handleUploadBannerFile(e.target.files?.[0], 'DESKTOP')}
                    className="w-full px-2 py-1.5 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
                  />
                </div>
                {form.desktopImageUrl && (
                  <img
                    src={form.desktopImageUrl}
                    alt="Desktop preview"
                    className="w-full h-24 object-cover rounded-lg border border-[#E8E5D9]"
                  />
                )}
              </div>

              {/* Mobile Asset */}
              <div className="space-y-1.5">
                <div className="flex items-center justify-between text-[11px]">
                  <span className="font-medium text-[#25251F]">Mobile Banner (Customer Mobile App)</span>
                  <span className="text-[#6F6E65]">1080×600px (16:9 / 1.8:1, min 720×400, ≤2 MB)</span>
                </div>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                  <input
                    placeholder="Mobile Image URL"
                    value={form.mobileImageUrl}
                    onChange={(e) => setForm({ ...form, mobileImageUrl: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                  <input
                    type="file"
                    accept=".webp,.jpg,.jpeg,.png,image/webp,image/jpeg,image/png"
                    disabled={uploadingSlot === 'MOBILE'}
                    onChange={(e) => handleUploadBannerFile(e.target.files?.[0], 'MOBILE')}
                    className="w-full px-2 py-1.5 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
                  />
                </div>
                {form.mobileImageUrl && (
                  <img
                    src={form.mobileImageUrl}
                    alt="Mobile preview"
                    className="w-full h-20 object-cover rounded-lg border border-[#E8E5D9]"
                  />
                )}
              </div>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <div>
              <label className="block text-[11px] text-[#6F6E65] mb-1">Start Date (optional)</label>
              <input
                type="date"
                value={form.startDate}
                onChange={(e) => setForm({ ...form, startDate: e.target.value })}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block text-[11px] text-[#6F6E65] mb-1">End Date (optional)</label>
              <input
                type="date"
                value={form.endDate}
                onChange={(e) => setForm({ ...form, endDate: e.target.value })}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setCreateModal(false)}>
              Cancel
            </Button>
            <Button type="submit" disabled={Boolean(uploadingSlot)}>
              {uploadingSlot ? 'Uploading...' : editingContentId ? 'Update Block' : 'Save as Draft'}
            </Button>
          </div>
        </form>
      </Modal>

      {/* Knowledge Hub Article Modal */}
      <Modal
        open={khModal}
        onClose={() => {
          setKhModal(false);
          setEditingKhId(null);
        }}
        title={editingKhId ? 'Edit Knowledge Hub Guide' : 'Publish Knowledge Hub Guide'}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (editingKhId) {
              await adminApi.updateKnowledgeArticle(editingKhId, khForm);
              pushToast({ title: 'Article Updated' });
            } else {
              await adminApi.createKnowledgeArticle(khForm);
              pushToast({ title: 'Article Published' });
            }
            setKhModal(false);
            setEditingKhId(null);
            loadData();
          }}
          className="space-y-3 text-xs"
        >
          <input
            required
            placeholder="Article Title"
            value={khForm.title}
            onChange={(e) => setKhForm({ ...khForm, title: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            required
            placeholder="Category"
            value={khForm.category}
            onChange={(e) => setKhForm({ ...khForm, category: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <textarea
            required
            rows={4}
            placeholder="Construction engineering summary..."
            value={khForm.summary}
            onChange={(e) => setKhForm({ ...khForm, summary: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setKhModal(false)}>
              Cancel
            </Button>
            <Button type="submit">{editingKhId ? 'Update Guide' : 'Publish Guide'}</Button>
          </div>
        </form>
      </Modal>

      {/* FAQ Modal */}
      <Modal
        open={faqModal}
        onClose={() => {
          setFaqModal(false);
          setEditingFaqId(null);
        }}
        title={editingFaqId ? 'Edit FAQ' : 'Add Storefront FAQ'}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (editingFaqId) {
              await adminApi.updateFaq(editingFaqId, faqForm);
              pushToast({ title: 'FAQ Updated' });
            } else {
              await adminApi.createFaq(faqForm);
              pushToast({ title: 'FAQ Added' });
            }
            setFaqModal(false);
            setEditingFaqId(null);
            loadData();
          }}
          className="space-y-3 text-xs"
        >
          <input
            required
            placeholder="Question"
            value={faqForm.question}
            onChange={(e) => setFaqForm({ ...faqForm, question: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            placeholder="Category"
            value={faqForm.category}
            onChange={(e) => setFaqForm({ ...faqForm, category: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <textarea
            required
            rows={4}
            placeholder="Answer..."
            value={faqForm.answer}
            onChange={(e) => setFaqForm({ ...faqForm, answer: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setFaqModal(false)}>
              Cancel
            </Button>
            <Button type="submit">{editingFaqId ? 'Save FAQ' : 'Publish FAQ'}</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
