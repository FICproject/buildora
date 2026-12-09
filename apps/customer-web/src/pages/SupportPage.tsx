import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useParams, useSearchParams } from 'react-router-dom';
import {
  AlertCircle,
  ArrowUpRight,
  CheckCircle2,
  Clock,
  ExternalLink,
  FileText,
  Headphones,
  LifeBuoy,
  Paperclip,
  PhoneCall,
  Plus,
  RefreshCw,
  Search,
  Send,
  ShieldAlert,
  Trash2,
  Upload,
} from 'lucide-react';
import { useSupportStore, SupportTicketItem } from '../store/useSupportStore';
import { useOrderStore } from '../store/useOrderStore';
import { api } from '../services/api';
import { Button } from '../components/ui/Button';
import { Modal } from '../components/ui/Modal';
import { sanitizeSupportPhone } from '@buildora/utils';

interface CategoryIssueType {
  id: string;
  label: string;
  defaultPriority?: string;
}

interface SupportCategoryOption {
  id: string;
  code: string;
  name: string;
  label: string;
  description?: string;
  issueTypes: CategoryIssueType[];
}

interface UploadedAttachment {
  id: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  uploadedAt: string;
}

const STATUS_TABS = [
  { key: 'ALL', label: 'My Support Tickets' },
  { key: 'OPEN', label: 'Open' },
  { key: 'IN_PROGRESS', label: 'In Progress' },
  { key: 'WAITING_FOR_CUSTOMER', label: 'Needs Info' },
  { key: 'RESOLVED', label: 'Resolved' },
  { key: 'CLOSED', label: 'Closed' },
  { key: 'RECENTLY_UPDATED', label: 'Recently Updated' },
] as const;

const STATUS_BADGE_MAP: Record<string, string> = {
  NEW: 'bg-blue-100 text-blue-800 border-blue-200',
  OPEN: 'bg-amber-100 text-amber-800 border-amber-200',
  IN_PROGRESS: 'bg-indigo-100 text-indigo-800 border-indigo-200',
  WAITING_FOR_CUSTOMER: 'bg-orange-100 text-orange-800 border-orange-200',
  WAITING_FOR_VENDOR: 'bg-purple-100 text-purple-800 border-purple-200',
  ESCALATED: 'bg-red-100 text-red-800 border-red-200',
  RESOLVED: 'bg-emerald-100 text-emerald-800 border-emerald-200',
  CLOSED: 'bg-slate-200 text-slate-700 border-slate-300',
  REOPENED: 'bg-rose-100 text-rose-800 border-rose-200',
};

const PRIORITY_BADGE_MAP: Record<string, string> = {
  URGENT: 'bg-red-50 text-red-700 border-red-200',
  HIGH: 'bg-amber-50 text-amber-700 border-amber-200',
  NORMAL: 'bg-blue-50 text-blue-700 border-blue-200',
  LOW: 'bg-slate-50 text-slate-600 border-slate-200',
};

function formatStatusText(status: string) {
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

export const SupportPage: React.FC = () => {
  const { ticketId: routeTicketId } = useParams<{ ticketId?: string }>();
  const [searchParams, setSearchParams] = useSearchParams();

  const { tickets, statusCounts, isLoading, syncTickets, createTicket, addMessage } =
    useSupportStore();
  const { orders, syncWithBackend: syncOrders } = useOrderStore();

  const [categories, setCategories] = useState<SupportCategoryOption[]>([]);
  const [contactInfo, setContactInfo] = useState<{
    phone?: string;
    email?: string;
    hours?: string;
  }>({});
  const [refundPolicySummary, setRefundPolicySummary] = useState<string>(
    'Refund & return requests undergo specialist review before approval. Raising a ticket does not auto-approve a refund.'
  );

  const [activeTab, setActiveTab] = useState<string>('ALL');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedTicketId, setSelectedTicketId] = useState<string>('');
  const [selectedTicketDetail, setSelectedTicketDetail] = useState<SupportTicketItem | null>(null);

  const [replyMessage, setReplyMessage] = useState('');
  const [replyAttachments, setReplyAttachments] = useState<UploadedAttachment[]>([]);
  const [replyUploading, setReplyUploading] = useState(false);
  const [replyError, setReplyError] = useState<string | null>(null);
  const [replySending, setReplySending] = useState(false);

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [submittingTicket, setSubmittingTicket] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);
  const [formUploading, setFormUploading] = useState(false);
  const [submitBanner, setSubmitBanner] = useState<string | null>(null);
  const bannerTimerRef = useRef<number | null>(null);

  const clearBannerTimer = () => {
    if (bannerTimerRef.current !== null) {
      window.clearTimeout(bannerTimerRef.current);
      bannerTimerRef.current = null;
    }
  };

  useEffect(() => {
    return () => {
      clearBannerTimer();
    };
  }, []);

  const showAutoDismissBanner = (message: string) => {
    clearBannerTimer();
    setSubmitBanner(message);
    bannerTimerRef.current = window.setTimeout(() => {
      setSubmitBanner(null);
      bannerTimerRef.current = null;
    }, 5000);
  };

  const validatedSupportPhone = useMemo(
    () => sanitizeSupportPhone(contactInfo.phone),
    [contactInfo.phone]
  );

  const [formData, setFormData] = useState({
    categoryId: '',
    issueTypeId: '',
    priority: 'NORMAL' as 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT',
    preferredContactMethod: 'IN_APP',
    relatedOrderId: '',
    relatedProductId: '',
    affectedQuantity: '' as string,
    subject: '',
    description: '',
    attachments: [] as UploadedAttachment[],
  });

  const createFileInputRef = useRef<HTMLInputElement | null>(null);
  const replyFileInputRef = useRef<HTMLInputElement | null>(null);

  // Load initial categories, tickets, and customer orders
  useEffect(() => {
    void syncTickets();
    void syncOrders();
    api.getSupportCategories().then((cfg) => {
      const cats: SupportCategoryOption[] = Array.isArray(cfg?.categories) ? cfg.categories : [];
      setCategories(cats);
      if (cfg?.contact) setContactInfo(cfg.contact);
      if (cfg?.refundPolicySummary) {
        const note =
          typeof cfg.refundPolicySummary === 'string'
            ? cfg.refundPolicySummary
            : cfg.refundPolicySummary?.note;
        if (note) setRefundPolicySummary(note);
      }
      if (cats.length > 0) {
        setFormData((prev) => ({
          ...prev,
          categoryId: prev.categoryId || cats[0].id,
          issueTypeId: prev.issueTypeId || cats[0].issueTypes?.[0]?.id || '',
        }));
      }
    });
  }, [syncTickets, syncOrders]);

  // Handle deep-links from OrdersPage or Notifications (?orderId=&productId=&new=1&ticketId=)
  useEffect(() => {
    const qpTicket = routeTicketId || searchParams.get('ticketId') || '';
    const qpOrder = searchParams.get('orderId') || '';
    const qpProduct = searchParams.get('productId') || '';
    const qpNew = searchParams.get('new');

    if (qpTicket) {
      setSelectedTicketId(qpTicket);
    }

    if (qpNew === '1' || qpOrder) {
      setFormData((prev) => ({
        ...prev,
        relatedOrderId: qpOrder || prev.relatedOrderId,
        relatedProductId: qpProduct || prev.relatedProductId,
      }));
      if (qpNew === '1') {
        setIsModalOpen(true);
      }
    }
  }, [routeTicketId, searchParams]);

  // Listen to real-time support updates
  useEffect(() => {
    const onRealtimeSupport = () => {
      void syncTickets();
      if (selectedTicketId) {
        api.getSupportTicketById(selectedTicketId).then((detail) => {
          if (detail) setSelectedTicketDetail(detail);
        });
      }
    };
    window.addEventListener('buildora:realtime:support', onRealtimeSupport);
    return () => window.removeEventListener('buildora:realtime:support', onRealtimeSupport);
  }, [syncTickets, selectedTicketId]);

  // Filter + search tickets locally in addition to server sync
  const filteredTickets = useMemo(() => {
    let list = [...tickets];
    if (activeTab === 'OPEN') {
      list = list.filter((t) => ['NEW', 'OPEN', 'REOPENED'].includes(t.status));
    } else if (activeTab === 'IN_PROGRESS') {
      list = list.filter((t) => ['IN_PROGRESS', 'ESCALATED'].includes(t.status));
    } else if (activeTab === 'WAITING_FOR_CUSTOMER') {
      list = list.filter((t) => t.status === 'WAITING_FOR_CUSTOMER');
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

    const q = searchQuery.trim().toLowerCase();
    if (q) {
      list = list.filter((t) => {
        const haystack = [
          t.ticketNumber,
          t.subject,
          t.category,
          t.categoryLabel,
          t.issueTypeLabel,
          t.relatedOrderNumber,
          t.relatedOrderId,
          t.relatedProductName,
          t.description,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();
        return haystack.includes(q);
      });
    }
    return list;
  }, [tickets, activeTab, searchQuery]);

  // Ensure a ticket is selected when list loads
  useEffect(() => {
    if (!selectedTicketId && filteredTickets.length > 0) {
      setSelectedTicketId(filteredTickets[0].id);
    }
  }, [filteredTickets, selectedTicketId]);

  // Fetch full selected ticket detail (includes enriched attachments & messages)
  useEffect(() => {
    if (!selectedTicketId) {
      setSelectedTicketDetail(null);
      return;
    }
    let active = true;
    api.getSupportTicketById(selectedTicketId).then((detail) => {
      if (active && detail) setSelectedTicketDetail(detail);
    });
    return () => {
      active = false;
    };
  }, [selectedTicketId, tickets]);

  const activeTicket = useMemo(() => {
    if (selectedTicketDetail && (selectedTicketDetail.id === selectedTicketId || selectedTicketDetail.ticketNumber === selectedTicketId)) {
      return selectedTicketDetail;
    }
    return (
      filteredTickets.find((t) => t.id === selectedTicketId || t.ticketNumber === selectedTicketId) ||
      tickets.find((t) => t.id === selectedTicketId || t.ticketNumber === selectedTicketId) ||
      null
    );
  }, [selectedTicketDetail, filteredTickets, tickets, selectedTicketId]);

  const selectedCategory = useMemo(
    () => categories.find((c) => c.id === formData.categoryId) || categories[0],
    [categories, formData.categoryId]
  );

  const selectedOrder = useMemo(() => {
    if (!formData.relatedOrderId) return null;
    return (
      orders.find(
        (o: any) =>
          o.id === formData.relatedOrderId || o.orderNumber === formData.relatedOrderId
      ) || null
    );
  }, [orders, formData.relatedOrderId]);

  const orderItems = useMemo(() => {
    if (!selectedOrder) return [];
    return Array.isArray((selectedOrder as any).items) ? (selectedOrder as any).items : [];
  }, [selectedOrder]);

  const selectedOrderItem = useMemo(() => {
    if (!formData.relatedProductId) return null;
    return (
      orderItems.find((i: any) => i.productId === formData.relatedProductId) || null
    );
  }, [orderItems, formData.relatedProductId]);

  const showsRefundBanner = useMemo(() => {
    const code = String(selectedCategory?.code || '').toUpperCase();
    const issueLabel = String(
      selectedCategory?.issueTypes?.find((it) => it.id === formData.issueTypeId)?.label || ''
    ).toLowerCase();
    return (
      code.includes('REFUND') ||
      code.includes('PAYMENT') ||
      code.includes('RETURN') ||
      issueLabel.includes('refund') ||
      issueLabel.includes('return')
    );
  }, [selectedCategory, formData.issueTypeId]);

  const handleCategoryChange = (catId: string) => {
    const found = categories.find((c) => c.id === catId);
    const firstIssue = found?.issueTypes?.[0];
    setFormData((prev) => ({
      ...prev,
      categoryId: catId,
      issueTypeId: firstIssue?.id || '',
      priority:
        (firstIssue?.defaultPriority as any) || prev.priority || 'NORMAL',
    }));
  };

  const handleUploadAttachments = async (
    files: FileList | null,
    target: 'CREATE' | 'REPLY'
  ) => {
    if (!files || files.length === 0) return;
    const list = Array.from(files).slice(0, 3);
    if (target === 'CREATE') {
      setFormUploading(true);
      setFormError(null);
    } else {
      setReplyUploading(true);
      setReplyError(null);
    }

    const uploaded: UploadedAttachment[] = [];
    for (const file of list) {
      const res = await api.uploadSupportAttachment(file);
      if (res.success && res.data) {
        uploaded.push(res.data);
      } else {
        const msg = res.message || `Failed to upload ${file.name}.`;
        if (target === 'CREATE') setFormError(msg);
        else setReplyError(msg);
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

    if (target === 'CREATE') setFormUploading(false);
    else setReplyUploading(false);
  };

  const handleDownloadAttachment = async (att: any) => {
    const key = att?.storageKey;
    if (!key) return;
    const blobUrl = await api.fetchSupportAttachmentBlobUrl(key);
    if (!blobUrl) {
      setReplyError('Unable to load attachment file. Please ensure you are signed in.');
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
    setFormError(null);

    if (!formData.subject.trim() || formData.subject.trim().length < 4) {
      setFormError('Please enter a brief subject (at least 4 characters).');
      return;
    }
    if (!formData.description.trim() || formData.description.trim().length < 10) {
      setFormError('Please describe your issue in detail (at least 10 characters).');
      return;
    }

    const parsedAffectedQty = formData.affectedQuantity
      ? Number(formData.affectedQuantity)
      : undefined;
    if (
      parsedAffectedQty !== undefined &&
      selectedOrderItem &&
      (parsedAffectedQty < 1 || parsedAffectedQty > Number(selectedOrderItem.quantity || 1))
    ) {
      setFormError(
        `Affected quantity must be between 1 and ${selectedOrderItem.quantity}.`
      );
      return;
    }

    clearBannerTimer();
    setSubmitBanner(null);
    setSubmittingTicket(true);
    const cat = selectedCategory;
    const issue = cat?.issueTypes?.find((it) => it.id === formData.issueTypeId);

    const res = await createTicket({
      categoryId: cat?.id,
      category: cat?.code || 'ORDER',
      issueTypeId: issue?.id,
      issueType: issue?.label,
      priority: formData.priority,
      preferredContactMethod: formData.preferredContactMethod,
      relatedOrderId: formData.relatedOrderId || undefined,
      orderId: formData.relatedOrderId || undefined,
      relatedProductId: formData.relatedProductId || undefined,
      productId: formData.relatedProductId || undefined,
      affectedQuantity: parsedAffectedQty,
      subject: formData.subject.trim(),
      description: formData.description.trim(),
      attachments: formData.attachments,
    });
    setSubmittingTicket(false);

    if (!res.success || !res.ticket) {
      setFormError(res.error || 'Could not submit your ticket. Please try again.');
      return;
    }

    setSelectedTicketId(res.ticket.id);
    setSelectedTicketDetail(res.ticket);
    showAutoDismissBanner(
      `Ticket ${res.ticket.ticketNumber} submitted. Our support team has been alerted.`
    );
    setIsModalOpen(false);
    setFormData((prev) => ({
      ...prev,
      relatedProductId: '',
      affectedQuantity: '',
      subject: '',
      description: '',
      attachments: [],
    }));
    // Clear query action params if any
    if (searchParams.get('new')) {
      const next = new URLSearchParams(searchParams);
      next.delete('new');
      setSearchParams(next, { replace: true });
    }
  };

  const handleSendReply = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeTicket || (!replyMessage.trim() && replyAttachments.length === 0)) return;
    setReplyError(null);
    setReplySending(true);
    const res = await addMessage(
      activeTicket.id,
      replyMessage.trim() || 'Shared supporting attachment(s).',
      replyAttachments
    );
    setReplySending(false);
    if (!res.success) {
      setReplyError(res.error || 'Unable to send reply.');
      return;
    }
    setReplyMessage('');
    setReplyAttachments([]);
    const refreshed = await api.getSupportTicketById(activeTicket.id);
    if (refreshed) setSelectedTicketDetail(refreshed);
  };

  const tabCount = (tabKey: string) => {
    if (tabKey === 'ALL') return statusCounts.ALL ?? tickets.length;
    if (tabKey === 'OPEN') {
      return (statusCounts.NEW || 0) + (statusCounts.OPEN || 0) + (statusCounts.REOPENED || 0);
    }
    if (tabKey === 'IN_PROGRESS') {
      return (statusCounts.IN_PROGRESS || 0) + (statusCounts.ESCALATED || 0);
    }
    if (tabKey === 'RECENTLY_UPDATED') return tickets.length;
    return statusCounts[tabKey] ?? 0;
  };

  return (
    <div className="space-y-6">
      {/* Header Banner */}
      <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-5 sm:p-6 flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div className="space-y-1 flex-1 min-w-0">
          <div className="inline-flex items-center gap-1.5 text-xs font-bold uppercase tracking-wider text-brand-blue-700">
            <LifeBuoy className="w-4 h-4" />
            BUILDORA 60 Help Desk
          </div>
          <h1 className="font-heading text-2xl font-extrabold text-slate-900">
            Support Center
          </h1>
          <p className="text-sm text-slate-500 max-w-2xl">
            Get help with deliveries, material quality, GST invoices, refunds, or account requests. Track specialist updates in real time.
          </p>
        </div>

        <div className="flex flex-wrap sm:flex-nowrap items-center gap-2.5 lg:justify-end lg:shrink-0">
          {validatedSupportPhone ? (
            <a
              href={`tel:${validatedSupportPhone.replace(/[^+\d]/g, '')}`}
              className="flex items-center gap-2 px-3 py-2 rounded-xl bg-slate-50 hover:bg-brand-blue-50 border border-slate-200 hover:border-brand-blue-300 text-xs text-slate-700 hover:text-brand-blue-900 max-w-full sm:max-w-[260px] shrink-0 transition-colors"
              title={`Call support: ${validatedSupportPhone}`}
            >
              <PhoneCall className="w-3.5 h-3.5 text-brand-blue-700 shrink-0" />
              <span className="font-semibold truncate">{validatedSupportPhone}</span>
              {contactInfo.hours && (
                <span className="text-slate-400 shrink-0 hidden md:inline">({contactInfo.hours})</span>
              )}
            </a>
          ) : (
            <div className="flex items-center gap-2 px-3 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-600 shrink-0">
              <Headphones className="w-3.5 h-3.5 text-brand-blue-700 shrink-0" />
              <span className="font-medium">Contact support through the ticket system</span>
            </div>
          )}
          <Button
            variant="outline"
            size="md"
            className="whitespace-nowrap shrink-0"
            onClick={() => void syncTickets()}
            leftIcon={<RefreshCw className={`w-4 h-4 ${isLoading ? 'animate-spin' : ''}`} />}
          >
            Refresh
          </Button>
          <Button
            variant="primary"
            size="md"
            className="whitespace-nowrap shrink-0"
            leftIcon={<Plus className="w-4 h-4" />}
            onClick={() => {
              setFormError(null);
              setIsModalOpen(true);
            }}
          >
            Raise a New Ticket
          </Button>
        </div>
      </div>

      {submitBanner && (
        <div className="p-3.5 rounded-xl bg-emerald-50 border border-emerald-200 flex items-center justify-between text-xs font-semibold text-emerald-800">
          <div className="flex items-center gap-2">
            <CheckCircle2 className="w-4 h-4 shrink-0" />
            <span>{submitBanner}</span>
          </div>
          <button
            type="button"
            onClick={() => {
              clearBannerTimer();
              setSubmitBanner(null);
            }}
            className="text-emerald-700 hover:underline"
          >
            Dismiss
          </button>
        </div>
      )}

      {/* Search + Status Filter Bar */}
      <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-4 space-y-4">
        <div className="flex flex-col sm:flex-row gap-3 sm:items-center justify-between">
          <div className="relative flex-1 max-w-xl">
            <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Search for help by ticket #, order #, product name, category, or keyword..."
              className="w-full pl-10 pr-4 py-2.5 text-xs sm:text-sm bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-500/20 focus:bg-white"
            />
          </div>
          <Link
            to="/faq"
            className="inline-flex items-center gap-1.5 text-xs font-semibold text-brand-blue-700 hover:underline shrink-0"
          >
            Browse FAQs &amp; Material Guides
            <ArrowUpRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        <div className="flex items-center gap-2 overflow-x-auto pb-1">
          {STATUS_TABS.map((tab) => {
            const isActive = activeTab === tab.key;
            const count = tabCount(tab.key);
            return (
              <button
                key={tab.key}
                type="button"
                onClick={() => setActiveTab(tab.key)}
                className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-semibold border whitespace-nowrap transition-all ${isActive
                    ? 'bg-brand-blue-900 text-white border-brand-blue-900 shadow-sm'
                    : 'bg-white text-slate-600 border-slate-200 hover:bg-slate-50'
                  }`}
              >
                <span>{tab.label}</span>
                <span
                  className={`px-1.5 py-0.2 rounded-full text-[10px] font-bold ${isActive ? 'bg-white/20 text-white' : 'bg-slate-100 text-slate-700'
                    }`}
                >
                  {count}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Main Split View: Ticket List & Ticket Details */}
      {filteredTickets.length === 0 ? (
        <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-12 text-center space-y-4">
          <Headphones className="w-12 h-12 text-slate-300 mx-auto" />
          <div className="space-y-1">
            <h2 className="font-heading font-bold text-slate-900 text-lg">
              {tickets.length === 0 ? 'No support tickets raised yet' : 'No tickets match your current filter'}
            </h2>
            <p className="text-xs text-slate-500 max-w-md mx-auto">
              {tickets.length === 0
                ? 'Need help with a site delivery, missing material, GST invoice, or refund? Raise a ticket and our support desk will assist you.'
                : 'Try clearing your search term or switching to a different status tab.'}
            </p>
          </div>
          <Button
            variant="primary"
            onClick={() => {
              setFormError(null);
              setIsModalOpen(true);
            }}
            leftIcon={<Plus className="w-4 h-4" />}
          >
            Raise a New Ticket
          </Button>
        </div>
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-start">
          {/* Ticket List */}
          <div className="lg:col-span-5 space-y-2.5 max-h-[760px] overflow-y-auto pr-1">
            {filteredTickets.map((tkt) => {
              const isSelected = activeTicket?.id === tkt.id;
              return (
                <button
                  key={tkt.id}
                  type="button"
                  onClick={() => setSelectedTicketId(tkt.id)}
                  className={`w-full text-left p-4 rounded-2xl border transition-all space-y-2 ${isSelected
                      ? 'border-brand-blue-600 bg-white shadow-card ring-1 ring-brand-blue-600'
                      : 'bg-white border-slate-200 hover:border-slate-300'
                    }`}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 text-[11px] font-bold text-slate-500">
                        <span className="font-mono text-slate-700">{tkt.ticketNumber}</span>
                        <span>&bull;</span>
                        <span className="truncate">{tkt.categoryLabel || tkt.category}</span>
                      </div>
                      <h3 className="font-bold text-slate-900 text-sm line-clamp-1 mt-0.5">
                        {tkt.subject}
                      </h3>
                    </div>
                    <span
                      className={`shrink-0 text-[10px] font-bold px-2 py-0.5 rounded-full border ${STATUS_BADGE_MAP[tkt.status] || 'bg-slate-100 text-slate-700 border-slate-200'
                        }`}
                    >
                      {formatStatusText(tkt.status)}
                    </span>
                  </div>

                  {(tkt.relatedOrderNumber || tkt.relatedOrderId || tkt.relatedProductName) && (
                    <div className="text-[11px] text-slate-600 flex flex-wrap gap-x-2 gap-y-0.5">
                      {(tkt.relatedOrderNumber || tkt.relatedOrderId) && (
                        <span>
                          Order: <strong>{tkt.relatedOrderNumber || tkt.relatedOrderId}</strong>
                        </span>
                      )}
                      {tkt.relatedProductName && (
                        <span className="truncate max-w-[200px]">
                          &bull; {tkt.relatedProductName}
                        </span>
                      )}
                    </div>
                  )}

                  <div className="flex items-center justify-between text-[11px] text-slate-400 pt-1 border-t border-slate-100">
                    <span
                      className={`px-1.5 py-0.5 rounded border text-[10px] font-semibold ${PRIORITY_BADGE_MAP[tkt.priority] || PRIORITY_BADGE_MAP.NORMAL
                        }`}
                    >
                      {tkt.priority} Priority
                    </span>
                    <span>Updated {formatDateTime(tkt.updatedAt || tkt.createdAt)}</span>
                  </div>
                </button>
              );
            })}
          </div>

          {/* Active Ticket Conversation & Details */}
          {activeTicket && (
            <div className="lg:col-span-7 bg-white rounded-2xl border border-slate-200/80 shadow-card p-5 sm:p-6 space-y-5">
              {/* Ticket Header */}
              <div className="pb-4 border-b border-slate-100 space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-mono text-xs font-bold px-2.5 py-1 rounded-lg bg-slate-100 text-slate-800">
                      {activeTicket.ticketNumber}
                    </span>
                    <span
                      className={`text-[11px] font-bold px-2.5 py-1 rounded-full border ${STATUS_BADGE_MAP[activeTicket.status] || 'bg-slate-100 text-slate-700'
                        }`}
                    >
                      {formatStatusText(activeTicket.status)}
                    </span>
                    <span
                      className={`text-[11px] font-bold px-2.5 py-1 rounded-full border ${PRIORITY_BADGE_MAP[activeTicket.priority] || PRIORITY_BADGE_MAP.NORMAL
                        }`}
                    >
                      {activeTicket.priority}
                    </span>
                  </div>
                  {activeTicket.slaDueAt && !['RESOLVED', 'CLOSED'].includes(activeTicket.status) && (
                    <span
                      className={`inline-flex items-center gap-1 text-[11px] font-semibold px-2.5 py-1 rounded-lg ${activeTicket.isOverdue
                          ? 'bg-red-50 text-red-700 border border-red-200'
                          : 'bg-slate-50 text-slate-600 border border-slate-200'
                        }`}
                    >
                      <Clock className="w-3.5 h-3.5" />
                      Target SLA: {formatDateTime(activeTicket.slaDueAt)}
                    </span>
                  )}
                </div>

                <div>
                  <p className="text-xs font-semibold text-brand-orange-600">
                    {activeTicket.categoryLabel || activeTicket.category}
                    {activeTicket.issueTypeLabel ? ` › ${activeTicket.issueTypeLabel}` : ''}
                  </p>
                  <h2 className="font-heading font-bold text-slate-900 text-lg mt-0.5">
                    {activeTicket.subject}
                  </h2>
                  <p className="text-xs text-slate-500 mt-1">
                    Created {formatDateTime(activeTicket.createdAt)}
                    {activeTicket.preferredContactMethod
                      ? ` • Preferred contact: ${activeTicket.preferredContactMethod.replace(/_/g, ' ')}`
                      : ''}
                  </p>
                </div>

                {/* Linked Order / Product Context */}
                {(activeTicket.relatedOrderId || activeTicket.relatedProductId) && (
                  <div className="p-3 rounded-xl bg-slate-50 border border-slate-200 flex flex-wrap items-center justify-between gap-3 text-xs">
                    <div className="space-y-0.5">
                      {(activeTicket.relatedOrderNumber || activeTicket.relatedOrderId) && (
                        <p className="font-semibold text-slate-800">
                          Linked Order: {activeTicket.relatedOrderNumber || activeTicket.relatedOrderId}
                        </p>
                      )}
                      {activeTicket.relatedProductName && (
                        <p className="text-slate-600">
                          Product: <span className="font-medium">{activeTicket.relatedProductName}</span>
                          {activeTicket.affectedQuantity
                            ? ` • Affected Qty: ${activeTicket.affectedQuantity}`
                            : ''}
                        </p>
                      )}
                    </div>
                    {(activeTicket.relatedOrderNumber || activeTicket.relatedOrderId) && (
                      <Link
                        to={`/account/orders/${encodeURIComponent(
                          activeTicket.relatedOrderNumber || activeTicket.relatedOrderId || ''
                        )}`}
                        className="inline-flex items-center gap-1 font-semibold text-brand-blue-700 hover:underline"
                      >
                        View Order
                        <ExternalLink className="w-3.5 h-3.5" />
                      </Link>
                    )}
                  </div>
                )}

                {activeTicket.refundRequested && (
                  <div className="p-3 rounded-xl bg-amber-50 border border-amber-200 flex items-start gap-2.5 text-xs text-amber-900">
                    <ShieldAlert className="w-4 h-4 shrink-0 mt-0.5 text-amber-700" />
                    <div>
                      <p className="font-bold">
                        Refund Request Status: {activeTicket.refundStatus || 'PENDING_REVIEW'}
                      </p>
                      <p className="text-amber-800 mt-0.5">
                        {activeTicket.refundPolicyNotice || refundPolicySummary}
                      </p>
                    </div>
                  </div>
                )}

                {activeTicket.resolutionSummary && (
                  <div className="p-3 rounded-xl bg-emerald-50 border border-emerald-200 flex items-start gap-2.5 text-xs text-emerald-900">
                    <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5 text-emerald-700" />
                    <div>
                      <p className="font-bold">Resolution Summary</p>
                      <p className="mt-0.5">{activeTicket.resolutionSummary}</p>
                    </div>
                  </div>
                )}
              </div>

              {/* Ticket Attachments */}
              {Array.isArray(activeTicket.attachments) && activeTicket.attachments.length > 0 && (
                <div className="space-y-1.5">
                  <p className="text-[11px] font-bold uppercase tracking-wider text-slate-500">
                    Initial Evidence Attachments
                  </p>
                  <div className="flex flex-wrap gap-2">
                    {activeTicket.attachments.map((att: any) => (
                      <button
                        key={att.id || att.storageKey}
                        type="button"
                        onClick={() => void handleDownloadAttachment(att)}
                        className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border border-slate-200 bg-slate-50 hover:bg-slate-100 text-xs text-slate-700"
                      >
                        <FileText className="w-3.5 h-3.5 text-brand-blue-700" />
                        <span className="max-w-[160px] truncate font-medium">{att.fileName}</span>
                        <span className="text-slate-400">({formatBytes(att.fileSize)})</span>
                      </button>
                    ))}
                  </div>
                </div>
              )}

              {/* Conversation Thread */}
              <div className="space-y-3 max-h-[340px] overflow-y-auto pr-1">
                {activeTicket.messages.map((msg, idx) => {
                  const roleUpper = String(msg.senderRole || msg.sender || '').toUpperCase();
                  const isSystem = roleUpper === 'SYSTEM' || msg.visibility === 'SYSTEM';
                  const isMe = !isSystem && roleUpper === 'CUSTOMER';
                  return (
                    <div
                      key={msg.id || idx}
                      className={`flex flex-col ${isSystem ? 'items-center' : isMe ? 'items-end' : 'items-start'
                        }`}
                    >
                      <div
                        className={`p-3.5 rounded-2xl text-xs leading-relaxed ${isSystem
                            ? 'bg-slate-100 text-slate-600 text-center max-w-md border border-slate-200'
                            : isMe
                              ? 'bg-brand-blue-900 text-white rounded-tr-none max-w-[85%]'
                              : 'bg-slate-100 text-slate-800 rounded-tl-none border border-slate-200 max-w-[85%]'
                          }`}
                      >
                        {!isSystem && (
                          <div className="text-[10px] font-bold opacity-80 mb-1">
                            {isMe ? 'You' : msg.senderName || 'BUILDORA 60 Support'}
                          </div>
                        )}
                        <p className="whitespace-pre-wrap">{msg.message || msg.text}</p>

                        {Array.isArray(msg.attachments) && msg.attachments.length > 0 && (
                          <div className="mt-2 flex flex-wrap gap-1.5">
                            {msg.attachments.map((att: any) => (
                              <button
                                key={att.id || att.storageKey}
                                type="button"
                                onClick={() => void handleDownloadAttachment(att)}
                                className={`inline-flex items-center gap-1 px-2 py-1 rounded text-[11px] font-medium ${isMe
                                    ? 'bg-white/15 text-white hover:bg-white/25'
                                    : 'bg-white text-slate-700 border border-slate-200 hover:bg-slate-50'
                                  }`}
                              >
                                <Paperclip className="w-3 h-3" />
                                <span className="max-w-[130px] truncate">{att.fileName}</span>
                              </button>
                            ))}
                          </div>
                        )}
                      </div>
                      <span className="text-[10px] text-slate-400 mt-1 px-1">
                        {formatDateTime(msg.timestamp)}
                      </span>
                    </div>
                  );
                })}
              </div>

              {/* Reply Form */}
              {activeTicket.status === 'CLOSED' ? (
                <div className="p-3 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-600 flex items-center justify-between gap-3">
                  <span>
                    This ticket is closed. If you still need help with this issue, raise a follow-up ticket referencing{' '}
                    <strong>{activeTicket.ticketNumber}</strong>.
                  </span>
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => {
                      setFormData((prev) => ({
                        ...prev,
                        relatedOrderId: activeTicket.relatedOrderId || '',
                        subject: `Follow-up on ${activeTicket.ticketNumber}: ${activeTicket.subject}`,
                      }));
                      setIsModalOpen(true);
                    }}
                  >
                    New Follow-Up
                  </Button>
                </div>
              ) : (
                <form onSubmit={handleSendReply} className="space-y-2.5 pt-3 border-t border-slate-100">
                  {replyError && (
                    <div className="p-2.5 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 flex items-center gap-1.5">
                      <AlertCircle className="w-3.5 h-3.5 shrink-0" />
                      <span>{replyError}</span>
                    </div>
                  )}

                  {replyAttachments.length > 0 && (
                    <div className="flex flex-wrap gap-1.5">
                      {replyAttachments.map((att) => (
                        <span
                          key={att.storageKey}
                          className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-blue-50 border border-blue-200 text-[11px] text-blue-900"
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
                            className="text-blue-700 hover:text-red-600"
                          >
                            <Trash2 className="w-3 h-3" />
                          </button>
                        </span>
                      ))}
                    </div>
                  )}

                  <div className="flex items-center gap-2">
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
                      title="Attach photo or PDF (max 3 files, 5MB each)"
                    >
                      <Paperclip className="w-4 h-4" />
                    </Button>
                    <input
                      type="text"
                      placeholder={
                        replyUploading
                          ? 'Uploading attachment...'
                          : 'Write a reply to support specialist...'
                      }
                      value={replyMessage}
                      onChange={(e) => setReplyMessage(e.target.value)}
                      className="flex-1 min-w-0 p-2.5 text-xs sm:text-sm border border-slate-300 rounded-xl focus:outline-none focus:ring-2 focus:ring-brand-blue-500/20"
                    />
                    <Button
                      variant="primary"
                      size="md"
                      type="submit"
                      isLoading={replySending}
                      disabled={replyUploading}
                      leftIcon={<Send className="w-3.5 h-3.5" />}
                    >
                      Send
                    </Button>
                  </div>
                </form>
              )}
            </div>
          )}
        </div>
      )}

      {/* Raise New Ticket Modal */}
      <Modal
        isOpen={isModalOpen}
        onClose={() => setIsModalOpen(false)}
        title="Raise a Support Ticket"
      >
        <form onSubmit={handleCreateTicket} className="space-y-4">
          {formError && (
            <div className="p-3 rounded-xl bg-red-50 border border-red-200 text-xs text-red-700 flex items-center gap-2">
              <AlertCircle className="w-4 h-4 shrink-0" />
              <span>{formError}</span>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Issue Category *
              </label>
              <select
                value={formData.categoryId}
                onChange={(e) => handleCategoryChange(e.target.value)}
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                {categories.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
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
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                {(selectedCategory?.issueTypes || []).map((it) => (
                  <option key={it.id} value={it.id}>
                    {it.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {showsRefundBanner && (
            <div className="p-3 rounded-xl bg-amber-50 border border-amber-200 text-[11px] text-amber-900 flex items-start gap-2">
              <ShieldAlert className="w-4 h-4 shrink-0 text-amber-700 mt-0.5" />
              <span>{refundPolicySummary}</span>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Related Order (Optional)
              </label>
              <select
                value={formData.relatedOrderId}
                onChange={(e) =>
                  setFormData((prev) => ({
                    ...prev,
                    relatedOrderId: e.target.value,
                    relatedProductId: '',
                    affectedQuantity: '',
                  }))
                }
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                <option value="">General Inquiry / No Order Selected</option>
                {orders.map((ord: any) => (
                  <option key={ord.id || ord.orderNumber} value={ord.id || ord.orderNumber}>
                    {ord.orderNumber || ord.id} — ₹{Number(ord.total || ord.totalAmount || 0).toLocaleString('en-IN')} ({ord.status})
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Affected Item in Order
              </label>
              <select
                disabled={!selectedOrder || orderItems.length === 0}
                value={formData.relatedProductId}
                onChange={(e) =>
                  setFormData((prev) => ({
                    ...prev,
                    relatedProductId: e.target.value,
                    affectedQuantity: e.target.value ? '1' : '',
                  }))
                }
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl disabled:opacity-60 focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                <option value="">
                  {selectedOrder ? 'Whole Order / Select Specific Item' : 'Select an order first'}
                </option>
                {orderItems.map((item: any, idx: number) => (
                  <option key={`${item.productId}-${idx}`} value={item.productId}>
                    {item.name} (Qty: {item.quantity})
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            {formData.relatedProductId && (
              <div>
                <label className="block text-xs font-semibold text-slate-700 mb-1">
                  Affected Quantity
                </label>
                <input
                  type="number"
                  min={1}
                  max={Number(selectedOrderItem?.quantity || 9999)}
                  value={formData.affectedQuantity}
                  onChange={(e) =>
                    setFormData((prev) => ({ ...prev, affectedQuantity: e.target.value }))
                  }
                  placeholder="1"
                  className="w-full p-2.5 text-xs border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
                />
              </div>
            )}

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Priority Level
              </label>
              <select
                value={formData.priority}
                onChange={(e) =>
                  setFormData((prev) => ({ ...prev, priority: e.target.value as any }))
                }
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                <option value="LOW">Low (General)</option>
                <option value="NORMAL">Normal (Standard)</option>
                <option value="HIGH">High (Urgent Site Need)</option>
                <option value="URGENT">Urgent (Dispatch / Safety Critical)</option>
              </select>
            </div>

            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">
                Preferred Contact
              </label>
              <select
                value={formData.preferredContactMethod}
                onChange={(e) =>
                  setFormData((prev) => ({
                    ...prev,
                    preferredContactMethod: e.target.value,
                  }))
                }
                className="w-full p-2.5 text-xs bg-slate-50 border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
              >
                <option value="IN_APP">In-App Ticket Updates</option>
                <option value="PHONE">Phone Call</option>
                <option value="WHATSAPP">WhatsApp</option>
                <option value="EMAIL">Email</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Subject Summary *
            </label>
            <input
              type="text"
              required
              value={formData.subject}
              onChange={(e) => setFormData((prev) => ({ ...prev, subject: e.target.value }))}
              placeholder="e.g., Damaged cement bags delivered on site"
              className="w-full p-2.5 text-xs border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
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
              placeholder="Explain what happened, mention exact item counts, delivery time, or invoice reference..."
              className="w-full p-2.5 text-xs border border-slate-200 rounded-xl focus:outline-none focus:ring-1 focus:ring-brand-blue-500"
            />
          </div>

          {/* File Upload */}
          <div className="space-y-2">
            <label className="block text-xs font-semibold text-slate-700">
              Evidence / Photos / Invoice PDF (Max 3 files, 5MB each)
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
                disabled={formUploading || formData.attachments.length >= 3}
                leftIcon={<Upload className="w-3.5 h-3.5" />}
              >
                {formUploading ? 'Uploading...' : 'Attach File'}
              </Button>
              {formData.attachments.map((att) => (
                <span
                  key={att.storageKey}
                  className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-slate-100 border border-slate-200 text-[11px] text-slate-700"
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
                    className="text-slate-500 hover:text-red-600"
                  >
                    <Trash2 className="w-3 h-3" />
                  </button>
                </span>
              ))}
            </div>
          </div>

          <Button
            type="submit"
            variant="primary"
            className="w-full"
            size="lg"
            isLoading={submittingTicket}
            disabled={formUploading}
          >
            Submit Support Ticket
          </Button>
        </form>
      </Modal>
    </div>
  );
};
