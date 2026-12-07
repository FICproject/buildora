import { io, Socket } from 'socket.io-client';
import type { QueryClient } from '@tanstack/react-query';
import { useOrderStore } from '../store/useOrderStore';
import { useNotificationStore } from '../store/useNotificationStore';
import { useStoreConfigStore } from '../store/useStoreConfigStore';
import { useSupportStore } from '../store/useSupportStore';

const API_BASE_URL = import.meta.env.VITE_API_URL || 'http://localhost:3000/api/v1';
const SOCKET_ORIGIN = API_BASE_URL.replace(/\/api\/v1\/?$/, '');
const DEFAULT_TENANT_ID = import.meta.env.VITE_DEFAULT_TENANT_ID || 'tenant-buildora-blr';

let socket: Socket | null = null;
let lastRealtimeToken: string | null = null;

function getCustomerToken(): string {
  try {
    const raw = localStorage.getItem('buildora-auth-storage');
    if (raw) {
      const parsed = JSON.parse(raw);
      return parsed.state?.token || '';
    }
  } catch {
    // Ignore parse errors
  }
  return '';
}

export function initCustomerRealtime(queryClient?: QueryClient) {
  const token = getCustomerToken();
  if (socket?.connected && lastRealtimeToken === token) return socket;
  if (socket) {
    socket.disconnect();
    socket = null;
  }
  lastRealtimeToken = token;

  socket = io(`${SOCKET_ORIGIN}/realtime`, {
    transports: ['websocket', 'polling'],
    auth: {
      token,
      tenantId: DEFAULT_TENANT_ID,
      portal: 'CUSTOMER',
    },
    reconnection: true,
    reconnectionDelay: 2000,
    reconnectionAttempts: Infinity,
  });

  const refreshCatalog = (payload?: any) => {
    if (payload?.tenantId && payload.tenantId !== DEFAULT_TENANT_ID) {
      return;
    }
    queryClient?.invalidateQueries({ queryKey: ['taxonomy'] });
    queryClient?.invalidateQueries({ queryKey: ['categories'] });
    queryClient?.invalidateQueries({ queryKey: ['products'] });
    queryClient?.invalidateQueries({ queryKey: ['product'] });
    window.dispatchEvent(new CustomEvent('buildora:realtime:catalog', { detail: payload }));
  };

  const refreshConfig = (payload?: any) => {
    if (payload?.tenantId && payload.tenantId !== DEFAULT_TENANT_ID) {
      return;
    }
    void useStoreConfigStore.getState().loadConfig(true);
    queryClient?.invalidateQueries({ queryKey: ['store-config'] });
    queryClient?.invalidateQueries({ queryKey: ['deals'] });
    queryClient?.invalidateQueries({ queryKey: ['filters'] });
    queryClient?.invalidateQueries({ queryKey: ['content'] });
    queryClient?.invalidateQueries({ queryKey: ['brands'] });
    window.dispatchEvent(new CustomEvent('buildora:realtime:config', { detail: payload }));
  };

  let hasConnectedOnce = false;
  socket.on('connect', () => {
    if (hasConnectedOnce) {
      refreshCatalog({ tenantId: DEFAULT_TENANT_ID, reconnected: true });
      refreshConfig({ tenantId: DEFAULT_TENANT_ID, reconnected: true });
    }
    hasConnectedOnce = true;
  });

  socket.on('taxonomy.published', (payload) => {
    refreshCatalog(payload);
    refreshConfig(payload);
  });
  for (const evt of [
    'navigation.updated',
    'category.updated',
    'childCategory.updated',
    'productType.updated',
    'newLaunches.updated',
  ]) {
    socket.on(evt, (payload) => {
      refreshCatalog(payload);
      refreshConfig(payload);
    });
  }
  socket.on('product.approved', refreshCatalog);
  socket.on('product.updated', refreshCatalog);
  socket.on('product.suspended', refreshCatalog);
  socket.on('inventory.updated', refreshCatalog);
  socket.on('content.published', refreshConfig);
  socket.on('pricing.updated', (payload) => {
    refreshCatalog(payload);
    refreshConfig(payload);
  });
  socket.on('settings.updated', refreshConfig);
  socket.on('serviceability.updated', refreshConfig);
  socket.on('filters.updated', (payload) => {
    refreshCatalog(payload);
    refreshConfig(payload);
  });

  socket.on('order.created', (payload) => {
    void useOrderStore.getState().syncWithBackend();
    window.dispatchEvent(new CustomEvent('buildora:realtime:order', { detail: payload }));
  });

  socket.on('order.status.updated', (payload) => {
    if (payload?.orderNumber && payload?.status) {
      useOrderStore.getState().updateOrderStatus(payload.orderNumber, payload.status);
    }
    void useOrderStore.getState().syncWithBackend();
    window.dispatchEvent(new CustomEvent('buildora:realtime:order', { detail: payload }));
  });

  socket.on('payment.status.updated', (payload) => {
    void useOrderStore.getState().syncWithBackend();
    window.dispatchEvent(new CustomEvent('buildora:realtime:payment', { detail: payload }));
  });

  socket.on('support.ticket.updated', (payload) => {
    void useSupportStore.getState().syncTickets();
    window.dispatchEvent(new CustomEvent('buildora:realtime:support', { detail: payload }));
  });

  socket.on('notification.created', (payload) => {
    const n = payload?.notification;
    if (n) {
      useNotificationStore.getState().addNotification({
        id: n.id,
        title: n.title,
        message: n.message,
        read: Boolean(n.isRead ?? n.read),
        time: n.createdAt
          ? new Date(n.createdAt).toLocaleString('en-IN', {
              day: '2-digit',
              month: 'short',
              hour: '2-digit',
              minute: '2-digit',
            })
          : 'Just now',
        type: n.type === 'PAYMENT' ? 'WALLET' : n.type === 'ORDER' ? 'DISPATCH' : 'ANNOUNCEMENT',
        link: n.actionUrl || '/account/notifications',
        isGuestVisible: false,
      });
      void useNotificationStore.getState().syncNotifications();
      if (n.type === 'SUPPORT') {
        void useSupportStore.getState().syncTickets();
        window.dispatchEvent(new CustomEvent('buildora:realtime:support', { detail: payload }));
      }
    }
  });

  socket.on('notification.updated', () => {
    void useNotificationStore.getState().syncNotifications();
  });

  return socket;
}

export function disconnectCustomerRealtime() {
  if (socket) {
    socket.disconnect();
    socket = null;
  }
}
