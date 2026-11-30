import React, { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import {
  ArrowLeft,
  ArrowRightLeft,
  Edit3,
  Eye,
  SlidersHorizontal,
  Search,
  Store,
  AlertTriangle,
  RefreshCw,
} from 'lucide-react';
import { adminApi, formatINR } from '../services/adminApi';
import { Badge, Button, Card, EmptyState, Modal, statusBadgeVariant, useToastStore } from '../components/ui';
import { WarehouseFormModal } from '../components/WarehouseFormModal';
import { ProductInventoryDetailDrawer } from '../components/ProductInventoryDetailDrawer';
import { parseProductPackaging } from '../utils/stockFormat';

export const WarehouseDetailPage: React.FC = () => {
  const { id } = useParams<{ id: string }>();
  const navigate = useNavigate();
  const pushToast = useToastStore((s) => s.push);

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [detail, setDetail] = useState<any>(null);
  const [allWarehouses, setAllWarehouses] = useState<any[]>([]);
  const [allVendors, setAllVendors] = useState<any[]>([]);

  const [stockFilter, setStockFilter] = useState<'ALL' | 'LOW_STOCK' | 'OUT_OF_STOCK' | 'RESERVED'>('ALL');
  const [vendorFilter, setVendorFilter] = useState('ALL');
  const [search, setSearch] = useState('');

  const [editWarehouseOpen, setEditWarehouseOpen] = useState(false);
  const [viewProductId, setViewProductId] = useState<string | null>(null);

  const [adjustItem, setAdjustItem] = useState<any>(null);
  const [adjustForm, setAdjustForm] = useState({
    adjustmentType: 'ADD' as 'ADD' | 'SUBTRACT' | 'SET' | 'RESERVE' | 'RELEASE' | 'RETURN',
    quantity: 10,
    reason: 'Warehouse stock update',
    remarks: '',
  });

  const [transferModal, setTransferModal] = useState(false);
  const [transferForm, setTransferForm] = useState({
    productId: '',
    toWarehouseId: '',
    quantity: 10,
    reason: 'Rebalancing warehouse stock',
    remarks: '',
  });

  const loadDetail = async (silent = false) => {
    if (!id) return;
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const [whDetail, whList, vendorList] = await Promise.all([
        adminApi.getWarehouseDetail(id, {
          filter: stockFilter,
          search,
          vendorId: vendorFilter,
        }),
        allWarehouses.length ? Promise.resolve(allWarehouses) : adminApi.getWarehouses(),
        allVendors.length ? Promise.resolve(allVendors) : adminApi.getVendors('ALL', ''),
      ]);
      setDetail(whDetail);
      if (Array.isArray(whList)) setAllWarehouses(whList);
      if (Array.isArray(vendorList)) setAllVendors(vendorList);
    } catch (err: any) {
      setError(err?.message || 'Unable to load warehouse stock details.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadDetail();
  }, [id, stockFilter, vendorFilter]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detailEvt = (evt as CustomEvent).detail || {};
      if (
        detailEvt.event === 'inventory.updated' ||
        detailEvt.event === 'serviceability.updated' ||
        detailEvt.event === 'order.created' ||
        detailEvt.event === 'order.status.updated'
      ) {
        void loadDetail(true);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [id, stockFilter, vendorFilter, search]);

  const submitAdjust = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!adjustItem || !detail?.warehouse?.id) return;
    try {
      await adminApi.adjustInventory({
        productId: adjustItem.id,
        warehouseId: detail.warehouse.id,
        adjustmentType: adjustForm.adjustmentType,
        quantity: Number(adjustForm.quantity),
        reason: adjustForm.reason,
        remarks: adjustForm.remarks || undefined,
      });
      pushToast({
        title: 'Warehouse Stock Updated',
        message: `${adjustItem.sku} @ ${detail.warehouse.name} reconciled cleanly.`,
      });
      setAdjustItem(null);
      setAdjustForm((prev) => ({ ...prev, remarks: '' }));
      await loadDetail(true);
    } catch (err: any) {
      pushToast({ title: 'Adjustment Failed', message: err.message, variant: 'error' });
    }
  };

  const submitTransfer = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!detail?.warehouse?.id) return;
    try {
      const res = await adminApi.transferWarehouseStock({
        productId: transferForm.productId,
        fromWarehouseId: detail.warehouse.id,
        toWarehouseId: transferForm.toWarehouseId,
        quantity: Number(transferForm.quantity),
        reason: transferForm.reason,
        remarks: transferForm.remarks || undefined,
      });
      pushToast({
        title: 'Stock Transfer Completed',
        message: `Reference ${res?.transferRef || ''} created & synced.`,
      });
      setTransferModal(false);
      await loadDetail(true);
    } catch (err: any) {
      pushToast({ title: 'Transfer Failed', message: err.message, variant: 'error' });
    }
  };

  if (loading && !detail) {
    return <div className="py-16 text-center text-xs text-[#6F6E65]">Loading warehouse dashboard...</div>;
  }

  if (error || !detail?.warehouse) {
    return (
      <div className="space-y-4">
        <Button size="sm" variant="outline" onClick={() => navigate('/warehouses')}>
          <ArrowLeft className="w-4 h-4" /> Back to Warehouses
        </Button>
        <div className="bg-white border border-[#DC4444]/35 rounded-xl p-5 flex items-center justify-between text-xs text-[#DC4444]">
          <div className="flex items-center gap-2">
            <AlertTriangle className="w-4 h-4 shrink-0" />
            <span>{error || 'Warehouse not found.'}</span>
          </div>
          <Button size="sm" variant="outline" onClick={() => loadDetail(false)}>
            <RefreshCw className="w-3.5 h-3.5" /> Retry
          </Button>
        </div>
      </div>
    );
  }

  const wh = detail.warehouse;
  const kpis = detail.kpis || {};
  const assignedVendors: any[] = detail.assignedVendors || [];
  const items: any[] = detail.items || [];
  const tabCounts = detail.tabCounts || { ALL: 0, LOW_STOCK: 0, OUT_OF_STOCK: 0, RESERVED: 0 };
  const otherWarehouses = allWarehouses.filter((w) => w.id !== wh.id && w.isActive !== false);

  return (
    <div className="space-y-5 pb-8">
      <div className="flex items-center gap-2">
        <Button size="sm" variant="outline" onClick={() => navigate('/warehouses')}>
          <ArrowLeft className="w-3.5 h-3.5" /> Back to Warehouses
        </Button>
      </div>

      {/* Warehouse Header */}
      <div className="bg-white border border-[#E8E5D9] rounded-xl p-5 shadow-card flex flex-col lg:flex-row lg:items-start justify-between gap-4">
        <div className="space-y-2">
          <div className="flex flex-wrap items-center gap-2.5">
            <h1 className="text-xl sm:text-2xl font-bold text-[#25251F] tracking-tight">{wh.name}</h1>
            <Badge variant="yellow">{wh.code || wh.id}</Badge>
            <Badge variant={wh.isActive !== false ? 'success' : 'error'}>
              {wh.isActive !== false ? 'ACTIVE' : 'INACTIVE'}
            </Badge>
          </div>
          <p className="text-xs text-[#6F6E65]">
            {wh.address}, {wh.district || wh.city}, {wh.state} - {wh.pincode}, {wh.country || 'India'}
          </p>
          <div className="flex flex-wrap items-center gap-x-5 gap-y-1 text-xs pt-1">
            <span className="text-[#6F6E65]">
              Warehouse Manager:{' '}
              <strong className="text-[#25251F]">{wh.contactPerson || 'Assigned Desk'}</strong>
              {wh.phone ? ` (${wh.phone})` : ''}
            </span>
            <span className="text-[#6F6E65]">
              Assigned Vendors: <strong className="text-[#25251F]">{assignedVendors.length}</strong>
            </span>
          </div>
        </div>

        <div className="flex flex-wrap gap-2 shrink-0">
          <Button
            size="sm"
            variant="secondary"
            onClick={() => {
              setTransferForm({
                productId: items[0]?.id || '',
                toWarehouseId: otherWarehouses[0]?.id || '',
                quantity: 1,
                reason: 'Inter-warehouse replenishment',
                remarks: '',
              });
              setTransferModal(true);
            }}
            disabled={items.length === 0 || otherWarehouses.length === 0}
          >
            <ArrowRightLeft className="w-3.5 h-3.5" /> Transfer Stock
          </Button>
          <Button size="sm" variant="primary" onClick={() => setEditWarehouseOpen(true)}>
            <Edit3 className="w-3.5 h-3.5" /> Edit Warehouse
          </Button>
        </div>
      </div>

      {/* Warehouse Stock Overview KPIs */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Total Products / SKUs</p>
          <p className="text-xl font-bold text-[#25251F] mt-1">{kpis.totalSkus ?? 0}</p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Total Available Units</p>
          <p className="text-xl font-bold text-[#16845B] mt-1">
            {(kpis.totalAvailableUnits ?? 0).toLocaleString('en-IN')}
          </p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Reserved Units</p>
          <p className="text-xl font-bold text-[#25251F] mt-1">
            {(kpis.reservedUnits ?? 0).toLocaleString('en-IN')}
          </p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Low Stock Products</p>
          <p className="text-xl font-bold text-[#D97706] mt-1">{kpis.lowStockProducts ?? 0}</p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Out of Stock Products</p>
          <p className="text-xl font-bold text-[#DC4444] mt-1">{kpis.outOfStockProducts ?? 0}</p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-3.5 shadow-card">
          <p className="text-[11px] font-medium text-[#6F6E65]">Total Stock Valuation</p>
          <p className="text-xl font-bold text-[#25251F] mt-1">{formatINR(kpis.totalValuation)}</p>
        </div>
      </div>

      {/* Assigned Vendors Section */}
      <Card
        title={`Assigned Vendors (${assignedVendors.length})`}
        subtitle="Vendors authorized to hold and fulfill stock from this warehouse"
        noPadding
      >
        {assignedVendors.length === 0 ? (
          <div className="p-5 text-xs text-[#6F6E65]">
            No vendors are assigned to this warehouse yet. Click Edit Warehouse to assign vendors.
          </div>
        ) : (
          <div className="overflow-x-auto rounded-b-xl">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                  <th className="py-2.5 px-4">Vendor / Business Name</th>
                  <th className="py-2.5 px-3">Vendor ID</th>
                  <th className="py-2.5 px-3">Contact Details</th>
                  <th className="py-2.5 px-3">GSTIN</th>
                  <th className="py-2.5 px-3">Vendor Status</th>
                  <th className="py-2.5 px-3">Products</th>
                  <th className="py-2.5 px-3">Available Stock</th>
                  <th className="py-2.5 px-4">Reserved Stock</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] bg-white">
                {assignedVendors.map((v) => (
                  <tr key={v.id} className="hover:bg-[#FEFCE8] transition-colors">
                    <td className="py-2.5 px-4 font-semibold text-[#25251F] flex items-center gap-1.5">
                      <Store className="w-3.5 h-3.5 text-[#6F6E65] shrink-0" />
                      <span>{v.businessName}</span>
                    </td>
                    <td className="py-2.5 px-3 font-mono text-[#6F6E65]">{v.id}</td>
                    <td className="py-2.5 px-3 text-[#6F6E65]">
                      {[v.email, v.phone].filter(Boolean).join(' • ') || '—'}
                    </td>
                    <td className="py-2.5 px-3 font-mono text-[#25251F]">{v.gstin || '—'}</td>
                    <td className="py-2.5 px-3">
                      <Badge variant={statusBadgeVariant(v.approvalStatus)}>{v.approvalStatus}</Badge>
                    </td>
                    <td className="py-2.5 px-3 font-semibold text-[#25251F]">{v.productCount}</td>
                    <td className="py-2.5 px-3 font-semibold text-[#16845B]">
                      {Number(v.availableStock || 0).toLocaleString('en-IN')}
                    </td>
                    <td className="py-2.5 px-4 text-[#6F6E65]">
                      {Number(v.reservedStock || 0).toLocaleString('en-IN')}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Warehouse-Scoped Stock Filters */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {[
            { id: 'ALL' as const, label: `All Stock (${tabCounts.ALL ?? 0})` },
            { id: 'LOW_STOCK' as const, label: `Low Stock (${tabCounts.LOW_STOCK ?? 0})` },
            { id: 'OUT_OF_STOCK' as const, label: `Out of Stock (${tabCounts.OUT_OF_STOCK ?? 0})` },
            { id: 'RESERVED' as const, label: `Reserved (${tabCounts.RESERVED ?? 0})` },
          ].map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setStockFilter(t.id)}
              className={`px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors ${
                stockFilter === t.id
                  ? 'bg-[#EFD30B] text-[#1A1A19] font-semibold border-[#EFD30B] shadow-sm'
                  : 'bg-white text-[#25251F] border-[#E8E5D9] hover:bg-[#F2F0E8]'
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>

        <form
          onSubmit={(e) => {
            e.preventDefault();
            void loadDetail();
          }}
          className="flex flex-wrap items-center gap-2 text-xs"
        >
          <select
            value={vendorFilter}
            onChange={(e) => setVendorFilter(e.target.value)}
            className="px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="ALL">All Warehouse Vendors</option>
            {assignedVendors.map((v) => (
              <option key={v.id} value={v.id}>
                {v.businessName}
              </option>
            ))}
          </select>
          <div className="relative">
            <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2.5 top-2.5" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search SKU or product..."
              className="pl-8 pr-3 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>
          <Button type="submit" size="sm" variant="primary">
            Filter
          </Button>
        </form>
      </div>

      {/* Warehouse Stock Table */}
      <Card noPadding>
        {items.length === 0 ? (
          <EmptyState
            title="No matching stock in this warehouse"
            description="No products match the selected filter criteria for this warehouse."
          />
        ) : (
          <div className="overflow-x-auto rounded-xl">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                  <th className="py-3 px-4">Product / SKU</th>
                  <th className="py-3 px-3">Vendor</th>
                  <th className="py-3 px-3">Available</th>
                  <th className="py-3 px-3">Reserved</th>
                  <th className="py-3 px-3">Valuation</th>
                  <th className="py-3 px-3">Health</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] bg-white">
                {items.map((item) => {
                  const pack = parseProductPackaging(item.availableStock, item.unit, item.packSize);
                  return (
                    <tr key={item.id} className="hover:bg-[#FEFCE8] transition-colors">
                      <td className="py-3 px-4">
                        <p className="font-semibold text-[#25251F]">{item.name}</p>
                        <p className="font-mono text-[11px] text-[#6F6E65]">{item.sku}</p>
                      </td>
                      <td className="py-3 px-3 font-medium text-[#25251F]">{item.vendorName}</td>
                      <td className="py-3 px-3 font-bold text-[#25251F]">{pack.formattedQuantityUnit}</td>
                      <td className="py-3 px-3 text-[#6F6E65]">{item.reservedStock || 0}</td>
                      <td className="py-3 px-3 font-medium text-[#25251F]">
                        {formatINR(item.valuation)}
                      </td>
                      <td className="py-3 px-3">
                        <Badge
                          variant={
                            item.stockHealth === 'OUT_OF_STOCK'
                              ? 'error'
                              : item.stockHealth === 'LOW_STOCK'
                                ? 'warning'
                                : 'success'
                          }
                        >
                          {item.stockHealth === 'OUT_OF_STOCK'
                            ? 'Out of Stock'
                            : item.stockHealth === 'LOW_STOCK'
                              ? 'Low Stock'
                              : 'Healthy'}
                        </Badge>
                      </td>
                      <td className="py-3 px-4 text-right space-x-1.5 whitespace-nowrap">
                        <Button size="sm" variant="outline" onClick={() => setViewProductId(item.id)}>
                          <Eye className="w-3.5 h-3.5" /> View
                        </Button>
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => {
                            setAdjustItem(item);
                            setAdjustForm({
                              adjustmentType: 'ADD',
                              quantity: 10,
                              reason: `Warehouse ${wh.code || wh.name} stock adjustment`,
                              remarks: '',
                            });
                          }}
                        >
                          <SlidersHorizontal className="w-3.5 h-3.5" /> Adjust
                        </Button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Warehouse Stock Adjust Modal */}
      <Modal
        open={Boolean(adjustItem)}
        onClose={() => setAdjustItem(null)}
        title={`Adjust Warehouse Stock — ${adjustItem?.sku}`}
      >
        {adjustItem && (
          <form onSubmit={submitAdjust} className="space-y-3.5 text-xs">
            <div className="p-3 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] flex flex-wrap justify-between gap-2">
              <span>
                Warehouse: <strong className="text-[#25251F]">{wh.name}</strong>
              </span>
              <span>
                Physical: <strong>{adjustItem.totalStock}</strong> • Reserved:{' '}
                <strong>{adjustItem.reservedStock}</strong> • Available:{' '}
                <strong className="text-[#16845B]">{adjustItem.availableStock}</strong>
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Operation</label>
                <select
                  value={adjustForm.adjustmentType}
                  onChange={(e) => setAdjustForm({ ...adjustForm, adjustmentType: e.target.value as any })}
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                >
                  <option value="ADD">Add / Receive Stock (+)</option>
                  <option value="SUBTRACT">Reduce / Dispatch Stock (-)</option>
                  <option value="SET">Manual Stock Correction (=)</option>
                  <option value="RESERVE">Reserve Stock</option>
                  <option value="RELEASE">Release Reserved Stock</option>
                  <option value="RETURN">Return & Restock (+)</option>
                </select>
              </div>
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Quantity</label>
                <input
                  type="number"
                  min={adjustForm.adjustmentType === 'SET' ? 0 : 1}
                  required
                  value={adjustForm.quantity}
                  onChange={(e) => setAdjustForm({ ...adjustForm, quantity: Number(e.target.value) })}
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
            </div>

            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Reason *</label>
              <input
                required
                value={adjustForm.reason}
                onChange={(e) => setAdjustForm({ ...adjustForm, reason: e.target.value })}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>

            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Internal Remarks</label>
              <input
                value={adjustForm.remarks}
                onChange={(e) => setAdjustForm({ ...adjustForm, remarks: e.target.value })}
                placeholder="Optional reference or audit note"
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>

            <div className="flex justify-end gap-2 pt-1">
              <Button type="button" variant="outline" onClick={() => setAdjustItem(null)}>
                Cancel
              </Button>
              <Button type="submit" variant="primary">
                Apply Warehouse Adjustment
              </Button>
            </div>
          </form>
        )}
      </Modal>

      {/* Transfer Stock Between Warehouses Modal */}
      <Modal
        open={transferModal}
        onClose={() => setTransferModal(false)}
        title={`Transfer Stock From ${wh.name}`}
      >
        <form onSubmit={submitTransfer} className="space-y-3.5 text-xs">
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Product *</label>
            <select
              required
              value={transferForm.productId}
              onChange={(e) => setTransferForm({ ...transferForm, productId: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              {items.map((i) => (
                <option key={i.id} value={i.id}>
                  {i.name} ({i.sku}) — Avail: {i.availableStock}
                </option>
              ))}
            </select>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Destination Warehouse *</label>
              <select
                required
                value={transferForm.toWarehouseId}
                onChange={(e) => setTransferForm({ ...transferForm, toWarehouseId: e.target.value })}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              >
                {otherWarehouses.map((ow) => (
                  <option key={ow.id} value={ow.id}>
                    {ow.name} ({ow.code || ow.id})
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Transfer Quantity *</label>
              <input
                type="number"
                min={1}
                required
                value={transferForm.quantity}
                onChange={(e) => setTransferForm({ ...transferForm, quantity: Number(e.target.value) })}
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Reason *</label>
            <input
              required
              value={transferForm.reason}
              onChange={(e) => setTransferForm({ ...transferForm, reason: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div className="flex justify-end gap-2 pt-1">
            <Button type="button" variant="outline" onClick={() => setTransferModal(false)}>
              Cancel
            </Button>
            <Button type="submit" variant="primary">
              Execute Transfer
            </Button>
          </div>
        </form>
      </Modal>

      <WarehouseFormModal
        open={editWarehouseOpen}
        editingWarehouse={wh}
        vendors={allVendors}
        onClose={() => setEditWarehouseOpen(false)}
        onSaved={() => loadDetail(true)}
      />

      <ProductInventoryDetailDrawer
        productId={viewProductId}
        onClose={() => setViewProductId(null)}
        onUpdated={() => loadDetail(true)}
      />
    </div>
  );
};
