import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Param,
  Patch,
  Post,
  Query,
  Res
} from '@nestjs/common';
import * as crypto from 'crypto';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import {
  CompanyDeliveryPartnerModel,
  companyAdminPersistenceService
} from '../../company-admin/services/company-admin-persistence.service';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { storageService } from '../../vendors/services/storage.service';
import {
  computeMissingSubmissionItems,
  sanitizePartnerKycResponse
} from '../delivery-partner-kyc.util';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService
} from '../services/delivery-partner-persistence.service';

@Controller('api/v1/company-admin/delivery-partners')
export class CompanyAdminDeliveryPartnersController {
  private requireAdmin(authHeader?: string, requiredPermission = 'delivery:manage', headerTenantId?: string) {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    const perms = admin.permissions || [];
    if (!perms.includes('*') && !perms.includes(requiredPermission)) {
      throw new ForbiddenException(`Missing permission "${requiredPermission}".`);
    }
    const tenantId = headerTenantId?.trim() || admin.tenantId || 'tenant-blr-01';
    if (admin.tenantId && admin.tenantId !== tenantId) {
      throw new ForbiddenException('Tenant mismatch for Company Admin.');
    }
    return { admin, tenantId };
  }

  private async loadTenantPartner(id: string, tenantId: string): Promise<DeliveryPartnerProfileRecord> {
    const partner = await deliveryPartnerPersistenceService.findById(id);
    if (!partner || partner.tenantId !== tenantId) {
      throw new NotFoundException('Delivery Partner profile not found in tenant.');
    }
    return partner;
  }

  @Get()
  async listDeliveryPartners(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('kycStatus') kycStatus?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:read', headerTenantId);
    let items = await deliveryPartnerPersistenceService.listByTenant(tenantId);
    if (kycStatus?.trim()) {
      const target = kycStatus.trim().toUpperCase();
      items = items.filter((p) => String(p.kycStatus || '').toUpperCase() === target);
    }

    return {
      success: true,
      count: items.length,
      data: items.map((p) => sanitizePartnerKycResponse(p, true))
    };
  }

  @Get(':id')
  async getPartnerDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:read', headerTenantId);
    const partner = await this.loadTenantPartner(id, tenantId);
    return {
      success: true,
      data: sanitizePartnerKycResponse(partner, true)
    };
  }

  @Get(':id/kyc/:docId/file')
  async downloadPartnerDoc(
    @Param('id') id: string,
    @Param('docId') docId: string,
    @Headers('authorization') authHeader: string | undefined,
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @Res() res: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:read', headerTenantId);
    const partner = await this.loadTenantPartner(id, tenantId);
    const doc = (partner.kycDocuments || []).find((d) => d.id === docId);
    if (!doc) {
      throw new NotFoundException('Requested KYC document not found.');
    }
    res.setHeader('Cache-Control', 'private, no-store');
    res.setHeader('Content-Disposition', `inline; filename="${doc.fileName.replace(/"/g, '')}"`);
    try {
      const { filePath, mimeType } = storageService.getPartnerDocumentFilePath(doc.storageKey);
      res.setHeader('Content-Type', mimeType);
      return res.sendFile(filePath);
    } catch {
      if (doc.fileDataBase64) {
        res.setHeader('Content-Type', doc.mimeType || 'application/octet-stream');
        return res.send(Buffer.from(doc.fileDataBase64, 'base64'));
      }
      throw new NotFoundException('Requested KYC document file is unavailable.');
    }
  }

  @Patch(':id/kyc/:docId')
  async reviewPartnerDocument(
    @Param('id') id: string,
    @Param('docId') docId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status?: string; rejectionReason?: string }
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const partner = await this.loadTenantPartner(id, tenantId);

    const decision = String(body?.status || '').trim().toUpperCase();
    if (decision !== 'APPROVED' && decision !== 'REJECTED' && decision !== 'REUPLOAD_REQUIRED') {
      throw new BadRequestException(
        'Document decision must be APPROVED, REJECTED, or REUPLOAD_REQUIRED.'
      );
    }
    const reason = String(body?.rejectionReason || '').trim();
    const isNeedsCorrection = decision === 'REJECTED' || decision === 'REUPLOAD_REQUIRED';
    if (isNeedsCorrection && !reason) {
      throw new BadRequestException('Please provide a reason when requesting re-upload or rejecting a document.');
    }

    const nowIso = new Date().toISOString();
    const docs = Array.isArray(partner.kycDocuments) ? [...partner.kycDocuments] : [];
    const idx = docs.findIndex((d) => d.id === docId);
    if (idx < 0) {
      throw new NotFoundException('KYC document not found.');
    }

    const docStatus = decision as 'APPROVED' | 'REJECTED' | 'REUPLOAD_REQUIRED';
    docs[idx] = {
      ...docs[idx],
      verificationStatus: docStatus,
      rejectionReason: isNeedsCorrection ? reason : undefined,
      reviewedAt: nowIso,
      reviewedBy: admin.email || admin.sub
    };

    const requests = Array.isArray(partner.kycDocumentRequests)
      ? partner.kycDocumentRequests.map((r) =>
          r.latestDocumentId === docId
            ? {
                ...r,
                status: decision === 'APPROVED' ? ('APPROVED' as const) : ('REJECTED' as const),
                rejectionReason: isNeedsCorrection ? reason : undefined,
                updatedAt: nowIso
              }
            : r
        )
      : partner.kycDocumentRequests;

    const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      kycDocuments: docs,
      ...(requests ? { kycDocumentRequests: requests } : {}),
      ...(isNeedsCorrection
        ? {
            kycStatus: 'RESUBMISSION_REQUIRED',
            status: 'KYC_PENDING',
            rejectionReason: reason
          }
        : { kycStatus: partner.kycStatus === 'SUBMITTED' ? 'UNDER_REVIEW' : partner.kycStatus })
    });

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: `PARTNER_DOC_${decision}`,
      module: 'Delivery',
      entityType: 'DELIVERY_PARTNER_DOCUMENT',
      entityId: docId,
      details: `Admin set ${docs[idx].title} (${partner.fullName}) to ${decision}${reason ? `: ${reason}` : ''}.`
    });

    realtimeBus.emitToDeliveryPartner(
      partner.id,
      'delivery_partner.kyc.updated',
      {
        partnerId: partner.id,
        docId,
        docType: docs[idx].docType,
        documentTitle: docs[idx].title,
        documentStatus: docStatus,
        kycStatus: updated!.kycStatus,
        rejectionReason: isNeedsCorrection ? reason : null
      },
      tenantId
    );

    return {
      success: true,
      data: sanitizePartnerKycResponse(updated!, true)
    };
  }

  @Post(':id/kyc-requests')
  async requestAdditionalDocument(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { documentName?: string; instructions?: string; isMandatory?: boolean }
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const partner = await this.loadTenantPartner(id, tenantId);
    const documentName = String(body?.documentName || '').trim();
    if (!documentName) {
      throw new BadRequestException('documentName is required.');
    }

    const nowIso = new Date().toISOString();
    const requestItem = {
      id: `dpreq-${Date.now()}-${crypto.randomInt(100, 999)}`,
      documentName,
      instructions: String(body?.instructions || '').trim() || undefined,
      isMandatory: body?.isMandatory !== false,
      status: 'NOT_UPLOADED' as const,
      requestedAt: nowIso,
      requestedBy: admin.email || admin.sub,
      updatedAt: nowIso
    };

    const requests = [requestItem, ...(partner.kycDocumentRequests || [])];
    const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      kycDocumentRequests: requests,
      kycStatus: 'RESUBMISSION_REQUIRED',
      status: 'KYC_PENDING'
    });

    realtimeBus.emitToDeliveryPartner(
      partner.id,
      'delivery_partner.kyc.updated',
      {
        partnerId: partner.id,
        kycStatus: 'RESUBMISSION_REQUIRED',
        request: requestItem
      },
      tenantId
    );

    return {
      success: true,
      request: requestItem,
      data: sanitizePartnerKycResponse(updated!, true)
    };
  }

  @Patch(':id/verify')
  async verifyDeliveryPartner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      decision?: string;
      reason?: string;
      remarks?: string;
    }
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const partner = await this.loadTenantPartner(id, tenantId);

    const decision = String(body?.decision || '').trim().toUpperCase();
    if (
      !['UNDER_REVIEW', 'APPROVED', 'REJECTED', 'RESUBMISSION_REQUIRED', 'SUSPENDED'].includes(
        decision
      )
    ) {
      throw new BadRequestException(
        'decision must be UNDER_REVIEW, APPROVED, REJECTED, RESUBMISSION_REQUIRED, or SUSPENDED.'
      );
    }

    const reason = String(body?.reason || '').trim();
    const remarks = String(body?.remarks || '').trim();
    if (
      (decision === 'REJECTED' || decision === 'RESUBMISSION_REQUIRED' || decision === 'SUSPENDED') &&
      !reason
    ) {
      throw new BadRequestException(`Please provide a reason for "${decision}".`);
    }

    const nowIso = new Date().toISOString();
    let nextStatus = partner.status;
    let nextKycStatus = partner.kycStatus;
    let updatedDocs = partner.kycDocuments;

    if (decision === 'UNDER_REVIEW') {
      nextStatus = 'PENDING_VERIFICATION';
      nextKycStatus = 'UNDER_REVIEW';
    } else if (decision === 'APPROVED') {
      const missing = computeMissingSubmissionItems(partner);
      if (missing.length > 0) {
        throw new BadRequestException(
          `Cannot approve application yet. Missing or unverified items: ${missing.slice(0, 4).join(', ')}${missing.length > 4 ? ` (+${missing.length - 4} more)` : ''}.`
        );
      }
      const unapprovedDocs = (partner.kycDocuments || []).filter(
        (d) => d.verificationStatus !== 'APPROVED'
      );
      if (unapprovedDocs.length > 0) {
        throw new BadRequestException(
          `Please verify and approve all uploaded documents before final approval: ${unapprovedDocs.map((d) => d.title).join(', ')}.`
        );
      }
      const unresolvedRequests = (partner.kycDocumentRequests || []).filter(
        (r) => r.isMandatory && r.status !== 'APPROVED'
      );
      if (unresolvedRequests.length > 0) {
        throw new BadRequestException(
          `Unresolved document re-upload requests remain: ${unresolvedRequests.map((r) => r.documentName).join(', ')}.`
        );
      }
      nextStatus = 'APPROVED';
      nextKycStatus = 'APPROVED';
      updatedDocs = partner.kycDocuments;
    } else if (decision === 'REJECTED') {
      nextStatus = 'REJECTED';
      nextKycStatus = 'REJECTED';
    } else if (decision === 'RESUBMISSION_REQUIRED') {
      nextStatus = 'KYC_PENDING';
      nextKycStatus = 'RESUBMISSION_REQUIRED';
    } else if (decision === 'SUSPENDED') {
      nextStatus = 'SUSPENDED';
    }

    const history = Array.isArray(partner.kycSubmissionHistory)
      ? [...partner.kycSubmissionHistory]
      : [];
    if (history.length > 0) {
      const latestIdx = history.length - 1;
      history[latestIdx] = {
        ...history[latestIdx],
        status: nextKycStatus,
        reviewedAt: nowIso,
        reviewedBy: admin.email || admin.sub,
        ...(decision === 'REJECTED' || decision === 'RESUBMISSION_REQUIRED'
          ? { rejectionReason: reason }
          : {}),
        ...(remarks ? { adminRemarks: remarks } : {})
      };
    }

    const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      status: nextStatus,
      kycStatus: nextKycStatus,
      ...(decision === 'SUSPENDED' ||
      decision === 'REJECTED' ||
      decision === 'RESUBMISSION_REQUIRED'
        ? { availabilityStatus: 'OFFLINE' as const, availabilityUpdatedAt: nowIso }
        : {}),
      ...(updatedDocs ? { kycDocuments: updatedDocs } : {}),
      ...(history.length > 0 ? { kycSubmissionHistory: history } : {}),
      kycReviewedAt: nowIso,
      kycReviewedBy: admin.email || admin.sub,
      adminRemarks: remarks || partner.adminRemarks,
      rejectionReason:
        decision === 'REJECTED' || decision === 'RESUBMISSION_REQUIRED'
          ? reason
          : decision === 'APPROVED'
            ? undefined
            : partner.rejectionReason,
      suspensionReason:
        decision === 'SUSPENDED'
          ? reason
          : decision === 'APPROVED'
            ? undefined
            : partner.suspensionReason
    });

    // Sync approved rider into existing Admin Fleet Overview (`company_delivery_partners`)
    if (decision === 'APPROVED') {
      const fleetRecord = {
        id: updated!.id,
        tenantId: updated!.tenantId,
        name: updated!.fullName,
        code: `DP-${updated!.phone.slice(-4)}`,
        contactPerson: updated!.fullName,
        phone: updated!.phone,
        vehicleTypes: updated!.vehicleDetails?.vehicleLabel
          ? [updated!.vehicleDetails.vehicleLabel]
          : ['Pickup Vehicle'],
        servicePincodes: updated!.pincode ? [updated!.pincode] : ['560001'],
        activeDeliveries: 0,
        completedDeliveries: 0,
        onTimeRate: 100,
        status: 'ACTIVE' as const,
        baseCharge: 199,
        perKmCharge: 18,
        createdAt: updated!.createdAt
      };
      companyAdminDataService.deliveryPartners.set(fleetRecord.id, fleetRecord);
      void companyAdminPersistenceService.upsert(CompanyDeliveryPartnerModel, fleetRecord);
    } else if (decision === 'SUSPENDED' || decision === 'REJECTED') {
      const existingFleet = companyAdminDataService.deliveryPartners.get(updated!.id);
      if (existingFleet) {
        existingFleet.status = 'INACTIVE';
        void companyAdminPersistenceService.upsert(CompanyDeliveryPartnerModel, existingFleet);
      }
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: `PARTNER_KYC_${decision}`,
      module: 'Delivery',
      entityType: 'DELIVERY_PARTNER',
      entityId: partner.id,
      details: `Company Admin set Delivery Partner ${updated!.fullName} KYC decision to ${decision}${reason ? ` (${reason})` : ''}.`
    });

    realtimeBus.emitToDeliveryPartner(
      partner.id,
      'delivery_partner.kyc.updated',
      {
        partnerId: partner.id,
        accountStatus: updated!.status,
        kycStatus: updated!.kycStatus,
        rejectionReason: updated!.rejectionReason || null,
        suspensionReason: updated!.suspensionReason || null
      },
      tenantId
    );

    if (
      decision === 'SUSPENDED' ||
      decision === 'REJECTED' ||
      decision === 'RESUBMISSION_REQUIRED'
    ) {
      realtimeBus.emitToDeliveryPartner(
        partner.id,
        'delivery_partner.availability.updated',
        {
          partnerId: partner.id,
          availabilityStatus: 'OFFLINE',
          isOnline: false,
          updatedAt: nowIso
        },
        tenantId
      );
    }

    return {
      success: true,
      message: `Delivery Partner KYC status updated to ${decision}.`,
      data: sanitizePartnerKycResponse(updated!, true)
    };
  }
}
