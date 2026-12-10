import React, { useEffect, useState } from 'react';
import { Settings2, ShieldCheck, AlertTriangle, Truck, CheckCircle2, XCircle } from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import { Card, Badge, Button, Modal, useToastStore } from './ui';

export const VehicleAssignmentConfigSection: React.FC<{
  onAssigned?: () => void;
}> = ({ onAssigned }) => {
  const pushToast = useToastStore((s) => s.push);
  const [configs, setConfigs] = useState<any[]>([]);
  const [overview, setOverview] = useState<{ offers: any[]; partners: any[] }>({
    offers: [],
    partners: [],
  });
  const [loading, setLoading] = useState(true);
  const [editingConfig, setEditingConfig] = useState<any>(null);
  const [configForm, setConfigForm] = useState({
    maxWeightKg: 0,
    maxLengthCm: 0,
    maxWidthCm: 0,
    maxHeightCm: 0,
    maxPackageCount: '',
    supportedCategories: '',
    isActive: true,
  });
  const [manualAssignOffer, setManualAssignOffer] = useState<any>(null);
  const [selectedPartnerId, setSelectedPartnerId] = useState('');
  const [vehicleFilter, setVehicleFilter] = useState('ALL');

  const loadAll = async () => {
    setLoading(true);
    try {
      const [cfgRes, ovRes] = await Promise.all([
        adminApi.getVehicleConfigs().catch(() => []),
        adminApi.getSmartAssignmentsOverview().catch(() => ({ offers: [], partners: [] })),
      ]);
      setConfigs(Array.isArray(cfgRes) ? cfgRes : cfgRes?.data || []);
      const ovData = ovRes?.data || ovRes || { offers: [], partners: [] };
      setOverview({
        offers: Array.isArray(ovData.offers) ? ovData.offers : [],
        partners: Array.isArray(ovData.partners) ? ovData.partners : [],
      });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadAll();
    const handler = () => void loadAll();
    window.addEventListener('buildora:admin:realtime', handler);
    return () => window.removeEventListener('buildora:admin:realtime', handler);
  }, []);

  const openEditConfig = (cfg: any) => {
    setEditingConfig(cfg);
    setConfigForm({
      maxWeightKg: Number(cfg.maxWeightKg || 0),
      maxLengthCm: Number(cfg.maxLengthCm || 0),
      maxWidthCm: Number(cfg.maxWidthCm || 0),
      maxHeightCm: Number(cfg.maxHeightCm || 0),
      maxPackageCount: cfg.maxPackageCount != null ? String(cfg.maxPackageCount) : '',
      supportedCategories: Array.isArray(cfg.supportedCategories)
        ? cfg.supportedCategories.join(', ')
        : '',
      isActive: cfg.isActive !== false,
    });
  };

  const saveConfig = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingConfig) return;
    try {
      const categories = configForm.supportedCategories
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
      await adminApi.updateVehicleConfig(editingConfig.code, {
        maxWeightKg: Number(configForm.maxWeightKg),
        maxLengthCm: Number(configForm.maxLengthCm),
        maxWidthCm: Number(configForm.maxWidthCm),
        maxHeightCm: Number(configForm.maxHeightCm),
        maxPackageCount: configForm.maxPackageCount ? Number(configForm.maxPackageCount) : null,
        supportedCategories: categories,
        isActive: configForm.isActive,
      });
      pushToast({
        title: 'Vehicle Config Updated',
        message: `${editingConfig.label} limits saved.`,
      });
      setEditingConfig(null);
      await loadAll();
    } catch (err: any) {
      pushToast({
        title: 'Validation Failed',
        message: err?.message || 'Unable to update vehicle configuration.',
        variant: 'error',
      });
    }
  };

  const submitManualAssign = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!manualAssignOffer || !selectedPartnerId) return;
    try {
      await adminApi.assignDelivery({
        orderId: manualAssignOffer.orderNumber,
        vendorOrderId: manualAssignOffer.vendorOrderId,
        partnerId: selectedPartnerId,
        reassignReason: 'Admin manual eligible assignment',
      });
      pushToast({
        title: 'Partner Assigned',
        message: `Assigned order #${manualAssignOffer.orderNumber} cleanly.`,
      });
      setManualAssignOffer(null);
      setSelectedPartnerId('');
      await loadAll();
      onAssigned?.();
    } catch (err: any) {
      pushToast({
        title: 'Assignment Blocked',
        message: err?.message || 'Partner does not meet vehicle/compliance eligibility.',
        variant: 'error',
      });
    }
  };

  const filteredPartners = overview.partners.filter(
    (p) => vehicleFilter === 'ALL' || p.vehicleCode === vehicleFilter
  );

  const stateBadge = (state?: string) => {
    const s = String(state || 'OPEN').toUpperCase();
    if (s === 'ASSIGNED' || s === 'DELIVERED' || s === 'PICKED_UP' || s === 'IN_TRANSIT') {
      return 'success' as const;
    }
    if (s === 'NO_PARTNER_AVAILABLE' || s === 'REJECTED' || s === 'REQUEST_EXPIRED' || s === 'CANCELLED') {
      return 'error' as const;
    }
    if (s === 'PENDING_ASSIGNMENT') {
      return 'warning' as const;
    }
    return 'info' as const;
  };

  return (
    <div className="space-y-5 mt-5">
      <Card
        title="Vehicle & Assignment Configuration"
        subtitle="Manage legal payload ceilings, load dimensions, supported categories, and active status across all 6 vehicle types"
        action={
          <Button size="sm" variant="outline" onClick={() => void loadAll()}>
            Refresh Configs
          </Button>
        }
      >
        {loading && configs.length === 0 ? (
          <p className="text-xs text-[#6B6B65]">Loading vehicle capacity configuration...</p>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
            {configs.map((cfg) => (
              <div
                key={cfg.code}
                className="p-3.5 rounded-xl border border-[#E8E5D9] bg-[#FAF9F5] flex flex-col justify-between gap-2"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="flex items-center gap-1.5">
                      <Truck className="w-4 h-4 text-[#0D1E42]" />
                      <span className="font-semibold text-xs text-[#1A1A18]">{cfg.label}</span>
                    </div>
                    <p className="text-[11px] text-[#6B6B65] mt-0.5 font-mono">{cfg.code}</p>
                  </div>
                  <Badge variant={cfg.isActive ? 'success' : 'default'}>
                    {cfg.isActive ? 'ACTIVE' : 'INACTIVE'}
                  </Badge>
                </div>

                <div className="grid grid-cols-2 gap-2 text-[11px] bg-white p-2.5 rounded-lg border border-[#EFECE1]">
                  <div>
                    <span className="text-[#6B6B65]">Max Payload:</span>
                    <div className="font-semibold text-[#1A1A18]">
                      {cfg.maxWeightKg} kg{' '}
                      <span className="text-[10px] font-normal text-[#6B6B65]">
                        (Legal ≤ {cfg.legalMaxWeightKg} kg)
                      </span>
                    </div>
                  </div>
                  <div>
                    <span className="text-[#6B6B65]">Max Dimensions:</span>
                    <div className="font-semibold text-[#1A1A18]">
                      {cfg.maxLengthCm}×{cfg.maxWidthCm}×{cfg.maxHeightCm} cm
                    </div>
                  </div>
                  <div>
                    <span className="text-[#6B6B65]">Max Packages:</span>
                    <div className="font-semibold text-[#1A1A18]">
                      {cfg.maxPackageCount != null ? cfg.maxPackageCount : 'Unlimited'}
                    </div>
                  </div>
                  <div>
                    <span className="text-[#6B6B65]">Registered Fleet:</span>
                    <div className="font-semibold text-[#1A1A18]">
                      {cfg.partnerStats?.approved ?? 0} approved / {cfg.partnerStats?.online ?? 0} online
                    </div>
                  </div>
                </div>

                <div className="flex items-center justify-between pt-1">
                  <span className="text-[11px] text-[#6B6B65] truncate max-w-[190px]">
                    {Array.isArray(cfg.supportedCategories) && cfg.supportedCategories.length > 0
                      ? cfg.supportedCategories.join(', ')
                      : 'All categories'}
                  </span>
                  <Button size="sm" variant="outline" onClick={() => openEditConfig(cfg)}>
                    <Settings2 className="w-3.5 h-3.5 mr-1" />
                    Configure
                  </Button>
                </div>
              </div>
            ))}
          </div>
        )}
      </Card>

      <Card
        title="Smart Dispatch Queue & Assignment Audit"
        subtitle="Sequential ranked dispatch attempts, manual review escalations, rejections, and manual eligible assignment"
      >
        {overview.offers.length === 0 ? (
          <p className="text-xs text-[#6B6B65]">
            No smart dispatch offers recorded yet. Offers appear automatically when a vendor marks an order Ready for Pickup.
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-[#FAF9F5] border-b border-[#E8E5D9] text-[#6B6B65]">
                <tr>
                  <th className="py-2 px-3">Order</th>
                  <th className="py-2 px-3">Load</th>
                  <th className="py-2 px-3">State</th>
                  <th className="py-2 px-3">Target / Assigned Partner</th>
                  <th className="py-2 px-3">Attempts & Rejections</th>
                  <th className="py-2 px-3 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#EFECE1]">
                {overview.offers.map((offer) => (
                  <tr key={offer.vendorOrderId} className="hover:bg-[#FAF9F5]">
                    <td className="py-2.5 px-3 font-medium text-[#1A1A18]">
                      #{offer.orderNumber}
                      <div className="text-[10px] text-[#6B6B65] font-mono">{offer.vendorOrderId}</div>
                    </td>
                    <td className="py-2.5 px-3">
                      {offer.loadSummary ? (
                        <div>
                          <span className="font-semibold">{offer.loadSummary.totalWeightKg} kg</span> •{' '}
                          {offer.loadSummary.packageCount} pkg
                        </div>
                      ) : (
                        '—'
                      )}
                      {offer.requiresManualReview && (
                        <div className="text-[10px] text-amber-700 flex items-center gap-1 mt-0.5">
                          <AlertTriangle className="w-3 h-3" />
                          Manual weight review needed
                        </div>
                      )}
                    </td>
                    <td className="py-2.5 px-3">
                      <Badge variant={stateBadge(offer.assignmentState || offer.status)}>
                        {offer.assignmentState || offer.status}
                      </Badge>
                    </td>
                    <td className="py-2.5 px-3">
                      {offer.assignedPartnerName || offer.currentTargetPartnerName || 'Unassigned'}
                    </td>
                    <td className="py-2.5 px-3">
                      Attempt {offer.attemptCount || 0} / {offer.maxRetryAttempts || 5}
                      {Array.isArray(offer.rejectedBy) && offer.rejectedBy.length > 0 && (
                        <div className="text-[10px] text-red-600 mt-0.5">
                          {offer.rejectedBy.length} rejection(s)
                        </div>
                      )}
                    </td>
                    <td className="py-2.5 px-3 text-right">
                      {offer.status !== 'ASSIGNED' && offer.status !== 'CANCELLED' && (
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => {
                            setManualAssignOffer(offer);
                            setSelectedPartnerId('');
                          }}
                        >
                          Assign Eligible Partner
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

      <Card
        title="Delivery Partner Compliance & Vehicle Readiness"
        subtitle="Inspect registered partners by vehicle type, KYC approval, RC, Insurance, and Driving Licence validity"
        action={
          <select
            value={vehicleFilter}
            onChange={(e) => setVehicleFilter(e.target.value)}
            className="px-2.5 py-1.5 text-xs bg-white border border-[#E8E5D9] rounded-lg"
          >
            <option value="ALL">All Vehicle Types</option>
            {configs.map((c) => (
              <option key={c.code} value={c.code}>
                {c.label}
              </option>
            ))}
          </select>
        }
      >
        {filteredPartners.length === 0 ? (
          <p className="text-xs text-[#6B6B65]">No delivery partners found for the selected vehicle type.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left">
              <thead className="bg-[#FAF9F5] border-b border-[#E8E5D9] text-[#6B6B65]">
                <tr>
                  <th className="py-2 px-3">Partner</th>
                  <th className="py-2 px-3">Vehicle</th>
                  <th className="py-2 px-3">Compliance (KYC / DL / RC / Ins)</th>
                  <th className="py-2 px-3">Availability & Load</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#EFECE1]">
                {filteredPartners.map((p) => (
                  <tr key={p.id}>
                    <td className="py-2 px-3">
                      <div className="font-medium text-[#1A1A18]">{p.fullName}</div>
                      <div className="text-[10px] text-[#6B6B65]">{p.phone}</div>
                    </td>
                    <td className="py-2 px-3">
                      <div>{p.vehicleType || 'Not Set'}</div>
                      <div className="text-[10px] text-[#6B6B65] font-mono">
                        {p.registrationNumber || '—'}
                      </div>
                    </td>
                    <td className="py-2 px-3">
                      <div className="flex flex-wrap gap-1.5">
                        <Badge variant={p.kycStatus === 'APPROVED' || p.kycStatus === 'VERIFIED' ? 'success' : 'warning'}>
                          KYC: {p.kycStatus}
                        </Badge>
                        <Badge variant={p.drivingLicenceExpired ? 'error' : 'success'}>
                          {p.drivingLicenceExpired ? 'DL Expired' : 'DL Valid'}
                        </Badge>
                        <Badge variant={p.rcApproved ? 'success' : 'warning'}>
                          {p.rcApproved ? 'RC OK' : 'RC Pending'}
                        </Badge>
                        <Badge variant={p.insuranceApproved ? 'success' : 'warning'}>
                          {p.insuranceApproved ? 'Ins OK' : 'Ins Pending'}
                        </Badge>
                      </div>
                    </td>
                    <td className="py-2 px-3">
                      <Badge
                        variant={
                          p.availabilityStatus === 'ONLINE'
                            ? 'success'
                            : p.availabilityStatus === 'BUSY'
                            ? 'warning'
                            : 'default'
                        }
                      >
                        {p.availabilityStatus}
                      </Badge>{' '}
                      <span className="text-[11px] text-[#6B6B65] ml-1">
                        ({p.activeWorkload} active)
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <Modal
        open={Boolean(editingConfig)}
        onClose={() => setEditingConfig(null)}
        title={`Configure ${editingConfig?.label || 'Vehicle'}`}
      >
        <form onSubmit={saveConfig} className="space-y-3 text-xs">
          <div className="p-2.5 rounded-lg bg-amber-50 border border-amber-200 text-amber-900 text-[11px]">
            Legal ceiling for {editingConfig?.label}: <strong>{editingConfig?.legalMaxWeightKg} kg</strong>. Values exceeding this legal limit will be rejected.
          </div>
          <div className="grid grid-cols-2 gap-3">
            <label className="block">
              <span className="text-[#6B6B65]">Max Payload (kg) *</span>
              <input
                type="number"
                required
                min={1}
                max={editingConfig?.legalMaxWeightKg || 50000}
                value={configForm.maxWeightKg}
                onChange={(e) => setConfigForm({ ...configForm, maxWeightKg: Number(e.target.value) })}
                className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </label>
            <label className="block">
              <span className="text-[#6B6B65]">Max Package Count</span>
              <input
                type="number"
                min={1}
                placeholder="Unlimited"
                value={configForm.maxPackageCount}
                onChange={(e) => setConfigForm({ ...configForm, maxPackageCount: e.target.value })}
                className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </label>
          </div>
          <div className="grid grid-cols-3 gap-2">
            <label className="block">
              <span className="text-[#6B6B65]">Length (cm)</span>
              <input
                type="number"
                required
                min={1}
                value={configForm.maxLengthCm}
                onChange={(e) => setConfigForm({ ...configForm, maxLengthCm: Number(e.target.value) })}
                className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </label>
            <label className="block">
              <span className="text-[#6B6B65]">Width (cm)</span>
              <input
                type="number"
                required
                min={1}
                value={configForm.maxWidthCm}
                onChange={(e) => setConfigForm({ ...configForm, maxWidthCm: Number(e.target.value) })}
                className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </label>
            <label className="block">
              <span className="text-[#6B6B65]">Height (cm)</span>
              <input
                type="number"
                required
                min={1}
                value={configForm.maxHeightCm}
                onChange={(e) => setConfigForm({ ...configForm, maxHeightCm: Number(e.target.value) })}
                className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </label>
          </div>
          <label className="block">
            <span className="text-[#6B6B65]">Supported Categories (comma-separated, empty = all)</span>
            <input
              value={configForm.supportedCategories}
              onChange={(e) => setConfigForm({ ...configForm, supportedCategories: e.target.value })}
              placeholder="e.g. Cement, Steel & TMT, Plumbing"
              className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </label>
          <label className="flex items-center gap-2 pt-1">
            <input
              type="checkbox"
              checked={configForm.isActive}
              onChange={(e) => setConfigForm({ ...configForm, isActive: e.target.checked })}
            />
            <span>Vehicle Type Active for Smart Dispatch</span>
          </label>
          {Array.isArray(editingConfig?.history) && editingConfig.history.length > 0 && (
            <div className="pt-2 border-t border-[#EFECE1]">
              <div className="text-[11px] font-semibold text-[#6B6B65] mb-1">Recent Config History</div>
              <div className="max-h-24 overflow-y-auto space-y-1 text-[10px] text-[#6B6B65]">
                {editingConfig.history.slice(-4).reverse().map((h: any, idx: number) => (
                  <div key={idx}>
                    {formatDateTime(h.updatedAt)} • <strong>{h.updatedBy}</strong>: {h.summary}
                  </div>
                ))}
              </div>
            </div>
          )}
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setEditingConfig(null)}>
              Cancel
            </Button>
            <Button type="submit">Save Configuration</Button>
          </div>
        </form>
      </Modal>

      <Modal
        open={Boolean(manualAssignOffer)}
        onClose={() => setManualAssignOffer(null)}
        title={`Manual Eligible Assignment • #${manualAssignOffer?.orderNumber || ''}`}
      >
        <form onSubmit={submitManualAssign} className="space-y-3 text-xs">
          <div className="p-2.5 rounded-lg bg-[#FAF9F5] border border-[#E8E5D9]">
            Order Load: <strong>{manualAssignOffer?.loadSummary?.totalWeightKg ?? 0} kg</strong> •{' '}
            {manualAssignOffer?.loadSummary?.packageCount ?? 0} package(s)
          </div>
          <label className="block">
            <span className="text-[#6B6B65]">Select Delivery Partner *</span>
            <select
              required
              value={selectedPartnerId}
              onChange={(e) => setSelectedPartnerId(e.target.value)}
              className="mt-1 w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="">-- Choose Partner --</option>
              {overview.partners.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.fullName} • {p.vehicleType || 'No Vehicle'} ({p.availabilityStatus})
                </option>
              ))}
            </select>
          </label>
          <p className="text-[11px] text-[#6B6B65] flex items-center gap-1">
            <ShieldCheck className="w-3.5 h-3.5 text-emerald-600" />
            Backend strictly enforces KYC, DL expiry, RC, Insurance & payload capacity on assignment.
          </p>
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setManualAssignOffer(null)}>
              Cancel
            </Button>
            <Button type="submit">Assign Partner</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};
