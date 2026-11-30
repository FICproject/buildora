import React, { useEffect, useState } from 'react';
import { Warehouse, History, Plus, ChevronDown, ChevronUp, Search } from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import { Card, Badge, Button, Modal, EmptyState, useToastStore } from './ui';
import { getMovementTypeLabel, parseProductPackaging } from '../utils/stockFormat';

export const WarehousesSectionPanel: React.FC<{ onWarehouseChanged?: () => void }> = ({
  onWarehouseChanged,
}) => {
  const pushToast = useToastStore((s) => s.push);
  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [expandedWhId, setExpandedWhId] = useState<string | null>(null);
  const [whModal, setWhModal] = useState(false);
  const [editingWhId, setEditingWhId] = useState<string | null>(null);
  const [whForm, setWhForm] = useState({
    name: '',
    address: '',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '',
    contactPerson: '',
    phone: '',
    servicePincodesCsv: '',
  });

  const loadWarehouses = async () => {
    setLoading(true);
    try {
      const wh = await adminApi.getWarehouses();
      setWarehouses(wh || []);
    } catch (err: any) {
      pushToast({ title: 'Load Failed', message: err.message, variant: 'error' });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadWarehouses();
  }, []);

  const submitWarehouse = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const payload = {
        ...whForm,
        servicePincodes: whForm.servicePincodesCsv
          ? whForm.servicePincodesCsv.split(',').map((p) => p.trim()).filter(Boolean)
          : [whForm.pincode].filter(Boolean),
      };
      if (editingWhId) {
        await adminApi.updateWarehouse(editingWhId, payload);
        pushToast({ title: 'Warehouse Updated' });
      } else {
        await adminApi.createWarehouse(payload);
        pushToast({ title: 'Warehouse Added' });
      }
      setWhModal(false);
      setEditingWhId(null);
      setWhForm({
        name: '',
        address: '',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '',
        contactPerson: '',
        phone: '',
        servicePincodesCsv: '',
      });
      await loadWarehouses();
      onWarehouseChanged?.();
    } catch (err: any) {
      pushToast({ title: 'Error', message: err.message, variant: 'error' });
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="text-xs text-[#6F6E65]">
          {warehouses.length} fulfillment warehouse hub(s) linked across tenant vendors
        </p>
        <Button
          size="sm"
          variant="dark"
          onClick={() => {
            setEditingWhId(null);
            setWhForm({
              name: '',
              address: '',
              city: 'Bengaluru',
              state: 'Karnataka',
              pincode: '',
              contactPerson: '',
              phone: '',
              servicePincodesCsv: '',
            });
            setWhModal(true);
          }}
        >
          <Plus className="w-4 h-4" /> Add Fulfillment Warehouse
        </Button>
      </div>

      {loading && warehouses.length === 0 ? (
        <div className="py-10 text-center text-xs text-[#6F6E65]">Loading warehouses...</div>
      ) : warehouses.length === 0 ? (
        <EmptyState
          icon={<Warehouse className="w-6 h-6" />}
          title="No warehouses configured"
          description="Add a fulfillment warehouse to assign stock and serviceable pincodes."
        />
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {warehouses.map((wh) => {
            const isExpanded = expandedWhId === wh.id;
            const whProducts: any[] = wh.products || [];
            return (
              <Card
                key={wh.id}
                title={wh.name}
                subtitle={`ID: ${wh.id} • Pincode: ${wh.pincode} • ${wh.city}`}
                action={
                  <Badge variant={wh.isActive !== false ? 'success' : 'error'}>
                    {wh.isActive !== false ? 'ACTIVE' : 'INACTIVE'}
                  </Badge>
                }
              >
                <div className="space-y-2 text-xs">
                  <p className="text-[#6F6E65]">{wh.address}</p>
                  <div className="flex justify-between pt-2 border-t border-[#E8E5D9]">
                    <span className="text-[#6F6E65]">Active SKUs</span>
                    <span className="font-semibold text-[#25251F]">{wh.skuCount ?? whProducts.length}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="text-[#6F6E65]">Associated Stock Units</span>
                    <span className="font-semibold text-[#25251F]">{wh.totalUnits ?? 0}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="text-[#6F6E65]">Manager / Contact</span>
                    <span className="font-medium text-[#25251F]">
                      {wh.contactPerson || 'Assigned Desk'}
                    </span>
                  </div>

                  {whProducts.length > 0 && (
                    <div className="pt-2 border-t border-[#E8E5D9]">
                      <button
                        type="button"
                        onClick={() => setExpandedWhId(isExpanded ? null : wh.id)}
                        className="w-full flex items-center justify-between text-[11px] font-semibold text-[#315E9B] hover:underline"
                      >
                        <span>{isExpanded ? 'Hide' : 'View'} Product Quantities ({whProducts.length})</span>
                        {isExpanded ? <ChevronUp className="w-3.5 h-3.5" /> : <ChevronDown className="w-3.5 h-3.5" />}
                      </button>
                      {isExpanded && (
                        <div className="mt-2 max-h-40 overflow-y-auto border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9] bg-[#F9F8F4]">
                          {whProducts.map((wp: any) => (
                            <div key={wp.id} className="px-2.5 py-1.5 flex items-center justify-between gap-2">
                              <div className="min-w-0">
                                <p className="font-medium text-[#25251F] truncate">{wp.name}</p>
                                <p className="font-mono text-[10px] text-[#6F6E65]">{wp.sku}</p>
                              </div>
                              <span className="font-semibold text-[#25251F] shrink-0">
                                {parseProductPackaging(wp.quantity, wp.unit, wp.packSize).formattedQuantityUnit}
                              </span>
                            </div>
                          ))}
                        </div>
                      )}
                    </div>
                  )}

                  <div className="flex flex-wrap gap-1.5 pt-2 border-t border-[#E8E5D9]">
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => {
                        setEditingWhId(wh.id);
                        setWhForm({
                          name: wh.name || '',
                          address: wh.address || '',
                          city: wh.city || 'Bengaluru',
                          state: wh.state || 'Karnataka',
                          pincode: wh.pincode || '',
                          contactPerson: wh.contactPerson || '',
                          phone: wh.phone || '',
                          servicePincodesCsv: (wh.servicePincodes || []).join(', '),
                        });
                        setWhModal(true);
                      }}
                    >
                      Edit
                    </Button>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={async () => {
                        await adminApi.updateWarehouse(wh.id, { isActive: !(wh.isActive !== false) });
                        pushToast({ title: 'Warehouse Status Updated' });
                        await loadWarehouses();
                        onWarehouseChanged?.();
                      }}
                    >
                      {wh.isActive !== false ? 'Deactivate' : 'Activate'}
                    </Button>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={async () => {
                        await adminApi.deleteWarehouse(wh.id);
                        pushToast({ title: 'Warehouse Deleted' });
                        await loadWarehouses();
                        onWarehouseChanged?.();
                      }}
                    >
                      Delete
                    </Button>
                  </div>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <Modal
        open={whModal}
        onClose={() => {
          setWhModal(false);
          setEditingWhId(null);
        }}
        title={editingWhId ? 'Edit Warehouse Hub' : 'Add Warehouse Hub'}
      >
        <form onSubmit={submitWarehouse} className="space-y-3 text-xs">
          <input
            required
            placeholder="Warehouse Name (e.g. Electronic City Hub)"
            value={whForm.name}
            onChange={(e) => setWhForm({ ...whForm, name: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            required
            placeholder="Street Address"
            value={whForm.address}
            onChange={(e) => setWhForm({ ...whForm, address: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-2">
            <input
              required
              placeholder="City"
              value={whForm.city}
              onChange={(e) => setWhForm({ ...whForm, city: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              required
              placeholder="State"
              value={whForm.state}
              onChange={(e) => setWhForm({ ...whForm, state: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              required
              placeholder="Pincode"
              value={whForm.pincode}
              onChange={(e) => setWhForm({ ...whForm, pincode: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <input
            placeholder="Serviceable Pincodes (comma-separated)"
            value={whForm.servicePincodesCsv}
            onChange={(e) => setWhForm({ ...whForm, servicePincodesCsv: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setWhModal(false)}>
              Cancel
            </Button>
            <Button type="submit">{editingWhId ? 'Save Warehouse' : 'Create Warehouse'}</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export const MovementLogsSectionPanel: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [movements, setMovements] = useState<any[]>([]);
  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [vendors, setVendors] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  const [search, setSearch] = useState('');
  const [warehouseId, setWarehouseId] = useState('ALL');
  const [vendorId, setVendorId] = useState('ALL');
  const [movementType, setMovementType] = useState('ALL');
  const [referenceNumber, setReferenceNumber] = useState('');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');

  const loadMovements = async () => {
    setLoading(true);
    try {
      const [invRes, vendorList] = await Promise.all([
        adminApi.getInventory('ALL', search, {
          warehouseId,
          vendorId,
          movementType,
          referenceNumber,
          from: fromDate,
          to: toDate,
        }),
        vendors.length > 0 ? Promise.resolve(vendors) : adminApi.getVendors('ALL', ''),
      ]);
      setMovements(invRes?.movements || []);
      setWarehouses(invRes?.warehouses || []);
      if (Array.isArray(vendorList)) setVendors(vendorList);
    } catch (err: any) {
      pushToast({ title: 'Load Failed', message: err.message, variant: 'error' });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadMovements();
  }, [warehouseId, vendorId, movementType, fromDate, toDate]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detail = (evt as CustomEvent).detail || {};
      if (detail.event === 'inventory.updated' || detail.event === 'order.created' || detail.event === 'order.status.updated') {
        void loadMovements();
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [warehouseId, vendorId, movementType, fromDate, toDate, search, referenceNumber]);

  return (
    <div className="space-y-4">
      <Card>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            void loadMovements();
          }}
          className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-2.5 text-xs"
        >
          <div className="relative">
            <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2.5 top-2.5" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Product name or SKU..."
              className="w-full pl-8 pr-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
            />
          </div>
          <input
            value={referenceNumber}
            onChange={(e) => setReferenceNumber(e.target.value)}
            placeholder="Reference ID (Order/Adj)..."
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
          />
          <select
            value={warehouseId}
            onChange={(e) => setWarehouseId(e.target.value)}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="ALL">All Warehouses</option>
            {warehouses.map((w) => (
              <option key={w.id} value={w.id}>
                {w.name}
              </option>
            ))}
          </select>
          <select
            value={vendorId}
            onChange={(e) => setVendorId(e.target.value)}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="ALL">All Vendors</option>
            {vendors.map((v) => (
              <option key={v.id} value={v.id}>
                {v.businessName}
              </option>
            ))}
          </select>
          <select
            value={movementType}
            onChange={(e) => setMovementType(e.target.value)}
            className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="ALL">All Movement Types</option>
            <option value="INWARD">Inward / Added</option>
            <option value="OUTWARD">Outward / Deducted</option>
            <option value="ADJUSTMENT">Adjustment / Reservation</option>
            <option value="RETURN">Return / Release</option>
            <option value="DISPATCH">Dispatch</option>
            <option value="DAMAGED">Damaged</option>
          </select>
          <div className="flex gap-1.5">
            <input
              type="date"
              value={fromDate}
              onChange={(e) => setFromDate(e.target.value)}
              className="w-1/2 px-2 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
              aria-label="From Date"
            />
            <input
              type="date"
              value={toDate}
              onChange={(e) => setToDate(e.target.value)}
              className="w-1/2 px-2 py-2 bg-white border border-[#E8E5D9] rounded-lg text-[11px]"
              aria-label="To Date"
            />
          </div>
          <div className="sm:col-span-2 lg:col-span-6 flex justify-end gap-2">
            <Button
              type="button"
              size="sm"
              variant="outline"
              onClick={() => {
                setSearch('');
                setReferenceNumber('');
                setWarehouseId('ALL');
                setVendorId('ALL');
                setMovementType('ALL');
                setFromDate('');
                setToDate('');
              }}
            >
              Reset
            </Button>
            <Button type="submit" size="sm" variant="primary">
              Apply Movement Filters
            </Button>
          </div>
        </form>
      </Card>

      <Card title="Stock Adjustment & Order Movement Ledger" noPadding>
        {loading && movements.length === 0 ? (
          <div className="p-8 text-center text-xs text-[#6F6E65]">Loading movement logs...</div>
        ) : movements.length === 0 ? (
          <EmptyState
            icon={<History className="w-6 h-6" />}
            title="No movement logs found"
            description="Adjust filters or search criteria to inspect stock movements."
          />
        ) : (
          <div className="overflow-x-auto rounded-b-xl">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                  <th className="py-3 px-4">Product / SKU</th>
                  <th className="py-3 px-3">Movement Type & Reason</th>
                  <th className="py-3 px-3">Warehouse / Vendor</th>
                  <th className="py-3 px-3">Reference</th>
                  <th className="py-3 px-3">Delta (Before → After)</th>
                  <th className="py-3 px-4 text-right">Performed By / Date</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] bg-white">
                {movements.map((m: any) => (
                  <tr key={m.id} className="hover:bg-[#FEFCE8] transition-colors">
                    <td className="py-3 px-4">
                      <p className="font-semibold text-[#25251F]">{m.productName}</p>
                      <p className="font-mono text-[11px] text-[#6F6E65]">{m.sku}</p>
                    </td>
                    <td className="py-3 px-3 max-w-xs">
                      <p className="font-semibold text-[#25251F]">
                        {getMovementTypeLabel(m.type, m.reason)}
                      </p>
                      <p className="text-[#6F6E65] break-words">{m.reason}</p>
                    </td>
                    <td className="py-3 px-3">
                      <p className="font-medium text-[#25251F]">{m.warehouseName || '—'}</p>
                      <p className="text-[11px] text-[#6F6E65]">{m.vendorName || m.vendorId}</p>
                    </td>
                    <td className="py-3 px-3 font-mono text-[11px] text-[#25251F]">
                      {m.referenceNumber || m.id}
                    </td>
                    <td className="py-3 px-3">
                      <Badge variant={m.quantityDelta >= 0 ? 'success' : 'warning'}>
                        {m.quantityDelta >= 0 ? `+${m.quantityDelta}` : m.quantityDelta} units
                      </Badge>
                      <p className="text-[11px] text-[#6F6E65] mt-0.5">
                        {m.quantityBefore} → {m.quantityAfter}
                      </p>
                    </td>
                    <td className="py-3 px-4 text-right">
                      <p className="font-medium text-[#25251F]">{m.performedBy || 'System'}</p>
                      <p className="text-[11px] text-[#6F6E65]">{formatDateTime(m.createdAt)}</p>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
};
