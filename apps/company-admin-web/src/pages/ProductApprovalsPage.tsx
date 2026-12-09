import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  CheckCircle2,
  XCircle,
  Eye,
  Search,
  RefreshCw,
  Clock,
  Layers,
  AlertTriangle,
  PackageCheck,
} from 'lucide-react';
import { adminApi, formatDateTime, formatINR } from '../services/adminApi';
import { useAdminAuthStore } from '../store/useAdminAuthStore';
import {
  PageHeader,
  Card,
  Button,
  Badge,
  statusBadgeVariant,
  Modal,
  TablePagination,
  useToastStore,
  inputClassName,
} from '../components/ui';
import { ProductInventoryDetailDrawer } from '../components/ProductInventoryDetailDrawer';

type ApprovalTab = 'PENDING_APPROVAL' | 'APPROVED' | 'REJECTED' | 'ALL';

const REJECTION_QUICK_REASONS = [
  'Product image unclear or low resolution',
  'Selling price / MRP mismatch or invalid pricing',
  'Incorrect category / specification details',
  'GST percentage or HS/SAC classification incorrect',
  'Incomplete description or missing packaging details',
];

export const ProductApprovalsPage: React.FC<{ initialTab?: ApprovalTab }> = ({
  initialTab = 'APPROVED',
}) => {
  const pushToast = useToastStore((s) => s.push);

  const [activeTab, setActiveTab] = useState<ApprovalTab>(initialTab);
  const [search, setSearch] = useState('');
  const [mainCategoryId, setMainCategoryId] = useState('ALL');
  const [childCategoryId, setChildCategoryId] = useState('ALL');
  const [submittedDate, setSubmittedDate] = useState('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [products, setProducts] = useState<any[]>([]);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [viewProductId, setViewProductId] = useState<string | null>(null);
  const [rejectModalProduct, setRejectModalProduct] = useState<any>(null);
  const [rejectReason, setRejectReason] = useState('');
  const [rejectError, setRejectError] = useState<string | null>(null);
  const [submittingId, setSubmittingId] = useState<string | null>(null);

  const [meta, setMeta] = useState({ total: 0, page: 1, limit: 15, totalPages: 1 });
  const [approvalSummary, setApprovalSummary] = useState({
    pendingCount: 0,
    approvedCount: 0,
    rejectedCount: 0,
    suspendedCount: 0,
    allSubmittedCount: 0,
  });

  const [taxonomy, setTaxonomy] = useState<{
    mainCategories: any[];
    childCategories: any[];
  }>({ mainCategories: [], childCategories: [] });

  useEffect(() => {
    setActiveTab(initialTab || 'APPROVED');
    setSelectedIds([]);
    setPage(1);
  }, [initialTab]);

  useEffect(() => {
    adminApi
      .getCatalogTaxonomy()
      .then((res) => {
        const activeNavMainIds = new Set(
          (res?.desktopNavigation || [])
            .filter((n: any) => n.itemType === 'MAIN_CATEGORY' && n.mainCategoryId && n.isActive !== false)
            .map((n: any) => n.mainCategoryId)
        );
        const activeMains = (res?.mainCategories || []).filter(
          (m: any) => m.isActive !== false && (activeNavMainIds.size === 0 || activeNavMainIds.has(m.id))
        );
        const activeMainIdSet = new Set(activeMains.map((m: any) => m.id));
        const activeChildren = (res?.childCategories || []).filter(
          (c: any) => c.isActive !== false && activeMainIdSet.has(c.mainCategoryId)
        );
        setTaxonomy({
          mainCategories: activeMains,
          childCategories: activeChildren,
        });
      })
      .catch(() => {});
  }, []);

  const filteredChildCategories = useMemo(() => {
    if (mainCategoryId === 'ALL') return taxonomy.childCategories;
    return taxonomy.childCategories.filter((c) => c.mainCategoryId === mainCategoryId);
  }, [taxonomy.childCategories, mainCategoryId]);

  const loadingRef = useRef(false);
  const lastFetchedAtRef = useRef(0);

  const loadApprovals = async (overridePage?: number, silent = false) => {
    if (!useAdminAuthStore.getState().accessToken) return;
    if (silent && (loadingRef.current || Date.now() - lastFetchedAtRef.current < 8_000)) {
      return;
    }
    loadingRef.current = true;
    if (!silent) setLoading(true);
    try {
      const res = await adminApi.getProductApprovals({
        status: activeTab,
        search: search.trim() || undefined,
        mainCategoryId: mainCategoryId !== 'ALL' ? mainCategoryId : undefined,
        childCategoryId: childCategoryId !== 'ALL' ? childCategoryId : undefined,
        submittedDate: submittedDate || undefined,
        sortBy: 'submittedAt',
        sortDir: 'desc',
        page: overridePage ?? page,
        limit: 15,
      });

      if (Array.isArray(res)) {
        setProducts(res);
      } else if (res && Array.isArray(res.items)) {
        setProducts(res.items);
        if (res.meta) setMeta(res.meta);
        if (res.approvalSummary) {
          setApprovalSummary(res.approvalSummary);
        } else if (res.summary) {
          setApprovalSummary((prev) => ({
            ...prev,
            pendingCount: res.summary.pendingCount ?? prev.pendingCount,
            approvedCount: res.summary.approvedCount ?? prev.approvedCount,
            rejectedCount: res.summary.rejectedCount ?? prev.rejectedCount,
            allSubmittedCount: res.summary.allSubmittedCount ?? prev.allSubmittedCount,
          }));
        }
      }
      lastFetchedAtRef.current = Date.now();
    } catch (err: any) {
      if (!silent) {
        pushToast({
          title: 'Failed to load approvals',
          message: err?.message || 'Unable to fetch vendor product submissions.',
          variant: 'error',
        });
      }
    } finally {
      loadingRef.current = false;
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadApprovals();
  }, [activeTab, mainCategoryId, childCategoryId, submittedDate, page]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detail = (evt as CustomEvent).detail || {};
      if (
        !detail.event ||
        detail.event === 'product.submitted' ||
        detail.event === 'product.approved' ||
        detail.event === 'product.rejected' ||
        detail.event === 'product.updated' ||
        detail.event === 'product.suspended'
      ) {
        void loadApprovals(undefined, true);
      }
    };
    const onFocusOrVisibility = () => {
      if (document.visibilityState === 'visible') void loadApprovals(undefined, true);
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    window.addEventListener('focus', onFocusOrVisibility);
    document.addEventListener('visibilitychange', onFocusOrVisibility);
    return () => {
      window.removeEventListener('buildora:admin:realtime', onRealtime);
      window.removeEventListener('focus', onFocusOrVisibility);
      document.removeEventListener('visibilitychange', onFocusOrVisibility);
    };
  }, [activeTab, mainCategoryId, childCategoryId, submittedDate, page, search]);

  const handleApproveOne = async (product: any) => {
    if (submittingId) return;
    setSubmittingId(product.id);
    try {
      await adminApi.approveProduct(product.id);
      pushToast({
        title: 'Product Approved',
        message: `${product.name} (${product.sku}) is now live on the Customer Website.`,
      });
      setSelectedIds((prev) => prev.filter((id) => id !== product.id));
      await loadApprovals();
    } catch (err: any) {
      pushToast({
        title: 'Approval Failed',
        message: err?.message || 'Unable to approve product.',
        variant: 'error',
      });
    } finally {
      setSubmittingId(null);
    }
  };

  const handleBulkApprove = async () => {
    const eligibleSet = new Set(
      products
        .filter(
          (p) =>
            !p.isSuspended &&
            (p.approvalStatus === 'PENDING_APPROVAL' ||
              p.revisionStatus === 'PENDING_APPROVAL' ||
              Boolean(p.hasPendingRevision))
        )
        .map((p) => p.id)
    );
    const targetIds = selectedIds.filter((id) => eligibleSet.has(id));
    if (!targetIds.length || submittingId) return;
    if (!window.confirm(`Bulk approve ${targetIds.length} selected pending product(s)?`)) {
      return;
    }
    setSubmittingId('bulk');
    try {
      const res = await adminApi.bulkApproveProducts(targetIds);
      const approvedCount = Array.isArray(res)
        ? res.length
        : Number(res?.approvedCount ?? res?.count ?? targetIds.length);
      const skippedCount = Number(res?.skippedCount ?? 0);
      const failedCount = Number(res?.failedCount ?? 0);
      pushToast({
        title: failedCount > 0 ? 'Bulk Approval Completed with Warnings' : 'Bulk Approved',
        message: `${approvedCount} approved${skippedCount > 0 ? `, ${skippedCount} skipped` : ''}${failedCount > 0 ? `, ${failedCount} failed` : ''}.`,
        variant: failedCount > 0 && approvedCount === 0 ? 'error' : 'success',
      });
      setSelectedIds([]);
      await loadApprovals();
    } catch (err: any) {
      pushToast({
        title: 'Bulk Approval Failed',
        message: err?.message || 'Unable to approve selected products.',
        variant: 'error',
      });
    } finally {
      setSubmittingId(null);
    }
  };

  const openRejectModal = (product: any) => {
    setRejectModalProduct(product);
    setRejectReason(product.rejectionReason || '');
    setRejectError(null);
  };

  const submitReject = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!rejectModalProduct) return;
    const trimmed = rejectReason.trim();
    if (!trimmed) {
      setRejectError('Please provide a clear rejection reason for the vendor.');
      return;
    }
    setSubmittingId(rejectModalProduct.id);
    try {
      await adminApi.rejectProduct(rejectModalProduct.id, trimmed);
      pushToast({
        title: 'Product Rejected',
        message: `${rejectModalProduct.name} was rejected and the vendor has been notified.`,
        variant: 'warning',
      });
      setRejectModalProduct(null);
      setRejectReason('');
      setRejectError(null);
      await loadApprovals();
    } catch (err: any) {
      setRejectError(err?.message || 'Failed to reject product.');
    } finally {
      setSubmittingId(null);
    }
  };

  const clearFilters = () => {
    setSearch('');
    setMainCategoryId('ALL');
    setChildCategoryId('ALL');
    setSubmittedDate('');
    setPage(1);
    setTimeout(() => void loadApprovals(1), 0);
  };

  const toggleSelect = (id: string) => {
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]));
  };

  const tabs: Array<{ id: ApprovalTab; label: string; count: number }> = [
    { id: 'PENDING_APPROVAL', label: 'Pending Review', count: approvalSummary.pendingCount },
    { id: 'APPROVED', label: 'Approved', count: approvalSummary.approvedCount },
    { id: 'REJECTED', label: 'Rejected', count: approvalSummary.rejectedCount },
    { id: 'ALL', label: 'All Submissions', count: approvalSummary.allSubmittedCount },
  ];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Product Approvals"
        description="Review new vendor product submissions and revisions newest-first before publishing to the customer storefront."
        actions={
          <div className="flex items-center gap-2">
            {selectedIds.length > 0 && (
              <Button
                size="sm"
                variant="dark"
                loading={submittingId === 'bulk'}
                onClick={handleBulkApprove}
              >
                <CheckCircle2 className="w-4 h-4" /> Bulk Approve ({selectedIds.length})
              </Button>
            )}
            <Button
              size="sm"
              variant="outline"
              onClick={() => void loadApprovals()}
              loading={loading}
            >
              <RefreshCw className="w-3.5 h-3.5" /> Refresh
            </Button>
          </div>
        }
      />

      {/* Summary Strip */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <button
          type="button"
          onClick={() => {
            setActiveTab('PENDING_APPROVAL');
            setSelectedIds([]);
            setPage(1);
          }}
          className={`text-left p-4 rounded-xl border transition-all ${
            activeTab === 'PENDING_APPROVAL'
              ? 'bg-[#FFFBEB] border-[#EFD30B] shadow-sm'
              : 'bg-white border-[#E8E5D9] hover:border-[#D9D4C0]'
          }`}
        >
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-[#6F6E65]">Pending Review</span>
            <Clock className="w-4 h-4 text-[#D97706]" />
          </div>
          <p className="text-2xl font-bold text-[#1A1A19] mt-1">{approvalSummary.pendingCount}</p>
          <p className="text-[11px] text-[#6F6E65] mt-0.5">Newest submissions shown first</p>
        </button>

        <button
          type="button"
          onClick={() => {
            setActiveTab('APPROVED');
            setSelectedIds([]);
            setPage(1);
          }}
          className={`text-left p-4 rounded-xl border transition-all ${
            activeTab === 'APPROVED'
              ? 'bg-[#ECFDF5] border-[#16845B] shadow-sm'
              : 'bg-white border-[#E8E5D9] hover:border-[#D9D4C0]'
          }`}
        >
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-[#6F6E65]">Approved Products</span>
            <PackageCheck className="w-4 h-4 text-[#16845B]" />
          </div>
          <p className="text-2xl font-bold text-[#16845B] mt-1">{approvalSummary.approvedCount}</p>
          <p className="text-[11px] text-[#6F6E65] mt-0.5">Eligible for live storefront</p>
        </button>

        <button
          type="button"
          onClick={() => {
            setActiveTab('REJECTED');
            setSelectedIds([]);
            setPage(1);
          }}
          className={`text-left p-4 rounded-xl border transition-all ${
            activeTab === 'REJECTED'
              ? 'bg-[#FEF2F2] border-[#DC4444] shadow-sm'
              : 'bg-white border-[#E8E5D9] hover:border-[#D9D4C0]'
          }`}
        >
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-[#6F6E65]">Rejected</span>
            <AlertTriangle className="w-4 h-4 text-[#DC4444]" />
          </div>
          <p className="text-2xl font-bold text-[#DC4444] mt-1">{approvalSummary.rejectedCount}</p>
          <p className="text-[11px] text-[#6F6E65] mt-0.5">Returned with vendor feedback</p>
        </button>

        <button
          type="button"
          onClick={() => {
            setActiveTab('ALL');
            setSelectedIds([]);
            setPage(1);
          }}
          className={`text-left p-4 rounded-xl border transition-all ${
            activeTab === 'ALL'
              ? 'bg-[#F8F7F2] border-[#1A1A19] shadow-sm'
              : 'bg-white border-[#E8E5D9] hover:border-[#D9D4C0]'
          }`}
        >
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-[#6F6E65]">All Submissions</span>
            <Layers className="w-4 h-4 text-[#25251F]" />
          </div>
          <p className="text-2xl font-bold text-[#1A1A19] mt-1">{approvalSummary.allSubmittedCount}</p>
          <p className="text-[11px] text-[#6F6E65] mt-0.5">Full tenant submission queue</p>
        </button>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
        <div className="flex flex-wrap gap-1.5">
          {tabs.map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => {
                setActiveTab(tab.id);
                setSelectedIds([]);
                setPage(1);
              }}
              className={`px-3.5 py-2 rounded-lg text-xs font-semibold transition-colors ${
                activeTab === tab.id
                  ? 'bg-[#EFD30B] text-[#1A1A19] shadow-sm'
                  : 'bg-white border border-[#E8E5D9] text-[#25251F] hover:bg-[#F2F0E8]'
              }`}
            >
              {tab.label} ({tab.count})
            </button>
          ))}
        </div>
        <span className="text-xs text-[#6F6E65]">Sorted by Newest Submission First</span>
      </div>

      {/* Search & Filters */}
      <Card>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setPage(1);
            void loadApprovals(1);
          }}
          className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-2.5 text-xs"
        >
          <div className="relative lg:col-span-2">
            <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-3 top-2.5" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search product name, SKU, or vendor..."
              className="w-full pl-8 pr-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <select
            value={mainCategoryId}
            onChange={(e) => {
              setMainCategoryId(e.target.value);
              setChildCategoryId('ALL');
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Main category filter"
          >
            <option value="ALL">All Main Categories</option>
            {taxonomy.mainCategories.map((mc) => (
              <option key={mc.id} value={mc.id}>
                {mc.name}
              </option>
            ))}
          </select>

          <select
            value={childCategoryId}
            onChange={(e) => {
              setChildCategoryId(e.target.value);
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Child category filter"
          >
            <option value="ALL">All Child Categories</option>
            {filteredChildCategories.map((cc) => (
              <option key={cc.id} value={cc.id}>
                {cc.name}
              </option>
            ))}
          </select>

          <input
            type="date"
            value={submittedDate}
            onChange={(e) => {
              setSubmittedDate(e.target.value);
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Submission date filter"
          />

          <div className="flex gap-1.5">
            <Button type="submit" size="sm" variant="primary" className="flex-1">
              Apply
            </Button>
            {(search || mainCategoryId !== 'ALL' || childCategoryId !== 'ALL' || submittedDate) && (
              <Button type="button" size="sm" variant="outline" onClick={clearFilters}>
                Clear
              </Button>
            )}
          </div>
        </form>
      </Card>

      {/* Queue Table */}
      <Card noPadding>
        {loading ? (
          <div className="p-8 text-center text-sm text-[#6F6E65]">Loading vendor product submissions...</div>
        ) : products.length === 0 ? (
          <div className="p-10 text-center space-y-2">
            <p className="text-sm font-semibold text-[#1A1A19]">
              {activeTab === 'PENDING_APPROVAL'
                ? 'No products pending approval'
                : activeTab === 'APPROVED' &&
                    !search &&
                    mainCategoryId === 'ALL' &&
                    childCategoryId === 'ALL' &&
                    !submittedDate
                  ? 'No approved products found'
                  : 'No submissions match your filters'}
            </p>
            <p className="text-xs text-[#6F6E65]">
              {activeTab === 'PENDING_APPROVAL'
                ? 'All vendor product submissions have been reviewed.'
                : activeTab === 'APPROVED' &&
                    !search &&
                    mainCategoryId === 'ALL' &&
                    childCategoryId === 'ALL' &&
                    !submittedDate
                  ? 'Approved vendor products eligible for the storefront will appear here.'
                  : 'Try adjusting your search keyword, category filter, or submission date.'}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-[#E8E5D9] bg-[#F8F7F2] text-[11px] uppercase tracking-wider text-[#6F6E65]">
                  <th className="py-3 px-3 w-8">
                    {(() => {
                      const eligibleIds = products
                        .filter(
                          (p) =>
                            !p.isSuspended &&
                            (p.approvalStatus === 'PENDING_APPROVAL' ||
                              p.revisionStatus === 'PENDING_APPROVAL' ||
                              Boolean(p.hasPendingRevision))
                        )
                        .map((p) => p.id);
                      return (
                        <input
                          type="checkbox"
                          disabled={eligibleIds.length === 0}
                          checked={eligibleIds.length > 0 && eligibleIds.every((id) => selectedIds.includes(id))}
                          onChange={(e) => setSelectedIds(e.target.checked ? eligibleIds : [])}
                          aria-label="Select all eligible pending products"
                        />
                      );
                    })()}
                  </th>
                  <th className="py-3 px-3">Product</th>
                  <th className="py-3 px-3">SKU</th>
                  <th className="py-3 px-3">Vendor</th>
                  <th className="py-3 px-3">Category</th>
                  <th className="py-3 px-3">Selling Price</th>
                  <th className="py-3 px-3">MRP</th>
                  <th className="py-3 px-3">GST</th>
                  <th className="py-3 px-3">Stock</th>
                  <th className="py-3 px-3">Submitted Date</th>
                  <th className="py-3 px-3">Status</th>
                  <th className="py-3 px-3 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#F2F0E8] text-xs">
                {products.map((p) => {
                  const isPending =
                    p.approvalStatus === 'PENDING_APPROVAL' ||
                    p.revisionStatus === 'PENDING_APPROVAL' ||
                    Boolean(p.hasPendingRevision);
                  const displayStatus =
                    p.isSuspended
                      ? 'SUSPENDED'
                      : isPending
                        ? 'PENDING_APPROVAL'
                        : p.approvalStatus || 'PENDING_APPROVAL';
                  const submittedTs = p.lastSubmittedAt || p.submittedAt || p.createdAt;
                  const selling = Number(p.sellingPrice ?? p.price ?? 0);
                  const mrpVal = Number(p.mrp ?? selling);
                  const stockVal = Number(p.availableStock ?? p.stockCount ?? p.stock ?? 0);
                  const imgUrl = p.images?.[0] || p.imageUrl || p.imageItems?.[0]?.url;

                  const isEligibleForBulk =
                    !p.isSuspended &&
                    (p.approvalStatus === 'PENDING_APPROVAL' ||
                      p.revisionStatus === 'PENDING_APPROVAL' ||
                      Boolean(p.hasPendingRevision));

                  return (
                    <tr key={p.id} className="hover:bg-[#FDFCF7] transition-colors">
                      <td className="py-3 px-3">
                        <input
                          type="checkbox"
                          disabled={!isEligibleForBulk}
                          checked={isEligibleForBulk && selectedIds.includes(p.id)}
                          onChange={() => isEligibleForBulk && toggleSelect(p.id)}
                          aria-label={`Select ${p.name}`}
                        />
                      </td>
                      <td className="py-3 px-3">
                        <div className="flex items-center gap-2.5 min-w-[190px]">
                          {imgUrl ? (
                            <img
                              src={imgUrl}
                              alt={p.name}
                              className="w-10 h-10 rounded-lg object-cover border border-[#E8E5D9] shrink-0 bg-[#F8F7F2]"
                            />
                          ) : (
                            <div className="w-10 h-10 rounded-lg bg-[#F2F0E8] flex items-center justify-center text-[#6F6E65] shrink-0 font-bold">
                              {String(p.name || 'P').slice(0, 1).toUpperCase()}
                            </div>
                          )}
                          <div className="min-w-0">
                            <p className="font-semibold text-[#1A1A19] line-clamp-1">{p.name}</p>
                            <div className="flex items-center gap-1.5 mt-0.5 text-[11px] text-[#6F6E65]">
                              <span>{p.brand || 'Buildora Verified'}</span>
                              {p.hasPendingRevision && (
                                <Badge variant="warning">Revision</Badge>
                              )}
                              {p.resubmittedAt && p.approvalStatus === 'PENDING_APPROVAL' && (
                                <Badge variant="info">Resubmitted</Badge>
                              )}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td className="py-3 px-3 font-mono text-[11px] text-[#25251F] whitespace-nowrap">
                        {p.sku}
                      </td>
                      <td className="py-3 px-3">
                        <p className="font-medium text-[#1A1A19] line-clamp-1 max-w-[150px]">
                          {p.vendorBusinessName || p.vendorName || 'Vendor'}
                        </p>
                        <p className="text-[10px] text-[#6F6E65] font-mono">{p.vendorId}</p>
                      </td>
                      <td className="py-3 px-3 max-w-[180px]">
                        <p className="text-[#1A1A19] line-clamp-1 font-medium">
                          {p.mainCategoryName || p.department || 'General'}
                        </p>
                        <p className="text-[11px] text-[#6F6E65] line-clamp-1">
                          {p.childCategoryName || p.categoryName || p.category}
                        </p>
                        {p.categoryHierarchyActive === false && (
                          <div className="mt-1">
                            <Badge variant="warning">Category Inactive</Badge>
                          </div>
                        )}
                      </td>
                      <td className="py-3 px-3 font-semibold text-[#1A1A19] whitespace-nowrap">
                        {formatINR(selling)}
                      </td>
                      <td className="py-3 px-3 text-[#6F6E65] whitespace-nowrap">
                        {formatINR(mrpVal)}
                      </td>
                      <td className="py-3 px-3 text-[#25251F] whitespace-nowrap">
                        {p.gstRate ?? 18}%
                      </td>
                      <td className="py-3 px-3 font-medium text-[#1A1A19] whitespace-nowrap">
                        {stockVal.toLocaleString('en-IN')}
                      </td>
                      <td className="py-3 px-3 text-[#6F6E65] whitespace-nowrap">
                        {submittedTs ? formatDateTime(submittedTs) : '—'}
                      </td>
                      <td className="py-3 px-3">
                        <Badge variant={statusBadgeVariant(displayStatus)}>
                          {displayStatus.replace(/_/g, ' ')}
                        </Badge>
                        {displayStatus === 'REJECTED' && p.rejectionReason && (
                          <p
                            className="text-[10px] text-[#DC4444] mt-1 line-clamp-2 max-w-[150px]"
                            title={p.rejectionReason}
                          >
                            {p.rejectionReason}
                          </p>
                        )}
                      </td>
                      <td className="py-3 px-3 text-right whitespace-nowrap">
                        <div className="inline-flex items-center gap-1.5">
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => setViewProductId(p.id)}
                          >
                            <Eye className="w-3.5 h-3.5" /> View / Review
                          </Button>
                          {isPending && (
                            <>
                              <Button
                                size="sm"
                                variant="primary"
                                loading={submittingId === p.id}
                                onClick={() => void handleApproveOne(p)}
                              >
                                <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                              </Button>
                              <Button
                                size="sm"
                                variant="danger"
                                onClick={() => openRejectModal(p)}
                              >
                                <XCircle className="w-3.5 h-3.5" /> Reject
                              </Button>
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
        <TablePagination
          page={meta.page}
          pageSize={meta.limit || 15}
          total={meta.total}
          onPageChange={setPage}
        />
      </Card>

      {/* Review Drawer */}
      <ProductInventoryDetailDrawer
        productId={viewProductId}
        onClose={() => setViewProductId(null)}
        onUpdated={async () => {
          await loadApprovals();
        }}
        onRejectProduct={(product) => {
          setViewProductId(null);
          openRejectModal(product);
        }}
      />

      {/* Reject Reason Modal */}
      <Modal
        open={Boolean(rejectModalProduct)}
        onClose={() => setRejectModalProduct(null)}
        title={`Reject Product: ${rejectModalProduct?.name || ''}`}
      >
        <form onSubmit={submitReject} className="space-y-4">
          <p className="text-xs text-[#6F6E65]">
            Rejection hides this product from customers and immediately displays your reason to the
            vendor so they can correct and resubmit it.
          </p>

          <div className="flex flex-wrap gap-1.5">
            {REJECTION_QUICK_REASONS.map((preset) => (
              <button
                key={preset}
                type="button"
                onClick={() => {
                  setRejectReason(preset);
                  setRejectError(null);
                }}
                className="text-[11px] px-2.5 py-1 rounded-full bg-[#F8F7F2] hover:bg-[#EFD30B]/30 border border-[#E8E5D9] text-[#25251F] transition-colors"
              >
                {preset}
              </button>
            ))}
          </div>

          <div>
            <label className="block text-xs font-medium text-[#25251F] mb-1">
              Rejection Reason *
            </label>
            <textarea
              rows={3}
              required
              value={rejectReason}
              onChange={(e) => {
                setRejectReason(e.target.value);
                if (e.target.value.trim()) setRejectError(null);
              }}
              placeholder="Specify what needs correction (pricing, images, GST, specifications)..."
              className={inputClassName}
            />
            {rejectError && <p className="text-xs text-[#DC4444] mt-1">{rejectError}</p>}
          </div>

          <div className="flex justify-end gap-2">
            <Button type="button" variant="outline" onClick={() => setRejectModalProduct(null)}>
              Cancel
            </Button>
            <Button type="submit" variant="danger" loading={submittingId === rejectModalProduct?.id}>
              Confirm Reject
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
