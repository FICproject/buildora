import { ConflictException, Logger } from '@nestjs/common';
import mongoose, { Model, Schema } from 'mongoose';
import {
  DispatchAssignmentModel,
  PlatformShipmentModel,
  platformPersistenceService
} from '../../../database/platform-persistence.service';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { companyAdminPersistenceService } from '../../company-admin/services/company-admin-persistence.service';
import { deliveryPartnerPersistenceService } from '../../delivery-partners/services/delivery-partner-persistence.service';
import { realtimeBus } from '../../realtime/realtime-bus';

export type DispatchOfferStatus = 'OPEN' | 'ASSIGNED' | 'EXPIRED' | 'CANCELLED';

export interface DispatchOfferRejectionEntry {
  partnerId: string;
  rejectedAt: string;
  reason?: string;
}

export interface DispatchOfferRecord {
  vendorOrderId: string;
  orderNumber: string;
  tenantId: string;
  status: DispatchOfferStatus;
  offeredAt: string;
  expiresAt?: string;
  expiredAt?: string;
  assignedPartnerId?: string;
  assignedAt?: string;
  cancelledAt?: string;
  cancellationReason?: string;
  eligiblePartnerIdsNotified?: string[];
  rejectedBy: DispatchOfferRejectionEntry[];
  updatedAt: string;
}

const DispatchOfferSchema = new Schema(
  {
    vendorOrderId: { type: String, required: true, unique: true, index: true },
    orderNumber: { type: String, required: true, index: true },
    tenantId: { type: String, required: true, index: true },
    status: { type: String, default: 'OPEN', index: true },
    offeredAt: { type: String },
    expiresAt: { type: String },
    assignedPartnerId: { type: String, index: true },
    updatedAt: { type: String }
  },
  { collection: 'dispatch_offers', strict: false }
);

export const DispatchOfferModel: Model<any> =
  mongoose.models.DispatchOffer ||
  mongoose.model('DispatchOffer', DispatchOfferSchema);

const ACTIVE_SHIPMENT_STATUSES = new Set([
  'ASSIGNED',
  'PICKED_UP',
  'IN_TRANSIT',
  'OUT_FOR_DELIVERY'
]);

const TERMINAL_SHIPMENT_STATUSES = new Set([
  'DELIVERED',
  'COMPLETED',
  'RETURNED',
  'CANCELLED'
]);

function getDefaultOfferTtlMs(): number {
  const configured = Number(process.env.DISPATCH_OFFER_TTL_MINUTES || 15);
  if (!Number.isFinite(configured) || configured <= 0) {
    return 15 * 60 * 1000;
  }
  return configured * 60 * 1000;
}

function stripMongo(doc: any): DispatchOfferRecord {
  const copy = { ...doc };
  delete copy._id;
  delete copy.__v;
  if (!Array.isArray(copy.rejectedBy)) copy.rejectedBy = [];
  return copy as DispatchOfferRecord;
}

class DeliveryDispatchOfferService {
  private readonly logger = new Logger(DeliveryDispatchOfferService.name);
  private readonly memoryOffers = new Map<string, DispatchOfferRecord>();
  private readonly claimLocks = new Map<string, Promise<void>>();

  private isDbConnected(): boolean {
    return mongoose.connection.readyState === 1;
  }

  /**
   * Serializes concurrent accept/reject mutations per vendorOrderId so two
   * riders clicking Accept simultaneously never overwrite each other.
   */
  async withClaimLock<T>(vendorOrderId: string, fn: () => Promise<T>): Promise<T> {
    const key = String(vendorOrderId || '').trim();
    const prev = this.claimLocks.get(key) || Promise.resolve();
    let release!: () => void;
    const gate = new Promise<void>((resolve) => {
      release = resolve;
    });
    const chained = prev.then(() => gate);
    this.claimLocks.set(key, chained);

    await prev;
    try {
      return await fn();
    } finally {
      release();
      if (this.claimLocks.get(key) === chained) {
        this.claimLocks.delete(key);
      }
    }
  }

  async findByVendorOrderId(vendorOrderId: string): Promise<DispatchOfferRecord | null> {
    const cached = this.memoryOffers.get(vendorOrderId);
    if (cached) return cached;
    if (this.isDbConnected()) {
      try {
        const doc = await DispatchOfferModel.findOne({ vendorOrderId }).lean().exec();
        if (doc) {
          const clean = stripMongo(doc);
          this.memoryOffers.set(vendorOrderId, clean);
          return clean;
        }
      } catch (err: any) {
        this.logger.warn(`findByVendorOrderId lookup failed: ${err.message}`);
      }
    }
    return null;
  }

  getCachedOffer(vendorOrderId: string): DispatchOfferRecord | null {
    return this.memoryOffers.get(vendorOrderId) || null;
  }

  private async saveOffer(offer: DispatchOfferRecord): Promise<DispatchOfferRecord> {
    this.memoryOffers.set(offer.vendorOrderId, offer);
    if (this.isDbConnected()) {
      try {
        await DispatchOfferModel.findOneAndUpdate(
          { vendorOrderId: offer.vendorOrderId },
          { $set: offer },
          { upsert: true, new: true }
        ).exec();
      } catch (err: any) {
        this.logger.warn(`saveOffer failed: ${err.message}`);
      }
    }
    return offer;
  }

  async ensureOfferOpen(
    vo: {
      id: string;
      orderNumber: string;
      status?: string;
      readyForPickupAt?: string;
      readyForDispatchAt?: string;
      updatedAt?: string;
    },
    tenantId: string,
    eligiblePartnerIds: string[] = [],
    options?: { forceResetExpiry?: boolean }
  ): Promise<DispatchOfferRecord> {
    const existing = await this.findByVendorOrderId(vo.id);
    const nowMs = Date.now();
    const nowIso = new Date(nowMs).toISOString();

    if (existing && !options?.forceResetExpiry) {
      if (existing.status === 'OPEN') {
        const refreshed = await this.refreshExpiryIfElapsed(existing);
        if (eligiblePartnerIds.length > 0 && refreshed.status === 'OPEN') {
          const merged = Array.from(
            new Set([...(refreshed.eligiblePartnerIdsNotified || []), ...eligiblePartnerIds])
          );
          if (merged.length !== (refreshed.eligiblePartnerIdsNotified || []).length) {
            refreshed.eligiblePartnerIdsNotified = merged;
            refreshed.updatedAt = nowIso;
            await this.saveOffer(refreshed);
          }
        }
        return refreshed;
      }
      return existing;
    }

    const offeredAt =
      vo.readyForPickupAt || vo.readyForDispatchAt || nowIso;
    const expiresAt = new Date(nowMs + getDefaultOfferTtlMs()).toISOString();

    const record: DispatchOfferRecord = {
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      tenantId,
      status: 'OPEN',
      offeredAt,
      expiresAt,
      eligiblePartnerIdsNotified: Array.from(new Set(eligiblePartnerIds)),
      rejectedBy: existing?.rejectedBy || [],
      updatedAt: nowIso
    };
    return this.saveOffer(record);
  }

  async refreshExpiryIfElapsed(
    offer: DispatchOfferRecord
  ): Promise<DispatchOfferRecord> {
    if (offer.status !== 'OPEN' || !offer.expiresAt) {
      return offer;
    }
    const expMs = Date.parse(offer.expiresAt);
    if (!Number.isFinite(expMs) || Date.now() <= expMs) {
      return offer;
    }

    const nowIso = new Date().toISOString();
    const updated: DispatchOfferRecord = {
      ...offer,
      status: 'EXPIRED',
      expiredAt: nowIso,
      updatedAt: nowIso
    };
    await this.saveOffer(updated);

    const payload = {
      vendorOrderId: updated.vendorOrderId,
      orderNumber: updated.orderNumber,
      expiredAt: nowIso
    };
    realtimeBus.emitToAdmin('delivery.request.expired', payload, updated.tenantId);
    for (const pid of updated.eligiblePartnerIdsNotified || []) {
      realtimeBus.emitToDeliveryPartner(
        pid,
        'delivery.request.expired',
        payload,
        updated.tenantId
      );
    }

    return updated;
  }

  async markAssigned(
    vendorOrderId: string,
    orderNumber: string,
    tenantId: string,
    partnerId: string
  ): Promise<{ offer: DispatchOfferRecord; otherPartnerIds: string[] }> {
    const existing = await this.findByVendorOrderId(vendorOrderId);
    const nowIso = new Date().toISOString();
    const otherPartnerIds = (existing?.eligiblePartnerIdsNotified || []).filter(
      (id) => id !== partnerId
    );

    const updated: DispatchOfferRecord = {
      vendorOrderId,
      orderNumber,
      tenantId,
      status: 'ASSIGNED',
      offeredAt: existing?.offeredAt || nowIso,
      expiresAt: existing?.expiresAt,
      assignedPartnerId: partnerId,
      assignedAt: nowIso,
      eligiblePartnerIdsNotified: existing?.eligiblePartnerIdsNotified || [partnerId],
      rejectedBy: existing?.rejectedBy || [],
      updatedAt: nowIso
    };

    await this.saveOffer(updated);
    return { offer: updated, otherPartnerIds };
  }

  async recordPartnerRejection(
    vo: { id: string; orderNumber: string; readyForPickupAt?: string; readyForDispatchAt?: string },
    tenantId: string,
    partnerId: string,
    reason?: string
  ): Promise<DispatchOfferRecord> {
    const offer = await this.ensureOfferOpen(vo, tenantId, [partnerId]);
    if (offer.status === 'ASSIGNED') {
      throw new ConflictException(
        'Cannot reject this delivery request because it has already been assigned.'
      );
    }
    if (offer.status === 'CANCELLED') {
      throw new ConflictException('This delivery request has already been cancelled.');
    }
    if (offer.status === 'EXPIRED') {
      throw new ConflictException('This delivery request has already expired.');
    }
    if (offer.rejectedBy.some((r) => r.partnerId === partnerId)) {
      throw new ConflictException('You have already rejected this delivery request.');
    }

    const nowIso = new Date().toISOString();
    const updated: DispatchOfferRecord = {
      ...offer,
      rejectedBy: [
        ...offer.rejectedBy,
        {
          partnerId,
          rejectedAt: nowIso,
          reason: reason?.trim() || undefined
        }
      ],
      updatedAt: nowIso
    };
    await this.saveOffer(updated);

    const payload = {
      vendorOrderId: updated.vendorOrderId,
      orderNumber: updated.orderNumber,
      partnerId,
      rejectedAt: nowIso,
      reason: reason?.trim() || null
    };
    realtimeBus.emitToDeliveryPartner(partnerId, 'delivery.request.rejected', payload, tenantId);
    realtimeBus.emitToAdmin('delivery.request.rejected', payload, tenantId);

    return updated;
  }

  async handleOrderCancelled(
    vo: { id: string; orderNumber: string; tenantId?: string },
    reason?: string
  ): Promise<void> {
    const tenantId = vo.tenantId || 'tenant-buildora-blr';
    const existing = await this.findByVendorOrderId(vo.id);
    const nowIso = new Date().toISOString();

    const affectedPartnerIds = new Set<string>(existing?.eligiblePartnerIdsNotified || []);
    if (existing?.assignedPartnerId) affectedPartnerIds.add(existing.assignedPartnerId);

    let releasedPartnerId: string | undefined;

    for (const s of dbStore.shipments || []) {
      if (s.vendorOrderId !== vo.id && s.orderNumber !== vo.orderNumber) continue;
      if (vo.id && s.vendorOrderId && s.vendorOrderId !== vo.id) continue;
      const st = String(s.status || '').toUpperCase();
      if (TERMINAL_SHIPMENT_STATUSES.has(st)) continue;

      if (s.partnerId) {
        affectedPartnerIds.add(s.partnerId);
        if (st === 'ASSIGNED') {
          releasedPartnerId = s.partnerId;
        }
      }
      (s as any).status = 'CANCELLED';
      s.updatedAt = nowIso;
      s.trackingEvents = Array.isArray(s.trackingEvents) ? s.trackingEvents : [];
      s.trackingEvents.push({
        status: 'CANCELLED' as any,
        title: 'Assignment Cancelled',
        location: s.pickupAddress,
        description: reason || 'Order cancelled prior to delivery handover.',
        timestamp: nowIso,
        actor: 'System'
      });
      await platformPersistenceService.upsert(PlatformShipmentModel, s);
    }

    const assign =
      companyAdminDataService.dispatchAssignments.get(vo.id) ||
      companyAdminDataService.dispatchAssignments.get(vo.orderNumber);
    if (assign && (!assign.vendorOrderId || assign.vendorOrderId === vo.id)) {
      assign.status = 'CANCELLED';
      assign.updatedAt = nowIso;
      void companyAdminPersistenceService.upsert(DispatchAssignmentModel, assign);
    }

    const offer: DispatchOfferRecord = {
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      tenantId,
      status: 'CANCELLED',
      offeredAt: existing?.offeredAt || nowIso,
      expiresAt: existing?.expiresAt,
      assignedPartnerId: existing?.assignedPartnerId,
      cancelledAt: nowIso,
      cancellationReason: reason?.trim() || 'Fulfilment cancelled.',
      eligiblePartnerIdsNotified: Array.from(affectedPartnerIds),
      rejectedBy: existing?.rejectedBy || [],
      updatedAt: nowIso
    };
    await this.saveOffer(offer);

    if (releasedPartnerId) {
      const remainingActive = (dbStore.shipments || []).filter(
        (s) =>
          s.partnerId === releasedPartnerId &&
          ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
      ).length;
      const partner = await deliveryPartnerPersistenceService.findById(releasedPartnerId);
      if (partner && partner.availabilityStatus !== 'OFFLINE' && remainingActive === 0) {
        await deliveryPartnerPersistenceService.updatePartner(partner.id, {
          availabilityStatus: 'ONLINE',
          availabilityUpdatedAt: nowIso
        });
        realtimeBus.emitToDeliveryPartner(
          partner.id,
          'delivery_partner.availability.updated',
          {
            partnerId: partner.id,
            availabilityStatus: 'ONLINE',
            isOnline: true,
            activeCount: 0,
            updatedAt: nowIso
          },
          tenantId
        );
      }
    }

    const eventPayload = {
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      status: 'CANCELLED',
      reason: reason?.trim() || 'Order cancelled.',
      cancelledAt: nowIso
    };
    realtimeBus.emitToAdmin('delivery.request.cancelled', eventPayload, tenantId);
    for (const pid of affectedPartnerIds) {
      realtimeBus.emitToDeliveryPartner(
        pid,
        'delivery.request.cancelled',
        eventPayload,
        tenantId
      );
    }
  }

  /** Test helper to override offer TTL timestamp cleanly without bypassing validation. */
  async setOfferExpiresAtForTest(vendorOrderId: string, expiresAtIso: string): Promise<void> {
    const existing = await this.findByVendorOrderId(vendorOrderId);
    if (!existing) return;
    await this.saveOffer({
      ...existing,
      expiresAt: expiresAtIso,
      updatedAt: new Date().toISOString()
    });
  }

  async deleteOfferForTest(vendorOrderId: string): Promise<void> {
    this.memoryOffers.delete(vendorOrderId);
    if (this.isDbConnected()) {
      await DispatchOfferModel.deleteOne({ vendorOrderId }).exec();
    }
  }
}

export const deliveryDispatchOfferService = new DeliveryDispatchOfferService();
