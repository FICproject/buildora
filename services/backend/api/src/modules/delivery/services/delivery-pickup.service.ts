import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import * as crypto from 'crypto';
import { ShipmentRecord } from '@buildora/types';
import {
  PlatformShipmentModel,
  PlatformSupportTicketModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { dbStore } from '../../../database/store';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { storageService } from '../../vendors/services/storage.service';

export const PICKUP_ISSUE_CATEGORIES = [
  'MISSING_ITEM',
  'QUANTITY_MISMATCH',
  'DAMAGED_PACKAGING',
  'WRONG_ITEM',
  'PACKAGE_COUNT_MISMATCH',
  'OTHER_DISCREPANCY',
] as const;

export type PickupIssueCategory = (typeof PICKUP_ISSUE_CATEGORIES)[number];

export interface PickupEvidenceRecord {
  id: string;
  vendorOrderId: string;
  orderNumber: string;
  partnerId: string;
  tenantId: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  storageProvider: 'S3' | 'LOCAL_OBJECT_STORAGE';
  uploadedAt: string;
}

class DeliveryPickupService {
  private readonly evidenceById = new Map<string, PickupEvidenceRecord>();

  async markArrivedAtPickup(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string },
    payload: { lat?: number; lng?: number; note?: string }
  ): Promise<{ alreadyArrived: boolean; arrivedAt: string }> {
    const existingArrived = (shipment as any).arrivedAtPickupAt as
      | string
      | undefined;
    if (existingArrived) {
      return { alreadyArrived: true, arrivedAt: existingArrived };
    }

    const nowIso = new Date().toISOString();
    (shipment as any).arrivedAtPickupAt = nowIso;
    if (
      typeof payload.lat === 'number' &&
      Number.isFinite(payload.lat) &&
      typeof payload.lng === 'number' &&
      Number.isFinite(payload.lng)
    ) {
      (shipment as any).arrivedPickupCoords = {
        lat: payload.lat,
        lng: payload.lng,
        capturedAt: nowIso,
      };
    }
    shipment.updatedAt = nowIso;
    shipment.trackingEvents = Array.isArray(shipment.trackingEvents)
      ? shipment.trackingEvents
      : [];
    shipment.trackingEvents.push({
      status: shipment.status,
      title: 'Arrived at Vendor Pickup Location',
      location: shipment.pickupWarehouseName || shipment.pickupAddress,
      description:
        payload.note?.trim() ||
        `${actor.name} arrived at ${shipment.pickupWarehouseName || 'vendor warehouse'} for goods verification.`,
      timestamp: nowIso,
      actor: actor.name,
    });
    await platformPersistenceService.upsert(PlatformShipmentModel, shipment);

    const eventData = {
      orderNumber: vo.orderNumber,
      vendorOrderId: vo.id,
      shipmentId: shipment.id,
      partnerId: actor.id,
      assignmentStatus: shipment.status,
      arrivedAtPickupAt: nowIso,
    };
    realtimeBus.emitToDeliveryPartner(
      actor.id,
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );
    realtimeBus.emitToAdmin('delivery.assignment.updated', eventData, actor.tenantId);
    realtimeBus.emitToVendor(
      vo.vendorId,
      'order.status.updated',
      {
        orderId: vo.id,
        orderNumber: vo.orderNumber,
        status: vo.status,
        arrivedAtPickupAt: nowIso,
      },
      actor.tenantId
    );

    return { alreadyArrived: false, arrivedAt: nowIso };
  }

  async uploadPickupEvidence(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; tenantId: string },
    file: { buffer: Buffer; originalname: string; mimetype: string }
  ): Promise<PickupEvidenceRecord> {
    if (!file || !file.buffer) {
      throw new BadRequestException('Evidence file is required.');
    }
    const stored = await storageService.uploadPartnerKycDocument(
      file.buffer,
      file.originalname || 'pickup-evidence.jpg',
      file.mimetype || 'image/jpeg'
    );
    const id = `dpevid-${Date.now()}-${crypto.randomInt(100, 999)}`;
    const record: PickupEvidenceRecord = {
      id,
      vendorOrderId: vo.id,
      orderNumber: vo.orderNumber,
      partnerId: actor.id,
      tenantId: actor.tenantId,
      fileName: stored.fileName,
      mimeType: stored.mimeType,
      fileSize: stored.fileSize,
      storageKey: stored.storageKey,
      storageProvider: stored.storageProvider,
      uploadedAt: stored.uploadedAt,
    };
    this.evidenceById.set(id, record);
    return record;
  }

  getAuthorizedEvidence(
    evidenceId: string,
    vendorOrderId: string,
    actor: { role: 'ADMIN' | 'DELIVERY_PARTNER'; id: string; tenantId: string }
  ): PickupEvidenceRecord {
    const rec = this.evidenceById.get(evidenceId);
    if (!rec || rec.vendorOrderId !== vendorOrderId || rec.tenantId !== actor.tenantId) {
      throw new NotFoundException('Pickup evidence file not found.');
    }
    if (actor.role === 'DELIVERY_PARTNER' && rec.partnerId !== actor.id) {
      throw new ForbiddenException(
        'You are not authorized to access another partner’s pickup evidence.'
      );
    }
    return rec;
  }

  async reportPickupIssue(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string },
    payload: {
      category?: string;
      description?: string;
      evidenceIds?: string[];
      idempotencyKey?: string;
    }
  ) {
    const rawCat = String(payload.category || '').trim().toUpperCase();
    if (!PICKUP_ISSUE_CATEGORIES.includes(rawCat as PickupIssueCategory)) {
      throw new BadRequestException(
        `Invalid pickup issue category. Allowed: ${PICKUP_ISSUE_CATEGORIES.join(', ')}`
      );
    }
    const cleanDesc = String(payload.description || '').trim();
    if (cleanDesc.length < 5) {
      throw new BadRequestException(
        'Please enter a clear issue description (at least 5 characters).'
      );
    }

    const dupExisting = (dbStore.tickets as any[]).find(
      (t) =>
        t.source === 'DELIVERY_PARTNER' &&
        t.vendorOrderId === vo.id &&
        t.partnerId === actor.id &&
        (payload.idempotencyKey
          ? t.idempotencyKey === payload.idempotencyKey
          : t.pickupIssueCategory === rawCat && t.status !== 'CLOSED' && t.status !== 'RESOLVED')
    );
    if (dupExisting) {
      throw new ConflictException(
        'This pickup discrepancy has already been reported for this assignment.'
      );
    }

    const attachments: Array<{
      id: string;
      fileName: string;
      mimeType: string;
      fileSize: number;
    }> = [];
    for (const eid of Array.isArray(payload.evidenceIds) ? payload.evidenceIds : []) {
      const ev = this.evidenceById.get(String(eid || '').trim());
      if (!ev || ev.vendorOrderId !== vo.id || ev.partnerId !== actor.id) {
        throw new ForbiddenException(
          'Referenced pickup evidence does not belong to this assignment.'
        );
      }
      attachments.push({
        id: ev.id,
        fileName: ev.fileName,
        mimeType: ev.mimeType,
        fileSize: ev.fileSize,
      });
    }

    const nowIso = new Date().toISOString();
    const ticketId = `dptkt-${Date.now()}-${crypto.randomInt(100, 999)}`;
    const ticketNumber = `PKP-${new Date().getFullYear()}-${crypto.randomInt(1000, 9999)}`;
    const ticket: any = {
      id: ticketId,
      ticketNumber,
      source: 'DELIVERY_PARTNER',
      tenantId: actor.tenantId,
      partnerId: actor.id,
      partnerName: actor.name,
      vendorId: vo.vendorId,
      vendorOrderId: vo.id,
      orderId: vo.orderNumber,
      orderNumber: vo.orderNumber,
      shipmentId: shipment.id,
      category: 'DELIVERY',
      pickupIssueCategory: rawCat,
      priority: rawCat === 'MISSING_ITEM' || rawCat === 'WRONG_ITEM' ? 'HIGH' : 'MEDIUM',
      subject: `Pickup Discrepancy (${rawCat.replace(/_/g, ' ')}) #${vo.orderNumber}`,
      description: cleanDesc,
      status: 'OPEN',
      attachments,
      idempotencyKey: payload.idempotencyKey?.trim() || undefined,
      createdAt: nowIso,
      updatedAt: nowIso,
      messages: [
        {
          sender: 'DELIVERY_PARTNER',
          message: cleanDesc,
          timestamp: nowIso,
          ...(attachments.length > 0 ? { attachments } : {}),
        },
      ],
    };

    dbStore.tickets.unshift(ticket);
    await platformPersistenceService.upsert(PlatformSupportTicketModel, ticket);

    shipment.trackingEvents = Array.isArray(shipment.trackingEvents)
      ? shipment.trackingEvents
      : [];
    shipment.trackingEvents.push({
      status: shipment.status,
      title: `Pickup Discrepancy Reported (${rawCat.replace(/_/g, ' ')})`,
      location: shipment.pickupWarehouseName || shipment.pickupAddress,
      description: `${ticketNumber}: ${cleanDesc}`,
      timestamp: nowIso,
      actor: actor.name,
    });
    shipment.updatedAt = nowIso;
    await platformPersistenceService.upsert(PlatformShipmentModel, shipment);

    await platformNotificationService.dispatch({
      tenantId: actor.tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Pickup Issue Reported #${vo.orderNumber}`,
      message: `${actor.name} reported ${rawCat.replace(/_/g, ' ')} at ${shipment.pickupWarehouseName || 'vendor bay'}: ${cleanDesc}`,
      severity: 'WARNING',
      actionUrl: '/delivery',
      metadata: {
        ticketId,
        ticketNumber,
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
      },
    });
    await platformNotificationService.dispatch({
      tenantId: actor.tenantId,
      recipientRole: 'VENDOR',
      recipientId: vo.vendorId,
      type: 'ORDER',
      title: `Pickup Discrepancy #${vo.orderNumber}`,
      message: `Delivery Partner (${actor.name}) flagged ${rawCat.replace(/_/g, ' ')}: ${cleanDesc}`,
      severity: 'WARNING',
      actionUrl: '/orders',
      metadata: {
        ticketId,
        ticketNumber,
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
      },
    });

    const eventData = {
      orderNumber: vo.orderNumber,
      vendorOrderId: vo.id,
      shipmentId: shipment.id,
      partnerId: actor.id,
      issue: this.sanitizeIssue(ticket),
    };
    realtimeBus.emitToDeliveryPartner(
      actor.id,
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );
    realtimeBus.emitToAdmin('delivery.assignment.updated', eventData, actor.tenantId);

    return this.sanitizeIssue(ticket);
  }

  listIssuesForVendorOrder(vendorOrderId: string, partnerId?: string) {
    return (dbStore.tickets as any[])
      .filter(
        (t) =>
          t.source === 'DELIVERY_PARTNER' &&
          t.vendorOrderId === vendorOrderId &&
          (!partnerId || t.partnerId === partnerId)
      )
      .map((t) => this.sanitizeIssue(t));
  }

  private sanitizeIssue(t: any) {
    return {
      ticketId: t.id,
      ticketNumber: t.ticketNumber,
      category: t.pickupIssueCategory || t.category,
      description: t.description,
      status: t.status,
      evidenceFileNames: Array.isArray(t.attachments)
        ? t.attachments.map((a: any) => String(a.fileName || ''))
        : [],
      createdAt: t.createdAt,
    };
  }

  async deleteTestData(vendorOrderId: string) {
    for (const [id, rec] of this.evidenceById.entries()) {
      if (rec.vendorOrderId === vendorOrderId) {
        await storageService.deletePartnerDocumentFile(rec.storageKey);
        this.evidenceById.delete(id);
      }
    }
    for (let i = dbStore.tickets.length - 1; i >= 0; i--) {
      if ((dbStore.tickets[i] as any)?.vendorOrderId === vendorOrderId) {
        dbStore.tickets.splice(i, 1);
      }
    }
  }
}

export const deliveryPickupService = new DeliveryPickupService();
