import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { Product } from '@buildora/types';

interface CompareActionResult {
  success: boolean;
  action: 'added' | 'removed' | 'duplicate' | 'limit';
  message: string;
}

interface CompareStoreState {
  items: Product[];
  addItem: (product: Product) => CompareActionResult;
  toggleItem: (product: Product) => CompareActionResult;
  removeItem: (productId: string) => void;
  clearCompare: () => void;
  isInCompare: (productId: string) => boolean;
}

export const useCompareStore = create<CompareStoreState>()(
  persist(
    (set, get) => ({
      items: [],
      addItem: (product) => {
        const current = get().items;
        if (current.some((i) => i.id === product.id)) {
          return { success: false, action: 'duplicate', message: 'Product already in comparison' };
        }
        if (current.length >= 4) {
          return { success: false, action: 'limit', message: 'You can compare up to 4 products at a time' };
        }
        set({ items: [...current, product] });
        return { success: true, action: 'added', message: 'Added to comparison list' };
      },
      toggleItem: (product) => {
        const current = get().items;
        if (current.some((i) => i.id === product.id)) {
          set({ items: current.filter((i) => i.id !== product.id) });
          return { success: true, action: 'removed', message: 'Removed from comparison list' };
        }
        if (current.length >= 4) {
          return { success: false, action: 'limit', message: 'You can compare up to 4 products at a time' };
        }
        set({ items: [...current, product] });
        return { success: true, action: 'added', message: 'Added to comparison list' };
      },
      removeItem: (productId) => {
        set((state) => ({
          items: state.items.filter((i) => i.id !== productId)
        }));
      },
      clearCompare: () => set({ items: [] }),
      isInCompare: (productId) => get().items.some((i) => i.id === productId)
    }),
    {
      name: 'buildora-compare-storage'
    }
  )
);
