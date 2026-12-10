import React, { useEffect, useState } from 'react';
import { Users, Truck, MapPin, Plus, Navigation } from 'lucide-react';
import { adminApi, formatINR, formatDateTime } from '../services/adminApi';
import {
  PageHeader,
  Card,
  Badge,
  Button,
  Drawer,
  Modal,
  statusBadgeVariant,
  useToastStore,
} from '../components/ui';
import { VehicleAssignmentConfigSection } from '../components/VehicleAssignmentConfigSection';

export const CustomersPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [typeFilter, setTypeFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [customers, setCustomers] = useState<any[]>([]);
  const [stats, setStats] = useState<{
    totalCustomers: number;
    activeCustomers: number;
    inactiveCustomers: number;
  } | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [detail, setDetail] = useState<any>(null);

  const loadCustomers = async (background = false) => {
    if (!background) {
      setLoading(true);
      setError(null);
    }
    try {
      const [list, nextStats] = await Promise.all([
        adminApi.getCustomers(typeFilter, search),
        adminApi.getCustomerStats().catch(() => null),
      ]);
      setCustomers(list || []);
      if (nextStats) {
        setStats(nextStats);
      }
    } catch (err: any) {
      if (!background) {
        setError(err?.message || 'Unable to load registered customers.');
      }
    } finally {
      if (!background) {
        setLoading(false);
      }
    }
  };

  useEffect(() => {
    void loadCustomers(false);
  }, [typeFilter]);

  useEffect(() => {
    const refreshSilently = () => void loadCustomers(true);
    window.addEventListener('buildora:admin:realtime', refreshSilently);
    window.addEventListener('focus', refreshSilently);
    return () => {
      window.removeEventListener('buildora:admin:realtime', refreshSilently);
      window.removeEventListener('focus', refreshSilently);
    };
  }, [typeFilter, search]);

  const openDetail = async (id: string) => {
    const res = await adminApi.getCustomerDetail(id);
    setDetail(res);
  };

  const toggleStatus = async (c: any) => {
    const next = String(c.status || 'ACTIVE').toUpperCase() === 'ACTIVE' ? 'BLOCKED' : 'ACTIVE';
    await adminApi.toggleCustomerStatus(c.id, next);
    pushToast({ title: `Customer ${next}` });
    void loadCustomers(true);
    if (detail?.customer?.id === c.id) openDetail(c.id);
  };

  const totalCount = stats?.totalCustomers ?? customers.length;
  const activeCount =
    stats?.activeCustomers ??
    customers.filter((c) => String(c.status || 'ACTIVE').toUpperCase() === 'ACTIVE').length;
  const inactiveCount = stats?.inactiveCustomers ?? Math.max(0, totalCount - activeCount);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Customer Management"
        description="View B2B contractors, builders & homeowner accounts, order histories & wallet balances."
      />

      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 shadow-card">
          <p className="text-xs font-medium text-[#6F6E65]">Total Registered Customers</p>
          <p className="text-2xl font-bold text-[#25251F] mt-1">{totalCount}</p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 shadow-card">
          <p className="text-xs font-medium text-[#6F6E65]">Active Customers</p>
          <p className="text-2xl font-bold text-[#16845B] mt-1">{activeCount}</p>
        </div>
        <div className="bg-white border border-[#E8E5D9] rounded-xl p-4 shadow-card">
          <p className="text-xs font-medium text-[#6F6E65]">Inactive Customers</p>
          <p className="text-2xl font-bold text-[#25251F] mt-1">{inactiveCount}</p>
        </div>
      </div>

      {error && (
        <div className="bg-white border border-[#DC4444]/35 rounded-xl p-4 flex items-center justify-between gap-3 text-xs text-[#DC4444]">
          <span className="font-medium">{error}</span>
          <Button size="sm" variant="outline" onClick={() => loadCustomers(false)}>
            Retry
          </Button>
        </div>
      )}

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {['ALL', 'CONTRACTOR', 'BUILDER', 'ARCHITECT', 'HOMEOWNER'].map((t) => (
            <button
              key={t}
              onClick={() => setTypeFilter(t)}
              className={`px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors ${
                typeFilter === t
                  ? 'bg-[#EFD30B] text-[#1A1A19] font-semibold border-[#EFD30B] shadow-sm'
                  : 'bg-white text-[#25251F] border-[#E8E5D9] hover:bg-[#F2F0E8]'
              }`}
            >
              {t}
            </button>
          ))}
        </div>
        <div className="flex gap-2 w-full sm:w-auto">
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search name, phone, email..."
            className="flex-1 min-w-0 px-3 py-1.5 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#EFD30B]"
          />
          <Button size="sm" variant="secondary" onClick={() => loadCustomers(false)}>
            Search
          </Button>
        </div>
      </div>

      <Card noPadding>
        <div className="overflow-x-auto rounded-xl">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                <th className="py-3 px-4">Customer</th>
                <th className="py-3 px-3">Segment & City</th>
                <th className="py-3 px-3">Orders / Spend</th>
                <th className="py-3 px-3">Wallet</th>
                <th className="py-3 px-3">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E8E5D9] text-xs bg-white">
              {loading && customers.length === 0 ? (
                <tr>
                  <td colSpan={6} className="py-8 px-4 text-center text-[#6F6E65]">
                    Loading registered customers...
                  </td>
                </tr>
              ) : customers.length === 0 ? (
                <tr>
                  <td colSpan={6} className="py-8 px-4 text-center text-[#6F6E65]">
                    No registered customers found matching your filter.
                  </td>
                </tr>
              ) : (
                customers.map((c) => (
                <tr key={c.id} className="hover:bg-[#FEFCE8] transition-colors">
                  <td className="py-3 px-4">
                    <p className="font-semibold text-[#25251F]">{c.name}</p>
                    <p className="text-[#6F6E65]">
                      {c.email} • {c.phone}
                    </p>
                  </td>
                  <td className="py-3 px-3">
                    <Badge variant="info">{c.customerType}</Badge>
                    <p className="text-[#6F6E65] mt-0.5">
                      {c.city} - {c.pincode}
                    </p>
                  </td>
                  <td className="py-3 px-3">
                    <p className="font-semibold text-[#25251F]">{c.totalOrders} orders</p>
                    <p className="text-[#6F6E65]">{formatINR(c.totalSpent)}</p>
                  </td>
                  <td className="py-3 px-3 font-semibold text-[#16845B]">
                    {formatINR(c.walletBalance)}
                  </td>
                  <td className="py-3 px-3">
                    <Badge variant={statusBadgeVariant(c.status)}>{c.status}</Badge>
                  </td>
                  <td className="py-3 px-4 text-right space-x-1.5">
                    <Button size="sm" variant="outline" onClick={() => openDetail(c.id)}>
                      Profile
                    </Button>
                    <Button
                      size="sm"
                      variant={c.status === 'ACTIVE' ? 'danger' : 'success'}
                      onClick={() => toggleStatus(c)}
                    >
                      {c.status === 'ACTIVE' ? 'Block' : 'Activate'}
                    </Button>
                  </td>
                </tr>
              ))
              )}
            </tbody>
          </table>
        </div>
      </Card>

      <Drawer
        open={Boolean(detail)}
        onClose={() => setDetail(null)}
        title={detail?.customer?.name || 'Customer Detail'}
        subtitle={`${detail?.customer?.customerType || ''} • GSTIN: ${detail?.customer?.gstin || 'Unregistered'}`}
      >
        {detail && (
          <div className="space-y-5 text-xs">
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div className="p-3 border border-[#E8E5D9] bg-[#F2F0E8] rounded-lg">
                <p className="text-[#6F6E65]">Lifetime Spend</p>
                <p className="text-base font-bold text-[#25251F]">
                  {formatINR(detail.customer.totalSpent)}
                </p>
              </div>
              <div className="p-3 border border-[#E8E5D9] bg-white rounded-lg">
                <p className="text-[#6F6E65]">Wallet Balance</p>
                <p className="text-base font-bold text-[#16845B]">
                  {formatINR(detail.customer.walletBalance)}
                </p>
              </div>
              <div className="p-3 border border-[#E8E5D9] bg-white rounded-lg">
                <p className="text-[#6F6E65]">Orders</p>
                <p className="text-base font-bold text-[#25251F]">{detail.customer.totalOrders}</p>
              </div>
            </div>

            <div>
              <h4 className="font-semibold text-sm text-[#25251F] mb-2">Recent Activity</h4>
              <ul className="space-y-1.5 list-disc pl-5 text-[#6F6E65]">
                {(detail.customer.recentActivity || []).map((act: string, i: number) => (
                  <li key={i}>{act}</li>
                ))}
              </ul>
            </div>

            <div>
              <h4 className="font-semibold text-sm text-[#25251F] mb-2">Order History</h4>
              <div className="divide-y divide-[#E8E5D9] border border-[#E8E5D9] rounded-lg bg-white">
                {(detail.orders || []).length === 0 ? (
                  <p className="p-3 text-[#6F6E65]">No matched recent orders.</p>
                ) : (
                  detail.orders.map((o: any) => (
                    <div key={o.id} className="p-3 flex justify-between">
                      <span className="font-medium text-[#25251F]">{o.orderNumber || o.id}</span>
                      <span className="font-semibold text-[#25251F]">{formatINR(o.totalAmount)}</span>
                    </div>
                  ))
                )}
              </div>
            </div>
          </div>
        )}
      </Drawer>
    </div>
  );
};

export const DeliveryLogisticsPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [data, setData] = useState<any>({
    partners: [],
    dispatches: [],
    readyForDispatchOrders: [],
    pincodes: [],
  });
  const [assignModal, setAssignModal] = useState<any>(null);
  const [assignForm, setAssignForm] = useState({
    partnerId: '',
    vehicleType: 'Tata Ace',
    vehicleNumber: 'KA-05-BLD-6060',
    driverName: 'Ramesh Kumar',
    driverPhone: '+91 98450 88776',
    dispatchHub: '',
    reassignReason: '',
  });
  const [otpDeliverDispatch, setOtpDeliverDispatch] = useState<any>(null);
  const [otpDeliverForm, setOtpDeliverForm] = useState({ otp: '', recipientName: '', notes: '' });
  const [partnerModal, setPartnerModal] = useState(false);
  const [editingPartnerId, setEditingPartnerId] = useState<string | null>(null);
  const [partnerForm, setPartnerForm] = useState({
    name: '',
    phone: '',
    contactPerson: '',
    baseCharge: 199,
  });
  const [pinModal, setPinModal] = useState(false);
  const [pinForm, setPinForm] = useState({
    pincode: '',
    locality: '',
    city: 'Bengaluru',
    assignedWarehouse: 'Primary Warehouse Hub',
    etaMinutes: 60,
    expressAvailable: true,
    isActive: true,
  });

  const openAssignModal = (order: any) => {
    setAssignModal(order);
    setAssignForm((prev) => ({
      ...prev,
      dispatchHub:
        order?.dispatchHub ||
        order?.pickupWarehouseName ||
        order?.pickupAddress ||
        '',
    }));
  };

  const loadData = async () => {
    const res = await adminApi.getDeliveryOverview();
    setData(res || { partners: [], dispatches: [], readyForDispatchOrders: [], pincodes: [] });
    if (res?.partners?.[0]?.id && !assignForm.partnerId) {
      setAssignForm((f) => ({ ...f, partnerId: res.partners[0].id }));
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const submitAssign = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!assignModal) return;
    try {
      await adminApi.assignDelivery({
        orderId: assignModal.id,
        ...assignForm,
      });
      pushToast({ title: 'Delivery Dispatched', message: `Partner assigned for ${assignModal.orderNumber || assignModal.id}.` });
      setAssignModal(null);
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Dispatch Failed', message: err.message, variant: 'error' });
    }
  };

  return (
    <div className="space-y-5">
      <PageHeader
        title="Delivery, Dispatch & Logistics"
        description="Manage fleet partners, dispatch ready orders, track live fulfillment & inspect serviceable zones."
        actions={
          <Button size="sm" variant="accent" onClick={() => setPartnerModal(true)}>
            <Plus className="w-4 h-4" /> Add Fleet Partner
          </Button>
        }
      />

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Dispatch Queue */}
        <Card
          title="Orders Ready for Dispatch"
          subtitle={`${(data.readyForDispatchOrders || []).length} awaiting fleet assignment`}
        >
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(data.readyForDispatchOrders || []).length === 0 ? (
              <p className="py-6 text-center text-[#6F6E65]">All confirmed orders have been dispatched.</p>
            ) : (
              data.readyForDispatchOrders.map((o: any) => (
                <div key={o.id} className="py-3 flex flex-wrap items-center justify-between gap-2">
                  <div className="min-w-0 flex-1">
                    <p className="font-semibold text-[#315E9B]">{o.orderNumber || o.id}</p>
                    <p className="text-[#6F6E65] break-words">{o.customerName} • {o.deliveryAddress}</p>
                    {(o.pickupWarehouseName || o.pickupAddress) && (
                      <p className="text-[11px] text-[#25251F] mt-0.5 break-words">
                        Pickup: <strong>{o.pickupWarehouseName || 'Vendor Pickup'}</strong>
                        {o.pickupAddress ? ` — ${o.pickupAddress}` : ''}
                      </p>
                    )}
                  </div>
                  <Button size="sm" variant="dark" onClick={() => openAssignModal(o)}>
                    <Navigation className="w-3.5 h-3.5" /> Assign Fleet
                  </Button>
                </div>
              ))
            )}
          </div>
        </Card>

        {/* Active Dispatch Tracking */}
        <Card title="Live Dispatch Tracking" subtitle={`${(data.dispatches || []).length} active shipments`}>
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(data.dispatches || []).length === 0 ? (
              <p className="py-6 text-center text-[#6F6E65]">Assign an order from the left panel to begin live tracking.</p>
            ) : (
              data.dispatches.map((d: any) => (
                <div key={d.orderId} className="py-3 flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <p className="font-semibold text-[#25251F]">
                      {d.partnerName} ({d.vehicleNumber})
                    </p>
                    <p className="text-[#6F6E65]">
                      Driver: {d.driverName} • Assigned {formatDateTime(d.assignedAt)}
                    </p>
                  </div>
                  <div className="flex flex-wrap items-center gap-1.5">
                    <Badge variant={statusBadgeVariant(d.status)}>{d.status}</Badge>
                    {d.status !== 'DELIVERED' && (
                      <>
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={async () => {
                            await adminApi.updateDeliveryStatus(d.orderId, {
                              status: 'OUT_FOR_DELIVERY',
                              location: 'Site Corridor En Route',
                            });
                            pushToast({ title: 'Out For Delivery', message: 'Customer notified with site handover OTP.' });
                            loadData();
                          }}
                        >
                          Out for Delivery
                        </Button>
                        <Button
                          size="sm"
                          variant="success"
                          onClick={() => {
                            setOtpDeliverDispatch(d);
                            setOtpDeliverForm({ otp: '', recipientName: 'Site Receiver', notes: '' });
                          }}
                        >
                          Confirm OTP Delivery
                        </Button>
                      </>
                    )}
                  </div>
                </div>
              ))
            )}
          </div>
        </Card>
      </div>

      {/* Fleet Partners & Serviceable Zones */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <Card title="Delivery Partners & SLAs">
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(data.partners || []).map((p: any) => (
              <div key={p.id} className="py-3 flex flex-wrap justify-between items-center gap-2">
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-[#25251F]">{p.name}</p>
                  <p className="text-[#6F6E65] break-words">
                    {p.contactPerson} • {p.phone} • Base {formatINR(p.baseCharge)}
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-2 shrink-0">
                  <div className="text-right">
                    <Badge variant="success">{p.onTimeRate}% On-Time</Badge>
                    <p className="text-[#6F6E65] mt-0.5">{p.completedDeliveries} deliveries</p>
                  </div>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      setEditingPartnerId(p.id);
                      setPartnerForm({
                        name: p.name || '',
                        phone: p.phone || '',
                        contactPerson: p.contactPerson || '',
                        baseCharge: p.baseCharge ?? 199,
                      });
                      setPartnerModal(true);
                    }}
                  >
                    Edit
                  </Button>
                </div>
              </div>
            ))}
          </div>
        </Card>

        <Card
          title="Serviceable Pincodes & Delivery Zones"
          action={
            <Button
              size="sm"
              variant="outline"
              onClick={() => {
                setPinForm({ pincode: '', locality: '', city: 'Bengaluru', assignedWarehouse: 'Primary Warehouse Hub', etaMinutes: 60, expressAvailable: true, isActive: true });
                setPinModal(true);
              }}
            >
              <Plus className="w-3.5 h-3.5" /> Add Pincode Zone
            </Button>
          }
        >
          <div className="flex flex-wrap gap-2">
            {(Array.isArray(data.pincodes) ? data.pincodes : []).map((pin: any, idx: number) => {
              const code = typeof pin === 'string' ? pin : pin.pincode || pin.code || '';
              return (
                <div
                  key={code || idx}
                  className="px-3 py-2 border border-[#E8E5D9] rounded-lg text-xs flex flex-wrap items-center gap-2 bg-[#F2F0E8] max-w-full"
                >
                  <MapPin className="w-3.5 h-3.5 text-[#25251F]" />
                  <span className="font-mono font-semibold text-[#25251F]">{code}</span>
                  {(pin?.locality || pin?.area || pin?.zoneName) && (
                    <span className="text-[#6F6E65]">
                      {pin.locality || pin.area || pin.zoneName} ({pin.etaMinutes || 60}m)
                    </span>
                  )}
                  <button
                    type="button"
                    className="text-[11px] text-[#315E9B] hover:underline ml-1"
                    onClick={() => {
                      setPinForm({
                        pincode: code,
                        locality: pin.locality || pin.area || '',
                        city: pin.city || 'Bengaluru',
                        assignedWarehouse: pin.assignedWarehouse || pin.warehouse || 'Primary Warehouse Hub',
                        etaMinutes: Number(pin.etaMinutes || 60),
                        expressAvailable: pin.expressAvailable !== false,
                        isActive: pin.isActive !== false,
                      });
                      setPinModal(true);
                    }}
                  >
                    Edit
                  </button>
                  <button
                    type="button"
                    className="text-[11px] text-[#DC4444] hover:underline"
                    onClick={async () => {
                      await adminApi.deletePincodeZone(code);
                      pushToast({ title: `Removed pincode ${code}` });
                      loadData();
                    }}
                  >
                    Del
                  </button>
                </div>
              );
            })}
          </div>
        </Card>
      </div>

      <Modal open={Boolean(assignModal)} onClose={() => setAssignModal(null)} title="Assign Fleet & Vehicle Capacity">
        <form onSubmit={submitAssign} className="space-y-3 text-xs">
          <div className="p-2.5 rounded-lg bg-[#F2F0E8] border border-[#E8E5D9] text-[#25251F] space-y-1">
            <div>
              Order: <strong>{assignModal?.orderNumber || assignModal?.id}</strong>
              {assignModal?.packingDetails?.totalWeightKg
                ? ` • Verified Load Weight: ${assignModal.packingDetails.totalWeightKg} kg`
                : ''}
            </div>
            {(assignModal?.pickupWarehouseName || assignModal?.pickupAddress) && (
              <div className="text-[11px] text-[#6F6E65]">
                Vendor Pickup: <strong className="text-[#25251F]">{assignModal.pickupWarehouseName || 'Registered Location'}</strong>
                {assignModal.pickupAddress ? ` (${assignModal.pickupAddress})` : ''}
              </div>
            )}
          </div>
          <select
            required
            value={assignForm.partnerId}
            onChange={(e) => setAssignForm({ ...assignForm, partnerId: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            {(data.partners || []).map((p: any) => (
              <option key={p.id} value={p.id}>
                {p.name} ({p.code})
              </option>
            ))}
          </select>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <select
              value={assignForm.vehicleType}
              onChange={(e) => setAssignForm({ ...assignForm, vehicleType: e.target.value })}
              className="w-full min-w-0 px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="2-Wheeler Express">2-Wheeler Express (max 25 kg)</option>
              <option value="Mini Truck">Mini Truck (max 800 kg)</option>
              <option value="Tata Ace">Tata Ace (max 1,000 kg)</option>
              <option value="Pickup Vehicle">Pickup Vehicle (max 1,500 kg)</option>
              <option value="Light Commercial Vehicle">LCV (max 3,500 kg)</option>
              <option value="Heavy Goods Vehicle">Heavy Truck (max 12,000 kg)</option>
            </select>
            <input
              required
              placeholder="Vehicle Number"
              value={assignForm.vehicleNumber}
              onChange={(e) => setAssignForm({ ...assignForm, vehicleNumber: e.target.value })}
              className="w-full min-w-0 px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
            />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <input
              required
              placeholder="Driver Name"
              value={assignForm.driverName}
              onChange={(e) => setAssignForm({ ...assignForm, driverName: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              required
              placeholder="Driver Phone"
              value={assignForm.driverPhone}
              onChange={(e) => setAssignForm({ ...assignForm, driverPhone: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <input
            placeholder="Dispatch Hub"
            value={assignForm.dispatchHub}
            onChange={(e) => setAssignForm({ ...assignForm, dispatchHub: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            placeholder="Reassignment Reason (mandatory if changing existing driver)"
            value={assignForm.reassignReason}
            onChange={(e) => setAssignForm({ ...assignForm, reassignReason: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setAssignModal(null)}>
              Cancel
            </Button>
            <Button type="submit" variant="primary">
              Confirm Dispatch Assignment
            </Button>
          </div>
        </form>
      </Modal>

      <Modal
        open={partnerModal}
        onClose={() => {
          setPartnerModal(false);
          setEditingPartnerId(null);
        }}
        title={editingPartnerId ? 'Edit Delivery Partner' : 'Register Delivery Partner'}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (editingPartnerId) {
              await adminApi.updateDeliveryPartner(editingPartnerId, partnerForm);
              pushToast({ title: 'Delivery Partner Updated' });
            } else {
              await adminApi.createDeliveryPartner(partnerForm);
              pushToast({ title: 'Delivery Partner Added' });
            }
            setPartnerModal(false);
            setEditingPartnerId(null);
            loadData();
          }}
          className="space-y-3 text-xs"
        >
          <input
            required
            placeholder="Partner Name"
            value={partnerForm.name}
            onChange={(e) => setPartnerForm({ ...partnerForm, name: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            required
            placeholder="Contact Person"
            value={partnerForm.contactPerson}
            onChange={(e) => setPartnerForm({ ...partnerForm, contactPerson: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            required
            placeholder="Contact Phone"
            value={partnerForm.phone}
            onChange={(e) => setPartnerForm({ ...partnerForm, phone: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            type="number"
            placeholder="Base Delivery Fee (₹)"
            value={partnerForm.baseCharge}
            onChange={(e) => setPartnerForm({ ...partnerForm, baseCharge: Number(e.target.value) })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setPartnerModal(false)}>
              Cancel
            </Button>
            <Button type="submit">{editingPartnerId ? 'Save Changes' : 'Add Partner'}</Button>
          </div>
        </form>
      </Modal>

      <Modal open={pinModal} onClose={() => setPinModal(false)} title="Configure Serviceable Pincode Zone">
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            await adminApi.upsertPincodeZone(pinForm);
            pushToast({ title: `Pincode ${pinForm.pincode} Saved`, message: 'Customer Web serviceability synced.' });
            setPinModal(false);
            loadData();
          }}
          className="space-y-3 text-xs"
        >
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <input
              required
              pattern="[1-9][0-9]{5}"
              placeholder="6-digit Pincode *"
              value={pinForm.pincode}
              onChange={(e) => setPinForm({ ...pinForm, pincode: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
            />
            <input
              required
              placeholder="Locality / Hub Name *"
              value={pinForm.locality}
              onChange={(e) => setPinForm({ ...pinForm, locality: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <input
              placeholder="City"
              value={pinForm.city}
              onChange={(e) => setPinForm({ ...pinForm, city: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
            <input
              type="number"
              min={15}
              placeholder="ETA Minutes (e.g. 60)"
              value={pinForm.etaMinutes}
              onChange={(e) => setPinForm({ ...pinForm, etaMinutes: Number(e.target.value) })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <input
            placeholder="Assigned Warehouse Hub"
            value={pinForm.assignedWarehouse}
            onChange={(e) => setPinForm({ ...pinForm, assignedWarehouse: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex flex-wrap gap-3 sm:gap-4">
            <label className="flex items-center gap-1.5">
              <input
                type="checkbox"
                checked={pinForm.expressAvailable}
                onChange={(e) => setPinForm({ ...pinForm, expressAvailable: e.target.checked })}
              />
              <span>60-Min Express Enabled</span>
            </label>
            <label className="flex items-center gap-1.5">
              <input
                type="checkbox"
                checked={pinForm.isActive}
                onChange={(e) => setPinForm({ ...pinForm, isActive: e.target.checked })}
              />
              <span>Active Zone</span>
            </label>
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setPinModal(false)}>
              Cancel
            </Button>
            <Button type="submit">Save Pincode Zone</Button>
          </div>
        </form>
      </Modal>

      <Modal
        open={Boolean(otpDeliverDispatch)}
        onClose={() => setOtpDeliverDispatch(null)}
        title={`Confirm Site Delivery OTP • ${otpDeliverDispatch?.orderId || ''}`}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (!otpDeliverDispatch) return;
            try {
              await adminApi.confirmSiteDelivery(otpDeliverDispatch.orderId, {
                ...otpDeliverForm,
                markCompleted: true,
              });
              pushToast({ title: 'Delivered & Verified', message: 'OTP confirmed and GST Tax Invoice finalized.' });
              setOtpDeliverDispatch(null);
              loadData();
            } catch (err: any) {
              pushToast({ title: 'OTP Verification Failed', message: err.message, variant: 'error' });
            }
          }}
          className="space-y-3 text-xs"
        >
          <input
            required
            placeholder="4-Digit Site Delivery OTP *"
            value={otpDeliverForm.otp}
            onChange={(e) => setOtpDeliverForm({ ...otpDeliverForm, otp: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono tracking-widest"
          />
          <input
            required
            placeholder="Recipient / Site Engineer Name *"
            value={otpDeliverForm.recipientName}
            onChange={(e) => setOtpDeliverForm({ ...otpDeliverForm, recipientName: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            placeholder="Delivery Proof Notes (optional)"
            value={otpDeliverForm.notes}
            onChange={(e) => setOtpDeliverForm({ ...otpDeliverForm, notes: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setOtpDeliverDispatch(null)}>
              Cancel
            </Button>
            <Button type="submit" variant="success">
              Verify OTP & Complete Delivery
            </Button>
          </div>
        </form>
      </Modal>

      <VehicleAssignmentConfigSection onAssigned={loadData} />
    </div>
  );
};
