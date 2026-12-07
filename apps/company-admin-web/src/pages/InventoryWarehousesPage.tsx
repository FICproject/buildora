import React, { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  AlertTriangle,
  Building2,
  Calendar,
  ExternalLink,
  Eye,
  FolderKanban,
  LayoutGrid,
  List,
  Mail,
  MapPin,
  Phone,
  RefreshCw,
  RotateCcw,
  Search,
  ShieldCheck,
  Store,
  UserCheck,
  Warehouse as WarehouseIcon,
} from 'lucide-react';
import { adminApi } from '../services/adminApi';
import { Badge, Button, Card, Drawer, EmptyState } from '../components/ui';

type ViewMode = 'GRID' | 'LIST' | 'GROUPED';

interface WarehouseRecord {
  id: string;
  warehouseId?: string;
  code?: string;
  warehouseName?: string;
  name: string;
  vendorId: string | null;
  vendorName: string;
  vendorStoreName?: string | null;
  vendorApplicationId?: string | null;
  vendorStatus?: string | null;
  vendorEmail?: string | null;
  vendorPhone?: string | null;
  vendorContactName?: string | null;
  vendorBusinessAddress?: string | null;
  vendorTotalWarehouses?: number;
  ownershipMissing?: boolean;
  needsManualReview?: boolean;
  flagReason?: string | null;
  address?: string;
  addressSnapshot?: string;
  city?: string;
  district?: string;
  state?: string;
  pincode?: string;
  country?: string;
  latitude?: number | null;
  longitude?: number | null;
  locationSource?: string | null;
  registrationDate?: string | null;
  createdAt?: string | null;
  isPrimary?: boolean;
  isActive?: boolean;
  status?: string;
}

interface VendorGroup {
  vendorId: string | null;
  vendorName: string;
  vendorEmail?: string | null;
  vendorPhone?: string | null;
  ownershipMissing?: boolean;
  totalWarehouses: number;
  activeWarehouses: number;
  inactiveWarehouses: number;
  warehouses: WarehouseRecord[];
}

interface VendorOption {
  id: string;
  businessName: string;
  storeName?: string | null;
  applicationId?: string | null;
  warehouseCount?: number;
}

interface DirectorySummary {
  totalWarehouses: number;
  activeWarehouses: number;
  inactiveWarehouses: number;
  totalVendorsRepresented: number;
  flaggedLegacyCount?: number;
  overallTotalWarehouses?: number;
  overallActiveWarehouses?: number;
  overallInactiveWarehouses?: number;
  overallTotalVendors?: number;
}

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

function isWarehouseActive(w: WarehouseRecord): boolean {
  return w.isActive !== false && String(w.status || '').toUpperCase() !== 'INACTIVE';
}

export const InventoryPage: React.FC<{ defaultTab?: string }> = () => {
  const navigate = useNavigate();

  const [viewMode, setViewMode] = useState<ViewMode>('GRID');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [warehouses, setWarehouses] = useState<WarehouseRecord[]>([]);
  const [vendorGroups, setVendorGroups] = useState<VendorGroup[]>([]);
  const [cities, setCities] = useState<string[]>([]);
  const [states, setStates] = useState<string[]>([]);
  const [vendors, setVendors] = useState<VendorOption[]>([]);
  const [flaggedLegacyCount, setFlaggedLegacyCount] = useState(0);
  const [summary, setSummary] = useState<DirectorySummary>({
    totalWarehouses: 0,
    activeWarehouses: 0,
    inactiveWarehouses: 0,
    totalVendorsRepresented: 0,
    overallTotalWarehouses: 0,
    overallActiveWarehouses: 0,
    overallInactiveWarehouses: 0,
    overallTotalVendors: 0,
  });

  // Filters & Global Search
  const [searchInput, setSearchInput] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [vendorFilter, setVendorFilter] = useState('ALL');
  const [cityFilter, setCityFilter] = useState('ALL');
  const [stateFilter, setStateFilter] = useState('ALL');
  const [statusFilter, setStatusFilter] = useState('ALL');

  // Read-only Warehouse Details Drawer
  const [selectedWarehouse, setSelectedWarehouse] = useState<WarehouseRecord | null>(null);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setDebouncedSearch(searchInput.trim());
    }, 260);
    return () => window.clearTimeout(timer);
  }, [searchInput]);

  const loadDirectory = async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const res = await adminApi.getWarehouses({
        search: debouncedSearch || undefined,
        vendorId: vendorFilter,
        city: cityFilter,
        state: stateFilter,
        status: statusFilter,
        includeMeta: true,
      });

      const list: WarehouseRecord[] = Array.isArray(res?.warehouses) ? res.warehouses : [];
      setWarehouses(list);
      setVendorGroups(Array.isArray(res?.vendorGroups) ? res.vendorGroups : []);
      if (Array.isArray(res?.cities)) setCities(res.cities);
      if (Array.isArray(res?.states)) setStates(res.states);
      if (Array.isArray(res?.vendors)) setVendors(res.vendors);
      setFlaggedLegacyCount(Number(res?.flaggedLegacyCount || 0));

      const nextSummary: DirectorySummary = res?.summary || {
        totalWarehouses: list.length,
        activeWarehouses: list.filter(isWarehouseActive).length,
        inactiveWarehouses: list.filter((item) => !isWarehouseActive(item)).length,
        totalVendorsRepresented: new Set(list.map((item) => item.vendorId).filter(Boolean)).size,
      };
      setSummary(nextSummary);

      setSelectedWarehouse((prev) => {
        if (!prev) return null;
        return list.find((item) => item.id === prev.id) || prev;
      });
    } catch (err: any) {
      if (!silent) {
        setError(err?.message || 'Unable to load vendor warehouse directory.');
      }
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
      if (detail.event === 'inventory.updated' || detail.event === 'serviceability.updated') {
        void loadDirectory(true);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [debouncedSearch, vendorFilter, cityFilter, stateFilter, statusFilter]);

  const hasActiveFilters = useMemo(
    () =>
      Boolean(debouncedSearch) ||
      vendorFilter !== 'ALL' ||
      cityFilter !== 'ALL' ||
      stateFilter !== 'ALL' ||
      statusFilter !== 'ALL',
    [debouncedSearch, vendorFilter, cityFilter, stateFilter, statusFilter]
  );

  const resetFilters = () => {
    setSearchInput('');
    setDebouncedSearch('');
    setVendorFilter('ALL');
    setCityFilter('ALL');
    setStateFilter('ALL');
    setStatusFilter('ALL');
  };

  const renderOwnershipBlock = (w: WarehouseRecord, compact = false) => {
    if (w.ownershipMissing) {
      return (
        <div
          className={`rounded-xl border border-[#F59E0B]/40 bg-[#FFFBEB] ${
            compact ? 'p-2.5' : 'p-3 min-h-[124px] flex flex-col justify-center'
          }`}
        >
          <div className="flex items-start gap-2">
            <AlertTriangle className="w-4 h-4 text-[#B45309] shrink-0 mt-0.5" />
            <div className="min-w-0">
              <p className="text-[11px] font-bold text-[#92400E]">
                Vendor information unavailable
              </p>
              <p className="text-[10px] text-[#B45309] mt-0.5 leading-snug">
                {w.flagReason || 'Flagged for manual review — no valid vendorId linked.'}
              </p>
            </div>
          </div>
        </div>
      );
    }

    return (
      <div
        className={`rounded-xl border border-[#E8E5D9] bg-[#FAF9F5] ${
          compact ? 'p-2.5' : 'p-3 min-h-[124px] flex flex-col justify-between'
        } space-y-1.5`}
      >
        <div className="flex items-center justify-between gap-2">
          <div className="min-w-0">
            <span className="text-[10px] font-semibold uppercase tracking-wider text-[#8C8A80]">
              Vendor Ownership
            </span>
            <p className="text-xs font-bold text-[#1A1A19] truncate">
              Owned by: {w.vendorName}
            </p>
          </div>
          {typeof w.vendorTotalWarehouses === 'number' && w.vendorTotalWarehouses > 0 && (
            <span className="shrink-0 inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-semibold bg-[#F3F1EA] text-[#4C4B44] border border-[#E8E5D9]">
              {w.vendorTotalWarehouses}{' '}
              {w.vendorTotalWarehouses === 1 ? 'warehouse' : 'warehouses'}
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 gap-1 text-[11px] text-[#4C4B44] pt-1 border-t border-[#E8E5D9]/80">
          <div className="flex items-center justify-between gap-2">
            <span className="text-[#8C8A80]">Vendor ID</span>
            <span className="font-mono text-[10px] text-[#25251F] truncate">
              {w.vendorApplicationId || w.vendorId || '—'}
            </span>
          </div>
          <div className="flex items-center justify-between gap-2">
            <span className="text-[#8C8A80] flex items-center gap-1">
              <Mail className="w-3 h-3" />
              Email
            </span>
            <span className="truncate text-[#25251F]" title={w.vendorEmail || undefined}>
              {w.vendorEmail || '—'}
            </span>
          </div>
          <div className="flex items-center justify-between gap-2">
            <span className="text-[#8C8A80] flex items-center gap-1">
              <Phone className="w-3 h-3" />
              Contact
            </span>
            <span className="truncate font-mono text-[10px] text-[#25251F]">
              {w.vendorPhone || '—'}
            </span>
          </div>
        </div>
      </div>
    );
  };

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
        <div>
          <div className="flex flex-wrap items-center gap-2.5">
            <h1 className="text-2xl font-bold text-[#1A1A19] tracking-tight">
              Vendor Warehouse Directory
            </h1>
            <Badge variant="default">Read-Only Directory</Badge>
          </div>
          <p className="text-xs text-[#6F6E65] mt-1">
            View registered pickup and fulfillment warehouses owned by Buildora vendors. Warehouse
            details and status are managed strictly in each vendor&apos;s portal.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {/* View Mode Toggle */}
          <div
            className="inline-flex items-center bg-white border border-[#E8E5D9] rounded-xl p-1"
            role="group"
            aria-label="Directory View Mode"
          >
            <button
              type="button"
              onClick={() => setViewMode('GRID')}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${viewMode === 'GRID'
                ? 'bg-[#EFD30B] text-[#1A1A19]'
                : 'text-[#6F6E65] hover:text-[#1A1A19]'
                }`}
            >
              <LayoutGrid className="w-3.5 h-3.5" />
              Cards
            </button>
            <button
              type="button"
              onClick={() => setViewMode('LIST')}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${viewMode === 'LIST'
                ? 'bg-[#EFD30B] text-[#1A1A19]'
                : 'text-[#6F6E65] hover:text-[#1A1A19]'
                }`}
            >
              <List className="w-3.5 h-3.5" />
              List
            </button>
            <button
              type="button"
              onClick={() => setViewMode('GROUPED')}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${viewMode === 'GROUPED'
                ? 'bg-[#EFD30B] text-[#1A1A19]'
                : 'text-[#6F6E65] hover:text-[#1A1A19]'
                }`}
            >
              <FolderKanban className="w-3.5 h-3.5" />
              Grouped by Vendor
            </button>
          </div>

          <Button
            size="sm"
            variant="secondary"
            onClick={() => void loadDirectory()}
            disabled={loading}
          >
            <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />
            Refresh
          </Button>
        </div>
      </div>

      {/* Dynamic Top Summary Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
        <Card className="p-4 border-[#E8E5D9] bg-white">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0 flex-1">
              <p className="text-[11px] font-semibold uppercase tracking-wider text-[#8C8A80]">
                Total Vendors with Warehouses
              </p>
              <p className="text-2xl font-bold text-[#1A1A19] mt-1">
                {summary.totalVendorsRepresented}
              </p>
              <p className="text-[11px] text-[#6F6E65] mt-0.5">
                {hasActiveFilters && typeof summary.overallTotalVendors === 'number'
                  ? `Showing matching vendors (of ${summary.overallTotalVendors} total)`
                  : 'Registered owning vendors'}
              </p>
            </div>
            <div className="w-9 h-9 min-w-[2.25rem] min-h-[2.25rem] aspect-square shrink-0 rounded-[50%] bg-[#FAF9F5] border border-[#E8E5D9] flex items-center justify-center text-[#1A1A19]">
              <Store className="w-4 h-4 shrink-0" />
            </div>
          </div>
        </Card>

        <Card className="p-4 border-[#E8E5D9] bg-white">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0 flex-1">
              <p className="text-[11px] font-semibold uppercase tracking-wider text-[#8C8A80]">
                Total Registered Vendor Warehouses
              </p>
              <p className="text-2xl font-bold text-[#1A1A19] mt-1">{summary.totalWarehouses}</p>
              <p className="text-[11px] text-[#6F6E65] mt-0.5">
                {hasActiveFilters && typeof summary.overallTotalWarehouses === 'number'
                  ? `Filtered results (of ${summary.overallTotalWarehouses} registered)`
                  : 'Across all vendor portals'}
              </p>
            </div>
            <div className="w-9 h-9 min-w-[2.25rem] min-h-[2.25rem] aspect-square shrink-0 rounded-[50%] bg-[#FEF9D2] border border-[#EFD30B]/50 flex items-center justify-center text-[#1A1A19]">
              <WarehouseIcon className="w-4 h-4 shrink-0" />
            </div>
          </div>
        </Card>

        <Card className="p-4 border-[#E8E5D9] bg-white">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0 flex-1">
              <p className="text-[11px] font-semibold uppercase tracking-wider text-[#8C8A80]">
                Active Vendor Warehouses
              </p>
              <p className="text-2xl font-bold text-[#16845B] mt-1">{summary.activeWarehouses}</p>
              <p className="text-[11px] text-[#6F6E65] mt-0.5">
                Active pickup status recorded by vendor
              </p>
            </div>
            <div className="w-9 h-9 min-w-[2.25rem] min-h-[2.25rem] aspect-square shrink-0 rounded-[50%] bg-[#ECFDF5] border border-[#A7F3D0] flex items-center justify-center text-[#16845B]">
              <ShieldCheck className="w-4 h-4 shrink-0" />
            </div>
          </div>
        </Card>

        <Card className="p-4 border-[#E8E5D9] bg-white">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0 flex-1">
              <p className="text-[11px] font-semibold uppercase tracking-wider text-[#8C8A80]">
                Inactive Vendor Warehouses
              </p>
              <p className="text-2xl font-bold text-[#DC4444] mt-1">
                {summary.inactiveWarehouses}
              </p>
              <p className="text-[11px] text-[#6F6E65] mt-0.5">
                Marked inactive in vendor portal
              </p>
            </div>
            <div className="w-9 h-9 min-w-[2.25rem] min-h-[2.25rem] aspect-square shrink-0 rounded-[50%] bg-[#FEF2F2] border border-[#FECACA] flex items-center justify-center text-[#DC4444]">
              <Building2 className="w-4 h-4 shrink-0" />
            </div>
          </div>
        </Card>
      </div>

      {/* Flagged Legacy Warning (if any record has missing/invalid vendorId) */}
      {flaggedLegacyCount > 0 && (
        <div className="rounded-xl border border-[#F59E0B]/40 bg-[#FFFBEB] px-4 py-3 flex items-start gap-3">
          <AlertTriangle className="w-4 h-4 text-[#B45309] shrink-0 mt-0.5" />
          <div className="text-xs text-[#92400E]">
            <span className="font-semibold">
              {flaggedLegacyCount} warehouse {flaggedLegacyCount === 1 ? 'record' : 'records'}{' '}
              flagged for review:
            </span>{' '}
            Missing or invalid <code className="font-mono text-[11px]">vendorId</code> relationship.
            Displayed as &ldquo;Vendor information unavailable&rdquo; without automatic vendor
            assignment.
          </div>
        </div>
      )}

      {/* Prominent Global Search + Filters */}
      <Card className="p-4 border-[#E8E5D9] bg-white space-y-3">
        <div className="relative">
          <Search className="w-4 h-4 text-[#8C8A80] absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            type="text"
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            placeholder="Search by vendor name, warehouse name, vendor ID, pincode, city..."
            aria-label="Search vendor warehouses"
            className="w-full h-11 pl-10 pr-24 rounded-xl border border-[#E8E5D9] bg-[#FAF9F5] text-sm text-[#1A1A19] placeholder:text-[#8C8A80] focus:outline-none focus:border-[#1A1A19] focus:bg-white transition-colors"
          />
          {searchInput && (
            <button
              type="button"
              onClick={() => {
                setSearchInput('');
                setDebouncedSearch('');
              }}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-xs font-semibold text-[#6F6E65] hover:text-[#1A1A19] px-2 py-1 rounded-md cursor-pointer"
            >
              Clear
            </button>
          )}
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-2.5">
          <select
            value={vendorFilter}
            onChange={(e) => setVendorFilter(e.target.value)}
            aria-label="Filter by Vendor"
            className="h-9 px-3 rounded-lg border border-[#E8E5D9] bg-white text-xs text-[#25251F] focus:outline-none focus:border-[#1A1A19]"
          >
            <option value="ALL">All Vendors ({vendors.length})</option>
            {vendors.map((v) => (
              <option key={v.id} value={v.id}>
                {v.businessName}
                {typeof v.warehouseCount === 'number' ? ` (${v.warehouseCount})` : ''}
              </option>
            ))}
          </select>

          <select
            value={cityFilter}
            onChange={(e) => setCityFilter(e.target.value)}
            aria-label="Filter by City"
            className="h-9 px-3 rounded-lg border border-[#E8E5D9] bg-white text-xs text-[#25251F] focus:outline-none focus:border-[#1A1A19]"
          >
            <option value="ALL">All Cities ({cities.length})</option>
            {cities.map((c) => (
              <option key={c} value={c}>
                {c}
              </option>
            ))}
          </select>

          <select
            value={stateFilter}
            onChange={(e) => setStateFilter(e.target.value)}
            aria-label="Filter by State"
            className="h-9 px-3 rounded-lg border border-[#E8E5D9] bg-white text-xs text-[#25251F] focus:outline-none focus:border-[#1A1A19]"
          >
            <option value="ALL">All States ({states.length})</option>
            {states.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>

          <select
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
            aria-label="Filter by Warehouse Status"
            className="h-9 px-3 rounded-lg border border-[#E8E5D9] bg-white text-xs text-[#25251F] focus:outline-none focus:border-[#1A1A19]"
          >
            <option value="ALL">All Statuses</option>
            <option value="ACTIVE">Active Only</option>
            <option value="INACTIVE">Inactive Only</option>
          </select>

          <Button
            size="sm"
            variant="secondary"
            onClick={resetFilters}
            disabled={!hasActiveFilters}
            className="h-9 w-full justify-center"
          >
            <RotateCcw className="w-3.5 h-3.5" />
            Reset Filters
          </Button>
        </div>

        {/* Dynamic Match Summary Strip */}
        <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t border-[#E8E5D9] text-xs">
          <div className="flex flex-wrap items-center gap-3 text-[#4C4B44]">
            <span className="font-bold text-[#1A1A19]">
              Total Warehouses: {summary.totalWarehouses}
            </span>
            <span className="text-[#8C8A80]">&bull;</span>
            <span>
              Matching Vendors:{' '}
              <strong className="text-[#1A1A19]">{summary.totalVendorsRepresented}</strong>
            </span>
            {hasActiveFilters && (
              <>
                <span className="text-[#8C8A80]">&bull;</span>
                <span className="text-[#16845B] font-medium">
                  {summary.activeWarehouses} active
                </span>
                <span className="text-[#DC4444] font-medium">
                  {summary.inactiveWarehouses} inactive
                </span>
              </>
            )}
          </div>
          <span className="text-[11px] text-[#8C8A80]">
            Read-only directory &bull; Search covers vendor name, vendor ID, email, contact,
            warehouse ID, pincode, city &amp; state
          </span>
        </div>
      </Card>

      {/* Main Content */}
      {error ? (
        <Card className="p-8 text-center border-[#FECACA] bg-white">
          <p className="text-sm font-semibold text-[#DC4444]">{error}</p>
          <Button size="sm" variant="secondary" className="mt-3" onClick={() => void loadDirectory()}>
            Retry
          </Button>
        </Card>
      ) : loading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {[1, 2, 3, 4, 5, 6].map((idx) => (
            <div
              key={idx}
              className="h-64 rounded-2xl bg-white border border-[#E8E5D9] animate-pulse p-5"
            />
          ))}
        </div>
      ) : warehouses.length === 0 ? (
        <EmptyState
          icon={<WarehouseIcon className="w-7 h-7" />}
          title="No vendor warehouses match your criteria"
          description={
            hasActiveFilters
              ? 'Try clearing or broadening your search query and dropdown filters.'
              : 'No vendors have registered pickup warehouses yet.'
          }
          action={
            hasActiveFilters ? (
              <Button size="sm" variant="secondary" onClick={resetFilters}>
                Reset Filters
              </Button>
            ) : undefined
          }
        />
      ) : viewMode === 'GRID' ? (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {warehouses.map((w) => {
            const active = isWarehouseActive(w);
            return (
              <Card
                key={w.id}
                noPadding
                className="border-[#E8E5D9] hover:border-[#1A1A19]/40 transition-colors bg-white h-full"
              >
                <div className="p-5 flex flex-col justify-between gap-4 h-full">
                  <div className="space-y-3.5">
                    {/* Warehouse Header */}
                    <div className="flex items-start justify-between gap-3">
                      <div className="min-w-0 flex-1">
                        <h2
                          className="text-sm font-bold text-[#1A1A19] leading-snug line-clamp-2 min-h-[2.5rem]"
                          title={w.warehouseName || w.name}
                        >
                          {w.warehouseName || w.name}
                        </h2>
                        <p
                          className="text-[11px] font-mono text-[#6F6E65] mt-1 truncate"
                          title={`ID: ${w.warehouseId || w.code || w.id}`}
                        >
                          ID: {w.warehouseId || w.code || w.id}
                        </p>
                      </div>
                      <div className="shrink-0 flex flex-col items-end gap-1">
                        <Badge variant={active ? 'success' : 'error'}>
                          {active ? 'ACTIVE' : 'INACTIVE'}
                        </Badge>
                        {w.isPrimary && <Badge variant="warning">Primary</Badge>}
                      </div>
                    </div>

                    {/* Vendor Ownership Section */}
                    {renderOwnershipBlock(w)}

                    {/* Pickup Address & Location Info */}
                    <div className="space-y-2 text-xs text-[#4C4B44]">
                      <div className="flex items-start gap-2">
                        <MapPin className="w-3.5 h-3.5 text-[#8C8A80] shrink-0 mt-0.5" />
                        <div className="min-w-0 flex-1">
                          <p className="text-[10px] font-semibold uppercase tracking-wider text-[#8C8A80]">
                            Pickup Address
                          </p>
                          <p
                            className="text-xs text-[#25251F] leading-relaxed line-clamp-2 min-h-[2.5rem]"
                            title={w.address || w.addressSnapshot || 'Address not provided'}
                          >
                            {w.address || w.addressSnapshot || 'Address not provided'}
                          </p>
                        </div>
                      </div>
                      <div className="grid grid-cols-3 gap-2 pt-2 border-t border-[#E8E5D9]/80 text-[11px]">
                        <div className="min-w-0">
                          <span className="block text-[10px] text-[#8C8A80]">Pincode</span>
                          <span className="font-mono font-semibold text-[#1A1A19] truncate block">
                            {w.pincode || '—'}
                          </span>
                        </div>
                        <div className="min-w-0">
                          <span className="block text-[10px] text-[#8C8A80]">City</span>
                          <span className="font-medium text-[#1A1A19] truncate block">
                            {w.city || '—'}
                          </span>
                        </div>
                        <div className="min-w-0">
                          <span className="block text-[10px] text-[#8C8A80]">State</span>
                          <span className="font-medium text-[#1A1A19] truncate block">
                            {w.state || '—'}
                          </span>
                        </div>
                      </div>
                    </div>
                  </div>

                  {/* Read-Only Footer Actions */}
                  <div className="mt-auto pt-3 border-t border-[#E8E5D9] flex items-center justify-between gap-2">
                    <span className="text-[10px] text-[#8C8A80]">
                      Added {formatRegDate(w.registrationDate || w.createdAt)}
                    </span>
                    <Button
                      size="sm"
                      variant="secondary"
                      onClick={() => setSelectedWarehouse(w)}
                      className="shrink-0"
                    >
                      <Eye className="w-3.5 h-3.5" />
                      View Details
                    </Button>
                  </div>
                </div>
              </Card>
            );
          })}
        </div>
      ) : viewMode === 'LIST' ? (
        <Card className="overflow-hidden border-[#E8E5D9] bg-white">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="bg-[#FAF9F5] border-b border-[#E8E5D9] text-[10px] font-bold uppercase tracking-wider text-[#6F6E65]">
                  <th className="py-3 px-4">Warehouse &amp; ID</th>
                  <th className="py-3 px-4">Owning Vendor</th>
                  <th className="py-3 px-4">Pickup Address</th>
                  <th className="py-3 px-4">City / State / Pincode</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4 text-right">Details</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E8E5D9] text-xs">
                {warehouses.map((w) => {
                  const active = isWarehouseActive(w);
                  return (
                    <tr
                      key={w.id}
                      className="hover:bg-[#FAF9F5]/80 transition-colors align-top"
                    >
                      <td className="py-3.5 px-4">
                        <div className="flex items-center gap-1.5 flex-wrap">
                          <span className="font-bold text-[#1A1A19]">
                            {w.warehouseName || w.name}
                          </span>
                          {w.isPrimary && <Badge variant="warning">Primary</Badge>}
                        </div>
                        <p className="text-[11px] font-mono text-[#6F6E65] mt-0.5">
                          {w.warehouseId || w.code || w.id}
                        </p>
                      </td>
                      <td className="py-3.5 px-4 min-w-[220px]">
                        {w.ownershipMissing ? (
                          <div>
                            <span className="inline-flex items-center gap-1 font-semibold text-[#B45309]">
                              <AlertTriangle className="w-3.5 h-3.5" />
                              Vendor information unavailable
                            </span>
                            <p className="text-[10px] text-[#92400E] mt-0.5">
                              {w.flagReason || 'Flagged for review'}
                            </p>
                          </div>
                        ) : (
                          <div className="space-y-0.5">
                            <p className="font-bold text-[#1A1A19]">Owned by: {w.vendorName}</p>
                            <p className="text-[10px] font-mono text-[#6F6E65]">
                              ID: {w.vendorApplicationId || w.vendorId}
                            </p>
                            <p className="text-[11px] text-[#4C4B44]">{w.vendorEmail || '—'}</p>
                            <p className="text-[11px] font-mono text-[#4C4B44]">
                              {w.vendorPhone || '—'}
                            </p>
                          </div>
                        )}
                      </td>
                      <td className="py-3.5 px-4 max-w-[260px]">
                        <p className="text-[#25251F] leading-relaxed break-words">
                          {w.address || w.addressSnapshot || '—'}
                        </p>
                      </td>
                      <td className="py-3.5 px-4 whitespace-nowrap">
                        <p className="font-medium text-[#1A1A19]">
                          {[w.city, w.state].filter(Boolean).join(', ') || '—'}
                        </p>
                        <p className="text-[11px] font-mono text-[#6F6E65] mt-0.5">
                          PIN: {w.pincode || '—'}
                        </p>
                      </td>
                      <td className="py-3.5 px-4 whitespace-nowrap">
                        <Badge variant={active ? 'success' : 'error'}>
                          {active ? 'ACTIVE' : 'INACTIVE'}
                        </Badge>
                      </td>
                      <td className="py-3.5 px-4 text-right whitespace-nowrap">
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => setSelectedWarehouse(w)}
                        >
                          <Eye className="w-3.5 h-3.5" />
                          View Details
                        </Button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </Card>
      ) : (
        /* Grouped by Vendor View */
        <div className="space-y-5">
          {vendorGroups.map((group) => (
            <Card
              key={group.vendorId || 'UNASSIGNED_FLAGGED'}
              className="border-[#E8E5D9] bg-white overflow-hidden"
            >
              <div className="px-5 py-4 bg-[#FAF9F5] border-b border-[#E8E5D9] flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
                <div className="space-y-1">
                  <div className="flex flex-wrap items-center gap-2.5">
                    <h2 className="text-base font-bold text-[#1A1A19]">
                      {group.ownershipMissing ? 'Vendor information unavailable' : group.vendorName}
                    </h2>
                    <Badge variant={group.ownershipMissing ? 'warning' : 'default'}>
                      {group.totalWarehouses}{' '}
                      {group.totalWarehouses === 1 ? 'Warehouse' : 'Warehouses'}
                    </Badge>
                    <span className="text-[11px] font-medium text-[#16845B]">
                      {group.activeWarehouses} active
                    </span>
                    {group.inactiveWarehouses > 0 && (
                      <span className="text-[11px] font-medium text-[#DC4444]">
                        {group.inactiveWarehouses} inactive
                      </span>
                    )}
                  </div>

                  {!group.ownershipMissing ? (
                    <div className="flex flex-wrap items-center gap-3 text-[11px] text-[#6F6E65]">
                      <span>
                        Vendor ID:{' '}
                        <code className="font-mono text-[#25251F]">{group.vendorId}</code>
                      </span>
                      {group.vendorEmail && <span>{group.vendorEmail}</span>}
                      {group.vendorPhone && (
                        <span className="font-mono">{group.vendorPhone}</span>
                      )}
                    </div>
                  ) : (
                    <p className="text-[11px] text-[#92400E]">
                      Flagged warehouse records with missing or invalid vendorId reference.
                    </p>
                  )}
                </div>

                {group.vendorId && !group.ownershipMissing && (
                  <Button
                    size="sm"
                    variant="secondary"
                    onClick={() =>
                      navigate(`/vendors?vendorId=${encodeURIComponent(group.vendorId!)}`)
                    }
                  >
                    <ExternalLink className="w-3.5 h-3.5" />
                    View Vendor Profile
                  </Button>
                )}
              </div>

              <div className="p-4 grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3.5">
                {group.warehouses.map((w) => {
                  const active = isWarehouseActive(w);
                  return (
                    <div
                      key={w.id}
                      className="rounded-xl border border-[#E8E5D9] bg-white p-4 flex flex-col justify-between gap-3 hover:border-[#1A1A19]/40 transition-colors"
                    >
                      <div className="space-y-2">
                        <div className="flex items-start justify-between gap-2">
                          <div className="min-w-0">
                            <p className="text-xs font-bold text-[#1A1A19] break-words">
                              {w.warehouseName || w.name}
                            </p>
                            <p className="text-[10px] font-mono text-[#6F6E65] mt-0.5 break-all">
                              ID: {w.warehouseId || w.code || w.id}
                            </p>
                          </div>
                          <Badge variant={active ? 'success' : 'error'}>
                            {active ? 'ACTIVE' : 'INACTIVE'}
                          </Badge>
                        </div>

                        <p className="text-[11px] text-[#4C4B44] leading-relaxed break-words">
                          {w.address || w.addressSnapshot || 'Address not provided'}
                        </p>

                        <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-[11px] text-[#6F6E65]">
                          <span>
                            {w.city || '—'}, {w.state || '—'}
                          </span>
                          <span className="font-mono font-semibold text-[#1A1A19]">
                            PIN: {w.pincode || '—'}
                          </span>
                        </div>
                      </div>

                      <div className="pt-2.5 border-t border-[#E8E5D9] flex items-center justify-between gap-2">
                        <span className="text-[10px] text-[#8C8A80]">
                          Owned by: {w.vendorName}
                        </span>
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => setSelectedWarehouse(w)}
                        >
                          <Eye className="w-3.5 h-3.5" />
                          View Details
                        </Button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </Card>
          ))}
        </div>
      )}

      {/* Strictly Read-Only Warehouse Details Drawer */}
      <Drawer
        open={Boolean(selectedWarehouse)}
        onClose={() => setSelectedWarehouse(null)}
        title={selectedWarehouse?.warehouseName || selectedWarehouse?.name || 'Warehouse Details'}
        subtitle={
          selectedWarehouse
            ? `Read-Only Vendor Warehouse Profile • ID: ${selectedWarehouse.warehouseId || selectedWarehouse.code || selectedWarehouse.id
            }`
            : undefined
        }
      >
        {selectedWarehouse && (
          <div className="space-y-5 text-xs">
            {/* Status & Read-Only Notice */}
            <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-[#E8E5D9]">
              <div className="flex items-center gap-2">
                <Badge variant={isWarehouseActive(selectedWarehouse) ? 'success' : 'error'}>
                  {isWarehouseActive(selectedWarehouse) ? 'ACTIVE' : 'INACTIVE'}
                </Badge>
                {selectedWarehouse.isPrimary && <Badge variant="warning">Primary Warehouse</Badge>}
                <Badge variant="default">Read-Only</Badge>
              </div>
              <span className="text-[11px] text-[#6F6E65]">
                Status recorded by vendor
              </span>
            </div>

            {selectedWarehouse.ownershipMissing ? (
              <div className="rounded-xl border border-[#F59E0B]/40 bg-[#FFFBEB] p-3.5 flex items-start gap-2.5">
                <AlertTriangle className="w-4 h-4 text-[#B45309] shrink-0 mt-0.5" />
                <div>
                  <p className="font-bold text-[#92400E]">Vendor information unavailable</p>
                  <p className="text-[11px] text-[#B45309] mt-0.5">
                    {selectedWarehouse.flagReason ||
                      'This warehouse record is missing a valid vendorId relationship and is flagged for review.'}
                  </p>
                </div>
              </div>
            ) : (
              /* Vendor Ownership & Registered Business Details */
              <div className="rounded-xl border border-[#E8E5D9] bg-[#FAF9F5] p-4 space-y-3">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <p className="text-[10px] font-bold uppercase tracking-wider text-[#8C8A80]">
                      Vendor Ownership Information
                    </p>
                    <p className="text-sm font-bold text-[#1A1A19] mt-0.5">
                      Owned by: {selectedWarehouse.vendorName}
                    </p>
                    {selectedWarehouse.vendorStoreName && (
                      <p className="text-[11px] text-[#6F6E65]">
                        Storefront: {selectedWarehouse.vendorStoreName}
                      </p>
                    )}
                  </div>
                  <UserCheck className="w-4 h-4 text-[#16845B] shrink-0" />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 pt-2 border-t border-[#E8E5D9]">
                  <div>
                    <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                      Vendor ID
                    </span>
                    <span className="font-mono font-semibold text-[#1A1A19] break-all">
                      {selectedWarehouse.vendorApplicationId || selectedWarehouse.vendorId || '—'}
                    </span>
                  </div>
                  <div>
                    <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                      Primary Contact Name
                    </span>
                    <span className="font-medium text-[#1A1A19]">
                      {selectedWarehouse.vendorContactName || '—'}
                    </span>
                  </div>
                  <div>
                    <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                      Vendor Email
                    </span>
                    <span className="font-medium text-[#1A1A19] break-all">
                      {selectedWarehouse.vendorEmail || '—'}
                    </span>
                  </div>
                  <div>
                    <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                      Vendor Contact Number
                    </span>
                    <span className="font-mono font-medium text-[#1A1A19]">
                      {selectedWarehouse.vendorPhone || '—'}
                    </span>
                  </div>
                </div>

                <div className="pt-2 border-t border-[#E8E5D9]">
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Registered Business Address
                  </span>
                  <p className="text-xs text-[#25251F] mt-0.5 leading-relaxed">
                    {selectedWarehouse.vendorBusinessAddress || 'Not recorded on vendor profile'}
                  </p>
                </div>
              </div>
            )}

            {/* Warehouse Address & Registration Details */}
            <div className="rounded-xl border border-[#E8E5D9] bg-white p-4 space-y-3">
              <p className="text-[10px] font-bold uppercase tracking-wider text-[#8C8A80]">
                Warehouse Location &amp; Registration
              </p>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Warehouse Name
                  </span>
                  <span className="font-semibold text-[#1A1A19]">
                    {selectedWarehouse.warehouseName || selectedWarehouse.name}
                  </span>
                </div>
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Warehouse ID / Reference ID
                  </span>
                  <span className="font-mono font-semibold text-[#1A1A19] break-all">
                    {selectedWarehouse.warehouseId ||
                      selectedWarehouse.code ||
                      selectedWarehouse.id}
                  </span>
                </div>
              </div>

              <div className="pt-2 border-t border-[#E8E5D9]">
                <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                  Warehouse Pickup Address
                </span>
                <p className="text-xs text-[#1A1A19] mt-0.5 leading-relaxed">
                  {selectedWarehouse.address || selectedWarehouse.addressSnapshot || '—'}
                </p>
              </div>

              <div className="grid grid-cols-2 sm:grid-cols-4 gap-2.5 pt-2 border-t border-[#E8E5D9]">
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Pincode
                  </span>
                  <span className="font-mono font-semibold text-[#1A1A19]">
                    {selectedWarehouse.pincode || '—'}
                  </span>
                </div>
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    City
                  </span>
                  <span className="font-medium text-[#1A1A19]">
                    {selectedWarehouse.city || '—'}
                  </span>
                </div>
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    State
                  </span>
                  <span className="font-medium text-[#1A1A19]">
                    {selectedWarehouse.state || '—'}
                  </span>
                </div>
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Country
                  </span>
                  <span className="font-medium text-[#1A1A19]">
                    {selectedWarehouse.country || 'India'}
                  </span>
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 pt-2 border-t border-[#E8E5D9]">
                <div className="flex items-center gap-2">
                  <Calendar className="w-3.5 h-3.5 text-[#8C8A80]" />
                  <div>
                    <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                      Registration Date
                    </span>
                    <span className="font-medium text-[#1A1A19]">
                      {formatRegDate(
                        selectedWarehouse.registrationDate || selectedWarehouse.createdAt
                      )}
                    </span>
                  </div>
                </div>
                <div>
                  <span className="block text-[10px] uppercase tracking-wider text-[#8C8A80]">
                    Current Status
                  </span>
                  <span className="font-semibold text-[#1A1A19]">
                    {isWarehouseActive(selectedWarehouse) ? 'ACTIVE' : 'INACTIVE'}
                  </span>
                </div>
              </div>
            </div>

            {/* Read-Only Navigation Links (No Edit/Delete/Activate/Deactivate) */}
            <div className="flex flex-wrap items-center justify-between gap-2 pt-3 border-t border-[#E8E5D9]">
              <div className="flex flex-wrap items-center gap-2">
                {selectedWarehouse.vendorId && !selectedWarehouse.ownershipMissing && (
                  <Button
                    size="sm"
                    variant="primary"
                    onClick={() => {
                      const vid = selectedWarehouse.vendorId!;
                      setSelectedWarehouse(null);
                      navigate(`/vendors?vendorId=${encodeURIComponent(vid)}`);
                    }}
                  >
                    <ExternalLink className="w-3.5 h-3.5" />
                    View Vendor Profile
                  </Button>
                )}
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() => {
                    const wid = selectedWarehouse.id;
                    setSelectedWarehouse(null);
                    navigate(`/warehouses/${encodeURIComponent(wid)}`);
                  }}
                >
                  Open Full Profile Page
                </Button>
              </div>
              <Button
                size="sm"
                variant="secondary"
                onClick={() => setSelectedWarehouse(null)}
              >
                Close
              </Button>
            </div>

            <p className="text-[11px] text-[#8C8A80] bg-[#FAF9F5] border border-[#E8E5D9] rounded-lg px-3 py-2">
              Read-only view &bull; Vendor warehouses cannot be edited, deleted, activated, or
              deactivated from Company Admin.
            </p>
          </div>
        )}
      </Drawer>
    </div>
  );
};

export const WarehousesPage = InventoryPage;
