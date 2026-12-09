import React, { useEffect, useState } from 'react';
import {
  Package,
  Store,
  IndianRupee,
  Boxes,
  History,
  ShieldCheck,
  SlidersHorizontal,
  Edit3,
  Eye,
  EyeOff,
  CheckCircle2,
  XCircle,
  AlertTriangle,
  Warehouse,
} from 'lucide-react';
import { adminApi, formatDateTime, formatINR } from '../services/adminApi';
import { Badge, Button, Drawer, statusBadgeVariant, useToastStore } from './ui';
import { getMovementTypeLabel, parseProductPackaging } from '../utils/stockFormat';

interface ProductInventoryDetailDrawerProps {
  productId: string | null;
  onClose: () => void;
  onUpdated: () => Promise<void> | void;
  onEditProduct?: (product: any) => void;
  onRejectProduct?: (product: any) => void;
}

export const ProductInventoryDetailDrawer: React.FC<ProductInventoryDetailDrawerProps> = ({
  productId,
  onClose,
  onUpdated,
  onEditProduct,
  onRejectProduct,
}) => {
  const pushToast = useToastStore((s) => s.push);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [detail, setDetail] = useState<any>(null);

  const [showAdjustPanel, setShowAdjustPanel] = useState(false);
  const [adjustSubmitting, setAdjustSubmitting] = useState(false);
  const [adjustForm, setAdjustForm] = useState({
    adjustmentType: 'ADD' as 'ADD' | 'SUBTRACT' | 'SET' | 'RESERVE' | 'RELEASE' | 'RETURN',
    quantity: 10,
    warehouseId: '',
    reason: 'Warehouse cycle count adjustment',
    remarks: '',
  });

  const loadDetail = async (id: string) => {
    setLoading(true);
    setError(null);
    try {
      const res = await adminApi.getProductDetail(id);
      setDetail(res);
      const firstWh = res?.stockOverview?.warehouseBreakdown?.[0]?.warehouseId || '';
      setAdjustForm((prev) => ({
        ...prev,
        warehouseId: prev.warehouseId || firstWh,
      }));
    } catch (err: any) {
      setError(err?.message || 'Unable to load product and inventory details.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (!productId) {
      setDetail(null);
      setShowAdjustPanel(false);
      setError(null);
      return;
    }
    void loadDetail(productId);
  }, [productId]);

  const handleAdjustSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!detail?.product?.id) return;
    setAdjustSubmitting(true);
    try {
      await adminApi.adjustInventory({
        productId: detail.product.id,
        adjustmentType: adjustForm.adjustmentType,
        quantity: Number(adjustForm.quantity),
        warehouseId: adjustForm.warehouseId || undefined,
        reason: adjustForm.reason,
        remarks: adjustForm.remarks || undefined,
      });
      pushToast({
        title: 'Stock Adjusted',
        message: `${detail.product.sku} inventory updated & synced across portals.`,
      });
      setShowAdjustPanel(false);
      setAdjustForm((prev) => ({ ...prev, remarks: '' }));
      await Promise.all([loadDetail(detail.product.id), Promise.resolve(onUpdated())]);
    } catch (err: any) {
      pushToast({ title: 'Adjustment Failed', message: err.message, variant: 'error' });
    } finally {
      setAdjustSubmitting(false);
    }
  };

  const handleQuickAction = async (
    fn: () => Promise<any>,
    successTitle: string,
    successMsg: string
  ) => {
    if (!detail?.product?.id) return;
    try {
      await fn();
      pushToast({ title: successTitle, message: successMsg });
      await Promise.all([loadDetail(detail.product.id), Promise.resolve(onUpdated())]);
    } catch (err: any) {
      pushToast({ title: 'Action Failed', message: err.message, variant: 'error' });
    }
  };

  const product = detail?.product;
  const vendor = detail?.vendor;
  const stockOverview = detail?.stockOverview;
  const movements: any[] = detail?.movements || [];
  const approvalHistory: any[] = detail?.approvalHistory || [];
  const packaging = product
    ? parseProductPackaging(
        stockOverview?.availableStock ?? product.availableStock ?? product.stock,
        product.unit,
        product.packSize
      )
    : null;

  const attributeEntries: Array<[string, string]> = [];
  if (product?.specifications && typeof product.specifications === 'object') {
    for (const [k, v] of Object.entries(product.specifications)) {
      if (v !== undefined && v !== null && String(v).trim() !== '') {
        attributeEntries.push([k, String(v)]);
      }
    }
  }
  if (Array.isArray(product?.attributes)) {
    for (const attr of product.attributes) {
      const k = attr?.name || attr?.key;
      const v = attr?.value;
      if (k && v !== undefined && v !== null && String(v).trim() !== '') {
        if (!attributeEntries.some(([ek]) => ek.toLowerCase() === String(k).toLowerCase())) {
          attributeEntries.push([String(k), String(v)]);
        }
      }
    }
  }

  return (
    <Drawer
      open={Boolean(productId)}
      onClose={onClose}
      title={product ? product.name : 'Product & Inventory Detail'}
      subtitle={product ? `SKU: ${product.sku} • ${product.brand || 'Unbranded'}` : 'Loading...'}
    >
      {loading && !detail ? (
        <div className="py-12 text-center text-xs text-[#6F6E65]">
          Loading complete product & inventory record...
        </div>
      ) : error ? (
        <div className="p-4 rounded-xl border border-[#DC4444]/35 bg-white text-xs text-[#DC4444] space-y-3">
          <div className="flex items-center gap-2 font-medium">
            <AlertTriangle className="w-4 h-4 shrink-0" />
            <span>{error}</span>
          </div>
          {productId && (
            <Button size="sm" variant="outline" onClick={() => loadDetail(productId)}>
              Retry
            </Button>
          )}
        </div>
      ) : product ? (
        <div className="space-y-5 text-xs pb-6">
          {/* Quick Action Strip */}
          <div className="flex flex-wrap items-center gap-2 p-3 rounded-xl bg-[#F9F8F4] border border-[#E8E5D9]">
            <Button
              size="sm"
              variant="primary"
              onClick={() => setShowAdjustPanel((v) => !v)}
            >
              <SlidersHorizontal className="w-3.5 h-3.5" />
              {showAdjustPanel ? 'Hide Adjust Stock' : 'Adjust Stock'}
            </Button>

            {product.approvalStatus === 'PENDING_APPROVAL' && (
              <>
                <Button
                  size="sm"
                  variant="success"
                  onClick={() =>
                    handleQuickAction(
                      () => adminApi.approveProduct(product.id),
                      'Product Approved',
                      `${product.name} is now live on the Customer Website.`
                    )
                  }
                >
                  <CheckCircle2 className="w-3.5 h-3.5" /> Approve
                </Button>
                {onRejectProduct && (
                  <Button size="sm" variant="danger" onClick={() => onRejectProduct(product)}>
                    <XCircle className="w-3.5 h-3.5" /> Reject
                  </Button>
                )}
              </>
            )}

            <Button
              size="sm"
              variant="outline"
              onClick={() =>
                handleQuickAction(
                  () => adminApi.toggleProductVisibility(product.id, !product.isActive),
                  !product.isActive ? 'Storefront Visible' : 'Storefront Hidden',
                  `${product.name} storefront visibility updated.`
                )
              }
            >
              {product.isActive ? <EyeOff className="w-3.5 h-3.5" /> : <Eye className="w-3.5 h-3.5" />}
              {product.isActive ? 'Hide Storefront' : 'Show Storefront'}
            </Button>

            <Button
              size="sm"
              variant={product.isSuspended ? 'success' : 'danger'}
              onClick={() =>
                handleQuickAction(
                  () =>
                    product.isSuspended
                      ? adminApi.unsuspendProduct(product.id)
                      : adminApi.suspendProduct(product.id, 'Suspended by Company Admin'),
                  product.isSuspended ? 'Product Unsuspended' : 'Product Suspended',
                  `${product.name} status updated.`
                )
              }
            >
              {product.isSuspended ? 'Unsuspend' : 'Suspend'}
            </Button>

            {onEditProduct && (
              <Button size="sm" variant="outline" onClick={() => onEditProduct({ ...product })}>
                <Edit3 className="w-3.5 h-3.5" /> Edit Catalog
              </Button>
            )}
          </div>

          {/* Inline Stock Adjustment Panel */}
          {showAdjustPanel && (
            <form
              onSubmit={handleAdjustSubmit}
              className="p-4 rounded-xl bg-[#FEFCE8] border border-[#EFD30B] space-y-3"
            >
              <div className="flex items-center justify-between">
                <h4 className="font-bold text-[#1A1A19] text-sm flex items-center gap-1.5">
                  <SlidersHorizontal className="w-4 h-4" /> Adjust Inventory Stock
                </h4>
                <span className="text-[11px] font-medium text-[#25251F]">
                  Total: {stockOverview?.totalStock ?? 0} • Reserved: {stockOverview?.reservedStock ?? 0} • Available: {stockOverview?.availableStock ?? 0}
                </span>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5">
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Action</label>
                  <select
                    value={adjustForm.adjustmentType}
                    onChange={(e) =>
                      setAdjustForm({ ...adjustForm, adjustmentType: e.target.value as any })
                    }
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  >
                    <option value="ADD">Add / Receive Stock (+)</option>
                    <option value="SUBTRACT">Reduce / Dispatch Stock (-)</option>
                    <option value="SET">Correct / Set Quantity (=)</option>
                    <option value="RESERVE">Reserve Stock</option>
                    <option value="RELEASE">Release Reserved Stock</option>
                    <option value="RETURN">Return & Restock (+)</option>
                  </select>
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Quantity</label>
                  <input
                    type="number"
                    min={adjustForm.adjustmentType === 'SET' ? 0 : 1}
                    required
                    value={adjustForm.quantity}
                    onChange={(e) => setAdjustForm({ ...adjustForm, quantity: Number(e.target.value) })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Warehouse</label>
                  <select
                    value={adjustForm.warehouseId}
                    onChange={(e) => setAdjustForm({ ...adjustForm, warehouseId: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  >
                    {(stockOverview?.warehouseBreakdown || []).length === 0 ? (
                      <option value="">Primary Fulfillment Hub</option>
                    ) : (
                      (stockOverview?.warehouseBreakdown || []).map((w: any) => (
                        <option key={w.warehouseId} value={w.warehouseId}>
                          {w.warehouseName} ({w.quantity})
                        </option>
                      ))
                    )}
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Adjustment Reason *</label>
                  <input
                    required
                    value={adjustForm.reason}
                    onChange={(e) => setAdjustForm({ ...adjustForm, reason: e.target.value })}
                    placeholder="e.g. Physical cycle count replenishment"
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Internal Remarks</label>
                  <input
                    value={adjustForm.remarks}
                    onChange={(e) => setAdjustForm({ ...adjustForm, remarks: e.target.value })}
                    placeholder="Optional audit note or batch ref"
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                </div>
              </div>

              <div className="flex justify-end gap-2 pt-1">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  onClick={() => setShowAdjustPanel(false)}
                >
                  Cancel
                </Button>
                <Button type="submit" size="sm" variant="primary" disabled={adjustSubmitting}>
                  {adjustSubmitting ? 'Applying...' : 'Save Stock Adjustment'}
                </Button>
              </div>
            </form>
          )}

          {/* Suspension Notice Banner */}
          {product.isSuspended && (
            <div className="p-3 rounded-xl bg-[#FEF2F2] border border-[#DC4444]/30 flex items-start gap-2.5 text-[#DC4444]">
              <AlertTriangle className="w-4 h-4 shrink-0 mt-0.5" />
              <div className="min-w-0">
                <p className="font-bold">Product Suspended (Hidden from Customer Storefront)</p>
                {(product.suspendedReason || product.suspensionReason) && (
                  <p className="text-[11px] text-[#991B1B] mt-0.5">
                    Reason: {product.suspendedReason || product.suspensionReason}
                  </p>
                )}
              </div>
            </div>
          )}

          {/* A. Product Information */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-3">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <Package className="w-4 h-4 text-[#1A1A19]" /> A. Product Information
            </h4>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <p className="text-[#6F6E65]">Operational Status</p>
                <div className="mt-0.5">
                  <Badge
                    variant={statusBadgeVariant(
                      product.isSuspended
                        ? 'SUSPENDED'
                        : product.approvalStatus === 'APPROVED'
                          ? product.isActive
                            ? 'LIVE'
                            : 'HIDDEN'
                          : product.approvalStatus || 'PENDING_APPROVAL'
                    )}
                  >
                    {product.isSuspended
                      ? 'SUSPENDED'
                      : product.approvalStatus === 'APPROVED'
                        ? product.isActive
                          ? 'LIVE'
                          : 'HIDDEN'
                        : String(product.approvalStatus || 'PENDING_APPROVAL').replace(/_/g, ' ')}
                  </Badge>
                </div>
              </div>
              <div>
                <p className="text-[#6F6E65]">Approval Status</p>
                <div className="mt-0.5">
                  <Badge variant={statusBadgeVariant(product.approvalStatus || 'PENDING_APPROVAL')}>
                    {String(product.approvalStatus || 'PENDING_APPROVAL').replace(/_/g, ' ')}
                  </Badge>
                </div>
              </div>
              <div>
                <p className="text-[#6F6E65]">Product Name</p>
                <p className="font-semibold text-[#25251F]">{product.name}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">SKU</p>
                <p className="font-mono font-semibold text-[#25251F]">{product.sku}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Brand</p>
                <p className="font-medium text-[#25251F]">{product.brand || '—'}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Product Type</p>
                <p className="font-medium text-[#25251F]">
                  {product.productTypeName || product.subcategory || '—'}
                </p>
              </div>
              <div className="col-span-2">
                <p className="text-[#6F6E65]">Category Hierarchy</p>
                <p className="font-medium text-[#25251F]">
                  {[
                    product.mainCategoryName,
                    product.childCategoryName || product.categoryName,
                    product.productTypeName,
                  ]
                    .filter(Boolean)
                    .join(' → ') || 'Uncategorized'}
                </p>
              </div>
            </div>

            {product.description && (
              <div>
                <p className="text-[#6F6E65]">Description</p>
                <p className="text-[#25251F] mt-0.5 leading-relaxed">{product.description}</p>
              </div>
            )}

            {Array.isArray(product.images) && product.images.length > 0 && (
              <div>
                <p className="text-[#6F6E65] mb-1.5">Product Images</p>
                <div className="flex flex-wrap gap-2">
                  {product.images.map((img: string, idx: number) => (
                    <img
                      key={idx}
                      src={img}
                      alt={`${product.name} ${idx + 1}`}
                      className="w-16 h-16 rounded-lg object-cover border border-[#E8E5D9]"
                    />
                  ))}
                </div>
              </div>
            )}

            {attributeEntries.length > 0 && (
              <div>
                <p className="text-[#6F6E65] mb-1.5">Specifications & Attributes</p>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-1.5">
                  {attributeEntries.map(([k, v]) => (
                    <div
                      key={k}
                      className="px-2.5 py-1.5 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] flex justify-between gap-2"
                    >
                      <span className="text-[#6F6E65]">{k}</span>
                      <span className="font-medium text-[#25251F] text-right">{v}</span>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </section>

          {/* B. Vendor Information */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-2.5">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <Store className="w-4 h-4 text-[#1A1A19]" /> B. Vendor Information
            </h4>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <p className="text-[#6F6E65]">Vendor Business Name</p>
                <p className="font-semibold text-[#25251F]">
                  {vendor?.businessName || product.vendorName}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Vendor ID</p>
                <p className="font-mono text-[#25251F]">{vendor?.id || product.vendorId}</p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Contact</p>
                <p className="text-[#25251F]">
                  {[vendor?.email, vendor?.phone].filter(Boolean).join(' • ') || 'Authorized Admin Only'}
                </p>
              </div>
              <div>
                <p className="text-[#6F6E65]">Vendor Approval Status</p>
                <div className="mt-0.5">
                  <Badge variant={statusBadgeVariant(vendor?.approvalStatus || 'APPROVED')}>
                    {vendor?.approvalStatus || 'APPROVED'}
                  </Badge>
                </div>
              </div>
            </div>
          </section>

          {/* C. Pricing & Tax */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-2.5">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <IndianRupee className="w-4 h-4 text-[#1A1A19]" /> C. Pricing & Tax
            </h4>
            <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
              <div className="p-2.5 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                <p className="text-[#6F6E65]">MRP</p>
                <p className="font-bold text-[#25251F] mt-0.5">{formatINR(product.mrp)}</p>
              </div>
              <div className="p-2.5 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                <p className="text-[#6F6E65]">Selling Price</p>
                <p className="font-bold text-[#16845B] mt-0.5">{formatINR(product.sellingPrice)}</p>
              </div>
              <div className="p-2.5 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                <p className="text-[#6F6E65]">Discount</p>
                <p className="font-bold text-[#25251F] mt-0.5">{product.discount ?? 0}%</p>
              </div>
              <div className="p-2.5 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9]">
                <p className="text-[#6F6E65]">GST Slab</p>
                <p className="font-bold text-[#25251F] mt-0.5">
                  {product.gstRate ?? 18}%{product.hsnCode ? ` (HSN ${product.hsnCode})` : ''}
                </p>
              </div>
            </div>
          </section>

          {/* D. Stock Overview */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-3">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <Boxes className="w-4 h-4 text-[#1A1A19]" /> D. Stock Overview
            </h4>
            <div className="grid grid-cols-1 xs:grid-cols-3 gap-2.5">
              <div className="p-2.5 rounded-lg bg-[#F2F0E8] border border-[#E8E5D9]">
                <p className="text-[#6F6E65]">Total Stock</p>
                <p className="text-base font-bold text-[#25251F]">
                  {stockOverview?.totalStock ?? 0}
                </p>
              </div>
              <div className="p-2.5 rounded-lg bg-[#ECFDF5] border border-[#16845B]/25">
                <p className="text-[#16845B]">Available Stock</p>
                <p className="text-base font-bold text-[#16845B]">
                  {stockOverview?.availableStock ?? 0}
                </p>
              </div>
              <div className="p-2.5 rounded-lg bg-[#FFFBEB] border border-[#D97706]/25">
                <p className="text-[#B45309]">Reserved Stock</p>
                <p className="text-base font-bold text-[#B45309]">
                  {stockOverview?.reservedStock ?? 0}
                </p>
              </div>
            </div>

            {packaging && (
              <div
                className={`p-3 rounded-lg bg-[#F9F8F4] border border-[#E8E5D9] grid gap-2.5 ${
                  packaging.unitMeasureLabel
                    ? 'grid-cols-2 sm:grid-cols-4'
                    : 'grid-cols-1 sm:grid-cols-3'
                }`}
              >
                <div className="min-w-0">
                  <p className="text-[#6F6E65]">Available Quantity</p>
                  <p className="font-semibold text-[#25251F]">
                    {packaging.availableQuantity.toLocaleString('en-IN')}
                  </p>
                </div>
                <div className="min-w-0">
                  <p className="text-[#6F6E65]">Unit</p>
                  <p className="font-semibold text-[#25251F]">{packaging.unit}</p>
                </div>
                {packaging.unitMeasureLabel ? (
                  <>
                    <div className="min-w-0">
                      <p className="text-[#6F6E65]">
                        {packaging.measureKind === 'VOLUME' ? 'Unit Volume' : 'Unit Weight'}
                      </p>
                      <p className="font-semibold text-[#25251F]">{packaging.unitMeasureLabel}</p>
                    </div>
                    <div className="min-w-0">
                      <p className="text-[#6F6E65]">
                        {packaging.measureKind === 'VOLUME'
                          ? 'Total Available Volume'
                          : 'Total Available Weight'}
                      </p>
                      <p className="font-semibold text-[#25251F]">{packaging.totalMeasureLabel}</p>
                    </div>
                  </>
                ) : (
                  <div className="min-w-0">
                    <p className="text-[#6F6E65]">Packaging / Size</p>
                    <p className="font-semibold text-[#25251F]">{packaging.packSizeLabel}</p>
                  </div>
                )}
              </div>
            )}

            {/* Warehouse-wise Stock */}
            <div>
              <p className="font-semibold text-[#25251F] mb-1.5 flex items-center gap-1.5">
                <Warehouse className="w-3.5 h-3.5 text-[#6F6E65]" /> Warehouse-wise Stock
              </p>
              {(stockOverview?.warehouseBreakdown || []).length === 0 ? (
                <p className="text-[#6F6E65]">No warehouse stock allocations recorded.</p>
              ) : (
                <div className="border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9]">
                  {stockOverview.warehouseBreakdown.map((wh: any) => (
                    <div key={wh.warehouseId} className="px-3 py-2 flex items-center justify-between">
                      <div>
                        <p className="font-medium text-[#25251F]">{wh.warehouseName}</p>
                        <p className="text-[11px] text-[#6F6E65]">
                          {wh.warehouseId}
                          {wh.city ? ` • ${wh.city}` : ''}
                          {wh.pincode ? ` - ${wh.pincode}` : ''}
                        </p>
                      </div>
                      <span className="font-bold text-[#25251F]">
                        {wh.quantity} {product.unit}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Vendor-wise Stock */}
            <div>
              <p className="font-semibold text-[#25251F] mb-1.5">Vendor-wise Stock</p>
              <div className="border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9]">
                {(stockOverview?.vendorBreakdown || []).map((vb: any) => (
                  <div key={vb.productId} className="px-3 py-2 flex items-center justify-between gap-2">
                    <div>
                      <p className="font-medium text-[#25251F]">{vb.vendorName}</p>
                      <p className="text-[11px] text-[#6F6E65]">
                        Selling: {formatINR(vb.sellingPrice)} • Reserved: {vb.reservedStock}
                      </p>
                    </div>
                    <span className="font-bold text-[#25251F]">
                      {vb.availableStock} {product.unit}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </section>

          {/* E. Stock Movement History */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-2.5">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <History className="w-4 h-4 text-[#1A1A19]" /> E. Stock Movement History
            </h4>
            {movements.length === 0 ? (
              <p className="text-[#6F6E65]">No stock movement entries recorded for this product yet.</p>
            ) : (
              <div className="border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9] max-h-64 overflow-y-auto">
                {movements.map((m: any) => (
                  <div key={m.id} className="p-2.5 flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <p className="font-semibold text-[#25251F]">
                        {getMovementTypeLabel(m.type, m.reason)}
                      </p>
                      <p className="text-[#6F6E65] break-words">{m.reason}</p>
                      <p className="text-[11px] text-[#8C8A7E] mt-0.5">
                        {m.warehouseName ? `${m.warehouseName} • ` : ''}
                        Ref: {m.referenceNumber || m.id} • By {m.performedBy || 'System'}
                      </p>
                    </div>
                    <div className="text-right shrink-0">
                      <Badge variant={m.quantityDelta >= 0 ? 'success' : 'warning'}>
                        {m.quantityDelta >= 0 ? `+${m.quantityDelta}` : m.quantityDelta}
                      </Badge>
                      <p className="text-[11px] text-[#6F6E65] mt-0.5">
                        {m.quantityBefore} → {m.quantityAfter}
                      </p>
                      <p className="text-[10px] text-[#8C8A7E]">{formatDateTime(m.createdAt)}</p>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>

          {/* F. Product Approval History */}
          <section className="bg-white border border-[#E8E5D9] rounded-xl p-4 space-y-2.5">
            <h4 className="font-bold text-sm text-[#25251F] flex items-center gap-2">
              <ShieldCheck className="w-4 h-4 text-[#1A1A19]" /> F. Product Approval History
            </h4>
            {approvalHistory.length === 0 ? (
              <p className="text-[#6F6E65]">No approval history timestamps recorded.</p>
            ) : (
              <div className="border border-[#E8E5D9] rounded-lg divide-y divide-[#E8E5D9]">
                {approvalHistory.map((h, i) => (
                  <div key={i} className="p-2.5 flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5">
                        <Badge variant={statusBadgeVariant(h.status)}>{h.action}</Badge>
                        {h.actor && <span className="text-[#6F6E65]">by {h.actor}</span>}
                      </div>
                      {h.remarks && <p className="text-[#25251F] mt-1">{h.remarks}</p>}
                    </div>
                    <span className="text-[11px] text-[#6F6E65] shrink-0">
                      {h.timestamp ? formatDateTime(h.timestamp) : '—'}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </section>
        </div>
      ) : null}
    </Drawer>
  );
};
