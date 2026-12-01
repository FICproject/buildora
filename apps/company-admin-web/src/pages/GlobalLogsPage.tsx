import React, { useEffect, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  Bot,
  CalendarClock,
  Eye,
  History,
  RefreshCw,
  RotateCcw,
  Search,
  ShieldAlert,
  ShieldCheck,
  UserCheck,
} from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import {
  Badge,
  Button,
  Card,
  Drawer,
  EmptyState,
  PageHeader,
  TablePagination,
} from '../components/ui';

const LOG_MODULES = [
  { id: 'ALL', label: 'All Modules' },
  { id: 'PRODUCTS', label: 'Products' },
  { id: 'VENDORS', label: 'Vendors' },
  { id: 'ORDERS', label: 'Orders' },
  { id: 'INVENTORY', label: 'Inventory' },
  { id: 'WAREHOUSE', label: 'Warehouse' },
  { id: 'PAYMENTS', label: 'Payments' },
  { id: 'DELIVERY', label: 'Delivery' },
  { id: 'CUSTOMERS', label: 'Customers' },
  { id: 'ADMINISTRATION', label: 'Administration' },
  { id: 'SYSTEM', label: 'System' },
];

const SEVERITY_OPTIONS = [
  { id: 'ALL', label: 'All Statuses' },
  { id: 'SUCCESS', label: 'Success' },
  { id: 'WARNING', label: 'Warning' },
  { id: 'FAILED', label: 'Failed' },
];

function formatValuePreview(val: any): string {
  if (!val || typeof val !== 'object') return String(val ?? '—');
  return Object.entries(val)
    .filter(([, v]) => v !== undefined && v !== null && v !== '')
    .map(([k, v]) => `${k}: ${v}`)
    .join(', ');
}

function severityBadgeVariant(sev: string): 'success' | 'warning' | 'error' | 'info' {
  const s = String(sev || '').toUpperCase();
  if (s === 'FAILED' || s === 'ERROR') return 'error';
  if (s === 'WARNING') return 'warning';
  if (s === 'SUCCESS') return 'success';
  return 'info';
}

export const GlobalLogsPage: React.FC = () => {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [items, setItems] = useState<any[]>([]);
  const [meta, setMeta] = useState({ total: 0, page: 1, limit: 25, totalPages: 1 });
  const [summary, setSummary] = useState({
    totalLogs: 0,
    todaysActivities: 0,
    adminActions: 0,
    systemActivities: 0,
    failedOrWarning: 0,
  });
  const [activityTypes, setActivityTypes] = useState<string[]>([]);
  const [actors, setActors] = useState<string[]>([]);

  const [moduleFilter, setModuleFilter] = useState('ALL');
  const [activityTypeFilter, setActivityTypeFilter] = useState('ALL');
  const [performedByFilter, setPerformedByFilter] = useState('ALL');
  const [severityFilter, setSeverityFilter] = useState('ALL');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [searchInput, setSearchInput] = useState('');
  const [appliedSearch, setAppliedSearch] = useState('');
  const [sortDir, setSortDir] = useState<'desc' | 'asc'>('desc');
  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState(25);

  const [selectedLog, setSelectedLog] = useState<any>(null);

  const loadLogs = async (overridePage?: number, silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const res = await adminApi.getGlobalLogs({
        module: moduleFilter,
        activityType: activityTypeFilter,
        performedBy: performedByFilter,
        severity: severityFilter,
        from: fromDate || undefined,
        to: toDate || undefined,
        search: appliedSearch.trim() || undefined,
        sortDir,
        page: overridePage ?? page,
        limit: pageSize,
      });

      setItems(Array.isArray(res?.items) ? res.items : []);
      if (res?.meta) setMeta(res.meta);
      if (res?.summary) setSummary(res.summary);
      if (Array.isArray(res?.filterOptions?.activityTypes)) {
        setActivityTypes(res.filterOptions.activityTypes);
      }
      if (Array.isArray(res?.filterOptions?.actors)) {
        setActors(res.filterOptions.actors);
      }
    } catch (err: any) {
      setError(err?.message || 'Unable to load centralized activity logs.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadLogs();
  }, [moduleFilter, activityTypeFilter, performedByFilter, severityFilter, fromDate, toDate, appliedSearch, sortDir, page, pageSize]);

  useEffect(() => {
    const refreshSilently = () => void loadLogs(undefined, true);
    window.addEventListener('buildora:admin:realtime', refreshSilently);
    return () => window.removeEventListener('buildora:admin:realtime', refreshSilently);
  }, [moduleFilter, activityTypeFilter, performedByFilter, severityFilter, fromDate, toDate, appliedSearch, sortDir, page, pageSize]);

  const resetFilters = () => {
    setModuleFilter('ALL');
    setActivityTypeFilter('ALL');
    setPerformedByFilter('ALL');
    setSeverityFilter('ALL');
    setFromDate('');
    setToDate('');
    setSearchInput('');
    setAppliedSearch('');
    setSortDir('desc');
    setPage(1);
  };

  const applyFilters = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    if (searchInput === appliedSearch) {
      void loadLogs(1);
    } else {
      setAppliedSearch(searchInput);
    }
  };

  return (
    <div className="space-y-5 pb-8">
      <PageHeader
        title="Centralized Activity Logs"
        description="Unified, append-only audit trail of Products, Vendors, KYC, Orders, Inventory, Warehouses, Payments, Delivery & Admin actions."
        actions={
          <div className="flex flex-wrap items-center gap-2">
            <select
              aria-label="Sort Order"
              data-testid="logs-sort-select"
              value={sortDir}
              onChange={(e) => {
                setSortDir(e.target.value as 'desc' | 'asc');
                setPage(1);
              }}
              className="px-2.5 py-1.5 text-xs bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="desc">Newest First</option>
              <option value="asc">Oldest First</option>
            </select>
            <Button size="sm" variant="outline" onClick={() => void loadLogs()}>
              <RefreshCw className="w-3.5 h-3.5" /> Refresh
            </Button>
          </div>
        }
      />

      {/* Real-time Backend Summary Cards */}
      <div
        data-testid="logs-summary-cards"
        className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3"
      >
        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            <span>Total Logs</span>
            <Activity className="w-3.5 h-3.5 text-[#1A1A19]" />
          </div>
          <p className="text-xl font-bold text-[#25251F] mt-1">
            {summary.totalLogs.toLocaleString('en-IN')}
          </p>
        </Card>

        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            <span>Today&apos;s Activities</span>
            <CalendarClock className="w-3.5 h-3.5 text-[#315E9B]" />
          </div>
          <p className="text-xl font-bold text-[#25251F] mt-1">
            {summary.todaysActivities.toLocaleString('en-IN')}
          </p>
        </Card>

        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            <span>Admin Actions</span>
            <UserCheck className="w-3.5 h-3.5 text-[#16845B]" />
          </div>
          <p className="text-xl font-bold text-[#16845B] mt-1">
            {summary.adminActions.toLocaleString('en-IN')}
          </p>
        </Card>

        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            <span>System Activities</span>
            <Bot className="w-3.5 h-3.5 text-[#6F6E65]" />
          </div>
          <p className="text-xl font-bold text-[#25251F] mt-1">
            {summary.systemActivities.toLocaleString('en-IN')}
          </p>
        </Card>

        <Card className="p-3.5 border border-[#E8E5D9] col-span-2 sm:col-span-1">
          <div className="flex items-center justify-between text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            <span>Failed / Warning</span>
            <ShieldAlert className="w-3.5 h-3.5 text-[#DC4444]" />
          </div>
          <p className="text-xl font-bold text-[#DC4444] mt-1">
            {summary.failedOrWarning.toLocaleString('en-IN')}
          </p>
        </Card>
      </div>

      {error && (
        <div className="bg-white border border-[#DC4444]/35 rounded-xl p-4 flex items-center justify-between text-xs text-[#DC4444]">
          <div className="flex items-center gap-2">
            <AlertTriangle className="w-4 h-4 shrink-0" />
            <span>{error}</span>
          </div>
          <Button size="sm" variant="outline" onClick={() => void loadLogs()}>
            Retry
          </Button>
        </div>
      )}

      {/* Backend-Driven Filter Bar */}
      <Card>
        <form
          onSubmit={applyFilters}
          className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-2.5 text-xs items-end"
        >
          <div className="lg:col-span-4">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Search Activity / Product / Order / Ref / User
            </label>
            <div className="relative">
              <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2.5 top-2.5" />
              <input
                data-testid="logs-search-input"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Search activity, SKU, order #, ref ID, actor..."
                className="w-full pl-8 pr-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#1A1A19]"
              />
            </div>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Module
            </label>
            <select
              data-testid="logs-module-filter"
              value={moduleFilter}
              onChange={(e) => {
                setModuleFilter(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              {LOG_MODULES.map((m) => (
                <option key={m.id} value={m.id}>
                  {m.label}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-3">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Activity Type
            </label>
            <select
              data-testid="logs-activity-filter"
              value={activityTypeFilter}
              onChange={(e) => {
                setActivityTypeFilter(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="ALL">All Activity Types</option>
              {activityTypes.map((act) => (
                <option key={act} value={act}>
                  {act.replace(/_/g, ' ')}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-3">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Performed By
            </label>
            <select
              data-testid="logs-actor-filter"
              value={performedByFilter}
              onChange={(e) => {
                setPerformedByFilter(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="ALL">All Actors</option>
              {actors.map((a) => (
                <option key={a} value={a}>
                  {a}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Status / Severity
            </label>
            <select
              data-testid="logs-severity-filter"
              value={severityFilter}
              onChange={(e) => {
                setSeverityFilter(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              {SEVERITY_OPTIONS.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.label}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Date From
            </label>
            <input
              type="date"
              data-testid="logs-date-from"
              value={fromDate}
              onChange={(e) => {
                setFromDate(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
            />
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Date To
            </label>
            <input
              type="date"
              data-testid="logs-date-to"
              value={toDate}
              onChange={(e) => {
                setToDate(e.target.value);
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
            />
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[10px] font-semibold uppercase text-[#6F6E65] mb-1">
              Page Size
            </label>
            <select
              data-testid="logs-page-size"
              value={pageSize}
              onChange={(e) => {
                setPageSize(Number(e.target.value));
                setPage(1);
              }}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value={10}>10 rows / page</option>
              <option value={25}>25 rows / page</option>
              <option value={50}>50 rows / page</option>
              <option value={100}>100 rows / page</option>
            </select>
          </div>

          <div className="lg:col-span-4 flex justify-end gap-2">
            <Button type="button" size="sm" variant="outline" onClick={resetFilters}>
              <RotateCcw className="w-3.5 h-3.5" /> Reset
            </Button>
            <Button type="submit" size="sm" variant="primary" data-testid="logs-apply-filters">
              Apply Filters
            </Button>
          </div>
        </form>
      </Card>

      {/* Immutable Ledger Table */}
      <Card noPadding>
        {loading && items.length === 0 ? (
          <div className="py-12 text-center text-xs text-[#6F6E65]">
            Loading centralized activity logs...
          </div>
        ) : items.length === 0 ? (
          <EmptyState
            icon={<History className="w-6 h-6" />}
            title="No matching activity logs"
            description="Adjust filters, module, severity, or date range to inspect operational events."
            action={
              <Button size="sm" variant="outline" onClick={resetFilters}>
                Reset Filters
              </Button>
            }
          />
        ) : (
          <>
            <div className="overflow-x-auto rounded-t-xl">
              <table className="w-full text-left border-collapse text-xs">
                <thead>
                  <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[10px] font-semibold text-[#25251F] uppercase tracking-wide">
                    <th className="py-2.5 px-3">Date &amp; Time</th>
                    <th className="py-2.5 px-3">Module</th>
                    <th className="py-2.5 px-3">Activity / Action</th>
                    <th className="py-2.5 px-3">Description / Reason</th>
                    <th className="py-2.5 px-3">Reference ID</th>
                    <th className="py-2.5 px-3">Related Entity</th>
                    <th className="py-2.5 px-3">Performed By</th>
                    <th className="py-2.5 px-3">Status / Severity</th>
                    <th className="py-2.5 px-3 text-right">View Details</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E8E5D9] bg-white">
                  {items.map((log) => {
                    const prevPreview = formatValuePreview(log.previousValues);
                    const nextPreview = formatValuePreview(log.updatedValues);
                    const hasTransition =
                      (log.previousValues && prevPreview !== '—') ||
                      (log.updatedValues && nextPreview !== '—');
                    return (
                      <tr key={log.id} className="hover:bg-[#FEFCE8] transition-colors">
                        <td className="py-2.5 px-3 text-[#6F6E65] whitespace-nowrap">
                          {formatDateTime(log.createdAt)}
                        </td>
                        <td className="py-2.5 px-3 whitespace-nowrap">
                          <Badge variant="info">{log.module}</Badge>
                        </td>
                        <td className="py-2.5 px-3 max-w-[230px]">
                          <p className="font-semibold text-[#25251F] line-clamp-2">
                            {log.activityType}
                          </p>
                          <p className="font-mono text-[10px] text-[#6F6E65] truncate">
                            {log.action}
                          </p>
                        </td>
                        <td className="py-2.5 px-3 text-[#25251F] max-w-[260px]">
                          <p className="line-clamp-2">{log.description || log.reason || '—'}</p>
                          {hasTransition && (
                            <p className="text-[10px] font-mono text-[#6F6E65] mt-0.5 truncate">
                              {log.previousValues ? prevPreview : '—'} →{' '}
                              {log.updatedValues ? nextPreview : '—'}
                            </p>
                          )}
                        </td>
                        <td className="py-2.5 px-3 font-mono text-[11px] text-[#315E9B] whitespace-nowrap">
                          {log.orderId || log.referenceId || '—'}
                        </td>
                        <td className="py-2.5 px-3 max-w-[170px]">
                          <p className="font-medium text-[#25251F] truncate">
                            {log.entityLabel || log.productName || log.vendorName || '—'}
                          </p>
                          <p className="text-[10px] text-[#6F6E65] truncate">
                            {[log.entityType, log.sku].filter(Boolean).join(' • ')}
                          </p>
                        </td>
                        <td className="py-2.5 px-3 max-w-[150px]">
                          <p className="text-[#25251F] font-medium truncate">{log.performedBy}</p>
                          <p className="text-[10px] text-[#6F6E65] truncate">
                            {log.performedByRole || log.actorType || 'SYSTEM'}
                          </p>
                        </td>
                        <td className="py-2.5 px-3 whitespace-nowrap">
                          <Badge variant={severityBadgeVariant(log.severity || log.status)}>
                            {log.severity || log.status || 'SUCCESS'}
                          </Badge>
                        </td>
                        <td className="py-2.5 px-3 text-right whitespace-nowrap">
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => setSelectedLog(log)}
                          >
                            <Eye className="w-3.5 h-3.5" /> View Details
                          </Button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            <TablePagination
              total={meta.total}
              page={meta.page}
              pageSize={meta.limit}
              onPageChange={(nextPage) => setPage(nextPage)}
            />
          </>
        )}
      </Card>

      {/* Strictly Read-Only Audit Details Drawer */}
      <Drawer
        open={Boolean(selectedLog)}
        onClose={() => setSelectedLog(null)}
        title={selectedLog?.activityType || 'Activity Details'}
        subtitle={
          selectedLog
            ? `Activity ID: ${selectedLog.activityId || selectedLog.id} • Append-only record`
            : ''
        }
      >
        {selectedLog && (
          <div className="space-y-4 text-xs">
            <div className="p-3 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] flex items-center justify-between gap-2 text-[#25251F]">
              <div className="flex items-center gap-2">
                <ShieldCheck className="w-4 h-4 text-[#16845B] shrink-0" />
                <span>Append-only audit record. Editing or deletion is disabled.</span>
              </div>
              <Badge variant={severityBadgeVariant(selectedLog.severity || selectedLog.status)}>
                {selectedLog.severity || selectedLog.status || 'SUCCESS'}
              </Badge>
            </div>

            <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 grid grid-cols-2 gap-3">
              <div>
                <p className="text-[#6F6E65]">Activity ID</p>
                <p className="font-mono font-medium text-[#25251F] break-all">
                  {selectedLog.activityId || selectedLog.id}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Module</p>
                <p className="font-semibold text-[#25251F]">{selectedLog.module}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Action Type</p>
                <p className="font-mono text-[#25251F]">{selectedLog.action}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Date &amp; Time (Local)</p>
                <p className="font-medium text-[#25251F]">
                  {formatDateTime(selectedLog.createdAt)}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Performed By</p>
                <p className="font-medium text-[#25251F]">
                  {selectedLog.performedBy}{' '}
                  <span className="text-[#6F6E65]">
                    ({selectedLog.performedByRole || selectedLog.actorType})
                  </span>
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Reference ID</p>
                <p className="font-mono text-[#315E9B]">
                  {selectedLog.orderId || selectedLog.referenceId || '—'}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Related Entity</p>
                <p className="font-medium text-[#25251F]">
                  {selectedLog.entityType ? `${selectedLog.entityType}: ` : ''}
                  {selectedLog.entityLabel || '—'}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Warehouse / Vendor</p>
                <p className="font-medium text-[#25251F]">
                  {[
                    selectedLog.warehouseName && selectedLog.warehouseName !== '—'
                      ? selectedLog.warehouseName
                      : null,
                    selectedLog.vendorName && selectedLog.vendorName !== '—'
                      ? selectedLog.vendorName
                      : null,
                  ]
                    .filter(Boolean)
                    .join(' • ') || '—'}
                </p>
              </div>
              {selectedLog.ipAddress && (
                <div>
                  <p className="text-[#6F6E65]">IP Address</p>
                  <p className="font-mono text-[#25251F]">{selectedLog.ipAddress}</p>
                </div>
              )}
              {selectedLog.userAgent && (
                <div>
                  <p className="text-[#6F6E65]">Device / User Agent</p>
                  <p className="font-mono text-[11px] text-[#25251F] truncate">
                    {selectedLog.userAgent}
                  </p>
                </div>
              )}
              <div className="col-span-2">
                <p className="text-[#6F6E65]">Description &amp; Reason</p>
                <p className="text-[#25251F] mt-0.5 leading-relaxed">
                  {selectedLog.description || selectedLog.reason || '—'}
                </p>
              </div>
            </div>

            {(selectedLog.previousValues || selectedLog.updatedValues || selectedLog.quantityDelta !== null) && (
              <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <p className="font-semibold text-[#6F6E65] mb-1">Previous Value</p>
                  <pre className="text-[11px] font-mono bg-[#F9F8F4] border border-[#E8E5D9] rounded-lg p-2.5 overflow-x-auto text-[#25251F]">
                    {selectedLog.previousValues
                      ? JSON.stringify(selectedLog.previousValues, null, 2)
                      : selectedLog.previousQuantity !== null &&
                          selectedLog.previousQuantity !== undefined
                        ? `stock: ${selectedLog.previousQuantity}`
                        : '—'}
                  </pre>
                </div>
                <div>
                  <p className="font-semibold text-[#16845B] mb-1">Updated Value</p>
                  <pre className="text-[11px] font-mono bg-[#F9F8F4] border border-[#E8E5D9] rounded-lg p-2.5 overflow-x-auto text-[#25251F]">
                    {selectedLog.updatedValues
                      ? JSON.stringify(selectedLog.updatedValues, null, 2)
                      : selectedLog.updatedQuantity !== null &&
                          selectedLog.updatedQuantity !== undefined
                        ? `stock: ${selectedLog.updatedQuantity} (delta: ${selectedLog.quantityDelta})`
                        : '—'}
                  </pre>
                </div>
              </div>
            )}

            <div className="bg-white border border-[#E8E5D9] rounded-xl p-4">
              <p className="font-semibold text-[#25251F] mb-2">
                Masked Audit Metadata (Sensitive Fields Redacted)
              </p>
              <pre className="text-[11px] font-mono bg-[#F9F8F4] border border-[#E8E5D9] rounded-lg p-3 overflow-x-auto text-[#25251F]">
                {JSON.stringify(selectedLog.metadata || selectedLog, null, 2)}
              </pre>
            </div>
          </div>
        )}
      </Drawer>
    </div>
  );
};
