import { MAX_KYC_DOC_SIZE_BYTES, maskAadhaar, maskBankAccount, maskPan, validateAadhaar, validateBankAccount, validateIFSC, validatePAN } from '@buildora/validation';
import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  NotFoundException,
  Param,
  Post,
  Put,
  Res,
  UploadedFile,
  UseInterceptors
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import * as crypto from 'crypto';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { storageService } from '../../vendors/services/storage.service';
import { vendorSecurityService } from '../../vendors/services/vendor-security.service';
import { DELIVERY_PARTNER_ROLE, requireDeliveryPartner } from '../delivery-partner-auth.util';
import {
  ALLOWED_PARTNER_KYC_DOC_TYPES,
  PARTNER_DOC_TITLES,
  PartnerKycDocType,
  canPartnerEditKyc,
  computeMissingSubmissionItems,
  getKycRequirementsPayload,
  maskDrivingLicence,
  mergeAndValidateOnboardingPatch,
  sanitizePartnerDocumentForClient,
  sanitizePartnerKycResponse,
  validateDrivingLicenceNumber
} from '../delivery-partner-kyc.util';
import {
  PartnerKycDocumentRecord,
  deliveryPartnerPersistenceService
} from '../services/delivery-partner-persistence.service';

@Controller('api/v1/delivery-partner')
export class DeliveryPartnerKycController {
  private async loadOwnedPartner(authHeader?: string) {
    const actor = requireDeliveryPartner(authHeader);
    const partner = await deliveryPartnerPersistenceService.findById(actor.partnerId);
    if (!partner) {
      throw new NotFoundException('Delivery Partner account not found.');
    }
    if (partner.tenantId !== actor.tenantId) {
      throw new ForbiddenException('Tenant access mismatch.');
    }
    return partner;
  }

  @Get('kyc/requirements')
  async getRequirements(@Headers('authorization') authHeader?: string) {
    await this.loadOwnedPartner(authHeader);
    return {
      success: true,
      data: getKycRequirementsPayload()
    };
  }

  @Get('kyc/status')
  async getKycStatus(@Headers('authorization') authHeader?: string) {
    const partner = await this.loadOwnedPartner(authHeader);
    return {
      success: true,
      ...sanitizePartnerKycResponse(partner, false)
    };
  }

  @Put('onboarding')
  @HttpCode(HttpStatus.OK)
  async upsertOnboarding(
    @Headers('authorization') authHeader: string | undefined,
    @Body() body?: Record<string, any>
  ) {
    const partner = await this.loadOwnedPartner(authHeader);
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException('Suspended accounts cannot modify onboarding or KYC details.');
    }
    if (!canPartnerEditKyc(partner)) {
      if (partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED') {
        throw new ConflictException(
          'Your KYC is already approved and locked. Contact support for detail changes.'
        );
      }
      throw new ConflictException(
        'KYC is currently submitted and under verification review. Wait for Admin review.'
      );
    }

    const rawMode = String(body?.mode || 'DRAFT').trim().toUpperCase();
    if (rawMode !== 'DRAFT' && rawMode !== 'SUBMIT') {
      throw new BadRequestException('Onboarding mode must be DRAFT or SUBMIT.');
    }
    const mode = rawMode as 'DRAFT' | 'SUBMIT';

    const patch = mergeAndValidateOnboardingPatch(partner, body || {}, mode);
    const mergedCandidate = {
      ...partner,
      ...patch
    };

    if (mode === 'DRAFT') {
      const nextKycStatus =
        partner.kycStatus === 'REJECTED' || partner.kycStatus === 'RESUBMISSION_REQUIRED'
          ? partner.kycStatus
          : 'DRAFT';
      const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
        ...patch,
        kycStatus: nextKycStatus
      });
      return {
        success: true,
        message: 'KYC draft saved successfully.',
        ...sanitizePartnerKycResponse(updated!, false)
      };
    }

    const missing = computeMissingSubmissionItems(mergedCandidate);
    if (missing.length > 0) {
      throw new BadRequestException(
        `Please complete all mandatory KYC items before submitting: ${missing.slice(0, 3).join(', ')}${missing.length > 3 ? ` (+${missing.length - 3} more)` : ''}.`
      );
    }

    const submittedAt = new Date().toISOString();
    const nextVersion = (partner.submissionVersion || 0) + 1;
    const prevHistory = Array.isArray(partner.kycSubmissionHistory)
      ? [...partner.kycSubmissionHistory]
      : [];
    prevHistory.push({
      version: nextVersion,
      submittedAt,
      status: 'SUBMITTED'
    });

    const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      ...patch,
      status: 'PENDING_VERIFICATION',
      kycStatus: 'SUBMITTED',
      rejectionReason: undefined,
      submissionVersion: nextVersion,
      kycSubmissionHistory: prevHistory,
      kycSubmittedAt: submittedAt
    });

    companyAdminDataService.recordAuditLog({
      tenantId: partner.tenantId,
      module: 'DELIVERY_PARTNER_KYC',
      action: 'PARTNER_KYC_SUBMITTED',
      entityType: 'DELIVERY_PARTNER',
      entityId: partner.id,
      description: `Delivery Partner ${updated!.fullName} submitted complete KYC for Admin verification.`,
      performedBy: partner.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    realtimeBus.emitToAdmin(
      'delivery_partner.kyc.updated',
      {
        partnerId: partner.id,
        fullName: updated!.fullName,
        status: updated!.status,
        kycStatus: updated!.kycStatus,
        submittedAt
      },
      partner.tenantId
    );

    return {
      success: true,
      message: 'KYC submitted successfully for Admin verification.',
      ...sanitizePartnerKycResponse(updated!, false)
    };
  }

  @Post('kyc/upload')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  @HttpCode(HttpStatus.OK)
  async uploadKycDocument(
    @Headers('authorization') authHeader: string | undefined,
    @UploadedFile() file: Express.Multer.File | undefined,
    @Body()
    body?: {
      docType?: string;
      docNumber?: string;
      requestId?: string;
      title?: string;
    }
  ) {
    const partner = await this.loadOwnedPartner(authHeader);
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException('Suspended accounts cannot upload KYC documents.');
    }
    if (!canPartnerEditKyc(partner)) {
      throw new ConflictException(
        'KYC documents are locked after submission unless Admin requests resubmission.'
      );
    }
    if (!file) {
      throw new BadRequestException('Please attach a valid JPG, PNG, WEBP, or PDF document.');
    }

    const rawDocType = String(body?.docType || '').trim().toUpperCase();
    if (!ALLOWED_PARTNER_KYC_DOC_TYPES.includes(rawDocType as any)) {
      throw new BadRequestException(
        `Unsupported document type "${rawDocType}". Allowed: ${ALLOWED_PARTNER_KYC_DOC_TYPES.join(', ')}.`
      );
    }
    const docType = rawDocType as PartnerKycDocType;
    const title = String(body?.title || '').trim() || PARTNER_DOC_TITLES[docType];

    // Validate & mask optional document number if included alongside file upload
    let docNumberEncrypted: string | undefined;
    let docNumberMasked: string | undefined;
    const rawDocNumber = String(body?.docNumber || '').trim();
    if (rawDocNumber) {
      if (docType === 'AADHAAR_FRONT' || docType === 'AADHAAR_BACK') {
        const res = validateAadhaar(rawDocNumber);
        if (!res.isValid) throw new BadRequestException(res.error);
        const clean = res.normalized || rawDocNumber.replace(/\D/g, '');
        docNumberEncrypted = vendorSecurityService.encryptSensitive(clean);
        docNumberMasked = maskAadhaar(clean);
      } else if (docType === 'PAN_CARD') {
        const res = validatePAN(rawDocNumber);
        if (!res.isValid) throw new BadRequestException(res.error);
        const clean = res.normalized || rawDocNumber.toUpperCase();
        docNumberEncrypted = vendorSecurityService.encryptSensitive(clean);
        docNumberMasked = maskPan(clean);
      } else if (docType === 'DRIVING_LICENCE_FRONT' || docType === 'DRIVING_LICENCE_BACK') {
        const res = validateDrivingLicenceNumber(rawDocNumber);
        if (!res.isValid) throw new BadRequestException(res.error);
        docNumberEncrypted = vendorSecurityService.encryptSensitive(res.normalized!);
        docNumberMasked = maskDrivingLicence(res.normalized!);
      } else if (docType === 'BANK_PROOF') {
        const res = validateBankAccount(rawDocNumber);
        if (!res.isValid) throw new BadRequestException(res.error);
        const clean = res.normalized || rawDocNumber.replace(/\D/g, '');
        docNumberEncrypted = vendorSecurityService.encryptSensitive(clean);
        docNumberMasked = maskBankAccount(clean);
      } else {
        docNumberEncrypted = vendorSecurityService.encryptSensitive(rawDocNumber);
        docNumberMasked =
          rawDocNumber.length > 4 ? `XXXX${rawDocNumber.slice(-4)}` : 'XXXX';
      }
    }

    const existingDocs: PartnerKycDocumentRecord[] = Array.isArray(partner.kycDocuments)
      ? [...partner.kycDocuments]
      : [];
    const reqId = String(body?.requestId || '').trim() || undefined;
    const existingIdx = existingDocs.findIndex((d) =>
      reqId ? d.requestId === reqId : d.docType === docType && !d.requestId
    );
    if (existingIdx >= 0 && existingDocs[existingIdx].verificationStatus === 'APPROVED') {
      throw new ConflictException(
        'This document is already verified and approved by Admin and cannot be modified.'
      );
    }

    const stored = await storageService.uploadPartnerKycDocument(
      file.buffer,
      file.originalname,
      file.mimetype
    );

    const nowIso = new Date().toISOString();
    let newDoc: PartnerKycDocumentRecord;

    if (existingIdx >= 0) {
      const prev = existingDocs[existingIdx];
      const archivedVersion = {
        id: prev.id,
        version: prev.version,
        fileName: prev.fileName,
        fileSize: prev.fileSize,
        mimeType: prev.mimeType,
        storageKey: prev.storageKey,
        storageProvider: prev.storageProvider,
        ...(prev.fileDataBase64 ? { fileDataBase64: prev.fileDataBase64 } : {}),
        docNumberEncrypted: prev.docNumberEncrypted,
        docNumberMasked: prev.docNumberMasked,
        uploadedAt: prev.uploadedAt,
        verificationStatus: prev.verificationStatus,
        rejectionReason: prev.rejectionReason,
        reviewedAt: prev.reviewedAt,
        reviewedBy: prev.reviewedBy,
        replacedAt: nowIso
      };
      newDoc = {
        id: `dpdoc-${Date.now()}-${crypto.randomInt(100, 999)}`,
        docType,
        title,
        fileName: stored.fileName,
        fileSize: stored.fileSize,
        mimeType: stored.mimeType,
        storageKey: stored.storageKey,
        storageProvider: stored.storageProvider,
        fileDataBase64: file.buffer.toString('base64'),
        ...(docNumberEncrypted ? { docNumberEncrypted, docNumberMasked } : {}),
        ...(reqId ? { requestId: reqId } : {}),
        version: (prev.version || 1) + 1,
        uploadedAt: stored.uploadedAt,
        verificationStatus:
          prev.verificationStatus === 'REJECTED' ||
          prev.verificationStatus === 'REUPLOAD_REQUIRED'
            ? 'RESUBMITTED'
            : 'PENDING',
        previousVersions: [archivedVersion, ...(prev.previousVersions || [])]
      };
      existingDocs[existingIdx] = newDoc;
    } else {
      newDoc = {
        id: `dpdoc-${Date.now()}-${crypto.randomInt(100, 999)}`,
        docType,
        title,
        fileName: stored.fileName,
        fileSize: stored.fileSize,
        mimeType: stored.mimeType,
        storageKey: stored.storageKey,
        storageProvider: stored.storageProvider,
        fileDataBase64: file.buffer.toString('base64'),
        ...(docNumberEncrypted ? { docNumberEncrypted, docNumberMasked } : {}),
        ...(reqId ? { requestId: reqId } : {}),
        version: 1,
        uploadedAt: stored.uploadedAt,
        verificationStatus: 'PENDING'
      };
      existingDocs.push(newDoc);
    }

    const updatedRequests = Array.isArray(partner.kycDocumentRequests)
      ? partner.kycDocumentRequests.map((r) =>
          reqId && r.id === reqId
            ? {
                ...r,
                status: 'UPLOADED' as const,
                latestDocumentId: newDoc.id,
                rejectionReason: undefined,
                updatedAt: nowIso
              }
            : r
        )
      : partner.kycDocumentRequests;

    const hasRemainingCorrections =
      existingDocs.some(
        (d) =>
          d.verificationStatus === 'REJECTED' ||
          d.verificationStatus === 'REUPLOAD_REQUIRED'
      ) ||
      (updatedRequests || []).some(
        (r) => r.isMandatory && (r.status === 'NOT_UPLOADED' || r.status === 'REJECTED')
      );

    const isReuploadCompletion =
      partner.kycStatus === 'RESUBMISSION_REQUIRED' && !hasRemainingCorrections;

    const nextKycStatus = isReuploadCompletion
      ? 'UNDER_REVIEW'
      : partner.kycStatus === 'REJECTED' || partner.kycStatus === 'RESUBMISSION_REQUIRED'
        ? partner.kycStatus
        : 'DRAFT';

    const updatedPartner = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      kycDocuments: existingDocs,
      ...(updatedRequests ? { kycDocumentRequests: updatedRequests } : {}),
      kycStatus: nextKycStatus,
      ...(isReuploadCompletion ? { status: 'PENDING_VERIFICATION', rejectionReason: undefined } : {})
    });

    return {
      success: true,
      message: `${title} uploaded securely.`,
      document: sanitizePartnerDocumentForClient(newDoc, '/delivery-partner/kyc/documents'),
      ...sanitizePartnerKycResponse(updatedPartner!, false)
    };
  }

  @Delete('kyc/documents/:docId')
  @HttpCode(HttpStatus.OK)
  async removeDraftDocument(
    @Headers('authorization') authHeader: string | undefined,
    @Param('docId') docId: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader);
    if (
      partner.kycStatus !== 'NOT_STARTED' &&
      partner.kycStatus !== 'NOT_SUBMITTED' &&
      partner.kycStatus !== 'DRAFT'
    ) {
      throw new ConflictException(
        'Documents cannot be deleted after submission or admin review; upload a replacement instead.'
      );
    }

    const docs = Array.isArray(partner.kycDocuments) ? [...partner.kycDocuments] : [];
    const idx = docs.findIndex((d) => d.id === docId);
    if (idx < 0) {
      throw new NotFoundException('Document not found in your KYC drafts.');
    }

    const [removed] = docs.splice(idx, 1);
    if (!removed.previousVersions?.length && removed.storageProvider === 'LOCAL_OBJECT_STORAGE') {
      await storageService.deletePartnerDocumentFile(removed.storageKey);
    }

    const updated = await deliveryPartnerPersistenceService.updatePartner(partner.id, {
      kycDocuments: docs
    });

    return {
      success: true,
      message: 'Document removed from draft.',
      ...sanitizePartnerKycResponse(updated!, false)
    };
  }

  @Get('kyc/documents/:docId/file')
  async downloadOwnDocument(
    @Headers('authorization') authHeader: string | undefined,
    @Param('docId') docId: string,
    @Res() res: any
  ) {
    const partner = await this.loadOwnedPartner(authHeader);
    const docs = Array.isArray(partner.kycDocuments) ? partner.kycDocuments : [];
    const target = docs.find((d) => d.id === docId);
    if (!target) {
      throw new NotFoundException('KYC document not found for this partner account.');
    }

    const { filePath, mimeType } = storageService.getPartnerDocumentFilePath(target.storageKey);
    res.setHeader('Content-Type', mimeType);
    res.setHeader('Cache-Control', 'private, no-store');
    res.setHeader('Content-Disposition', `inline; filename="${target.fileName.replace(/"/g, '')}"`);
    return res.sendFile(filePath);
  }
}
