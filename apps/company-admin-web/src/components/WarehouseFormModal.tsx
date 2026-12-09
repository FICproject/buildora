import React, { useEffect, useState } from 'react';
import { adminApi } from '../services/adminApi';
import { Badge, Button, Modal, statusBadgeVariant, useToastStore } from './ui';

export interface WarehouseFormModalProps {
  open: boolean;
  editingWarehouse: any | null;
  vendors: any[];
  onClose: () => void;
  onSaved: () => Promise<void> | void;
}

const EMPTY_FORM = {
  name: '',
  code: '',
  address: '',
  country: 'India',
  state: 'Karnataka',
  district: 'Bengaluru',
  city: 'Bengaluru',
  pincode: '',
  contactPerson: '',
  phone: '',
  servicePincodesCsv: '',
  isActive: true,
  assignedVendorIds: [] as string[],
};

export const WarehouseFormModal: React.FC<WarehouseFormModalProps> = ({
  open,
  editingWarehouse,
  vendors,
  onClose,
  onSaved,
}) => {
  const pushToast = useToastStore((s) => s.push);
  const [form, setForm] = useState(EMPTY_FORM);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (!open) return;
    if (editingWarehouse) {
      setForm({
        name: editingWarehouse.name || '',
        code: editingWarehouse.code || editingWarehouse.id?.toUpperCase() || '',
        address: editingWarehouse.address || '',
        country: editingWarehouse.country || 'India',
        state: editingWarehouse.state || 'Karnataka',
        district: editingWarehouse.district || editingWarehouse.city || 'Bengaluru',
        city: editingWarehouse.city || 'Bengaluru',
        pincode: editingWarehouse.pincode || '',
        contactPerson: editingWarehouse.contactPerson || '',
        phone: editingWarehouse.phone || '',
        servicePincodesCsv: (editingWarehouse.servicePincodes || []).join(', '),
        isActive: editingWarehouse.isActive !== false,
        assignedVendorIds: Array.isArray(editingWarehouse.assignedVendorIds)
          ? [...editingWarehouse.assignedVendorIds]
          : editingWarehouse.vendorId
            ? [editingWarehouse.vendorId]
            : [],
      });
    } else {
      setForm(EMPTY_FORM);
    }
  }, [open, editingWarehouse]);

  const toggleVendor = (vendorId: string) => {
    setForm((prev) => {
      const exists = prev.assignedVendorIds.includes(vendorId);
      return {
        ...prev,
        assignedVendorIds: exists
          ? prev.assignedVendorIds.filter((id) => id !== vendorId)
          : [...prev.assignedVendorIds, vendorId],
      };
    });
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSubmitting(true);
    try {
      const payload = {
        name: form.name.trim(),
        code: form.code.trim().toUpperCase(),
        address: form.address.trim(),
        country: form.country.trim() || 'India',
        state: form.state.trim(),
        district: form.district.trim() || form.city.trim(),
        city: form.city.trim(),
        pincode: form.pincode.trim(),
        contactPerson: form.contactPerson.trim(),
        phone: form.phone.trim(),
        isActive: form.isActive,
        assignedVendorIds: Array.from(new Set(form.assignedVendorIds)),
        servicePincodes: form.servicePincodesCsv
          ? form.servicePincodesCsv.split(',').map((p) => p.trim()).filter(Boolean)
          : [form.pincode.trim()].filter(Boolean),
      };

      if (editingWarehouse?.id) {
        await adminApi.updateWarehouse(editingWarehouse.id, payload);
        pushToast({ title: 'Warehouse Updated', message: `${payload.name} saved cleanly.` });
      } else {
        await adminApi.createWarehouse(payload);
        pushToast({ title: 'Warehouse Created', message: `${payload.name} added to network.` });
      }
      onClose();
      await Promise.resolve(onSaved());
    } catch (err: any) {
      pushToast({ title: 'Warehouse Save Failed', message: err.message, variant: 'error' });
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Modal
      open={open}
      onClose={onClose}
      title={editingWarehouse ? `Edit Warehouse — ${editingWarehouse.name}` : 'Add Fulfillment Warehouse'}
      maxWidth="max-w-lg"
    >
      <form onSubmit={handleSubmit} className="space-y-3.5 text-xs">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Warehouse Name *</label>
            <input
              required
              placeholder="e.g. Electronic City Hub"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Warehouse Code (Unique) *</label>
            <input
              required
              placeholder="e.g. WH-BLR-06"
              value={form.code}
              onChange={(e) => setForm({ ...form, code: e.target.value.toUpperCase() })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono uppercase"
            />
          </div>
        </div>

        <div>
          <label className="block font-semibold text-[#25251F] mb-1">Address *</label>
          <input
            required
            placeholder="Street address / plot / industrial area"
            value={form.address}
            onChange={(e) => setForm({ ...form, address: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-2.5">
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Country *</label>
            <input
              required
              value={form.country}
              onChange={(e) => setForm({ ...form, country: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">State *</label>
            <input
              required
              value={form.state}
              onChange={(e) => setForm({ ...form, state: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">District / City *</label>
            <input
              required
              value={form.city}
              onChange={(e) => setForm({ ...form, city: e.target.value, district: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Pincode *</label>
            <input
              required
              placeholder="560100"
              value={form.pincode}
              onChange={(e) => setForm({ ...form, pincode: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Status</label>
            <select
              value={form.isActive ? 'ACTIVE' : 'INACTIVE'}
              onChange={(e) => setForm({ ...form, isActive: e.target.value === 'ACTIVE' })}
              className="w-full px-2.5 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="ACTIVE">ACTIVE</option>
              <option value="INACTIVE">INACTIVE</option>
            </select>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Warehouse Manager *</label>
            <input
              required
              placeholder="Manager full name"
              value={form.contactPerson}
              onChange={(e) => setForm({ ...form, contactPerson: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Contact Number *</label>
            <input
              required
              placeholder="+91 98450..."
              value={form.phone}
              onChange={(e) => setForm({ ...form, phone: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            />
          </div>
          <div>
            <label className="block font-semibold text-[#25251F] mb-1">Serviceable Pincodes</label>
            <input
              placeholder="560058, 560066"
              value={form.servicePincodesCsv}
              onChange={(e) => setForm({ ...form, servicePincodesCsv: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
            />
          </div>
        </div>

        <div>
          <div className="flex items-center justify-between mb-1.5">
            <label className="font-semibold text-[#25251F]">
              Assigned Vendors ({form.assignedVendorIds.length} selected)
            </label>
            <span className="text-[11px] text-[#6F6E65]">
              Multi-select: assign one or more vendors to this warehouse
            </span>
          </div>
          <div className="max-h-40 overflow-y-auto border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9] bg-[#F9F8F4]">
            {vendors.length === 0 ? (
              <p className="p-3 text-[#6F6E65]">No vendors found.</p>
            ) : (
              vendors.map((v) => {
                const checked = form.assignedVendorIds.includes(v.id);
                return (
                  <label
                    key={v.id}
                    className={`flex items-center justify-between gap-2 px-3 py-2 cursor-pointer transition-colors ${
                      checked ? 'bg-[#FEFCE8]' : 'hover:bg-white'
                    }`}
                  >
                    <div className="flex items-center gap-2.5 min-w-0">
                      <input
                        type="checkbox"
                        checked={checked}
                        onChange={() => toggleVendor(v.id)}
                        className="rounded border-[#E8E5D9]"
                      />
                      <div className="min-w-0">
                        <p className="font-semibold text-[#25251F] truncate">{v.businessName}</p>
                        <p className="text-[11px] font-mono text-[#6F6E65] truncate">
                          {v.id} • {v.city || 'Bengaluru'}
                        </p>
                      </div>
                    </div>
                    <Badge variant={statusBadgeVariant(v.approvalStatus)}>{v.approvalStatus}</Badge>
                  </label>
                );
              })
            )}
          </div>
        </div>

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit" variant="primary" disabled={submitting}>
            {submitting
              ? 'Saving...'
              : editingWarehouse
                ? 'Save Warehouse Changes'
                : 'Create Fulfillment Warehouse'}
          </Button>
        </div>
      </form>
    </Modal>
  );
};
