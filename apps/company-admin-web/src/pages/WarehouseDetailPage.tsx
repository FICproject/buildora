import React, { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import {
  ArrowLeft,
  Building2,
  Calendar,
  ExternalLink,
  Mail,
  MapPin,
  Phone,
  Power,
  RefreshCw,
  ShieldCheck,
  Store,
} from 'lucide-react';
import { adminApi } from '../services/adminApi';
import { Badge, Button, Card, EmptyState, Modal, useToastStore } from '../components/ui';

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

export const WarehouseDetailPage: React.FC = () => {
  const { id } = useParams<{ id: string }>();
  const navigate = useNavigate();
  const pushToast = useToastStore((s) => s.push);

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [detail, setDetail] = useState<any>(null);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [updatingStatus, setUpdatingStatus] = useState(false);

  const loadDetail = async (silent = false) => {
    if (!id) return;
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    try {
      const res = await adminApi.getWarehouseDetail(id);
      setDetail(res);
    } catch (err: any) {
      setError(err?.message || 'Unable to load vendor warehouse details.');
    } finally {
      if (!silent) setLoading(false);
    }
  };

  useEffect(() => {
    void loadDetail();
  }, [id]);

  useEffect(() => {
    const onRealtime = (evt: Event) => {
      const detailEvt = (evt as CustomEvent).detail || {};
      if (
        detailEvt.event === 'inventory.updated' ||
        detailEvt.event === 'serviceability.updated'
      ) {
        void loadDetail(true);
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, [id]);

  const handleToggleStatus = async () => {
    if (!detail?.warehouse) return;
    const isCurrentlyActive =
      detail.warehouse.isActive !== false && detail.warehouse.status !== 'INACTIVE';
    setUpdatingStatus(true);
    try {
      await adminApi.updateWarehouseStatus(detail.warehouse.id, !isCurrentlyActive);
      pushToast({
        title: !isCurrentlyActive ? 'Warehouse Activated' : 'Warehouse Deactivated',
        message: `${detail.warehouse.warehouseName || detail.warehouse.name} is now ${
          !isCurrentlyActive ? 'ACTIVE' : 'INACTIVE'
        }.`,
      });
      setConfirmOpen(false);
      await loadDetail(true);
    } catch (err: any) {
      pushToast({
        title: 'Status Update Failed',
        message: err?.message || 'Unable to update warehouse status.',
        variant: 'error',
      });
    } finally {
      setUpdatingStatus(false);
    }
  };

  if (loading) {
    return (
      <div className="space-y-4">
        <Button size="sm" variant="secondary" onClick={() => navigate('/warehouses')}>
          <ArrowLeft className="w-3.5 h-3.5" />
          Back to Vendor Warehouse Directory
        </Button>
        <Card className="p-8 animate-pulse border border-[#E8E5D9]">
          <div className="h-5 w-1/3 bg-[#F2F0E8] rounded" />
          <div className="h-4 w-1/2 bg-[#F2F0E8] rounded mt-3" />
        </Card>
      </div>
    );
  }

  if (error || !detail?.warehouse) {
    return (
      <div className="space-y-4">
        <Button size="sm" variant="secondary" onClick={() => navigate('/warehouses')}>
          <ArrowLeft className="w-3.5 h-3.5" />
          Back to Vendor Warehouse Directory
        </Button>
        <EmptyState
          title="Vendor warehouse not found"
          description={error || 'The requested vendor warehouse could not be located.'}
          action={
            <Button variant="secondary" onClick={() => void loadDetail()}>
              <RefreshCw className="w-3.5 h-3.5" />
              Retry
            </Button>
          }
        />
      </div>
    );
  }

  const w = detail.warehouse;
  const vendor = detail.vendorDetails || {};
  const loc = detail.pickupLocation || {};
  const isActive = w.isActive !== false && w.status !== 'INACTIVE';
  const hasCoords =
    Number.isFinite(Number(loc.latitude)) &&
    Number.isFinite(Number(loc.longitude)) &&
    Number(loc.latitude) !== 0 &&
    Number(loc.longitude) !== 0;

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <Button size="sm" variant="secondary" onClick={() => navigate('/warehouses')}>
            <ArrowLeft className="w-3.5 h-3.5" />
            Directory
          </Button>
          <div>
            <div className="flex items-center gap-2">
              <h1 className="text-lg font-bold text-[#25251F]">{w.warehouseName || w.name}</h1>
              <Badge variant={isActive ? 'success' : 'error'}>
                {isActive ? 'ACTIVE' : 'INACTIVE'}
              </Badge>
            </div>
            <p className="text-xs text-[#6F6E65] mt-0.5 font-mono">{w.id}</p>
          </div>
        </div>

        <Button
          size="sm"
          variant="secondary"
          className={isActive ? 'text-[#DC4444]' : 'text-[#16845B]'}
          onClick={() => setConfirmOpen(true)}
        >
          <Power className="w-3.5 h-3.5" />
          {isActive ? 'Deactivate Pickup Location' : 'Activate Pickup Location'}
        </Button>
      </div>

      <div className="rounded-xl border border-[#E8E5D9] bg-white p-3.5 flex items-start gap-2.5 text-xs text-[#25251F]">
        <ShieldCheck className="w-4 h-4 text-[#1A1A19] shrink-0 mt-0.5" />
        <span>{detail.ownershipNotice}</span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 text-xs">
        {/* Warehouse Info */}
        <Card className="p-5 border border-[#E8E5D9] space-y-3">
          <div className="flex items-center gap-2 font-bold text-[#25251F] border-b border-[#E8E5D9] pb-2">
            <Building2 className="w-4 h-4 text-[#1A1A19]" />
            Warehouse Information
          </div>
          <div className="space-y-2.5">
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Warehouse Name</div>
              <div className="font-semibold text-[#25251F] mt-0.5">{w.warehouseName || w.name}</div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Reference ID</div>
              <div className="font-mono text-[#25251F] mt-0.5">{w.id}</div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Registration Date</div>
              <div className="text-[#25251F] mt-0.5 flex items-center gap-1">
                <Calendar className="w-3.5 h-3.5 text-[#6F6E65]" />
                {formatRegDate(w.registrationDate || w.createdAt)}
              </div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Designation</div>
              <div className="text-[#25251F] mt-0.5">
                {w.isPrimary ? 'Primary Dispatch Point' : 'Additional Dispatch Location'}
              </div>
            </div>
          </div>
        </Card>

        {/* Vendor Info */}
        <Card className="p-5 border border-[#E8E5D9] space-y-3">
          <div className="flex items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
            <span className="flex items-center gap-2 font-bold text-[#25251F]">
              <Store className="w-4 h-4 text-[#1A1A19]" />
              Vendor Information
            </span>
            {vendor.id && (
              <Button
                size="sm"
                variant="secondary"
                onClick={() => navigate(`/vendors?vendorId=${encodeURIComponent(vendor.id)}`)}
              >
                <ExternalLink className="w-3 h-3" />
                Inspect Vendor
              </Button>
            )}
          </div>
          <div className="space-y-2.5">
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Business Name</div>
              <div className="font-semibold text-[#25251F] mt-0.5">{vendor.businessName || '—'}</div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Vendor ID</div>
              <div className="font-mono text-[#25251F] mt-0.5">{vendor.id || '—'}</div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Contact</div>
              <div className="text-[#25251F] mt-0.5 space-y-0.5">
                <div>{vendor.contactPerson || '—'}</div>
                {vendor.email && (
                  <div className="text-[#6F6E65] flex items-center gap-1">
                    <Mail className="w-3 h-3" /> {vendor.email}
                  </div>
                )}
                {vendor.phone && (
                  <div className="text-[#6F6E65] flex items-center gap-1 font-mono">
                    <Phone className="w-3 h-3" /> {vendor.phone}
                  </div>
                )}
              </div>
            </div>
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Business Address</div>
              <div className="text-[#25251F] mt-0.5 leading-snug">
                {vendor.registeredBusinessAddress || '—'}
              </div>
            </div>
          </div>
        </Card>

        {/* Pickup Location */}
        <Card className="p-5 border border-[#E8E5D9] space-y-3">
          <div className="flex items-center justify-between gap-2 border-b border-[#E8E5D9] pb-2">
            <span className="flex items-center gap-2 font-bold text-[#25251F]">
              <MapPin className="w-4 h-4 text-[#1A1A19]" />
              Pickup Location
            </span>
            <Badge variant="default">
              {loc.locationSource === 'vendorProvidedLocation'
                ? 'Vendor Provided'
                : 'Registered Address'}
            </Badge>
          </div>
          <div className="space-y-2.5">
            <div>
              <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Address</div>
              <div className="text-[#25251F] mt-0.5 leading-snug">
                {loc.addressSnapshot || loc.address || '—'}
              </div>
            </div>
            <div className="grid grid-cols-2 gap-2">
              <div>
                <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">City</div>
                <div className="text-[#25251F] mt-0.5">{loc.city || '—'}</div>
              </div>
              <div>
                <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">State</div>
                <div className="text-[#25251F] mt-0.5">{loc.state || '—'}</div>
              </div>
              <div>
                <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Pincode</div>
                <div className="font-mono text-[#25251F] mt-0.5">{loc.pincode || '—'}</div>
              </div>
              <div>
                <div className="text-[10.5px] uppercase text-[#6F6E65] font-semibold">Country</div>
                <div className="text-[#25251F] mt-0.5">{loc.country || 'India'}</div>
              </div>
            </div>
            {hasCoords && (
              <div className="pt-1">
                <a
                  href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(
                    `${loc.latitude},${loc.longitude}`
                  )}`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#1A1A19] underline"
                >
                  <ExternalLink className="w-3.5 h-3.5" />
                  View Map Coordinates ({loc.latitude}, {loc.longitude})
                </a>
              </div>
            )}
          </div>
        </Card>
      </div>

      <Modal
        open={confirmOpen}
        onClose={() => setConfirmOpen(false)}
        title={isActive ? 'Deactivate Vendor Warehouse' : 'Activate Vendor Warehouse'}
        maxWidth="sm"
      >
        <div className="space-y-4 text-xs">
          <p className="text-[#25251F] leading-relaxed">
            {isActive
              ? `Deactivate ${w.warehouseName || w.name}? It will not be selected for new pickups or deliveries while historical orders remain preserved.`
              : `Activate ${w.warehouseName || w.name}? It will resume eligibility for vendor pickup staging.`}
          </p>
          <div className="flex justify-end gap-2 pt-2 border-t border-[#E8E5D9]">
            <Button size="sm" variant="secondary" onClick={() => setConfirmOpen(false)}>
              Cancel
            </Button>
            <Button size="sm" disabled={updatingStatus} onClick={() => void handleToggleStatus()}>
              {updatingStatus ? 'Updating...' : isActive ? 'Confirm Deactivate' : 'Confirm Activate'}
            </Button>
          </div>
        </div>
      </Modal>
    </div>
  );
};
