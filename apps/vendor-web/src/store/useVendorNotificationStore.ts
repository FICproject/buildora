import { create } from 'zustand';
import { VendorNotification } from '@buildora/types';
import { vendorApi } from '../services/vendorApi';

export interface NotificationFilterParams {
  type?: string;
  readStatus?: 'ALL' | 'UNREAD' | 'READ';
  search?: string;
  sortDir?: 'asc' | 'desc';
  page?: number;
  limit?: number;
}

interface VendorNotificationState {
  notifications: VendorNotification[];
  headerNotifications: VendorNotification[];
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
let activeFetchSeq = 0;

export const useVendorNotificationStore = create<VendorNotificationState>((set, get) => ({
  notifications: [],
  headerNotifications: [],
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
      search: opts?.search !== undefined ? opts.search : prevFilters.search,
      sortDir: opts?.sortDir ?? prevFilters.sortDir,
      page: opts?.page,
      limit: opts?.limit,
    };
    const seq = ++activeFetchSeq;
    if (!opts?.silent) {
      set({ isLoading: true, error: null, activeFilters: nextFilters });
    } else {
      set({ activeFilters: nextFilters });
    }
    try {
      const feed = await vendorApi.getNotificationFeed(nextFilters);
      if (seq !== activeFetchSeq) return;
      const isUnfiltered =
        (!nextFilters.type || nextFilters.type === 'ALL') &&
        (!nextFilters.readStatus || nextFilters.readStatus === 'ALL') &&
        !nextFilters.search;
      set((state) => ({
        notifications: feed.data,
        headerNotifications: isUnfiltered ? feed.data : state.headerNotifications,
        unreadCount: feed.unreadCount,
        readCount: feed.readCount,
        totalCount: feed.totalCount,
        isLoading: false,
        error: null,
      }));
    } catch (err: any) {
      if (seq !== activeFetchSeq) return;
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
        const updatedHeader = state.headerNotifications.map((n) => ({
          ...n,
          read: true,
          isRead: true,
          readAt: n.readAt || nowIso,
        }));
        return {
          notifications: updated,
          headerNotifications: updatedHeader,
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
        const updatedHeader = state.headerNotifications.map((n) => ({
          ...n,
          read: true,
          isRead: true,
          readAt: n.readAt || nowIso,
        }));
        return {
          notifications: updated,
          headerNotifications: updatedHeader,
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
      if (res && res.success === false) {
        throw new Error(res.message || 'Failed to clear notification.');
      }
      set((state) => {
        const removed = state.notifications.find((n) => n.id === id);
        const wasRead = removed ? isItemRead(removed) : true;
        const remaining = state.notifications.filter((n) => n.id !== id);
        const remainingHeader = state.headerNotifications.filter((n) => n.id !== id);
        const fallbackUnread =
          removed && !wasRead ? Math.max(0, state.unreadCount - 1) : state.unreadCount;
        const fallbackRead =
          removed && wasRead ? Math.max(0, state.readCount - 1) : state.readCount;
        const fallbackTotal = removed ? Math.max(0, state.totalCount - 1) : state.totalCount;
        return {
          notifications: remaining,
          headerNotifications: remainingHeader,
          unreadCount: typeof res?.unreadCount === 'number' ? res.unreadCount : fallbackUnread,
          readCount: typeof res?.readCount === 'number' ? res.readCount : fallbackRead,
          totalCount: typeof res?.totalCount === 'number' ? res.totalCount : fallbackTotal,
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
      if (res && res.success === false) {
        throw new Error(res.message || 'Failed to clear read notifications.');
      }
      set((state) => {
        const remaining = state.notifications.filter((n) => !isItemRead(n));
        const remainingHeader = state.headerNotifications.filter((n) => !isItemRead(n));
        return {
          notifications: remaining,
          headerNotifications: remainingHeader,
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
      if (res && res.success === false) {
        throw new Error(res.message || 'Failed to clear all notifications.');
      }
      set({
        notifications: [],
        headerNotifications: [],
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
