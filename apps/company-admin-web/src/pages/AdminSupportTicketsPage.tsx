import React, { useEffect, useMemo, useState } from 'react';
import { Link, useParams, useSearchParams } from 'react-router-dom';
import {
  AlertTriangle,
  CheckCircle2,
  Clock,
  ExternalLink,
  FileText,
  Filter,
  Flame,
  Inbox,
  LifeBuoy,
  Lock,
  MessageSquare,
  Paperclip,
  RefreshCw,
  RotateCcw,
  Search,
  Send,
  Settings2,
  ShieldAlert,
  Store,
  User,
  UserPlus,
} from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import { useAdminAuthStore } from '../store/useAdminAuthStore';
import {
  Badge,
  Button,
  Card,
  Modal,
  PageHeader,
  inputClassName,
  statusBadgeVariant,
  useToastStore,
} from '../components/ui';

function getTicketStatusVariant(status?: string) {
  const s = String(status || '').toUpperCase();
  if (s === 'RESOLVED') return 'success';
  if (s === 'CLOSED') return 'default';
  if (s === 'ESCALATED' || s === 'REOPENED') return 'error';
  if (s === 'WAITING_FOR_CUSTOMER' || s === 'WAITING_FOR_VENDOR') return 'warning';
  if (s === 'IN_PROGRESS') return 'info';
  return 'yellow';
}

function getPriorityVariant(priority?: string) {
  const p = String(priority || '').toUpperCase();
  if (p === 'URGENT') return 'error';
  if (p === 'HIGH') return 'warning';
  if (p === 'LOW') return 'default';
  return 'info';
}

function formatStatusLabel(status?: string) {
  return String(status || 'NEW')
    .replace(/_/g, ' ')
    .replace(/\b\w/g, (c) => c.toUpperCase());
}

function formatBytes(bytes?: number) {
  const n = Number(bytes || 0);
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KB`;
  return `${(n / (1024 * 1024)).toFixed(2)} MB`;
}

export const AdminSupportTicketsPage: React.FC = () => {
  const { ticketId: routeTicketId } = useParams<{ ticketId?: string }>();
  const [searchParams] = useSearchParams();
  const pushToast = useToastStore((s) => s.push);
  const { user, hasPermission } = useAdminAuthStore();
  const canManage = hasPermission('support:manage');

  const [tickets, setTickets] = useState<any[]>([]);
  const [kpis, setKpis] = useState<Record<string, number>>({});
  const [meta, setMeta] = useState<{ total: number; page: number; limit: number; totalPages: number }>({
    total: 0,
    page: 1,
    limit: 20,
    totalPages: 1,
  });
  const [loading, setLoading] = useState(false);

  // Filters
  const [sourceType, setSourceType] = useState('ALL');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [priorityFilter, setPriorityFilter] = useState('ALL');
  const [categoryFilter, setCategoryFilter] = useState('ALL');
  const [assignedToFilter, setAssignedToFilter] = useState('ALL');
  const [overdueOnly, setOverdueOnly] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [page, setPage] = useState(1);

  // Auxiliary Data
  const [teamMembers, setTeamMembers] = useState<any[]>([]);
  const [categories, setCategories] = useState<any[]>([]);
  const [slaConfigs, setSlaConfigs] = useState<any[]>([]);

  // Detail & Actions
  const [selectedId, setSelectedId] = useState<string>('');
  const [detailData, setDetailData] = useState<any | null>(null);
  const [loadingDetail, setLoadingDetail] = useState(false);

  const [replyVisibility, setReplyVisibility] = useState<'EXTERNAL' | 'INTERNAL'>('EXTERNAL');
  const [replyText, setReplyText] = useState('');
  const [replyNextStatus, setReplyNextStatus] = useState('');
  const [sendingReply, setSendingReply] = useState(false);

  const [resolveModalOpen, setResolveModalOpen] = useState(false);
  const [resolveSummary, setResolveSummary] = useState('');
  const [escalateModalOpen, setEscalateModalOpen] = useState(false);
  const [escalateReason, setEscalateReason] = useState('');

  const [configModalOpen, setConfigModalOpen] = useState(false);
  const [editingSlaPriority, setEditingSlaPriority] = useState<Record<string, { firstResponseHours: number; resolutionHours: number }>>({});
  const [savingSla, setSavingSla] = useState<string | null>(null);

  const loadTickets = async () => {
    setLoading(true);
    try {
      const res = await adminApi.getAdminSupportTickets({
        sourceType,
        status: statusFilter,
        priority: priorityFilter,
        category: categoryFilter,
        assignedToId: assignedToFilter,
        overdueOnly,
        search: searchQuery.trim() || undefined,
        from: fromDate || undefined,
        to: toDate || undefined,
        page,
        limit: 20,
      });
      const list = Array.isArray(res?.items)
        ? res.items
        : Array.isArray(res?.data)
          ? res.data
          : Array.isArray(res)
            ? res
            : [];
      setTickets(list);
      if (Array.isArray(res?.agents) && res.agents.length > 0) {
        setTeamMembers(res.agents);
      }
      if (res?.kpis) setKpis(res.kpis);
      if (res?.meta) setMeta(res.meta);
      if (!selectedId && list.length > 0) {
        setSelectedId(list[0].id);
      }
    } catch (err: any) {
      pushToast({
        title: 'Unable to load support queue',
        message: err?.message || 'Check permissions or backend connection.',
        variant: 'error',
      });
    } finally {
      setLoading(false);
    }
  };

  const loadDetail = async (id: string) => {
    if (!id) {
      setDetailData(null);
      return;
    }
    setLoadingDetail(true);
    try {
      const res = await adminApi.getAdminSupportTicketDetail(id);
      setDetailData(res?.data || res || null);
    } catch {
      setDetailData(null);
    } finally {
      setLoadingDetail(false);
    }
  };

  useEffect(() => {
    void loadTickets();
  }, [sourceType, statusFilter, priorityFilter, categoryFilter, assignedToFilter, overdueOnly, page]);

  useEffect(() => {
    adminApi
      .getTeam()
      .then((res) => setTeamMembers(Array.isArray(res?.members) ? res.members : []))
      .catch(() => {});
    adminApi
      .getAdminSupportCategories()
      .then((res) => setCategories(Array.isArray(res?.data) ? res.data : Array.isArray(res) ? res : []))
      .catch(() => {});
    adminApi
      .getAdminSupportSlaConfigs()
      .then((res) => {
        const list = Array.isArray(res?.data) ? res.data : Array.isArray(res) ? res : [];
        setSlaConfigs(list);
        const draft: Record<string, { firstResponseHours: number; resolutionHours: number }> = {};
        for (const item of list) {
          draft[item.priority] = {
            firstResponseHours: Math.max(
              1,
              Math.round(Number(item.escalationMinutes || item.firstResponseHours * 60 || 240) / 60)
            ),
            resolutionHours: Math.max(
              1,
              Math.round(Number(item.targetMinutes || item.resolutionHours * 60 || 1440) / 60)
            ),
          };
        }
        setEditingSlaPriority(draft);
      })
      .catch(() => {});
  }, []);

  useEffect(() => {
    const qp = routeTicketId || searchParams.get('ticketId') || '';
    if (qp) setSelectedId(qp);
  }, [routeTicketId, searchParams]);

  useEffect(() => {
    if (selectedId) {
      void loadDetail(selectedId);
    } else {
      setDetailData(null);
    }
  }, [selectedId]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const name = String((evt as CustomEvent)?.detail?.event || '');
      if (name.startsWith('support.') || name === 'notification.created') {
        void loadTickets();
        if (selectedId) void loadDetail(selectedId);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [selectedId, sourceType, statusFilter, priorityFilter, categoryFilter, assignedToFilter, overdueOnly, page]);

  const activeTicket = detailData?.ticket || detailData || null;
  const activeParty = detailData?.customerInfo || detailData?.vendorInfo || detailData?.party || null;
  const activeOrder = detailData?.orderInfo || detailData?.order || null;
  const activeSubOrder = detailData?.orderInfo?.subOrder || detailData?.subOrder || null;
  const activeProduct = detailData?.productInfo || detailData?.product || null;

  const uniqueCategoryCodes = useMemo(() => {
    const seen = new Map<string, string>();
    for (const c of categories) {
      if (!seen.has(c.id)) seen.set(c.id, `${c.name} (${c.sourceType || c.partyType})`);
    }
    return Array.from(seen.entries());
  }, [categories]);

  const handleAssign = async (agentId: string) => {
    if (!activeTicket || !canManage) return;
    const member = teamMembers.find((m) => m.id === agentId);
    try {
      await adminApi.assignAdminSupportTicket(activeTicket.id, {
        assignedToId: agentId || null,
        assignedToName: member?.name || (agentId ? user?.name : 'Unassigned'),
      });
      pushToast({
        title: agentId ? `Assigned to ${member?.name || 'Agent'}` : 'Ticket Unassigned',
      });
      await Promise.all([loadTickets(), loadDetail(activeTicket.id)]);
    } catch (err: any) {
      pushToast({ title: 'Assign failed', message: err.message, variant: 'error' });
    }
  };

  const handlePatchTicket = async (payload: {
    status?: string;
    priority?: string;
    resolutionSummary?: string;
  }) => {
    if (!activeTicket || !canManage) return;
    try {
      await adminApi.updateAdminSupportTicket(activeTicket.id, payload);
      pushToast({ title: 'Ticket updated' });
      await Promise.all([loadTickets(), loadDetail(activeTicket.id)]);
    } catch (err: any) {
      pushToast({ title: 'Update failed', message: err.message, variant: 'error' });
    }
  };

  const handleSendReply = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeTicket || !replyText.trim() || !canManage) return;
    setSendingReply(true);
    try {
      await adminApi.replyAdminSupportTicket(activeTicket.id, {
        message: replyText.trim(),
        visibility: replyVisibility,
        nextStatus: replyVisibility === 'EXTERNAL' && replyNextStatus ? replyNextStatus : undefined,
      });
      setReplyText('');
      setReplyNextStatus('');
      pushToast({
        title:
          replyVisibility === 'INTERNAL'
            ? 'Internal note saved (Admin only)'
            : 'Reply sent to requester',
      });
      await Promise.all([loadTickets(), loadDetail(activeTicket.id)]);
    } catch (err: any) {
      pushToast({ title: 'Failed to post update', message: err.message, variant: 'error' });
    } finally {
      setSendingReply(false);
    }
  };

  const handleOpenAttachment = async (att: any) => {
    if (!att?.storageKey) return;
    const blobUrl = await adminApi.fetchAdminSupportAttachmentBlobUrl(att.storageKey);
    if (!blobUrl) {
      pushToast({ title: 'Attachment unavailable', variant: 'error' });
      return;
    }
    const win = window.open(blobUrl, '_blank', 'noopener,noreferrer');
    if (!win) {
      const a = document.createElement('a');
      a.href = blobUrl;
      a.download = att.fileName || att.storageKey;
      a.click();
    }
    setTimeout(() => URL.revokeObjectURL(blobUrl), 60000);
  };

  const kpiCards = [
    { label: 'Total Tickets', value: kpis.total ?? 0, filterStatus: 'ALL', filterOverdue: false, icon: <LifeBuoy className="w-4 h-4 text-[#1A1A19]" />, tone: 'border-[#E8E5D9]' },
    { label: 'New', value: kpis.newCount ?? 0, filterStatus: 'NEW', filterOverdue: false, icon: <Inbox className="w-4 h-4 text-blue-600" />, tone: 'border-blue-200' },
    { label: 'Open', value: kpis.openCount ?? 0, filterStatus: 'OPEN', filterOverdue: false, icon: <MessageSquare className="w-4 h-4 text-amber-600" />, tone: 'border-amber-200' },
    { label: 'In Progress', value: kpis.inProgressCount ?? 0, filterStatus: 'IN_PROGRESS', filterOverdue: false, icon: <Clock className="w-4 h-4 text-indigo-600" />, tone: 'border-indigo-200' },
    { label: 'Waiting Customer', value: kpis.waitingForCustomerCount ?? 0, filterStatus: 'WAITING_FOR_CUSTOMER', filterOverdue: false, icon: <User className="w-4 h-4 text-orange-600" />, tone: 'border-orange-200' },
    { label: 'Waiting Vendor', value: kpis.waitingForVendorCount ?? 0, filterStatus: 'WAITING_FOR_VENDOR', filterOverdue: false, icon: <Store className="w-4 h-4 text-purple-600" />, tone: 'border-purple-200' },
    { label: 'Escalated', value: kpis.escalatedCount ?? 0, filterStatus: 'ESCALATED', filterOverdue: false, icon: <Flame className="w-4 h-4 text-red-600" />, tone: 'border-red-200' },
    { label: 'Resolved', value: kpis.resolvedCount ?? 0, filterStatus: 'RESOLVED', filterOverdue: false, icon: <CheckCircle2 className="w-4 h-4 text-emerald-600" />, tone: 'border-emerald-200' },
    { label: 'Overdue SLA', value: kpis.overdueCount ?? 0, filterStatus: 'ALL', filterOverdue: true, icon: <AlertTriangle className="w-4 h-4 text-rose-700" />, tone: 'border-rose-300 bg-rose-50/40' },
  ];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Centralized Support Tickets"
        description="Manage all Customer and Vendor support tickets, assign owners, enforce SLAs, post internal notes, and resolve escalations."
        actions={
          <div className="flex flex-wrap items-center gap-2">
            {canManage && (
              <Button
                variant="outline"
                size="sm"
                onClick={() => setConfigModalOpen(true)}
              >
                <Settings2 className="w-4 h-4" /> Categories &amp; SLA
              </Button>
            )}
            <Button
              variant="outline"
              size="sm"
              onClick={() => {
                void loadTickets();
                if (selectedId) void loadDetail(selectedId);
              }}
            >
              <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} /> Refresh
            </Button>
          </div>
        }
      />

      {!canManage && (
        <div className="p-3 rounded-lg bg-[#FFFBEB] border border-[#FDE68A] text-xs text-[#92400E] flex items-center gap-2">
          <Lock className="w-4 h-4 shrink-0" />
          <span>
            You have read-only access to Support Tickets. Ticket assignment, status updates, escalations, and replies require <strong>support:manage</strong> permission.
          </span>
        </div>
      )}

      {/* 9 KPI Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 xl:grid-cols-9 gap-2.5">
        {kpiCards.map((k) => {
          const isSelected =
            (k.filterOverdue && overdueOnly) ||
            (!k.filterOverdue && !overdueOnly && statusFilter === k.filterStatus);
          return (
            <button
              key={k.label}
              type="button"
              onClick={() => {
                setOverdueOnly(k.filterOverdue);
                setStatusFilter(k.filterStatus);
                setPage(1);
              }}
              className={`text-left p-3 rounded-xl border bg-white transition-all hover:shadow-sm ${
                k.tone
              } ${isSelected ? 'ring-2 ring-[#EFD30B] border-[#EFD30B]' : ''}`}
            >
              <div className="flex items-center justify-between gap-1">
                <span className="text-[11px] font-medium text-[#6F6E65] truncate">{k.label}</span>
                {k.icon}
              </div>
              <p className="text-xl font-bold text-[#1A1A19] mt-1">{k.value}</p>
            </button>
          );
        })}
      </div>

      {/* Filters Toolbar */}
      <Card>
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-6 gap-2.5 text-xs">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              setPage(1);
              void loadTickets();
            }}
            className="lg:col-span-2 relative flex gap-2"
          >
            <div className="relative flex-1">
              <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search Ticket #, Subject, Order #, Party..."
                className={`${inputClassName} pl-8 py-1.5 text-xs`}
              />
            </div>
            <Button type="submit" size="sm" variant="dark">
              Search
            </Button>
          </form>

          <select
            value={sourceType}
            onChange={(e) => {
              setSourceType(e.target.value);
              setPage(1);
            }}
            className={`${inputClassName} py-1.5 text-xs`}
          >
            <option value="ALL">All Parties (Customer + Vendor)</option>
            <option value="CUSTOMER">Customers Only</option>
            <option value="VENDOR">Vendors Only</option>
          </select>

          <select
            value={statusFilter}
            onChange={(e) => {
              setStatusFilter(e.target.value);
              setOverdueOnly(false);
              setPage(1);
            }}
            className={`${inputClassName} py-1.5 text-xs`}
          >
            <option value="ALL">All Statuses</option>
            <option value="NEW">New</option>
            <option value="OPEN">Open</option>
            <option value="IN_PROGRESS">In Progress</option>
            <option value="WAITING_FOR_CUSTOMER">Waiting Customer</option>
            <option value="WAITING_FOR_VENDOR">Waiting Vendor</option>
            <option value="ESCALATED">Escalated</option>
            <option value="RESOLVED">Resolved</option>
            <option value="CLOSED">Closed</option>
            <option value="REOPENED">Reopened</option>
          </select>

          <select
            value={priorityFilter}
            onChange={(e) => {
              setPriorityFilter(e.target.value);
              setPage(1);
            }}
            className={`${inputClassName} py-1.5 text-xs`}
          >
            <option value="ALL">All Priorities</option>
            <option value="URGENT">Urgent</option>
            <option value="HIGH">High</option>
            <option value="NORMAL">Normal</option>
            <option value="LOW">Low</option>
          </select>

          <select
            value={assignedToFilter}
            onChange={(e) => {
              setAssignedToFilter(e.target.value);
              setPage(1);
            }}
            className={`${inputClassName} py-1.5 text-xs`}
          >
            <option value="ALL">All Assignees</option>
            <option value="UNASSIGNED">Unassigned</option>
            {teamMembers.map((m) => (
              <option key={m.id} value={m.id}>
                {m.name} ({String(m.role || '').replace(/_/g, ' ')})
              </option>
            ))}
          </select>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 mt-3 pt-3 border-t border-[#E8E5D9] text-xs">
          <div className="flex flex-wrap items-center gap-2">
            <Filter className="w-3.5 h-3.5 text-[#6F6E65]" />
            <select
              value={categoryFilter}
              onChange={(e) => {
                setCategoryFilter(e.target.value);
                setPage(1);
              }}
              className="px-2.5 py-1 border border-[#E8E5D9] rounded-lg bg-white text-xs"
            >
              <option value="ALL">All Categories</option>
              {uniqueCategoryCodes.map(([code, label]) => (
                <option key={code} value={code}>
                  {label}
                </option>
              ))}
            </select>
            <input
              type="date"
              value={fromDate}
              onChange={(e) => setFromDate(e.target.value)}
              className="px-2 py-1 border border-[#E8E5D9] rounded-lg bg-white text-xs"
              title="From date"
            />
            <input
              type="date"
              value={toDate}
              onChange={(e) => setToDate(e.target.value)}
              className="px-2 py-1 border border-[#E8E5D9] rounded-lg bg-white text-xs"
              title="To date"
            />
            <Button
              size="sm"
              variant="outline"
              onClick={() => {
                setSourceType('ALL');
                setStatusFilter('ALL');
                setPriorityFilter('ALL');
                setCategoryFilter('ALL');
                setAssignedToFilter('ALL');
                setOverdueOnly(false);
                setSearchQuery('');
                setFromDate('');
                setToDate('');
                setPage(1);
              }}
            >
              Reset
            </Button>
          </div>

          <span className="text-[#6F6E65]">
            Showing <strong>{tickets.length}</strong> of <strong>{meta.total}</strong> tickets
          </span>
        </div>
      </Card>

      {/* Main Split Workspace */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-start">
        {/* Queue Column */}
        <div className="lg:col-span-5 space-y-2.5 max-h-[820px] overflow-y-auto pr-1">
          {tickets.length === 0 ? (
            <Card>
              <div className="py-10 text-center text-xs text-[#6F6E65] space-y-2">
                <LifeBuoy className="w-8 h-8 mx-auto text-[#A8A69C]" />
                <p className="font-semibold text-[#25251F]">No support tickets match the selected filters.</p>
                <p>Wait for customer or vendor submissions or adjust filters above.</p>
              </div>
            </Card>
          ) : (
            tickets.map((t) => {
              const isSelected = selectedId === t.id || activeTicket?.id === t.id;
              const isVendor = t.sourceType === 'VENDOR' || t.source === 'VENDOR';
              return (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => setSelectedId(t.id)}
                  className={`w-full text-left p-4 rounded-xl border transition-all bg-white space-y-2 ${
                    isSelected
                      ? 'border-[#1A1A19] ring-2 ring-[#EFD30B] shadow-sm'
                      : 'border-[#E8E5D9] hover:border-[#C5C1AE]'
                  }`}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-1.5 text-[11px]">
                        {!t.isViewedByAdmin && (
                          <span
                            className="w-2 h-2 rounded-full bg-rose-600 shrink-0"
                            title="Unread / New ticket"
                          />
                        )}
                        <span className="font-mono font-bold text-[#1A1A19]">
                          {t.ticketNumber}
                        </span>
                        <Badge variant={isVendor ? 'orange' : 'info'}>
                          {isVendor ? 'VENDOR' : 'CUSTOMER'}
                        </Badge>
                        {t.isOverdue && <Badge variant="error">OVERDUE</Badge>}
                      </div>
                      <h4 className="font-semibold text-sm text-[#1A1A19] line-clamp-1 mt-1">
                        {t.subject}
                      </h4>
                    </div>
                    <Badge variant={getTicketStatusVariant(t.status)}>
                      {formatStatusLabel(t.status)}
                    </Badge>
                  </div>

                  <div className="text-xs text-[#6F6E65] flex flex-wrap items-center gap-x-2 gap-y-0.5">
                    <span className="font-medium text-[#25251F]">
                      {t.vendorName || t.customerName || 'Requester'}
                    </span>
                    <span>&bull;</span>
                    <span className="truncate max-w-[180px]">
                      {t.categoryLabel || t.category}
                      {t.issueTypeLabel ? ` (${t.issueTypeLabel})` : ''}
                    </span>
                  </div>

                  <div className="flex flex-wrap items-center justify-between gap-1 text-[11px] text-[#6F6E65] pt-1.5 border-t border-[#F2F0E8]">
                    <div className="flex items-center gap-2">
                      <Badge variant={getPriorityVariant(t.priority)}>{t.priority}</Badge>
                      <span>
                        Assignee:{' '}
                        <strong className="text-[#25251F]">
                          {t.assignedToName || 'Unassigned'}
                        </strong>
                      </span>
                    </div>
                    <span>{formatDateTime(t.updatedAt || t.createdAt)}</span>
                  </div>
                </button>
              );
            })
          )}

          {meta.totalPages > 1 && (
            <div className="flex items-center justify-between pt-2 text-xs">
              <Button
                size="sm"
                variant="outline"
                disabled={page <= 1}
                onClick={() => setPage((p) => Math.max(1, p - 1))}
              >
                Previous
              </Button>
              <span className="text-[#6F6E65]">
                Page {page} of {meta.totalPages}
              </span>
              <Button
                size="sm"
                variant="outline"
                disabled={page >= meta.totalPages}
                onClick={() => setPage((p) => Math.min(meta.totalPages, p + 1))}
              >
                Next
              </Button>
            </div>
          )}
        </div>

        {/* Enriched Ticket Detail & Action Pane */}
        <div className="lg:col-span-7">
          {!activeTicket ? (
            <Card>
              <div className="py-16 text-center text-xs text-[#6F6E65] space-y-2">
                <LifeBuoy className="w-10 h-10 mx-auto text-[#A8A69C]" />
                <p className="font-semibold text-sm text-[#25251F]">
                  {loadingDetail ? 'Loading ticket workspace...' : 'Select any ticket to inspect & resolve'}
                </p>
              </div>
            </Card>
          ) : (
            <Card>
              <div className="space-y-5">
                {/* Header */}
                <div className="pb-4 border-b border-[#E8E5D9] space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-mono text-xs font-bold px-2.5 py-1 rounded bg-[#F2F0E8] text-[#1A1A19]">
                        {activeTicket.ticketNumber}
                      </span>
                      <Badge
                        variant={
                          activeTicket.sourceType === 'VENDOR' ? 'orange' : 'info'
                        }
                      >
                        {activeTicket.sourceType || activeTicket.source}
                      </Badge>
                      <Badge variant={getTicketStatusVariant(activeTicket.status)}>
                        {formatStatusLabel(activeTicket.status)}
                      </Badge>
                      <Badge variant={getPriorityVariant(activeTicket.priority)}>
                        {activeTicket.priority}
                      </Badge>
                      {activeTicket.isOverdue && (
                        <Badge variant="error">OVERDUE SLA</Badge>
                      )}
                    </div>
                    {activeTicket.slaDueAt && (
                      <span className="text-xs text-[#6F6E65] flex items-center gap-1">
                        <Clock className="w-3.5 h-3.5" />
                        SLA Due: {formatDateTime(activeTicket.slaDueAt)}
                      </span>
                    )}
                  </div>

                  <div>
                    <p className="text-xs font-semibold text-[#B45309]">
                      {activeTicket.categoryLabel || activeTicket.category}
                      {activeTicket.issueTypeLabel ? ` › ${activeTicket.issueTypeLabel}` : ''}
                    </p>
                    <h2 className="text-lg font-bold text-[#1A1A19] mt-0.5">
                      {activeTicket.subject}
                    </h2>
                    <p className="text-xs text-[#6F6E65] mt-1">
                      Submitted {formatDateTime(activeTicket.createdAt)} • Last updated{' '}
                      {formatDateTime(activeTicket.updatedAt || activeTicket.createdAt)}
                      {activeTicket.preferredContactMethod
                        ? ` • Preferred contact: ${activeTicket.preferredContactMethod}`
                        : ''}
                    </p>
                  </div>

                  {/* Admin Controls Bar */}
                  {canManage && (
                    <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5 pt-2">
                      <div>
                        <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
                          Assigned Agent
                        </label>
                        <select
                          value={activeTicket.assignedToId || ''}
                          onChange={(e) => void handleAssign(e.target.value)}
                          className={`${inputClassName} py-1.5 text-xs`}
                        >
                          <option value="">Unassigned</option>
                          {teamMembers.map((m) => (
                            <option key={m.id} value={m.id}>
                              {m.name}
                            </option>
                          ))}
                        </select>
                      </div>

                      <div>
                        <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
                          Workflow Status
                        </label>
                        <select
                          value={activeTicket.status}
                          onChange={(e) => {
                            const next = e.target.value;
                            if (next === 'RESOLVED') {
                              setResolveSummary(activeTicket.resolutionSummary || '');
                              setResolveModalOpen(true);
                            } else {
                              void handlePatchTicket({ status: next });
                            }
                          }}
                          className={`${inputClassName} py-1.5 text-xs`}
                        >
                          <option value="NEW">New</option>
                          <option value="OPEN">Open</option>
                          <option value="IN_PROGRESS">In Progress</option>
                          <option value="WAITING_FOR_CUSTOMER">Waiting Customer</option>
                          <option value="WAITING_FOR_VENDOR">Waiting Vendor</option>
                          <option value="ESCALATED">Escalated</option>
                          <option value="RESOLVED">Resolved</option>
                          <option value="CLOSED">Closed</option>
                          <option value="REOPENED">Reopened</option>
                        </select>
                      </div>

                      <div>
                        <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
                          Priority
                        </label>
                        <select
                          value={activeTicket.priority}
                          onChange={(e) => void handlePatchTicket({ priority: e.target.value })}
                          className={`${inputClassName} py-1.5 text-xs`}
                        >
                          <option value="LOW">Low</option>
                          <option value="NORMAL">Normal</option>
                          <option value="HIGH">High</option>
                          <option value="URGENT">Urgent</option>
                        </select>
                      </div>
                    </div>
                  )}

                  {canManage && (
                    <div className="flex flex-wrap gap-2 pt-1">
                      {!activeTicket.assignedToId && user?.id && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => void handleAssign(user.id)}
                        >
                          <UserPlus className="w-3.5 h-3.5" /> Assign to Me
                        </Button>
                      )}
                      {activeTicket.status !== 'RESOLVED' && activeTicket.status !== 'CLOSED' && (
                        <Button
                          size="sm"
                          variant="success"
                          onClick={() => {
                            setResolveSummary(activeTicket.resolutionSummary || '');
                            setResolveModalOpen(true);
                          }}
                        >
                          <CheckCircle2 className="w-3.5 h-3.5" /> Resolve Ticket
                        </Button>
                      )}
                      {activeTicket.status !== 'ESCALATED' && activeTicket.status !== 'CLOSED' && (
                        <Button
                          size="sm"
                          variant="danger"
                          onClick={() => {
                            setEscalateReason('');
                            setEscalateModalOpen(true);
                          }}
                        >
                          <Flame className="w-3.5 h-3.5" /> Escalate
                        </Button>
                      )}
                      {activeTicket.status === 'RESOLVED' && (
                        <Button
                          size="sm"
                          variant="dark"
                          onClick={() => void handlePatchTicket({ status: 'CLOSED' })}
                        >
                          Close Ticket
                        </Button>
                      )}
                      {activeTicket.status === 'CLOSED' && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => void handlePatchTicket({ status: 'REOPENED' })}
                        >
                          <RotateCcw className="w-3.5 h-3.5" /> Reopen Ticket
                        </Button>
                      )}
                    </div>
                  )}
                </div>

                {/* Enriched Party / Order / Product Context */}
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3 text-xs">
                  <div className="p-3 rounded-xl bg-[#F9F8F4] border border-[#E8E5D9] space-y-1">
                    <p className="text-[10px] font-bold uppercase tracking-wider text-[#6F6E65]">
                      Requester Details
                    </p>
                    {activeTicket.sourceType === 'VENDOR' ? (
                      <>
                        <p className="font-semibold text-[#1A1A19]">
                          {activeParty?.businessName || activeTicket.vendorName || 'Vendor'}
                        </p>
                        <p className="text-[#6F6E65]">
                          Vendor ID: {activeTicket.vendorId}
                          {activeParty?.contactPerson ? ` • Contact: ${activeParty.contactPerson}` : ''}
                        </p>
                        {activeParty?.phone && (
                          <p className="text-[#6F6E65]">Phone: {activeParty.phone}</p>
                        )}
                      </>
                    ) : (
                      <>
                        <p className="font-semibold text-[#1A1A19]">
                          {activeParty?.name || activeTicket.customerName || 'Customer'}
                        </p>
                        <p className="text-[#6F6E65]">
                          {activeParty?.email || activeTicket.customerEmail || '—'}
                        </p>
                        <p className="text-[#6F6E65]">
                          Phone: {activeParty?.phone || activeTicket.customerPhone || '—'}
                        </p>
                      </>
                    )}
                  </div>

                  <div className="p-3 rounded-xl bg-[#F9F8F4] border border-[#E8E5D9] space-y-1">
                    <p className="text-[10px] font-bold uppercase tracking-wider text-[#6F6E65]">
                      Linked Order, Fulfilment &amp; Material
                    </p>
                    {activeOrder || activeTicket.relatedOrderId ? (
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-semibold text-[#1A1A19]">
                          Order: {activeOrder?.orderNumber || activeTicket.relatedOrderNumber || activeTicket.relatedOrderId}
                        </span>
                        <Link
                          to={`/orders?q=${encodeURIComponent(
                            activeOrder?.orderNumber || activeTicket.relatedOrderNumber || activeTicket.relatedOrderId
                          )}`}
                          className="inline-flex items-center gap-1 text-[#315E9B] font-semibold hover:underline"
                        >
                          Inspect <ExternalLink className="w-3 h-3" />
                        </Link>
                      </div>
                    ) : (
                      <p className="text-[#6F6E65]">No linked order</p>
                    )}

                    {activeSubOrder && (
                      <p className="text-[#6F6E65]">
                        Sub-Order Split: <strong>{activeSubOrder.vendorOrderId}</strong> ({activeSubOrder.status})
                      </p>
                    )}

                    {(activeProduct || activeTicket.relatedProductName) && (
                      <p className="text-[#6F6E65]">
                        Product: <strong>{activeProduct?.name || activeTicket.relatedProductName}</strong>
                        {activeTicket.affectedQuantity
                          ? ` • Affected Qty: ${activeTicket.affectedQuantity}`
                          : ''}
                      </p>
                    )}

                    {activeTicket.relatedWarehouseName && (
                      <p className="text-[#6F6E65]">
                        Warehouse: <strong>{activeTicket.relatedWarehouseName}</strong>
                      </p>
                    )}
                  </div>
                </div>

                {activeTicket.refundRequested && (
                  <div className="p-3 rounded-xl bg-[#FFFBEB] border border-[#FDE68A] text-xs text-[#92400E] flex items-start gap-2">
                    <ShieldAlert className="w-4 h-4 shrink-0 mt-0.5" />
                    <div>
                      <p className="font-bold">
                        Refund Request Flagged ({activeTicket.refundStatus || 'PENDING_REVIEW'})
                      </p>
                      <p className="mt-0.5">
                        Policy Notice: Refund claims are never auto-approved. Verify photos/quantity and process via Payments &amp; Finance if eligible.
                      </p>
                    </div>
                  </div>
                )}

                {activeTicket.resolutionSummary && (
                  <div className="p-3 rounded-xl bg-[#ECFDF5] border border-[#BCEAD5] text-xs text-[#065F46]">
                    <p className="font-bold">Resolution Summary</p>
                    <p className="mt-0.5">{activeTicket.resolutionSummary}</p>
                  </div>
                )}

                {Array.isArray(activeTicket.attachments) && activeTicket.attachments.length > 0 && (
                  <div className="space-y-1.5">
                    <p className="text-[11px] font-bold uppercase text-[#6F6E65]">
                      Uploaded Attachments
                    </p>
                    <div className="flex flex-wrap gap-2">
                      {activeTicket.attachments.map((att: any) => (
                        <button
                          key={att.id || att.storageKey}
                          type="button"
                          onClick={() => void handleOpenAttachment(att)}
                          className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border border-[#E8E5D9] bg-[#F9F8F4] hover:bg-[#F2F0E8] text-xs text-[#25251F]"
                        >
                          <FileText className="w-3.5 h-3.5 text-[#315E9B]" />
                          <span className="max-w-[180px] truncate font-medium">{att.fileName}</span>
                          <span className="text-[#6F6E65]">({formatBytes(att.fileSize)})</span>
                        </button>
                      ))}
                    </div>
                  </div>
                )}

                {/* Messages & Internal Notes Thread */}
                <div className="space-y-3 max-h-[360px] overflow-y-auto p-3 rounded-xl bg-[#F9F8F4] border border-[#E8E5D9]">
                  {(activeTicket.messages || []).map((msg: any, idx: number) => {
                    const roleUpper = String(msg.senderRole || msg.sender || '').toUpperCase();
                    const isInternal = msg.visibility === 'INTERNAL';
                    const isSystem = roleUpper === 'SYSTEM' || msg.visibility === 'SYSTEM';
                    const isAdminMsg =
                      !isSystem &&
                      (roleUpper === 'ADMIN' || roleUpper === 'AGENT' || roleUpper === 'SUPPORT_AGENT');

                    return (
                      <div
                        key={msg.id || idx}
                        className={`flex flex-col ${
                          isSystem
                            ? 'items-center'
                            : isAdminMsg
                              ? 'items-end'
                              : 'items-start'
                        }`}
                      >
                        <div
                          className={`p-3 rounded-xl text-xs leading-relaxed ${
                            isInternal
                              ? 'bg-[#FEFCE8] border border-[#EFD30B] text-[#1A1A19] max-w-[88%]'
                              : isSystem
                                ? 'bg-white border border-[#E8E5D9] text-[#6F6E65] max-w-md text-center'
                                : isAdminMsg
                                  ? 'bg-[#1A1A19] text-white max-w-[85%]'
                                  : 'bg-white border border-[#E8E5D9] text-[#25251F] max-w-[85%]'
                          }`}
                        >
                          <div className="flex items-center gap-2 text-[10px] font-bold mb-1 opacity-85">
                            <span>
                              {msg.senderName || msg.sender}
                            </span>
                            {isInternal && (
                              <span className="px-1.5 py-0.2 rounded bg-[#EFD30B] text-[#1A1A19]">
                                INTERNAL ONLY (Hidden from Party)
                              </span>
                            )}
                          </div>
                          <p className="whitespace-pre-wrap">{msg.message || msg.text}</p>

                          {Array.isArray(msg.attachments) && msg.attachments.length > 0 && (
                            <div className="mt-2 flex flex-wrap gap-1.5">
                              {msg.attachments.map((att: any) => (
                                <button
                                  key={att.id || att.storageKey}
                                  type="button"
                                  onClick={() => void handleOpenAttachment(att)}
                                  className="inline-flex items-center gap-1 px-2 py-1 rounded bg-white/90 text-[#1A1A19] border border-[#E8E5D9] text-[11px]"
                                >
                                  <Paperclip className="w-3 h-3" />
                                  <span className="max-w-[140px] truncate">{att.fileName}</span>
                                </button>
                              ))}
                            </div>
                          )}
                        </div>
                        <span className="text-[10px] text-[#6F6E65] mt-1 px-1">
                          {formatDateTime(msg.timestamp || msg.createdAt)}
                        </span>
                      </div>
                    );
                  })}
                </div>

                {/* Reply / Internal Note Composer */}
                {canManage && (
                  <form onSubmit={handleSendReply} className="space-y-3 pt-2 border-t border-[#E8E5D9]">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div className="inline-flex flex-wrap rounded-lg border border-[#E8E5D9] p-0.5 bg-[#F9F8F4] text-xs max-w-full">
                        <button
                          type="button"
                          onClick={() => setReplyVisibility('EXTERNAL')}
                          className={`px-3 py-1 rounded-md font-semibold transition-colors ${
                            replyVisibility === 'EXTERNAL'
                              ? 'bg-[#1A1A19] text-white'
                              : 'text-[#6F6E65] hover:text-[#1A1A19]'
                          }`}
                        >
                          Public Reply (Notifies {activeTicket.sourceType === 'VENDOR' ? 'Vendor' : 'Customer'})
                        </button>
                        <button
                          type="button"
                          onClick={() => setReplyVisibility('INTERNAL')}
                          className={`px-3 py-1 rounded-md font-semibold transition-colors flex items-center gap-1 ${
                            replyVisibility === 'INTERNAL'
                              ? 'bg-[#EFD30B] text-[#1A1A19]'
                              : 'text-[#6F6E65] hover:text-[#1A1A19]'
                          }`}
                        >
                          <Lock className="w-3 h-3" /> Internal Admin Note
                        </button>
                      </div>

                      {replyVisibility === 'EXTERNAL' && (
                        <select
                          value={replyNextStatus}
                          onChange={(e) => setReplyNextStatus(e.target.value)}
                          className="px-2.5 py-1 text-xs border border-[#E8E5D9] rounded-lg bg-white"
                        >
                          <option value="">Auto transition status</option>
                          <option value="IN_PROGRESS">Keep In Progress</option>
                          {activeTicket.sourceType === 'VENDOR' ? (
                            <option value="WAITING_FOR_VENDOR">Mark Waiting for Vendor</option>
                          ) : (
                            <option value="WAITING_FOR_CUSTOMER">Mark Waiting for Customer</option>
                          )}
                          <option value="RESOLVED">Mark Resolved</option>
                        </select>
                      )}
                    </div>

                    <textarea
                      rows={3}
                      required
                      value={replyText}
                      onChange={(e) => setReplyText(e.target.value)}
                      placeholder={
                        replyVisibility === 'INTERNAL'
                          ? 'Write a confidential internal investigation note for Admin team only...'
                          : `Write an update visible to ${
                              activeTicket.vendorName || activeTicket.customerName || 'the requester'
                            }...`
                      }
                      className={inputClassName}
                    />

                    <div className="flex justify-end">
                      <Button
                        type="submit"
                        variant={replyVisibility === 'INTERNAL' ? 'primary' : 'dark'}
                        loading={sendingReply}
                      >
                        <Send className="w-3.5 h-3.5" />
                        {replyVisibility === 'INTERNAL' ? 'Save Internal Note' : 'Send Reply'}
                      </Button>
                    </div>
                  </form>
                )}
              </div>
            </Card>
          )}
        </div>
      </div>

      {/* Resolve Ticket Modal */}
      <Modal
        open={resolveModalOpen}
        onClose={() => setResolveModalOpen(false)}
        title={`Resolve Ticket ${activeTicket?.ticketNumber || ''}`}
      >
        <div className="space-y-4">
          <p className="text-xs text-[#6F6E65]">
            Provide a clear resolution summary. This summary will be shared with the requester and recorded in the ticket history.
          </p>
          <textarea
            rows={4}
            value={resolveSummary}
            onChange={(e) => setResolveSummary(e.target.value)}
            placeholder="Describe how the issue was resolved (e.g., replacement dispatch scheduled, GST credit note uploaded)..."
            className={inputClassName}
          />
          <div className="flex justify-end gap-2">
            <Button variant="outline" onClick={() => setResolveModalOpen(false)}>
              Cancel
            </Button>
            <Button
              variant="success"
              onClick={async () => {
                await handlePatchTicket({
                  status: 'RESOLVED',
                  resolutionSummary: resolveSummary.trim() || 'Resolved by Company Admin support.',
                });
                setResolveModalOpen(false);
              }}
            >
              Confirm Resolve
            </Button>
          </div>
        </div>
      </Modal>

      {/* Escalate Ticket Modal */}
      <Modal
        open={escalateModalOpen}
        onClose={() => setEscalateModalOpen(false)}
        title={`Escalate Ticket ${activeTicket?.ticketNumber || ''}`}
      >
        <div className="space-y-4">
          <p className="text-xs text-[#6F6E65]">
            Escalating flags this ticket for urgent owner/operations review and creates an immediate escalation alert.
          </p>
          <textarea
            rows={3}
            value={escalateReason}
            onChange={(e) => setEscalateReason(e.target.value)}
            placeholder="Explain escalation reason (e.g., high-value site delay exceeding SLA)..."
            className={inputClassName}
          />
          <div className="flex justify-end gap-2">
            <Button variant="outline" onClick={() => setEscalateModalOpen(false)}>
              Cancel
            </Button>
            <Button
              variant="danger"
              onClick={async () => {
                if (!activeTicket) return;
                try {
                  await adminApi.escalateAdminSupportTicket(
                    activeTicket.id,
                    escalateReason.trim() || 'Escalated for urgent operations review.'
                  );
                  pushToast({ title: 'Ticket Escalated', variant: 'warning' });
                  setEscalateModalOpen(false);
                  await Promise.all([loadTickets(), loadDetail(activeTicket.id)]);
                } catch (err: any) {
                  pushToast({ title: 'Escalation failed', message: err.message, variant: 'error' });
                }
              }}
            >
              Confirm Escalate
            </Button>
          </div>
        </div>
      </Modal>

      {/* Categories & SLA Configuration Modal */}
      <Modal
        open={configModalOpen}
        onClose={() => setConfigModalOpen(false)}
        title="Support SLA Targets & Categories"
      >
        <div className="space-y-5 max-h-[70vh] overflow-y-auto pr-1 text-xs">
          <div className="space-y-2.5">
            <h4 className="font-bold text-sm text-[#1A1A19]">Priority SLA Targets</h4>
            {slaConfigs.map((cfg) => {
              const draft = editingSlaPriority[cfg.priority] || {
                firstResponseHours: cfg.firstResponseHours,
                resolutionHours: cfg.resolutionHours,
              };
              return (
                <div
                  key={cfg.priority}
                  className="p-3 rounded-lg border border-[#E8E5D9] bg-[#F9F8F4] grid grid-cols-1 sm:grid-cols-4 gap-2 items-end"
                >
                  <div>
                    <Badge variant={getPriorityVariant(cfg.priority)}>{cfg.priority}</Badge>
                  </div>
                  <div>
                    <label className="block text-[10px] font-semibold text-[#6F6E65] mb-1">
                      First Response (hrs)
                    </label>
                    <input
                      type="number"
                      min={1}
                      value={draft.firstResponseHours}
                      onChange={(e) =>
                        setEditingSlaPriority((prev) => ({
                          ...prev,
                          [cfg.priority]: {
                            ...draft,
                            firstResponseHours: Math.max(1, Number(e.target.value) || 1),
                          },
                        }))
                      }
                      className={`${inputClassName} py-1 text-xs`}
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-semibold text-[#6F6E65] mb-1">
                      Resolution Target (hrs)
                    </label>
                    <input
                      type="number"
                      min={1}
                      value={draft.resolutionHours}
                      onChange={(e) =>
                        setEditingSlaPriority((prev) => ({
                          ...prev,
                          [cfg.priority]: {
                            ...draft,
                            resolutionHours: Math.max(1, Number(e.target.value) || 1),
                          },
                        }))
                      }
                      className={`${inputClassName} py-1 text-xs`}
                    />
                  </div>
                  <Button
                    size="sm"
                    variant="dark"
                    loading={savingSla === cfg.priority}
                    onClick={async () => {
                      setSavingSla(cfg.priority);
                      try {
                        await adminApi.updateAdminSupportSlaConfig(cfg.priority, draft);
                        pushToast({ title: `SLA updated for ${cfg.priority}` });
                      } catch (err: any) {
                        pushToast({ title: 'Failed to update SLA', message: err.message, variant: 'error' });
                      } finally {
                        setSavingSla(null);
                      }
                    }}
                  >
                    Save
                  </Button>
                </div>
              );
            })}
          </div>

          <div className="space-y-2 border-t border-[#E8E5D9] pt-4">
            <h4 className="font-bold text-sm text-[#1A1A19]">
              Configured Support Categories ({categories.length})
            </h4>
            <div className="space-y-2">
              {categories.map((cat) => (
                <div
                  key={cat.id}
                  className="p-3 rounded-lg border border-[#E8E5D9] bg-white flex items-start justify-between gap-2"
                >
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="font-semibold text-[#1A1A19]">{cat.name}</span>
                      <Badge variant={cat.sourceType === 'VENDOR' || cat.partyType === 'VENDOR' ? 'orange' : 'info'}>
                        {cat.sourceType || cat.partyType}
                      </Badge>
                    </div>
                    <p className="text-[#6F6E65] mt-1">
                      Issue types: {(cat.issueTypes || []).map((i: any) => i.name || i.label).join(' • ')}
                    </p>
                  </div>
                  <Badge variant={cat.isActive !== false ? 'success' : 'default'}>
                    {cat.isActive !== false ? 'Active' : 'Inactive'}
                  </Badge>
                </div>
              ))}
            </div>
          </div>
        </div>
      </Modal>
    </div>
  );
};
