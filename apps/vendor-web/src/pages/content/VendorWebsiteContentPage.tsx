import React, { useEffect, useMemo, useState } from 'react';
import {
  Image as ImageIcon,
  Plus,
  Monitor,
  Smartphone,
  Eye,
  Send,
  Edit2,
  Trash2,
  History,
  AlertTriangle,
  CheckCircle2,
  ShieldCheck,
  RefreshCw,
} from 'lucide-react';
import {
  HERO_BANNER_SPECS,
  MAX_HERO_BANNER_IMAGE_SIZE_BYTES,
  isApprovedVendorBannerCtaUrl,
  validateHeroBannerDimensions,
} from '@buildora/validation';
import { PageHeader, Card, CardContent, Button, Badge, Modal } from '../../components/common';
import { toast } from '../../store/useToastStore';
import { vendorApi } from '../../services/vendorApi';

const APPROVED_CTA_DESTINATIONS = [
  { label: 'All Products Catalogue (/products)', value: '/products' },
  { label: 'Deals & Bulk Offers (/deals)', value: '/deals' },
  { label: 'New Launches (/new-launches)', value: '/new-launches' },
  { label: 'Order Materials (/order-materials)', value: '/order-materials' },
  { label: 'Bulk Quote Desk (/bulk-quote)', value: '/bulk-quote' },
  { label: 'Cement & Concrete (/categories/cement-concrete)', value: '/categories/cement-concrete' },
  { label: 'TMT Steel & Rebars (/categories/tmt-steel)', value: '/categories/tmt-steel' },
];

const INITIAL_FORM = {
  title: '',
  subtitle: '',
  badge: 'VENDOR SPOTLIGHT',
  ctaLabel: 'Explore Materials',
  ctaUrl: '/products',
  desktopImageUrl: '',
  mobileImageUrl: '',
  startDate: '',
  endDate: '',
};

function readBannerFileDimensions(
  file: File,
  variant: 'DESKTOP' | 'MOBILE'
): Promise<{ width: number; height: number }> {
  return new Promise((resolve, reject) => {
    const ext = file.name.split('.').pop()?.toLowerCase() || '';
    const allowedExt = ['jpg', 'jpeg', 'png', 'webp'];
    const allowedMime = ['image/jpeg', 'image/jpg', 'image/png', 'image/webp'];
    if (!allowedExt.includes(ext) && !allowedMime.includes(file.type.toLowerCase())) {
      reject(new Error(`Unsupported file "${file.name}". Please upload WebP, JPEG, or PNG.`));
      return;
    }
    if (file.size <= 0) {
      reject(new Error('Image file is empty.'));
      return;
    }
    if (file.size > MAX_HERO_BANNER_IMAGE_SIZE_BYTES) {
      reject(new Error('Banner file size must not exceed 2 MB.'));
      return;
    }

    const objectUrl = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      URL.revokeObjectURL(objectUrl);
      const { naturalWidth: width, naturalHeight: height } = img;
      const check = validateHeroBannerDimensions(width, height, variant);
      if (!check.isValid) {
        reject(new Error(check.error || 'Image dimensions do not match required banner specs.'));
        return;
      }
      resolve({ width, height });
    };
    img.onerror = () => {
      URL.revokeObjectURL(objectUrl);
      reject(new Error('Unable to read image file dimensions.'));
    };
    img.src = objectUrl;
  });
}

function getApprovalBadgeVariant(status?: string): 'success' | 'warning' | 'danger' | 'info' | 'neutral' {
  switch (String(status || '').toUpperCase()) {
    case 'APPROVED':
      return 'success';
    case 'PENDING':
      return 'warning';
    case 'REJECTED':
      return 'danger';
    case 'CHANGES_REQUESTED':
      return 'info';
    default:
      return 'neutral';
  }
}

export const VendorWebsiteContentPage: React.FC = () => {
  const [banners, setBanners] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState<string>('ALL');

  const [modalOpen, setModalOpen] = useState(false);
  const [editingBanner, setEditingBanner] = useState<any | null>(null);
  const [form, setForm] = useState(INITIAL_FORM);
  const [uploadingSlot, setUploadingSlot] = useState<'DESKTOP' | 'MOBILE' | null>(null);
  const [saving, setSaving] = useState(false);

  const [previewBanner, setPreviewBanner] = useState<any | null>(null);
  const [previewMode, setPreviewMode] = useState<'DESKTOP' | 'MOBILE'>('DESKTOP');
  const [auditBanner, setAuditBanner] = useState<any | null>(null);

  const loadBanners = async () => {
    setLoading(true);
    try {
      const list = await vendorApi.getHeroBanners();
      setBanners(list);
    } catch (err: any) {
      toast.error(err?.message || 'Failed to load hero banner proposals.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadBanners();
    const handleRealtimeRefresh = () => {
      void loadBanners();
    };
    window.addEventListener('buildora:vendor-banner-updated', handleRealtimeRefresh);
    return () => {
      window.removeEventListener('buildora:vendor-banner-updated', handleRealtimeRefresh);
    };
  }, []);

  const filteredBanners = useMemo(() => {
    if (statusFilter === 'ALL') return banners;
    return banners.filter((b) => String(b.approvalStatus || 'DRAFT').toUpperCase() === statusFilter);
  }, [banners, statusFilter]);

  const handleUploadAsset = async (file: File | undefined, variant: 'DESKTOP' | 'MOBILE') => {
    if (!file) return;
    setUploadingSlot(variant);
    try {
      const dims = await readBannerFileDimensions(file, variant);
      const uploaded = await vendorApi.uploadHeroBannerImage(file, variant);
      setForm((prev) => ({
        ...prev,
        ...(variant === 'DESKTOP' ? { desktopImageUrl: uploaded.url } : { mobileImageUrl: uploaded.url }),
      }));
      toast.success(`${variant === 'DESKTOP' ? 'Desktop' : 'Mobile'} banner uploaded (${dims.width}×${dims.height}px).`);
    } catch (err: any) {
      toast.error(err?.message || 'Invalid hero banner image.');
    } finally {
      setUploadingSlot(null);
    }
  };

  const handleSaveProposal = async (submitForReview: boolean) => {
    if (!form.title.trim() || form.title.trim().length < 4) {
      toast.error('Banner title must be at least 4 characters.');
      return;
    }
    const ctaValidation = isApprovedVendorBannerCtaUrl(form.ctaUrl);
    if (!ctaValidation.isValid) {
      toast.error(ctaValidation.error || 'Invalid CTA destination URL.');
      return;
    }
    if (submitForReview && (!form.desktopImageUrl.trim() || !form.mobileImageUrl.trim())) {
      toast.error('Both Desktop (1280×800px) and Mobile (1080×600px) banner images are required for Admin review.');
      return;
    }

    setSaving(true);
    try {
      const payload = {
        title: form.title.trim(),
        subtitle: form.subtitle.trim(),
        badge: form.badge.trim(),
        ctaLabel: form.ctaLabel.trim() || 'Explore Materials',
        ctaUrl: ctaValidation.normalized,
        desktopImageUrl: form.desktopImageUrl.trim(),
        mobileImageUrl: form.mobileImageUrl.trim(),
        startDate: form.startDate || undefined,
        endDate: form.endDate || undefined,
        submitForReview,
      };
      if (editingBanner) {
        await vendorApi.updateHeroBanner(editingBanner.id, payload);
        toast.success(
          submitForReview
            ? 'Banner proposal updated & submitted for Company Admin approval.'
            : 'Banner draft updated.'
        );
      } else {
        await vendorApi.createHeroBanner(payload);
        toast.success(
          submitForReview
            ? 'Hero banner proposal submitted for Company Admin approval.'
            : 'Hero banner saved as draft.'
        );
      }
      setModalOpen(false);
      setEditingBanner(null);
      await loadBanners();
    } catch (err: any) {
      toast.error(err?.message || 'Failed to save hero banner proposal.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-6">
      <PageHeader
        title="Website Content & Hero Banners"
        description="Propose promotional Hero Banners for BUILDORA 60 Customer Website & Mobile App. All vendor banners require Company Admin approval before publishing."
        actions={
          <div className="flex items-center gap-2">
            <Button variant="outline" size="sm" onClick={loadBanners}>
              <RefreshCw className="w-4 h-4 mr-1.5" /> Refresh
            </Button>
            <Button
              size="sm"
              onClick={() => {
                setEditingBanner(null);
                setForm({ ...INITIAL_FORM });
                setModalOpen(true);
              }}
            >
              <Plus className="w-4 h-4 mr-1.5" /> Propose Hero Banner
            </Button>
          </div>
        }
      />

      {/* Image Specification & Approval Policy Card */}
      <Card>
        <CardContent className="p-4 sm:p-5">
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
            <div className="p-3 rounded-xl bg-blue-50/70 border border-blue-200/80 space-y-1">
              <div className="font-semibold text-blue-950 flex items-center gap-1.5">
                <Monitor className="w-4 h-4 text-blue-700" /> Desktop Banner (Customer Web)
              </div>
              <p className="text-blue-900">
                Recommended: <strong>{HERO_BANNER_SPECS.DESKTOP.recommendedWidth}×{HERO_BANNER_SPECS.DESKTOP.recommendedHeight}px</strong> (16:10)
              </p>
              <p className="text-blue-800/80">
                Min {HERO_BANNER_SPECS.DESKTOP.minWidth}×{HERO_BANNER_SPECS.DESKTOP.minHeight}px • Ratio {HERO_BANNER_SPECS.DESKTOP.aspectLabel} • WebP/JPEG/PNG ≤ 2 MB
              </p>
            </div>
            <div className="p-3 rounded-xl bg-orange-50/70 border border-orange-200/80 space-y-1">
              <div className="font-semibold text-orange-950 flex items-center gap-1.5">
                <Smartphone className="w-4 h-4 text-orange-600" /> Mobile Banner (Customer App)
              </div>
              <p className="text-orange-900">
                Recommended: <strong>{HERO_BANNER_SPECS.MOBILE.recommendedWidth}×{HERO_BANNER_SPECS.MOBILE.recommendedHeight}px</strong> (1.8:1)
              </p>
              <p className="text-orange-800/80">
                Min {HERO_BANNER_SPECS.MOBILE.minWidth}×{HERO_BANNER_SPECS.MOBILE.minHeight}px • Ratio {HERO_BANNER_SPECS.MOBILE.aspectLabel} • WebP/JPEG/PNG ≤ 2 MB
              </p>
            </div>
            <div className="p-3 rounded-xl bg-slate-50 border border-slate-200 space-y-1">
              <div className="font-semibold text-slate-900 flex items-center gap-1.5">
                <ShieldCheck className="w-4 h-4 text-emerald-600" /> Admin Approval Governance
              </div>
              <p className="text-slate-700">
                New proposals enter <strong>PENDING</strong> status. Only Company Admin can approve & publish banners to customers.
              </p>
              <p className="text-slate-500">
                Editing a live/approved banner automatically resets it to <strong>PENDING</strong> for re-review.
              </p>
            </div>
          </div>
        </CardContent>
      </Card>

      {/* Filter Bar */}
      <div className="flex flex-wrap items-center gap-2">
        {['ALL', 'PENDING', 'CHANGES_REQUESTED', 'APPROVED', 'REJECTED', 'DRAFT'].map((st) => (
          <button
            key={st}
            type="button"
            onClick={() => setStatusFilter(st)}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold border transition ${
              statusFilter === st
                ? 'bg-slate-900 text-white border-slate-900'
                : 'bg-white text-slate-600 border-slate-200 hover:border-slate-400'
            }`}
          >
            {st.replace('_', ' ')}
          </button>
        ))}
      </div>

      {/* Proposals Grid */}
      {loading ? (
        <Card>
          <CardContent className="p-8 text-center text-sm text-slate-500">Loading your hero banner proposals...</CardContent>
        </Card>
      ) : filteredBanners.length === 0 ? (
        <Card>
          <CardContent className="p-10 text-center space-y-3">
            <ImageIcon className="w-10 h-10 text-slate-300 mx-auto" />
            <h3 className="text-base font-bold text-slate-800">No Hero Banner Proposals Found</h3>
            <p className="text-xs text-slate-500 max-w-md mx-auto">
              Upload Desktop and Mobile hero banners to promote seasonal material offers or new brand launches on BUILDORA 60.
            </p>
            <Button
              size="sm"
              onClick={() => {
                setEditingBanner(null);
                setForm({ ...INITIAL_FORM });
                setModalOpen(true);
              }}
            >
              <Plus className="w-4 h-4 mr-1.5" /> Create First Proposal
            </Button>
          </CardContent>
        </Card>
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          {filteredBanners.map((banner) => {
            const appr = String(banner.approvalStatus || 'DRAFT').toUpperCase();
            const isPublished = banner.status === 'PUBLISHED';
            return (
              <Card key={banner.id}>
                <CardContent className="p-4 space-y-3">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <h3 className="text-sm font-bold text-slate-900 truncate">{banner.title}</h3>
                      <p className="text-xs text-slate-500 line-clamp-1">{banner.subtitle || 'No subtitle'}</p>
                    </div>
                    <div className="flex items-center gap-1.5 shrink-0">
                      <Badge variant={getApprovalBadgeVariant(appr)}>{appr}</Badge>
                      {isPublished && <Badge variant="success">LIVE</Badge>}
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-2">
                    <div className="rounded-lg overflow-hidden border border-slate-200 bg-slate-900 relative">
                      {banner.desktopImageUrl ? (
                        <img src={banner.desktopImageUrl} alt="Desktop banner" className="w-full h-24 object-cover" />
                      ) : (
                        <div className="h-24 flex items-center justify-center text-[11px] text-white/60">No Desktop Asset</div>
                      )}
                      <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                        Desktop
                      </span>
                    </div>
                    <div className="rounded-lg overflow-hidden border border-slate-200 bg-slate-900 relative">
                      {banner.mobileImageUrl ? (
                        <img src={banner.mobileImageUrl} alt="Mobile banner" className="w-full h-24 object-cover" />
                      ) : (
                        <div className="h-24 flex items-center justify-center text-[11px] text-white/60">No Mobile Asset</div>
                      )}
                      <span className="absolute bottom-1 left-1 px-1.5 py-0.5 rounded bg-black/70 text-white text-[9px] font-semibold">
                        Mobile
                      </span>
                    </div>
                  </div>

                  {banner.rejectionReason && (
                    <div className="p-2.5 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 flex items-start gap-2">
                      <AlertTriangle className="w-4 h-4 shrink-0 mt-0.5" />
                      <div>
                        <strong>Rejected:</strong> {banner.rejectionReason}
                      </div>
                    </div>
                  )}

                  {banner.changeRequestNotes && (
                    <div className="p-2.5 rounded-lg bg-amber-50 border border-amber-200 text-xs text-amber-800 flex items-start gap-2">
                      <AlertTriangle className="w-4 h-4 shrink-0 mt-0.5" />
                      <div>
                        <strong>Admin Requested Changes:</strong> {banner.changeRequestNotes}
                      </div>
                    </div>
                  )}

                  {isPublished && (
                    <div className="p-2 rounded-lg bg-emerald-50 border border-emerald-200 text-[11px] text-emerald-800 flex items-center gap-1.5">
                      <CheckCircle2 className="w-3.5 h-3.5 shrink-0" />
                      Live on Customer Website & Mobile App (Slot #{banner.position})
                    </div>
                  )}

                  <div className="text-[11px] font-mono text-slate-500">
                    CTA: {banner.ctaLabel || 'Explore'} → {banner.ctaUrl || '/products'}
                  </div>

                  <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-slate-100">
                    <div className="flex flex-wrap gap-1.5">
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => {
                          setPreviewMode('DESKTOP');
                          setPreviewBanner(banner);
                        }}
                      >
                        <Eye className="w-3.5 h-3.5 mr-1" /> Preview
                      </Button>
                      <Button size="sm" variant="outline" onClick={() => setAuditBanner(banner)}>
                        <History className="w-3.5 h-3.5 mr-1" /> History
                      </Button>
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => {
                          setEditingBanner(banner);
                          setForm({
                            title: banner.title || '',
                            subtitle: banner.subtitle || '',
                            badge: banner.badge || 'VENDOR SPOTLIGHT',
                            ctaLabel: banner.ctaLabel || 'Explore Materials',
                            ctaUrl: banner.ctaUrl || '/products',
                            desktopImageUrl: banner.desktopImageUrl || banner.imageUrl || '',
                            mobileImageUrl: banner.mobileImageUrl || banner.desktopImageUrl || '',
                            startDate: banner.startDate ? String(banner.startDate).slice(0, 10) : '',
                            endDate: banner.endDate ? String(banner.endDate).slice(0, 10) : '',
                          });
                          setModalOpen(true);
                        }}
                      >
                        <Edit2 className="w-3.5 h-3.5 mr-1" /> {isPublished ? 'Edit (Re-review)' : 'Edit'}
                      </Button>
                    </div>

                    <div className="flex flex-wrap gap-1.5">
                      {(appr === 'DRAFT' || appr === 'CHANGES_REQUESTED' || appr === 'REJECTED') && (
                        <Button
                          size="sm"
                          onClick={async () => {
                            try {
                              await vendorApi.submitHeroBanner(banner.id);
                              toast.success('Submitted for Company Admin approval.');
                              await loadBanners();
                            } catch (err: any) {
                              toast.error(err?.message || 'Submission failed.');
                            }
                          }}
                        >
                          <Send className="w-3.5 h-3.5 mr-1" /> Submit for Review
                        </Button>
                      )}
                      {!isPublished && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={async () => {
                            try {
                              await vendorApi.deleteHeroBanner(banner.id);
                              toast.success('Banner proposal deleted.');
                              await loadBanners();
                            } catch (err: any) {
                              toast.error(err?.message || 'Delete failed.');
                            }
                          }}
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </Button>
                      )}
                    </div>
                  </div>
                </CardContent>
              </Card>
            );
          })}
        </div>
      )}

      {/* Create / Edit / Resubmit Proposal Modal */}
      <Modal
        isOpen={modalOpen}
        onClose={() => {
          setModalOpen(false);
          setEditingBanner(null);
        }}
        title={editingBanner ? 'Edit & Resubmit Hero Banner Proposal' : 'New Hero Banner Proposal'}
        maxWidth="lg"
      >
        <div className="space-y-4 text-xs">
          {editingBanner && (editingBanner.status === 'PUBLISHED' || editingBanner.approvalStatus === 'APPROVED') && (
            <div className="p-2.5 rounded-lg bg-amber-50 border border-amber-200 text-amber-800">
              Note: Modifying an approved or live banner will automatically pause it and send the updated version to Admin review (<strong>PENDING</strong>).
            </div>
          )}

          <div className="space-y-1">
            <label className="font-semibold text-slate-700">Headline / Banner Title *</label>
            <input
              required
              placeholder="e.g. UltraTech & Dalmia Cement Site Bundle — Flat 8% Off"
              value={form.title}
              onChange={(e) => setForm((p) => ({ ...p, title: e.target.value }))}
              className="w-full px-3 py-2 border border-slate-200 rounded-lg"
            />
          </div>

          <div className="space-y-1">
            <label className="font-semibold text-slate-700">Supporting Subtitle</label>
            <textarea
              rows={2}
              placeholder="Short promotional copy shown under the headline..."
              value={form.subtitle}
              onChange={(e) => setForm((p) => ({ ...p, subtitle: e.target.value }))}
              className="w-full px-3 py-2 border border-slate-200 rounded-lg"
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1">
              <label className="font-semibold text-slate-700">Badge Label</label>
              <input
                placeholder="e.g. EXPRESS OFFER"
                value={form.badge}
                onChange={(e) => setForm((p) => ({ ...p, badge: e.target.value }))}
                className="w-full px-3 py-2 border border-slate-200 rounded-lg"
              />
            </div>
            <div className="space-y-1">
              <label className="font-semibold text-slate-700">CTA Button Text</label>
              <input
                placeholder="e.g. Shop Cement Deals"
                value={form.ctaLabel}
                onChange={(e) => setForm((p) => ({ ...p, ctaLabel: e.target.value }))}
                className="w-full px-3 py-2 border border-slate-200 rounded-lg"
              />
            </div>
          </div>

          <div className="space-y-1">
            <label className="font-semibold text-slate-700">Approved CTA Destination *</label>
            <select
              value={APPROVED_CTA_DESTINATIONS.some((d) => d.value === form.ctaUrl) ? form.ctaUrl : '__CUSTOM__'}
              onChange={(e) => {
                if (e.target.value !== '__CUSTOM__') {
                  setForm((p) => ({ ...p, ctaUrl: e.target.value }));
                }
              }}
              className="w-full px-3 py-2 border border-slate-200 rounded-lg bg-white mb-1.5"
            >
              {APPROVED_CTA_DESTINATIONS.map((dest) => (
                <option key={dest.value} value={dest.value}>
                  {dest.label}
                </option>
              ))}
              <option value="__CUSTOM__">Custom Internal Storefront Route (/categories/... or /products?...)</option>
            </select>
            <input
              placeholder="/products or /categories/cement-concrete"
              value={form.ctaUrl}
              onChange={(e) => setForm((p) => ({ ...p, ctaUrl: e.target.value }))}
              className="w-full px-3 py-2 border border-slate-200 rounded-lg font-mono"
            />
          </div>

          {/* Responsive Asset Uploads */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 p-3 rounded-xl bg-slate-50 border border-slate-200">
            <div className="space-y-1.5">
              <label className="font-semibold text-slate-800 block">
                Desktop Hero Image * <span className="font-normal text-slate-500">(1280×800px, ≤2 MB)</span>
              </label>
              <input
                type="file"
                accept=".webp,.jpg,.jpeg,.png,image/webp,image/jpeg,image/png"
                disabled={uploadingSlot === 'DESKTOP'}
                onChange={(e) => handleUploadAsset(e.target.files?.[0], 'DESKTOP')}
                className="w-full px-2 py-1.5 bg-white border border-slate-200 rounded-lg text-[11px]"
              />
              {form.desktopImageUrl && (
                <img
                  src={form.desktopImageUrl}
                  alt="Desktop preview"
                  className="w-full h-24 object-cover rounded-lg border border-slate-200"
                />
              )}
            </div>

            <div className="space-y-1.5">
              <label className="font-semibold text-slate-800 block">
                Mobile Hero Image * <span className="font-normal text-slate-500">(1080×600px, ≤2 MB)</span>
              </label>
              <input
                type="file"
                accept=".webp,.jpg,.jpeg,.png,image/webp,image/jpeg,image/png"
                disabled={uploadingSlot === 'MOBILE'}
                onChange={(e) => handleUploadAsset(e.target.files?.[0], 'MOBILE')}
                className="w-full px-2 py-1.5 bg-white border border-slate-200 rounded-lg text-[11px]"
              />
              {form.mobileImageUrl && (
                <img
                  src={form.mobileImageUrl}
                  alt="Mobile preview"
                  className="w-full h-24 object-cover rounded-lg border border-slate-200"
                />
              )}
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="space-y-1">
              <label className="font-semibold text-slate-700">Campaign Start Date (optional)</label>
              <input
                type="date"
                value={form.startDate}
                onChange={(e) => setForm((p) => ({ ...p, startDate: e.target.value }))}
                className="w-full px-3 py-2 border border-slate-200 rounded-lg"
              />
            </div>
            <div className="space-y-1">
              <label className="font-semibold text-slate-700">Campaign End Date (optional)</label>
              <input
                type="date"
                value={form.endDate}
                onChange={(e) => setForm((p) => ({ ...p, endDate: e.target.value }))}
                className="w-full px-3 py-2 border border-slate-200 rounded-lg"
              />
            </div>
          </div>

          <div className="flex flex-wrap justify-end gap-2 pt-2 border-t border-slate-200">
            <Button type="button" variant="outline" onClick={() => setModalOpen(false)}>
              Cancel
            </Button>
            <Button
              type="button"
              variant="outline"
              disabled={saving || Boolean(uploadingSlot)}
              onClick={() => handleSaveProposal(false)}
            >
              Save Draft
            </Button>
            <Button
              type="button"
              disabled={saving || Boolean(uploadingSlot)}
              onClick={() => handleSaveProposal(true)}
            >
              <Send className="w-3.5 h-3.5 mr-1.5" />
              {saving ? 'Submitting...' : 'Submit for Admin Approval'}
            </Button>
          </div>
        </div>
      </Modal>

      {/* Preview Modal */}
      <Modal
        isOpen={Boolean(previewBanner)}
        onClose={() => setPreviewBanner(null)}
        title="Hero Banner Placement Preview"
        maxWidth="lg"
      >
        {previewBanner && (
          <div className="space-y-4">
            <div className="flex items-center gap-2">
              <Button
                size="sm"
                variant={previewMode === 'DESKTOP' ? 'primary' : 'outline'}
                onClick={() => setPreviewMode('DESKTOP')}
              >
                <Monitor className="w-3.5 h-3.5 mr-1" /> Desktop Website
              </Button>
              <Button
                size="sm"
                variant={previewMode === 'MOBILE' ? 'primary' : 'outline'}
                onClick={() => setPreviewMode('MOBILE')}
              >
                <Smartphone className="w-3.5 h-3.5 mr-1" /> Mobile App
              </Button>
            </div>

            <div
              className={`relative rounded-2xl overflow-hidden bg-slate-900 text-white ${
                previewMode === 'DESKTOP'
                  ? 'aspect-[16/10] w-full'
                  : 'w-full max-w-[340px] mx-auto h-[196px]'
              }`}
            >
              <img
                src={
                  previewMode === 'DESKTOP'
                    ? previewBanner.desktopImageUrl || previewBanner.imageUrl
                    : previewBanner.mobileImageUrl || previewBanner.desktopImageUrl
                }
                alt={previewBanner.title}
                className="absolute inset-0 w-full h-full object-cover"
              />
              <div className="absolute inset-0 bg-gradient-to-r from-slate-950/90 via-slate-950/50 to-transparent" />
              <div className="relative z-10 h-full p-5 flex flex-col justify-between">
                <div>
                  {previewBanner.badge && (
                    <span className="inline-block px-2.5 py-0.5 rounded-full bg-orange-500 text-white text-[10px] font-bold uppercase mb-2">
                      {previewBanner.badge}
                    </span>
                  )}
                  <h3 className="text-lg font-bold leading-snug">{previewBanner.title}</h3>
                  {previewBanner.subtitle && <p className="text-xs text-white/80 line-clamp-2 mt-1">{previewBanner.subtitle}</p>}
                </div>
                <div>
                  <span className="inline-block px-3.5 py-1.5 rounded-lg bg-orange-500 text-white text-xs font-semibold">
                    {previewBanner.ctaLabel || 'Explore'} →
                  </span>
                </div>
              </div>
            </div>
          </div>
        )}
      </Modal>

      {/* Audit History Modal */}
      <Modal
        isOpen={Boolean(auditBanner)}
        onClose={() => setAuditBanner(null)}
        title={`Approval History: ${auditBanner?.title || ''}`}
      >
        {auditBanner && (
          <div className="space-y-3 text-xs max-h-72 overflow-y-auto divide-y divide-slate-100">
            {(auditBanner.auditHistory || []).length === 0 ? (
              <p className="py-4 text-slate-500">No review history recorded yet.</p>
            ) : (
              (auditBanner.auditHistory || []).map((entry: any) => (
                <div key={entry.id || entry.timestamp} className="py-2.5 space-y-0.5">
                  <div className="flex items-center justify-between">
                    <span className="font-semibold text-slate-800">{entry.action}</span>
                    <span className="text-[11px] text-slate-500">{new Date(entry.timestamp).toLocaleString()}</span>
                  </div>
                  <p className="text-[11px] text-slate-500">
                    {entry.actorName || entry.actorId} ({entry.actorRole})
                  </p>
                  {entry.notes && <p className="text-[11px] text-slate-700">{entry.notes}</p>}
                </div>
              ))
            )}
          </div>
        )}
      </Modal>
    </div>
  );
};
