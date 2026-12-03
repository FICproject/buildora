import { MAX_KYC_DOC_SIZE_BYTES } from '@buildora/validation';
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
  Patch,
  Post,
  Res,
  UploadedFile,
  UseInterceptors
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import * as crypto from 'crypto';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { storageService } from '../../vendors/services/storage.service';
import {
  DELIVERY_PARTNER_ROLE,
  isValidEmailAddress,
  isValidIndianPincode,
  requireDeliveryPartner
} from '../delivery-partner-auth.util';
import {
  PARTNER_DOC_TITLES,
  canPartnerEditKyc,
  findVehicleCatalogEntry,
  sanitizePartnerDocumentForClient,
  sanitizePartnerKycResponse
} from '../delivery-partner-kyc.util';
import { deliveryPartnerEarningsService } from '../services/delivery-partner-earnings.service';
import {
  DeliveryPartnerProfileRecord,
  PartnerKycDocumentRecord,
  deliveryPartnerPersistenceService
} from '../services/delivery-partner-persistence.service';

const DRAFT_ONLY_PHOTO_REMOVE_STATUSES = new Set([
  'NOT_STARTED',
  'NOT_SUBMITTED',
  'DRAFT'
]);

const VERIFIED_LOCKED_PROFILE_KEYS = [
  'phone',
  'status',
  'kycStatus',
  'role',
  'tenantId',
  'id',
  'dateOfBirth',
  'dob',
  'gender',
  'identityInfo',
  'aadhaar',
  'aadhaarNumber',
  'pan',
  'panNumber',
  'drivingLicence',
  'licenceNumber',
  'vehicleDetails',
  'bankDetails',
  'isPhoneVerified',
  'referralCode'
];

const ALLOWED_PROFILE_IMAGE_MIMES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp'
]);

@Controller('api/v1/delivery-partner/profile')
export class DeliveryPartnerProfileController {
  private async loadOwnedPartner(
    authHeader?: string,
    headerTenantId?: string
  ): Promise<DeliveryPartnerProfileRecord> {
    const actor = requireDeliveryPartner(authHeader);
    const partner = await deliveryPartnerPersistenceService.findById(actor.partnerId);
    if (!partner) {
      throw new NotFoundException('Delivery Partner account not found.');
    }
    const resolvedTenant = headerTenantId?.trim() || actor.tenantId;
    if (partner.tenantId !== actor.tenantId || partner.tenantId !== resolvedTenant) {
      throw new ForbiddenException('Tenant access mismatch.');
    }
    return partner;
  }

  private assertEditableAccount(partner: DeliveryPartnerProfileRecord) {
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException(
        partner.suspensionReason
          ? `Suspended account cannot edit profile: ${partner.suspensionReason}`
          : 'Suspended account cannot modify profile details. Contact support.'
      );
    }
    if (partner.status === 'INACTIVE') {
      throw new ForbiddenException(
        'Inactive account cannot modify profile details. Contact support to reactivate.'
      );
    }
  }

  private buildProfileSnapshot(partner: DeliveryPartnerProfileRecord) {
    const kyc = sanitizePartnerKycResponse(partner, false);
    const bank = deliveryPartnerEarningsService.buildMaskedBankAccount(partner);
    const docs = Array.isArray(partner.kycDocuments) ? partner.kycDocuments : [];
    const photoDoc = docs.find((d) => d.docType === 'PROFILE_PHOTO') || null;
    const vehicleSpec = findVehicleCatalogEntry(partner.vehicleDetails?.vehicleType);
    const isAccountEditable =
      partner.status !== 'SUSPENDED' && partner.status !== 'INACTIVE';
    const isKycDraftEditable = canPartnerEditKyc(partner);
    const canRemovePhoto =
      isAccountEditable &&
      Boolean(photoDoc) &&
      DRAFT_ONLY_PHOTO_REMOVE_STATUSES.has(partner.kycStatus);

    const vehicleDocTypes = new Set([
      'VEHICLE_RC',
      'INSURANCE',
      'POLLUTION_CERTIFICATE',
      'DRIVING_LICENCE_FRONT',
      'DRIVING_LICENCE_BACK'
    ]);
    const vehicleDocuments = kyc.documents.filter((d) =>
      vehicleDocTypes.has(d.docType)
    );

    const kycApproved =
      partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';

    const registrationRaw = partner.vehicleDetails?.registrationNumber || '';
    const maskedRegistration =
      registrationRaw.length > 4
        ? `${registrationRaw.slice(0, 4)}${'X'.repeat(Math.max(2, registrationRaw.length - 7))}${registrationRaw.slice(-3)}`
        : registrationRaw;

    return {
      partner: {
        id: partner.id,
        tenantId: partner.tenantId,
        fullName: partner.personalInfo?.fullName || partner.fullName,
        phone: partner.phone,
        email: partner.email || null,
        city: partner.personalInfo?.city || partner.city,
        state: partner.personalInfo?.state || partner.state,
        pincode: partner.personalInfo?.pincode || partner.pincode,
        referralCode: partner.referralCode || null,
        role: DELIVERY_PARTNER_ROLE,
        status: partner.status,
        kycStatus: partner.kycStatus,
        availabilityStatus: partner.availabilityStatus || 'OFFLINE',
        availabilityUpdatedAt: partner.availabilityUpdatedAt || null,
        isPhoneVerified: partner.isPhoneVerified,
        termsAccepted: partner.termsAccepted,
        termsAcceptedAt: partner.termsAcceptedAt || null,
        lastLoginAt: partner.lastLoginAt || null,
        createdAt: partner.createdAt,
        updatedAt: partner.updatedAt || partner.createdAt,
        rejectionReason: partner.rejectionReason || null,
        suspensionReason: partner.suspensionReason || null,
        adminRemarks: partner.adminRemarks || null,
        profilePhotoPath: photoDoc ? '/delivery-partner/profile/photo/file' : null,
        profilePhotoDocument: photoDoc
          ? sanitizePartnerDocumentForClient(photoDoc, '/delivery-partner/kyc/documents')
          : null
      },
      personalInfo: {
        fullName: partner.personalInfo?.fullName || partner.fullName,
        phone: partner.phone,
        email: partner.email || null,
        dateOfBirth: partner.personalInfo?.dateOfBirth || null,
        gender: partner.personalInfo?.gender || null,
        residentialAddress: partner.personalInfo?.residentialAddress || null,
        district: partner.personalInfo?.district || null,
        city: partner.personalInfo?.city || partner.city,
        state: partner.personalInfo?.state || partner.state,
        pincode: partner.personalInfo?.pincode || partner.pincode
      },
      identitySummary: kyc.onboarding.identityInfo,
      drivingLicence: kyc.onboarding.drivingLicence,
      vehicleDetails: {
        vehicleType: partner.vehicleDetails?.vehicleType || null,
        vehicleLabel:
          partner.vehicleDetails?.vehicleLabel || vehicleSpec?.label || null,
        vehicleCategory:
          partner.drivingLicence?.category ||
          vehicleSpec?.allowedLicenceCategories.join(' / ') ||
          null,
        maxWeightKg:
          partner.vehicleDetails?.maxWeightKg ?? vehicleSpec?.maxWeightKg ?? null,
        suitability: vehicleSpec?.suitability || null,
        registrationNumber: registrationRaw || null,
        registrationNumberMasked: maskedRegistration || null,
        makeModel: partner.vehicleDetails?.makeModel || null,
        ownershipType: partner.vehicleDetails?.ownershipType || null,
        verificationStatus: kycApproved
          ? 'VERIFIED'
          : partner.kycStatus === 'REJECTED' ||
              partner.kycStatus === 'RESUBMISSION_REQUIRED'
            ? 'RESUBMISSION_REQUIRED'
            : partner.vehicleDetails?.registrationNumber
              ? 'PENDING_VERIFICATION'
              : 'NOT_SUBMITTED',
        canEditInKyc: isKycDraftEditable,
        editLockReason: isKycDraftEditable
          ? null
          : 'Vehicle information is verification-bound. Updates require Admin review via KYC / Support.',
        documents: vehicleDocuments
      },
      kycSummary: {
        kycStatus: kyc.kycStatus,
        accountStatus: kyc.accountStatus,
        canEdit: kyc.canEdit,
        canSubmit: kyc.canSubmit,
        canResubmit: kyc.canResubmit,
        submissionVersion: kyc.submissionVersion,
        submittedAt: kyc.submittedAt,
        reviewedAt: kyc.reviewedAt,
        rejectionReason: kyc.rejectionReason,
        adminRemarks: kyc.adminRemarks,
        missingRequirements: kyc.missingRequirements,
        documents: kyc.documents,
        additionalRequests: kyc.additionalRequests
      },
      bankDetails: bank,
      security: {
        authMethod: 'MOBILE_OTP',
        isPhoneVerified: partner.isPhoneVerified,
        passwordAuthSupported: false,
        changePasswordSupported: false,
        multiSessionSupported: false,
        deactivationSupported: false,
        accountDeletionSupported: false,
        lastLoginAt: partner.lastLoginAt || null,
        termsAccepted: partner.termsAccepted,
        termsAcceptedAt: partner.termsAcceptedAt || null
      },
      capabilities: {
        canEditProfile: isAccountEditable,
        canEditFullName: isAccountEditable && isKycDraftEditable,
        editableFields: [
          ...(isAccountEditable && isKycDraftEditable ? ['fullName'] : []),
          ...(isAccountEditable
            ? ['email', 'residentialAddress', 'district', 'city', 'state', 'pincode']
            : [])
        ],
        lockedFields: [
          'phone',
          ...(!isKycDraftEditable ? ['fullName'] : []),
          'dateOfBirth',
          'gender',
          'aadhaar',
          'pan',
          'drivingLicence',
          'vehicleDetails',
          'bankDetails'
        ],
        profilePhotoReplaceSupported: isAccountEditable,
        profilePhotoRemoveSupported: canRemovePhoto,
        supportedLocales: ['en'],
        deactivationPolicyNotice:
          'Self-service deactivation or permanent deletion is not enabled directly on this app. Active deliveries and pending settlements must be cleared first; request account deactivation through Support for Admin verification.'
      }
    };
  }

  @Get()
  async getProfile(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    return {
      success: true,
      data: this.buildProfileSnapshot(partner)
    };
  }

  @Patch()
  @HttpCode(HttpStatus.OK)
  async updateProfile(
    @Headers('authorization') authHeader: string | undefined,
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @Body() body?: Record<string, any>
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    this.assertEditableAccount(partner);

    const payload = body && typeof body === 'object' ? body : {};
    for (const lockedKey of VERIFIED_LOCKED_PROFILE_KEYS) {
      if (Object.prototype.hasOwnProperty.call(payload, lockedKey)) {
        throw new ConflictException(
          `Field "${lockedKey}" is verification-bound and cannot be changed from Profile settings.`
        );
      }
    }

    const canEditName = canPartnerEditKyc(partner);
    const nextPersonal = {
      ...(partner.personalInfo || {
        fullName: partner.fullName,
        city: partner.city,
        state: partner.state,
        pincode: partner.pincode
      })
    };
    const updatePatch: Partial<DeliveryPartnerProfileRecord> = {};
    const changedFields: string[] = [];

    if (payload.fullName !== undefined) {
      const nextName = String(payload.fullName || '').trim();
      const currentName = (partner.personalInfo?.fullName || partner.fullName).trim();
      if (nextName !== currentName) {
        if (!canEditName) {
          throw new ConflictException(
            'Full name matches your submitted KYC documents and cannot be edited without Admin review.'
          );
        }
        if (nextName.length < 2) {
          throw new BadRequestException('Full name must be at least 2 characters.');
        }
        updatePatch.fullName = nextName;
        nextPersonal.fullName = nextName;
        changedFields.push('fullName');
      }
    }

    if (payload.email !== undefined) {
      const nextEmail = String(payload.email || '').trim().toLowerCase();
      if (nextEmail) {
        if (!isValidEmailAddress(nextEmail)) {
          throw new BadRequestException('Please enter a valid email address.');
        }
        const existingOwner = await deliveryPartnerPersistenceService.findByEmail(nextEmail);
        if (existingOwner && existingOwner.id !== partner.id) {
          throw new ConflictException(
            'This email address is already linked to another Delivery Partner account.'
          );
        }
        if (nextEmail !== (partner.email || '').toLowerCase()) {
          updatePatch.email = nextEmail;
          changedFields.push('email');
        }
      } else if (partner.email) {
        updatePatch.email = undefined;
        changedFields.push('email');
      }
    }

    if (payload.residentialAddress !== undefined) {
      const addr = String(payload.residentialAddress || '').trim();
      if (addr.length < 5) {
        throw new BadRequestException(
          'Residential address must be at least 5 characters.'
        );
      }
      if (addr !== (nextPersonal.residentialAddress || '')) {
        nextPersonal.residentialAddress = addr;
        changedFields.push('residentialAddress');
      }
    }

    if (payload.district !== undefined) {
      const dist = String(payload.district || '').trim();
      if (dist !== (nextPersonal.district || '')) {
        nextPersonal.district = dist || undefined;
        changedFields.push('district');
      }
    }

    if (payload.city !== undefined) {
      const city = String(payload.city || '').trim();
      if (city.length < 2) {
        throw new BadRequestException('Please enter a valid city name.');
      }
      if (city !== partner.city || city !== nextPersonal.city) {
        updatePatch.city = city;
        nextPersonal.city = city;
        changedFields.push('city');
      }
    }

    if (payload.state !== undefined) {
      const state = String(payload.state || '').trim();
      if (state.length < 2) {
        throw new BadRequestException('Please enter a valid state name.');
      }
      if (state !== partner.state || state !== nextPersonal.state) {
        updatePatch.state = state;
        nextPersonal.state = state;
        changedFields.push('state');
      }
    }

    if (payload.pincode !== undefined) {
      const pin = String(payload.pincode || '').trim();
      if (!isValidIndianPincode(pin)) {
        throw new BadRequestException('Please enter a valid 6-digit Indian PIN code.');
      }
      if (pin !== partner.pincode || pin !== nextPersonal.pincode) {
        updatePatch.pincode = pin;
        nextPersonal.pincode = pin;
        changedFields.push('pincode');
      }
    }

    if (changedFields.length === 0) {
      return {
        success: true,
        message: 'No profile changes were detected.',
        data: this.buildProfileSnapshot(partner)
      };
    }

    updatePatch.personalInfo = nextPersonal;
    const updated =
      (await deliveryPartnerPersistenceService.updatePartner(partner.id, updatePatch)) ||
      partner;

    companyAdminDataService.recordAuditLog({
      tenantId: partner.tenantId,
      module: 'DELIVERY_PARTNER_PROFILE',
      action: 'PARTNER_PROFILE_UPDATED',
      entityType: 'DELIVERY_PARTNER',
      entityId: partner.id,
      description: `Delivery Partner ${updated.fullName} updated permitted profile fields: ${changedFields.join(', ')}.`,
      performedBy: partner.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    return {
      success: true,
      message: 'Personal information updated successfully.',
      data: this.buildProfileSnapshot(updated)
    };
  }

  @Post('photo')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_KYC_DOC_SIZE_BYTES }
    })
  )
  @HttpCode(HttpStatus.OK)
  async uploadProfilePhoto(
    @Headers('authorization') authHeader: string | undefined,
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @UploadedFile() file: Express.Multer.File | undefined
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    this.assertEditableAccount(partner);

    if (!file) {
      throw new BadRequestException(
        'Please select a valid JPG, PNG, or WEBP profile photo (max 5 MB).'
      );
    }

    const stored = await storageService.uploadPartnerKycDocument(
      file.buffer,
      file.originalname,
      file.mimetype
    );
    if (!ALLOWED_PROFILE_IMAGE_MIMES.has(stored.mimeType.toLowerCase())) {
      await storageService.deletePartnerDocumentFile(stored.storageKey);
      throw new BadRequestException(
        'Profile photo must be an image file (JPG, PNG, or WEBP). PDF files are not allowed.'
      );
    }

    const docs: PartnerKycDocumentRecord[] = Array.isArray(partner.kycDocuments)
      ? [...partner.kycDocuments]
      : [];
    const existingIdx = docs.findIndex((d) => d.docType === 'PROFILE_PHOTO');
    const nowIso = new Date().toISOString();
    const keepApproved =
      partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';

    let newDoc: PartnerKycDocumentRecord;
    if (existingIdx >= 0) {
      const prev = docs[existingIdx];
      newDoc = {
        id: `dpdoc-${Date.now()}-${crypto.randomInt(100, 999)}`,
        docType: 'PROFILE_PHOTO',
        title: PARTNER_DOC_TITLES.PROFILE_PHOTO,
        fileName: stored.fileName,
        fileSize: stored.fileSize,
        mimeType: stored.mimeType,
        storageKey: stored.storageKey,
        storageProvider: stored.storageProvider,
        version: (prev.version || 1) + 1,
        uploadedAt: stored.uploadedAt,
        verificationStatus: keepApproved ? 'APPROVED' : 'PENDING',
        previousVersions: [
          {
            id: prev.id,
            version: prev.version,
            fileName: prev.fileName,
            fileSize: prev.fileSize,
            mimeType: prev.mimeType,
            storageKey: prev.storageKey,
            storageProvider: prev.storageProvider,
            uploadedAt: prev.uploadedAt,
            verificationStatus: prev.verificationStatus,
            rejectionReason: prev.rejectionReason,
            reviewedAt: prev.reviewedAt,
            reviewedBy: prev.reviewedBy,
            replacedAt: nowIso
          },
          ...(prev.previousVersions || [])
        ]
      };
      docs[existingIdx] = newDoc;
    } else {
      newDoc = {
        id: `dpdoc-${Date.now()}-${crypto.randomInt(100, 999)}`,
        docType: 'PROFILE_PHOTO',
        title: PARTNER_DOC_TITLES.PROFILE_PHOTO,
        fileName: stored.fileName,
        fileSize: stored.fileSize,
        mimeType: stored.mimeType,
        storageKey: stored.storageKey,
        storageProvider: stored.storageProvider,
        version: 1,
        uploadedAt: stored.uploadedAt,
        verificationStatus: keepApproved ? 'APPROVED' : 'PENDING'
      };
      docs.push(newDoc);
    }

    const updated =
      (await deliveryPartnerPersistenceService.updatePartner(partner.id, {
        kycDocuments: docs
      })) || partner;

    companyAdminDataService.recordAuditLog({
      tenantId: partner.tenantId,
      module: 'DELIVERY_PARTNER_PROFILE',
      action: 'PARTNER_PROFILE_PHOTO_UPDATED',
      entityType: 'DELIVERY_PARTNER',
      entityId: partner.id,
      description: `Delivery Partner ${updated.fullName} updated profile photo (v${newDoc.version}).`,
      performedBy: partner.id,
      performedByRole: DELIVERY_PARTNER_ROLE,
      severity: 'SUCCESS',
      status: 'SUCCESS'
    });

    return {
      success: true,
      message: 'Profile photo updated securely.',
      data: this.buildProfileSnapshot(updated)
    };
  }

  @Delete('photo')
  @HttpCode(HttpStatus.OK)
  async deleteProfilePhoto(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    this.assertEditableAccount(partner);

    if (!DRAFT_ONLY_PHOTO_REMOVE_STATUSES.has(partner.kycStatus)) {
      throw new ConflictException(
        'Profile photo is mandatory after KYC submission and can only be replaced, not removed.'
      );
    }

    const docs: PartnerKycDocumentRecord[] = Array.isArray(partner.kycDocuments)
      ? [...partner.kycDocuments]
      : [];
    const idx = docs.findIndex((d) => d.docType === 'PROFILE_PHOTO');
    if (idx < 0) {
      throw new NotFoundException('No profile photo found to remove.');
    }

    const [removed] = docs.splice(idx, 1);
    if (!removed.previousVersions?.length && removed.storageProvider === 'LOCAL_OBJECT_STORAGE') {
      await storageService.deletePartnerDocumentFile(removed.storageKey);
    }

    const updated =
      (await deliveryPartnerPersistenceService.updatePartner(partner.id, {
        kycDocuments: docs
      })) || partner;

    return {
      success: true,
      message: 'Profile photo removed from draft profile.',
      data: this.buildProfileSnapshot(updated)
    };
  }

  @Get('photo/file')
  async downloadOwnProfilePhoto(
    @Headers('authorization') authHeader: string | undefined,
    @Headers('x-tenant-id') headerTenantId: string | undefined,
    @Res() res: any
  ) {
    const partner = await this.loadOwnedPartner(authHeader, headerTenantId);
    const docs = Array.isArray(partner.kycDocuments) ? partner.kycDocuments : [];
    const target = docs.find((d) => d.docType === 'PROFILE_PHOTO');
    if (!target) {
      throw new NotFoundException('Profile photo not found.');
    }

    const { filePath, mimeType } = storageService.getPartnerDocumentFilePath(
      target.storageKey
    );
    res.setHeader('Content-Type', mimeType);
    res.setHeader('Cache-Control', 'private, no-store');
    res.setHeader(
      'Content-Disposition',
      `inline; filename="${target.fileName.replace(/"/g, '')}"`
    );
    return res.sendFile(filePath);
  }
}
