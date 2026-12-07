import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import {
  PlatformDeviceTokenModel,
  PlatformNotificationModel,
  PlatformNotificationPrefModel,
  platformPersistenceService,
} from '../../database/platform-persistence.service';
import { realtimeBus } from '../realtime/realtime-bus';
import { vendorNotificationService } from '../vendors/services/vendor-notification.service';

export type NotificationRecipientRole = 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'DELIVERY_PARTNER';

export type UnifiedNotificationType =
  | 'ORDER'
  | 'PRODUCT'
  | 'STOCK'
  | 'WAREHOUSE'
  | 'VENDOR_ONBOARDING'
  | 'SETTLEMENT'
  | 'PAYMENT'
  | 'MEMBERSHIP'
  | 'DEAL'
  | 'SUPPORT'
  | 'ACCOUNT'
  | 'SYSTEM';

export interface UnifiedNotificationRecord {
  id: string;
  tenantId: string;
  recipientRole: NotificationRecipientRole;
  recipientId: string;
  type: UnifiedNotificationType;
  title: string;
  message: string;
  severity: 'INFO' | 'SUCCESS' | 'WARNING' | 'CRITICAL';
  read: boolean;
  isRead?: boolean;
  isCleared?: boolean;
  archivedAt?: string;
  clearedAt?: string;
  actionUrl?: string;
  metadata?: Record<string, any>;
  deliveryStatus: {
    inApp: 'DELIVERED';
    email: 'DELIVERED' | 'FAILED' | 'SKIPPED_NOT_CONFIGURED' | 'DISABLED';
    sms: 'DELIVERED' | 'FAILED' | 'SKIPPED_NOT_CONFIGURED' | 'DISABLED';
  };
  createdAt: string;
  readAt?: string;
}

export interface NotificationPreferenceRecord {
  id: string;
  tenantId: string;
  role: NotificationRecipientRole;
  userId: string;
  inApp: boolean;
  push?: boolean;
  email: boolean;
  sms: boolean;
  orderUpdates: boolean;
  paymentUpdates?: boolean;
  membershipUpdates?: boolean;
  productUpdates?: boolean;
  stockAlerts: boolean;
  warehouseUpdates?: boolean;
  settlementUpdates: boolean;
  supportUpdates?: boolean;
  promotions: boolean;
  announcements?: boolean;
  mandatoryFields?: string[];
  updatedAt: string;
}

export interface DevicePushTokenRecord {
  id: string;
  tenantId: string;
  recipientRole: NotificationRecipientRole;
  recipientId: string;
  token: string;
  platform: 'ANDROID' | 'IOS' | 'WEB' | 'OTHER';
  deviceId?: string;
  appVersion?: string;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
}

@Injectable()
export class PlatformNotificationService implements OnModuleInit {
  private readonly logger = new Logger(PlatformNotificationService.name);
  private readonly notifications: UnifiedNotificationRecord[] = [];
  private readonly preferences = new Map<string, NotificationPreferenceRecord>();
  private readonly deviceTokens = new Map<string, DevicePushTokenRecord>();

  async onModuleInit() {
    const persisted = await platformPersistenceService.loadAll<UnifiedNotificationRecord>(
      PlatformNotificationModel
    );
    if (persisted.length > 0) {
      const seen = new Set(this.notifications.map((n) => n.id));
      for (const n of persisted) {
        if (!seen.has(n.id)) this.notifications.push(n);
      }
      this.notifications.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    }

    const prefs = await platformPersistenceService.loadAll<NotificationPreferenceRecord>(
      PlatformNotificationPrefModel
    );
    for (const p of prefs) {
      this.preferences.set(p.id, p);
    }

    const tokens = await platformPersistenceService.loadAll<DevicePushTokenRecord>(
      PlatformDeviceTokenModel
    );
    for (const t of tokens) {
      if (t?.id) this.deviceTokens.set(t.id, t);
    }

    if (this.notifications.length === 0) {
      this.seedDefaults();
    }
  }

  private seedDefaults() {
    const now = new Date().toISOString();
    const initial: UnifiedNotificationRecord[] = [
      {
        id: 'unotif-seed-cust-1',
        tenantId: 'tenant-buildora-blr',
        recipientRole: 'CUSTOMER',
        recipientId: 'cust-9876543210',
        type: 'ORDER',
        title: 'Delivery En Route',
        message: 'Order BLD-2026-8941 is out for delivery via Indiranagar Hub.',
        severity: 'INFO',
        read: false,
        actionUrl: '/orders/BLD-2026-8941',
        deliveryStatus: { inApp: 'DELIVERED', email: 'SKIPPED_NOT_CONFIGURED', sms: 'SKIPPED_NOT_CONFIGURED' },
        createdAt: now,
      },
      {
        id: 'unotif-seed-vnd-1',
        tenantId: 'tenant-buildora-blr',
        recipientRole: 'VENDOR',
        recipientId: 'vnd-apex-01',
        type: 'SYSTEM',
        title: 'Storefront Live',
        message: 'Apex Materials BLR is active and receiving real-time BUILDORA 60 orders.',
        severity: 'SUCCESS',
        read: false,
        actionUrl: '/overview',
        deliveryStatus: { inApp: 'DELIVERED', email: 'SKIPPED_NOT_CONFIGURED', sms: 'SKIPPED_NOT_CONFIGURED' },
        createdAt: now,
      },
      {
        id: 'unotif-seed-adm-1',
        tenantId: 'tenant-buildora-blr',
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'SYSTEM',
        title: 'Platform Integration Active',
        message: 'Real-time Socket.IO sync active across Customer, Vendor & Admin portals.',
        severity: 'INFO',
        read: false,
        actionUrl: '/notifications',
        deliveryStatus: { inApp: 'DELIVERED', email: 'SKIPPED_NOT_CONFIGURED', sms: 'SKIPPED_NOT_CONFIGURED' },
        createdAt: now,
      },
    ];
    this.notifications.push(...initial);
  }

  private prefKey(tenantId: string, role: NotificationRecipientRole, userId: string): string {
    return `${tenantId}:${role}:${userId}`;
  }

  private normalizePreferenceRecord(
    raw: NotificationPreferenceRecord,
    role: NotificationRecipientRole
  ): NotificationPreferenceRecord {
    const isCustomer = role === 'CUSTOMER';
    const isPartner = role === 'DELIVERY_PARTNER';
    const isVendor = role === 'VENDOR';
    return {
      ...raw,
      inApp: isCustomer || isPartner || isVendor ? true : raw.inApp,
      push: raw.push ?? true,
      orderUpdates: isCustomer || isPartner ? true : raw.orderUpdates,
      paymentUpdates: isCustomer ? true : (raw.paymentUpdates ?? true),
      membershipUpdates: raw.membershipUpdates ?? true,
      productUpdates: raw.productUpdates ?? true,
      warehouseUpdates: raw.warehouseUpdates ?? true,
      supportUpdates: raw.supportUpdates ?? true,
      announcements: raw.announcements ?? true,
      mandatoryFields: isCustomer
        ? ['inApp', 'orderUpdates', 'paymentUpdates']
        : isPartner
          ? ['inApp', 'orderUpdates']
          : isVendor
            ? ['inApp']
            : [],
    };
  }

  getPreferences(tenantId: string, role: NotificationRecipientRole, userId: string): NotificationPreferenceRecord {
    const id = this.prefKey(tenantId, role, userId);
    const existing = this.preferences.get(id);
    if (existing) {
      const normalized = this.normalizePreferenceRecord(existing, role);
      this.preferences.set(id, normalized);
      return normalized;
    }
    const defaults = this.normalizePreferenceRecord(
      {
        id,
        tenantId,
        role,
        userId,
        inApp: true,
        push: true,
        email: true,
        sms: false,
        orderUpdates: true,
        paymentUpdates: true,
        membershipUpdates: true,
        productUpdates: true,
        stockAlerts: true,
        warehouseUpdates: true,
        settlementUpdates: true,
        supportUpdates: true,
        promotions: false,
        announcements: true,
        updatedAt: new Date().toISOString(),
      },
      role
    );
    this.preferences.set(id, defaults);
    return defaults;
  }

  async updatePreferences(
    tenantId: string,
    role: NotificationRecipientRole,
    userId: string,
    patch: Partial<NotificationPreferenceRecord>
  ): Promise<NotificationPreferenceRecord> {
    const current = this.getPreferences(tenantId, role, userId);
    const isCustomer = role === 'CUSTOMER';
    const isPartner = role === 'DELIVERY_PARTNER';
    const isVendor = role === 'VENDOR';
    const updated = this.normalizePreferenceRecord(
      {
        ...current,
        inApp: isCustomer || isPartner || isVendor ? true : (patch.inApp ?? current.inApp),
        push: patch.push ?? current.push ?? true,
        email: patch.email ?? current.email,
        sms: patch.sms ?? current.sms,
        orderUpdates: isCustomer || isPartner ? true : (patch.orderUpdates ?? current.orderUpdates),
        paymentUpdates: isCustomer ? true : (patch.paymentUpdates ?? current.paymentUpdates ?? true),
        membershipUpdates: patch.membershipUpdates ?? current.membershipUpdates ?? true,
        productUpdates: patch.productUpdates ?? current.productUpdates ?? true,
        stockAlerts: patch.stockAlerts ?? current.stockAlerts,
        warehouseUpdates: patch.warehouseUpdates ?? current.warehouseUpdates ?? true,
        settlementUpdates: patch.settlementUpdates ?? current.settlementUpdates,
        supportUpdates: patch.supportUpdates ?? current.supportUpdates ?? true,
        promotions: patch.promotions ?? current.promotions,
        announcements: patch.announcements ?? current.announcements ?? true,
        updatedAt: new Date().toISOString(),
      },
      role
    );
    this.preferences.set(updated.id, updated);
    await platformPersistenceService.upsert(PlatformNotificationPrefModel, updated);
    return updated;
  }

  async registerDeviceToken(input: {
    tenantId: string;
    recipientRole: NotificationRecipientRole;
    recipientId: string;
    token: string;
    platform?: string;
    deviceId?: string;
    appVersion?: string;
  }): Promise<{ record: DevicePushTokenRecord; fcmServerConfigured: boolean }> {
    const cleanToken = String(input.token || '').trim();
    const rawPlatform = String(input.platform || 'ANDROID').trim().toUpperCase();
    const platform: DevicePushTokenRecord['platform'] =
      rawPlatform === 'IOS' || rawPlatform === 'WEB' || rawPlatform === 'ANDROID'
        ? rawPlatform
        : 'OTHER';
    const tokenHash = Buffer.from(cleanToken).toString('base64url').slice(0, 32);
    const id = `devtok:${input.tenantId}:${input.recipientRole}:${input.recipientId}:${tokenHash}`;
    const nowIso = new Date().toISOString();
    const existing = this.deviceTokens.get(id);

    const record: DevicePushTokenRecord = {
      id,
      tenantId: input.tenantId,
      recipientRole: input.recipientRole,
      recipientId: input.recipientId,
      token: cleanToken,
      platform,
      deviceId: input.deviceId?.trim() || existing?.deviceId,
      appVersion: input.appVersion?.trim() || existing?.appVersion,
      isActive: true,
      createdAt: existing?.createdAt || nowIso,
      updatedAt: nowIso,
    };

    this.deviceTokens.set(id, record);
    await platformPersistenceService.upsert(PlatformDeviceTokenModel, record);

    const fcmServerConfigured = Boolean(
      process.env.FIREBASE_SERVICE_ACCOUNT_JSON || process.env.FCM_SERVER_KEY
    );
    return { record, fcmServerConfigured };
  }

  async deregisterDeviceToken(input: {
    tenantId: string;
    recipientRole: NotificationRecipientRole;
    recipientId: string;
    token?: string;
  }): Promise<number> {
    const cleanToken = String(input.token || '').trim();
    let deactivated = 0;
    const nowIso = new Date().toISOString();
    for (const [id, rec] of this.deviceTokens.entries()) {
      if (
        rec.tenantId === input.tenantId &&
        rec.recipientRole === input.recipientRole &&
        rec.recipientId === input.recipientId &&
        (!cleanToken || rec.token === cleanToken)
      ) {
        rec.isActive = false;
        rec.updatedAt = nowIso;
        this.deviceTokens.set(id, rec);
        await platformPersistenceService.upsert(PlatformDeviceTokenModel, rec);
        deactivated++;
      }
    }
    return deactivated;
  }

  async dispatch(input: {
    tenantId?: string;
    recipientRole: NotificationRecipientRole;
    recipientId: string;
    type: UnifiedNotificationType;
    title: string;
    message: string;
    severity?: 'INFO' | 'SUCCESS' | 'WARNING' | 'CRITICAL';
    actionUrl?: string;
    metadata?: Record<string, any>;
    email?: string;
    phone?: string;
  }): Promise<UnifiedNotificationRecord> {
    const tenantId = input.tenantId || 'tenant-buildora-blr';
    const dedupKey = input.metadata?.dedupKey ? String(input.metadata.dedupKey) : '';
    if (dedupKey) {
      const existing = this.notifications.find(
        (n) =>
          n.tenantId === tenantId &&
          n.recipientRole === input.recipientRole &&
          n.recipientId === input.recipientId &&
          n.metadata?.dedupKey === dedupKey
      );
      if (existing) {
        return existing;
      }
    }
    const pref = this.getPreferences(tenantId, input.recipientRole, input.recipientId);

    const deliveryStatus: UnifiedNotificationRecord['deliveryStatus'] = {
      inApp: 'DELIVERED',
      email: pref.email ? 'SKIPPED_NOT_CONFIGURED' : 'DISABLED',
      sms: pref.sms ? 'SKIPPED_NOT_CONFIGURED' : 'DISABLED',
    };

    const status = vendorNotificationService.getOtpProviderStatus();
    if (pref.email && input.email && status.emailConfigured) {
      try {
        const res = await vendorNotificationService.sendEmail({
          to: input.email,
          subject: `[BUILDORA 60] ${input.title}`,
          html: `<p><strong>${input.title}</strong></p><p>${input.message}</p>`,
          text: `${input.title}: ${input.message}`,
        });
        deliveryStatus.email = res.delivered ? 'DELIVERED' : 'FAILED';
      } catch {
        deliveryStatus.email = 'FAILED';
      }
    }

    if (pref.sms && input.phone && status.smsConfigured) {
      try {
        const res = await vendorNotificationService.sendSms({
          phone: input.phone,
          message: `BUILDORA 60: ${input.title} - ${input.message}`,
        });
        deliveryStatus.sms = res.delivered ? 'DELIVERED' : 'FAILED';
      } catch {
        deliveryStatus.sms = 'FAILED';
      }
    }

    const safeMeta = this.sanitizeMetadata(input.metadata);
    const record: UnifiedNotificationRecord = {
      id: `unotif-${Date.now()}-${Math.floor(Math.random() * 10000)}`,
      tenantId,
      recipientRole: input.recipientRole,
      recipientId: input.recipientId,
      type: input.type,
      title: input.title,
      message: input.message,
      severity: input.severity || 'INFO',
      read: false,
      isRead: false,
      isCleared: false,
      actionUrl: input.actionUrl,
      metadata: safeMeta,
      deliveryStatus,
      createdAt: new Date().toISOString(),
    };

    this.notifications.unshift(record);
    if (this.notifications.length > 2000) {
      this.notifications.length = 2000;
    }

    await platformPersistenceService.upsert(PlatformNotificationModel, record);

    if (record.recipientRole === 'ADMIN') {
      realtimeBus.emitToAdmin('notification.created', { notification: record }, tenantId);
    } else if (record.recipientRole === 'VENDOR') {
      realtimeBus.emitToVendor(record.recipientId, 'notification.created', { notification: record }, tenantId);
    } else if (record.recipientRole === 'CUSTOMER') {
      realtimeBus.emitToCustomer(record.recipientId, 'notification.created', { notification: record }, tenantId);
    } else if (record.recipientRole === 'DELIVERY_PARTNER') {
      realtimeBus.emitToDeliveryPartner(record.recipientId, 'notification.created', { notification: record }, tenantId);
    }

    return record;
  }

  private matchesRecipient(
    n: UnifiedNotificationRecord,
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string
  ): boolean {
    if (n.tenantId !== tenantId) return false;
    if (n.recipientRole !== role) return false;
    if (role === 'ADMIN') return n.recipientId === 'TENANT_ADMIN' || n.recipientId === recipientId;
    return n.recipientId === recipientId;
  }

  private isRecordRead(n: UnifiedNotificationRecord): boolean {
    return Boolean(n.isRead ?? n.read);
  }

  private isRecordCleared(n: UnifiedNotificationRecord): boolean {
    return n.isCleared === true || Boolean(n.archivedAt);
  }

  private sanitizeMetadata(metadata?: Record<string, any>): Record<string, any> | undefined {
    if (!metadata || typeof metadata !== 'object') return metadata;
    const forbidden = new Set([
      'accountnumber',
      'bankaccountnumber',
      'password',
      'passwordhash',
      'token',
      'accesstoken',
      'refreshtoken',
      'otp',
      'secret',
    ]);
    const out: Record<string, any> = {};
    for (const [k, v] of Object.entries(metadata)) {
      const lower = k.toLowerCase();
      if (forbidden.has(lower)) continue;
      if (lower === 'customerphone' || lower === 'phone') {
        const s = String(v || '');
        out[k] = s.length >= 4 ? `•••• ${s.slice(-4)}` : 'Masked';
      } else {
        out[k] = v;
      }
    }
    return out;
  }

  hasId(id: string): boolean {
    return this.notifications.some((n) => n.id === id);
  }

  getByIdForRecipient(
    id: string,
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string
  ): {
    status: 'OWNED' | 'FORBIDDEN' | 'NOT_FOUND';
    record?: UnifiedNotificationRecord;
  } {
    const match = this.notifications.find((n) => n.id === id);
    if (!match) return { status: 'NOT_FOUND' };
    if (!this.matchesRecipient(match, tenantId, role, recipientId)) {
      return { status: 'FORBIDDEN' };
    }
    return {
      status: 'OWNED',
      record: {
        ...match,
        read: this.isRecordRead(match),
        isRead: this.isRecordRead(match),
      },
    };
  }

  checkAccess(
    id: string,
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string
  ): 'OWNED_ACTIVE' | 'OWNED_CLEARED' | 'FORBIDDEN' | 'NOT_FOUND' {
    const match = this.notifications.find((n) => n.id === id);
    if (!match) return 'NOT_FOUND';
    if (!this.matchesRecipient(match, tenantId, role, recipientId)) return 'FORBIDDEN';
    return this.isRecordCleared(match) ? 'OWNED_CLEARED' : 'OWNED_ACTIVE';
  }

  async ensureShadowRecord(
    notif: {
      id: string;
      vendorId: string;
      type: string;
      title: string;
      message: string;
      read?: boolean;
      isRead?: boolean;
      readAt?: string;
      isCleared?: boolean;
      archivedAt?: string;
      actionUrl?: string;
      createdAt: string;
    },
    tenantId: string
  ): Promise<UnifiedNotificationRecord> {
    const existing = this.notifications.find((n) => n.id === notif.id);
    if (existing) return existing;
    const isRead = Boolean(notif.isRead ?? notif.read);
    const rec: UnifiedNotificationRecord = {
      id: notif.id,
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: notif.vendorId,
      type: (notif.type as UnifiedNotificationType) || 'SYSTEM',
      title: notif.title,
      message: notif.message,
      severity: 'INFO',
      read: isRead,
      isRead,
      readAt: notif.readAt,
      isCleared: Boolean(notif.isCleared),
      archivedAt: notif.archivedAt,
      clearedAt: notif.isCleared ? notif.archivedAt || new Date().toISOString() : undefined,
      actionUrl: notif.actionUrl,
      deliveryStatus: { inApp: 'DELIVERED', email: 'DISABLED', sms: 'DISABLED' },
      createdAt: notif.createdAt || new Date().toISOString(),
    };
    this.notifications.unshift(rec);
    await platformPersistenceService.upsert(PlatformNotificationModel, rec);
    return rec;
  }

  listForRecipient(
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string,
    optionsOrUnreadOnly:
      | boolean
      | {
          unreadOnly?: boolean;
          readStatus?: string;
          type?: string;
          search?: string;
          includeCleared?: boolean;
          page?: number;
          limit?: number;
        } = false
  ) {
    const opts =
      typeof optionsOrUnreadOnly === 'boolean'
        ? { unreadOnly: optionsOrUnreadOnly }
        : optionsOrUnreadOnly || {};

    const activeItems = this.notifications.filter((n) => {
      if (!this.matchesRecipient(n, tenantId, role, recipientId)) return false;
      if (!opts.includeCleared && this.isRecordCleared(n)) return false;
      return true;
    });

    const unreadCount = activeItems.filter((n) => !this.isRecordRead(n)).length;
    const readCount = activeItems.length - unreadCount;

    let filtered = [...activeItems];
    const readStatus = String(opts.readStatus || (opts.unreadOnly ? 'UNREAD' : 'ALL')).toUpperCase();
    if (readStatus === 'UNREAD') {
      filtered = filtered.filter((n) => !this.isRecordRead(n));
    } else if (readStatus === 'READ') {
      filtered = filtered.filter((n) => this.isRecordRead(n));
    }

    const typeFilter = String(opts.type || 'ALL').toUpperCase();
    if (typeFilter && typeFilter !== 'ALL') {
      filtered = filtered.filter((n) => {
        const t = String(n.type || '').toUpperCase();
        const url = String(n.actionUrl || '');
        if (typeFilter === 'STOCK') return t === 'STOCK' || t === 'INVENTORY';
        if (typeFilter === 'WAREHOUSE') {
          return (
            t === 'WAREHOUSE' ||
            url.startsWith('/warehouses') ||
            Boolean(n.metadata?.warehouseId)
          );
        }
        if (typeFilter === 'SETTLEMENT' || typeFilter === 'FINANCE') {
          return t === 'SETTLEMENT' || t === 'PAYMENT';
        }
        if (typeFilter === 'ANNOUNCEMENT' || typeFilter === 'SYSTEM') {
          return (
            t === 'SYSTEM' ||
            t === 'VENDOR_ONBOARDING' ||
            t === 'ACCOUNT' ||
            t === 'MEMBERSHIP' ||
            t === 'DEAL'
          );
        }
        if (typeFilter === 'MEMBERSHIP') {
          return t === 'MEMBERSHIP' || url.startsWith('/membership');
        }
        if (typeFilter === 'DEAL' || typeFilter === 'OFFER') {
          return t === 'DEAL' || url.startsWith('/deals') || url.startsWith('/new-launches');
        }
        return t === typeFilter;
      });
    }

    const searchNeedle = String(opts.search || '').trim().toLowerCase();
    if (searchNeedle) {
      filtered = filtered.filter((n) => {
        const meta = n.metadata ? JSON.stringify(n.metadata) : '';
        return (
          String(n.title || '').toLowerCase().includes(searchNeedle) ||
          String(n.message || '').toLowerCase().includes(searchNeedle) ||
          meta.toLowerCase().includes(searchNeedle)
        );
      });
    }

    filtered.sort((a, b) => b.createdAt.localeCompare(a.createdAt));

    const filteredTotal = filtered.length;
    const rawPage = Number(opts.page);
    const rawLimit = Number(opts.limit);
    const hasPagination = Number.isFinite(rawPage) && rawPage >= 1 && Number.isFinite(rawLimit) && rawLimit >= 1;
    const page = hasPagination ? Math.floor(rawPage) : 1;
    const limit = hasPagination ? Math.min(100, Math.floor(rawLimit)) : Math.max(1, filteredTotal);
    const paged = hasPagination
      ? filtered.slice((page - 1) * limit, page * limit)
      : filtered;

    const normalized = paged.map((n) => ({
      ...n,
      read: this.isRecordRead(n),
      isRead: this.isRecordRead(n),
    }));

    return {
      items: normalized,
      unreadCount,
      readCount,
      total: activeItems.length,
      filteredTotal,
      meta: {
        total: filteredTotal,
        page,
        limit: hasPagination ? limit : filteredTotal,
        totalPages: hasPagination ? Math.max(1, Math.ceil(filteredTotal / limit)) : 1,
        hasMore: hasPagination ? page * limit < filteredTotal : false,
      },
    };
  }

  async markRead(
    id: string,
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string
  ): Promise<UnifiedNotificationRecord | null> {
    const target = this.notifications.find(
      (n) =>
        n.id === id &&
        this.matchesRecipient(n, tenantId, role, recipientId) &&
        !this.isRecordCleared(n)
    );
    if (!target) return null;
    if (!this.isRecordRead(target)) {
      target.read = true;
      target.isRead = true;
      target.readAt = new Date().toISOString();
      await platformPersistenceService.upsert(PlatformNotificationModel, target, 'id', {
        throwOnError: platformPersistenceService.isDbConnected(),
        retries: 2,
      });
      if (role === 'CUSTOMER') {
        realtimeBus.emitToCustomer(
          recipientId,
          'notification.updated',
          { id: target.id, read: true, isRead: true, readAt: target.readAt },
          tenantId
        );
      }
    }
    return {
      ...target,
      read: true,
      isRead: true,
    };
  }

  async markAllRead(tenantId: string, role: NotificationRecipientRole, recipientId: string): Promise<number> {
    let updated = 0;
    const now = new Date().toISOString();
    for (const n of this.notifications) {
      if (
        !this.isRecordCleared(n) &&
        !this.isRecordRead(n) &&
        this.matchesRecipient(n, tenantId, role, recipientId)
      ) {
        n.read = true;
        n.isRead = true;
        n.readAt = now;
        updated++;
        await platformPersistenceService.upsert(PlatformNotificationModel, n, 'id', {
          throwOnError: platformPersistenceService.isDbConnected(),
          retries: 2,
        });
      }
    }
    if (updated > 0 && role === 'CUSTOMER') {
      realtimeBus.emitToCustomer(
        recipientId,
        'notification.updated',
        { markAllRead: true, markedCount: updated },
        tenantId
      );
    }
    return updated;
  }

  async clearOne(
    id: string,
    tenantId: string,
    role: NotificationRecipientRole,
    recipientId: string
  ): Promise<UnifiedNotificationRecord | null> {
    const target = this.notifications.find(
      (n) =>
        n.id === id &&
        this.matchesRecipient(n, tenantId, role, recipientId) &&
        !this.isRecordCleared(n)
    );
    if (!target) return null;
    const now = new Date().toISOString();
    target.isCleared = true;
    target.archivedAt = now;
    target.clearedAt = now;
    await platformPersistenceService.upsert(PlatformNotificationModel, target);
    return target;
  }

  async clearRead(tenantId: string, role: NotificationRecipientRole, recipientId: string): Promise<number> {
    let cleared = 0;
    const now = new Date().toISOString();
    for (const n of this.notifications) {
      if (
        !this.isRecordCleared(n) &&
        this.isRecordRead(n) &&
        this.matchesRecipient(n, tenantId, role, recipientId)
      ) {
        n.isCleared = true;
        n.archivedAt = now;
        n.clearedAt = now;
        cleared++;
        await platformPersistenceService.upsert(PlatformNotificationModel, n);
      }
    }
    return cleared;
  }

  async clearAll(tenantId: string, role: NotificationRecipientRole, recipientId: string): Promise<number> {
    let cleared = 0;
    const now = new Date().toISOString();
    for (const n of this.notifications) {
      if (
        !this.isRecordCleared(n) &&
        this.matchesRecipient(n, tenantId, role, recipientId)
      ) {
        n.isCleared = true;
        n.archivedAt = now;
        n.clearedAt = now;
        cleared++;
        await platformPersistenceService.upsert(PlatformNotificationModel, n);
      }
    }
    return cleared;
  }
}

export const platformNotificationService = new PlatformNotificationService();
