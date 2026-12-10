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
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService
} from '../../delivery-partners/services/delivery-partner-persistence.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus, RealtimeEventName } from '../../realtime/realtime-bus';
import {
  OrderLoadRequirements,
  PartnerEligibilityResult,
  vehicleEligibilityService
} from './vehicle-eligibility.service';

export type DispatchOfferStatus = 'OPEN' | 'ASSIGNED' | 'EXPIRED' | 'CANCELLED';

export type AssignmentWorkflowState =
  | 'PENDING_ASSIGNMENT'
  | 'SEARCHING_PARTNER'
  | 'REQUEST_SENT'
  | 'ACCEPTED'
  | 'REJECTED'
  | 'REQUEST_EXPIRED'
  | 'ASSIGNED'
  | 'PICKED_UP'
  | 'IN_TRANSIT'
  | 'DELIVERED'
  | 'NO_PARTNER_AVAILABLE'
  | 'CANCELLED';

export interface DispatchOfferRejectionEntry {
  partnerId: string;
  rejectedAt: string;
  reason?: string;
}

export interface AssignmentHistoryEntry {
  timestamp: string;
  state: AssignmentWorkflowState;
  partnerId?: string;
  note: string;
}

export interface DispatchOfferRecord {
  vendorOrderId: string;
  orderNumber: string;
  tenantId: string;
  status: DispatchOfferStatus;
  assignmentState?: AssignmentWorkflowState;
  offeredAt: string;
  expiresAt?: string;
  expiredAt?: string;
  assignedPartnerId?: string;
  assignedAt?: string;
  cancelledAt?: string;
  cancellationReason?: string;
  eligiblePartnerIdsNotified?: string[];
  rankedPartnerIds?: string[];
  currentTargetPartnerId?: string;
  attemptCount?: number;
  maxRetryAttempts?: number;
  requiresManualReview?: boolean;
  manualReviewReason?: string;
  loadSummary?: {
    totalWeightKg: number;
    packageCount: number;
    maxItemLengthCm: number;
    maxItemWidthCm: number;
    maxItemHeightCm: number;
    categories: string[];
  };
  assignmentHistory?: AssignmentHistoryEntry[];
  rejectedBy: DispatchOfferRejectionEntry[];
  updatedAt: string;
}

export interface RankedPartnerCandidate {
  partner: DeliveryPartnerProfileRecord;
  eligibility: PartnerEligibilityResult;
  distanceKm?: number;
  activeWorkloadCount: number;
  rankingScore: number;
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
  const sec = Number(process.env.DISPATCH_REQUEST_WINDOW_SECONDS || 0);
  if (Number.isFinite(sec) && sec > 0) {
    return sec * 1000;
  }
  const configured = Number(process.env.DISPATCH_OFFER_TTL_MINUTES || 15);
  if (!Number.isFinite(configured) || configured <= 0) {
    return 15 * 60 * 1000;
  }
  return configured * 60 * 1000;
}

function getDefaultMaxRetryAttempts(): number {
  const configured = Number(process.env.DISPATCH_MAX_RETRY_ATTEMPTS || 5);
  if (!Number.isFinite(configured) || configured < 1) {
    return 5;
  }
  return Math.min(20, Math.floor(configured));
}

function haversineDistanceKm(
  lat1?: number,
  lng1?: number,
  lat2?: number,
  lng2?: number
): number | undefined {
  if (
    !Number.isFinite(lat1) ||
    !Number.isFinite(lng1) ||
    !Number.isFinite(lat2) ||
    !Number.isFinite(lng2)
  ) {
    return undefined;
  }
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const R = 6371;
  const dLat = toRad((lat2 as number) - (lat1 as number));
  const dLon = toRad((lng2 as number) - (lng1 as number));
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1 as number)) *
      Math.cos(toRad(lat2 as number)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Number((R * c).toFixed(2));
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

  async listOffers(tenantId?: string): Promise<DispatchOfferRecord[]> {
    const map = new Map<string, DispatchOfferRecord>();
    for (const o of this.memoryOffers.values()) {
      if (!tenantId || o.tenantId === tenantId) {
        map.set(o.vendorOrderId, o);
      }
    }
    if (this.isDbConnected()) {
      const query: any = tenantId ? { tenantId } : {};
      const docs = await DispatchOfferModel.find(query).lean().exec();
      for (const d of docs) {
        const stripped = stripMongo(d);
        map.set(stripped.vendorOrderId, stripped);
        this.memoryOffers.set(stripped.vendorOrderId, stripped);
      }
    }
    return Array.from(map.values()).sort(
      (a, b) => Date.parse(b.updatedAt || b.offeredAt) - Date.parse(a.updatedAt || a.offeredAt)
    );
  }

  getActiveWorkloadCount(partnerId: string): number {
    return (dbStore.shipments || []).filter(
      (s) =>
        s.partnerId === partnerId &&
        ACTIVE_SHIPMENT_STATUSES.has(String(s.status || '').toUpperCase())
    ).length;
  }

  rankEligiblePartners(
    partners: DeliveryPartnerProfileRecord[],
    load: OrderLoadRequirements,
    options?: {
      rejectedPartnerIds?: Set<string>;
      pickupLat?: number;
      pickupLng?: number;
      includeOffline?: boolean;
    }
  ): {
    ranked: RankedPartnerCandidate[];
    ineligible: Array<{ partnerId: string; fullName: string; vehicleType?: string; reasons: string[] }>;
  } {
    const rejectedSet = options?.rejectedPartnerIds || new Set<string>();
    const ranked: RankedPartnerCandidate[] = [];
    const ineligible: Array<{
      partnerId: string;
      fullName: string;
      vehicleType?: string;
      reasons: string[];
    }> = [];

    for (const partner of partners) {
      if (rejectedSet.has(partner.id)) {
        ineligible.push({
          partnerId: partner.id,
          fullName: partner.fullName,
          vehicleType: partner.vehicleDetails?.vehicleType,
          reasons: ['Partner previously rejected this delivery request.']
        });
        continue;
      }

      if (!options?.includeOffline && partner.availabilityStatus === 'OFFLINE') {
        ineligible.push({
          partnerId: partner.id,
          fullName: partner.fullName,
          vehicleType: partner.vehicleDetails?.vehicleType,
          reasons: ['Partner is currently offline.']
        });
        continue;
      }

      const activeWorkloadCount = this.getActiveWorkloadCount(partner.id);
      const eligibility = vehicleEligibilityService.evaluatePartnerEligibility(
        partner,
        load,
        activeWorkloadCount
      );

      if (!eligibility.eligible) {
        ineligible.push({
          partnerId: partner.id,
          fullName: partner.fullName,
          vehicleType: partner.vehicleDetails?.vehicleType,
          reasons: eligibility.reasons
        });
        continue;
      }

      const pAny = partner as any;
      const distanceKm = haversineDistanceKm(
        options?.pickupLat,
        options?.pickupLng,
        Number(pAny.currentLat ?? pAny.latitude),
        Number(pAny.currentLng ?? pAny.longitude)
      );

      // Combine suitability (capacity fit + workload), distance, and fair rotation
      const distanceBonus =
        distanceKm !== undefined ? Math.max(0, 30 - Math.min(30, distanceKm * 1.5)) : 10;
      const lastAssignedMs = pAny.lastAssignedAt ? Date.parse(String(pAny.lastAssignedAt)) : 0;
      const idleMinutes =
        lastAssignedMs > 0 ? Math.min(120, Math.max(0, (Date.now() - lastAssignedMs) / 60000)) : 60;
      const rotationBonus = idleMinutes * 0.25;
      const onlineBonus = partner.availabilityStatus === 'ONLINE' ? 15 : 0;

      const rankingScore = Number(
        (eligibility.suitabilityScore + distanceBonus + rotationBonus + onlineBonus).toFixed(2)
      );

      ranked.push({
        partner,
        eligibility,
        distanceKm,
        activeWorkloadCount,
        rankingScore
      });
    }

    ranked.sort((a, b) => b.rankingScore - a.rankingScore);
    return { ranked, ineligible };
  }

  async initiateRankedDispatch(
    vo: {
      id: string;
      orderNumber: string;
      tenantId?: string;
      readyForPickupAt?: string;
      readyForDispatchAt?: string;
      pickupLat?: number;
      pickupLng?: number;
      vendorName?: string;
    },
    load: OrderLoadRequirements,
    partners: DeliveryPartnerProfileRecord[],
    options?: { allowManualReviewBypass?: boolean; forceReset?: boolean }
  ): Promise<{
    offer: DispatchOfferRecord;
    ranked: RankedPartnerCandidate[];
    ineligible: Array<{ partnerId: string; fullName: string; vehicleType?: string; reasons: string[] }>;
  }> {
    const tenantId = vo.tenantId || 'tenant-buildora-blr';
    return this.withClaimLock(vo.id, async () => {
      const existing = await this.findByVendorOrderId(vo.id);
      if (
        existing &&
        !options?.forceReset &&
        (existing.status === 'ASSIGNED' || existing.status === 'CANCELLED')
      ) {
        return { offer: existing, ranked: [], ineligible: [] };
      }

      const nowMs = Date.now();
      const nowIso = new Date(nowMs).toISOString();
      const rejectedSet = new Set((existing?.rejectedBy || []).map((r) => r.partnerId));
      const { ranked, ineligible } = this.rankEligiblePartners(partners, load, {
        rejectedPartnerIds: rejectedSet,
        pickupLat: vo.pickupLat,
        pickupLng: vo.pickupLng
      });

      const loadSummary = {
        totalWeightKg: load.totalWeightKg,
        packageCount: load.packageCount,
        maxItemLengthCm: load.maxItemLengthCm,
        maxItemWidthCm: load.maxItemWidthCm,
        maxItemHeightCm: load.maxItemHeightCm,
        categories: load.categories
      };
      const maxRetryAttempts = getDefaultMaxRetryAttempts();
      const history: AssignmentHistoryEntry[] = [...(existing?.assignmentHistory || [])];

      if (load.requiresManualReview && !options?.allowManualReviewBypass) {
        history.push({
          timestamp: nowIso,
          state: 'PENDING_ASSIGNMENT',
          note: load.manualReviewReason || 'Order weight/dimensions missing; requires Admin review.'
        });
        const record: DispatchOfferRecord = {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          tenantId,
          status: 'OPEN',
          assignmentState: 'PENDING_ASSIGNMENT',
          offeredAt: existing?.offeredAt || vo.readyForPickupAt || vo.readyForDispatchAt || nowIso,
          rankedPartnerIds: ranked.map((r) => r.partner.id),
          attemptCount: existing?.attemptCount || 0,
          maxRetryAttempts,
          requiresManualReview: true,
          manualReviewReason: load.manualReviewReason,
          loadSummary,
          assignmentHistory: history,
          eligiblePartnerIdsNotified: existing?.eligiblePartnerIdsNotified || [],
          rejectedBy: existing?.rejectedBy || [],
          updatedAt: nowIso
        };
        await this.saveOffer(record);
        this.notifyAdminEscalation(
          record,
          'Manual Review Required for Delivery Assignment',
          load.manualReviewReason ||
            `Order ${vo.orderNumber} is missing verified product weight/dimensions.`,
          'delivery.assignment.manual_review_required'
        );
        return { offer: record, ranked, ineligible };
      }

      if (ranked.length === 0) {
        history.push({
          timestamp: nowIso,
          state: 'NO_PARTNER_AVAILABLE',
          note: 'No eligible delivery partners available matching vehicle capacity and compliance rules.'
        });
        const record: DispatchOfferRecord = {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          tenantId,
          status: 'EXPIRED',
          assignmentState: 'NO_PARTNER_AVAILABLE',
          offeredAt: existing?.offeredAt || vo.readyForPickupAt || vo.readyForDispatchAt || nowIso,
          expiredAt: nowIso,
          rankedPartnerIds: [],
          attemptCount: existing?.attemptCount || 0,
          maxRetryAttempts,
          requiresManualReview: false,
          loadSummary,
          assignmentHistory: history,
          eligiblePartnerIdsNotified: existing?.eligiblePartnerIdsNotified || [],
          rejectedBy: existing?.rejectedBy || [],
          updatedAt: nowIso
        };
        await this.saveOffer(record);
        this.notifyAdminEscalation(
          record,
          'No Eligible Delivery Partner Available',
          `Order ${vo.orderNumber} (${load.totalWeightKg} kg) has no eligible delivery partner available.`,
          'delivery.assignment.no_partner_available'
        );
        return { offer: record, ranked, ineligible };
      }

      const top = ranked[0];
      const expiresAt = new Date(nowMs + getDefaultOfferTtlMs()).toISOString();
      const attemptCount = (existing?.attemptCount || 0) + 1;
      history.push({
        timestamp: nowIso,
        state: 'REQUEST_SENT',
        partnerId: top.partner.id,
        note: `Sent sequential delivery request #${attemptCount} to ${top.partner.fullName} (${top.partner.vehicleDetails?.vehicleType || 'Vehicle'}, score ${top.rankingScore}).`
      });

      const notified = Array.from(
        new Set([...(existing?.eligiblePartnerIdsNotified || []), top.partner.id])
      );
      const record: DispatchOfferRecord = {
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        tenantId,
        status: 'OPEN',
        assignmentState: 'REQUEST_SENT',
        offeredAt: existing?.offeredAt || vo.readyForPickupAt || vo.readyForDispatchAt || nowIso,
        expiresAt,
        rankedPartnerIds: ranked.map((r) => r.partner.id),
        currentTargetPartnerId: top.partner.id,
        attemptCount,
        maxRetryAttempts,
        requiresManualReview: false,
        loadSummary,
        assignmentHistory: history,
        eligiblePartnerIdsNotified: notified,
        rejectedBy: existing?.rejectedBy || [],
        updatedAt: nowIso
      };
      await this.saveOffer(record);
      this.notifyTargetedPartner(record, top, vo.vendorName);
      return { offer: record, ranked, ineligible };
    });
  }

  private notifyTargetedPartner(
    offer: DispatchOfferRecord,
    candidate: RankedPartnerCandidate | undefined,
    vendorName?: string
  ): void {
    if (!offer.currentTargetPartnerId) return;
    const payload = {
      vendorOrderId: offer.vendorOrderId,
      orderNumber: offer.orderNumber,
      partnerId: offer.currentTargetPartnerId,
      assignmentState: offer.assignmentState,
      attemptCount: offer.attemptCount || 1,
      expiresAt: offer.expiresAt,
      loadSummary: offer.loadSummary,
      distanceKm: candidate?.distanceKm,
      suitabilityScore: candidate?.eligibility.suitabilityScore
    };
    realtimeBus.emitToDeliveryPartner(
      offer.currentTargetPartnerId,
      'delivery.request.created',
      payload,
      offer.tenantId
    );
    realtimeBus.emitToAdmin('delivery.request.sent', payload, offer.tenantId);

    void platformNotificationService.dispatch({
      tenantId: offer.tenantId,
      recipientRole: 'DELIVERY_PARTNER',
      recipientId: offer.currentTargetPartnerId,
      type: 'ORDER',
      title: `New Delivery Request #${offer.orderNumber}`,
      message: `${vendorName || 'Vendor'} order (${offer.loadSummary?.totalWeightKg ?? 0} kg) is ready for pickup. Accept before timeout.`,
      severity: 'INFO',
      actionUrl: '/delivery-requests',
      metadata: {
        ...payload,
        dedupKey: `dp-req-${offer.vendorOrderId}-${offer.currentTargetPartnerId}-att-${offer.attemptCount || 1}`
      }
    });
  }

  private notifyAdminEscalation(
    offer: DispatchOfferRecord,
    title: string,
    message: string,
    realtimeEvent: RealtimeEventName
  ): void {
    realtimeBus.emitToAdmin(
      realtimeEvent,
      {
        vendorOrderId: offer.vendorOrderId,
        orderNumber: offer.orderNumber,
        assignmentState: offer.assignmentState,
        requiresManualReview: offer.requiresManualReview,
        manualReviewReason: offer.manualReviewReason,
        loadSummary: offer.loadSummary,
        attemptCount: offer.attemptCount,
        updatedAt: offer.updatedAt
      },
      offer.tenantId
    );
    void platformNotificationService.dispatch({
      tenantId: offer.tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'admin',
      type: 'SYSTEM',
      title,
      message,
      severity: 'WARNING',
      actionUrl: '/customers-logistics',
      metadata: {
        vendorOrderId: offer.vendorOrderId,
        orderNumber: offer.orderNumber,
        assignmentState: offer.assignmentState,
        dedupKey: `admin-disp-${offer.vendorOrderId}-${offer.assignmentState || 'ALERT'}`
      }
    });
  }

  async advanceToNextEligiblePartner(
    offer: DispatchOfferRecord,
    triggerState: 'REJECTED' | 'REQUEST_EXPIRED',
    reasonNote: string
  ): Promise<DispatchOfferRecord> {
    const nowMs = Date.now();
    const nowIso = new Date(nowMs).toISOString();
    const maxRetryAttempts = offer.maxRetryAttempts || getDefaultMaxRetryAttempts();
    const currentAttempts = offer.attemptCount || 1;
    const rejectedSet = new Set((offer.rejectedBy || []).map((r) => r.partnerId));
    if (offer.currentTargetPartnerId && triggerState === 'REQUEST_EXPIRED') {
      rejectedSet.add(offer.currentTargetPartnerId);
    }

    const history: AssignmentHistoryEntry[] = [
      ...(offer.assignmentHistory || []),
      {
        timestamp: nowIso,
        state: triggerState,
        partnerId: offer.currentTargetPartnerId,
        note: reasonNote
      }
    ];

    const allPartners = await deliveryPartnerPersistenceService.listByTenant(
      offer.tenantId
    );
    const nextCandidateId = (offer.rankedPartnerIds || []).find((pid) => {
      if (rejectedSet.has(pid)) return false;
      const p = allPartners.find((item) => item.id === pid);
      return p && p.availabilityStatus !== 'OFFLINE';
    });

    if (!nextCandidateId || currentAttempts >= maxRetryAttempts) {
      history.push({
        timestamp: nowIso,
        state: 'NO_PARTNER_AVAILABLE',
        note:
          currentAttempts >= maxRetryAttempts
            ? `Reached max retry attempts (${maxRetryAttempts}) without acceptance.`
            : 'All ranked eligible partners rejected or timed out.'
      });
      const exhausted: DispatchOfferRecord = {
        ...offer,
        status: 'EXPIRED',
        assignmentState: 'NO_PARTNER_AVAILABLE',
        currentTargetPartnerId: undefined,
        expiredAt: nowIso,
        assignmentHistory: history,
        updatedAt: nowIso
      };
      await this.saveOffer(exhausted);
      this.notifyAdminEscalation(
        exhausted,
        'Delivery Assignment Failed — No Partner Available',
        `Order ${exhausted.orderNumber} exhausted ${currentAttempts} dispatch attempt(s) with no partner accepting.`,
        'delivery.assignment.no_partner_available'
      );
      return exhausted;
    }

    const nextAttempt = currentAttempts + 1;
    const expiresAt = new Date(nowMs + getDefaultOfferTtlMs()).toISOString();
    const nextPartner = allPartners.find((p) => p.id === nextCandidateId);
    history.push({
      timestamp: nowIso,
      state: 'REQUEST_SENT',
      partnerId: nextCandidateId,
      note: `Auto-advanced to next eligible partner ${nextPartner?.fullName || nextCandidateId} (attempt #${nextAttempt}).`
    });

    const advanced: DispatchOfferRecord = {
      ...offer,
      status: 'OPEN',
      assignmentState: 'REQUEST_SENT',
      currentTargetPartnerId: nextCandidateId,
      attemptCount: nextAttempt,
      expiresAt,
      eligiblePartnerIdsNotified: Array.from(
        new Set([...(offer.eligiblePartnerIdsNotified || []), nextCandidateId])
      ),
      assignmentHistory: history,
      updatedAt: nowIso
    };
    await this.saveOffer(advanced);
    this.notifyTargetedPartner(advanced, undefined);
    return advanced;
  }

  async updateAssignmentLifecycleState(
    vendorOrderId: string,
    state: 'PICKED_UP' | 'IN_TRANSIT' | 'DELIVERED',
    note: string,
    partnerId?: string
  ): Promise<void> {
    const existing = await this.findByVendorOrderId(vendorOrderId);
    if (!existing) return;
    const nowIso = new Date().toISOString();
    await this.saveOffer({
      ...existing,
      assignmentState: state,
      assignmentHistory: [
        ...(existing.assignmentHistory || []),
        {
          timestamp: nowIso,
          state,
          partnerId: partnerId || existing.assignedPartnerId,
          note
        }
      ],
      updatedAt: nowIso
    });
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

    if (offer.rankedPartnerIds && offer.rankedPartnerIds.length > 0) {
      const timedOutPartnerId = offer.currentTargetPartnerId;
      if (timedOutPartnerId) {
        realtimeBus.emitToDeliveryPartner(
          timedOutPartnerId,
          'delivery.request.expired',
          {
            vendorOrderId: offer.vendorOrderId,
            orderNumber: offer.orderNumber,
            expiredAt: new Date().toISOString()
          },
          offer.tenantId
        );
      }
      return this.advanceToNextEligiblePartner(
        offer,
        'REQUEST_EXPIRED',
        `Request timed out for partner ${timedOutPartnerId || 'unknown'}.`
      );
    }

    const nowIso = new Date().toISOString();
    const updated: DispatchOfferRecord = {
      ...offer,
      status: 'EXPIRED',
      assignmentState: 'REQUEST_EXPIRED',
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
    const history: AssignmentHistoryEntry[] = [
      ...(existing?.assignmentHistory || []),
      {
        timestamp: nowIso,
        state: 'ASSIGNED',
        partnerId,
        note: `Order accepted and assigned to partner ${partnerId}.`
      }
    ];

    const updated: DispatchOfferRecord = {
      ...(existing || {}),
      vendorOrderId,
      orderNumber,
      tenantId,
      status: 'ASSIGNED',
      assignmentState: 'ASSIGNED',
      offeredAt: existing?.offeredAt || nowIso,
      expiresAt: existing?.expiresAt,
      assignedPartnerId: partnerId,
      currentTargetPartnerId: partnerId,
      assignedAt: nowIso,
      eligiblePartnerIdsNotified: existing?.eligiblePartnerIdsNotified || [partnerId],
      assignmentHistory: history,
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

    if (updated.rankedPartnerIds && updated.rankedPartnerIds.length > 0) {
      return this.advanceToNextEligiblePartner(
        updated,
        'REJECTED',
        `Partner ${partnerId} rejected${reason?.trim() ? `: ${reason.trim()}` : '.'}`
      );
    }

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
