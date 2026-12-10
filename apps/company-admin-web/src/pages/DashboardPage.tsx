import React, { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Store,
  ShieldCheck,
  Package,
  Users,
  ShoppingCart,
  IndianRupee,
  Wallet,
  AlertTriangle,
  CheckCircle2,
  ArrowRight,
  Bell,
  RefreshCw,
  Filter,
  ChevronDown,
  Check,
} from 'lucide-react';
import { adminApi, formatINR, formatDate, formatDateTime } from '../services/adminApi';
import { useAdminAuthStore } from '../store/useAdminAuthStore';
import { PageHeader, Card, Badge, Button, statusBadgeVariant, useToastStore } from '../components/ui';
import { navigateFromAdminNotification } from '../utils/notificationNavigation';

const DATE_PRESETS = [
  { id: 'today', label: 'Today' },
  { id: '7d', label: 'Last 7 Days' },
  { id: '30d', label: 'Last 30 Days' },
  { id: 'month', label: 'This Month' },
];

interface SummaryCardProps {
  title: string;
  primaryValue: string | number;
  metrics: Array<{ label: string; value: string | number; emphasize?: 'warning' | 'danger' | 'success' }>;
  icon: React.ReactNode;
  toneClass: string;
  onClick: () => void;
}

const OverviewSummaryCard: React.FC<SummaryCardProps> = ({
  title,
  primaryValue,
  metrics,
  icon,
  toneClass,
  onClick,
}) => (
  <button
    type="button"
    onClick={onClick}
    className="w-full text-left bg-white border border-[#E8E5D9] rounded-xl p-4 shadow-card hover:border-[#EFD30B] hover:shadow-elevated transition-all cursor-pointer flex flex-col justify-between gap-3"
  >
    <div className="flex items-start justify-between gap-3">
      <div className="min-w-0">
        <p className="text-xs font-medium text-[#6F6E65]">{title}</p>
        <p className="text-2xl font-bold text-[#25251F] mt-1 tracking-tight">{primaryValue}</p>
      </div>
      <div className={`w-10 h-10 rounded-lg flex items-center justify-center shrink-0 ${toneClass}`}>
        {icon}
      </div>
    </div>
    <div className="pt-2.5 border-t border-[#E8E5D9] flex flex-wrap items-center gap-x-4 gap-y-1 text-xs">
      {metrics.map((m) => (
        <span key={m.label} className="text-[#6F6E65]">
          {m.label}:{' '}
          <span
            className={`font-semibold ${
              m.emphasize === 'danger'
                ? 'text-[#DC4444]'
                : m.emphasize === 'warning'
                  ? 'text-[#D97706]'
                  : m.emphasize === 'success'
                    ? 'text-[#16845B]'
                    : 'text-[#25251F]'
            }`}
          >
            {m.value}
          </span>
        </span>
      ))}
    </div>
  </button>
);

export const DashboardPage: React.FC = () => {
  const navigate = useNavigate();
  const [period, setPeriod] = useState('30d');
  const [filterOpen, setFilterOpen] = useState(false);
  const filterRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (filterRef.current && !filterRef.current.contains(e.target as Node)) {
        setFilterOpen(false);
      }
    };
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setFilterOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    document.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('mousedown', handleClickOutside);
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, []);

  const selectedPreset = DATE_PRESETS.find((p) => p.id === period) || DATE_PRESETS[2];
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [data, setData] = useState<any>(null);

  const loadDashboard = async (selectedPeriod = period, background = false) => {
    if (!useAdminAuthStore.getState().accessToken) return;
    if (!background) {
      setLoading(true);
      setError(null);
    }
    try {
      const res = await adminApi.getDashboard(selectedPeriod);
      setData(res);
      setError(null);
    } catch (err: any) {
      if (!background || !data) {
        setError(err?.message || 'Unable to load dashboard metrics.');
      }
    } finally {
      if (!background) {
        setLoading(false);
      }
    }
  };

  useEffect(() => {
    void loadDashboard(period, false);
  }, [period]);

  useEffect(() => {
    const refreshSilently = () => {
      void loadDashboard(period, true);
    };
    const onVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        refreshSilently();
      }
    };
    window.addEventListener('buildora:admin:realtime', refreshSilently);
    window.addEventListener('buildora:admin:alerts-updated', refreshSilently);
    window.addEventListener('focus', refreshSilently);
    document.addEventListener('visibilitychange', onVisibilityChange);
    const pollTimer = window.setInterval(() => {
      if (document.visibilityState === 'visible') {
        refreshSilently();
      }
    }, 15_000);
    return () => {
      window.removeEventListener('buildora:admin:realtime', refreshSilently);
      window.removeEventListener('buildora:admin:alerts-updated', refreshSilently);
      window.removeEventListener('focus', refreshSilently);
      document.removeEventListener('visibilitychange', onVisibilityChange);
      window.clearInterval(pollTimer);
    };
  }, [period]);

  const kpis = data?.kpis || {};
  const pendingActions: any[] = data?.pendingActions || [];
  const recentOrders: any[] = data?.recentOrders || [];
  const recentVendors: any[] = data?.recentVendors || [];
  const paymentSummary = data?.paymentSummary || {};
  const recentNotifications: any[] = data?.recentNotifications || [];
  const periodLabel = data?.dateRange?.label || 'Selected Period';

  return (
    <div className="space-y-6 pb-8">
      {/* Header */}
      <PageHeader
        title="Company Overview"
        description="Monitor your vendors, approvals, orders and payments in one place."
        actions={
          <div ref={filterRef} className="relative">
            <button
              type="button"
              onClick={() => setFilterOpen((prev) => !prev)}
              aria-expanded={filterOpen}
              aria-haspopup="listbox"
              className="inline-flex items-center gap-2 px-3 py-2 rounded-lg bg-white border border-[#E8E5D9] hover:border-[#D5D1C2] shadow-card text-xs font-semibold text-[#25251F] transition-colors cursor-pointer"
            >
              <Filter className="w-3.5 h-3.5 text-[#6F6E65]" />
              <span>Filter:</span>
              <span className="px-2 py-0.5 rounded bg-[#EFD30B] text-[#1A1A19] font-bold">
                {selectedPreset.label}
              </span>
              <ChevronDown
                className={`w-3.5 h-3.5 text-[#6F6E65] transition-transform ${filterOpen ? 'rotate-180' : ''}`}
              />
            </button>

            {filterOpen && (
              <div
                role="listbox"
                aria-label="Date range filter"
                className="absolute right-0 mt-1.5 w-48 bg-white border border-[#E8E5D9] rounded-xl shadow-lg py-1 z-30"
              >
                {DATE_PRESETS.map((p) => {
                  const isActive = period === p.id;
                  return (
                    <button
                      key={p.id}
                      type="button"
                      role="option"
                      aria-selected={isActive}
                      onClick={() => {
                        setPeriod(p.id);
                        setFilterOpen(false);
                      }}
                      className={`w-full px-3 py-2 text-left text-xs flex items-center justify-between gap-2 transition-colors ${
                        isActive
                          ? 'bg-[#FEFCE8] text-[#1A1A19] font-bold'
                          : 'text-[#25251F] hover:bg-[#F2F0E8] font-medium'
                      }`}
                    >
                      <span>{p.label}</span>
                      {isActive && <Check className="w-3.5 h-3.5 text-[#1A1A19]" />}
                    </button>
                  );
                })}
              </div>
            )}
          </div>
        }
      />

      {error && (
        <div className="bg-white border border-[#DC4444]/35 rounded-xl p-4 flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5 text-xs text-[#DC4444]">
            <AlertTriangle className="w-4 h-4 shrink-0" />
            <span className="font-medium">{error}</span>
          </div>
          <Button size="sm" variant="outline" onClick={() => loadDashboard(period)}>
            <RefreshCw className="w-3.5 h-3.5" /> Retry
          </Button>
        </div>
      )}

      {loading && !data ? (
        <div className="space-y-5">
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            {[1, 2, 3, 4, 5, 6, 7, 8].map((i) => (
              <div key={i} className="h-32 bg-white border border-[#E8E5D9] rounded-xl animate-pulse" />
            ))}
          </div>
          <div className="h-52 bg-white border border-[#E8E5D9] rounded-xl animate-pulse" />
        </div>
      ) : (
        <>
          {/* Row 1 – Business Summary */}
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            <OverviewSummaryCard
              title="Total Vendors"
              primaryValue={kpis.totalVendors ?? 0}
              metrics={[
                { label: 'Active', value: kpis.activeVendors ?? 0, emphasize: 'success' },
                { label: 'Inactive', value: kpis.inactiveVendors ?? 0 },
              ]}
              icon={<Store className="w-5 h-5" />}
              toneClass="bg-[#FEFCE8] text-[#1A1A19] border border-[#EFD30B]/60"
              onClick={() => navigate('/vendors')}
            />

            <OverviewSummaryCard
              title="Pending KYC"
              primaryValue={kpis.pendingKycCount ?? 0}
              metrics={[
                {
                  label: 'Awaiting KYC',
                  value: kpis.pendingKycCount ?? 0,
                  emphasize: (kpis.pendingKycCount || 0) > 0 ? 'warning' : undefined,
                },
                { label: 'New Applications', value: kpis.newVendorApplications ?? 0 },
              ]}
              icon={<ShieldCheck className="w-5 h-5" />}
              toneClass="bg-[#FFFBEB] text-[#D97706]"
              onClick={() => navigate('/vendors?status=PENDING_VERIFICATION')}
            />

            <OverviewSummaryCard
              title="Product Approvals"
              primaryValue={kpis.pendingProductApprovals ?? 0}
              metrics={[
                { label: 'Approved', value: kpis.approvedProducts ?? 0, emphasize: 'success' },
                {
                  label: 'Rejected',
                  value: kpis.rejectedProducts ?? 0,
                  emphasize: (kpis.rejectedProducts || 0) > 0 ? 'danger' : undefined,
                },
              ]}
              icon={<Package className="w-5 h-5" />}
              toneClass="bg-[#ECFDF5] text-[#16845B]"
              onClick={() => navigate('/product-approvals')}
            />

            <OverviewSummaryCard
              title="Total Customers"
              primaryValue={kpis.totalCustomers ?? 0}
              metrics={[
                { label: 'Active Customers', value: kpis.activeCustomers ?? 0, emphasize: 'success' },
                { label: 'Inactive Customers', value: kpis.inactiveCustomers ?? 0 },
              ]}
              icon={<Users className="w-5 h-5" />}
              toneClass="bg-[#EFF6FF] text-[#315E9B]"
              onClick={() => navigate('/customers')}
            />
          </div>

          {/* Row 2 – Operations & Finance */}
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            <OverviewSummaryCard
              title={`Total Orders (${periodLabel})`}
              primaryValue={kpis.totalOrders ?? 0}
              metrics={[
                {
                  label: 'Pending Orders',
                  value: kpis.pendingOrders ?? 0,
                  emphasize: (kpis.pendingOrders || 0) > 0 ? 'warning' : undefined,
                },
              ]}
              icon={<ShoppingCart className="w-5 h-5" />}
              toneClass="bg-[#F2F0E8] text-[#25251F]"
              onClick={() => navigate('/orders')}
            />

            <OverviewSummaryCard
              title={`Revenue (${periodLabel})`}
              primaryValue={formatINR(kpis.totalRevenue)}
              metrics={[
                { label: 'Successful Orders', value: kpis.revenueOrderCount ?? 0, emphasize: 'success' },
              ]}
              icon={<IndianRupee className="w-5 h-5" />}
              toneClass="bg-[#ECFDF5] text-[#16845B]"
              onClick={() => navigate('/finance')}
            />

            <OverviewSummaryCard
              title="Pending Payments & Settlements"
              primaryValue={formatINR(kpis.pendingSettlementAmount)}
              metrics={[
                { label: 'Pending Batches', value: kpis.pendingSettlementCount ?? 0, emphasize: 'warning' },
                ...(Number(kpis.failedPaymentsCount || 0) > 0
                  ? [{ label: 'Failed', value: kpis.failedPaymentsCount, emphasize: 'danger' as const }]
                  : []),
              ]}
              icon={<Wallet className="w-5 h-5" />}
              toneClass="bg-[#FFFBEB] text-[#D97706]"
              onClick={() => navigate('/finance')}
            />

            <OverviewSummaryCard
              title="Inventory Alerts"
              primaryValue={(kpis.lowStockCount || 0) + (kpis.outOfStockCount || 0)}
              metrics={[
                {
                  label: 'Low Stock',
                  value: kpis.lowStockCount ?? 0,
                  emphasize: (kpis.lowStockCount || 0) > 0 ? 'warning' : undefined,
                },
                {
                  label: 'Out of Stock',
                  value: kpis.outOfStockCount ?? 0,
                  emphasize: (kpis.outOfStockCount || 0) > 0 ? 'danger' : undefined,
                },
              ]}
              icon={<AlertTriangle className="w-5 h-5" />}
              toneClass="bg-[#FEF2F2] text-[#DC4444]"
              onClick={() => navigate('/inventory')}
            />
          </div>

          {/* Row 3 – Pending Actions – Requires Your Attention */}
          <Card
            title="Pending Actions – Requires Your Attention"
            subtitle="Consolidated operational queue across vendors, catalog, orders, payments and support"
            noPadding
          >
            {pendingActions.length === 0 ? (
              <div className="p-6 flex items-center gap-2.5 text-sm text-[#16845B] font-medium">
                <CheckCircle2 className="w-5 h-5 shrink-0" />
                <span>You're all caught up. No pending actions.</span>
              </div>
            ) : (
              <div className="overflow-x-auto rounded-b-xl">
                <table className="w-full text-left border-collapse text-xs">
                  <thead>
                    <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                      <th className="py-3 px-5">Pending Action</th>
                      <th className="py-3 px-4">Item / Reference</th>
                      <th className="py-3 px-4">Pending Since</th>
                      <th className="py-3 px-4">Status</th>
                      <th className="py-3 px-4 text-right">Count</th>
                      <th className="py-3 px-5 text-right">Action</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-[#E8E5D9] bg-white">
                    {pendingActions.map((item: any) => (
                      <tr key={item.id} className="hover:bg-[#FEFCE8] transition-colors">
                        <td className="py-3 px-5 font-semibold text-[#25251F]">{item.actionType}</td>
                        <td className="py-3 px-4 text-[#6F6E65]">{item.reference || '—'}</td>
                        <td className="py-3 px-4 text-[#6F6E65]">
                          {item.pendingSince ? formatDate(item.pendingSince) : '—'}
                        </td>
                        <td className="py-3 px-4">
                          <Badge variant={statusBadgeVariant(item.status)}>
                            {String(item.status || '').replace(/_/g, ' ')}
                          </Badge>
                        </td>
                        <td className="py-3 px-4 text-right font-bold text-[#25251F]">{item.count}</td>
                        <td className="py-3 px-5 text-right">
                          <Button size="sm" variant="primary" onClick={() => navigate(item.route)}>
                            {item.actionLabel || 'Review'}
                          </Button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>

          {/* Row 4 – Recent Activities */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            {/* Left: Recent Orders */}
            <Card
              title="Recent Orders"
              subtitle="Latest 5 customer orders"
              action={
                <Button variant="ghost" size="sm" onClick={() => navigate('/orders')}>
                  View All Orders <ArrowRight className="w-3.5 h-3.5" />
                </Button>
              }
              noPadding
            >
              {recentOrders.length === 0 ? (
                <p className="p-5 text-xs text-[#6F6E65]">No orders placed yet.</p>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full text-left border-collapse text-xs">
                    <thead>
                      <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                        <th className="py-2.5 px-4">Order ID</th>
                        <th className="py-2.5 px-3">Customer</th>
                        <th className="py-2.5 px-3">Date</th>
                        <th className="py-2.5 px-3 text-right">Amount</th>
                        <th className="py-2.5 px-4 text-right">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E8E5D9]">
                      {recentOrders.map((o: any) => (
                        <tr
                          key={o.id}
                          onClick={() =>
                            navigate(
                              `/orders?orderId=${encodeURIComponent(o.id)}&q=${encodeURIComponent(
                                o.orderNumber || o.id
                              )}`
                            )
                          }
                          className="hover:bg-[#FEFCE8] cursor-pointer transition-colors"
                        >
                          <td className="py-3 px-4 font-semibold text-[#315E9B]">
                            {o.orderNumber || o.id}
                          </td>
                          <td className="py-3 px-3 text-[#25251F] font-medium">{o.customerName}</td>
                          <td className="py-3 px-3 text-[#6F6E65] whitespace-nowrap">
                            {formatDate(o.createdAt)}
                          </td>
                          <td className="py-3 px-3 text-right font-semibold text-[#25251F]">
                            {formatINR(o.totalAmount)}
                          </td>
                          <td className="py-3 px-4 text-right">
                            <Badge variant={statusBadgeVariant(o.status)}>{o.status}</Badge>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </Card>

            {/* Right: Recently Registered Vendors */}
            <Card
              title="Recently Registered Vendors"
              subtitle="Latest 5 vendor registrations"
              action={
                <Button variant="ghost" size="sm" onClick={() => navigate('/vendors')}>
                  View All Vendors <ArrowRight className="w-3.5 h-3.5" />
                </Button>
              }
              noPadding
            >
              {recentVendors.length === 0 ? (
                <p className="p-5 text-xs text-[#6F6E65]">No vendor registrations found.</p>
              ) : (
                <div className="overflow-x-auto">
                  <table className="w-full text-left border-collapse text-xs">
                    <thead>
                      <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                        <th className="py-2.5 px-4">Business Name</th>
                        <th className="py-2.5 px-3">Registered</th>
                        <th className="py-2.5 px-3">KYC / Status</th>
                        <th className="py-2.5 px-4 text-right">Action</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#E8E5D9]">
                      {recentVendors.map((v: any) => (
                        <tr key={v.id} className="hover:bg-[#FEFCE8] transition-colors">
                          <td className="py-3 px-4">
                            <p className="font-semibold text-[#25251F]">{v.businessName}</p>
                            {v.contactPerson && (
                              <p className="text-[11px] text-[#6F6E65]">{v.contactPerson}</p>
                            )}
                          </td>
                          <td className="py-3 px-3 text-[#6F6E65] whitespace-nowrap">
                            {formatDate(v.createdAt)}
                          </td>
                          <td className="py-3 px-3 space-y-1">
                            <div>
                              <Badge variant={statusBadgeVariant(v.kycStatus)}>
                                KYC: {String(v.kycStatus || '').replace(/_/g, ' ')}
                              </Badge>
                            </div>
                            <p className="text-[11px] text-[#6F6E65]">
                              Account: {String(v.accountStatus || '').replace(/_/g, ' ')}
                            </p>
                          </td>
                          <td className="py-3 px-4 text-right">
                            {v.needsVerification ? (
                              <Button
                                size="sm"
                                variant="primary"
                                onClick={() =>
                                  navigate(
                                    `/vendors?status=PENDING_VERIFICATION&vendorId=${encodeURIComponent(v.id)}`
                                  )
                                }
                              >
                                Review
                              </Button>
                            ) : (
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => navigate(`/vendors?vendorId=${encodeURIComponent(v.id)}`)}
                              >
                                View
                              </Button>
                            )}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </Card>
          </div>

          {/* Row 5 – Financial & Important Alerts */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            {/* Compact Payment & Settlement Summary */}
            <Card
              title="Payments & Settlements"
              subtitle={`Customer collections, refunds (${periodLabel}) & current vendor payouts`}
              action={
                <Button variant="ghost" size="sm" onClick={() => navigate('/finance')}>
                  Payments & Finance <ArrowRight className="w-3.5 h-3.5" />
                </Button>
              }
            >
              <div className="divide-y divide-[#E8E5D9] text-xs">
                <div className="py-2.5 flex flex-wrap items-center justify-between gap-2 sm:gap-3">
                  <div className="min-w-0 flex-1">
                    <p className="font-medium text-[#25251F]">Total Successful Payments</p>
                    <p className="text-[11px] text-[#6F6E65]">
                      {paymentSummary.successfulPaymentsCount ?? 0} captured customer payment(s) in {periodLabel}
                    </p>
                  </div>
                  <span className="text-sm font-bold text-[#16845B] shrink-0">
                    {formatINR(paymentSummary.successfulPaymentsAmount)}
                  </span>
                </div>

                <div className="py-2.5 flex flex-wrap items-center justify-between gap-2 sm:gap-3">
                  <div className="min-w-0 flex-1">
                    <p className="font-medium text-[#25251F]">Total Refunded Amount</p>
                    <p className="text-[11px] text-[#6F6E65]">
                      {paymentSummary.refundedCount ?? 0} processed customer refund(s) in {periodLabel}
                    </p>
                  </div>
                  <span className="text-sm font-semibold text-[#25251F] shrink-0">
                    {formatINR(paymentSummary.totalRefundedAmount)}
                  </span>
                </div>

                <div className="py-2.5 flex flex-wrap items-center justify-between gap-2 sm:gap-3">
                  <div className="min-w-0 flex-1">
                    <p className="font-medium text-[#25251F]">Pending Vendor Settlements</p>
                    <p className="text-[11px] text-[#6F6E65]">
                      {paymentSummary.pendingSettlementCount ?? 0} payout batch(es) awaiting transfer
                    </p>
                  </div>
                  <span className="text-sm font-bold text-[#D97706] shrink-0">
                    {formatINR(paymentSummary.pendingSettlementAmount)}
                  </span>
                </div>

                <div className="py-2.5 flex flex-wrap items-center justify-between gap-2 sm:gap-3">
                  <div className="min-w-0 flex-1">
                    <p className="font-medium text-[#25251F]">Completed Settlements</p>
                    <p className="text-[11px] text-[#6F6E65]">
                      {paymentSummary.completedSettlementCount ?? 0} settled vendor payout batch(es)
                    </p>
                  </div>
                  <span className="text-sm font-semibold text-[#25251F] shrink-0">
                    {formatINR(paymentSummary.completedSettlementAmount)}
                  </span>
                </div>

                {(paymentSummary.failedTransactionsCount ?? 0) > 0 && (
                  <div className="py-2.5 flex flex-wrap items-center justify-between gap-2 sm:gap-3">
                    <div className="min-w-0 flex-1">
                      <p className="font-medium text-[#DC4444]">Failed Transactions</p>
                      <p className="text-[11px] text-[#6F6E65]">Requires investigation in Payments & Finance</p>
                    </div>
                    <Badge variant="error">{paymentSummary.failedTransactionsCount} failed</Badge>
                  </div>
                )}
              </div>
            </Card>

            {/* Recent Alerts & Notifications */}
            <Card
              title="Recent Alerts & Notifications"
              subtitle="Important operational & escalation alerts"
              action={
                <Button variant="ghost" size="sm" onClick={() => navigate('/support')}>
                  View All <ArrowRight className="w-3.5 h-3.5" />
                </Button>
              }
            >
              {recentNotifications.length === 0 ? (
                <p className="py-6 text-xs text-[#6F6E65]">No recent important alerts.</p>
              ) : (
                <div className="space-y-2.5">
                  {recentNotifications.map((n: any) => (
                    <button
                      key={n.id}
                      type="button"
                      onClick={() => {
                        void navigateFromAdminNotification({
                          alert: n,
                          navigate,
                          hasPermission: useAdminAuthStore.getState().hasPermission,
                          onMarkedRead: (id, res) => {
                            const resolvedIsRead = Boolean(res?.isRead ?? res?.alert?.isRead ?? true);
                            setData((prev: any) =>
                              prev
                                ? {
                                    ...prev,
                                    recentNotifications: (prev.recentNotifications || []).map((x: any) =>
                                      x.id === id ? { ...x, isRead: resolvedIsRead } : x
                                    ),
                                  }
                                : prev
                            );
                          },
                          onError: (title, message) =>
                            useToastStore.getState().push({ title, message, variant: 'error' }),
                        });
                      }}
                      className={`w-full text-left p-3 rounded-lg border hover:border-[#EFD30B] flex items-start gap-2.5 text-xs transition-colors cursor-pointer ${
                        n.isRead
                          ? 'bg-white border-[#E8E5D9]'
                          : 'bg-[#F9F8F4] border-[#EFD30B]/70'
                      }`}
                    >
                      <Bell className="w-4 h-4 text-[#25251F] mt-0.5 shrink-0" />
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center justify-between gap-2">
                          <p className="font-semibold text-[#25251F] truncate">{n.title}</p>
                          <div className="flex items-center gap-1.5 shrink-0">
                            <Badge variant={n.isRead ? 'default' : 'warning'}>
                              {n.isRead ? 'Read' : 'Unread'}
                            </Badge>
                            <span className="text-[11px] text-[#6F6E65]">
                              {formatDateTime(n.createdAt)}
                            </span>
                          </div>
                        </div>
                        <p className="text-[#6F6E65] mt-0.5 line-clamp-2">{n.message}</p>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </Card>
          </div>
        </>
      )}
    </div>
  );
};
