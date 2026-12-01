import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import {
  PlatformNotificationModel,
  PlatformNotificationPrefModel,
  platformPersistenceService,
} from '../../database/platform-persistence.service';
import { realtimeBus } from '../realtime/realtime-bus';
import { vendorNotificationService } from '../vendors/services/vendor-notification.service';

export type NotificationRecipientRole = 'CUSTOMER' | 'VENDOR' | 'ADMIN';

export type UnifiedNotificationType =
  | 'ORDER'
  | 'PRODUCT'
  | 'STOCK'
  | 'VENDOR_ONBOARDING'
  | 'SETTLEMENT'
  | 'PAYMENT'
  | 'SUPPORT'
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
  email: boolean;
  sms: boolean;
  orderUpdates: boolean;
  stockAlerts: boolean;
  settlementUpdates: boolean;
  promotions: boolean;
  updatedAt: string;
}

@Injectable()
export class PlatformNotificationService implements OnModuleInit {
  private readonly logger = new Logger(PlatformNotificationService.name);
  private readonly notifications: UnifiedNotificationRecord[] = [];
  private readonly preferences = new Map<string, NotificationPreferenceRecord>();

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

  getPreferences(tenantId: string, role: NotificationRecipientRole, userId: string): NotificationPreferenceRecord {
    const id = this.prefKey(tenantId, role, userId);
    const existing = this.preferences.get(id);
    if (existing) return existing;
    const defaults: NotificationPreferenceRecord = {
      id,
      tenantId,
      role,
      userId,
      inApp: true,
      email: true,
      sms: false,
      orderUpdates: true,
      stockAlerts: true,
      settlementUpdates: true,
      promotions: false,
      updatedAt: new Date().toISOString(),
    };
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
    const updated: NotificationPreferenceRecord = {
      ...current,
      inApp: patch.inApp ?? current.inApp,
      email: patch.email ?? current.email,
      sms: patch.sms ?? current.sms,
      orderUpdates: patch.orderUpdates ?? current.orderUpdates,
      stockAlerts: patch.stockAlerts ?? current.stockAlerts,
      settlementUpdates: patch.settlementUpdates ?? current.settlementUpdates,
      promotions: patch.promotions ?? current.promotions,
      updatedAt: new Date().toISOString(),
    };
    this.preferences.set(updated.id, updated);
    await platformPersistenceService.upsert(PlatformNotificationPrefModel, updated);
    return updated;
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
      metadata: input.metadata,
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

  hasId(id: string): boolean {
    return this.notifications.some((n) => n.id === id);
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
      | { unreadOnly?: boolean; readStatus?: string; type?: string; includeCleared?: boolean } = false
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
        if (typeFilter === 'STOCK') return t === 'STOCK' || t === 'INVENTORY';
        return t === typeFilter;
      });
    }

    const normalized = filtered.map((n) => ({
      ...n,
      read: this.isRecordRead(n),
      isRead: this.isRecordRead(n),
    }));

    return {
      items: normalized,
      unreadCount,
      readCount,
      total: activeItems.length,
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
      await platformPersistenceService.upsert(PlatformNotificationModel, target);
    }
    return target;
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
        await platformPersistenceService.upsert(PlatformNotificationModel, n);
      }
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
