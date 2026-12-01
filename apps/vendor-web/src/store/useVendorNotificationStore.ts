import { create } from 'zustand';
import { VendorNotification } from '@buildora/types';
import { vendorApi } from '../services/vendorApi';

export interface NotificationFilterParams {
  type?: string;
  readStatus?: 'ALL' | 'UNREAD' | 'READ';
}

interface VendorNotificationState {
  notifications: VendorNotification[];
  unreadCount: number;
  readCount: number;
  totalCount: number;
  isLoading: boolean;
  error: string | null;
  busyAction: string | null;
  activeFilters: NotificationFilterParams;

  fetchNotifications: (opts?: NotificationFilterParams & { silent?: boolean }) => Promise<void>;
  markAsRead: (id: string) => Promise<void>;
  markAllAsRead: () => Promise<number>;
  clearNotification: (id: string) => Promise<void>;
  clearReadNotifications: () => Promise<number>;
  clearAllNotifications: () => Promise<number>;
}

const isItemRead = (n: VendorNotification) => Boolean(n.isRead ?? n.read);

export const useVendorNotificationStore = create<VendorNotificationState>((set, get) => ({
  notifications: [],
  unreadCount: 0,
  readCount: 0,
  totalCount: 0,
  isLoading: false,
  error: null,
  busyAction: null,
  activeFilters: { type: 'ALL', readStatus: 'ALL' },

  fetchNotifications: async (opts) => {
    const prevFilters = get().activeFilters;
    const nextFilters: NotificationFilterParams = {
      type: opts?.type ?? prevFilters.type ?? 'ALL',
      readStatus: opts?.readStatus ?? prevFilters.readStatus ?? 'ALL',
    };
    if (!opts?.silent) {
      set({ isLoading: true, error: null, activeFilters: nextFilters });
    } else {
      set({ activeFilters: nextFilters });
    }
    try {
      const feed = await vendorApi.getNotificationFeed(nextFilters);
      set({
        notifications: feed.data,
        unreadCount: feed.unreadCount,
        readCount: feed.readCount,
        totalCount: feed.totalCount,
        isLoading: false,
        error: null,
      });
    } catch (err: any) {
      set({
        isLoading: false,
        error: err?.message || 'Unable to load notifications.',
      });
    }
  },

  markAsRead: async (id: string) => {
    set({ busyAction: id });
    try {
      const res = await vendorApi.markNotificationAsRead(id);
      const nowIso = new Date().toISOString();
      set((state) => {
        const readStatusFilter = state.activeFilters.readStatus || 'ALL';
        const updated = state.notifications
          .map((n) => (n.id === id ? { ...n, read: true, isRead: true, readAt: n.readAt || nowIso } : n))
          .filter((n) => (readStatusFilter === 'UNREAD' ? !isItemRead(n) : true));
        return {
          notifications: updated,
          unreadCount:
            typeof res?.unreadCount === 'number'
              ? res.unreadCount
              : updated.filter((n) => !isItemRead(n)).length,
          readCount:
            typeof res?.readCount === 'number'
              ? res.readCount
              : updated.filter((n) => isItemRead(n)).length,
          totalCount:
            typeof res?.totalCount === 'number' ? res.totalCount : updated.length,
          busyAction: null,
        };
      });
    } catch (err) {
      set({ busyAction: null });
      throw err;
    }
  },

  markAllAsRead: async () => {
    set({ busyAction: 'mark-all' });
    try {
      const res = await vendorApi.markAllNotificationsAsRead();
      const nowIso = new Date().toISOString();
      set((state) => {
        const readStatusFilter = state.activeFilters.readStatus || 'ALL';
        const updated =
          readStatusFilter === 'UNREAD'
            ? []
            : state.notifications.map((n) => ({
                ...n,
                read: true,
                isRead: true,
                readAt: n.readAt || nowIso,
              }));
        return {
          notifications: updated,
          unreadCount: 0,
          readCount:
            typeof res?.readCount === 'number' ? res.readCount : state.totalCount,
          totalCount:
            typeof res?.totalCount === 'number' ? res.totalCount : state.totalCount,
          busyAction: null,
        };
      });
      await get().fetchNotifications({ silent: true });
      return Number(res?.updatedCount ?? 0);
    } catch (err) {
      set({ busyAction: null });
      throw err;
    }
  },

  clearNotification: async (id: string) => {
    set({ busyAction: id });
    try {
      const res = await vendorApi.clearNotification(id);
      set((state) => {
        const remaining = state.notifications.filter((n) => n.id !== id);
        return {
          notifications: remaining,
          unreadCount:
            typeof res?.unreadCount === 'number'
              ? res.unreadCount
              : remaining.filter((n) => !isItemRead(n)).length,
          readCount:
            typeof res?.readCount === 'number'
              ? res.readCount
              : remaining.filter((n) => isItemRead(n)).length,
          totalCount:
            typeof res?.totalCount === 'number' ? res.totalCount : remaining.length,
          busyAction: null,
        };
      });
    } catch (err) {
      set({ busyAction: null });
      throw err;
    }
  },

  clearReadNotifications: async () => {
    set({ busyAction: 'clear-read' });
    try {
      const res = await vendorApi.clearReadNotifications();
      set((state) => {
        const remaining = state.notifications.filter((n) => !isItemRead(n));
        return {
          notifications: remaining,
          unreadCount:
            typeof res?.unreadCount === 'number'
              ? res.unreadCount
              : remaining.filter((n) => !isItemRead(n)).length,
          readCount: typeof res?.readCount === 'number' ? res.readCount : 0,
          totalCount:
            typeof res?.totalCount === 'number' ? res.totalCount : remaining.length,
          busyAction: null,
        };
      });
      await get().fetchNotifications({ silent: true });
      return Number(res?.clearedCount ?? 0);
    } catch (err) {
      set({ busyAction: null });
      throw err;
    }
  },

  clearAllNotifications: async () => {
    set({ busyAction: 'clear-all' });
    try {
      const res = await vendorApi.clearAllNotifications();
      set({
        notifications: [],
        unreadCount: 0,
        readCount: 0,
        totalCount: 0,
        busyAction: null,
      });
      await get().fetchNotifications({ silent: true });
      return Number(res?.clearedCount ?? 0);
    } catch (err) {
      set({ busyAction: null });
      throw err;
    }
  },
}));
