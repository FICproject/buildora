import React, { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Scale, X, ShoppingCart, Trash2, CheckCircle2, Zap, AlertTriangle } from 'lucide-react';
import { useCompareStore } from '../store/useCompareStore';
import { useCartStore } from '../store/useCartStore';
import { formatCurrency } from '@buildora/utils';
import { Button } from '../components/ui/Button';
import { api } from '../services/api';
import { Product } from '@buildora/types';

export const ComparePage: React.FC = () => {
  const navigate = useNavigate();
  const { items, removeItem, clearCompare } = useCompareStore();
  const { addItem } = useCartStore();
  const [liveProducts, setLiveProducts] = useState<Record<string, Product | null>>({});
  const [loadingLive, setLoadingLive] = useState(false);

  useEffect(() => {
    let active = true;
    if (items.length === 0) return;

    setLoadingLive(true);
    Promise.all(
      items.map(async (item) => {
        try {
          const fresh = await api.getProductBySlug(item.slug);
          return [item.id, fresh] as const;
        } catch {
          return [item.id, null] as const;
        }
      })
    )
      .then((entries) => {
        if (!active) return;
        const map: Record<string, Product | null> = {};
        for (const [id, prod] of entries) {
          map[id] = prod;
        }
        setLiveProducts(map);
      })
      .finally(() => {
        if (active) setLoadingLive(false);
      });

    return () => {
      active = false;
    };
  }, [items]);

  if (items.length === 0) {
    return (
      <div className="max-w-2xl mx-auto px-4 py-16 text-center space-y-4">
        <div className="w-16 h-16 rounded-full bg-slate-100 flex items-center justify-center mx-auto text-slate-400">
          <Scale className="w-8 h-8" />
        </div>
        <h1 className="text-xl font-bold text-slate-800">No Products in Comparison</h1>
        <p className="text-xs text-slate-500 max-w-sm mx-auto">
          Add up to 4 construction materials from any category to compare grades, technical specifications, prices, and delivery speeds side-by-side.
        </p>
        <Button variant="primary" size="md" onClick={() => navigate('/products')}>
          Explore Catalogue
        </Button>
      </div>
    );
  }

  const resolvedItems = items.map((item) => ({
    cached: item,
    live: liveProducts[item.id] !== undefined ? liveProducts[item.id] : item,
    isUnavailable: liveProducts[item.id] === null
  }));

  const getProductField = (prod: Product, keys: string[]): string | undefined => {
    const anyProd = prod as any;
    for (const k of keys) {
      if (anyProd[k]) return String(anyProd[k]);
    }
    if (prod.specifications) {
      for (const [specKey, specVal] of Object.entries(prod.specifications)) {
        if (keys.some((k) => specKey.toLowerCase() === k.toLowerCase()) && specVal) {
          return String(specVal);
        }
      }
    }
    return undefined;
  };

  const hasProductType = resolvedItems.some(
    ({ live, cached }) => Boolean(getProductField(live || cached, ['productType', 'Product Type', 'Type']))
  );
  const hasDimensions = resolvedItems.some(
    ({ live, cached }) => Boolean(getProductField(live || cached, ['dimensions', 'Dimensions', 'size', 'Size']))
  );
  const hasMaterial = resolvedItems.some(
    ({ live, cached }) => Boolean(getProductField(live || cached, ['material', 'Material']))
  );
  const hasVariants = resolvedItems.some(
    ({ live, cached }) => Boolean((live || cached).variants && (live || cached).variants!.length > 0)
  );
  const hasDiscount = resolvedItems.some(({ live, cached }) => {
    const p = live || cached;
    return p.mrp > p.price || (p.discount && p.discount > 0);
  });

  // Collect all unique specification keys across compared products (excluding duplicates already shown above)
  const excludedSpecKeys = new Set(['dimensions', 'size', 'material', 'product type', 'type']);
  const allSpecKeys = Array.from(
    new Set(
      resolvedItems.flatMap(({ live, cached }) =>
        Object.keys((live || cached).specifications || {}).filter(
          (k) => !excludedSpecKeys.has(k.toLowerCase())
        )
      )
    )
  );

  return (
    <div className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 py-8 space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3 pb-4 border-b border-slate-200">
        <div className="min-w-0">
          <h1 className="text-xl sm:text-2xl font-black text-slate-900">
            Compare Material Specifications ({items.length}/4)
          </h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Side-by-side engineering specifications and live backend pricing.
            {loadingLive ? ' Refreshing live product data...' : ''}
          </p>
        </div>
        <div className="flex items-center gap-3">
          <Link
            to="/products"
            className="text-xs font-bold text-brand-blue-800 hover:underline"
          >
            + Add More Products
          </Link>
          <button
            type="button"
            onClick={clearCompare}
            className="text-xs font-semibold text-slate-500 hover:text-red-600 flex items-center gap-1 flex-shrink-0"
          >
            <Trash2 className="w-3.5 h-3.5" /> Clear All
          </button>
        </div>
      </div>

      <div className="overflow-x-auto bg-white rounded-2xl border border-slate-200 shadow-card">
        <table className="w-full text-xs text-left border-collapse">
          <thead>
            <tr className="border-b border-slate-200 bg-slate-50/50">
              <th className="p-3 sm:p-4 w-32 sm:w-44 font-bold text-slate-400 uppercase tracking-wider sticky left-0 z-10 bg-slate-50/95 backdrop-blur-xs">
                Product Details
              </th>
              {resolvedItems.map(({ cached, live, isUnavailable }) => {
                const prod = live || cached;
                const discountPct =
                  prod.mrp > prod.price
                    ? Math.round(((prod.mrp - prod.price) / prod.mrp) * 100)
                    : prod.discount || 0;
                return (
                  <th key={cached.id} className="p-4 min-w-[220px] max-w-[280px] align-top">
                    <div className="space-y-3">
                      <div className="relative aspect-square rounded-xl overflow-hidden bg-slate-100 border border-slate-200 flex items-center justify-center">
                        {prod.images && prod.images[0] ? (
                          <img src={prod.images[0]} alt={prod.name} className="w-full h-full object-cover" />
                        ) : (
                          <span className="text-[11px] font-bold text-slate-400 px-3 text-center">
                            {prod.name}
                          </span>
                        )}
                        <button
                          type="button"
                          onClick={() => removeItem(cached.id)}
                          className="absolute top-2 right-2 p-1.5 rounded-full bg-white/95 text-slate-500 hover:text-red-600 shadow"
                          title="Remove from comparison"
                          aria-label={`Remove ${prod.name} from comparison`}
                        >
                          <X className="w-3.5 h-3.5" />
                        </button>
                      </div>
                      <div>
                        <span className="text-[10px] font-bold text-brand-blue-800 uppercase">
                          {prod.brand}
                        </span>
                        <Link
                          to={`/products/${prod.slug}`}
                          className="block font-bold text-slate-900 hover:text-brand-blue-900 mt-0.5 line-clamp-2"
                        >
                          {prod.name}
                        </Link>
                      </div>
                      {isUnavailable ? (
                        <div className="inline-flex items-center gap-1 px-2 py-1 rounded-md bg-rose-50 text-rose-700 text-[11px] font-bold">
                          <AlertTriangle className="w-3.5 h-3.5" /> Product Unavailable
                        </div>
                      ) : (
                        <>
                          <div className="flex flex-wrap items-baseline gap-2">
                            <span className="text-base font-black text-slate-900">
                              {formatCurrency(prod.price)}
                            </span>
                            {prod.mrp > prod.price && (
                              <span className="text-slate-400 line-through text-[11px]">
                                {formatCurrency(prod.mrp)}
                              </span>
                            )}
                            {discountPct > 0 && (
                              <span className="text-[10px] font-bold text-emerald-700 bg-emerald-50 px-1.5 py-0.5 rounded">
                                {discountPct}% OFF
                              </span>
                            )}
                          </div>
                          <Button
                            variant="primary"
                            size="sm"
                            disabled={!prod.inStock}
                            onClick={() => addItem(prod, 1)}
                            className="w-full"
                            leftIcon={<ShoppingCart className="w-3.5 h-3.5" />}
                          >
                            {prod.inStock ? 'Add to Cart' : 'Out of Stock'}
                          </Button>
                        </>
                      )}
                    </div>
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            <tr className="hover:bg-slate-50/50">
              <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Category</td>
              {resolvedItems.map(({ cached, live }) => (
                <td key={cached.id} className="p-4 font-medium text-slate-800">
                  {(live || cached).category || '—'}
                </td>
              ))}
            </tr>

            {hasDiscount && (
              <tr className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">MRP &amp; Discount</td>
                {resolvedItems.map(({ cached, live }) => {
                  const p = live || cached;
                  const discountPct =
                    p.mrp > p.price ? Math.round(((p.mrp - p.price) / p.mrp) * 100) : p.discount || 0;
                  return (
                    <td key={cached.id} className="p-4 text-slate-800">
                      {p.mrp ? formatCurrency(p.mrp) : '—'}
                      {discountPct > 0 ? ` (${discountPct}% off)` : ''}
                    </td>
                  );
                })}
              </tr>
            )}

            {hasProductType && (
              <tr className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Product Type</td>
                {resolvedItems.map(({ cached, live }) => (
                  <td key={cached.id} className="p-4 text-slate-800">
                    {getProductField(live || cached, ['productType', 'Product Type', 'Type']) || '—'}
                  </td>
                ))}
              </tr>
            )}

            {hasDimensions && (
              <tr className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Dimensions / Size</td>
                {resolvedItems.map(({ cached, live }) => (
                  <td key={cached.id} className="p-4 text-slate-800">
                    {getProductField(live || cached, ['dimensions', 'Dimensions', 'size', 'Size']) || '—'}
                  </td>
                ))}
              </tr>
            )}

            {hasMaterial && (
              <tr className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Material</td>
                {resolvedItems.map(({ cached, live }) => (
                  <td key={cached.id} className="p-4 text-slate-800">
                    {getProductField(live || cached, ['material', 'Material']) || '—'}
                  </td>
                ))}
              </tr>
            )}

            {hasVariants && (
              <tr className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Available Variants</td>
                {resolvedItems.map(({ cached, live }) => {
                  const variants = (live || cached).variants || [];
                  return (
                    <td key={cached.id} className="p-4 text-slate-800">
                      {variants.length > 0
                        ? variants.map((v) => v.name || Object.values(v.attributes || {}).join(' / ')).join(', ')
                        : 'Standard'}
                    </td>
                  );
                })}
              </tr>
            )}

            <tr className="hover:bg-slate-50/50">
              <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Delivery Dispatch</td>
              {resolvedItems.map(({ cached, live }) => {
                const p = live || cached;
                return (
                  <td key={cached.id} className="p-4">
                    {p.deliverySpeedAvailable?.includes('ASAP_60') ? (
                      <span className="inline-flex items-center gap-1 text-emerald-700 font-bold">
                        <Zap className="w-3.5 h-3.5 fill-current" /> 60-Minute Site Dispatch
                      </span>
                    ) : (
                      <span className="text-slate-600 font-medium">Standard / Scheduled</span>
                    )}
                  </td>
                );
              })}
            </tr>

            <tr className="hover:bg-slate-50/50">
              <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">Stock Availability</td>
              {resolvedItems.map(({ cached, live, isUnavailable }) => {
                const p = live || cached;
                return (
                  <td key={cached.id} className="p-4">
                    {isUnavailable ? (
                      <span className="text-rose-600 font-bold">Unavailable</span>
                    ) : p.inStock ? (
                      <span className="text-emerald-700 font-bold flex items-center gap-1">
                        <CheckCircle2 className="w-3.5 h-3.5" /> In Stock ({p.stockCount} units)
                      </span>
                    ) : (
                      <span className="text-red-600 font-bold">Out of Stock</span>
                    )}
                  </td>
                );
              })}
            </tr>

            {allSpecKeys.map((key) => (
              <tr key={key} className="hover:bg-slate-50/50">
                <td className="p-4 font-bold text-slate-700 bg-slate-50/30 sticky left-0">{key}</td>
                {resolvedItems.map(({ cached, live }) => (
                  <td key={cached.id} className="p-4 text-slate-800">
                    {(live || cached).specifications?.[key] || '—'}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
};
