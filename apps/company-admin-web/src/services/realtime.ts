import { io, Socket } from 'socket.io-client';
import { ADMIN_APP_CONFIG } from '../config';
import { useAdminAuthStore } from '../store/useAdminAuthStore';
import { isAdminTokenExpired, refreshAdminSession } from './adminApi';

const SOCKET_ORIGIN = ADMIN_APP_CONFIG.apiBaseUrl.replace(/\/api\/v1\/?$/, '');
let socket: Socket | null = null;
let authRefreshAttempted = false;

export function initAdminRealtime(): Socket | null {
  const store = useAdminAuthStore.getState();
  const token = store.accessToken || '';
  if (!token) return null;

  if (isAdminTokenExpired(token, 5)) {
    if (!authRefreshAttempted && store.refreshToken) {
      authRefreshAttempted = true;
      void refreshAdminSession().finally(() => {
        authRefreshAttempted = false;
      });
    } else if (!store.refreshToken) {
      store.clearSession();
    }
    return null;
  }

  if (socket?.connected) return socket;

  if (socket) {
    socket.disconnect();
    socket = null;
  }

  socket = io(`${SOCKET_ORIGIN}/realtime`, {
    transports: ['polling', 'websocket'],
    auth: {
      token,
      tenantId: store.tenant?.id || ADMIN_APP_CONFIG.defaultTenantId,
      portal: 'COMPANY_ADMIN',
    },
    reconnection: true,
    reconnectionDelay: 2000,
    reconnectionDelayMax: 15000,
    reconnectionAttempts: 5,
  });

  socket.on('realtime:error', (err: any) => {
    const msg = String(err?.message || '').toLowerCase();
    disconnectAdminRealtime();
    if (msg.includes('token') || msg.includes('expired') || msg.includes('unauthorized')) {
      if (!authRefreshAttempted && useAdminAuthStore.getState().refreshToken) {
        authRefreshAttempted = true;
        void refreshAdminSession().finally(() => {
          authRefreshAttempted = false;
        });
      } else {
        useAdminAuthStore.getState().clearSession();
      }
    }
  });

  socket.on('connect_error', () => {
    if (!useAdminAuthStore.getState().accessToken) {
      disconnectAdminRealtime();
    }
  });

  const emitAdminEvent = (event: string, payload?: any) => {
    window.dispatchEvent(new CustomEvent('buildora:admin:realtime', { detail: { event, payload } }));
  };

  for (const evt of [
    'vendor.application.submitted',
    'vendor.application.approved',
    'vendor.application.rejected',
    'vendor.document.uploaded',
    'vendor.document.reviewed',
    'vendor.kyc.request_created',
    'product.submitted',
    'product.approved',
    'product.rejected',
    'product.updated',
    'product.suspended',
    'inventory.updated',
    'taxonomy.draft_saved',
    'taxonomy.published',
    'content.published',
    'pricing.updated',
    'settings.updated',
    'serviceability.updated',
    'filters.updated',
    'order.created',
    'order.status.updated',
    'payment.status.updated',
    'settlement.status.updated',
    'support.ticket.created',
    'support.ticket.updated',
    'support.alerts.updated',
    'notification.created',
    'notification.updated',
    'customer.registered',
    'customer.updated',
    'customer.status.updated',
    'customer.deleted',
  ]) {
    socket.on(evt, (payload) => emitAdminEvent(evt, payload));
  }

  return socket;
}

export function disconnectAdminRealtime() {
  if (socket) {
    socket.disconnect();
    socket = null;
  }
}
