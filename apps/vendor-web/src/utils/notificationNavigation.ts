import { VendorNotification } from '@buildora/types';
import { vendorApi } from '../services/vendorApi';

export type NotificationLike = VendorNotification & {
  metadata?: Record<string, any>;
  entityType?: string;
  entityId?: string;
  referenceId?: string;
};

export interface NotificationResolution {
  kind: 'NAVIGATE' | 'UNAVAILABLE' | 'UNAUTHORIZED';
  path?: string;
  message?: string;
  entityCheck?: { type: 'ORDER' | 'TICKET'; id: string };
}

const VALID_VENDOR_PATHS = new Set([
  '/dashboard',
  '/onboarding',
  '/products',
  '/inventory',
  '/orders',
  '/shipping',
  '/pricing-offers',
  '/bulk-pricing',
  '/promotions',
  '/new-launches',
  '/warehouses',
  '/delivery',
  '/customers',
  '/reviews',
  '/returns',
  '/earnings',
  '/invoices',
  '/reports',
  '/support',
  '/business-profile',
  '/team',
  '/settings',
  '/application-status',
  '/rejection-details',
  '/account-restricted',
]);

function extractOrderRef(item: NotificationLike, rawUrl: string): string | undefined {
  if (item.metadata?.orderNumber) return String(item.metadata.orderNumber);
  if (item.metadata?.orderId) return String(item.metadata.orderId);
  if (item.entityType === 'ORDER' && (item.entityId || item.referenceId)) {
    return String(item.entityId || item.referenceId);
  }
  const match = rawUrl.match(/^\/orders\/([^/?#]+)/i);
  return match?.[1] ? decodeURIComponent(match[1]) : undefined;
}

function extractTicketRef(item: NotificationLike, rawUrl: string): string | undefined {
  if (item.metadata?.ticketId) return String(item.metadata.ticketId);
  if (item.entityType === 'SUPPORT' && (item.entityId || item.referenceId)) {
    return String(item.entityId || item.referenceId);
  }
  const match = rawUrl.match(/^\/support\/([^/?#]+)/i);
  return match?.[1] ? decodeURIComponent(match[1]) : undefined;
}

export function resolveVendorNotificationDestination(
  item: NotificationLike,
  vendorStatus?: string
): NotificationResolution {
  const normalizedStatus = String(vendorStatus || '').toUpperCase();
  if (normalizedStatus === 'SUSPENDED' || normalizedStatus === 'RESTRICTED') {
    return { kind: 'NAVIGATE', path: '/account-restricted' };
  }

  const rawUrl = (item.actionUrl || '').trim();
  const baseUrl = rawUrl.split('?')[0].replace(/\/+$/, '') || '';
  const type = String(item.type || '').toUpperCase();
  const text = `${item.title || ''} ${item.message || ''}`.toLowerCase();

  // 1. Normalize known legacy/mismatched backend actionUrls
  if (baseUrl === '/overview') {
    if (
      text.includes('application') ||
      text.includes('kyc') ||
      text.includes('profile') ||
      text.includes('document')
    ) {
      return { kind: 'NAVIGATE', path: '/business-profile' };
    }
    return { kind: 'NAVIGATE', path: '/dashboard' };
  }

  if (baseUrl === '/profile') {
    return { kind: 'NAVIGATE', path: '/business-profile' };
  }

  if (baseUrl === '/payments') {
    return { kind: 'NAVIGATE', path: '/earnings' };
  }

  if (/^\/orders\/[^/]+/i.test(baseUrl)) {
    const orderRef = extractOrderRef(item, baseUrl);
    if (orderRef) {
      return {
        kind: 'NAVIGATE',
        path: `/orders?order=${encodeURIComponent(orderRef)}`,
        entityCheck: { type: 'ORDER', id: orderRef },
      };
    }
    return { kind: 'NAVIGATE', path: '/orders' };
  }

  if (/^\/support\/[^/]+/i.test(baseUrl)) {
    const ticketRef = extractTicketRef(item, baseUrl);
    if (ticketRef) {
      return {
        kind: 'NAVIGATE',
        path: `/support/${encodeURIComponent(ticketRef)}`,
        entityCheck: { type: 'TICKET', id: ticketRef },
      };
    }
    return { kind: 'NAVIGATE', path: '/support' };
  }

  if (/^\/products\/[^/]+/i.test(baseUrl)) {
    return { kind: 'NAVIGATE', path: '/products' };
  }

  if (/^\/returns\/[^/]+/i.test(baseUrl)) {
    return { kind: 'NAVIGATE', path: '/returns' };
  }

  if (baseUrl.startsWith('/application-status')) {
    if (normalizedStatus === 'APPROVED' || normalizedStatus === 'ACTIVE') {
      return { kind: 'NAVIGATE', path: '/business-profile' };
    }
    return { kind: 'NAVIGATE', path: rawUrl };
  }

  if (baseUrl && baseUrl !== '/notifications' && VALID_VENDOR_PATHS.has(baseUrl)) {
    return { kind: 'NAVIGATE', path: rawUrl };
  }

  // 2. Fallback resolution by notification type & semantic content
  if (type === 'ORDER' || text.includes('order ')) {
    const orderRef = extractOrderRef(item, rawUrl);
    if (orderRef) {
      return {
        kind: 'NAVIGATE',
        path: `/orders?order=${encodeURIComponent(orderRef)}`,
        entityCheck: { type: 'ORDER', id: orderRef },
      };
    }
    return { kind: 'NAVIGATE', path: '/orders' };
  }

  if (type === 'SETTLEMENT' || type === 'PAYMENT' || text.includes('settlement') || text.includes('payout')) {
    return { kind: 'NAVIGATE', path: '/earnings' };
  }

  if (type === 'STOCK' || type === 'INVENTORY' || text.includes('stock') || text.includes('inventory')) {
    return { kind: 'NAVIGATE', path: '/inventory' };
  }

  if (
    type === 'PRODUCT' ||
    type === 'PRODUCT_APPROVAL' ||
    text.includes('product') ||
    text.includes('catalog')
  ) {
    return { kind: 'NAVIGATE', path: '/products' };
  }

  if (
    type === 'VENDOR_ONBOARDING' ||
    type === 'ACCOUNT' ||
    text.includes('vendor application') ||
    text.includes('kyc') ||
    text.includes('business profile') ||
    text.includes('document')
  ) {
    return { kind: 'NAVIGATE', path: '/business-profile' };
  }

  if (type === 'SUPPORT' || text.includes('ticket') || text.includes('support')) {
    const ticketRef = extractTicketRef(item, rawUrl);
    return ticketRef
      ? {
          kind: 'NAVIGATE',
          path: `/support/${encodeURIComponent(ticketRef)}`,
          entityCheck: { type: 'TICKET', id: ticketRef },
        }
      : { kind: 'NAVIGATE', path: '/support' };
  }

  if (text.includes('return') || text.includes('refund')) {
    return { kind: 'NAVIGATE', path: '/returns' };
  }

  return {
    kind: 'UNAVAILABLE',
    message: 'Details for this notification are not available.',
  };
}

export async function navigateFromVendorNotification(params: {
  item: NotificationLike;
  navigate: (to: string) => void;
  markAsRead: (id: string) => Promise<void>;
  vendorStatus?: string;
  onError?: (msg: string) => void;
  afterNavigate?: () => void;
}): Promise<void> {
  const { item, navigate, markAsRead, vendorStatus, onError, afterNavigate } = params;

  const isRead = Boolean(item.isRead ?? item.read);
  if (!isRead) {
    try {
      await markAsRead(item.id);
    } catch {
      // Non-blocking read sync
    }
  }

  const resolved = resolveVendorNotificationDestination(item, vendorStatus);
  if (resolved.kind !== 'NAVIGATE' || !resolved.path) {
    onError?.(resolved.message || 'This notification destination is unavailable.');
    return;
  }

  if (resolved.entityCheck?.type === 'ORDER') {
    try {
      const res = await vendorApi.getOrdersFeed({ search: resolved.entityCheck.id, limit: 10 });
      const list = Array.isArray(res?.data) ? res.data : [];
      const needle = resolved.entityCheck.id.toLowerCase();
      const found = list.some(
        (o: any) =>
          String(o.id || '').toLowerCase() === needle ||
          String(o.orderNumber || '').toLowerCase() === needle
      );
      if (!found) {
        onError?.(`Order "${resolved.entityCheck.id}" is no longer available.`);
        return;
      }
    } catch {
      // If API check fails transiently, still allow navigating to /orders
    }
  }

  afterNavigate?.();
  navigate(resolved.path);
}
