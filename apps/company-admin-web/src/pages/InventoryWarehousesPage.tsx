import React, { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Building2,
  Edit3,
  Eye,
  LayoutGrid,
  List,
  MapPin,
  Phone,
  Plus,
  Power,
  RefreshCw,
  RotateCcw,
  Search,
  Store,
  User,
} from 'lucide-react';
import { adminApi, formatINR } from '../services/adminApi';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  Modal,
  PageHeader,
  useToastStore,
} from '../components/ui';
import { WarehouseFormModal } from '../components/WarehouseFormModal';

type ViewMode = 'GRID' | 'LIST';

export const InventoryPage: React.FC<{ defaultTab?: 'INVENTORY' | 'WAREHOUSES' }> = () => {
  const navigate = useNavigate();
  const pushToast = useToastStore((s) => s.push);

  const [viewMode, setViewMode] = useState<ViewMode>('GRID');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [allWhForCounts, setAllWhForCounts] = useState<any[]>([]);
  const [vendors, setVendors] = useState<any[]>([]);
  const [cities, setCities] = useState<string[]>([]);
  const [vendorAssignedCount, setVendorAssignedCount] = useState<number>(0);

  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [vendorFilter, setVendorFilter] = useState('ALL');
  const [cityFilter, setCityFilter] = useState('ALL');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'ACTIVE' | 'INACTIVE'>('ALL');

  const [formOpen, setFormOpen] = useState(false);
  const [editingWarehouse, setEditingWarehouse] = useState<any | null>(null);

  const [statusConfirmTarget, setStatusConfirmTarget] = useState<any | null>(null);
  const [updatingStatusId, setUpdatingStatusId] = useState<string | null>(null);

  const loadDirectory = async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const hasFiltersNow =
        Boolean(search.trim()) ||
        vendorFilter !== 'ALL' ||
        cityFilter !== 'ALL' ||
        statusFilter !== 'ALL';
      const [dirRes, unfilteredList, vendorList] = await Promise.all([
        adminApi.getWarehouses({
          search: search.trim() || undefined,
          vendorId: vendorFilter,
          city: cityFilter,
          status: statusFilter,
          includeMeta: true,
        }),
        hasFiltersNow ? adminApi.getWarehouses() : Promise.resolve(null),
        vendors.length ? Promise.resolve(vendors) : adminApi.getVendors('ALL', ''),
      ]);

      const whRows = Array.isArray(dirRes?.warehouses)
        ? dirRes.warehouses
        : Array.isArray(dirRes)
          ? dirRes
          : [];
      setWarehouses(whRows);
      setAllWhForCounts(Array.isArray(unfilteredList) ? unfilteredList : whRows);
      setCities(Array.isArray(dirRes?.cities) ? dirRes.cities : []);
      setVendorAssignedCount(
        typeof dirRes?.vendorAssignedCount === 'number'
          ? dirRes.vendorAssignedCount
          : whRows.length
      );
      if (Array.isArray(vendorList)) {
        setVendors(vendorList);
      }
    } catch (err: any) {
      setError(err?.message || 'Unable to load warehouse directory.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setSearch(searchInput);
    }, 220);
    return () => window.clearTimeout(timer);
  }, [searchInput]);

  useEffect(() => {
    void loadDirectory();
  }, [search, vendorFilter, cityFilter, statusFilter]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detailEvt = (evt as CustomEvent).detail || {};
      if (
        detailEvt.event === 'inventory.updated' ||
        detailEvt.event === 'serviceability.updated'
      ) {
        void loadDirectory(true);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [search, vendorFilter, cityFilter, statusFilter]);

  const kpis = useMemo(() => {
    const total = warehouses.length;
    const active = warehouses.filter((w) => w.isActive !== false).length;
    const totalSkus = warehouses.reduce((s, w) => s + Number(w.skuCount || 0), 0);
    const availableUnits = warehouses.reduce((s, w) => s + Number(w.availableUnits || 0), 0);
    const reservedUnits = warehouses.reduce((s, w) => s + Number(w.reservedUnits || 0), 0);
    const valuation = warehouses.reduce((s, w) => s + Number(w.valuation || 0), 0);
    return { total, active, totalSkus, availableUnits, reservedUnits, valuation };
  }, [warehouses]);

  const hasActiveFilters =
    Boolean(searchInput.trim()) ||
    vendorFilter !== 'ALL' ||
    cityFilter !== 'ALL' ||
    statusFilter !== 'ALL';

  const resetFilters = () => {
    setSearchInput('');
    setSearch('');
    setVendorFilter('ALL');
    setCityFilter('ALL');
    setStatusFilter('ALL');
  };

  const handleConfirmToggleStatus = async () => {
    if (!statusConfirmTarget) return;
    const nextActive = statusConfirmTarget.isActive === false;
    setUpdatingStatusId(statusConfirmTarget.id);
    try {
      await adminApi.updateWarehouse(statusConfirmTarget.id, { isActive: nextActive });
      pushToast({
        title: nextActive ? 'Warehouse Activated' : 'Warehouse Deactivated',
        message: nextActive
          ? `${statusConfirmTarget.name} activated.`
          : `${statusConfirmTarget.name} deactivated. Historical records preserved.`,
      });
      setStatusConfirmTarget(null);
      await loadDirectory(true);
    } catch (err: any) {
      pushToast({
        title: 'Status Update Failed',
        message: err?.message || 'Failed to update warehouse status',
        variant: 'error',
      });
    } finally {
      setUpdatingStatusId(null);
    }
  };

  const selectedVendorName = useMemo(() => {
    if (vendorFilter === 'ALL') return '';
    return vendors.find((v) => v.id === vendorFilter)?.businessName || vendorFilter;
  }, [vendorFilter, vendors]);

  const vendorWhCountMap = useMemo(() => {
    const counts = new Map<string, number>();
    for (const w of allWhForCounts) {
      const ids: string[] = Array.isArray(w.assignedVendorIds)
        ? w.assignedVendorIds
        : w.vendorId
          ? [w.vendorId]
          : [];
      for (const vid of new Set(ids)) {
        counts.set(vid, (counts.get(vid) || 0) + 1);
      }
    }
    return counts;
  }, [allWhForCounts]);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Warehouses"
        description="Manage multi-vendor fulfillment hubs, vendor assignments, service coverage, and warehouse-level inventory."
        actions={
          <div className="flex flex-wrap items-center gap-2">
            <div className="inline-flex items-center rounded-lg border border-[#E8E5D9] bg-white p-0.5">
              <button
                type="button"
                data-testid="warehouse-view-grid"
                onClick={() => setViewMode('GRID')}
                className={`inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-md transition ${
                  viewMode === 'GRID'
                    ? 'bg-[#EFD30B] text-[#1A1A19]'
                    : 'text-[#6F6E65] hover:text-[#25251F]'
                }`}
              >
                <LayoutGrid className="w-3.5 h-3.5" />
                Grid View
              </button>
              <button
                type="button"
                data-testid="warehouse-view-list"
                onClick={() => setViewMode('LIST')}
                className={`inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold rounded-md transition ${
                  viewMode === 'LIST'
                    ? 'bg-[#EFD30B] text-[#1A1A19]'
                    : 'text-[#6F6E65] hover:text-[#25251F]'
                }`}
              >
                <List className="w-3.5 h-3.5" />
                List View
              </button>
            </div>
            <Button
              variant="secondary"
              size="sm"
              onClick={() => void loadDirectory()}
            >
              <RefreshCw className="w-3.5 h-3.5" />
              Refresh
            </Button>
            <Button
              data-testid="add-warehouse-btn"
              onClick={() => {
                setEditingWarehouse(null);
                setFormOpen(true);
              }}
            >
              <Plus className="w-4 h-4" />
              Add Warehouse
            </Button>
          </div>
        }
      />

      {/* KPI Summary Strip */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Fulfillment Hubs
          </div>
          <div className="text-xl font-bold text-[#25251F] mt-1">{kpis.total}</div>
          <div className="text-xs text-[#6F6E65] mt-0.5">{kpis.active} Active</div>
        </Card>
        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Active SKUs
          </div>
          <div className="text-xl font-bold text-[#25251F] mt-1">{kpis.totalSkus}</div>
          <div className="text-xs text-[#6F6E65] mt-0.5">Across filtered hubs</div>
        </Card>
        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Available Stock
          </div>
          <div className="text-xl font-bold text-[#16845B] mt-1">
            {kpis.availableUnits.toLocaleString('en-IN')}
          </div>
          <div className="text-xs text-[#6F6E65] mt-0.5">Sellable units</div>
        </Card>
        <Card className="p-3.5 border border-[#E8E5D9]">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Reserved Units
          </div>
          <div className="text-xl font-bold text-[#D97706] mt-1">
            {kpis.reservedUnits.toLocaleString('en-IN')}
          </div>
          <div className="text-xs text-[#6F6E65] mt-0.5">Allocated to orders</div>
        </Card>
        <Card className="p-3.5 border border-[#E8E5D9] col-span-2 md:col-span-1">
          <div className="text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
            Stock Valuation
          </div>
          <div className="text-xl font-bold text-[#25251F] mt-1">
            {formatINR(kpis.valuation)}
          </div>
          <div className="text-xs text-[#6F6E65] mt-0.5">Available inventory value</div>
        </Card>
      </div>

      {/* Filters Toolbar */}
      <Card className="p-4 border border-[#E8E5D9]">
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3 items-end">
          <div className="lg:col-span-4">
            <label className="block text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65] mb-1">
              Search Name / Code / Pincode
            </label>
            <div className="relative">
              <Search className="w-4 h-4 text-[#6F6E65] absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                data-testid="warehouse-search-input"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
                placeholder="Search warehouse name, code, city or pincode..."
                className="w-full pl-9 pr-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#1A1A19]"
              />
            </div>
          </div>

          <div className="lg:col-span-3">
            <label className="block text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65] mb-1">
              Filter by Vendor
            </label>
            <select
              data-testid="warehouse-vendor-filter"
              value={vendorFilter}
              onChange={(e) => setVendorFilter(e.target.value)}
              className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#1A1A19]"
            >
              <option value="ALL">All Vendors</option>
              {vendors.map((v) => {
                const count = vendorWhCountMap.get(v.id) || 0;
                return (
                  <option key={v.id} value={v.id}>
                    {v.businessName} ({count})
                  </option>
                );
              })}
            </select>
          </div>

          <div className="lg:col-span-2">
            <label className="block text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65] mb-1">
              City / Location
            </label>
            <select
              data-testid="warehouse-city-filter"
              value={cityFilter}
              onChange={(e) => setCityFilter(e.target.value)}
              className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#1A1A19]"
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
            <label className="block text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65] mb-1">
              Status
            </label>
            <select
              data-testid="warehouse-status-filter"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value as any)}
              className="w-full px-3 py-2 text-xs bg-white border border-[#E8E5D9] rounded-lg focus:outline-none focus:border-[#1A1A19]"
            >
              <option value="ALL">All Status</option>
              <option value="ACTIVE">Active Only</option>
              <option value="INACTIVE">Inactive Only</option>
            </select>
          </div>

          <div className="lg:col-span-1 flex justify-end">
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
            data-testid="vendor-assigned-count-banner"
            className="mt-3 pt-3 border-t border-[#E8E5D9] flex flex-wrap items-center justify-between gap-2 text-xs"
          >
            <div className="flex items-center gap-2 text-[#25251F]">
              <Store className="w-3.5 h-3.5 text-[#1A1A19]" />
              <span>
                Vendor <strong>{selectedVendorName}</strong> is assigned to{' '}
                <Badge variant="warning">{vendorAssignedCount} warehouse(s)</Badge>
              </span>
            </div>
            <button
              type="button"
              onClick={() => setVendorFilter('ALL')}
              className="text-xs font-semibold text-[#6F6E65] hover:text-[#25251F] underline"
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
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {[1, 2, 3].map((idx) => (
            <Card key={idx} className="p-5 animate-pulse space-y-3 border border-[#E8E5D9]">
              <div className="h-4 w-1/2 bg-[#F2F0E8] rounded" />
              <div className="h-3 w-1/3 bg-[#F2F0E8] rounded" />
              <div className="h-16 bg-[#F2F0E8] rounded" />
              <div className="h-8 bg-[#F2F0E8] rounded" />
            </Card>
          ))}
        </div>
      ) : warehouses.length === 0 ? (
        <EmptyState
          title="No warehouses found"
          description={
            hasActiveFilters
              ? 'No warehouses match your current search or filter criteria.'
              : 'Add your first fulfillment warehouse to assign vendors and manage hub inventory.'
          }
          action={
            hasActiveFilters ? (
              <Button variant="secondary" onClick={resetFilters}>
                Reset Filters
              </Button>
            ) : (
              <Button
                onClick={() => {
                  setEditingWarehouse(null);
                  setFormOpen(true);
                }}
              >
                <Plus className="w-4 h-4" />
                Add Warehouse
              </Button>
            )
          }
        />
      ) : viewMode === 'GRID' ? (
        <div
          data-testid="warehouses-grid-view"
          className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4"
        >
          {warehouses.map((w) => {
            const isActive = w.isActive !== false;
            return (
              <Card
                key={w.id}
                data-testid={`warehouse-card-${w.id}`}
                className="p-5 border border-[#E8E5D9] flex flex-col justify-between gap-4 hover:border-[#1A1A19]/40 transition"
              >
                <div className="space-y-3">
                  {/* Card Header */}
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex items-center gap-2">
                        <div className="w-8 h-8 rounded-lg bg-[#1A1A19] text-[#EFD30B] flex items-center justify-center shrink-0">
                          <Building2 className="w-4 h-4" />
                        </div>
                        <div className="min-w-0">
                          <h3 className="text-sm font-bold text-[#25251F] truncate">{w.name}</h3>
                          <div className="text-[11px] font-mono text-[#6F6E65]">
                            {w.code || w.id.toUpperCase()}
                          </div>
                        </div>
                      </div>
                    </div>
                    <Badge variant={isActive ? 'success' : 'error'}>
                      {isActive ? 'Active' : 'Inactive'}
                    </Badge>
                  </div>

                  {/* Full Address & City / State / Pincode */}
                  <div className="rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] p-3 text-xs space-y-1">
                    <div className="flex items-start gap-1.5 text-[#25251F]">
                      <MapPin className="w-3.5 h-3.5 text-[#6F6E65] shrink-0 mt-0.5" />
                      <span className="leading-snug">{w.address || '—'}</span>
                    </div>
                    <div className="pl-5 text-[#6F6E65]">
                      {[w.city, w.state, w.pincode].filter(Boolean).join(', ')}
                    </div>
                  </div>

                  {/* Operational Counts */}
                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-center">
                    <div className="rounded-lg border border-[#E8E5D9] bg-white px-1.5 py-2">
                      <div className="text-[9.5px] font-semibold uppercase whitespace-nowrap text-[#6F6E65]">
                        Vendors
                      </div>
                      <div className="text-sm font-bold text-[#25251F] mt-0.5">
                        {Number(w.assignedVendorCount ?? 0)}
                      </div>
                    </div>
                    <div className="rounded-lg border border-[#E8E5D9] bg-white px-1.5 py-2">
                      <div className="text-[9.5px] font-semibold uppercase whitespace-nowrap text-[#6F6E65]">
                        Active SKUs
                      </div>
                      <div className="text-sm font-bold text-[#25251F] mt-0.5">
                        {Number(w.skuCount ?? 0)}
                      </div>
                    </div>
                    <div className="rounded-lg border border-[#E8E5D9] bg-white px-1.5 py-2">
                      <div className="text-[9.5px] font-semibold uppercase whitespace-nowrap text-[#6F6E65]">
                        Available
                      </div>
                      <div className="text-sm font-bold text-[#16845B] mt-0.5">
                        {Number(w.availableUnits ?? 0).toLocaleString('en-IN')}
                      </div>
                    </div>
                    <div className="rounded-lg border border-[#E8E5D9] bg-white px-1.5 py-2">
                      <div className="text-[9.5px] font-semibold uppercase whitespace-nowrap text-[#6F6E65]">
                        Reserved
                      </div>
                      <div className="text-sm font-bold text-[#D97706] mt-0.5">
                        {Number(w.reservedUnits ?? 0).toLocaleString('en-IN')}
                      </div>
                    </div>
                  </div>

                  {/* Warehouse Manager / Contact */}
                  <div className="flex flex-wrap items-center justify-between gap-2 text-xs text-[#6F6E65] pt-1">
                    <span className="inline-flex items-center gap-1.5 text-[#25251F] font-medium">
                      <User className="w-3.5 h-3.5 text-[#6F6E65]" />
                      {w.contactPerson || 'Unassigned Manager'}
                    </span>
                    <span className="inline-flex items-center gap-1 font-mono text-[11px]">
                      <Phone className="w-3 h-3" />
                      {w.phone || '—'}
                    </span>
                  </div>
                </div>

                {/* Card Actions */}
                <div className="pt-3 border-t border-[#E8E5D9] flex flex-wrap items-center gap-2">
                  <Button
                    size="sm"
                    data-testid={`view-warehouse-${w.id}`}
                    onClick={() => navigate(`/warehouses/${encodeURIComponent(w.id)}`)}
                    className="flex-1 justify-center"
                  >
                    <Eye className="w-3.5 h-3.5" />
                    View Warehouse
                  </Button>
                  <Button
                    size="sm"
                    variant="secondary"
                    data-testid={`edit-warehouse-${w.id}`}
                    onClick={() => {
                      setEditingWarehouse(w);
                      setFormOpen(true);
                    }}
                  >
                    <Edit3 className="w-3.5 h-3.5" />
                    Edit
                  </Button>
                  <Button
                    size="sm"
                    variant="secondary"
                    data-testid={`toggle-warehouse-${w.id}`}
                    onClick={() => setStatusConfirmTarget(w)}
                    className={
                      isActive
                        ? 'text-[#DC4444] hover:border-[#DC4444]'
                        : 'text-[#16845B] hover:border-[#16845B]'
                    }
                  >
                    <Power className="w-3.5 h-3.5" />
                    {isActive ? 'Deactivate' : 'Activate'}
                  </Button>
                </div>
              </Card>
            );
          })}
        </div>
      ) : (
        <Card data-testid="warehouses-list-view" className="overflow-hidden border border-[#E8E5D9]">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-[#E8E5D9] bg-[#F2F0E8] text-[11px] font-semibold uppercase tracking-wide text-[#6F6E65]">
                  <th className="py-3 px-4">Warehouse</th>
                  <th className="py-3 px-4">Location</th>
                  <th className="py-3 px-4 text-right">Vendors</th>
                  <th className="py-3 px-4 text-right">Active SKUs</th>
                  <th className="py-3 px-4 text-right">Available Stock</th>
                  <th className="py-3 px-4 text-right">Reserved Stock</th>
                  <th className="py-3 px-4">Manager</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] text-xs">
                {warehouses.map((w) => {
                  const isActive = w.isActive !== false;
                  return (
                    <tr
                      key={w.id}
                      data-testid={`warehouse-row-${w.id}`}
                      className="hover:bg-[#F9F8F4] transition-colors"
                    >
                      <td className="py-3 px-4">
                        <div className="font-semibold text-[#25251F]">{w.name}</div>
                        <div className="text-[11px] font-mono text-[#6F6E65]">
                          {w.code || w.id.toUpperCase()}
                        </div>
                      </td>
                      <td className="py-3 px-4">
                        <div className="text-[#25251F] font-medium">
                          {[w.city, w.state].filter(Boolean).join(', ') || '—'}
                        </div>
                        <div className="text-[11px] text-[#6F6E65] font-mono">{w.pincode}</div>
                      </td>
                      <td className="py-3 px-4 text-right font-semibold text-[#25251F]">
                        {Number(w.assignedVendorCount ?? 0)}
                      </td>
                      <td className="py-3 px-4 text-right font-semibold text-[#25251F]">
                        {Number(w.skuCount ?? 0)}
                      </td>
                      <td className="py-3 px-4 text-right font-bold text-[#16845B]">
                        {Number(w.availableUnits ?? 0).toLocaleString('en-IN')}
                      </td>
                      <td className="py-3 px-4 text-right font-semibold text-[#D97706]">
                        {Number(w.reservedUnits ?? 0).toLocaleString('en-IN')}
                      </td>
                      <td className="py-3 px-4">
                        <div className="text-[#25251F]">{w.contactPerson || '—'}</div>
                        <div className="text-[11px] font-mono text-[#6F6E65]">{w.phone || '—'}</div>
                      </td>
                      <td className="py-3 px-4">
                        <Badge variant={isActive ? 'success' : 'error'}>
                          {isActive ? 'Active' : 'Inactive'}
                        </Badge>
                      </td>
                      <td className="py-3 px-4">
                        <div className="flex items-center justify-end gap-1.5">
                          <Button
                            size="sm"
                            onClick={() => navigate(`/warehouses/${encodeURIComponent(w.id)}`)}
                          >
                            View Warehouse
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => {
                              setEditingWarehouse(w);
                              setFormOpen(true);
                            }}
                          >
                            Edit
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => setStatusConfirmTarget(w)}
                            className={isActive ? 'text-[#DC4444]' : 'text-[#16845B]'}
                          >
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
      )}

      {/* Add / Edit Warehouse Modal */}
      <WarehouseFormModal
        open={formOpen}
        editingWarehouse={editingWarehouse}
        vendors={vendors}
        onClose={() => {
          setFormOpen(false);
          setEditingWarehouse(null);
        }}
        onSaved={() => loadDirectory(true)}
      />

      {/* Activate / Deactivate Confirmation Modal */}
      <Modal
        open={Boolean(statusConfirmTarget)}
        onClose={() => setStatusConfirmTarget(null)}
        title={
          statusConfirmTarget?.isActive === false
            ? 'Activate Warehouse'
            : 'Deactivate Warehouse'
        }
        maxWidth="sm"
      >
        {statusConfirmTarget && (
          <div className="space-y-4 text-xs">
            <p className="text-[#25251F] leading-relaxed">
              {statusConfirmTarget.isActive === false ? (
                <>
                  Activate <strong>{statusConfirmTarget.name}</strong> (
                  <span className="font-mono">{statusConfirmTarget.code || statusConfirmTarget.id}</span>
                  )? It will resume active fulfillment availability.
                </>
              ) : (
                <>
                  Deactivate <strong>{statusConfirmTarget.name}</strong> (
                  <span className="font-mono">{statusConfirmTarget.code || statusConfirmTarget.id}</span>
                  )? Existing inventory balances, vendor assignments, and historical movement logs
                  will be safely preserved.
                </>
              )}
            </p>
            <div className="flex justify-end gap-2 pt-2 border-t border-[#E8E5D9]">
              <Button
                variant="secondary"
                size="sm"
                onClick={() => setStatusConfirmTarget(null)}
              >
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
                  : statusConfirmTarget.isActive === false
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
