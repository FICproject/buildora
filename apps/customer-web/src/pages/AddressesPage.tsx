import React from 'react';
import { MapPin, Plus, Trash2, CheckCircle2, Check, Pencil } from 'lucide-react';
import { useAuthStore } from '../store/useAuthStore';
import { useLocationStore } from '../store/useLocationStore';
import { Button } from '../components/ui/Button';
import { checkBengaluruServiceability } from '@buildora/constants';

export const AddressesPage: React.FC = () => {
  const { addresses, deleteAddress, setDefaultAddress } = useAuthStore();
  const {
    selectSavedAddress,
    selectedAddressId,
    openLocationModal,
    openEditAddressModal
  } = useLocationStore();

  const handleSelectActive = (addr: any) => {
    const label = addr.type === 'HOME' ? 'Home' : addr.type === 'WORK' ? 'Office' : 'Job Site';
    const loc = addr.area || addr.street;
    selectSavedAddress({
      id: addr.id,
      label,
      fullAddress: `${label} - ${loc}, ${addr.pincode}`,
      pincode: addr.pincode,
      locality: loc,
      city: addr.city || 'Bengaluru'
    });
  };

  const handleSetDefault = async (addr: any) => {
    await setDefaultAddress(addr.id);
    handleSelectActive(addr);
  };

  return (
    <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-6 sm:p-8 space-y-6">
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 pb-4 border-b border-slate-100">
        <div>
          <h2 className="text-xl font-black text-slate-900">Saved Delivery Addresses</h2>
          <p className="text-xs text-slate-500 mt-0.5">
            Add multiple construction site gates, warehouse drops, and office addresses.
          </p>
        </div>
        <Button
          variant="primary"
          size="sm"
          onClick={openLocationModal}
          leftIcon={<Plus className="w-4 h-4" />}
        >
          Add New Site Address
        </Button>
      </div>

      {(!addresses || addresses.length === 0) ? (
        <div className="p-8 rounded-2xl border border-dashed border-slate-200 bg-slate-50/70 text-center space-y-3">
          <div className="w-12 h-12 rounded-full bg-white border border-slate-200 flex items-center justify-center mx-auto text-slate-400">
            <MapPin className="w-5 h-5" />
          </div>
          <div>
            <p className="text-sm font-bold text-slate-800">No saved delivery addresses yet</p>
            <p className="text-xs text-slate-500 mt-0.5">
              Add your construction site, office, or home address for faster checkout.
            </p>
          </div>
          <Button
            variant="outline"
            size="sm"
            onClick={openLocationModal}
            leftIcon={<Plus className="w-4 h-4" />}
          >
            Add New Site Address
          </Button>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {addresses.map((addr) => (
            <div
              key={addr.id}
              className={`p-5 rounded-2xl border transition-all flex flex-col justify-between gap-4 ${
                addr.isDefault ? 'border-brand-blue-500 bg-brand-blue-50/20' : 'border-slate-200 bg-white'
              }`}
            >
              <div className="space-y-2 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="font-bold text-slate-900 text-sm break-words">
                    {addr.recipientName || 'Site Contact'}
                  </span>
                  <div className="flex flex-wrap items-center gap-1.5">
                    {addr.pincode && checkBengaluruServiceability(addr.pincode).isServiceable ? (
                      <span className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200">
                        Serviceable
                      </span>
                    ) : (
                      <span className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-amber-50 text-amber-700 border border-amber-200">
                        Non-Serviceable
                      </span>
                    )}
                    <span className="text-[10px] font-bold px-2 py-0.5 rounded bg-slate-100 text-slate-700 uppercase">
                      {(addr.type || 'SITE').replace(/_/g, ' ')}
                    </span>
                  </div>
                </div>
                <p className="text-slate-600 leading-relaxed">
                  {[addr.building, addr.street, addr.area, addr.city, addr.state]
                    .filter(Boolean)
                    .join(', ')}{' '}
                  {addr.pincode ? `- ${addr.pincode}` : ''}
                </p>
                {addr.mobile && <div className="text-slate-500">Contact: +91 {addr.mobile}</div>}
                {addr.deliveryInstructions && (
                  <div className="p-2 bg-amber-50 rounded-lg text-amber-900 font-medium text-[11px]">
                    Note: {addr.deliveryInstructions}
                  </div>
                )}
              </div>

              <div className="pt-3 border-t border-slate-100 flex flex-wrap items-center justify-between gap-2">
                <div className="flex flex-wrap items-center gap-2">
                  {addr.isDefault ? (
                    <span className="text-brand-blue-900 font-extrabold flex items-center gap-1 text-[11px] bg-brand-blue-50 px-2 py-0.5 rounded-lg border border-brand-blue-200">
                      <CheckCircle2 className="w-3.5 h-3.5 text-brand-blue-700" /> Default Address
                    </span>
                  ) : (
                    <button
                      type="button"
                      onClick={() => handleSetDefault(addr)}
                      className="text-brand-blue-800 font-bold hover:underline text-[11px]"
                    >
                      Set as Default
                    </button>
                  )}

                  {selectedAddressId === addr.id ? (
                    <span className="text-emerald-700 font-extrabold text-[10px] bg-emerald-50 px-2 py-0.5 rounded-lg border border-emerald-200 flex items-center gap-1">
                      <Check className="w-3 h-3 stroke-[3]" /> Active in Header
                    </span>
                  ) : (
                    <button
                      type="button"
                      onClick={() => handleSelectActive(addr)}
                      className="text-brand-orange-600 font-bold hover:underline text-[11px]"
                    >
                      Deliver to this site
                    </button>
                  )}
                </div>

                <div className="flex items-center gap-1">
                  <button
                    type="button"
                    onClick={() => openEditAddressModal(addr)}
                    className="inline-flex items-center gap-1 px-2 py-1 rounded-lg text-xs font-semibold text-brand-blue-800 hover:bg-brand-blue-50 transition-colors"
                    title="Edit address"
                    aria-label={`Edit address for ${addr.recipientName || 'site'}`}
                  >
                    <Pencil className="w-3.5 h-3.5" />
                    <span>Edit</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      if (window.confirm('Delete this address?')) {
                        deleteAddress(addr.id);
                      }
                    }}
                    className="text-slate-400 hover:text-red-600 p-1.5 rounded-lg hover:bg-red-50 transition-colors"
                    title="Delete address"
                    aria-label={`Delete address for ${addr.recipientName || 'site'}`}
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
};
