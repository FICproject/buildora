import { create } from 'zustand';
import { VendorOrder } from '@buildora/types';
import { vendorApi } from '../services/vendorApi';

export interface VendorOrderSummaryCounts {
  totalOrders: number;
  newOrders: number;
  accepted: number;
  preparing: number;
  readyForPickup: number;
  pickedUp: number;
  outForDelivery: number;
  delivered: number;
  rejectedCancelled: number;
}

export interface VendorOrderFilters {
  status: string;
  search: string;
  paymentStatus: string;
  paymentMethod: string;
  date: string;
  page: number;
  limit: number;
}

const DEFAULT_FILTERS: VendorOrderFilters = {
  status: 'ALL',
  search: '',
  paymentStatus: 'ALL',
  paymentMethod: 'ALL',
  date: '',
  page: 1,
  limit: 15,
};

const EMPTY_SUMMARY: VendorOrderSummaryCounts = {
  totalOrders: 0,
  newOrders: 0,
  accepted: 0,
  preparing: 0,
  readyForPickup: 0,
  pickedUp: 0,
  outForDelivery: 0,
  delivered: 0,
  rejectedCancelled: 0,
};

interface VendorOrderStore {
  orders: (VendorOrder & Record<string, any>)[];
  summaryCounts: VendorOrderSummaryCounts;
  total: number;
  page: number;
  limit: number;
  totalPages: number;
  filters: VendorOrderFilters;
  isLoading: boolean;
  error: string | null;
  fetchOrders: (override?: Partial<VendorOrderFilters>) => Promise<void>;
  setFilters: (patch: Partial<VendorOrderFilters>) => Promise<void>;
  resetFilters: () => Promise<void>;
  fetchOrderById: (id: string) => Promise<VendorOrder & Record<string, any>>;
  acceptOrder: (id: string, note?: string) => Promise<boolean>;
  rejectOrder: (id: string, reason: string) => Promise<boolean>;
  startPreparing: (id: string, note?: string) => Promise<boolean>;
  markReadyForPickup: (
    id: string,
    payload: {
      warehouseId?: string;
      confirmItemsPrepared: boolean;
      confirmQuantitiesVerified: boolean;
      notes?: string;
    }
  ) => Promise<any>;
  confirmPicking: (
    id: string,
    payload: {
      pickedItems?: Array<{ productId: string; sku?: string; pickedQuantity: number; shortageReason?: string }>;
      notes?: string;
    }
  ) => Promise<void>;
  confirmPacking: (id: string, payload: any) => Promise<void>;
  markReadyForDispatch: (id: string, warehouseId?: string) => Promise<void>;
  updateOrderStatus: (id: string, status: VendorOrder['status'], note?: string) => Promise<boolean>;
}

export const useVendorOrderStore = create<VendorOrderStore>((set, get) => ({
  orders: [],
  summaryCounts: EMPTY_SUMMARY,
  total: 0,
  page: 1,
  limit: 15,
  totalPages: 1,
  filters: { ...DEFAULT_FILTERS },
  isLoading: false,
  error: null,

  fetchOrders: async (override) => {
    const nextFilters = {
      ...get().filters,
      ...(override || {}),
    };
    set({ isLoading: true, error: null, filters: nextFilters });
    try {
      const feed = await vendorApi.getOrdersFeed(nextFilters);
      set({
        orders: Array.isArray(feed.data) ? feed.data : [],
        summaryCounts: feed.summaryCounts || EMPTY_SUMMARY,
        total: feed.total,
        page: feed.page,
        limit: feed.limit,
        totalPages: feed.totalPages,
        isLoading: false,
      });
    } catch (err: any) {
      set({ isLoading: false, error: err?.message || 'Failed to load orders.' });
    }
  },

  setFilters: async (patch) => {
    const resetPage =
      patch.page === undefined &&
      (patch.status !== undefined ||
        patch.search !== undefined ||
        patch.paymentStatus !== undefined ||
        patch.paymentMethod !== undefined ||
        patch.date !== undefined);
    await get().fetchOrders({
      ...patch,
      page: resetPage ? 1 : (patch.page ?? get().filters.page),
    });
  },

  resetFilters: async () => {
    await get().fetchOrders({ ...DEFAULT_FILTERS });
  },

  fetchOrderById: async (id) => {
    return vendorApi.getOrderById(id);
  },

  acceptOrder: async (id, note) => {
    await vendorApi.acceptOrder(id, note);
    await get().fetchOrders();
    return true;
  },

  rejectOrder: async (id, reason) => {
    await vendorApi.rejectOrder(id, reason);
    await get().fetchOrders();
    return true;
  },

  startPreparing: async (id, note) => {
    await vendorApi.startPreparingOrder(id, note);
    await get().fetchOrders();
    return true;
  },

  markReadyForPickup: async (id, payload) => {
    const res = await vendorApi.markReadyForPickup(id, payload);
    await get().fetchOrders();
    return res;
  },

  confirmPicking: async (id, payload) => {
    await vendorApi.confirmPicking(id, payload);
    await get().fetchOrders();
  },

  confirmPacking: async (id, payload) => {
    await vendorApi.confirmPacking(id, payload);
    await get().fetchOrders();
  },

  markReadyForDispatch: async (id, warehouseId) => {
    await vendorApi.markReadyForDispatch(id, warehouseId);
    await get().fetchOrders();
  },

  updateOrderStatus: async (id, status, note) => {
    await vendorApi.updateOrderStatus(id, status, note);
    await get().fetchOrders();
    return true;
  },
}));
