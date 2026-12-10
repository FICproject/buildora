import {
  ALLOWED_KYC_DOC_MIME_TYPES,
  MAX_KYC_DOC_SIZE_BYTES,
  maskAadhaar,
  maskBankAccount,
  maskPan,
  validateAadhaar,
  validateBankAccount,
  validateBankName,
  validateIFSC,
  validatePAN
} from '@buildora/validation';
import { BadRequestException } from '@nestjs/common';
import { VEHICLE_CAPACITY_SPECS } from '../orders/services/fulfilment-lifecycle.service';
import { vendorSecurityService } from '../vendors/services/vendor-security.service';
import { isValidIndianPincode } from './delivery-partner-auth.util';
import {
  DeliveryPartnerKycStatus,
  DeliveryPartnerProfileRecord,
  PartnerKycDocumentRecord
} from './services/delivery-partner-persistence.service';

export const ALLOWED_PARTNER_KYC_DOC_TYPES = [
  'PROFILE_PHOTO',
  'AADHAAR_FRONT',
  'AADHAAR_BACK',
  'PAN_CARD',
  'DRIVING_LICENCE_FRONT',
  'DRIVING_LICENCE_BACK',
  'VEHICLE_RC',
  'INSURANCE',
  'POLLUTION_CERTIFICATE',
  'BANK_PROOF',
  'ADDITIONAL'
] as const;

export type PartnerKycDocType = (typeof ALLOWED_PARTNER_KYC_DOC_TYPES)[number];

export const PARTNER_DOC_TITLES: Record<PartnerKycDocType, string> = {
  PROFILE_PHOTO: 'Delivery Partner Profile Photo',
  AADHAAR_FRONT: 'Aadhaar Card (Front)',
  AADHAAR_BACK: 'Aadhaar Card (Back)',
  PAN_CARD: 'PAN Card',
  DRIVING_LICENCE_FRONT: 'Driving Licence (Front)',
  DRIVING_LICENCE_BACK: 'Driving Licence (Back)',
  VEHICLE_RC: 'Vehicle Registration Certificate (RC)',
  INSURANCE: 'Vehicle Insurance Policy',
  POLLUTION_CERTIFICATE: 'Pollution Under Control (PUC) Certificate',
  BANK_PROOF: 'Cancelled Cheque / Bank Passbook Front',
  ADDITIONAL: 'Additional Verification Document'
};

export const SUPPORTED_LICENCE_CATEGORIES = [
  'MCWOG',
  'MCWG',
  'LMV',
  'LMV-TR',
  'TRANS',
  'HGV'
] as const;

export const PARTNER_VEHICLE_CATALOG = VEHICLE_CAPACITY_SPECS.map((spec) => {
  const allowedLicenceCategories =
    spec.code === 'TWO_WHEELER'
      ? ['MCWG', 'MCWOG']
      : spec.code === 'HEAVY_GOODS_VEHICLE'
        ? ['TRANS', 'HGV']
        : ['LMV', 'LMV-TR', 'TRANS'];
  return {
    code: spec.code,
    label: spec.label,
    maxWeightKg: spec.maxWeightKg,
    suitability: spec.suitability,
    requiresDrivingLicence: true,
    requiresRcDocument: true,
    allowedLicenceCategories
  };
});

export const EDITABLE_KYC_STATUSES = new Set<DeliveryPartnerKycStatus>([
  'NOT_STARTED',
  'NOT_SUBMITTED',
  'DRAFT',
  'REJECTED',
  'RESUBMISSION_REQUIRED'
]);

export function canPartnerEditKyc(record: DeliveryPartnerProfileRecord): boolean {
  if (record.status === 'SUSPENDED') return false;
  return EDITABLE_KYC_STATUSES.has(record.kycStatus);
}

export function maskDrivingLicence(raw?: string): string {
  const clean = String(raw || '').trim().toUpperCase().replace(/\s+/g, '');
  if (!clean) return '';
  if (clean.length <= 6) return 'XXXXXX';
  return `${clean.slice(0, 4)}${'X'.repeat(Math.max(4, clean.length - 7))}${clean.slice(-3)}`;
}

export function validateIndianVehicleRegistration(raw?: string): {
  isValid: boolean;
  normalized?: string;
  error?: string;
} {
  const clean = String(raw || '').trim().toUpperCase().replace(/\s+/g, '');
  if (!clean) {
    return { isValid: false, error: 'Vehicle registration number is required.' };
  }
  if (!/^[A-Z]{2}[0-9]{1,2}[A-Z]{0,3}[0-9]{4}$/.test(clean)) {
    return {
      isValid: false,
      error: 'Enter a valid Indian registration number (e.g., KA01AB1234).'
    };
  }
  return { isValid: true, normalized: clean };
}

export function validateDrivingLicenceNumber(raw?: string): {
  isValid: boolean;
  normalized?: string;
  error?: string;
} {
  const clean = String(raw || '').trim().toUpperCase().replace(/[\s-]+/g, '');
  if (!clean) {
    return { isValid: false, error: 'Driving licence number is required.' };
  }
  if (!/^[A-Z]{2}[0-9]{2}[0-9A-Z]{6,13}$/.test(clean)) {
    return {
      isValid: false,
      error: 'Enter a valid Indian Driving Licence number (e.g., KA0120180012345).'
    };
  }
  return { isValid: true, normalized: clean };
}

export function validateDateOfBirthAge18Plus(dobIso?: string): {
  isValid: boolean;
  normalized?: string;
  error?: string;
} {
  const val = String(dobIso || '').trim();
  if (!val) return { isValid: false, error: 'Date of birth is required.' };
  const parsed = new Date(val);
  if (Number.isNaN(parsed.getTime())) {
    return { isValid: false, error: 'Enter a valid date of birth (YYYY-MM-DD).' };
  }
  const now = new Date();
  let age = now.getUTCFullYear() - parsed.getUTCFullYear();
  const mDiff = now.getUTCMonth() - parsed.getUTCMonth();
  if (mDiff < 0 || (mDiff === 0 && now.getUTCDate() < parsed.getUTCDate())) {
    age -= 1;
  }
  if (age < 18 || age > 75) {
    return { isValid: false, error: 'Delivery partner must be between 18 and 75 years of age.' };
  }
  return { isValid: true, normalized: val.slice(0, 10) };
}

export function validateDrivingLicenceDates(issueDateStr?: string, expiryDateStr?: string): {
  isValid: boolean;
  issueDate?: string;
  expiryDate?: string;
  error?: string;
} {
  const expRaw = String(expiryDateStr || '').trim();
  if (!expRaw) {
    return { isValid: false, error: 'Driving licence expiry date is required.' };
  }
  const exp = new Date(expRaw);
  if (Number.isNaN(exp.getTime())) {
    return { isValid: false, error: 'Enter a valid licence expiry date (YYYY-MM-DD).' };
  }

  const today = new Date();
  today.setUTCHours(0, 0, 0, 0);
  if (exp.getTime() <= today.getTime()) {
    return {
      isValid: false,
      error: 'Driving licence appears expired. Please provide an active, unexpired licence.'
    };
  }

  const issueRaw = String(issueDateStr || '').trim();
  if (issueRaw) {
    const issue = new Date(issueRaw);
    if (Number.isNaN(issue.getTime())) {
      return { isValid: false, error: 'Enter a valid licence issue date (YYYY-MM-DD).' };
    }
    if (issue.getTime() > today.getTime()) {
      return { isValid: false, error: 'Licence issue date cannot be in the future.' };
    }
    if (issue.getTime() >= exp.getTime()) {
      return { isValid: false, error: 'Licence expiry date must be after the issue date.' };
    }
  }

  return {
    isValid: true,
    ...(issueRaw ? { issueDate: issueRaw.slice(0, 10) } : {}),
    expiryDate: expRaw.slice(0, 10)
  };
}

export function getKycRequirementsPayload() {
  return {
    estimatedProcessingTime: null,
    uploadLimits: {
      maxFileSizeBytes: MAX_KYC_DOC_SIZE_BYTES,
      maxFileSizeMb: 5,
      allowedMimeTypes: [...ALLOWED_KYC_DOC_MIME_TYPES],
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf']
    },
    identityRules: {
      aadhaarRequired: true,
      aadhaarFrontRequired: true,
      aadhaarBackRequired: true,
      panRequired: true,
      profilePhotoRequired: true
    },
    drivingLicenceRules: {
      required: true,
      frontRequired: true,
      backRequired: false,
      supportedCategories: [...SUPPORTED_LICENCE_CATEGORIES]
    },
    vehicleRules: {
      required: true,
      rcRequired: true,
      insuranceSupported: true,
      pucSupported: true,
      vehicleCatalog: PARTNER_VEHICLE_CATALOG
    },
    bankRules: {
      required: true,
      proofRequired: true,
      supportedAccountTypes: ['SAVINGS', 'CURRENT']
    },
    mandatoryDocTypes: [
      'PROFILE_PHOTO',
      'AADHAAR_FRONT',
      'AADHAAR_BACK',
      'PAN_CARD',
      'DRIVING_LICENCE_FRONT',
      'VEHICLE_RC',
      'BANK_PROOF'
    ]
  };
}

export function findVehicleCatalogEntry(code?: string) {
  const normalized = String(code || '').trim().toUpperCase();
  return PARTNER_VEHICLE_CATALOG.find((v) => v.code === normalized) || null;
}

export function sanitizePartnerDocumentForClient(
  doc: PartnerKycDocumentRecord,
  routePrefix: '/delivery-partner/kyc/documents' | `/company-admin/delivery-partners/${string}/kyc`
) {
  return {
    id: doc.id,
    docType: doc.docType,
    title: doc.title,
    fileName: doc.fileName,
    fileSize: doc.fileSize,
    mimeType: doc.mimeType,
    docNumberMasked: doc.docNumberMasked || null,
    requestId: doc.requestId || null,
    version: doc.version,
    uploadedAt: doc.uploadedAt,
    verificationStatus: doc.verificationStatus,
    rejectionReason: doc.rejectionReason || null,
    reviewedAt: doc.reviewedAt || null,
    previousVersionCount: Array.isArray(doc.previousVersions) ? doc.previousVersions.length : 0,
    downloadPath: `${routePrefix}/${encodeURIComponent(doc.id)}/file`
  };
}

export function sanitizePartnerKycResponse(
  record: DeliveryPartnerProfileRecord,
  isAdminView = false
) {
  const docRoutePrefix = isAdminView
    ? (`/company-admin/delivery-partners/${encodeURIComponent(record.id)}/kyc` as const)
    : ('/delivery-partner/kyc/documents' as const);

  const docs = Array.isArray(record.kycDocuments) ? record.kycDocuments : [];
  const docReqs = Array.isArray(record.kycDocumentRequests) ? record.kycDocumentRequests : [];
  const reqs = getKycRequirementsPayload();

  const missingRequirements = computeMissingSubmissionItems(record);

  return {
    partner: {
      id: record.id,
      tenantId: record.tenantId,
      fullName: record.personalInfo?.fullName || record.fullName,
      phone: record.phone,
      email: record.email || null,
      city: record.personalInfo?.city || record.city,
      state: record.personalInfo?.state || record.state,
      pincode: record.personalInfo?.pincode || record.pincode,
      role: record.role,
      status: record.status,
      kycStatus: record.kycStatus
    },
    accountStatus: record.status,
    kycStatus: record.kycStatus,
    submissionVersion: record.submissionVersion || 0,
    submissionHistory: Array.isArray(record.kycSubmissionHistory)
      ? record.kycSubmissionHistory
      : [],
    submittedAt: record.kycSubmittedAt || null,
    reviewedAt: record.kycReviewedAt || null,
    updatedAt: record.updatedAt || record.createdAt,
    rejectionReason: record.rejectionReason || null,
    suspensionReason: record.suspensionReason || null,
    adminRemarks: record.adminRemarks || null,
    canEdit: canPartnerEditKyc(record),
    canSubmit: canPartnerEditKyc(record) && missingRequirements.length === 0,
    canResubmit:
      record.kycStatus === 'REJECTED' || record.kycStatus === 'RESUBMISSION_REQUIRED',
    missingRequirements,
    requirements: reqs,
    onboarding: {
      personalInfo: {
        fullName: record.personalInfo?.fullName || record.fullName,
        dateOfBirth: record.personalInfo?.dateOfBirth || '',
        gender: record.personalInfo?.gender || '',
        phone: record.phone,
        email: record.email || '',
        residentialAddress: record.personalInfo?.residentialAddress || '',
        state: record.personalInfo?.state || record.state,
        district: record.personalInfo?.district || '',
        city: record.personalInfo?.city || record.city,
        pincode: record.personalInfo?.pincode || record.pincode
      },
      identityInfo: {
        hasAadhaar: Boolean(record.identityInfo?.aadhaarNumberEncrypted),
        aadhaarNumberMasked: record.identityInfo?.aadhaarNumberMasked || '',
        hasPan: Boolean(record.identityInfo?.panNumberEncrypted),
        panNumberMasked: record.identityInfo?.panNumberMasked || ''
      },
      drivingLicence: {
        hasLicenceNumber: Boolean(record.drivingLicence?.licenceNumberEncrypted),
        licenceNumberMasked: record.drivingLicence?.licenceNumberMasked || '',
        holderName: record.drivingLicence?.holderName || '',
        issueDate: record.drivingLicence?.issueDate || '',
        expiryDate: record.drivingLicence?.expiryDate || '',
        category: record.drivingLicence?.category || ''
      },
      vehicleDetails: {
        vehicleType: record.vehicleDetails?.vehicleType || '',
        vehicleLabel: record.vehicleDetails?.vehicleLabel || '',
        maxWeightKg: record.vehicleDetails?.maxWeightKg || null,
        registrationNumber: record.vehicleDetails?.registrationNumber || '',
        makeModel: record.vehicleDetails?.makeModel || '',
        ownershipType: record.vehicleDetails?.ownershipType || 'OWNED'
      },
      bankDetails: {
        accountHolderName: record.bankDetails?.accountHolderName || '',
        bankName: record.bankDetails?.bankName || '',
        hasAccountNumber: Boolean(record.bankDetails?.accountNumberEncrypted),
        accountNumberMasked: record.bankDetails?.accountNumberMasked || '',
        ifsc: record.bankDetails?.ifsc || '',
        accountType: record.bankDetails?.accountType || 'SAVINGS'
      },
      termsAccepted: Boolean(record.kycTermsAccepted)
    },
    documents: docs.map((d) => sanitizePartnerDocumentForClient(d, docRoutePrefix)),
    additionalRequests: docReqs
  };
}

export function computeMissingSubmissionItems(record: DeliveryPartnerProfileRecord): string[] {
  const missing: string[] = [];
  const p = record.personalInfo;
  if (!p?.fullName || p.fullName.trim().length < 2) missing.push('Personal Info: Full Name');
  if (!p?.dateOfBirth || !validateDateOfBirthAge18Plus(p.dateOfBirth).isValid) {
    missing.push('Personal Info: Date of Birth (18+ required)');
  }
  if (!p?.residentialAddress || p.residentialAddress.trim().length < 5) {
    missing.push('Personal Info: Residential Address');
  }
  if (!p?.city?.trim() || !p?.state?.trim() || !isValidIndianPincode(p?.pincode || '')) {
    missing.push('Personal Info: Valid City, State & 6-digit PIN');
  }

  if (!record.identityInfo?.aadhaarNumberEncrypted) missing.push('Identity: Aadhaar Number');
  if (!record.identityInfo?.panNumberEncrypted) missing.push('Identity: PAN Number');

  const vSpec = findVehicleCatalogEntry(record.vehicleDetails?.vehicleType);
  if (!vSpec) {
    missing.push('Vehicle: Supported BUILDORA 60 Vehicle Type');
  }
  if (
    !record.vehicleDetails?.registrationNumber ||
    !validateIndianVehicleRegistration(record.vehicleDetails.registrationNumber).isValid
  ) {
    missing.push('Vehicle: Valid Registration Number');
  }

  if (!record.drivingLicence?.licenceNumberEncrypted) {
    missing.push('Driving Licence: Licence Number');
  }
  if (!record.drivingLicence?.holderName?.trim()) {
    missing.push('Driving Licence: Holder Name');
  }
  if (!record.drivingLicence?.category?.trim()) {
    missing.push('Driving Licence: Licence Category');
  } else if (
    vSpec &&
    !vSpec.allowedLicenceCategories.includes(record.drivingLicence.category.trim().toUpperCase())
  ) {
    missing.push(
      `Driving Licence: Category ${record.drivingLicence.category} is incompatible with ${vSpec.label} (Requires: ${vSpec.allowedLicenceCategories.join(' / ')})`
    );
  }
  if (
    !record.drivingLicence?.expiryDate ||
    !validateDrivingLicenceDates(record.drivingLicence.issueDate, record.drivingLicence.expiryDate)
      .isValid
  ) {
    missing.push('Driving Licence: Unexpired Expiry Date');
  }

  if (!record.bankDetails?.accountHolderName?.trim()) {
    missing.push('Bank Details: Account Holder Name');
  }
  if (!record.bankDetails?.bankName?.trim()) {
    missing.push('Bank Details: Bank Name');
  }
  if (!record.bankDetails?.accountNumberEncrypted) {
    missing.push('Bank Details: Bank Account Number');
  }
  if (!record.bankDetails?.ifsc || !validateIFSC(record.bankDetails.ifsc).isValid) {
    missing.push('Bank Details: Valid IFSC Code');
  }

  const docs = Array.isArray(record.kycDocuments) ? record.kycDocuments : [];
  for (const reqDocType of getKycRequirementsPayload().mandatoryDocTypes) {
    const match = docs.find((d) => d.docType === reqDocType);
    if (!match) {
      missing.push(`Upload: ${PARTNER_DOC_TITLES[reqDocType]}`);
    } else if (match.verificationStatus === 'REJECTED' || match.verificationStatus === 'REUPLOAD_REQUIRED') {
      missing.push(`Replace Rejected Document: ${PARTNER_DOC_TITLES[reqDocType]}`);
    }
  }

  const docReqs = Array.isArray(record.kycDocumentRequests) ? record.kycDocumentRequests : [];
  for (const extra of docReqs) {
    if (extra.isMandatory && (extra.status === 'NOT_UPLOADED' || extra.status === 'REJECTED')) {
      missing.push(`Additional Document: ${extra.documentName}`);
    }
  }

  if (!record.kycTermsAccepted) {
    missing.push('Verification Declaration & Terms acceptance');
  }

  return missing;
}

export function mergeAndValidateOnboardingPatch(
  existing: DeliveryPartnerProfileRecord,
  body: any,
  mode: 'DRAFT' | 'SUBMIT'
): Partial<DeliveryPartnerProfileRecord> {
  const isSubmit = mode === 'SUBMIT';
  const patch: Partial<DeliveryPartnerProfileRecord> = {};

  const pIn = body?.personalInfo;
  if (pIn && typeof pIn === 'object') {
    const nextPersonal = {
      fullName: String(pIn.fullName ?? existing.personalInfo?.fullName ?? existing.fullName).trim(),
      dateOfBirth:
        pIn.dateOfBirth !== undefined
          ? String(pIn.dateOfBirth || '').trim()
          : existing.personalInfo?.dateOfBirth,
      gender:
        pIn.gender !== undefined
          ? (String(pIn.gender || '').trim().toUpperCase() as any)
          : existing.personalInfo?.gender,
      residentialAddress:
        pIn.residentialAddress !== undefined
          ? String(pIn.residentialAddress || '').trim()
          : existing.personalInfo?.residentialAddress,
      state: String(pIn.state ?? existing.personalInfo?.state ?? existing.state).trim(),
      district:
        pIn.district !== undefined
          ? String(pIn.district || '').trim()
          : existing.personalInfo?.district,
      city: String(pIn.city ?? existing.personalInfo?.city ?? existing.city).trim(),
      pincode: String(pIn.pincode ?? existing.personalInfo?.pincode ?? existing.pincode).trim()
    };

    if (nextPersonal.fullName.length > 0 && nextPersonal.fullName.length < 2) {
      throw new BadRequestException('Full legal name must be at least 2 characters.');
    }
    if (
      nextPersonal.gender &&
      !['MALE', 'FEMALE', 'OTHER'].includes(String(nextPersonal.gender).toUpperCase())
    ) {
      throw new BadRequestException('Gender must be MALE, FEMALE, or OTHER.');
    }
    if (nextPersonal.dateOfBirth) {
      const dobCheck = validateDateOfBirthAge18Plus(nextPersonal.dateOfBirth);
      if (!dobCheck.isValid) throw new BadRequestException(dobCheck.error);
      nextPersonal.dateOfBirth = dobCheck.normalized;
    }
    if (nextPersonal.pincode && !isValidIndianPincode(nextPersonal.pincode)) {
      throw new BadRequestException('Please enter a valid 6-digit Indian PIN code.');
    }
    patch.personalInfo = nextPersonal;
    if (nextPersonal.fullName.length >= 2) patch.fullName = nextPersonal.fullName;
    if (nextPersonal.city) patch.city = nextPersonal.city;
    if (nextPersonal.state) patch.state = nextPersonal.state;
    if (nextPersonal.pincode) patch.pincode = nextPersonal.pincode;
  }

  const idIn = body?.identityInfo;
  if (idIn && typeof idIn === 'object') {
    const nextId = { ...(existing.identityInfo || {}) };
    if (idIn.aadhaarNumber !== undefined && String(idIn.aadhaarNumber).trim() !== '') {
      const rawAadhaar = String(idIn.aadhaarNumber).trim();
      // Ignore already masked display strings echoed back unchanged if encrypted Aadhaar already stored
      if (!rawAadhaar.includes('X') || !existing.identityInfo?.aadhaarNumberEncrypted) {
        const res = validateAadhaar(rawAadhaar);
        if (!res.isValid) throw new BadRequestException(res.error);
        const cleanAadhaar = res.normalized || rawAadhaar.replace(/\D/g, '');
        nextId.aadhaarNumberEncrypted = vendorSecurityService.encryptSensitive(cleanAadhaar);
        nextId.aadhaarNumberMasked = maskAadhaar(cleanAadhaar);
      }
    }
    if (idIn.panNumber !== undefined && String(idIn.panNumber).trim() !== '') {
      const rawPan = String(idIn.panNumber).trim().toUpperCase();
      if (!rawPan.includes('X') || !existing.identityInfo?.panNumberEncrypted) {
        const res = validatePAN(rawPan);
        if (!res.isValid) throw new BadRequestException(res.error);
        const cleanPan = res.normalized || rawPan;
        nextId.panNumberEncrypted = vendorSecurityService.encryptSensitive(cleanPan);
        nextId.panNumberMasked = maskPan(cleanPan);
      }
    }
    patch.identityInfo = nextId;
  }

  const dlIn = body?.drivingLicence;
  if (dlIn && typeof dlIn === 'object') {
    const nextDl = { ...(existing.drivingLicence || {}) };
    if (dlIn.licenceNumber !== undefined && String(dlIn.licenceNumber).trim() !== '') {
      const rawDl = String(dlIn.licenceNumber).trim().toUpperCase();
      if (!rawDl.includes('X') || !existing.drivingLicence?.licenceNumberEncrypted) {
        const res = validateDrivingLicenceNumber(rawDl);
        if (!res.isValid) throw new BadRequestException(res.error);
        const normalized = res.normalized!;
        nextDl.licenceNumberEncrypted = vendorSecurityService.encryptSensitive(normalized);
        nextDl.licenceNumberMasked = maskDrivingLicence(normalized);
      }
    }
    if (dlIn.holderName !== undefined) nextDl.holderName = String(dlIn.holderName || '').trim();
    if (dlIn.issueDate !== undefined) nextDl.issueDate = String(dlIn.issueDate || '').trim();
    if (dlIn.expiryDate !== undefined) nextDl.expiryDate = String(dlIn.expiryDate || '').trim();
    if (dlIn.category !== undefined) {
      const cat = String(dlIn.category || '').trim().toUpperCase();
      if (cat && !SUPPORTED_LICENCE_CATEGORIES.includes(cat as any)) {
        throw new BadRequestException(
          `Unsupported licence category "${cat}". Allowed: ${SUPPORTED_LICENCE_CATEGORIES.join(', ')}.`
        );
      }
      nextDl.category = cat || undefined;
    }

    if (nextDl.expiryDate || isSubmit) {
      const dateCheck = validateDrivingLicenceDates(nextDl.issueDate, nextDl.expiryDate);
      if (!dateCheck.isValid) throw new BadRequestException(dateCheck.error);
      nextDl.issueDate = dateCheck.issueDate;
      nextDl.expiryDate = dateCheck.expiryDate;
    }
    patch.drivingLicence = nextDl;
  }

  const vehIn = body?.vehicleDetails;
  if (vehIn && typeof vehIn === 'object') {
    const nextVeh = { ...(existing.vehicleDetails || ({} as any)) };
    if (vehIn.vehicleType !== undefined && String(vehIn.vehicleType).trim() !== '') {
      const spec = findVehicleCatalogEntry(vehIn.vehicleType);
      if (!spec) {
        throw new BadRequestException(
          `Unsupported vehicle type "${vehIn.vehicleType}". Select from: ${PARTNER_VEHICLE_CATALOG.map((v) => v.code).join(', ')}.`
        );
      }
      nextVeh.vehicleType = spec.code;
      nextVeh.vehicleLabel = spec.label;
      nextVeh.maxWeightKg = spec.maxWeightKg;
    }
    if (vehIn.registrationNumber !== undefined && String(vehIn.registrationNumber).trim() !== '') {
      const regCheck = validateIndianVehicleRegistration(vehIn.registrationNumber);
      if (!regCheck.isValid) throw new BadRequestException(regCheck.error);
      nextVeh.registrationNumber = regCheck.normalized;
    }
    if (vehIn.makeModel !== undefined) nextVeh.makeModel = String(vehIn.makeModel || '').trim();
    if (vehIn.ownershipType !== undefined) {
      const ow = String(vehIn.ownershipType || 'OWNED').trim().toUpperCase();
      if (!['OWNED', 'RENTED', 'FLEET'].includes(ow)) {
        throw new BadRequestException('Vehicle ownershipType must be OWNED, RENTED, or FLEET.');
      }
      nextVeh.ownershipType = ow;
    }
    patch.vehicleDetails = nextVeh;
  }

  const bankIn = body?.bankDetails;
  if (bankIn && typeof bankIn === 'object') {
    const nextBank = { ...(existing.bankDetails || ({} as any)) };
    if (bankIn.accountHolderName !== undefined) {
      nextBank.accountHolderName = String(bankIn.accountHolderName || '').trim();
    }
    if (bankIn.bankName !== undefined && String(bankIn.bankName).trim() !== '') {
      const bankCheck = validateBankName(bankIn.bankName);
      if (!bankCheck.isValid) throw new BadRequestException(bankCheck.error);
      nextBank.bankName = bankCheck.normalized || String(bankIn.bankName).trim();
    }
    if (bankIn.accountNumber !== undefined && String(bankIn.accountNumber).trim() !== '') {
      const rawAcc = String(bankIn.accountNumber).trim();
      if (!rawAcc.includes('X') || !existing.bankDetails?.accountNumberEncrypted) {
        const accCheck = validateBankAccount(rawAcc);
        if (!accCheck.isValid) throw new BadRequestException(accCheck.error);
        const cleanAcc = accCheck.normalized || rawAcc.replace(/\D/g, '');
        nextBank.accountNumberEncrypted = vendorSecurityService.encryptSensitive(cleanAcc);
        nextBank.accountNumberMasked = maskBankAccount(cleanAcc);
      }
    }
    if (bankIn.ifsc !== undefined && String(bankIn.ifsc).trim() !== '') {
      const ifscCheck = validateIFSC(bankIn.ifsc);
      if (!ifscCheck.isValid) throw new BadRequestException(ifscCheck.error);
      nextBank.ifsc = ifscCheck.normalized || String(bankIn.ifsc).trim().toUpperCase();
    }
    if (bankIn.accountType !== undefined) {
      const at = String(bankIn.accountType || 'SAVINGS').trim().toUpperCase();
      if (at !== 'SAVINGS' && at !== 'CURRENT') {
        throw new BadRequestException('Bank accountType must be SAVINGS or CURRENT.');
      }
      nextBank.accountType = at;
    }
    patch.bankDetails = nextBank;
  }

  if (body?.termsAccepted !== undefined) {
    patch.kycTermsAccepted = Boolean(body.termsAccepted);
    if (patch.kycTermsAccepted) {
      patch.kycTermsAcceptedAt = new Date().toISOString();
    }
  }

  const effectiveVehType =
    patch.vehicleDetails?.vehicleType ?? existing.vehicleDetails?.vehicleType;
  const effectiveDlCat =
    patch.drivingLicence?.category ?? existing.drivingLicence?.category;
  if (effectiveVehType && effectiveDlCat) {
    const vSpec = findVehicleCatalogEntry(effectiveVehType);
    if (vSpec && !vSpec.allowedLicenceCategories.includes(effectiveDlCat.toUpperCase())) {
      throw new BadRequestException(
        `Driving Licence category "${effectiveDlCat}" is not valid for ${vSpec.label}. Allowed categories: ${vSpec.allowedLicenceCategories.join(', ')}.`
      );
    }
  }

  return patch;
}
