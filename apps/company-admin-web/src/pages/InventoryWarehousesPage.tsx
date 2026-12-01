import React, { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  AlertTriangle,
  Building2,
  Calendar,
  ExternalLink,
  Eye,
  Filter,
  Info,
  LayoutGrid,
  List,
  Mail,
  MapPin,
  Phone,
  Power,
  RotateCcw,
  Search,
  ShieldCheck,
  Store,
  Warehouse,
} from 'lucide-react';
import { adminApi } from '../services/adminApi';
import { Badge, Button, Card, EmptyState, Modal, useToastStore } from '../components/ui';

type ViewMode = 'LIST' | 'GRID';

function formatRegDate(value?: string | null): string {
  if (!value) return '—';
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) return '—';
  return d.toLocaleDateString('en-IN', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
}

function hasValidCoordinates(w: any): boolean {
  const lat = Number(w?.latitude);
  const lng = Number(w?.longitude);
  return (
    w?.latitude !== undefined &&
    w?.latitude !== null &&
    w?.longitude !== undefined &&
    w?.longitude !== null &&
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat !== 0 &&
    lng !== 0
  );
}

export const InventoryPage: React.FC<{ defaultTab?: string }> = () => {
  const navigate = useNavigate();
  const pushToast = useToastStore((s) => s.push);

  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [vendors, setVendors] = useState<any[]>([]);
  const [cities, setCities] = useState<string[]>([]);
  const [states, setStates] = useState<string[]>([]);
  const [summary, setSummary] = useState({
    totalWarehouses: 0,
    activeWarehouses: 0,
    inactiveWarehouses: 0,
    totalVendorsRepresented: 0,
    flaggedLegacyCount: 0,
  });

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [searchInput, setSearchInput] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [vendorFilter, setVendorFilter] = useState('ALL');
  const [cityFilter, setCityFilter] = useState('ALL');
  const [stateFilter, setStateFilter] = useState('ALL');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [viewMode, setViewMode] = useState<ViewMode>('LIST');

  const [detailTarget, setDetailTarget] = useState<any>(null);
  const [detailPayload, setDetailPayload] = useState<any>(null);
  const [detailLoading, setDetailLoading] = useState(false);

  const [statusConfirmTarget, setStatusConfirmTarget] = useState<any>(null);
  const [updatingStatusId, setUpdatingStatusId] = useState<string | null>(null);

  useEffect(() => {
    const t = setTimeout(() => setDebouncedSearch(searchInput.trim()), 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  const loadDirectory = async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const dirRes = await adminApi.getWarehouses({
        search: debouncedSearch,
        vendorId: vendorFilter,
        city: cityFilter,
        state: stateFilter,
        status: statusFilter,
        includeMeta: true,
      });

      const whRows = Array.isArray(dirRes?.warehouses)
        ? dirRes.warehouses
        : Array.isArray(dirRes)
          ? dirRes
          : [];
      setWarehouses(whRows);

      if (Array.isArray(dirRes?.vendors)) setVendors(dirRes.vendors);
      if (Array.isArray(dirRes?.cities)) setCities(dirRes.cities);
      if (Array.isArray(dirRes?.states)) setStates(dirRes.states);
      if (dirRes?.summary) {
        setSummary(dirRes.summary);
      } else {
        const activeCount = whRows.filter((w: any) => w.isActive !== false && w.status !== 'INACTIVE').length;
        const uniqueVendors = new Set(whRows.map((w: any) => w.vendorId).filter(Boolean)).size;
        setSummary({
          totalWarehouses: whRows.length,
          activeWarehouses: activeCount,
          inactiveWarehouses: whRows.length - activeCount,
          totalVendorsRepresented: uniqueVendors,
          flaggedLegacyCount: Number(dirRes?.flaggedLegacyCount || 0),
        });
      }
    } catch (err: any) {
      setError(err?.message || 'Unable to load Vendor Warehouse Directory.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadDirectory();
  }, [debouncedSearch, vendorFilter, cityFilter, stateFilter, statusFilter]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detail = (evt as CustomEvent).detail || {};
      if (
        detail.event === 'inventory.updated' ||
        detail.event === 'serviceability.updated' ||
        detail.event === 'vendor.application.submitted'
      ) {
        void loadDirectory(true);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [debouncedSearch, vendorFilter, cityFilter, stateFilter, statusFilter]);

  const openDetailsModal = async (w: any) => {
    setDetailTarget(w);
    setDetailPayload(null);
    setDetailLoading(true);
    try {
      const res = await adminApi.getWarehouseDetail(w.id);
      setDetailPayload(res);
    } catch {
      setDetailPayload(null);
    } finally {
      setDetailLoading(false);
    }
  };

  const handleConfirmToggleStatus = async () => {
    if (!statusConfirmTarget) return;
    const isCurrentlyActive =
      statusConfirmTarget.isActive !== false && statusConfirmTarget.status !== 'INACTIVE';
    const nextActive = !isCurrentlyActive;
    setUpdatingStatusId(statusConfirmTarget.id);
    try {
      await adminApi.updateWarehouseStatus(statusConfirmTarget.id, nextActive);
      pushToast({
        title: nextActive ? 'Vendor Warehouse Activated' : 'Vendor Warehouse Deactivated',
        message: `${statusConfirmTarget.warehouseName || statusConfirmTarget.name} is now ${
          nextActive ? 'ACTIVE' : 'INACTIVE (excluded from new pickups)'
        }.`,
      });
      if (detailTarget?.id === statusConfirmTarget.id) {
        setDetailTarget({
          ...detailTarget,
          isActive: nextActive,
          status: nextActive ? 'ACTIVE' : 'INACTIVE',
        });
      }
      setStatusConfirmTarget(null);
      await loadDirectory(true);
    } catch (err: any) {
      pushToast({
        title: 'Status Update Failed',
        message: err?.message || 'Unable to update warehouse status.',
        variant: 'error',
      });
    } finally {
      setUpdatingStatusId(null);
    }
  };

  const hasActiveFilters = Boolean(
    searchInput.trim() ||
      vendorFilter !== 'ALL' ||
      cityFilter !== 'ALL' ||
      stateFilter !== 'ALL' ||
      statusFilter !== 'ALL'
  );

  const resetFilters = () => {
    setSearchInput('');
    setDebouncedSearch('');
    setVendorFilter('ALL');
    setCityFilter('ALL');
    setStateFilter('ALL');
    setStatusFilter('ALL');
  };

  const selectedVendorObj = useMemo(
    () => vendors.find((v) => v.id === vendorFilter),
    [vendors, vendorFilter]
  );

  const activeWh = detailPayload?.warehouse || detailTarget;
  const detailVendor = detailPayload?.vendorDetails || {};
  const detailPickup = detailPayload?.pickupLocation || {};

  return (
    <div className="space-y-5">
      {/* Page Header */}
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-[#25251F] flex items-center gap-2">
            <Warehouse className="w-5 h-5 text-[#1A1A19]" />
            Vendor Warehouse Directory
          </h1>
          <p className="text-xs text-[#6F6E65] mt-1">
            View vendor-registered dispatch warehouses and their pickup locations.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex rounded-lg border border-[#E8E5D9] bg-white p-0.5">
            <button
              type="button"
              onClick={() => setViewMode('LIST')}
              className={`px-2.5 py-1.5 rounded-md text-xs font-medium inline-flex items-center gap-1.5 transition cursor-pointer ${
                viewMode === 'LIST'
                  ? 'bg-[#1A1A19] text-[#EFD30B]'
                  : 'text-[#6F6E65] hover:text-[#25251F]'
              }`}
              data-testid="warehouse-view-list"
            >
              <List className="w-3.5 h-3.5" />
              Directory
            </button>
            <button
              type="button"
              onClick={() => setViewMode('GRID')}
              className={`px-2.5 py-1.5 rounded-md text-xs font-medium inline-flex items-center gap-1.5 transition cursor-pointer ${
                viewMode === 'GRID'
                  ? 'bg-[#1A1A19] text-[#EFD30B]'
                  : 'text-[#6F6E65] hover:text-[#25251F]'
              }`}
              data-testid="warehouse-view-grid"
            >
              <LayoutGrid className="w-3.5 h-3.5" />
              Cards
            </button>
          </div>
        </div>
      </div>

      {/* Ownership & Operational Clarification Notice */}
      <div className="rounded-xl border border-[#E8E5D9] bg-white px-4 py-3 flex flex-wrap items-center justify-between gap-3 text-xs">
        <div className="flex items-start gap-2.5 text-[#25251F]">
          <Info className="w-4 h-4 text-[#1A1A19] shrink-0 mt-0.5" />
          <span>
            These dispatch locations are <strong>registered and owned by Vendors</strong>. BUILDORA 60 coordinates logistics pickup from these locations and does not hold or manage company-owned inventory here.
          </span>
        </div>
        {summary.flaggedLegacyCount > 0 && (
          <Badge variant="default">
            {summary.flaggedLegacyCount} legacy record(s) flagged for review
          </Badge>
        )}
      </div>

      {/* KPI Summary Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <Card className="p-4 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Total Vendor Warehouses
          </div>
          <div className="mt-1.5 flex items-baseline justify-between">
            <span className="text-2xl font-bold text-[#25251F]">{summary.totalWarehouses}</span>
            <span className="text-[11px] font-medium text-[#16845B]">
              {summary.activeWarehouses} Active
            </span>
          </div>
        </Card>
        <Card className="p-4 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Active Pickup Points
          </div>
          <div className="mt-1.5 flex items-baseline justify-between">
            <span className="text-2xl font-bold text-[#16845B]">{summary.activeWarehouses}</span>
            <span className="text-[11px] text-[#6F6E65]">Dispatch eligible</span>
          </div>
        </Card>
        <Card className="p-4 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Inactive Locations
          </div>
          <div className="mt-1.5 flex items-baseline justify-between">
            <span className="text-2xl font-bold text-[#D97706]">{summary.inactiveWarehouses}</span>
            <span className="text-[11px] text-[#6F6E65]">Excluded from pickup</span>
          </div>
        </Card>
        <Card className="p-4 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Vendors Represented
          </div>
          <div className="mt-1.5 flex items-baseline justify-between">
            <span className="text-2xl font-bold text-[#25251F]">
              {summary.totalVendorsRepresented}
            </span>
            <span className="text-[11px] text-[#6F6E65]">Registered owners</span>
          </div>
        </Card>
      </div>

      {/* Search & Filter Bar */}
      <Card className="p-4 border border-[#E8E5D9]">
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3 items-end">
          <div className="lg:col-span-4">
            <label className="block text-[11px] font-semibold text-[#6F6E65] mb-1">
              Search Directory
            </label>
            <div className="relative">
              <Search className="w-3.5 h-3.5 text-[#6F6E65] absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                data-testid="warehouse-search-input"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Warehouse name, vendor name, vendor ID, pincode..."
                className="w-full pl-8 pr-3 py-2 text-xs rounded-lg border border-[#E8E5D9] bg-[#F9F8F4] focus:bg-white focus:outline-none focus:border-[#1A1A19]"
              />
            </div>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[11px] font-semibold text-[#6F6E65] mb-1">
              Vendor
            </label>
            <div className="relative">
              <Store className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2.5 top-1/2 -translate-y-1/2 pointer-events-none" />
              <select
                data-testid="warehouse-vendor-filter"
                value={vendorFilter}
                onChange={(e) => setVendorFilter(e.target.value)}
                className="w-full pl-8 pr-2 py-2 text-xs rounded-lg border border-[#E8E5D9] bg-white focus:outline-none focus:border-[#1A1A19]"
              >
                <option value="ALL">All Vendors ({vendors.length})</option>
                {vendors.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.businessName || v.storeName || v.id}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[11px] font-semibold text-[#6F6E65] mb-1">
              City
            </label>
            <select
              data-testid="warehouse-city-filter"
              value={cityFilter}
              onChange={(e) => setCityFilter(e.target.value)}
              className="w-full px-3 py-2 text-xs rounded-lg border border-[#E8E5D9] bg-white focus:outline-none focus:border-[#1A1A19]"
            >
              <option value="ALL">All Cities</option>
              {cities.map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[11px] font-semibold text-[#6F6E65] mb-1">
              State
            </label>
            <select
              data-testid="warehouse-state-filter"
              value={stateFilter}
              onChange={(e) => setStateFilter(e.target.value)}
              className="w-full px-3 py-2 text-xs rounded-lg border border-[#E8E5D9] bg-white focus:outline-none focus:border-[#1A1A19]"
            >
              <option value="ALL">All States</option>
              {states.map((st) => (
                <option key={st} value={st}>
                  {st}
                </option>
              ))}
            </select>
          </div>

          <div className="lg:col-span-1">
            <label className="block text-[11px] font-semibold text-[#6F6E65] mb-1">
              Status
            </label>
            <div className="relative">
              <Filter className="w-3.5 h-3.5 text-[#6F6E65] absolute left-2 top-1/2 -translate-y-1/2 pointer-events-none" />
              <select
                data-testid="warehouse-status-filter"
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
                className="w-full pl-7 pr-1 py-2 text-xs rounded-lg border border-[#E8E5D9] bg-white focus:outline-none focus:border-[#1A1A19]"
              >
                <option value="ALL">All</option>
                <option value="ACTIVE">Active</option>
                <option value="INACTIVE">Inactive</option>
              </select>
            </div>
          </div>

          <div className="lg:col-span-1">
            <Button
              variant="secondary"
              size="sm"
              disabled={!hasActiveFilters}
              onClick={resetFilters}
              className="w-full justify-center"
              data-testid="warehouse-reset-filters"
            >
              <RotateCcw className="w-3.5 h-3.5" />
              Reset
            </Button>
          </div>
        </div>

        {vendorFilter !== 'ALL' && (
          <div
            data-testid="vendor-warehouse-filter-banner"
            className="mt-3 pt-3 border-t border-[#E8E5D9] flex flex-wrap items-center justify-between gap-2 text-xs"
          >
            <div className="flex items-center gap-2 text-[#25251F]">
              <Store className="w-3.5 h-3.5 text-[#1A1A19]" />
              <span>
                Showing{' '}
                <Badge variant="warning">{warehouses.length} warehouse(s)</Badge> registered by{' '}
                <strong>{selectedVendorObj?.businessName || vendorFilter}</strong>
              </span>
            </div>
            <button
              type="button"
              onClick={() => setVendorFilter('ALL')}
              className="text-xs font-semibold text-[#6F6E65] hover:text-[#25251F] underline cursor-pointer"
            >
              Clear vendor filter
            </button>
          </div>
        )}
      </Card>

      {error ? (
        <Card className="p-6 border border-[#DC4444]/30 bg-red-50/40 text-center space-y-2">
          <div className="text-sm font-semibold text-[#DC4444]">{error}</div>
          <Button size="sm" variant="secondary" onClick={() => void loadDirectory()}>
            Retry
          </Button>
        </Card>
      ) : loading ? (
        <div className="space-y-3">
          {[1, 2, 3].map((idx) => (
            <Card key={idx} className="p-5 animate-pulse space-y-3 border border-[#E8E5D9]">
              <div className="h-4 w-1/3 bg-[#F2F0E8] rounded" />
              <div className="h-3 w-2/3 bg-[#F2F0E8] rounded" />
            </Card>
          ))}
        </div>
      ) : warehouses.length === 0 ? (
        <EmptyState
          title="No vendor warehouses found"
          description={
            hasActiveFilters
              ? 'No vendor dispatch locations match your current search or filter criteria.'
              : 'Vendor-registered warehouses will automatically appear here once vendors complete registration.'
          }
          action={
            hasActiveFilters ? (
              <Button variant="secondary" onClick={resetFilters}>
                Reset Filters
              </Button>
            ) : undefined
          }
        />
      ) : viewMode === 'LIST' ? (
        <Card data-testid="warehouses-list-view" className="overflow-hidden border border-[#E8E5D9]">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="bg-[#F9F8F4] border-b border-[#E8E5D9] text-[10.5px] font-semibold uppercase tracking-wide text-[#6F6E65]">
                  <th className="py-3 px-4">Warehouse Name</th>
                  <th className="py-3 px-4">Vendor Name &amp; ID</th>
                  <th className="py-3 px-4">Pickup Location</th>
                  <th className="py-3 px-4">Pincode</th>
                  <th className="py-3 px-4">City / State</th>
                  <th className="py-3 px-4">Registered</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] bg-white">
                {warehouses.map((w) => {
                  const isActive = w.isActive !== false && w.status !== 'INACTIVE';
                  return (
                    <tr
                      key={w.id}
                      data-testid={`warehouse-row-${w.id}`}
                      className="hover:bg-[#F9F8F4]/70 transition"
                    >
                      <td className="py-3 px-4">
                        <div className="flex items-center gap-2.5">
                          <div className="w-8 h-8 rounded-lg bg-[#1A1A19] text-[#EFD30B] flex items-center justify-center shrink-0">
                            <Building2 className="w-4 h-4" />
                          </div>
                          <div>
                            <div className="font-bold text-[#25251F] flex items-center gap-1.5">
                              <span>{w.warehouseName || w.name}</span>
                              {w.isPrimary && (
                                <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-[#EFD30B]/25 text-[#1A1A19]">
                                  Primary
                                </span>
                              )}
                            </div>
                            <div className="text-[11px] font-mono text-[#6F6E65]">
                              {w.id}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td className="py-3 px-4">
                        <div className="font-semibold text-[#25251F]">{w.vendorName || '—'}</div>
                        <div className="text-[11px] font-mono text-[#6F6E65]">
                          {w.vendorId || '—'}
                          {w.vendorApplicationId ? ` • ${w.vendorApplicationId}` : ''}
                        </div>
                      </td>
                      <td className="py-3 px-4 max-w-[260px]">
                        <div className="text-[#25251F] leading-snug line-clamp-2">
                          {w.addressSnapshot || w.vendorBusinessAddress || w.address || '—'}
                        </div>
                        <div className="text-[10.5px] text-[#6F6E65] mt-0.5">
                          {w.locationSource === 'vendorProvidedLocation'
                            ? 'Vendor-specified branch location'
                            : 'Registered Business Address'}
                        </div>
                      </td>
                      <td className="py-3 px-4 font-mono text-[#25251F] whitespace-nowrap">
                        {w.pincode || '—'}
                      </td>
                      <td className="py-3 px-4 whitespace-nowrap">
                        <div className="font-medium text-[#25251F]">{w.city || '—'}</div>
                        <div className="text-[11px] text-[#6F6E65]">{w.state || '—'}</div>
                      </td>
                      <td className="py-3 px-4 whitespace-nowrap text-[#6F6E65]">
                        {formatRegDate(w.registrationDate || w.createdAt)}
                      </td>
                      <td className="py-3 px-4 whitespace-nowrap">
                        <Badge variant={isActive ? 'success' : 'error'}>
                          {isActive ? 'ACTIVE' : 'INACTIVE'}
                        </Badge>
                      </td>
                      <td className="py-3 px-4 text-right whitespace-nowrap">
                        <div className="inline-flex items-center gap-1.5">
                          <Button
                            size="sm"
                            data-testid={`view-warehouse-${w.id}`}
                            onClick={() => void openDetailsModal(w)}
                          >
                            <Eye className="w-3.5 h-3.5" />
                            View Details
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            data-testid={`toggle-warehouse-${w.id}`}
                            onClick={() => setStatusConfirmTarget(w)}
                            className={isActive ? 'text-[#DC4444]' : 'text-[#16845B]'}
                            title={isActive ? 'Deactivate Pickup Location' : 'Activate Pickup Location'}
                          >
                            <Power className="w-3.5 h-3.5" />
                            {isActive ? 'Deactivate' : 'Activate'}
                          </Button>
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </Card>
      ) : (
        <div
          data-testid="warehouses-grid-view"
          className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4"
        >
          {warehouses.map((w) => {
            const isActive = w.isActive !== false && w.status !== 'INACTIVE';
            return (
              <Card
                key={w.id}
                data-testid={`warehouse-card-${w.id}`}
                className="p-5 border border-[#E8E5D9] flex flex-col justify-between gap-4 hover:border-[#1A1A19]/40 transition"
              >
                <div className="space-y-3">
                  <div className="flex items-start justify-between gap-2">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <div className="w-9 h-9 rounded-lg bg-[#1A1A19] text-[#EFD30B] flex items-center justify-center shrink-0">
                        <Building2 className="w-4 h-4" />
                      </div>
                      <div className="min-w-0">
                        <h3 className="text-sm font-bold text-[#25251F] truncate">
                          {w.warehouseName || w.name}
                        </h3>
                        <div className="text-[11px] font-mono text-[#6F6E65] truncate">{w.id}</div>
                      </div>
                    </div>
                    <Badge variant={isActive ? 'success' : 'error'}>
                      {isActive ? 'ACTIVE' : 'INACTIVE'}
                    </Badge>
                  </div>

                  {/* Owner Vendor */}
                  <div className="rounded-lg bg-white border border-[#E8E5D9] p-3 text-xs space-y-1">
                    <div className="flex items-center justify-between gap-2">
                      <span className="inline-flex items-center gap-1.5 font-semibold text-[#25251F]">
                        <Store className="w-3.5 h-3.5 text-[#1A1A19]" />
                        {w.vendorName || 'Registered Vendor'}
                      </span>
                      {w.isPrimary && (
                        <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-[#EFD30B]/25 text-[#1A1A19]">
                          Primary
                        </span>
                      )}
                    </div>
                    <div className="text-[11px] font-mono text-[#6F6E65]">
                      Vendor ID: {w.vendorId || '—'}
                    </div>
                  </div>

                  {/* Pickup Location */}
                  <div className="rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] p-3 text-xs space-y-1">
                    <div className="flex items-start gap-1.5 text-[#25251F]">
                      <MapPin className="w-3.5 h-3.5 text-[#6F6E65] shrink-0 mt-0.5" />
                      <span className="leading-snug">
                        {w.addressSnapshot || w.address || w.vendorBusinessAddress || '—'}
                      </span>
                    </div>
                    <div className="pl-5 text-[#6F6E65]">
                      {[w.city, w.state, w.pincode].filter(Boolean).join(', ')}
                    </div>
                  </div>

                  <div className="flex items-center justify-between text-[11px] text-[#6F6E65] pt-0.5">
                    <span className="inline-flex items-center gap-1">
                      <Calendar className="w-3 h-3" />
                      Registered: {formatRegDate(w.registrationDate || w.createdAt)}
                    </span>
                    <span>
                      {w.locationSource === 'vendorProvidedLocation'
                        ? 'Branch Location'
                        : 'Business Address'}
                    </span>
                  </div>
                </div>

                <div className="pt-3 border-t border-[#E8E5D9] flex items-center gap-2">
                  <Button
                    size="sm"
                    data-testid={`view-warehouse-${w.id}`}
                    onClick={() => void openDetailsModal(w)}
                    className="flex-1 justify-center"
                  >
                    <Eye className="w-3.5 h-3.5" />
                    View Details
                  </Button>
                  <Button
                    size="sm"
                    variant="secondary"
                    data-testid={`toggle-warehouse-${w.id}`}
                    onClick={() => setStatusConfirmTarget(w)}
                    className={isActive ? 'text-[#DC4444]' : 'text-[#16845B]'}
                  >
                    <Power className="w-3.5 h-3.5" />
                    {isActive ? 'Deactivate' : 'Activate'}
                  </Button>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {/* View Warehouse & Vendor Details Modal */}
      <Modal
        open={Boolean(detailTarget)}
        onClose={() => {
          setDetailTarget(null);
          setDetailPayload(null);
        }}
        title={activeWh ? `${activeWh.warehouseName || activeWh.name}` : 'Vendor Warehouse Details'}
        maxWidth="lg"
      >
        {activeWh && (
          <div className="space-y-4 text-xs">
            <div className="rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] p-3 flex items-start gap-2.5 text-[#25251F]">
              <ShieldCheck className="w-4 h-4 text-[#1A1A19] shrink-0 mt-0.5" />
              <div className="leading-relaxed">
                {detailPayload?.ownershipNotice ||
                  'This warehouse is owned and operated by the vendor. BUILDORA 60 uses this record strictly as a verified logistics pickup directory and does not hold company stock here.'}
              </div>
            </div>

            {detailLoading && (
              <div className="text-[11px] text-[#6F6E65]">Loading full vendor &amp; location metadata...</div>
            )}

            {/* 1. Warehouse Info */}
            <div className="rounded-xl border border-[#E8E5D9] bg-white p-4 space-y-2.5">
              <div className="flex items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
                <h4 className="font-bold text-[#25251F] flex items-center gap-1.5">
                  <Building2 className="w-4 h-4 text-[#1A1A19]" />
                  Warehouse Information
                </h4>
                <Badge
                  variant={
                    activeWh.isActive !== false && activeWh.status !== 'INACTIVE' ? 'success' : 'error'
                  }
                >
                  {activeWh.isActive !== false && activeWh.status !== 'INACTIVE' ? 'ACTIVE' : 'INACTIVE'}
                </Badge>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Warehouse Name
                  </div>
                  <div className="font-semibold text-[#25251F] mt-0.5">
                    {activeWh.warehouseName || activeWh.name}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Warehouse Reference ID
                  </div>
                  <div className="font-mono text-[#25251F] mt-0.5">{activeWh.id}</div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Registration Date
                  </div>
                  <div className="text-[#25251F] mt-0.5">
                    {formatRegDate(activeWh.registrationDate || activeWh.createdAt)}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Pickup Designation
                  </div>
                  <div className="text-[#25251F] mt-0.5">
                    {activeWh.isPrimary ? 'Primary Vendor Pickup Point' : 'Additional Vendor Dispatch Location'}
                  </div>
                </div>
              </div>
            </div>

            {/* 2. Vendor Info */}
            <div className="rounded-xl border border-[#E8E5D9] bg-white p-4 space-y-2.5">
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
                <h4 className="font-bold text-[#25251F] flex items-center gap-1.5">
                  <Store className="w-4 h-4 text-[#1A1A19]" />
                  Owner Vendor Information
                </h4>
                {(detailVendor.id || activeWh.vendorId) && (
                  <Button
                    size="sm"
                    variant="secondary"
                    onClick={() => {
                      const vid = detailVendor.id || activeWh.vendorId;
                      setDetailTarget(null);
                      navigate(`/vendors?vendorId=${encodeURIComponent(vid)}`);
                    }}
                  >
                    <ExternalLink className="w-3.5 h-3.5" />
                    Inspect Vendor Profile
                  </Button>
                )}
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Vendor Business Name
                  </div>
                  <div className="font-semibold text-[#25251F] mt-0.5">
                    {detailVendor.businessName || activeWh.vendorName || '—'}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Vendor ID &amp; Status
                  </div>
                  <div className="mt-0.5 flex items-center gap-2">
                    <span className="font-mono text-[#25251F]">
                      {detailVendor.id || activeWh.vendorId || '—'}
                    </span>
                    {(detailVendor.registrationStatus || activeWh.vendorStatus) && (
                      <Badge variant="default">
                        {detailVendor.registrationStatus || activeWh.vendorStatus}
                      </Badge>
                    )}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Authorized Contact
                  </div>
                  <div className="text-[#25251F] mt-0.5 space-y-0.5">
                    <div>{detailVendor.contactPerson || activeWh.vendorContactName || '—'}</div>
                    {(detailVendor.email || activeWh.vendorEmail) && (
                      <div className="text-[#6F6E65] flex items-center gap-1">
                        <Mail className="w-3 h-3" />
                        {detailVendor.email || activeWh.vendorEmail}
                      </div>
                    )}
                    {(detailVendor.phone || activeWh.vendorPhone) && (
                      <div className="text-[#6F6E65] flex items-center gap-1 font-mono">
                        <Phone className="w-3 h-3" />
                        {detailVendor.phone || activeWh.vendorPhone}
                      </div>
                    )}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Vendor Business Address
                  </div>
                  <div className="text-[#25251F] mt-0.5 leading-snug">
                    {detailVendor.registeredBusinessAddress || activeWh.vendorBusinessAddress || '—'}
                  </div>
                </div>
              </div>
            </div>

            {/* 3. Pickup Location */}
            <div className="rounded-xl border border-[#E8E5D9] bg-white p-4 space-y-2.5">
              <div className="flex items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
                <h4 className="font-bold text-[#25251F] flex items-center gap-1.5">
                  <MapPin className="w-4 h-4 text-[#1A1A19]" />
                  Pickup Location Details
                </h4>
                <Badge variant="default">
                  {(detailPickup.locationSource || activeWh.locationSource) === 'vendorProvidedLocation'
                    ? 'Vendor Provided Location'
                    : 'Registered Business Address'}
                </Badge>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="sm:col-span-2">
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Complete Pickup Address
                  </div>
                  <div className="text-[#25251F] mt-0.5 leading-snug">
                    {detailPickup.addressSnapshot ||
                      activeWh.addressSnapshot ||
                      detailPickup.address ||
                      activeWh.address ||
                      '—'}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">City / State</div>
                  <div className="text-[#25251F] mt-0.5">
                    {[detailPickup.city || activeWh.city, detailPickup.state || activeWh.state]
                      .filter(Boolean)
                      .join(', ') || '—'}
                  </div>
                </div>
                <div>
                  <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">
                    Pincode / Country
                  </div>
                  <div className="text-[#25251F] mt-0.5 font-mono">
                    {detailPickup.pincode || activeWh.pincode || '—'} •{' '}
                    {detailPickup.country || activeWh.country || 'India'}
                  </div>
                </div>
                {hasValidCoordinates(detailPickup.latitude ? detailPickup : activeWh) && (
                  <div className="sm:col-span-2 pt-1">
                    <a
                      href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(
                        `${detailPickup.latitude ?? activeWh.latitude},${detailPickup.longitude ?? activeWh.longitude}`
                      )}`}
                      target="_blank"
                      rel="noreferrer"
                      className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#1A1A19] underline"
                    >
                      <ExternalLink className="w-3.5 h-3.5" />
                      Open Coordinates in Map ({detailPickup.latitude ?? activeWh.latitude},{' '}
                      {detailPickup.longitude ?? activeWh.longitude})
                    </a>
                  </div>
                )}
              </div>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-[#E8E5D9]">
              <Button
                size="sm"
                variant="secondary"
                className={
                  activeWh.isActive !== false && activeWh.status !== 'INACTIVE'
                    ? 'text-[#DC4444]'
                    : 'text-[#16845B]'
                }
                onClick={() => setStatusConfirmTarget(activeWh)}
              >
                <Power className="w-3.5 h-3.5" />
                {activeWh.isActive !== false && activeWh.status !== 'INACTIVE'
                  ? 'Deactivate Pickup Location'
                  : 'Activate Pickup Location'}
              </Button>
              <Button
                size="sm"
                onClick={() => {
                  setDetailTarget(null);
                  setDetailPayload(null);
                }}
              >
                Close
              </Button>
            </div>
          </div>
        )}
      </Modal>

      {/* Activate / Deactivate Confirmation Modal */}
      <Modal
        open={Boolean(statusConfirmTarget)}
        onClose={() => setStatusConfirmTarget(null)}
        title={
          statusConfirmTarget?.isActive === false || statusConfirmTarget?.status === 'INACTIVE'
            ? 'Activate Vendor Warehouse'
            : 'Deactivate Vendor Warehouse'
        }
        maxWidth="sm"
      >
        {statusConfirmTarget && (
          <div className="space-y-4 text-xs">
            <div className="flex items-start gap-2.5 text-[#25251F] leading-relaxed">
              <AlertTriangle className="w-4 h-4 text-[#D97706] shrink-0 mt-0.5" />
              <p>
                {statusConfirmTarget.isActive === false || statusConfirmTarget.status === 'INACTIVE' ? (
                  <>
                    Activate <strong>{statusConfirmTarget.warehouseName || statusConfirmTarget.name}</strong>?
                    It will become eligible again for new order staging and delivery partner pickup assignments.
                  </>
                ) : (
                  <>
                    Deactivate <strong>{statusConfirmTarget.warehouseName || statusConfirmTarget.name}</strong>?
                    Deactivated warehouses are excluded from new pickups and deliveries, while historical orders, shipments, and records are safely preserved.
                  </>
                )}
              </p>
            </div>
            <div className="flex justify-end gap-2 pt-2 border-t border-[#E8E5D9]">
              <Button variant="secondary" size="sm" onClick={() => setStatusConfirmTarget(null)}>
                Cancel
              </Button>
              <Button
                size="sm"
                data-testid="confirm-toggle-warehouse-status"
                disabled={Boolean(updatingStatusId)}
                onClick={() => void handleConfirmToggleStatus()}
              >
                {updatingStatusId
                  ? 'Updating...'
                  : statusConfirmTarget.isActive === false || statusConfirmTarget.status === 'INACTIVE'
                    ? 'Confirm Activate'
                    : 'Confirm Deactivate'}
              </Button>
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
};

export const WarehousesPage = InventoryPage;
