import React, { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  X,
  Heart,
  Trash2,
  ShoppingCart,
  ArrowRight,
  Loader2,
  LogIn
} from 'lucide-react';
import { Product } from '@buildora/types';
import { formatCurrency } from '@buildora/utils';
import { useWishlistStore } from '../../store/useWishlistStore';
import { useCartStore } from '../../store/useCartStore';
import { useAuthStore } from '../../store/useAuthStore';
import { Button } from '../ui/Button';
import { VariantSelectionModal } from './VariantSelectionModal';

export interface WishlistDrawerProps {
  isOpen: boolean;
  onClose: () => void;
}

const FALLBACK_PRODUCT_IMAGE =
  'https://images.unsplash.com/photo-1590069261209-f8e9b8642343?auto=format&fit=crop&w=800&q=80';

export const WishlistDrawer: React.FC<WishlistDrawerProps> = ({ isOpen, onClose }) => {
  const navigate = useNavigate();
  const { items, isSyncing, removeItem, fetchFromServer } = useWishlistStore();
  const { items: cartItems, addItem } = useCartStore();
  const { isAuthenticated, openAuthModal } = useAuthStore();

  const [variantProduct, setVariantProduct] = useState<Product | null>(null);
  const [recentlyAddedId, setRecentlyAddedId] = useState<string | null>(null);

  // Sync latest server wishlist when opening drawer for an authenticated user
  useEffect(() => {
    if (isOpen && isAuthenticated) {
      void fetchFromServer();
    }
  }, [isOpen, isAuthenticated, fetchFromServer]);

  // Prevent background scrolling while drawer is open
  useEffect(() => {
    if (!isOpen) return;
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.body.style.overflow = prevOverflow;
    };
  }, [isOpen]);

  // Close drawer on Escape key (when nested variant modal is closed)
  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !variantProduct) {
        onClose();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, variantProduct, onClose]);

  if (!isOpen) return null;

  const isProductOutOfStock = (product: Product): boolean => {
    const hasMulti = !!(product.variants && product.variants.length > 1);
    return (
      !product.inStock ||
      product.stockCount <= 0 ||
      (hasMulti &&
        Boolean(
          product.variants?.every(
            (v) => !v.inStock || (v.stock !== undefined && v.stock <= 0)
          )
        ))
    );
  };

  const getDiscountPercent = (product: Product): number => {
    if (typeof product.discount === 'number' && product.discount > 0) {
      return Math.round(product.discount);
    }
    if (product.mrp > product.price && product.mrp > 0) {
      return Math.round(((product.mrp - product.price) / product.mrp) * 100);
    }
    return 0;
  };

  const handleAddToCart = (product: Product) => {
    if (isProductOutOfStock(product)) return;
    const hasMultipleVariants = !!(product.variants && product.variants.length > 1);
    if (hasMultipleVariants) {
      setVariantProduct(product);
      return;
    }
    const singleVariant =
      product.variants && product.variants.length === 1
        ? product.variants[0]
        : undefined;
    addItem(product, 1, singleVariant);
    setRecentlyAddedId(product.id);
    window.setTimeout(() => {
      setRecentlyAddedId((prev) => (prev === product.id ? null : prev));
    }, 1500);
  };

  const handleViewAll = () => {
    onClose();
    if (!isAuthenticated) {
      openAuthModal('/account/wishlist', 'Sign in to view your saved Wishlist items.');
      return;
    }
    navigate('/account/wishlist');
  };

  const handleBrowseMaterials = () => {
    onClose();
    navigate('/products');
  };

  return (
    <>
      <div
        className="fixed inset-0 z-50 flex justify-end"
        role="dialog"
        aria-modal="true"
        aria-labelledby="wishlist-drawer-title"
      >
        {/* Subtle Backdrop Overlay */}
        <div
          className="fixed inset-0 bg-slate-900/50 backdrop-blur-[2px] transition-opacity"
          onClick={onClose}
          aria-hidden="true"
        />

        {/* Responsive Right-Side Drawer Panel */}
        <aside className="relative z-10 w-full sm:w-[400px] md:w-[440px] max-w-full bg-white h-full shadow-2xl flex flex-col animate-in slide-in-from-right duration-200 border-l border-slate-200/80">
          {/* Header */}
          <div className="flex items-center justify-between px-4 sm:px-5 py-4 border-b border-slate-100 bg-slate-50/70">
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="w-8 h-8 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center flex-shrink-0">
                <Heart className="w-4 h-4 fill-current" />
              </div>
              <div className="flex items-center gap-2 min-w-0">
                <h3
                  id="wishlist-drawer-title"
                  className="font-black text-base text-slate-900 truncate"
                >
                  My Wishlist
                </h3>
                <span className="text-[11px] bg-rose-100 text-rose-700 font-bold px-2 py-0.5 rounded-full flex-shrink-0">
                  {items.length} {items.length === 1 ? 'item' : 'items'}
                </span>
              </div>
            </div>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close wishlist drawer"
              className="p-1.5 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-100 transition-colors cursor-pointer"
            >
              <X className="w-5 h-5" />
            </button>
          </div>

          {/* Auth Sync Hint for Guests */}
          {!isAuthenticated && (
            <div className="px-4 py-2.5 bg-brand-blue-50/80 border-b border-brand-blue-100 flex items-center justify-between gap-2 text-xs">
              <span className="text-brand-blue-900 font-medium">
                Sign in to sync your saved materials across devices.
              </span>
              <button
                type="button"
                onClick={() => {
                  onClose();
                  openAuthModal('/account/wishlist', 'Sign in to view and sync your saved Wishlist.');
                }}
                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-brand-blue-900 text-white font-bold hover:bg-brand-blue-800 flex-shrink-0 cursor-pointer"
              >
                <LogIn className="w-3 h-3" />
                Sign In
              </button>
            </div>
          )}

          {/* Body Content */}
          <div className="flex-1 overflow-y-auto p-4 space-y-3">
            {isSyncing && items.length === 0 ? (
              <div className="h-full flex flex-col items-center justify-center text-center p-6 space-y-3 text-slate-500">
                <Loader2 className="w-7 h-7 animate-spin text-brand-blue-700" />
                <p className="text-xs font-semibold">Loading your saved materials...</p>
              </div>
            ) : items.length === 0 ? (
              <div className="h-full flex flex-col items-center justify-center text-center p-6 space-y-3.5">
                <div className="w-16 h-16 rounded-full bg-slate-100 flex items-center justify-center text-slate-400">
                  <Heart className="w-8 h-8" />
                </div>
                <h4 className="font-bold text-base text-slate-800">
                  Your Wishlist is Empty
                </h4>
                <p className="text-xs text-slate-500 max-w-xs leading-relaxed">
                  Save construction materials, tools, or finishes here to track prices and add them quickly to your cart.
                </p>
                <Button
                  variant="primary"
                  size="sm"
                  onClick={handleBrowseMaterials}
                >
                  Browse Materials
                </Button>
              </div>
            ) : (
              items.map((product) => {
                const outOfStock = isProductOutOfStock(product);
                const discountPct = getDiscountPercent(product);
                const hasMultipleVariants = !!(
                  product.variants && product.variants.length > 1
                );
                const imageUrl =
                  product.images && product.images.length > 0
                    ? product.images[0]
                    : FALLBACK_PRODUCT_IMAGE;
                const cartQty = cartItems
                  .filter((c) => c.productId === product.id)
                  .reduce((sum, c) => sum + c.quantity, 0);
                const justAdded = recentlyAddedId === product.id;

                return (
                  <div
                    key={product.id}
                    className="flex gap-3 p-3 rounded-xl border border-slate-200/90 bg-white hover:border-slate-300 transition-colors"
                  >
                    {/* Product Thumbnail */}
                    <Link
                      to={`/products/${product.slug}`}
                      onClick={onClose}
                      className="w-20 h-20 rounded-lg bg-slate-50 border border-slate-100 overflow-hidden flex-shrink-0 flex items-center justify-center p-1.5"
                    >
                      <img
                        src={imageUrl}
                        alt={product.name}
                        className="max-w-full max-h-full object-contain"
                      />
                    </Link>

                    {/* Details & Actions */}
                    <div className="flex-1 min-w-0 flex flex-col justify-between gap-2">
                      <div className="flex items-start justify-between gap-2 min-w-0">
                        <div className="min-w-0 flex-1 space-y-0.5">
                          {product.brand && (
                            <div className="text-[10px] font-bold text-brand-blue-700 uppercase tracking-wide truncate">
                              {product.brand}
                            </div>
                          )}
                          <Link
                            to={`/products/${product.slug}`}
                            onClick={onClose}
                            className="block text-xs sm:text-[13px] font-bold text-slate-900 hover:text-brand-blue-800 line-clamp-2 leading-snug"
                            title={product.name}
                          >
                            {product.name}
                          </Link>

                          {/* Price Row */}
                          <div className="flex items-center flex-wrap gap-1.5 pt-0.5">
                            <span className="text-sm font-black text-slate-900">
                              {formatCurrency(product.price)}
                            </span>
                            {product.mrp > product.price && (
                              <span className="text-[11px] text-slate-400 line-through">
                                {formatCurrency(product.mrp)}
                              </span>
                            )}
                            {discountPct > 0 && (
                              <span className="text-[10px] font-extrabold text-emerald-700 bg-emerald-50 border border-emerald-200 px-1.5 py-0.5 rounded">
                                {discountPct}% OFF
                              </span>
                            )}
                          </div>

                          {/* Stock Availability */}
                          <div className="pt-0.5 flex items-center gap-2">
                            {outOfStock ? (
                              <span className="text-[10px] font-bold text-red-700 bg-red-50 border border-red-200 px-1.5 py-0.5 rounded">
                                Out of Stock
                              </span>
                            ) : (
                              <span className="text-[10px] font-bold text-emerald-700 bg-emerald-50/80 px-1.5 py-0.5 rounded">
                                {product.stockCount > 0 && product.stockCount <= 10
                                  ? `In Stock (${product.stockCount} left)`
                                  : 'In Stock'}
                              </span>
                            )}
                            {product.unit && (
                              <span className="text-[10px] text-slate-400 truncate">
                                {product.unit}
                              </span>
                            )}
                          </div>
                        </div>

                        {/* Remove from Wishlist */}
                        <button
                          type="button"
                          onClick={() => removeItem(product.id)}
                          aria-label={`Remove ${product.name} from wishlist`}
                          title="Remove from Wishlist"
                          className="p-1.5 rounded-lg text-slate-400 hover:text-red-600 hover:bg-red-50 transition-colors flex-shrink-0 cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>

                      {/* Add to Cart Action */}
                      <div className="flex items-center gap-2">
                        <button
                          type="button"
                          disabled={outOfStock}
                          onClick={() => handleAddToCart(product)}
                          className={`flex-1 py-1.5 px-3 rounded-lg text-xs font-bold flex items-center justify-center gap-1.5 transition-colors ${
                            outOfStock
                              ? 'bg-slate-100 text-slate-400 border border-slate-200 cursor-not-allowed'
                              : justAdded
                              ? 'bg-emerald-600 text-white border border-emerald-600'
                              : 'border border-[#1e7e34] text-[#1e7e34] hover:bg-[#1e7e34] hover:text-white cursor-pointer'
                          }`}
                        >
                          <ShoppingCart className="w-3.5 h-3.5" />
                          <span>
                            {outOfStock
                              ? 'Out of Stock'
                              : hasMultipleVariants
                              ? `Select Option (${product.variants!.length})`
                              : justAdded
                              ? 'Added to Cart'
                              : cartQty > 0
                              ? `Add More (${cartQty} in Cart)`
                              : 'Add to Cart'}
                          </span>
                        </button>
                      </div>
                    </div>
                  </div>
                );
              })
            )}
          </div>

          {/* Drawer Footer */}
          {items.length > 0 && (
            <div className="p-4 border-t border-slate-200 bg-slate-50/70 flex flex-col gap-2">
              <Button
                variant="primary"
                size="md"
                onClick={handleViewAll}
                className="w-full"
                rightIcon={<ArrowRight className="w-4 h-4" />}
              >
                View All Wishlist ({items.length})
              </Button>
            </div>
          )}
        </aside>
      </div>

      {/* Multi-variant selection support matching ProductCard rules */}
      {variantProduct && (
        <VariantSelectionModal
          isOpen={Boolean(variantProduct)}
          onClose={() => setVariantProduct(null)}
          product={variantProduct}
        />
      )}
    </>
  );
};
