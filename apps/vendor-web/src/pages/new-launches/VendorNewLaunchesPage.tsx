import React, { useState, useEffect, useMemo } from 'react';
import { Sparkles, Plus, Trash2, Package, Search, Check } from 'lucide-react';
import { vendorApi } from '../../services/vendorApi';
import { VendorProduct } from '@buildora/types';
import {
  PageHeader,
  Card,
  CardContent,
  Button,
  Badge,
  Modal,
  ConfirmDialog,
  EmptyState,
} from '../../components/common';
import { toast } from '../../store/useToastStore';

export const VendorNewLaunchesPage: React.FC = () => {
  const [newLaunches, setNewLaunches] = useState<VendorProduct[]>([]);
  const [allProducts, setAllProducts] = useState<VendorProduct[]>([]);
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [selectedProdId, setSelectedProdId] = useState('');
  const [productSearch, setProductSearch] = useState('');
  const [removeTarget, setRemoveTarget] = useState<VendorProduct | null>(null);

  const loadData = async () => {
    try {
      const [nl, all] = await Promise.all([
        vendorApi.getNewLaunches(),
        vendorApi.getProducts(),
      ]);
      setNewLaunches(nl || []);
      setAllProducts(all || []);
    } catch {}
  };

  useEffect(() => {
    loadData();
  }, []);

  const handleAddNewLaunch = async () => {
    if (!selectedProdId) return;
    await vendorApi.addNewLaunch(selectedProdId);
    toast.success('Product added to New Launches.');
    setIsModalOpen(false);
    setSelectedProdId('');
    loadData();
  };

  const handleConfirmRemove = async () => {
    if (!removeTarget) return;
    await vendorApi.removeNewLaunch(removeTarget.id);
    toast.success(`"${removeTarget.name}" removed from New Launches.`);
    setRemoveTarget(null);
    loadData();
  };

  const eligibleProducts = allProducts.filter((p) => !p.isNewLaunch);

  return (
    <div className="space-y-6 pb-8">
      <PageHeader
        title="New Launches"
        description="Highlight newly introduced products for buyers in the New Launches section."
        actions={
          <Button
            variant="primary"
            size="sm"
            onClick={() => setIsModalOpen(true)}
            leftIcon={<Plus className="w-4 h-4" />}
          >
            Add Product
          </Button>
        }
      />

      {newLaunches.length === 0 ? (
        <Card>
          <EmptyState
            icon={<Sparkles className="w-5 h-5" />}
            title="No featured new launches"
            description="Select products from your catalog to highlight as new launches."
            action={
              <Button size="sm" variant="primary" onClick={() => setIsModalOpen(true)}>
                Add Product
              </Button>
            }
          />
        </Card>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          {newLaunches.map((prod) => (
            <Card key={prod.id}>
              <CardContent className="p-5 flex flex-col justify-between h-full space-y-4">
                <div>
                  <div className="flex items-center justify-between gap-2 mb-3">
                    <Badge variant="accent" size="sm">
                      New Launch
                    </Badge>
                    <button
                      type="button"
                      onClick={() => setRemoveTarget(prod)}
                      className="p-1 rounded-lg text-[#78716C] hover:text-[#DC4545] hover:bg-[#DC4545]/10 cursor-pointer"
                      title="Remove from New Launches"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                  <div className="flex gap-3">
                    {prod.images?.[0] ? (
                      <img
                        src={prod.images[0]}
                        alt={prod.name}
                        className="w-14 h-14 rounded-lg object-cover border border-[#E7E5E4] shrink-0"
                      />
                    ) : (
                      <div className="w-14 h-14 rounded-lg bg-[#FBF3F0] text-[#943D24] flex items-center justify-center shrink-0">
                        <Package className="w-5 h-5" />
                      </div>
                    )}
                    <div className="min-w-0">
                      <h3 className="text-xs font-semibold text-[#292524] line-clamp-2">
                        {prod.name}
                      </h3>
                      <p className="text-[11px] font-mono text-[#78716C] mt-1">{prod.sku}</p>
                    </div>
                  </div>
                </div>

                <div className="pt-3 border-t border-[#E7E5E4] flex items-center justify-between text-xs">
                  <span className="font-semibold text-[#292524]">
                    ₹{prod.price.toLocaleString('en-IN')}
                  </span>
                  <span className="text-[#78716C]">{prod.stockCount || 0} in stock</span>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}

      <Modal
        isOpen={isModalOpen}
        onClose={() => {
          setIsModalOpen(false);
          setProductSearch('');
        }}
        title="Add to New Launches"
        subtitle="Choose a product from your catalog."
        maxWidth="lg"
      >
        <div className="space-y-3">
          <div>
            <label className="portal-label">Select Product *</label>
            <div className="relative mb-2">
              <input
                type="text"
                value={productSearch}
                onChange={(e) => setProductSearch(e.target.value)}
                placeholder="Filter by product name or SKU..."
                className="w-full pl-3.5 pr-9 py-2 text-xs rounded-lg border border-[#E7E5E4] bg-[#F8F7F5] text-[#292524] placeholder:text-[#78716C] focus:bg-white focus:outline-none focus:border-[#943D24]"
              />
              <Search className="w-4 h-4 text-[#78716C] absolute right-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            </div>
            <div className="max-h-60 overflow-y-auto overflow-x-hidden rounded-lg border border-[#E7E5E4] divide-y divide-[#E7E5E4]/60 bg-white">
              {eligibleProducts
                .filter((p) => {
                  const q = productSearch.trim().toLowerCase();
                  if (!q) return true;
                  return (
                    p.name.toLowerCase().includes(q) ||
                    p.sku.toLowerCase().includes(q)
                  );
                })
                .map((p) => {
                  const isSelected = selectedProdId === p.id;
                  return (
                    <button
                      key={p.id}
                      type="button"
                      onClick={() => setSelectedProdId(p.id)}
                      className={`w-full text-left px-3 py-2.5 flex items-start justify-between gap-2 transition-colors cursor-pointer ${
                        isSelected
                          ? 'bg-[#943D24]/10 text-[#943D24]'
                          : 'hover:bg-[#F8F7F5] text-[#292524]'
                      }`}
                    >
                      <div className="min-w-0 flex-1">
                        <p className="text-xs font-semibold break-words leading-snug">
                          {p.name}
                        </p>
                        <p className="text-[11px] text-[#78716C] mt-0.5 truncate">
                          SKU: {p.sku} • ₹{Number(p.price).toLocaleString('en-IN')}
                        </p>
                      </div>
                      {isSelected && (
                        <Check className="w-4 h-4 text-[#943D24] shrink-0 mt-0.5" />
                      )}
                    </button>
                  );
                })}
              {eligibleProducts.filter((p) => {
                const q = productSearch.trim().toLowerCase();
                if (!q) return true;
                return (
                  p.name.toLowerCase().includes(q) ||
                  p.sku.toLowerCase().includes(q)
                );
              }).length === 0 && (
                <div className="p-4 text-center text-xs text-[#78716C]">
                  No matching catalog products found.
                </div>
              )}
            </div>
          </div>
          <div className="flex justify-end gap-2.5 pt-2">
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() => {
                setIsModalOpen(false);
                setProductSearch('');
              }}
            >
              Cancel
            </Button>
            <Button
              type="button"
              variant="primary"
              size="sm"
              disabled={!selectedProdId}
              onClick={handleAddNewLaunch}
            >
              Add Product
            </Button>
          </div>
        </div>
      </Modal>

      <ConfirmDialog
        isOpen={Boolean(removeTarget)}
        onClose={() => setRemoveTarget(null)}
        onConfirm={handleConfirmRemove}
        title="Remove from New Launches"
        message={`Remove "${removeTarget?.name}" from the New Launches collection?`}
        confirmLabel="Remove"
      />
    </div>
  );
};

export default VendorNewLaunchesPage;
