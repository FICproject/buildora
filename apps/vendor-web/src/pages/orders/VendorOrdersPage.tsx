import React, { useEffect, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import {
  AlertCircle,
  CheckCircle2,
  Eye,
  FilterX,
  MapPin,
  Package,
  RefreshCw,
  Search,
} from 'lucide-react';
import { useVendorOrderStore } from '../../store/useVendorOrderStore';
import { vendorApi } from '../../services/vendorApi';
import { toast } from '../../store/useToastStore';
import { PageHeader } from '../../components/common/PageHeader';
import { Button } from '../../components/common/Button';
import { Badge } from '../../components/common/Badge';
import { Card } from '../../components/common/Card';
import { Modal } from '../../components/common/Modal';
import {
  OrderDetailsDrawer,
  formatOrderStatusLabel,
  getOrderStatusBadgeVariant,
  getPaymentBadgeVariant,
} from './OrderDetailsDrawer';

const ORDER_TABS = [
  { id: 'ALL', label: 'All Orders' },
  { id: 'NEW', label: 'New Orders' },
  { id: 'ACCEPTED', label: 'Accepted' },
  { id: 'PREPARING', label: 'Preparing' },
  { id: 'READY_FOR_PICKUP', label: 'Ready for Pickup' },
  { id: 'PICKED_UP', label: 'Picked Up' },
  { id: 'OUT_FOR_DELIVERY', label: 'Out for Delivery' },
  { id: 'DELIVERED', label: 'Delivered' },
  { id: 'REJECTED_CANCELLED', label: 'Rejected / Cancelled' },
];

export const VendorOrdersPage: React.FC = () => {
  const [searchParams] = useSearchParams();
  const orderQueryParam = searchParams.get('order') || '';
  const {
    orders,
    summaryCounts,
    total,
    page,
    totalPages,
    filters,
    isLoading,
    error,
    fetchOrders,
    setFilters,
    resetFilters,
    fetchOrderById,
    acceptOrder,
    rejectOrder,
    startPreparing,
    markReadyForPickup,
  } = useVendorOrderStore();

  const [searchInput, setSearchInput] = useState(orderQueryParam || filters.search || '');
  const [selectedOrder, setSelectedOrder] = useState<any | null>(null);
  const [isLoadingDetail, setIsLoadingDetail] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);

  // Reject Confirmation Modal
  const [rejectTarget, setRejectTarget] = useState<any | null>(null);
  const [rejectReason, setRejectReason] = useState('');

  // Ready for Pickup Confirmation Modal
  const [readyTarget, setReadyTarget] = useState<any | null>(null);
  const [pickupWarehouseId, setPickupWarehouseId] = useState('');
  const [confirmItemsPrepared, setConfirmItemsPrepared] = useState(false);
  const [confirmQuantitiesVerified, setConfirmQuantitiesVerified] = useState(false);
  const [pickupNotes, setPickupNotes] = useState('');

  useEffect(() => {
    if (orderQueryParam && orderQueryParam !== filters.search) {
      setSearchInput(orderQueryParam);
      void setFilters({ search: orderQueryParam });
      return;
    }
    void fetchOrders();
  }, [fetchOrders, orderQueryParam]);

  // Debounce backend search
  useEffect(() => {
    const timer = setTimeout(() => {
      if (searchInput !== filters.search) {
        void setFilters({ search: searchInput });
      }
    }, 300);
    return () => clearTimeout(timer);
  }, [searchInput, filters.search, setFilters]);

  const summaryCards = [
    { label: 'Total Orders', value: summaryCounts.totalOrders, tab: 'ALL' },
    { label: 'New Orders', value: summaryCounts.newOrders, tab: 'NEW' },
    { label: 'Accepted', value: summaryCounts.accepted, tab: 'ACCEPTED' },
    { label: 'Preparing', value: summaryCounts.preparing, tab: 'PREPARING' },
    { label: 'Ready for Pickup', value: summaryCounts.readyForPickup, tab: 'READY_FOR_PICKUP' },
    { label: 'Picked Up', value: summaryCounts.pickedUp, tab: 'PICKED_UP' },
    { label: 'Delivered', value: summaryCounts.delivered, tab: 'DELIVERED' },
    { label: 'Rejected / Cancelled', value: summaryCounts.rejectedCancelled, tab: 'REJECTED_CANCELLED' },
  ];

  const handleResetFilters = async () => {
    setSearchInput('');
    await resetFilters();
  };

  const openOrderDetail = async (order: any) => {
    setSelectedOrder(order);
    setIsLoadingDetail(true);
    try {
      const fresh = await fetchOrderById(order.id);
      setSelectedOrder(fresh);
    } catch {
      // Keep list record visible if detail refresh fails transiently
    } finally {
      setIsLoadingDetail(false);
    }
  };

  const refreshSelected = async (id: string) => {
    try {
      const fresh = await fetchOrderById(id);
      setSelectedOrder(fresh);
    } catch {
      const inStore = useVendorOrderStore.getState().orders.find((o) => o.id === id);
      if (inStore) setSelectedOrder(inStore);
    }
  };

  const handleAccept = async (order: any) => {
    setBusyId(order.id);
    try {
      await acceptOrder(order.id);
      toast.success(`Order #${order.orderNumber} accepted and stock confirmed.`);
      await refreshSelected(order.id);
    } catch (err: any) {
      toast.error(err?.message || 'Unable to accept order.');
    } finally {
      setBusyId(null);
    }
  };

  const handleOpenReject = (order: any) => {
    setRejectTarget(order);
    setRejectReason('');
  };

  const submitReject = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!rejectTarget) return;
    if (rejectReason.trim().length < 3) {
      toast.error('Please enter a valid rejection reason.');
      return;
    }
    setBusyId(rejectTarget.id);
    const id = rejectTarget.id;
    try {
      await rejectOrder(id, rejectReason.trim());
      toast.success(`Order #${rejectTarget.orderNumber} rejected and stock released.`);
      setRejectTarget(null);
      setRejectReason('');
      if (selectedOrder?.id === id) await refreshSelected(id);
    } catch (err: any) {
      toast.error(err?.message || 'Failed to reject order.');
    } finally {
      setBusyId(null);
    }
  };

  const handleStartPreparing = async (order: any) => {
    setBusyId(order.id);
    try {
      await startPreparing(order.id);
      toast.success(`Order #${order.orderNumber} moved to Preparing.`);
      await refreshSelected(order.id);
    } catch (err: any) {
      toast.error(err?.message || 'Failed to start preparing order.');
    } finally {
      setBusyId(null);
    }
  };

  const handleOpenReadyForPickup = (order: any) => {
    setReadyTarget(order);
    setConfirmItemsPrepared(false);
    setConfirmQuantitiesVerified(false);
    setPickupNotes('');
    const activeWhs = order?.pickupLocation?.activeWarehouses || [];
    const eligibleIds: string[] = order?.pickupLocation?.eligibleWarehouseIds || [];
    const preferred =
      order.pickupWarehouseId ||
      eligibleIds[0] ||
      activeWhs.find((w: any) => w.isPrimary)?.id ||
      activeWhs[0]?.id ||
      '';
    setPickupWarehouseId(preferred);
  };

  const submitReadyForPickup = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!readyTarget) return;
    if (!confirmItemsPrepared || !confirmQuantitiesVerified) {
      toast.error('Please confirm items and quantities before marking Ready for Pickup.');
      return;
    }
    const id = readyTarget.id;
    setBusyId(id);
    try {
      await markReadyForPickup(id, {
        warehouseId: pickupWarehouseId || undefined,
        confirmItemsPrepared,
        confirmQuantitiesVerified,
        notes: pickupNotes.trim() || undefined,
      });
      toast.success(`Order #${readyTarget.orderNumber} marked Ready for Pickup.`);
      setReadyTarget(null);
      if (selectedOrder?.id === id) await refreshSelected(id);
    } catch (err: any) {
      toast.error(err?.message || 'Unable to mark order Ready for Pickup.');
    } finally {
      setBusyId(null);
    }
  };

  const handleDownloadPdf = async (order: any) => {
    const inv = order?.invoice;
    if (!inv) {
      toast.error('GST Tax Invoice is not generated yet for this order.');
      return;
    }
    try {
      await vendorApi.downloadInvoicePdf(inv.id, `${inv.invoiceNumber}.pdf`);
      toast.success(`Downloaded ${inv.invoiceNumber}.pdf`);
    } catch (err: any) {
      toast.error(err?.message || 'Failed to download GST Tax Invoice.');
    }
  };

  const readyActiveWarehouses: any[] = readyTarget?.pickupLocation?.activeWarehouses || [];
  const readyEligibleIds: string[] = readyTarget?.pickupLocation?.eligibleWarehouseIds || [];

  return (
    <div className="space-y-6">
      <PageHeader
        title="Orders"
        description="Manage customer orders, prepare products, and hand over orders for delivery."
        actions={
          <Button variant="outline" size="sm" onClick={() => fetchOrders()} isLoading={isLoading}>
            <RefreshCw className="w-4 h-4 mr-1.5" /> Refresh Orders
          </Button>
        }
      />

      {/* 8 Summary Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-4 xl:grid-cols-8 gap-2.5">
        {summaryCards.map((card) => {
          const isActive = filters.status === card.tab;
          return (
            <button
              key={card.tab}
              type="button"
              onClick={() => void setFilters({ status: card.tab })}
              className={`text-left p-3.5 rounded-xl border transition-all cursor-pointer ${
                isActive
                  ? 'bg-[#943D24]/5 border-[#943D24] ring-1 ring-[#943D24]/30 shadow-sm'
                  : 'bg-white border-[#E7E5E4] hover:border-[#943D24]/50'
              }`}
            >
              <p className="text-[11px] font-medium text-[#78716C] truncate">{card.label}</p>
              <p className="text-xl font-bold text-[#292524] mt-1">{card.value}</p>
            </button>
          );
        })}
      </div>

      {/* Status Tabs */}
      <div className="flex flex-wrap gap-1.5 border-b border-[#E7E5E4] pb-3">
        {ORDER_TABS.map((tab) => {
          const isActive = filters.status === tab.id;
          return (
            <button
              key={tab.id}
              type="button"
              onClick={() => void setFilters({ status: tab.id })}
              className={`px-3 py-1.5 rounded-lg text-xs font-semibold border transition cursor-pointer ${
                isActive
                  ? 'bg-[#943D24] text-white border-[#943D24]'
                  : 'bg-white text-[#57534E] border-[#E7E5E4] hover:bg-[#FAF7F4]'
              }`}
            >
              {tab.label}
            </button>
          );
        })}
      </div>

      {/* Search + Filters */}
      <Card>
        <div className="p-4 flex flex-wrap items-center gap-2.5">
          <div className="relative w-full lg:flex-1 lg:min-w-[220px]">
            <Search className="w-4 h-4 text-[#A8A29E] absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Search order number, customer, product, SKU..."
              className="w-full h-[36px] pl-9 pr-3 text-xs bg-white border border-[#E7E5E4] rounded-lg focus:outline-none focus:border-[#943D24]"
            />
          </div>

          <div className="w-full lg:w-auto flex flex-wrap items-center gap-2">
            <select
              value={filters.status}
              onChange={(e) => void setFilters({ status: e.target.value })}
              aria-label="Filter by Order Status"
              className="h-[36px] px-2.5 text-xs bg-white border border-[#E7E5E4] rounded-lg text-[#292524] min-w-0 flex-1 sm:flex-none"
            >
              {ORDER_TABS.map((t) => (
                <option key={t.id} value={t.id}>
                  Status: {t.label}
                </option>
              ))}
            </select>

            <input
              type="date"
              value={filters.date}
              onChange={(e) => void setFilters({ date: e.target.value })}
              aria-label="Filter by Order Date"
              className="h-[36px] px-2.5 text-xs bg-white border border-[#E7E5E4] rounded-lg text-[#292524] min-w-0 flex-1 sm:flex-none"
            />

            <select
              value={filters.paymentStatus}
              onChange={(e) => void setFilters({ paymentStatus: e.target.value })}
              aria-label="Filter by Payment Status"
              className="h-[36px] px-2.5 text-xs bg-white border border-[#E7E5E4] rounded-lg text-[#292524] min-w-0 flex-1 sm:flex-none"
            >
              <option value="ALL">Payment: All</option>
              <option value="PAID">Paid</option>
              <option value="PENDING">Pending</option>
              <option value="FAILED">Failed</option>
              <option value="CANCELLED">Cancelled</option>
              <option value="REFUNDED">Refunded</option>
            </select>

            <select
              value={filters.paymentMethod}
              onChange={(e) => void setFilters({ paymentMethod: e.target.value })}
              aria-label="Filter by Payment Method"
              className="h-[36px] px-2.5 text-xs bg-white border border-[#E7E5E4] rounded-lg text-[#292524] min-w-0 flex-1 sm:flex-none"
            >
              <option value="ALL">Method: All</option>
              <option value="COD">COD</option>
              <option value="RAZORPAY">Razorpay / Online</option>
              <option value="UPI">UPI</option>
              <option value="CARD">Card</option>
              <option value="NETBANKING">NetBanking</option>
            </select>

            <Button
              size="sm"
              variant="outline"
              onClick={() => void handleResetFilters()}
              className="h-[36px] shrink-0 whitespace-nowrap"
            >
              <FilterX className="w-3.5 h-3.5 mr-1" /> Reset Filters
            </Button>
          </div>
        </div>
      </Card>

      {/* Error State */}
      {error && (
        <div className="p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <AlertCircle className="w-4 h-4 text-rose-600 shrink-0" />
            <span>{error}</span>
          </div>
          <Button size="sm" variant="outline" onClick={() => void fetchOrders()}>
            Retry
          </Button>
        </div>
      )}

      {/* Order List Table (8 Required Columns) */}
      <Card>
        {isLoading && orders.length === 0 ? (
          <div className="p-8 space-y-3">
            {[1, 2, 3, 4].map((row) => (
              <div key={row} className="h-12 rounded-lg bg-[#F5F5F4] animate-pulse" />
            ))}
          </div>
        ) : orders.length === 0 ? (
          <div className="py-14 text-center text-sm text-[#78716C] px-4">
            <Package className="w-10 h-10 text-[#D6D3D1] mx-auto mb-2.5" />
            <p className="font-semibold text-[#292524]">No customer orders match the selected filters.</p>
            <p className="text-xs mt-1">Try resetting filters or refreshing the list.</p>
            {(filters.status !== 'ALL' ||
              filters.search ||
              filters.paymentStatus !== 'ALL' ||
              filters.paymentMethod !== 'ALL' ||
              filters.date) && (
              <div className="mt-3">
                <Button size="sm" variant="outline" onClick={() => void handleResetFilters()}>
                  Reset Filters
                </Button>
              </div>
            )}
          </div>
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[920px] text-left border-collapse text-xs">
                <thead>
                  <tr className="border-b border-[#E7E5E4] text-[#78716C] bg-[#FAF9F7]">
                    <th className="py-3 px-3.5 font-semibold">Order Number</th>
                    <th className="py-3 px-3.5 font-semibold">Order Date</th>
                    <th className="py-3 px-3.5 font-semibold">Customer & Delivery Location</th>
                    <th className="py-3 px-3.5 font-semibold">Products / Quantity</th>
                    <th className="py-3 px-3.5 font-semibold">Vendor Order Total</th>
                    <th className="py-3 px-3.5 font-semibold">Payment Status</th>
                    <th className="py-3 px-3.5 font-semibold">Order Status</th>
                    <th className="py-3 px-3.5 font-semibold text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#F5F5F4]">
                  {orders.map((order: any) => {
                    const items = order.items || [];
                    const firstItem = items[0];
                    const totalQty = items.reduce(
                      (sum: number, i: any) => sum + Number(i.quantity || 1),
                      0
                    );
                    const addr = order.deliveryAddress || {};
                    const locationStr = [addr.area, addr.city, addr.pincode]
                      .filter(Boolean)
                      .join(', ');

                    return (
                      <tr key={order.id} className="hover:bg-[#FAF9F7]/70 transition-colors">
                        <td className="py-3.5 px-3.5 font-bold font-mono text-[#292524]">
                          {order.orderNumber}
                        </td>
                        <td className="py-3.5 px-3.5 text-[#57534E]">
                          <p>{new Date(order.createdAt).toLocaleDateString('en-IN')}</p>
                          <p className="text-[11px] text-[#78716C]">
                            {new Date(order.createdAt).toLocaleTimeString('en-IN', {
                              hour: '2-digit',
                              minute: '2-digit',
                            })}
                          </p>
                        </td>
                        <td className="py-3.5 px-3.5">
                          <p className="font-semibold text-[#292524]">{order.customerName}</p>
                          <p className="text-[11px] text-[#78716C] flex items-center gap-1 mt-0.5">
                            <MapPin className="w-3 h-3 shrink-0" />
                            <span>{locationStr || 'Location on file'}</span>
                          </p>
                        </td>
                        <td className="py-3.5 px-3.5">
                          {firstItem ? (
                            <div>
                              <p className="font-medium text-[#292524] truncate max-w-[230px]">
                                {firstItem.name} × {firstItem.quantity} {firstItem.unit || ''}
                              </p>
                              <p className="text-[11px] text-[#78716C]">
                                {items.length > 1
                                  ? `+${items.length - 1} more item(s) • ${totalQty} total qty`
                                  : `${totalQty} total qty`}
                              </p>
                            </div>
                          ) : (
                            <span className="text-[#78716C]">—</span>
                          )}
                        </td>
                        <td className="py-3.5 px-3.5 font-bold text-[#292524]">
                          ₹{Math.round(Number(order.totalAmount || 0)).toLocaleString('en-IN')}
                        </td>
                        <td className="py-3.5 px-3.5">
                          <div className="space-y-0.5">
                            <Badge variant={getPaymentBadgeVariant(order.paymentStatus)}>
                              {String(order.paymentStatus || 'PENDING').toUpperCase()}
                            </Badge>
                            <p className="text-[10px] text-[#78716C]">
                              {order.paymentMethod || 'COD'}
                            </p>
                          </div>
                        </td>
                        <td className="py-3.5 px-3.5">
                          <Badge variant={getOrderStatusBadgeVariant(order.status)}>
                            {formatOrderStatusLabel(order.status)}
                          </Badge>
                        </td>
                        <td className="py-3.5 px-3.5 text-right">
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => void openOrderDetail(order)}
                          >
                            <Eye className="w-3.5 h-3.5 mr-1" /> View
                          </Button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Pagination Footer */}
            <div className="px-4 py-3 border-t border-[#E7E5E4] flex flex-wrap items-center justify-between gap-2 text-xs text-[#78716C]">
              <span>
                Showing <strong className="text-[#292524]">{orders.length}</strong> of{' '}
                <strong className="text-[#292524]">{total}</strong> order(s)
              </span>
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant="outline"
                  disabled={page <= 1 || isLoading}
                  onClick={() => void setFilters({ page: page - 1 })}
                >
                  Previous
                </Button>
                <span className="font-medium text-[#292524]">
                  Page {page} of {totalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={page >= totalPages || isLoading}
                  onClick={() => void setFilters({ page: page + 1 })}
                >
                  Next
                </Button>
              </div>
            </div>
          </>
        )}
      </Card>

      {/* Detailed Order Drawer */}
      <OrderDetailsDrawer
        order={selectedOrder}
        isLoadingDetail={isLoadingDetail}
        busyId={busyId}
        onClose={() => setSelectedOrder(null)}
        onAccept={(o) => void handleAccept(o)}
        onOpenReject={handleOpenReject}
        onStartPreparing={(o) => void handleStartPreparing(o)}
        onOpenReadyForPickup={handleOpenReadyForPickup}
        onDownloadPdf={(o) => void handleDownloadPdf(o)}
      />

      {/* Reject Confirmation Modal */}
      <Modal
        isOpen={Boolean(rejectTarget)}
        onClose={() => setRejectTarget(null)}
        title={`Reject Order #${rejectTarget?.orderNumber || ''}`}
        subtitle="Provide a clear reason. Reserved/allocated stock will be released automatically."
      >
        <form onSubmit={submitReject} className="space-y-3 text-xs">
          <textarea
            required
            minLength={3}
            rows={3}
            placeholder="Reason for rejecting this order (minimum 3 characters)..."
            value={rejectReason}
            onChange={(e) => setRejectReason(e.target.value)}
            className="w-full px-3 py-2 border border-[#E7E5E4] rounded-lg focus:outline-none focus:border-[#943D24]"
          />
          <div className="flex justify-end gap-2">
            <Button type="button" variant="outline" onClick={() => setRejectTarget(null)}>
              Cancel
            </Button>
            <Button type="submit" variant="danger" isLoading={Boolean(busyId)}>
              Confirm Rejection
            </Button>
          </div>
        </form>
      </Modal>

      {/* Mark Ready for Pickup Confirmation Modal */}
      <Modal
        isOpen={Boolean(readyTarget)}
        onClose={() => setReadyTarget(null)}
        title={`Mark Ready for Pickup • #${readyTarget?.orderNumber || ''}`}
        subtitle="Confirm preparation and select your pickup location so a Delivery Partner can be assigned."
      >
        <form onSubmit={submitReadyForPickup} className="space-y-3.5 text-xs">
          {readyActiveWarehouses.length > 0 && (
            <div>
              <label className="block font-semibold text-[#57534E] mb-1">
                Vendor Pickup Location
              </label>
              <select
                value={pickupWarehouseId}
                onChange={(e) => setPickupWarehouseId(e.target.value)}
                className="w-full px-3 py-2 border border-[#E7E5E4] rounded-lg bg-white"
              >
                {readyActiveWarehouses.map((w: any) => {
                  const hasMapped =
                    readyEligibleIds.length === 0 || readyEligibleIds.includes(w.id);
                  return (
                    <option key={w.id} value={w.id}>
                      {w.name} — {w.city} ({w.pincode}){!hasMapped ? ' [Stock check needed]' : ''}
                    </option>
                  );
                })}
              </select>
              {readyTarget?.pickupLocation?.warning && (
                <p className="text-[11px] text-amber-700 mt-1">
                  {readyTarget.pickupLocation.warning}
                </p>
              )}
            </div>
          )}

          <div className="p-3 rounded-xl bg-[#FAF7F4] border border-[#E7E5E4] space-y-2">
            <label className="flex items-start gap-2 cursor-pointer font-medium">
              <input
                type="checkbox"
                checked={confirmItemsPrepared}
                onChange={(e) => setConfirmItemsPrepared(e.target.checked)}
                className="mt-0.5"
              />
              <span>Confirm all ordered items are prepared and packed cleanly</span>
            </label>
            <label className="flex items-start gap-2 cursor-pointer font-medium">
              <input
                type="checkbox"
                checked={confirmQuantitiesVerified}
                onChange={(e) => setConfirmQuantitiesVerified(e.target.checked)}
                className="mt-0.5"
              />
              <span>Confirm exact ordered quantities and SKU specifications are verified</span>
            </label>
          </div>

          <input
            type="text"
            placeholder="Optional pickup / gate handover note for Delivery Partner..."
            value={pickupNotes}
            onChange={(e) => setPickupNotes(e.target.value)}
            className="w-full px-3 py-2 border border-[#E7E5E4] rounded-lg"
          />

          <div className="flex justify-end gap-2 pt-1">
            <Button type="button" variant="outline" onClick={() => setReadyTarget(null)}>
              Cancel
            </Button>
            <Button
              type="submit"
              disabled={!confirmItemsPrepared || !confirmQuantitiesVerified}
              isLoading={Boolean(busyId)}
            >
              <CheckCircle2 className="w-3.5 h-3.5 mr-1.5" /> Confirm Ready for Pickup
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
