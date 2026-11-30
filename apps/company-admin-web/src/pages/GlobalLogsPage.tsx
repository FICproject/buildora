import React, { useEffect, useState } from 'react';
import { History, Search, RefreshCw, Eye, ShieldCheck, AlertTriangle } from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import {
  PageHeader,
  Card,
  Badge,
  Button,
  Drawer,
  EmptyState,
  TablePagination,
} from '../components/ui';

const LOG_CATEGORIES = [
  { id: 'ALL', label: 'All Activity Categories' },
  { id: 'PRODUCT_ACTIVITIES', label: 'Product Activities' },
  { id: 'INVENTORY_ADJUSTMENTS', label: 'Inventory Adjustments' },
  { id: 'WAREHOUSE_ACTIVITIES', label: 'Warehouse Activities' },
  { id: 'VENDOR_ACTIVITIES', label: 'Vendor Activities' },
  { id: 'STOCK_TRANSFERS', label: 'Stock Transfers' },
  { id: 'STOCK_RESERVATIONS', label: 'Stock Reservations' },
  { id: 'PAYMENT_COMMITMENTS', label: 'Payment Verification Stock Commitments' },
  { id: 'ORDER_DISPATCH_DEDUCTIONS', label: 'Order Dispatch Stock Deductions' },
  { id: 'RETURNS_RESTOCKING', label: 'Customer Returns & Restocking' },
  { id: 'PRODUCT_APPROVALS', label: 'Product Approvals' },
  { id: 'KYC_ACTIVITIES', label: 'KYC Activities' },
  { id: 'ADMIN_ACTIONS', label: 'Admin Actions' },
  { id: 'OTHER_OPERATIONS', label: 'Other Operational Activities' },
];

export const GlobalLogsPage: React.FC = () => {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [items, setItems] = useState<any[]>([]);
  const [meta, setMeta] = useState({ total: 0, page: 1, limit: 25, totalPages: 1 });
  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [vendors, setVendors] = useState<any[]>([]);

  const [category, setCategory] = useState('ALL');
  const [warehouseId, setWarehouseId] = useState('ALL');
  const [vendorId, setVendorId] = useState('ALL');
  const [productSearch, setProductSearch] = useState('');
  const [performedBy, setPerformedBy] = useState('');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(1);

  const [selectedLog, setSelectedLog] = useState<any>(null);

  const loadLogs = async (overridePage?: number, silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const [res, whList, vendorList] = await Promise.all([
        adminApi.getGlobalLogs({
          category,
          warehouseId,
          vendorId,
          productSearch: productSearch.trim() || undefined,
          performedBy: performedBy.trim() || undefined,
          from: fromDate || undefined,
          to: toDate || undefined,
          search: search.trim() || undefined,
          page: overridePage ?? page,
          limit: 25,
        }),
        warehouses.length ? Promise.resolve(warehouses) : adminApi.getWarehouses(),
        vendors.length ? Promise.resolve(vendors) : adminApi.getVendors('ALL', ''),
      ]);
      setItems(res?.items || []);
      if (res?.meta) setMeta(res.meta);
      if (Array.isArray(whList)) setWarehouses(whList);
      if (Array.isArray(vendorList)) setVendors(vendorList);
    } catch (err: any) {
      setError(err?.message || 'Unable to load global activity logs.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadLogs();
  }, [category, warehouseId, vendorId, fromDate, toDate, page]);

  useEffect(() => {
    const refreshSilently = () => void loadLogs(undefined, true);
    window.addEventListener('buildora:admin:realtime', refreshSilently);
    return () => window.removeEventListener('buildora:admin:realtime', refreshSilently);
  }, [category, warehouseId, vendorId, productSearch, performedBy, fromDate, toDate, search, page]);

  const resetFilters = () => {
    setCategory('ALL');
    setWarehouseId('ALL');
    setVendorId('ALL');
    setProductSearch('');
    setPerformedBy('');
    setFromDate('');
    setToDate('');
    setSearch('');
    setPage(1);
  };

  return (
    <div className="space-y-5 pb-8">
      <PageHeader
        title="Global Activity Logs"
        description="Centralized, append-only auditable ledger of inventory, warehouse, vendor, approval & operational events."
        actions={
          <Button size="sm" variant="outline" onClick={() => loadLogs()}>
            <RefreshCw className="w-3.5 h-3.5" /> Refresh
          </Button>
        }
      />

      {error && (
        <div className="bg-white border border-[#DC4444]/35 rounded-xl p-4 flex items-center justify-between text-xs text-[#DC4444]">
          <div className="flex items-center gap-2">
            <AlertTriangle className="w-4 h-4 shrink-0" />
            <span>{error}</span>
          </div>
          <Button size="sm" variant="outline" onClick={() => loadLogs()}>
            Retry
          </Button>
        </div>
      )}

      {/* Global Log Filters */}
      <Card>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setPage(1);
            void loadLogs(1);
          }}
          className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2.5 text-xs"
        >
          <select
            value={category}
            onChange={(e) => {
              setCategory(e.target.value);
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Activity Category"
          >
            {LOG_CATEGORIES.map((c) => (
              <option key={c.id} value={c.id}>
                {c.label}
              </option>
            ))}
          </select>

          <select
            value={warehouseId}
            onChange={(e) => {
              setWarehouseId(e.target.value);
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Warehouse Filter"
          >
            <option value="ALL">All Warehouses</option>
            {warehouses.map((w) => (
              <option key={w.id} value={w.id}>
                {w.name} ({w.code || w.id})
              </option>
            ))}
          </select>

          <select
            value={vendorId}
            onChange={(e) => {
              setVendorId(e.target.value);
              setPage(1);
            }}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            aria-label="Vendor Filter"
          >
            <option value="ALL">All Vendors</option>
            {vendors.map((v) => (
              <option key={v.id} value={v.id}>
                {v.businessName}
              </option>
            ))}
          </select>

          <input
            value={productSearch}
            onChange={(e) => setProductSearch(e.target.value)}
            placeholder="Product / SKU / Reference..."
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
          />

          <input
            value={performedBy}
            onChange={(e) => setPerformedBy(e.target.value)}
            placeholder="Performed by (actor email/name)..."
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
          />

          <div className="flex gap-1.5">
            <input
              type="date"
              value={fromDate}
              onChange={(e) => {
                setFromDate(e.target.value);
                setPage(1);
              }}
              className="w-1/2 px-2 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
              aria-label="From Date"
            />
            <input
              type="date"
              value={toDate}
              onChange={(e) => {
                setToDate(e.target.value);
                setPage(1);
              }}
              className="w-1/2 px-2 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
              aria-label="To Date"
            />
          </div>

          <div className="relative">
            <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2.5 top-2.5" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search all log fields..."
              className="w-full pl-8 pr-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>

          <div className="flex justify-end gap-2">
            <Button type="button" size="sm" variant="outline" onClick={resetFilters}>
              Reset Filters
            </Button>
            <Button type="submit" size="sm" variant="primary">
              Apply Filters
            </Button>
          </div>
        </form>
      </Card>

      {/* Immutable Ledger Table */}
      <Card noPadding>
        {loading && items.length === 0 ? (
          <div className="py-12 text-center text-xs text-[#6F6E65]">Loading global activity logs...</div>
        ) : items.length === 0 ? (
          <EmptyState
            icon={<History className="w-6 h-6" />}
            title="No matching activity logs"
            description="Adjust filters or date range to inspect operational events."
          />
        ) : (
          <>
            <div className="overflow-x-auto rounded-t-xl">
              <table className="w-full text-left border-collapse text-xs">
                <thead>
                  <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[10px] font-semibold text-[#25251F] uppercase">
                    <th className="py-2.5 px-3">Activity Type</th>
                    <th className="py-2.5 px-3">Product / SKU / Ref</th>
                    <th className="py-2.5 px-3">Warehouse</th>
                    <th className="py-2.5 px-3">Vendor</th>
                    <th className="py-2.5 px-2 text-right">Prev Qty</th>
                    <th className="py-2.5 px-2 text-center">Change</th>
                    <th className="py-2.5 px-2 text-right">Updated Qty</th>
                    <th className="py-2.5 px-3">Performed By</th>
                    <th className="py-2.5 px-3">Reason / Description</th>
                    <th className="py-2.5 px-3">Order ID</th>
                    <th className="py-2.5 px-3">Date & Time</th>
                    <th className="py-2.5 px-3 text-right">Details</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E8E5D9] bg-white">
                  {items.map((log) => (
                    <tr key={log.id} className="hover:bg-[#FEFCE8] transition-colors">
                      <td className="py-2.5 px-3 whitespace-nowrap">
                        <p className="font-semibold text-[#25251F]">{log.activityType}</p>
                        <p className="text-[10px] text-[#6F6E65]">
                          {log.category.replace(/_/g, ' ')}
                        </p>
                      </td>
                      <td className="py-2.5 px-3 max-w-[170px]">
                        <p className="font-medium text-[#25251F] truncate">
                          {log.productName || log.referenceId}
                        </p>
                        <p className="font-mono text-[10px] text-[#6F6E65] truncate">
                          {[log.sku, log.referenceId].filter(Boolean).join(' • ')}
                        </p>
                      </td>
                      <td className="py-2.5 px-3 text-[#25251F] max-w-[130px] truncate">
                        {log.warehouseName || '—'}
                      </td>
                      <td className="py-2.5 px-3 text-[#6F6E65] max-w-[130px] truncate">
                        {log.vendorName || '—'}
                      </td>
                      <td className="py-2.5 px-2 text-right font-mono text-[#6F6E65]">
                        {log.previousQuantity !== null && log.previousQuantity !== undefined
                          ? log.previousQuantity
                          : '—'}
                      </td>
                      <td className="py-2.5 px-2 text-center whitespace-nowrap">
                        {log.quantityDelta !== null && log.quantityDelta !== undefined ? (
                          <Badge
                            variant={
                              log.quantityDelta > 0
                                ? 'success'
                                : log.quantityDelta < 0
                                  ? 'warning'
                                  : 'info'
                            }
                          >
                            {log.quantityDelta > 0 ? `+${log.quantityDelta}` : log.quantityDelta}
                          </Badge>
                        ) : (
                          '—'
                        )}
                      </td>
                      <td className="py-2.5 px-2 text-right font-mono font-semibold text-[#25251F]">
                        {log.updatedQuantity !== null && log.updatedQuantity !== undefined
                          ? log.updatedQuantity
                          : '—'}
                      </td>
                      <td className="py-2.5 px-3 text-[#25251F] max-w-[130px] truncate">
                        {log.performedBy}
                      </td>
                      <td className="py-2.5 px-3 text-[#6F6E65] max-w-[200px]">
                        <span className="line-clamp-2">{log.reason}</span>
                      </td>
                      <td className="py-2.5 px-3 font-mono text-[11px] text-[#315E9B]">
                        {log.orderId || '—'}
                      </td>
                      <td className="py-2.5 px-3 text-[#6F6E65] whitespace-nowrap">
                        {formatDateTime(log.createdAt)}
                      </td>
                      <td className="py-2.5 px-3 text-right whitespace-nowrap">
                        <Button size="sm" variant="outline" onClick={() => setSelectedLog(log)}>
                          <Eye className="w-3.5 h-3.5" /> Inspect
                        </Button>
                      </td>
                    </tr>
                  ))}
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

      {/* Read-Only Log Inspection Drawer */}
      <Drawer
        open={Boolean(selectedLog)}
        onClose={() => setSelectedLog(null)}
        title={selectedLog?.activityType || 'Activity Record'}
        subtitle={selectedLog ? `Log ID: ${selectedLog.id} • Read-only audit entry` : ''}
      >
        {selectedLog && (
          <div className="space-y-4 text-xs">
            <div className="p-3 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] flex items-center gap-2 text-[#25251F]">
              <ShieldCheck className="w-4 h-4 text-[#16845B] shrink-0" />
              <span>Append-only audit record. Editing or deletion is disabled.</span>
            </div>

            <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 grid grid-cols-2 gap-3">
              <div>
                <p className="text-[#6F6E65]">Category</p>
                <p className="font-semibold text-[#25251F]">
                  {selectedLog.category.replace(/_/g, ' ')}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Timestamp</p>
                <p className="font-medium text-[#25251F]">{formatDateTime(selectedLog.createdAt)}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Performed By</p>
                <p className="font-medium text-[#25251F]">{selectedLog.performedBy}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Reference ID</p>
                <p className="font-mono text-[#25251F]">{selectedLog.referenceId || '—'}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Warehouse</p>
                <p className="font-medium text-[#25251F]">{selectedLog.warehouseName || '—'}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Vendor</p>
                <p className="font-medium text-[#25251F]">{selectedLog.vendorName || '—'}</p>
              </div>
              {selectedLog.productName && (
                <div className="col-span-2">
                  <p className="text-[#6F6E65]">Product / SKU</p>
                  <p className="font-semibold text-[#25251F]">
                    {selectedLog.productName} {selectedLog.sku ? `(${selectedLog.sku})` : ''}
                  </p>
                </div>
              )}
              {selectedLog.orderId && (
                <div className="col-span-2">
                  <p className="text-[#6F6E65]">Related Order ID</p>
                  <p className="font-mono font-semibold text-[#315E9B]">{selectedLog.orderId}</p>
                </div>
              )}
              {selectedLog.quantityDelta !== null && selectedLog.quantityDelta !== undefined && (
                <div className="col-span-2 p-2.5 rounded-lg bg-[#F2F0E8] border border-[#E8E5D9]">
                  <p className="text-[#6F6E65]">Quantity Transition</p>
                  <p className="font-bold text-[#25251F] mt-0.5">
                    {selectedLog.previousQuantity} → {selectedLog.updatedQuantity} (Delta:{' '}
                    {selectedLog.quantityDelta > 0
                      ? `+${selectedLog.quantityDelta}`
                      : selectedLog.quantityDelta}
                    )
                  </p>
                </div>
              )}
              <div className="col-span-2">
                <p className="text-[#6F6E65]">Reason / Description</p>
                <p className="text-[#25251F] mt-0.5 leading-relaxed">{selectedLog.reason}</p>
              </div>
            </div>

            <div className="bg-white border border-[#E8E5D9] rounded-xl p-4">
              <p className="font-semibold text-[#25251F] mb-2">Complete Audit Payload</p>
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
