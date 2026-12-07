import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  HttpException,
  HttpStatus,
  NotFoundException,
} from '@nestjs/common';
import * as crypto from 'crypto';
import { ShipmentRecord } from '@buildora/types';
import {
  PlatformOrderModel,
  PlatformShipmentModel,
  PlatformSupportTicketModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { dbStore } from '../../../database/store';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { storageService } from '../../vendors/services/storage.service';
import { rewardPointsService } from '../../rewards/reward-points.service';

export const FAILED_DELIVERY_CATEGORIES = [
  'CUSTOMER_UNAVAILABLE',
  'CUSTOMER_NOT_REACHABLE',
  'INCORRECT_ADDRESS',
  'CUSTOMER_REFUSED',
  'LOCATION_INACCESSIBLE',
  'VERIFICATION_FAILED',
  'PACKAGE_DAMAGED',
  'OTHER_ISSUE',
] as const;

export type FailedDeliveryCategory =
  (typeof FAILED_DELIVERY_CATEGORIES)[number];

export const MAX_DELIVERY_OTP_ATTEMPTS = 5;
const MAX_SIGNATURE_BYTES = 512 * 1024; // 512 KB cap for base64 PNG signature

export interface PodEvidenceRecord {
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

class DeliveryCustomerService {
  private readonly podEvidenceById = new Map<string, PodEvidenceRecord>();

  buildCapabilitiesPayload(
    shipment: ShipmentRecord | null,
    vo: any,
    actorId: string,
    isAssignedToPartner: boolean
  ) {
    const attemptsUsed = Number((shipment as any)?.deliveryOtpAttempts || 0);
    const otpRequired = Boolean(shipment?.deliveryOtp);
    const otpVerified = Boolean((shipment as any)?.deliveryOtpVerifiedAt);

    return {
      deliveryVerification: {
        otpRequired,
        otpVerified: isAssignedToPartner ? otpVerified : false,
        otpVerifiedAt: isAssignedToPartner
          ? ((shipment as any)?.deliveryOtpVerifiedAt as string | undefined) || null
          : null,
        otpAttemptsUsed: isAssignedToPartner ? attemptsUsed : 0,
        otpMaxAttempts: MAX_DELIVERY_OTP_ATTEMPTS,
        otpLocked: isAssignedToPartner && attemptsUsed >= MAX_DELIVERY_OTP_ATTEMPTS,
        qrSupported: false,
        qrNote:
          'Customer QR delivery verification is not configured on backend; 4-digit Site Handover OTP is used.',
      },
      podCapabilities: {
        photoSupported: true,
        photoRequired: false,
        signatureSupported: true,
        signatureRequired: false,
        recipientNameRequired: true,
      },
      failedDeliverySupported: true,
      failedDeliveryCategories: [...FAILED_DELIVERY_CATEGORIES],
      deliveryIssues: isAssignedToPartner
        ? this.listDeliveryIssuesForVendorOrder(vo.id, actorId)
        : [],
    };
  }

  private async handleInvalidOtpAttempt(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string }
  ): Promise<never> {
    const nextAttempts = Number((shipment as any).deliveryOtpAttempts || 0) + 1;
    (shipment as any).deliveryOtpAttempts = nextAttempts;
    shipment.updatedAt = new Date().toISOString();
    await platformPersistenceService.upsert(PlatformShipmentModel, shipment);

    if (nextAttempts >= MAX_DELIVERY_OTP_ATTEMPTS) {
      await platformNotificationService.dispatch({
        tenantId: actor.tenantId,
        recipientRole: 'ADMIN',
        recipientId: 'TENANT_ADMIN',
        type: 'ORDER',
        title: `Delivery OTP Locked #${vo.orderNumber}`,
        message: `${actor.name} exceeded ${MAX_DELIVERY_OTP_ATTEMPTS} invalid customer delivery OTP attempts for order #${vo.orderNumber}.`,
        severity: 'CRITICAL',
        actionUrl: '/orders',
        metadata: {
          vendorOrderId: vo.id,
          orderNumber: vo.orderNumber,
          partnerId: actor.id,
        },
      });
      throw new HttpException(
        `Maximum OTP verification attempts (${MAX_DELIVERY_OTP_ATTEMPTS}) exceeded. Report a failed verification or contact Dispatch Admin.`,
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const remaining = MAX_DELIVERY_OTP_ATTEMPTS - nextAttempts;
    throw new BadRequestException(
      `Invalid Customer Delivery OTP for order #${vo.orderNumber}. ${remaining} attempt(s) remaining.`
    );
  }

  async verifyDeliveryOtp(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string },
    rawOtp?: string
  ): Promise<{
    verified: boolean;
    alreadyVerified: boolean;
    verifiedAt: string;
    attemptsUsed: number;
  }> {
    const attemptsUsed = Number((shipment as any).deliveryOtpAttempts || 0);
    if (attemptsUsed >= MAX_DELIVERY_OTP_ATTEMPTS) {
      throw new HttpException(
        `Maximum OTP verification attempts (${MAX_DELIVERY_OTP_ATTEMPTS}) exceeded. Contact Dispatch Admin.`,
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const expected = String(shipment.deliveryOtp || '').trim();
    if (!expected) {
      throw new BadRequestException(
        `No customer delivery OTP is active for order #${vo.orderNumber}.`
      );
    }

    const submitted = String(rawOtp || '').trim();
    if (!/^\d{4}$/.test(submitted)) {
      throw new BadRequestException(
        'Enter a valid 4-digit numeric Customer Delivery OTP.'
      );
    }

    if (submitted !== expected) {
      await this.handleInvalidOtpAttempt(shipment, vo, actor);
    }

    const existingVerifiedAt = (shipment as any).deliveryOtpVerifiedAt as
      | string
      | undefined;
    if (existingVerifiedAt) {
      return {
        verified: true,
        alreadyVerified: true,
        verifiedAt: existingVerifiedAt,
        attemptsUsed,
      };
    }

    const nowIso = new Date().toISOString();
    (shipment as any).deliveryOtpVerifiedAt = nowIso;
    (shipment as any).deliveryOtpVerifiedBy = actor.id;
    shipment.updatedAt = nowIso;
    shipment.trackingEvents = Array.isArray(shipment.trackingEvents)
      ? shipment.trackingEvents
      : [];
    shipment.trackingEvents.push({
      status: shipment.status,
      title: 'Customer Handover OTP Verified',
      location: shipment.siteAddress,
      description: `Customer 4-digit handover OTP verified by ${actor.name}.`,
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
      otpVerifiedAt: nowIso,
    };
    realtimeBus.emitToDeliveryPartner(
      actor.id,
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );
    realtimeBus.emitToAdmin(
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );

    return {
      verified: true,
      alreadyVerified: false,
      verifiedAt: nowIso,
      attemptsUsed,
    };
  }

  async assertAndConsumeOtpBeforeCompletion(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string },
    rawOtp?: string
  ): Promise<string | undefined> {
    const attemptsUsed = Number((shipment as any).deliveryOtpAttempts || 0);
    if (attemptsUsed >= MAX_DELIVERY_OTP_ATTEMPTS) {
      throw new HttpException(
        `Maximum OTP verification attempts (${MAX_DELIVERY_OTP_ATTEMPTS}) exceeded. Contact Dispatch Admin.`,
        HttpStatus.TOO_MANY_REQUESTS
      );
    }

    const expected = String(shipment.deliveryOtp || '').trim();
    if (!expected) return undefined;

    const cleanInput = String(rawOtp || '').trim();
    if ((shipment as any).deliveryOtpVerifiedAt && (!cleanInput || cleanInput === expected)) {
      return expected;
    }

    if (!cleanInput) {
      throw new BadRequestException(
        `4-digit Customer Delivery OTP is required to confirm handover for order #${vo.orderNumber}.`
      );
    }

    await this.verifyDeliveryOtp(shipment, vo, actor, cleanInput);
    return expected;
  }

  async uploadPodEvidence(
    vo: any,
    actor: { id: string; tenantId: string },
    file: { buffer: Buffer; originalname: string; mimetype: string }
  ): Promise<PodEvidenceRecord & { evidenceUrl: string }> {
    if (!file || !file.buffer) {
      throw new BadRequestException('Proof of Delivery evidence file is required.');
    }
    const stored = await storageService.uploadPartnerKycDocument(
      file.buffer,
      file.originalname || 'pod-photo.jpg',
      file.mimetype || 'image/jpeg'
    );
    const id = `dpod-${Date.now()}-${crypto.randomInt(100, 999)}`;
    const record: PodEvidenceRecord = {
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
    this.podEvidenceById.set(id, record);
    return {
      ...record,
      evidenceUrl: `/api/v1/delivery/assignments/${encodeURIComponent(vo.id)}/pod-evidence/${encodeURIComponent(id)}`,
    };
  }

  getAuthorizedPodEvidence(
    evidenceId: string,
    vendorOrderId: string,
    actor: { role: 'ADMIN' | 'DELIVERY_PARTNER'; id: string; tenantId: string }
  ): PodEvidenceRecord {
    const rec = this.podEvidenceById.get(evidenceId);
    if (
      !rec ||
      rec.vendorOrderId !== vendorOrderId ||
      rec.tenantId !== actor.tenantId
    ) {
      throw new NotFoundException('Proof of Delivery evidence file not found.');
    }
    if (actor.role === 'DELIVERY_PARTNER' && rec.partnerId !== actor.id) {
      throw new ForbiddenException(
        'You are not authorized to access another partner’s POD evidence.'
      );
    }
    return rec;
  }

  resolveOwnedEvidenceUrl(
    evidenceId: string | undefined,
    vendorOrderId: string,
    partnerId: string
  ): string | undefined {
    const cleanId = String(evidenceId || '').trim();
    if (!cleanId) return undefined;
    const rec = this.podEvidenceById.get(cleanId);
    if (!rec || rec.vendorOrderId !== vendorOrderId || rec.partnerId !== partnerId) {
      throw new ForbiddenException(
        'Referenced POD evidence does not belong to this assignment.'
      );
    }
    return `/api/v1/delivery/assignments/${encodeURIComponent(vendorOrderId)}/pod-evidence/${encodeURIComponent(rec.id)}`;
  }

  validateSignatureDataUrl(raw?: string): string | undefined {
    const trimmed = String(raw || '').trim();
    if (!trimmed) return undefined;
    const prefix = 'data:image/png;base64,';
    if (!trimmed.startsWith(prefix)) {
      throw new BadRequestException(
        'Customer signature must be a valid PNG data URL.'
      );
    }
    const b64 = trimmed.slice(prefix.length);
    if (!b64 || !/^[A-Za-z0-9+/=]+$/.test(b64)) {
      throw new BadRequestException('Customer signature image encoding is invalid.');
    }
    const buf = Buffer.from(b64, 'base64');
    if (buf.length < 24 || buf.length > MAX_SIGNATURE_BYTES) {
      throw new BadRequestException(
        'Customer signature exceeds allowed 512 KB limit or is empty.'
      );
    }
    const isPng =
      buf.length >= 8 &&
      buf[0] === 0x89 &&
      buf[1] === 0x50 &&
      buf[2] === 0x4e &&
      buf[3] === 0x47;
    if (!isPng) {
      throw new BadRequestException(
        'Customer signature binary signature is not a valid PNG.'
      );
    }
    return trimmed;
  }

  async reportFailedDeliveryAttempt(
    shipment: ShipmentRecord,
    vo: any,
    actor: { id: string; name: string; tenantId: string },
    payload: {
      category?: string;
      description?: string;
      evidenceIds?: string[];
      location?: string;
      idempotencyKey?: string;
    }
  ) {
    const rawCat = String(payload.category || '').trim().toUpperCase();
    if (!FAILED_DELIVERY_CATEGORIES.includes(rawCat as FailedDeliveryCategory)) {
      throw new BadRequestException(
        `Invalid failed delivery category. Allowed: ${FAILED_DELIVERY_CATEGORIES.join(', ')}`
      );
    }
    const cleanDesc = String(payload.description || '').trim();
    if (cleanDesc.length < 5) {
      throw new BadRequestException(
        'Please describe why delivery could not be completed (at least 5 characters).'
      );
    }

    const dupExisting = (dbStore.tickets as any[]).find(
      (t) =>
        t.source === 'DELIVERY_PARTNER' &&
        t.vendorOrderId === vo.id &&
        t.partnerId === actor.id &&
        t.deliveryIssueCategory === rawCat &&
        (payload.idempotencyKey
          ? t.idempotencyKey === payload.idempotencyKey
          : t.status !== 'CLOSED' && t.status !== 'RESOLVED')
    );
    if (dupExisting) {
      throw new ConflictException(
        'This failed delivery attempt has already been recorded for this assignment.'
      );
    }

    const attachments: Array<{
      id: string;
      fileName: string;
      mimeType: string;
      fileSize: number;
    }> = [];
    for (const eid of Array.isArray(payload.evidenceIds)
      ? payload.evidenceIds
      : []) {
      const ev = this.podEvidenceById.get(String(eid || '').trim());
      if (!ev || ev.vendorOrderId !== vo.id || ev.partnerId !== actor.id) {
        throw new ForbiddenException(
          'Referenced delivery issue evidence does not belong to this assignment.'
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
    const ticketId = `dlvtkt-${Date.now()}-${crypto.randomInt(100, 999)}`;
    const ticketNumber = `DLV-${new Date().getFullYear()}-${crypto.randomInt(1000, 9999)}`;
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
      deliveryIssueCategory: rawCat,
      priority:
        rawCat === 'CUSTOMER_REFUSED' || rawCat === 'PACKAGE_DAMAGED'
          ? 'HIGH'
          : 'MEDIUM',
      subject: `Failed Delivery Attempt (${rawCat.replace(/_/g, ' ')}) #${vo.orderNumber}`,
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

    // Sync VendorOrder status without auto-cancelling or rescheduling.
    const prevVoStatus = vo.status;
    (vo as any).status = 'FAILED_ATTEMPT';
    (vo as any).failedDeliveryAt = nowIso;
    (vo as any).failedDeliveryReason = cleanDesc;
    vo.updatedAt = nowIso;
    if (!Array.isArray(vo.statusHistory)) vo.statusHistory = [];
    vo.statusHistory.push({
      previousStatus: prevVoStatus,
      newStatus: 'FAILED_ATTEMPT',
      updatedBy: actor.name,
      role: 'DELIVERY_PARTNER',
      remarks: `${rawCat.replace(/_/g, ' ')}: ${cleanDesc}`,
      timestamp: nowIso,
    });
    if (!Array.isArray(vo.timeline)) vo.timeline = [];
    vo.timeline.push({
      status: 'FAILED_ATTEMPT',
      title: 'Delivery Attempt Failed',
      description: `${rawCat.replace(/_/g, ' ')}: ${cleanDesc}`,
      timestamp: nowIso,
      completed: false,
    });
    await platformPersistenceService.upsert(PlatformOrderModel, vo);
    await rewardPointsService.handleDeliveryDisputeEvent({
      orderNumber: vo.orderNumber,
      vendorOrderId: vo.id,
      reason: `${rawCat.replace(/_/g, ' ')}: ${cleanDesc}`,
    });

    const masterOrder = dbStore.orders.find(
      (o) => o.orderNumber === vo.orderNumber
    ) as any;
    if (masterOrder?.customerId) {
      await platformNotificationService.dispatch({
        tenantId: actor.tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: masterOrder.customerId,
        type: 'ORDER',
        title: `Delivery Attempt Unsuccessful #${vo.orderNumber}`,
        message: `Our delivery partner could not complete handover (${rawCat.replace(/_/g, ' ').toLowerCase()}). Dispatch team will coordinate next steps.`,
        severity: 'WARNING',
        actionUrl: `/orders/${vo.orderNumber}/track`,
        metadata: {
          orderNumber: vo.orderNumber,
          vendorOrderId: vo.id,
          ticketNumber,
        },
      });
    }

    await platformNotificationService.dispatch({
      tenantId: actor.tenantId,
      recipientRole: 'VENDOR',
      recipientId: vo.vendorId,
      type: 'ORDER',
      title: `Delivery Attempt Failed #${vo.orderNumber}`,
      message: `${actor.name} logged ${rawCat.replace(/_/g, ' ')}: ${cleanDesc}`,
      severity: 'WARNING',
      actionUrl: '/orders',
      metadata: {
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        ticketNumber,
      },
    });

    await platformNotificationService.dispatch({
      tenantId: actor.tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'ORDER',
      title: `Failed Delivery Attempt #${vo.orderNumber}`,
      message: `${actor.name} reported ${rawCat.replace(/_/g, ' ')} at customer site (${ticketNumber}). Admin intervention / rescheduling required.`,
      severity: 'CRITICAL',
      actionUrl: '/orders',
      metadata: {
        vendorOrderId: vo.id,
        orderNumber: vo.orderNumber,
        ticketNumber,
      },
    });

    const sanitizedIssue = this.sanitizeIssue(ticket);
    const eventData = {
      orderNumber: vo.orderNumber,
      vendorOrderId: vo.id,
      shipmentId: shipment.id,
      partnerId: actor.id,
      assignmentStatus: 'FAILED_DELIVERY',
      issue: sanitizedIssue,
    };
    realtimeBus.emitToDeliveryPartner(
      actor.id,
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );
    realtimeBus.emitToAdmin(
      'delivery.assignment.updated',
      eventData,
      actor.tenantId
    );

    return sanitizedIssue;
  }

  listDeliveryIssuesForVendorOrder(vendorOrderId: string, partnerId?: string) {
    return (dbStore.tickets as any[])
      .filter(
        (t) =>
          t.source === 'DELIVERY_PARTNER' &&
          t.vendorOrderId === vendorOrderId &&
          Boolean(t.deliveryIssueCategory) &&
          (!partnerId || t.partnerId === partnerId)
      )
      .map((t) => this.sanitizeIssue(t));
  }

  private sanitizeIssue(t: any) {
    return {
      ticketId: t.id,
      ticketNumber: t.ticketNumber,
      category: t.deliveryIssueCategory || t.category,
      description: t.description,
      status: t.status,
      evidenceFileNames: Array.isArray(t.attachments)
        ? t.attachments.map((a: any) => String(a.fileName || ''))
        : [],
      createdAt: t.createdAt,
    };
  }

  async deleteTestData(vendorOrderId: string) {
    for (const [id, rec] of this.podEvidenceById.entries()) {
      if (rec.vendorOrderId === vendorOrderId) {
        await storageService.deletePartnerDocumentFile(rec.storageKey);
        this.podEvidenceById.delete(id);
      }
    }
    for (let i = dbStore.tickets.length - 1; i >= 0; i--) {
      if ((dbStore.tickets[i] as any)?.vendorOrderId === vendorOrderId) {
        dbStore.tickets.splice(i, 1);
      }
    }
  }
}

export const deliveryCustomerService = new DeliveryCustomerService();
