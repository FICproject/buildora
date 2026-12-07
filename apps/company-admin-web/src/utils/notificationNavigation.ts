import { adminApi } from '../services/adminApi';

export interface AdminNotificationLike {
  id: string;
  type?: string;
  title?: string;
  message?: string;
  link?: string;
  actionUrl?: string;
  entityType?: string;
  entityId?: string;
  referenceId?: string;
  metadata?: Record<string, any>;
  isRead?: boolean;
}

export interface AdminNotificationResolution {
  kind: 'NAVIGATE' | 'UNAVAILABLE' | 'UNAUTHORIZED';
  path?: string;
  message?: string;
  entityCheck?: {
    type: 'VENDOR' | 'ORDER' | 'WAREHOUSE' | 'TICKET';
    id: string;
  };
}

const VALID_ADMIN_PATHS = new Set([
  '/vendors',
  '/product-approvals',
  '/products',
  '/products/pending',
  '/products/approved',
  '/products/rejected',
  '/inventory',
  '/warehouses',
  '/logs',
  '/orders',
  '/pricing',
  '/customers',
  '/delivery',
  '/finance',
  '/content',
  '/team',
  '/reports',
  '/support',
  '/support/tickets',
  '/settings',
]);

function getPermissionForPath(basePath: string): string {
  if (basePath.startsWith('/vendors')) return 'vendors:read';
  if (basePath.startsWith('/product-approvals') || basePath.startsWith('/products') || basePath.startsWith('/inventory')) {
    return 'products:read';
  }
  if (basePath.startsWith('/warehouses')) return 'warehouses:read';
  if (basePath.startsWith('/orders')) return 'orders:read';
  if (basePath.startsWith('/finance')) return 'finance:read';
  if (basePath.startsWith('/pricing')) return 'pricing:read';
  if (basePath.startsWith('/customers')) return 'customers:read';
  if (basePath.startsWith('/delivery')) return 'delivery:read';
  if (basePath.startsWith('/reports')) return 'reports:read';
  if (basePath.startsWith('/team')) return 'team:read';
  if (basePath.startsWith('/settings')) return 'settings:read';
  return 'dashboard:read';
}

export function resolveAdminNotificationDestination(
  alert: AdminNotificationLike,
  hasPermission: (perm: string) => boolean
): AdminNotificationResolution {
  const rawLink = (alert.link || alert.actionUrl || '').trim();
  const basePath = rawLink.split('?')[0].replace(/\/+$/, '') || '';
  const type = String(alert.type || '').toUpperCase();
  const entityType = String(alert.entityType || '').toUpperCase();
  const text = `${alert.title || ''} ${alert.message || ''}`.toLowerCase();
  const entityId =
    alert.entityId ||
    alert.referenceId ||
    alert.metadata?.entityId ||
    alert.metadata?.vendorId ||
    alert.metadata?.orderId ||
    alert.metadata?.orderNumber ||
    alert.metadata?.ticketId ||
    alert.metadata?.warehouseId;

  let targetPath = '';
  let entityCheck: AdminNotificationResolution['entityCheck'];

  // 1. Honor valid explicit link (excluding dashboard '/' or '/overview' or '/notifications')
  if (
    basePath &&
    basePath !== '/' &&
    basePath !== '/overview' &&
    basePath !== '/notifications'
  ) {
    if (/^\/warehouses\/([^/]+)$/i.test(basePath)) {
      const wid = decodeURIComponent(basePath.split('/')[2]);
      targetPath = rawLink;
      entityCheck = { type: 'WAREHOUSE', id: wid };
    } else if (/^\/support\/tickets\/([^/]+)$/i.test(basePath)) {
      const tid = decodeURIComponent(basePath.split('/')[3]);
      targetPath = rawLink;
      entityCheck = { type: 'TICKET', id: tid };
    } else if (VALID_ADMIN_PATHS.has(basePath)) {
      targetPath = rawLink;
      if (basePath === '/vendors') {
        const q = rawLink.includes('?') ? new URLSearchParams(rawLink.split('?')[1]) : null;
        const vid = q?.get('vendorId') || alert.metadata?.vendorId;
        if (vid) entityCheck = { type: 'VENDOR', id: vid };
      }
    }
  }

  // 2. Resolve by explicit notification type / entityType first, then semantic text
  if (!targetPath) {
    if (type === 'VENDOR' || type === 'VENDOR_ONBOARDING' || entityType === 'VENDOR') {
      const vid = alert.metadata?.vendorId || (entityType === 'VENDOR' ? entityId : undefined);
      targetPath = vid ? `/vendors?vendorId=${encodeURIComponent(String(vid))}` : '/vendors';
      if (vid) entityCheck = { type: 'VENDOR', id: String(vid) };
    } else if (type === 'PRODUCT_APPROVAL') {
      targetPath = '/product-approvals';
    } else if (type === 'PRODUCT' || entityType === 'PRODUCT') {
      targetPath = text.includes('approval') || text.includes('pending') ? '/product-approvals' : '/products';
    } else if (type === 'ORDER' || entityType === 'ORDER') {
      const oid = alert.metadata?.orderNumber || alert.metadata?.orderId || (entityType === 'ORDER' ? entityId : undefined);
      targetPath = oid ? `/orders?order=${encodeURIComponent(String(oid))}` : '/orders';
      if (oid) entityCheck = { type: 'ORDER', id: String(oid) };
    } else if (
      type === 'FINANCE' ||
      type === 'SETTLEMENT' ||
      type === 'PAYMENT' ||
      entityType === 'SETTLEMENT'
    ) {
      targetPath = '/finance';
    } else if (type === 'INVENTORY' || type === 'STOCK') {
      targetPath = '/inventory';
    } else if (type === 'WAREHOUSE' || entityType === 'WAREHOUSE') {
      const wid = alert.metadata?.warehouseId || (entityType === 'WAREHOUSE' ? entityId : undefined);
      targetPath = wid ? `/warehouses/${encodeURIComponent(String(wid))}` : '/warehouses';
      if (wid) entityCheck = { type: 'WAREHOUSE', id: String(wid) };
    } else if (type === 'SUPPORT' || entityType === 'SUPPORT') {
      const tid = alert.metadata?.ticketId || (entityType === 'SUPPORT' ? entityId : undefined);
      targetPath = tid ? `/support/tickets/${encodeURIComponent(String(tid))}` : '/support/tickets';
      if (tid) entityCheck = { type: 'TICKET', id: String(tid) };
    } else if (text.includes('settlement') || text.includes('payout') || text.includes('finance')) {
      targetPath = '/finance';
    } else if (text.includes('product approval') || text.includes('pending catalog') || text.includes('pending approval')) {
      targetPath = '/product-approvals';
    } else if (text.includes('vendor application') || text.includes('kyc') || text.includes('vendor ')) {
      const vid = alert.metadata?.vendorId;
      targetPath = vid ? `/vendors?vendorId=${encodeURIComponent(String(vid))}` : '/vendors';
      if (vid) entityCheck = { type: 'VENDOR', id: String(vid) };
    } else if (text.includes('order')) {
      const oid = alert.metadata?.orderNumber || alert.metadata?.orderId;
      targetPath = oid ? `/orders?order=${encodeURIComponent(String(oid))}` : '/orders';
      if (oid) entityCheck = { type: 'ORDER', id: String(oid) };
    } else if (text.includes('stock') || text.includes('inventory')) {
      targetPath = '/inventory';
    } else if (text.includes('warehouse')) {
      const wid = alert.metadata?.warehouseId;
      targetPath = wid ? `/warehouses/${encodeURIComponent(String(wid))}` : '/warehouses';
      if (wid) entityCheck = { type: 'WAREHOUSE', id: String(wid) };
    } else if (text.includes('ticket') || text.includes('support')) {
      const tid = alert.metadata?.ticketId;
      targetPath = tid ? `/support/tickets/${encodeURIComponent(String(tid))}` : '/support/tickets';
      if (tid) entityCheck = { type: 'TICKET', id: String(tid) };
    } else if (text.includes('product')) {
      targetPath = '/products';
    }
  }

  if (!targetPath) {
    return {
      kind: 'UNAVAILABLE',
      message: 'Details for this notification are no longer available.',
    };
  }

  const requiredPerm = getPermissionForPath(targetPath.split('?')[0]);
  if (!hasPermission(requiredPerm)) {
    return {
      kind: 'UNAUTHORIZED',
      message: 'You do not have permission to view these details.',
    };
  }

  return {
    kind: 'NAVIGATE',
    path: targetPath,
    entityCheck,
  };
}

export async function navigateFromAdminNotification(params: {
  alert: AdminNotificationLike;
  navigate: (to: string) => void;
  hasPermission: (perm: string) => boolean;
  onMarkedRead?: (id: string, response?: any) => void;
  onError?: (title: string, message: string) => void;
}): Promise<void> {
  const { alert, navigate, hasPermission, onMarkedRead, onError } = params;

  if (!alert.isRead && alert.id) {
    try {
      const res: any = await adminApi.markAlertRead(alert.id);
      onMarkedRead?.(alert.id, res);
      if (typeof window !== 'undefined') {
        window.dispatchEvent(
          new CustomEvent('buildora:admin:alerts-updated', {
            detail: {
              alertId: alert.id,
              isRead: Boolean(res?.isRead ?? res?.alert?.isRead ?? true),
              unreadCount: typeof res?.unreadCount === 'number' ? res.unreadCount : undefined,
            },
          })
        );
      }
    } catch (err: any) {
      onError?.('Unable to mark alert as read', err?.message || 'Please try again.');
    }
  }

  const resolved = resolveAdminNotificationDestination(alert, hasPermission);
  if (resolved.kind === 'UNAUTHORIZED') {
    onError?.('Access Restricted', resolved.message || 'You are not authorized to view this resource.');
    return;
  }
  if (resolved.kind !== 'NAVIGATE' || !resolved.path) {
    onError?.('Notification Unavailable', resolved.message || 'Referenced details could not be found.');
    return;
  }

  if (resolved.entityCheck) {
    try {
      if (resolved.entityCheck.type === 'VENDOR') {
        const res: any = await adminApi.getVendors();
        const vendors = Array.isArray(res) ? res : res?.vendors || [];
        const needle = resolved.entityCheck.id.toLowerCase();
        const exists = vendors.some(
          (v: any) =>
            String(v.id || '').toLowerCase() === needle ||
            String(v.applicationId || '').toLowerCase() === needle
        );
        if (!exists) {
          onError?.('Vendor Unavailable', `Vendor "${resolved.entityCheck.id}" no longer exists.`);
          return;
        }
      } else if (resolved.entityCheck.type === 'ORDER') {
        const res: any = await adminApi.getOrders('ALL', resolved.entityCheck.id);
        const orders = Array.isArray(res) ? res : res?.orders || [];
        const needle = resolved.entityCheck.id.toLowerCase();
        const exists = orders.some(
          (o: any) =>
            String(o.id || '').toLowerCase() === needle ||
            String(o.orderNumber || '').toLowerCase() === needle
        );
        if (!exists) {
          onError?.('Order Unavailable', `Order "${resolved.entityCheck.id}" is no longer available.`);
          return;
        }
      } else if (resolved.entityCheck.type === 'WAREHOUSE') {
        const res: any = await adminApi.getWarehouses();
        const warehouses = Array.isArray(res) ? res : res?.warehouses || [];
        const needle = resolved.entityCheck.id.toLowerCase();
        const exists = warehouses.some(
          (w: any) =>
            String(w.id || '').toLowerCase() === needle ||
            String(w.code || '').toLowerCase() === needle
        );
        if (!exists) {
          onError?.('Warehouse Unavailable', `Warehouse "${resolved.entityCheck.id}" is no longer available.`);
          return;
        }
      }
    } catch {
      onError?.('Resource Unavailable', 'The referenced item no longer exists or could not be loaded.');
      return;
    }
  }

  navigate(resolved.path);
}
