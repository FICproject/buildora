import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { api } from '../services/api';

export interface NotificationItem {
  id: string;
  title: string;
  message: string;
  time: string;
  read: boolean;
  type: 'DISPATCH' | 'WALLET' | 'OFFER' | 'ANNOUNCEMENT';
  link?: string;
  isGuestVisible?: boolean;
}

interface NotificationStoreState {
  notifications: NotificationItem[];
  syncNotifications: () => Promise<void>;
  unreadCount: (isAuthenticated: boolean) => number;
  getVisibleNotifications: (isAuthenticated: boolean) => NotificationItem[];
  markAsRead: (id: string, isAuthenticated?: boolean) => Promise<void>;
  markAllAsRead: (isAuthenticated: boolean) => Promise<void>;
  clearAll: (isAuthenticated?: boolean) => Promise<void>;
  resetSessionNotifications: () => void;
  addNotification: (
    notification: Omit<NotificationItem, 'id' | 'time' | 'read'> & {
      id?: string;
      time?: string;
      read?: boolean;
    }
  ) => void;
}

function mapBackendNotification(n: any): NotificationItem {
  const rawType = String(n?.type || '').toUpperCase();
  const mappedType: NotificationItem['type'] =
    rawType === 'PAYMENT' || rawType === 'WALLET'
      ? 'WALLET'
      : rawType === 'DEAL' || rawType === 'OFFER'
        ? 'OFFER'
        : rawType === 'ORDER' || rawType === 'DISPATCH' || rawType === 'DELIVERY'
          ? 'DISPATCH'
          : 'ANNOUNCEMENT';
  const rawTime = n?.createdAt
    ? new Date(n.createdAt).toLocaleString('en-IN', {
        day: '2-digit',
        month: 'short',
        hour: '2-digit',
        minute: '2-digit',
      })
    : 'Just now';
  return {
    id: String(n.id),
    title: String(n.title || ''),
    message: String(n.message || ''),
    time: rawTime,
    read: Boolean(n.isRead ?? n.read),
    type: mappedType,
    link: n.actionUrl || '/account/notifications',
    isGuestVisible: false,
  };
}

export const useNotificationStore = create<NotificationStoreState>()(
  persist(
    (set, get) => ({
      notifications: [],

      syncNotifications: async () => {
        const res: any = await api.getNotifications();
        if (res && Array.isArray(res.items) && (res.meta !== undefined || res.total !== undefined || res.items.length > 0)) {
          const mapped: NotificationItem[] = res.items.map(mapBackendNotification);
          set({ notifications: mapped });
        }
      },

      unreadCount: (isAuthenticated: boolean) => {
        const visible = get().getVisibleNotifications(isAuthenticated);
        return visible.filter((n) => !n.read).length;
      },

      getVisibleNotifications: (isAuthenticated: boolean) => {
        const all = get().notifications;
        if (isAuthenticated) {
          return all;
        }
        return all.filter((n) => n.isGuestVisible);
      },

      markAsRead: async (id: string, isAuthenticated = true) => {
        const target = get().notifications.find((n) => n.id === id);
        if (!target || target.read) return;

        set((state) => ({
          notifications: state.notifications.map((n) =>
            n.id === id ? { ...n, read: true } : n
          )
        }));

        if (isAuthenticated && !id.startsWith('notif-')) {
          const res = await api.markNotificationRead(id);
          if (res && res.success === false && !res.id) {
            await get().syncNotifications();
          }
        }
      },

      markAllAsRead: async (isAuthenticated: boolean) => {
        set((state) => ({
          notifications: state.notifications.map((n) => {
            if (isAuthenticated || n.isGuestVisible) {
              return { ...n, read: true };
            }
            return n;
          })
        }));

        if (isAuthenticated) {
          await api.markAllNotificationsRead();
        }
      },

      clearAll: async (isAuthenticated = true) => {
        set({ notifications: [] });
        if (isAuthenticated) {
          await api.clearAllNotifications();
        }
      },

      resetSessionNotifications: () => {
        set((state) => ({
          notifications: state.notifications.filter((n) => n.isGuestVisible),
        }));
      },

      addNotification: (item) => {
        const id = item.id || 'notif-' + Date.now();
        const time = item.time || 'Just now';
        const read = Boolean(item.read);
        set((state) => {
          if (state.notifications.some((n) => n.id === id)) {
            return {
              notifications: state.notifications.map((n) =>
                n.id === id ? { ...n, ...item, id, time, read } : n
              ),
            };
          }
          return {
            notifications: [{ ...item, id, time, read }, ...state.notifications],
          };
        });
      }
    }),
    {
      name: 'buildora-notifications-storage'
    }
  )
);
