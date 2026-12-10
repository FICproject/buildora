import { ConflictException, Logger } from '@nestjs/common';
import mongoose, { Model, Schema } from 'mongoose';
import {
  DELIVERY_PARTNER_ROLE,
  DeliveryPartnerAccountStatus
} from '../delivery-partner-auth.util';

export type DeliveryPartnerKycStatus =
  | 'NOT_STARTED'
  | 'NOT_SUBMITTED'
  | 'DRAFT'
  | 'SUBMITTED'
  | 'UNDER_REVIEW'
  | 'APPROVED'
  | 'VERIFIED'
  | 'REJECTED'
  | 'RESUBMISSION_REQUIRED';

export type DeliveryPartnerAvailabilityStatus = 'OFFLINE' | 'ONLINE' | 'BUSY';

export interface PartnerPersonalInfoRecord {
  fullName: string;
  dateOfBirth?: string;
  gender?: 'MALE' | 'FEMALE' | 'OTHER';
  residentialAddress?: string;
  state: string;
  district?: string;
  city: string;
  pincode: string;
}

export interface PartnerIdentityInfoRecord {
  aadhaarNumberEncrypted?: string;
  aadhaarNumberMasked?: string;
  panNumberEncrypted?: string;
  panNumberMasked?: string;
}

export interface PartnerDrivingLicenceRecord {
  licenceNumberEncrypted?: string;
  licenceNumberMasked?: string;
  holderName?: string;
  issueDate?: string;
  expiryDate?: string;
  category?: string;
}

export interface PartnerVehicleDetailsRecord {
  vehicleType: string;
  vehicleLabel?: string;
  maxWeightKg?: number;
  registrationNumber: string;
  makeModel?: string;
  ownershipType?: 'OWNED' | 'RENTED' | 'FLEET';
}

export interface PartnerBankDetailsRecord {
  accountHolderName: string;
  bankName: string;
  accountNumberEncrypted?: string;
  accountNumberMasked?: string;
  ifsc: string;
  accountType?: 'SAVINGS' | 'CURRENT';
}

export interface PartnerKycDocumentVersion {
  id: string;
  version: number;
  fileName: string;
  fileSize: number;
  mimeType: string;
  storageKey: string;
  storageProvider: string;
  fileDataBase64?: string;
  docNumberEncrypted?: string;
  docNumberMasked?: string;
  uploadedAt: string;
  verificationStatus: 'PENDING' | 'APPROVED' | 'REJECTED' | 'REUPLOAD_REQUIRED' | 'RESUBMITTED';
  rejectionReason?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  replacedAt: string;
}

export interface PartnerKycDocumentRecord {
  id: string;
  docType: string;
  title: string;
  fileName: string;
  fileSize: number;
  mimeType: string;
  storageKey: string;
  storageProvider: string;
  fileDataBase64?: string;
  docNumberEncrypted?: string;
  docNumberMasked?: string;
  requestId?: string;
  version: number;
  uploadedAt: string;
  verificationStatus: 'PENDING' | 'APPROVED' | 'REJECTED' | 'REUPLOAD_REQUIRED' | 'RESUBMITTED';
  rejectionReason?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  previousVersions?: PartnerKycDocumentVersion[];
}

export interface PartnerAdditionalDocRequest {
  id: string;
  documentName: string;
  instructions?: string;
  isMandatory: boolean;
  status: 'NOT_UPLOADED' | 'UPLOADED' | 'APPROVED' | 'REJECTED';
  latestDocumentId?: string;
  rejectionReason?: string;
  requestedAt: string;
  requestedBy: string;
  updatedAt: string;
}

export interface PartnerKycSubmissionHistoryEntry {
  version: number;
  submittedAt: string;
  status: DeliveryPartnerKycStatus;
  reviewedAt?: string;
  reviewedBy?: string;
  rejectionReason?: string;
  adminRemarks?: string;
}

export interface DeliveryPartnerProfileRecord {
  id: string;
  tenantId: string;
  fullName: string;
  phone: string;
  email?: string;
  city: string;
  state: string;
  pincode: string;
  referralCode?: string;
  role: typeof DELIVERY_PARTNER_ROLE;
  status: DeliveryPartnerAccountStatus;
  kycStatus: DeliveryPartnerKycStatus;
  availabilityStatus?: DeliveryPartnerAvailabilityStatus;
  availabilityUpdatedAt?: string;
  rejectionReason?: string;
  suspensionReason?: string;
  adminRemarks?: string;
  isPhoneVerified: boolean;
  termsAccepted: boolean;
  termsAcceptedAt: string;
  kycTermsAccepted?: boolean;
  kycTermsAcceptedAt?: string;
  personalInfo?: PartnerPersonalInfoRecord;
  identityInfo?: PartnerIdentityInfoRecord;
  drivingLicence?: PartnerDrivingLicenceRecord;
  vehicleDetails?: PartnerVehicleDetailsRecord;
  bankDetails?: PartnerBankDetailsRecord;
  kycDocuments?: PartnerKycDocumentRecord[];
  kycDocumentRequests?: PartnerAdditionalDocRequest[];
  submissionVersion?: number;
  kycSubmissionHistory?: PartnerKycSubmissionHistoryEntry[];
  kycSubmittedAt?: string;
  kycReviewedAt?: string;
  kycReviewedBy?: string;
  lastLoginAt?: string;
  createdAt: string;
  updatedAt: string;
}

const DeliveryPartnerProfileSchema = new Schema(
  {
    id: { type: String, required: true, unique: true },
    tenantId: { type: String, required: true, index: true },
    fullName: { type: String, required: true },
    phone: { type: String, required: true, unique: true, index: true },
    email: { type: String, sparse: true, index: true },
    city: { type: String, required: true },
    state: { type: String, required: true },
    pincode: { type: String, required: true },
    referralCode: { type: String },
    role: { type: String, default: DELIVERY_PARTNER_ROLE },
    status: { type: String, default: 'KYC_PENDING', index: true },
    kycStatus: { type: String, default: 'NOT_SUBMITTED', index: true },
    availabilityStatus: { type: String, default: 'OFFLINE', index: true },
    availabilityUpdatedAt: { type: String },
    rejectionReason: { type: String },
    suspensionReason: { type: String },
    isPhoneVerified: { type: Boolean, default: true },
    termsAccepted: { type: Boolean, default: true },
    termsAcceptedAt: { type: String },
    lastLoginAt: { type: String },
    createdAt: { type: String },
    updatedAt: { type: String }
  },
  { collection: 'delivery_partner_profiles', strict: false }
);

DeliveryPartnerProfileSchema.index({ tenantId: 1, phone: 1 });
DeliveryPartnerProfileSchema.index({ tenantId: 1, status: 1 });
DeliveryPartnerProfileSchema.index({ tenantId: 1, kycStatus: 1 });

export const DeliveryPartnerProfileModel: Model<any> =
  mongoose.models.DeliveryPartnerProfile ||
  mongoose.model('DeliveryPartnerProfile', DeliveryPartnerProfileSchema);

function stripMongoFields(doc: any): DeliveryPartnerProfileRecord {
  const clean = { ...doc };
  delete clean._id;
  delete clean.__v;
  return clean as DeliveryPartnerProfileRecord;
}

export class DeliveryPartnerPersistenceService {
  private readonly logger = new Logger(DeliveryPartnerPersistenceService.name);
  private readonly memoryById = new Map<string, DeliveryPartnerProfileRecord>();
  private readonly memoryByPhone = new Map<string, DeliveryPartnerProfileRecord>();

  private isDbConnected(): boolean {
    return mongoose.connection.readyState === 1;
  }

  getCachedById(id: string): DeliveryPartnerProfileRecord | null {
    return this.memoryById.get(id) || null;
  }

  listCachedByTenant(tenantId: string): DeliveryPartnerProfileRecord[] {
    return Array.from(this.memoryById.values()).filter(
      (r) => !tenantId || r.tenantId === tenantId
    );
  }

  async findById(id: string): Promise<DeliveryPartnerProfileRecord | null> {
    if (!id) return null;
    if (this.isDbConnected()) {
      try {
        const doc = await DeliveryPartnerProfileModel.findOne({ id }).lean().exec();
        if (doc) {
          const record = stripMongoFields(doc);
          this.cache(record);
          return record;
        }
      } catch (err: any) {
        this.logger.warn(`findById DB lookup failed: ${err.message}`);
      }
    }
    return this.memoryById.get(id) || null;
  }

  async findByPhone(phone: string): Promise<DeliveryPartnerProfileRecord | null> {
    if (!phone) return null;
    if (this.isDbConnected()) {
      try {
        const doc = await DeliveryPartnerProfileModel.findOne({ phone }).lean().exec();
        if (doc) {
          const record = stripMongoFields(doc);
          this.cache(record);
          return record;
        }
      } catch (err: any) {
        this.logger.warn(`findByPhone DB lookup failed: ${err.message}`);
      }
    }
    return this.memoryByPhone.get(phone) || null;
  }

  async findByEmail(email: string): Promise<DeliveryPartnerProfileRecord | null> {
    const normalized = email.trim().toLowerCase();
    if (!normalized) return null;
    if (this.isDbConnected()) {
      try {
        const doc = await DeliveryPartnerProfileModel.findOne({ email: normalized }).lean().exec();
        if (doc) {
          const record = stripMongoFields(doc);
          this.cache(record);
          return record;
        }
      } catch (err: any) {
        this.logger.warn(`findByEmail DB lookup failed: ${err.message}`);
      }
    }
    for (const item of this.memoryById.values()) {
      if (item.email && item.email.toLowerCase() === normalized) {
        return item;
      }
    }
    return null;
  }

  async listByTenant(tenantId: string): Promise<DeliveryPartnerProfileRecord[]> {
    if (this.isDbConnected()) {
      try {
        const docs = await DeliveryPartnerProfileModel.find({ tenantId })
          .sort({ updatedAt: -1, createdAt: -1 })
          .lean()
          .exec();
        const records = docs.map(stripMongoFields);
        for (const r of records) {
          this.cache(r);
        }
        return records;
      } catch (err: any) {
        this.logger.warn(`listByTenant DB lookup failed: ${err.message}`);
      }
    }

    return Array.from(this.memoryById.values())
      .filter((r) => r.tenantId === tenantId)
      .sort((a, b) => (b.updatedAt || b.createdAt).localeCompare(a.updatedAt || a.createdAt));
  }

  async createPartner(record: DeliveryPartnerProfileRecord): Promise<DeliveryPartnerProfileRecord> {
    const existingPhone = await this.findByPhone(record.phone);
    if (existingPhone) {
      throw new ConflictException(
        'A Delivery Partner account with this mobile number already exists.'
      );
    }

    if (record.email) {
      const normalizedEmail = record.email.trim().toLowerCase();
      const existingEmail = await this.findByEmail(normalizedEmail);
      if (existingEmail) {
        throw new ConflictException(
          'A Delivery Partner account with this email address already exists.'
        );
      }
      record.email = normalizedEmail;
    }

    this.cache(record);

    if (this.isDbConnected()) {
      try {
        await DeliveryPartnerProfileModel.create(record);
      } catch (err: any) {
        if (err?.code === 11000) {
          throw new ConflictException(
            'Duplicate Delivery Partner registration detected for this phone or email.'
          );
        }
        this.logger.warn(`Mongo createPartner failed: ${err.message}`);
      }
    }

    return record;
  }

  async updatePartner(
    id: string,
    patch: Partial<DeliveryPartnerProfileRecord>
  ): Promise<DeliveryPartnerProfileRecord | null> {
    const current = await this.findById(id);
    if (!current) return null;
    const updated: DeliveryPartnerProfileRecord = {
      ...current,
      ...patch,
      updatedAt: new Date().toISOString()
    };
    this.cache(updated);

    if (this.isDbConnected()) {
      try {
        await DeliveryPartnerProfileModel.findOneAndUpdate(
          { id },
          { $set: { ...patch, updatedAt: updated.updatedAt } },
          { new: true }
        ).exec();
      } catch (err: any) {
        this.logger.warn(`Mongo updatePartner failed: ${err.message}`);
      }
    }

    return updated;
  }

  async deleteByIdForTest(id: string): Promise<void> {
    const existing = this.memoryById.get(id);
    if (existing) {
      this.memoryByPhone.delete(existing.phone);
      this.memoryById.delete(id);
    }
    if (this.isDbConnected()) {
      await DeliveryPartnerProfileModel.deleteOne({ id }).exec();
    }
  }

  private cache(record: DeliveryPartnerProfileRecord) {
    this.memoryById.set(record.id, record);
    this.memoryByPhone.set(record.phone, record);
  }
}

export const deliveryPartnerPersistenceService = new DeliveryPartnerPersistenceService();
