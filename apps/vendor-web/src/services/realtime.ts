import { io, Socket } from 'socket.io-client';
import { VENDOR_APP_CONFIG } from '../config';
import { useVendorOrderStore } from '../store/useVendorOrderStore';
import { useVendorInventoryStore } from '../store/useVendorInventoryStore';
import { useVendorNotificationStore } from '../store/useVendorNotificationStore';
import { useVendorSettlementStore } from '../store/useVendorSettlementStore';
import { toast } from '../store/useToastStore';

const SOCKET_ORIGIN = VENDOR_APP_CONFIG.apiBaseUrl.replace(/\/api\/v1\/?$/, '');
let socket: Socket | null = null;

export function initVendorRealtime() {
  const token = localStorage.getItem('buildora_vendor_token') || '';
  if (!token) return null;
  if (socket?.connected) return socket;

  if (socket) {
    socket.disconnect();
    socket = null;
  }

  socket = io(`${SOCKET_ORIGIN}/realtime`, {
    transports: ['websocket', 'polling'],
    auth: {
      token,
      tenantId: VENDOR_APP_CONFIG.defaultTenantId,
      portal: 'VENDOR',
    },
    reconnection: true,
    reconnectionDelay: 2000,
    reconnectionAttempts: Infinity,
  });

  const refreshAll = (event: string, payload?: any) => {
    if (payload?.tenantId && payload.tenantId !== VENDOR_APP_CONFIG.defaultTenantId) {
      return;
    }
    window.dispatchEvent(new CustomEvent('buildora:vendor:realtime', { detail: { event, payload } }));
  };

  let hasConnectedOnce = false;
  socket.on('connect', () => {
    if (hasConnectedOnce) {
      refreshAll('taxonomy.published', { tenantId: VENDOR_APP_CONFIG.defaultTenantId, reconnected: true });
    }
    hasConnectedOnce = true;
  });

  socket.on('vendor.application.approved', (payload) => {
    toast.success('Your vendor application was approved by Company Admin!');
    refreshAll('vendor.application.approved', payload);
  });

  socket.on('vendor.application.rejected', (payload) => {
    toast.error(payload?.reason || 'Vendor application status updated.');
    refreshAll('vendor.application.rejected', payload);
  });

  socket.on('vendor.document.reviewed', (payload) => {
    if (payload?.status === 'REJECTED') {
      toast.error(payload?.rejectionReason ? `KYC Document Rejected: ${payload.rejectionReason}` : 'A KYC document was rejected and requires re-upload.');
    } else if (payload?.status === 'VERIFIED') {
      toast.success('A KYC document has been verified by Company Admin.');
    }
    refreshAll('vendor.document.reviewed', payload);
  });

  socket.on('vendor.kyc.request_created', (payload) => {
    toast.info(`Additional KYC Document Requested: ${payload?.request?.documentName || 'Check Business Profile'}`);
    refreshAll('vendor.kyc.request_created', payload);
  });

  socket.on('vendor.document.uploaded', (payload) => {
    refreshAll('vendor.document.uploaded', payload);
  });

  socket.on('product.approved', (payload) => {
    toast.success(`Product approved: ${payload?.product?.name || ''}`);
    refreshAll('product.approved', payload);
  });

  socket.on('product.rejected', (payload) => {
    toast.error(`Product rejected: ${payload?.reason || ''}`);
    refreshAll('product.rejected', payload);
  });

  socket.on('product.suspended', (payload) => {
    refreshAll('product.suspended', payload);
  });

  socket.on('taxonomy.published', (payload) => {
    toast.info('Catalog categories updated by Company Admin.');
    refreshAll('taxonomy.published', payload);
  });

  for (const evt of [
    'navigation.updated',
    'category.updated',
    'childCategory.updated',
    'productType.updated',
    'filters.updated',
    'newLaunches.updated',
  ]) {
    socket.on(evt, (payload) => {
      refreshAll('taxonomy.published', payload);
    });
  }

  socket.on('product.updated', (payload) => {
    if (payload?.taxonomyUpdated) {
      refreshAll('taxonomy.published', payload);
    } else {
      refreshAll('product.updated', payload);
    }
  });

  socket.on('inventory.updated', (payload) => {
    void useVendorInventoryStore.getState().fetchInventory();
    refreshAll('inventory.updated', payload);
  });

  const seenEventTimestamps = new Map<string, number>();
  const isDuplicateEvent = (key: string, ttlMs = 3000) => {
    const now = Date.now();
    const prev = seenEventTimestamps.get(key);
    if (prev && now - prev < ttlMs) return true;
    seenEventTimestamps.set(key, now);
    if (seenEventTimestamps.size > 100) {
      for (const [k, ts] of seenEventTimestamps.entries()) {
        if (now - ts > ttlMs * 4) seenEventTimestamps.delete(k);
      }
    }
    return false;
  };

  socket.on('order.created', (payload) => {
    const key = `created:${payload?.order?.id || payload?.order?.orderNumber || ''}`;
    if (isDuplicateEvent(key)) return;
    void useVendorOrderStore.getState().fetchOrders();
    toast.success(`New order received #${payload?.order?.orderNumber || ''}`);
    refreshAll('order.created', payload);
  });

  socket.on('order.status.updated', (payload) => {
    const key = `status:${payload?.orderId || payload?.orderNumber || ''}:${payload?.status || ''}`;
    if (isDuplicateEvent(key, 1200)) return;
    void useVendorOrderStore.getState().fetchOrders();
    refreshAll('order.status.updated', payload);
  });

  socket.on('order.ready_for_pickup', (payload) => {
    const key = `rfp:${payload?.orderId || payload?.orderNumber || ''}`;
    if (isDuplicateEvent(key, 1500)) return;
    void useVendorOrderStore.getState().fetchOrders();
    refreshAll('order.ready_for_pickup', payload);
  });

  socket.on('delivery.partner.assigned', (payload) => {
    const key = `dp:${payload?.vendorOrderId || payload?.orderNumber || ''}:${payload?.assignment?.partnerId || ''}`;
    if (isDuplicateEvent(key, 1500)) return;
    void useVendorOrderStore.getState().fetchOrders();
    toast.info(`Delivery partner assigned for #${payload?.orderNumber || ''}`);
    refreshAll('delivery.partner.assigned', payload);
  });

  socket.on('payment.status.updated', (payload) => {
    const key = `pay:${payload?.orderNumber || ''}:${payload?.paymentStatus || ''}`;
    if (isDuplicateEvent(key, 1500)) return;
    void useVendorOrderStore.getState().fetchOrders();
    refreshAll('payment.status.updated', payload);
  });

  socket.on('settlement.status.updated', (payload) => {
    void useVendorSettlementStore.getState().fetchSettlements();
    refreshAll('settlement.status.updated', payload);
  });

  for (const extraEvt of ['settings.updated', 'serviceability.updated', 'pricing.updated', 'content.published', 'filters.updated']) {
    socket.on(extraEvt, (payload) => refreshAll(extraEvt, payload));
  }

  for (const bannerEvt of ['banner.approved', 'banner.rejected', 'banner.changes_requested']) {
    socket.on(bannerEvt, (payload) => {
      window.dispatchEvent(new CustomEvent('buildora:vendor-banner-updated', { detail: payload }));
      refreshAll(bannerEvt, payload);
    });
  }

  socket.on('support.ticket.updated', (payload) => {
    refreshAll('support.ticket.updated', payload);
  });

  socket.on('notification.created', (payload) => {
    void useVendorNotificationStore.getState().fetchNotifications();
    refreshAll('notification.created', payload);
  });

  return socket;
}

export function disconnectVendorRealtime() {
  if (socket) {
    socket.disconnect();
    socket = null;
  }
}
