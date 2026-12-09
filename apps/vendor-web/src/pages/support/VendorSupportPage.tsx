import React, { useEffect, useMemo, useRef, useState } from 'react';
import { useParams, useSearchParams } from 'react-router-dom';
import {
  AlertCircle,
  CheckCircle2,
  Clock,
  FileText,
  LifeBuoy,
  Paperclip,
  Plus,
  RefreshCw,
  Search,
  Send,
  Trash2,
  Upload,
} from 'lucide-react';
import { vendorApi } from '../../services/vendorApi';
import {
  PageHeader,
  Card,
  Button,
  Badge,
  Modal,
  EmptyState,
} from '../../components/common';
import { toast } from '../../store/useToastStore';

interface IssueTypeOption {
  id: string;
  label: string;
  defaultPriority?: string;
}

interface VendorCategoryOption {
  id: string;
  code: string;
  name: string;
  label: string;
  description?: string;
  issueTypes: IssueTypeOption[];
}

interface UploadedAttachment {
  id: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  uploadedAt: string;
}

const VENDOR_STATUS_TABS = [
  { key: 'ALL', label: 'All Tickets' },
  { key: 'OPEN', label: 'Open' },
  { key: 'IN_PROGRESS', label: 'In Progress' },
  { key: 'WAITING_FOR_ADMIN', label: 'Waiting for Admin' },
  { key: 'WAITING_FOR_VENDOR', label: 'Action Needed' },
  { key: 'RESOLVED', label: 'Resolved' },
  { key: 'CLOSED', label: 'Closed' },
  { key: 'RECENTLY_UPDATED', label: 'Recently Updated' },
] as const;

function getStatusVariant(status: string): 'warning' | 'info' | 'success' | 'neutral' | 'danger' {
  switch (status) {
    case 'RESOLVED':
      return 'success';
    case 'ESCALATED':
    case 'REOPENED':
      return 'danger';
    case 'IN_PROGRESS':
    case 'WAITING_FOR_VENDOR':
      return 'info';
    case 'CLOSED':
      return 'neutral';
    default:
      return 'warning';
  }
}

function getPriorityBadgeClass(priority: string) {
  switch (String(priority || '').toUpperCase()) {
    case 'URGENT':
      return 'bg-red-50 text-red-700 border-red-200';
    case 'HIGH':
      return 'bg-amber-50 text-amber-700 border-amber-200';
    case 'LOW':
      return 'bg-slate-50 text-slate-600 border-slate-200';
    default:
      return 'bg-blue-50 text-blue-700 border-blue-200';
  }
}

function formatStatusLabel(status: string) {
  return String(status || 'OPEN')
    .replace(/_/g, ' ')
    .replace(/\b\w/g, (c) => c.toUpperCase());
}

function formatDateTime(iso?: string) {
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

function formatBytes(bytes?: number) {
  const n = Number(bytes || 0);
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KB`;
  return `${(n / (1024 * 1024)).toFixed(2)} MB`;
}

export const VendorSupportPage: React.FC = () => {
  const { ticketId: routeTicketId } = useParams<{ ticketId?: string }>();
  const [searchParams] = useSearchParams();

  const [tickets, setTickets] = useState<any[]>([]);
  const [statusCounts, setStatusCounts] = useState<Record<string, number>>({});
  const [loading, setLoading] = useState(false);

  const [categories, setCategories] = useState<VendorCategoryOption[]>([]);
  const [products, setProducts] = useState<any[]>([]);
  const [orders, setOrders] = useState<any[]>([]);
  const [warehouses, setWarehouses] = useState<any[]>([]);

  const [activeTab, setActiveTab] = useState<string>('ALL');
  const [categoryFilter, setCategoryFilter] = useState<string>('ALL');
  const [searchQuery, setSearchQuery] = useState<string>('');
  const [selectedTicketId, setSelectedTicketId] = useState<string>('');
  const [activeTicketDetail, setActiveTicketDetail] = useState<any | null>(null);

  const [isNewModalOpen, setIsNewModalOpen] = useState(false);
  const [creating, setCreating] = useState(false);
  const [createError, setCreateError] = useState<string | null>(null);
  const [createUploading, setCreateUploading] = useState(false);

  const [formData, setFormData] = useState({
    categoryId: '',
    issueTypeId: '',
    priority: 'NORMAL' as 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT',
    preferredContactMethod: 'IN_APP',
    relatedProductId: '',
    relatedOrderId: '',
    relatedWarehouseId: '',
    subject: '',
    description: '',
    attachments: [] as UploadedAttachment[],
  });

  const [replyText, setReplyText] = useState('');
  const [replyAttachments, setReplyAttachments] = useState<UploadedAttachment[]>([]);
  const [replyUploading, setReplyUploading] = useState(false);
  const [sendingReply, setSendingReply] = useState(false);

  const createFileInputRef = useRef<HTMLInputElement | null>(null);
  const replyFileInputRef = useRef<HTMLInputElement | null>(null);

  const loadTickets = async () => {
    setLoading(true);
    try {
      const res = await vendorApi.getSupportTicketsPaginated({ limit: 50 });
      setTickets(res.data || []);
      setStatusCounts(res.statusCounts || {});
      if (res.data?.length > 0 && !selectedTicketId) {
        setSelectedTicketId(res.data[0].id);
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadTickets();
    vendorApi.getSupportCategories().then((cfg) => {
      const cats: VendorCategoryOption[] = Array.isArray(cfg?.categories) ? cfg.categories : [];
      setCategories(cats);
      if (cats.length > 0) {
        setFormData((prev) => ({
          ...prev,
          categoryId: prev.categoryId || cats[0].id,
          issueTypeId: prev.issueTypeId || cats[0].issueTypes?.[0]?.id || '',
        }));
      }
    });
    vendorApi.getProducts().then((p) => setProducts(Array.isArray(p) ? p : [])).catch(() => {});
    vendorApi.getOrders().then((o) => setOrders(Array.isArray(o) ? o : [])).catch(() => {});
    vendorApi.getWarehouses().then((w) => setWarehouses(Array.isArray(w) ? w : [])).catch(() => {});
  }, []);

  useEffect(() => {
    const qpTicket = routeTicketId || searchParams.get('ticketId') || '';
    if (qpTicket) setSelectedTicketId(qpTicket);
  }, [routeTicketId, searchParams]);

  // Listen to real-time updates for vendor support
  useEffect(() => {
    const handler = (ev: Event) => {
      const custom = ev as CustomEvent<{ event?: string; payload?: any }>;
      const evt = custom.detail?.event;
      if (evt === 'support.ticket.updated' || evt === 'notification.created') {
        void loadTickets();
        if (selectedTicketId) {
          vendorApi.getSupportTicketById(selectedTicketId).then((detail) => {
            if (detail) setActiveTicketDetail(detail);
          });
        }
      }
    };
    window.addEventListener('buildora:vendor:realtime', handler);
    return () => window.removeEventListener('buildora:vendor:realtime', handler);
  }, [selectedTicketId]);

  useEffect(() => {
    if (!selectedTicketId) {
      setActiveTicketDetail(null);
      return;
    }
    let alive = true;
    vendorApi.getSupportTicketById(selectedTicketId).then((detail) => {
      if (alive && detail) setActiveTicketDetail(detail);
    });
    return () => {
      alive = false;
    };
  }, [selectedTicketId, tickets]);

  const filteredTickets = useMemo(() => {
    let list = [...tickets];
    if (activeTab === 'OPEN') {
      list = list.filter((t) => ['NEW', 'OPEN', 'REOPENED'].includes(t.status));
    } else if (activeTab === 'IN_PROGRESS') {
      list = list.filter((t) => ['IN_PROGRESS', 'ESCALATED'].includes(t.status));
    } else if (activeTab === 'WAITING_FOR_ADMIN') {
      list = list.filter((t) =>
        ['NEW', 'OPEN', 'IN_PROGRESS', 'ESCALATED', 'REOPENED'].includes(t.status)
      );
    } else if (activeTab === 'WAITING_FOR_VENDOR') {
      list = list.filter((t) => t.status === 'WAITING_FOR_VENDOR');
    } else if (activeTab === 'RESOLVED') {
      list = list.filter((t) => t.status === 'RESOLVED');
    } else if (activeTab === 'CLOSED') {
      list = list.filter((t) => t.status === 'CLOSED');
    } else if (activeTab === 'RECENTLY_UPDATED') {
      list.sort(
        (a, b) =>
          new Date(b.updatedAt || b.createdAt).getTime() -
          new Date(a.updatedAt || a.createdAt).getTime()
      );
    }

    if (categoryFilter !== 'ALL') {
      list = list.filter(
        (t) => t.category === categoryFilter || t.categoryId === categoryFilter
      );
    }

    const q = searchQuery.trim().toLowerCase();
    if (q) {
      list = list.filter((t) =>
        [
          t.ticketNumber,
          t.subject,
          t.category,
          t.categoryLabel,
          t.issueTypeLabel,
          t.relatedOrderNumber,
          t.relatedProductName,
          t.relatedWarehouseName,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
          .includes(q)
      );
    }

    return list;
  }, [tickets, activeTab, categoryFilter, searchQuery]);

  const activeTicket = useMemo(() => {
    if (
      activeTicketDetail &&
      (activeTicketDetail.id === selectedTicketId ||
        activeTicketDetail.ticketNumber === selectedTicketId)
    ) {
      return activeTicketDetail;
    }
    return (
      filteredTickets.find(
        (t) => t.id === selectedTicketId || t.ticketNumber === selectedTicketId
      ) ||
      tickets.find(
        (t) => t.id === selectedTicketId || t.ticketNumber === selectedTicketId
      ) ||
      null
    );
  }, [activeTicketDetail, filteredTickets, tickets, selectedTicketId]);

  const selectedCategory = useMemo(
    () => categories.find((c) => c.id === formData.categoryId) || categories[0],
    [categories, formData.categoryId]
  );

  const handleCategoryChange = (catId: string) => {
    const found = categories.find((c) => c.id === catId);
    const firstIssue = found?.issueTypes?.[0];
    setFormData((prev) => ({
      ...prev,
      categoryId: catId,
      issueTypeId: firstIssue?.id || '',
      priority: (firstIssue?.defaultPriority as any) || prev.priority || 'NORMAL',
    }));
  };

  const handleUploadAttachments = async (
    files: FileList | null,
    target: 'CREATE' | 'REPLY'
  ) => {
    if (!files || files.length === 0) return;
    const list = Array.from(files).slice(0, 3);
    if (target === 'CREATE') {
      setCreateUploading(true);
      setCreateError(null);
    } else {
      setReplyUploading(true);
    }

    const uploaded: UploadedAttachment[] = [];
    for (const file of list) {
      const res = await vendorApi.uploadSupportAttachment(file);
      if (res.success && res.data) {
        uploaded.push(res.data);
      } else {
        const msg = res.message || `Failed to upload ${file.name}.`;
        if (target === 'CREATE') setCreateError(msg);
        else toast.error(msg);
      }
    }

    if (uploaded.length > 0) {
      if (target === 'CREATE') {
        setFormData((prev) => ({
          ...prev,
          attachments: [...prev.attachments, ...uploaded].slice(0, 3),
        }));
      } else {
        setReplyAttachments((prev) => [...prev, ...uploaded].slice(0, 3));
      }
    }

    if (target === 'CREATE') setCreateUploading(false);
    else setReplyUploading(false);
  };

  const handleOpenAttachment = async (att: any) => {
    const key = att?.storageKey;
    if (!key) return;
    const blobUrl = await vendorApi.fetchSupportAttachmentBlobUrl(key);
    if (!blobUrl) {
      toast.error('Unable to download attachment.');
      return;
    }
    const win = window.open(blobUrl, '_blank', 'noopener,noreferrer');
    if (!win) {
      const link = document.createElement('a');
      link.href = blobUrl;
      link.download = att.fileName || key;
      link.click();
    }
    setTimeout(() => URL.revokeObjectURL(blobUrl), 60000);
  };

  const handleCreateTicket = async (e: React.FormEvent) => {
    e.preventDefault();
    setCreateError(null);
    if (!formData.subject.trim() || formData.subject.trim().length < 4) {
      setCreateError('Please enter a brief subject (at least 4 characters).');
      return;
    }
    if (!formData.description.trim() || formData.description.trim().length < 10) {
      setCreateError('Please provide a detailed description (at least 10 characters).');
      return;
    }

    setCreating(true);
    try {
      const cat = selectedCategory;
      const issue = cat?.issueTypes?.find((it) => it.id === formData.issueTypeId);
      const created: any = await vendorApi.createSupportTicket({
        categoryId: cat?.id,
        category: cat?.code || 'DARK_STORE_LOGISTICS',
        issueTypeId: issue?.id,
        issueType: issue?.label,
        priority: formData.priority,
        preferredContactMethod: formData.preferredContactMethod,
        relatedProductId: formData.relatedProductId || undefined,
        relatedOrderId: formData.relatedOrderId || undefined,
        relatedWarehouseId: formData.relatedWarehouseId || undefined,
        subject: formData.subject.trim(),
        description: formData.description.trim(),
        attachments: formData.attachments,
      });

      toast.success(`Support ticket ${created?.ticketNumber || ''} raised and assigned to Admin.`);
      setIsNewModalOpen(false);
      setFormData((prev) => ({
        ...prev,
        relatedProductId: '',
        relatedOrderId: '',
        relatedWarehouseId: '',
        subject: '',
        description: '',
        attachments: [],
      }));
      if (created?.id) {
        setSelectedTicketId(created.id);
        setActiveTicketDetail(created);
      }
      await loadTickets();
    } catch (err: any) {
      setCreateError(err?.message || 'Failed to submit support ticket.');
    } finally {
      setCreating(false);
    }
  };

  const handleSendReply = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeTicket || (!replyText.trim() && replyAttachments.length === 0) || sendingReply) {
      return;
    }
    setSendingReply(true);
    try {
      const updated = await vendorApi.addSupportTicketMessage(
        activeTicket.id,
        replyText.trim() || 'Attached supporting document(s).',
        replyAttachments
      );
      setReplyText('');
      setReplyAttachments([]);
      toast.success('Reply sent to Company Admin support.');
      if (updated?.id) setActiveTicketDetail(updated);
      await loadTickets();
    } catch (err: any) {
      toast.error(err?.message || 'Failed to send reply.');
    } finally {
      setSendingReply(false);
    }
  };

  const tabCount = (tabKey: string) => {
    if (tabKey === 'ALL') return statusCounts.ALL ?? tickets.length;
    if (tabKey === 'OPEN') {
      return (statusCounts.NEW || 0) + (statusCounts.OPEN || 0) + (statusCounts.REOPENED || 0);
    }
    if (tabKey === 'IN_PROGRESS') {
      return (statusCounts.IN_PROGRESS || 0) + (statusCounts.ESCALATED || 0);
    }
    if (tabKey === 'WAITING_FOR_ADMIN') {
      return (
        (statusCounts.NEW || 0) +
        (statusCounts.OPEN || 0) +
        (statusCounts.IN_PROGRESS || 0) +
        (statusCounts.ESCALATED || 0) +
        (statusCounts.REOPENED || 0)
      );
    }
    if (tabKey === 'RECENTLY_UPDATED') return tickets.length;
    return statusCounts[tabKey] ?? 0;
  };

  return (
    <div className="space-y-6 pb-8">
      <PageHeader
        title="Vendor Support Center"
        description="Raise partner issues for catalog approvals, dark store dispatch, commission payouts, KYC, or platform technical help."
        actions={
          <div className="flex items-center gap-2">
            <Button
              variant="outline"
              size="sm"
              onClick={() => void loadTickets()}
              leftIcon={<RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} />}
            >
              Refresh
            </Button>
            <Button
              variant="primary"
              size="sm"
              onClick={() => {
                setCreateError(null);
                setIsNewModalOpen(true);
              }}
              leftIcon={<Plus className="w-4 h-4" />}
            >
              Raise New Support Ticket
            </Button>
          </div>
        }
      />

      {/* Search & Filter Toolbar */}
      <Card className="p-4 space-y-4">
        <div className="flex flex-col md:flex-row gap-3">
          <div className="relative flex-1">
            <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search by ticket #, subject, order #, product, or warehouse..."
              className="w-full pl-9 pr-3 py-2 text-sm border border-slate-200 rounded-lg focus:outline-none focus:ring-2 focus:ring-amber-500/20"
            />
          </div>
          <select
            value={categoryFilter}
            onChange={(e) => setCategoryFilter(e.target.value)}
            className="px-3 py-2 text-sm border border-slate-200 rounded-lg bg-white text-slate-700"
          >
            <option value="ALL">All Categories</option>
            {categories.map((cat) => (
              <option key={cat.id} value={cat.code}>
                {cat.name}
              </option>
            ))}
          </select>
        </div>

        <div className="flex items-center gap-2 overflow-x-auto pb-1">
          {VENDOR_STATUS_TABS.map((tab) => {
            const isActive = activeTab === tab.key;
            return (
              <button
                key={tab.key}
                type="button"
                onClick={() => setActiveTab(tab.key)}
                className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-semibold border whitespace-nowrap transition-colors ${
                  isActive
                    ? 'bg-slate-900 text-white border-slate-900'
                    : 'bg-white text-slate-600 border-slate-200 hover:bg-slate-50'
                }`}
              >
                <span>{tab.label}</span>
                <span
                  className={`px-1.5 py-0.5 rounded-full text-[10px] font-bold ${
                    isActive ? 'bg-white/20 text-white' : 'bg-slate-100 text-slate-700'
                  }`}
                >
                  {tabCount(tab.key)}
                </span>
              </button>
            );
          })}
        </div>
      </Card>

      {/* Tickets List + Conversation */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
        <div className="lg:col-span-4 space-y-3 max-h-[720px] overflow-y-auto pr-1">
          {filteredTickets.length === 0 ? (
            <EmptyState
              icon={<LifeBuoy className="w-5 h-5" />}
              title={tickets.length === 0 ? 'No vendor tickets' : 'No matching tickets'}
              description="Raise a support ticket for settlement, catalog, dispatch, or warehouse assistance."
              action={
                <Button size="sm" variant="primary" onClick={() => setIsNewModalOpen(true)}>
                  Raise Support Ticket
                </Button>
              }
            />
          ) : (
            filteredTickets.map((t) => {
              const isSelected = activeTicket?.id === t.id;
              return (
                <Card
                  key={t.id}
                  onClick={() => setSelectedTicketId(t.id)}
                  className={`p-4 cursor-pointer transition-all ${
                    isSelected
                      ? 'ring-2 ring-amber-500 border-amber-500 bg-amber-50/20'
                      : 'hover:bg-slate-50'
                  }`}
                >
                  <div className="flex items-start justify-between gap-2 mb-1.5">
                    <div className="min-w-0">
                      <span className="text-[11px] font-mono font-bold text-slate-500">
                        {t.ticketNumber || t.id}
                      </span>
                      <h4 className="font-semibold text-sm text-slate-900 line-clamp-1">
                        {t.subject}
                      </h4>
                    </div>
                    <Badge variant={getStatusVariant(t.status)}>
                      {formatStatusLabel(t.status)}
                    </Badge>
                  </div>
                  <p className="text-xs text-slate-500 line-clamp-2 mb-2">{t.description}</p>
                  <div className="flex flex-wrap items-center justify-between gap-1 text-[11px] text-slate-400 pt-2 border-t border-slate-100">
                    <span
                      className={`px-1.5 py-0.5 rounded border text-[10px] font-semibold ${getPriorityBadgeClass(
                        t.priority
                      )}`}
                    >
                      {t.priority}
                    </span>
                    <span className="truncate max-w-[140px]">
                      {t.categoryLabel || String(t.category || '').replace(/_/g, ' ')}
                    </span>
                    <span>{formatDateTime(t.updatedAt || t.createdAt)}</span>
                  </div>
                </Card>
              );
            })
          )}
        </div>

        <div className="lg:col-span-8">
          {activeTicket ? (
            <Card className="p-0 overflow-hidden flex flex-col min-h-[600px]">
              <div className="p-5 border-b border-slate-100 bg-slate-50/60 space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-mono text-xs font-bold px-2 py-0.5 bg-slate-200 text-slate-800 rounded">
                      {activeTicket.ticketNumber || activeTicket.id}
                    </span>
                    <Badge variant={getStatusVariant(activeTicket.status)}>
                      {formatStatusLabel(activeTicket.status)}
                    </Badge>
                    <span
                      className={`px-2 py-0.5 rounded border text-[11px] font-semibold ${getPriorityBadgeClass(
                        activeTicket.priority
                      )}`}
                    >
                      {activeTicket.priority} Priority
                    </span>
                  </div>
                  {activeTicket.slaDueAt && !['RESOLVED', 'CLOSED'].includes(activeTicket.status) && (
                    <span className="inline-flex items-center gap-1 text-xs text-slate-600">
                      <Clock className="w-3.5 h-3.5" />
                      SLA Due: {formatDateTime(activeTicket.slaDueAt)}
                    </span>
                  )}
                </div>

                <div>
                  <p className="text-xs font-semibold text-amber-700">
                    {activeTicket.categoryLabel || activeTicket.category}
                    {activeTicket.issueTypeLabel ? ` › ${activeTicket.issueTypeLabel}` : ''}
                  </p>
                  <h3 className="font-bold text-slate-900 text-lg mt-0.5">
                    {activeTicket.subject}
                  </h3>
                  <p className="text-xs text-slate-500 mt-1">
                    Created {formatDateTime(activeTicket.createdAt)}
                  </p>
                </div>

                {(activeTicket.relatedProductName ||
                  activeTicket.relatedOrderNumber ||
                  activeTicket.relatedOrderId ||
                  activeTicket.relatedWarehouseName) && (
                  <div className="p-3 rounded-lg bg-white border border-slate-200 text-xs text-slate-700 flex flex-wrap gap-x-4 gap-y-1">
                    {activeTicket.relatedProductName && (
                      <span>
                        Product: <strong>{activeTicket.relatedProductName}</strong>
                      </span>
                    )}
                    {(activeTicket.relatedOrderNumber || activeTicket.relatedOrderId) && (
                      <span>
                        Order:{' '}
                        <strong>
                          {activeTicket.relatedOrderNumber || activeTicket.relatedOrderId}
                        </strong>
                      </span>
                    )}
                    {activeTicket.relatedWarehouseName && (
                      <span>
                        Warehouse: <strong>{activeTicket.relatedWarehouseName}</strong>
                      </span>
                    )}
                  </div>
                )}

                {activeTicket.resolutionSummary && (
                  <div className="p-3 rounded-lg bg-emerald-50 border border-emerald-200 text-xs text-emerald-900 flex items-start gap-2">
                    <CheckCircle2 className="w-4 h-4 shrink-0 text-emerald-700 mt-0.5" />
                    <div>
                      <p className="font-bold">Resolution Note</p>
                      <p>{activeTicket.resolutionSummary}</p>
                    </div>
                  </div>
                )}

                {Array.isArray(activeTicket.attachments) && activeTicket.attachments.length > 0 && (
                  <div className="flex flex-wrap gap-2">
                    {activeTicket.attachments.map((att: any) => (
                      <button
                        key={att.id || att.storageKey}
                        type="button"
                        onClick={() => void handleOpenAttachment(att)}
                        className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-md border border-slate-200 bg-white hover:bg-slate-50 text-xs text-slate-700"
                      >
                        <FileText className="w-3.5 h-3.5 text-amber-600" />
                        <span className="max-w-[160px] truncate">{att.fileName}</span>
                        <span className="text-slate-400">({formatBytes(att.fileSize)})</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>

              {/* Conversation Thread */}
              <div className="flex-1 p-5 space-y-4 overflow-y-auto max-h-[380px] bg-slate-50/30">
                {(activeTicket.messages || []).map((msg: any, idx: number) => {
                  const isVendor = msg.sender === 'VENDOR';
                  const isSystem = msg.sender === 'SYSTEM';
                  return (
                    <div
                      key={msg.id || idx}
                      className={`flex flex-col ${
                        isSystem ? 'items-center' : isVendor ? 'items-end' : 'items-start'
                      }`}
                    >
                      <div
                        className={`p-3.5 rounded-xl text-sm ${
                          isSystem
                            ? 'bg-slate-100 text-slate-600 text-xs border border-slate-200 max-w-md text-center'
                            : isVendor
                              ? 'bg-slate-900 text-white rounded-tr-none max-w-[82%]'
                              : 'bg-white border border-slate-200 text-slate-800 rounded-tl-none shadow-sm max-w-[82%]'
                        }`}
                      >
                        {!isSystem && (
                          <div className="text-[11px] font-bold opacity-75 mb-1">
                            {isVendor ? 'You (Vendor)' : msg.senderName || 'BUILDORA 60 Admin Team'}
                          </div>
                        )}
                        <p className="whitespace-pre-wrap text-xs sm:text-sm leading-relaxed">
                          {msg.text || msg.message}
                        </p>

                        {Array.isArray(msg.attachments) && msg.attachments.length > 0 && (
                          <div className="mt-2 flex flex-wrap gap-1.5">
                            {msg.attachments.map((att: any) => (
                              <button
                                key={att.id || att.storageKey}
                                type="button"
                                onClick={() => void handleOpenAttachment(att)}
                                className={`inline-flex items-center gap-1 px-2 py-1 rounded text-[11px] ${
                                  isVendor
                                    ? 'bg-white/15 text-white hover:bg-white/25'
                                    : 'bg-slate-100 text-slate-700 hover:bg-slate-200'
                                }`}
                              >
                                <Paperclip className="w-3 h-3" />
                                <span className="max-w-[140px] truncate">{att.fileName}</span>
                              </button>
                            ))}
                          </div>
                        )}
                      </div>
                      <span className="text-[10px] text-slate-400 mt-1 px-1">
                        {formatDateTime(msg.createdAt || msg.timestamp)}
                      </span>
                    </div>
                  );
                })}
              </div>

              {/* Reply Input */}
              {activeTicket.status === 'CLOSED' ? (
                <div className="p-4 border-t border-slate-100 bg-slate-50 text-xs text-slate-600 flex flex-wrap items-center justify-between gap-2">
                  <span>
                    Ticket {activeTicket.ticketNumber} is closed. Raise a follow-up ticket if this issue recurs.
                  </span>
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => {
                      setFormData((prev) => ({
                        ...prev,
                        subject: `Follow-up: ${activeTicket.ticketNumber} - ${activeTicket.subject}`,
                      }));
                      setIsNewModalOpen(true);
                    }}
                  >
                    New Follow-Up
                  </Button>
                </div>
              ) : (
                <form
                  onSubmit={handleSendReply}
                  className="p-4 border-t border-slate-100 bg-white space-y-2"
                >
                  {replyAttachments.length > 0 && (
                    <div className="flex flex-wrap gap-1.5">
                      {replyAttachments.map((att) => (
                        <span
                          key={att.storageKey}
                          className="inline-flex items-center gap-1 px-2 py-1 rounded bg-amber-50 border border-amber-200 text-[11px] text-amber-900"
                        >
                          <Paperclip className="w-3 h-3" />
                          <span className="max-w-[140px] truncate">{att.fileName}</span>
                          <button
                            type="button"
                            onClick={() =>
                              setReplyAttachments((prev) =>
                                prev.filter((a) => a.storageKey !== att.storageKey)
                              )
                            }
                            className="hover:text-red-600"
                          >
                            <Trash2 className="w-3 h-3" />
                          </button>
                        </span>
                      ))}
                    </div>
                  )}

                  <div className="flex gap-2 items-center">
                    <input
                      ref={replyFileInputRef}
                      type="file"
                      accept=".pdf,.jpg,.jpeg,.png,.webp"
                      multiple
                      className="hidden"
                      onChange={(e) => {
                        void handleUploadAttachments(e.target.files, 'REPLY');
                        e.target.value = '';
                      }}
                    />
                    <Button
                      type="button"
                      variant="outline"
                      size="md"
                      onClick={() => replyFileInputRef.current?.click()}
                      disabled={replyUploading || replyAttachments.length >= 3}
                      title="Attach file (max 3 files, 5MB each)"
                    >
                      <Paperclip className="w-4 h-4" />
                    </Button>
                    <input
                      type="text"
                      value={replyText}
                      onChange={(e) => setReplyText(e.target.value)}
                      placeholder={
                        replyUploading
                          ? 'Uploading attachment...'
                          : 'Write a message to BUILDORA 60 Admin Team...'
                      }
                      className="flex-1 min-w-0 px-3 py-2 text-sm border border-slate-200 rounded-lg focus:outline-none focus:ring-2 focus:ring-amber-500/20"
                    />
                    <Button
                      type="submit"
                      variant="primary"
                      size="md"
                      isLoading={sendingReply}
                      disabled={replyUploading}
                      leftIcon={<Send className="w-4 h-4" />}
                    >
                      Send
                    </Button>
                  </div>
                </form>
              )}
            </Card>
          ) : (
            <EmptyState
              icon={<LifeBuoy className="w-5 h-5" />}
              title="Select a ticket to view updates"
              description="Choose any ticket from the left list or raise a new support ticket for Admin review."
            />
          )}
        </div>
      </div>

      {/* Create Ticket Modal */}
      <Modal
        isOpen={isNewModalOpen}
        onClose={() => setIsNewModalOpen(false)}
        title="Raise Partner Support Ticket"
      >
        <form onSubmit={handleCreateTicket} className="space-y-4">
          {createError && (
            <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 flex items-center gap-2">
              <AlertCircle className="w-4 h-4 shrink-0" />
              <span>{createError}</span>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Category *
              </label>
              <select
                value={formData.categoryId}
                onChange={(e) => handleCategoryChange(e.target.value)}
                className="w-full px-3 py-2 text-xs sm:text-sm border border-slate-200 rounded-lg bg-white"
              >
                {categories.map((cat) => (
                  <option key={cat.id} value={cat.id}>
                    {cat.name}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Issue Type *
              </label>
              <select
                value={formData.issueTypeId}
                onChange={(e) => {
                  const issue = selectedCategory?.issueTypes?.find(
                    (it) => it.id === e.target.value
                  );
                  setFormData((prev) => ({
                    ...prev,
                    issueTypeId: e.target.value,
                    priority: (issue?.defaultPriority as any) || prev.priority,
                  }));
                }}
                className="w-full px-3 py-2 text-xs sm:text-sm border border-slate-200 rounded-lg bg-white"
              >
                {(selectedCategory?.issueTypes || []).map((it) => (
                  <option key={it.id} value={it.id}>
                    {it.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Related Product (Optional)
              </label>
              <select
                value={formData.relatedProductId}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, relatedProductId: e.target.value }))
                }
                className="w-full px-3 py-2 text-xs border border-slate-200 rounded-lg bg-white"
              >
                <option value="">None</option>
                {products.map((p: any) => (
                  <option key={p.id} value={p.id}>
                    {p.name}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Related Order (Optional)
              </label>
              <select
                value={formData.relatedOrderId}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, relatedOrderId: e.target.value }))
                }
                className="w-full px-3 py-2 text-xs border border-slate-200 rounded-lg bg-white"
              >
                <option value="">None</option>
                {orders.map((o: any) => (
                  <option key={o.id || o.vendorOrderId} value={o.orderId || o.id}>
                    {o.orderNumber || o.vendorOrderId || o.id}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Warehouse / Hub (Optional)
              </label>
              <select
                value={formData.relatedWarehouseId}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, relatedWarehouseId: e.target.value }))
                }
                className="w-full px-3 py-2 text-xs border border-slate-200 rounded-lg bg-white"
              >
                <option value="">None</option>
                {warehouses.map((w: any) => (
                  <option key={w.id} value={w.id}>
                    {w.name || w.code || w.id}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Priority Level
              </label>
              <select
                value={formData.priority}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, priority: e.target.value as any }))
                }
                className="w-full px-3 py-2 text-xs sm:text-sm border border-slate-200 rounded-lg bg-white"
              >
                <option value="LOW">Low</option>
                <option value="NORMAL">Normal</option>
                <option value="HIGH">High</option>
                <option value="URGENT">Urgent (Dispatch / Payout Blocker)</option>
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Preferred Contact
              </label>
              <select
                value={formData.preferredContactMethod}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, preferredContactMethod: e.target.value }))
                }
                className="w-full px-3 py-2 text-xs sm:text-sm border border-slate-200 rounded-lg bg-white"
              >
                <option value="IN_APP">In-App Updates</option>
                <option value="PHONE">Phone Call</option>
                <option value="EMAIL">Email</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Subject *
            </label>
            <input
              type="text"
              required
              value={formData.subject}
              onChange={(e) => setFormData((prev) => ({ ...prev, subject: e.target.value }))}
              placeholder="e.g., Product approval pending or payout reconciliation query"
              className="w-full px-3 py-2 text-sm border border-slate-200 rounded-lg"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Detailed Description *
            </label>
            <textarea
              rows={4}
              required
              value={formData.description}
              onChange={(e) =>
                setFormData((prev) => ({ ...prev, description: e.target.value }))
              }
              placeholder="Include product SKU, settlement ID, dispatch vehicle number, or exact error..."
              className="w-full px-3 py-2 text-sm border border-slate-200 rounded-lg"
            />
          </div>

          <div className="space-y-2">
            <label className="block text-xs font-semibold text-slate-700">
              Supporting Documents / Screenshots (Max 3 files, 5MB each)
            </label>
            <input
              ref={createFileInputRef}
              type="file"
              accept=".pdf,.jpg,.jpeg,.png,.webp"
              multiple
              className="hidden"
              onChange={(e) => {
                void handleUploadAttachments(e.target.files, 'CREATE');
                e.target.value = '';
              }}
            />
            <div className="flex flex-wrap items-center gap-2">
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() => createFileInputRef.current?.click()}
                disabled={createUploading || formData.attachments.length >= 3}
                leftIcon={<Upload className="w-3.5 h-3.5" />}
              >
                {createUploading ? 'Uploading...' : 'Attach File'}
              </Button>
              {formData.attachments.map((att) => (
                <span
                  key={att.storageKey}
                  className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded bg-slate-100 border border-slate-200 text-xs text-slate-700"
                >
                  <Paperclip className="w-3 h-3" />
                  <span className="max-w-[140px] truncate">{att.fileName}</span>
                  <button
                    type="button"
                    onClick={() =>
                      setFormData((prev) => ({
                        ...prev,
                        attachments: prev.attachments.filter(
                          (a) => a.storageKey !== att.storageKey
                        ),
                      }))
                    }
                    className="hover:text-red-600"
                  >
                    <Trash2 className="w-3 h-3" />
                  </button>
                </span>
              ))}
            </div>
          </div>

          <div className="flex justify-end gap-2 pt-2">
            <Button variant="outline" type="button" onClick={() => setIsNewModalOpen(false)}>
              Cancel
            </Button>
            <Button
              variant="primary"
              type="submit"
              isLoading={creating}
              disabled={createUploading}
            >
              Submit Support Ticket
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
