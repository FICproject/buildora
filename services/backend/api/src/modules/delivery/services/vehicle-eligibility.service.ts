import { BadRequestException, Logger } from '@nestjs/common';
import mongoose, { Model, Schema } from 'mongoose';
import { DeliveryPartnerProfileRecord } from '../../delivery-partners/services/delivery-partner-persistence.service';

export type VehicleTypeCode =
  | 'TWO_WHEELER'
  | 'MINI_TRUCK'
  | 'TATA_ACE'
  | 'PICKUP_VEHICLE'
  | 'LIGHT_COMMERCIAL_VEHICLE'
  | 'HEAVY_GOODS_VEHICLE';

export interface VehicleConfigHistoryEntry {
  updatedAt: string;
  updatedBy: string;
  changes: string;
}

export interface VehicleCapacityConfigRecord {
  code: VehicleTypeCode;
  label: string;
  suitability: string;
  legalMaxWeightKg: number;
  maxWeightKg: number;
  maxLengthCm: number;
  maxWidthCm: number;
  maxHeightCm: number;
  maxPackageCount: number;
  supportedCategories: string[];
  isActive: boolean;
  updatedAt: string;
  updatedBy?: string;
  history: VehicleConfigHistoryEntry[];
}

export interface OrderLoadRequirements {
  totalWeightKg: number;
  hasMissingWeight: boolean;
  maxItemLengthCm: number;
  maxItemWidthCm: number;
  maxItemHeightCm: number;
  packageCount: number;
  categories: string[];
  isFragile: boolean;
  isOversized: boolean;
  requiresManualReview: boolean;
  manualReviewReason?: string;
}

export interface PartnerEligibilityResult {
  eligible: boolean;
  reasons: string[];
  effectiveMaxWeightKg: number;
  vehicleCode: VehicleTypeCode | null;
  suitabilityScore: number;
}

const VehicleCapacityConfigSchema = new Schema(
  {
    code: { type: String, required: true, unique: true, index: true },
    label: { type: String, required: true },
    legalMaxWeightKg: { type: Number, required: true },
    maxWeightKg: { type: Number, required: true },
    isActive: { type: Boolean, default: true },
    updatedAt: { type: String },
  },
  { collection: 'vehicle_capacity_configs', strict: false }
);

export const VehicleCapacityConfigModel: Model<any> =
  mongoose.models.VehicleCapacityConfig ||
  mongoose.model('VehicleCapacityConfig', VehicleCapacityConfigSchema);

const DEFAULT_VEHICLE_CONFIGS: VehicleCapacityConfigRecord[] = [
  {
    code: 'TWO_WHEELER',
    label: 'Two Wheeler',
    suitability: 'Small hardware, adhesives, switches & fasteners (up to 25 kg)',
    legalMaxWeightKg: 25,
    maxWeightKg: 25,
    maxLengthCm: 45,
    maxWidthCm: 35,
    maxHeightCm: 35,
    maxPackageCount: 5,
    supportedCategories: ['Hardware', 'Electrical', 'Adhesives', 'Fasteners', 'Tools'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
  {
    code: 'MINI_TRUCK',
    label: 'Three Wheeler / Cargo Auto',
    suitability: 'Up to 800 kg (cement bags, paint buckets, fittings)',
    legalMaxWeightKg: 800,
    maxWeightKg: 800,
    maxLengthCm: 180,
    maxWidthCm: 130,
    maxHeightCm: 140,
    maxPackageCount: 30,
    supportedCategories: ['Cement', 'Paints', 'Plumbing', 'Electrical', 'Hardware'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
  {
    code: 'TATA_ACE',
    label: 'Tata Ace / Mini Truck',
    suitability: 'Up to 1,000 kg (tiles, CPVC pipes, medium site loads)',
    legalMaxWeightKg: 1000,
    maxWeightKg: 1000,
    maxLengthCm: 220,
    maxWidthCm: 150,
    maxHeightCm: 150,
    maxPackageCount: 50,
    supportedCategories: ['Cement', 'Tiles', 'Plumbing', 'Paints', 'Electrical', 'Hardware'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
  {
    code: 'PICKUP_VEHICLE',
    label: 'Pickup Truck',
    suitability: 'Up to 1,500 kg (multi-pallet hardware & waterproofing)',
    legalMaxWeightKg: 1500,
    maxWeightKg: 1500,
    maxLengthCm: 260,
    maxWidthCm: 170,
    maxHeightCm: 165,
    maxPackageCount: 80,
    supportedCategories: ['Cement', 'Tiles', 'Plumbing', 'Waterproofing', 'Plywood', 'Hardware'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
  {
    code: 'LIGHT_COMMERCIAL_VEHICLE',
    label: 'Light Commercial Vehicle',
    suitability: 'Up to 3,500 kg (plywood, sanitaryware, bulk site supply)',
    legalMaxWeightKg: 3500,
    maxWeightKg: 3500,
    maxLengthCm: 420,
    maxWidthCm: 200,
    maxHeightCm: 200,
    maxPackageCount: 150,
    supportedCategories: ['Cement', 'TMT Steel', 'Tiles', 'Sanitaryware', 'Plywood', 'Plumbing'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
  {
    code: 'HEAVY_GOODS_VEHICLE',
    label: 'Heavy Commercial Vehicle',
    suitability: 'Up to 12,000 kg (bulk cement, TMT steel & project freight)',
    legalMaxWeightKg: 12000,
    maxWeightKg: 12000,
    maxLengthCm: 650,
    maxWidthCm: 240,
    maxHeightCm: 240,
    maxPackageCount: 500,
    supportedCategories: ['Cement', 'TMT Steel', 'Bricks', 'Sand', 'Aggregates', 'Tiles', 'Sanitaryware'],
    isActive: true,
    updatedAt: new Date(0).toISOString(),
    history: [],
  },
];

export function normalizeVehicleCode(raw?: string): VehicleTypeCode | null {
  const s = String(raw || '')
    .trim()
    .toUpperCase()
    .replace(/[\s-]+/g, '_');
  if (!s) return null;
  if (s.includes('TWO') || s.includes('2W') || s.includes('BIKE')) return 'TWO_WHEELER';
  if (s.includes('MINI') || s.includes('THREE') || s.includes('AUTO')) return 'MINI_TRUCK';
  if (s.includes('TATA') || s.includes('ACE')) return 'TATA_ACE';
  if (s.includes('PICKUP')) return 'PICKUP_VEHICLE';
  if (s.includes('LCV') || s.includes('LIGHT')) return 'LIGHT_COMMERCIAL_VEHICLE';
  if (s.includes('HGV') || s.includes('HEAVY')) return 'HEAVY_GOODS_VEHICLE';
  return null;
}

class VehicleEligibilityService {
  private readonly logger = new Logger(VehicleEligibilityService.name);
  private readonly configs = new Map<VehicleTypeCode, VehicleCapacityConfigRecord>(
    DEFAULT_VEHICLE_CONFIGS.map((c) => [c.code, { ...c, history: [...c.history] }])
  );

  private isDbConnected(): boolean {
    return mongoose.connection.readyState === 1;
  }

  async listConfigs(): Promise<VehicleCapacityConfigRecord[]> {
    if (this.isDbConnected()) {
      try {
        const docs = await VehicleCapacityConfigModel.find({}).lean().exec();
        for (const doc of docs) {
          const code = normalizeVehicleCode(doc.code);
          if (code) {
            const clean = { ...doc };
            delete (clean as any)._id;
            delete (clean as any).__v;
            this.configs.set(code, clean as VehicleCapacityConfigRecord);
          }
        }
      } catch (err: any) {
        this.logger.warn(`listConfigs DB read failed: ${err.message}`);
      }
    }
    return DEFAULT_VEHICLE_CONFIGS.map((d) => this.configs.get(d.code) || d);
  }

  normalizeVehicleCode(raw?: string): VehicleTypeCode | null {
    return normalizeVehicleCode(raw);
  }

  getConfigSync(code: VehicleTypeCode): VehicleCapacityConfigRecord {
    return (
      this.configs.get(code) ||
      DEFAULT_VEHICLE_CONFIGS.find((c) => c.code === code) ||
      DEFAULT_VEHICLE_CONFIGS[0]
    );
  }

  async updateConfig(
    codeInput: string,
    patch: {
      maxWeightKg?: number;
      maxLengthCm?: number;
      maxWidthCm?: number;
      maxHeightCm?: number;
      maxPackageCount?: number;
      supportedCategories?: string[];
      isActive?: boolean;
    },
    actor: string
  ): Promise<VehicleCapacityConfigRecord> {
    const code = normalizeVehicleCode(codeInput);
    if (!code) {
      throw new BadRequestException(`Unsupported vehicle type "${codeInput}".`);
    }
    await this.listConfigs();
    const current = this.getConfigSync(code);

    const nextWeight =
      patch.maxWeightKg !== undefined ? Number(patch.maxWeightKg) : current.maxWeightKg;
    if (!Number.isFinite(nextWeight) || nextWeight <= 0) {
      throw new BadRequestException('maxWeightKg must be a positive number.');
    }
    if (nextWeight > current.legalMaxWeightKg) {
      throw new BadRequestException(
        `Configured payload (${nextWeight} kg) cannot exceed verified legal limit (${current.legalMaxWeightKg} kg) for ${current.label}.`
      );
    }

    const nextLength =
      patch.maxLengthCm !== undefined ? Number(patch.maxLengthCm) : current.maxLengthCm;
    const nextWidth =
      patch.maxWidthCm !== undefined ? Number(patch.maxWidthCm) : current.maxWidthCm;
    const nextHeight =
      patch.maxHeightCm !== undefined ? Number(patch.maxHeightCm) : current.maxHeightCm;
    const nextPackages =
      patch.maxPackageCount !== undefined
        ? Math.max(1, Math.round(Number(patch.maxPackageCount)))
        : current.maxPackageCount;

    if (nextLength <= 0 || nextWidth <= 0 || nextHeight <= 0) {
      throw new BadRequestException('Vehicle dimensions must be positive numbers (cm).');
    }

    const nowIso = new Date().toISOString();
    const next: VehicleCapacityConfigRecord = {
      ...current,
      maxWeightKg: nextWeight,
      maxLengthCm: nextLength,
      maxWidthCm: nextWidth,
      maxHeightCm: nextHeight,
      maxPackageCount: nextPackages,
      supportedCategories: Array.isArray(patch.supportedCategories)
        ? patch.supportedCategories.map((c) => String(c).trim()).filter(Boolean)
        : current.supportedCategories,
      isActive: patch.isActive !== undefined ? Boolean(patch.isActive) : current.isActive,
      updatedAt: nowIso,
      updatedBy: actor,
      history: [
        {
          updatedAt: nowIso,
          updatedBy: actor,
          changes: `maxWeightKg=${nextWeight}, dims=${nextLength}x${nextWidth}x${nextHeight}cm, maxPackages=${nextPackages}, active=${patch.isActive ?? current.isActive}`,
        },
        ...(current.history || []).slice(0, 24),
      ],
    };

    this.configs.set(code, next);
    if (this.isDbConnected()) {
      await VehicleCapacityConfigModel.findOneAndUpdate(
        { code },
        { $set: next },
        { upsert: true, new: true }
      ).exec();
    }
    return next;
  }

  computeOrderLoadRequirements(
    items: any[] = [],
    catalogLookup?: (item: any) => any
  ): OrderLoadRequirements {
    let totalWeightKg = 0;
    let hasMissingWeight = false;
    let maxItemLengthCm = 0;
    let maxItemWidthCm = 0;
    let maxItemHeightCm = 0;
    let packageCount = 0;
    const categories = new Set<string>();
    let isFragile = false;
    let isOversized = false;

    for (const item of items) {
      const prod = catalogLookup ? catalogLookup(item) : undefined;
      const qty = Math.max(1, Number(item?.quantity || 1));
      packageCount += qty;

      const unitWeight = Number(
        item?.weightKg ?? prod?.weightKg ?? prod?.weight ?? 0
      );
      if (Number.isFinite(unitWeight) && unitWeight > 0) {
        totalWeightKg += unitWeight * qty;
      } else {
        hasMissingWeight = true;
      }

      const l = Number(item?.lengthCm ?? prod?.lengthCm ?? 0);
      const w = Number(item?.widthCm ?? prod?.widthCm ?? 0);
      const h = Number(item?.heightCm ?? prod?.heightCm ?? 0);
      if (l > maxItemLengthCm) maxItemLengthCm = l;
      if (w > maxItemWidthCm) maxItemWidthCm = w;
      if (h > maxItemHeightCm) maxItemHeightCm = h;
      if (l > 250 || w > 180 || h > 180) isOversized = true;

      const cat = String(item?.category || prod?.category || '').trim();
      if (cat) categories.add(cat);

      if (Boolean(item?.isFragile ?? prod?.isFragile)) {
        isFragile = true;
      }
    }

    const requiresManualReview = hasMissingWeight && totalWeightKg <= 0;
    return {
      totalWeightKg: Math.round(totalWeightKg * 100) / 100,
      hasMissingWeight,
      maxItemLengthCm,
      maxItemWidthCm,
      maxItemHeightCm,
      packageCount,
      categories: Array.from(categories),
      isFragile,
      isOversized,
      requiresManualReview,
      ...(requiresManualReview
        ? {
            manualReviewReason:
              'Product weight is missing; manual dispatch review required before assignment.',
          }
        : {}),
    };
  }

  evaluatePartnerEligibility(
    partner: DeliveryPartnerProfileRecord,
    load: OrderLoadRequirements,
    activeWorkloadCount = 0
  ): PartnerEligibilityResult {
    const reasons: string[] = [];

    const acctStatus = String(partner.status || '').toUpperCase();
    const kycStatus = String(partner.kycStatus || '').toUpperCase();
    if (!['APPROVED', 'ACTIVE'].includes(acctStatus)) {
      reasons.push(`Account status "${acctStatus}" is not active/approved.`);
    }
    if (!['APPROVED', 'VERIFIED'].includes(kycStatus)) {
      reasons.push(`KYC status "${kycStatus}" is not approved.`);
    }

    const dlExpiry = partner.drivingLicence?.expiryDate;
    if (!dlExpiry) {
      reasons.push('Driving Licence expiry date is missing.');
    } else {
      const expMs = Date.parse(dlExpiry);
      const todayMs = new Date().setUTCHours(0, 0, 0, 0);
      if (!Number.isFinite(expMs) || expMs <= todayMs) {
        reasons.push('Driving Licence is expired.');
      }
    }

    const docs = Array.isArray(partner.kycDocuments) ? partner.kycDocuments : [];
    const rcDoc = docs.find((d) => d.docType === 'VEHICLE_RC');
    if (docs.length > 0 && (!rcDoc || rcDoc.verificationStatus !== 'APPROVED')) {
      reasons.push('Vehicle RC document is not approved.');
    }
    const insDoc = docs.find((d) => d.docType === 'INSURANCE');
    if (docs.length > 0 && insDoc && insDoc.verificationStatus !== 'APPROVED') {
      reasons.push('Vehicle Insurance document is not approved.');
    }

    const code = normalizeVehicleCode(partner.vehicleDetails?.vehicleType);
    if (!code || !partner.vehicleDetails?.registrationNumber) {
      reasons.push('Verified vehicle details are incomplete.');
      return {
        eligible: false,
        reasons,
        effectiveMaxWeightKg: 0,
        vehicleCode: null,
        suitabilityScore: 0,
      };
    }

    const cfg = this.getConfigSync(code);
    if (!cfg.isActive) {
      reasons.push(`Vehicle type "${cfg.label}" is currently disabled by Admin.`);
    }

    const partnerCap = Number(partner.vehicleDetails?.maxWeightKg || cfg.maxWeightKg);
    const effectiveMaxWeightKg = Math.min(
      cfg.legalMaxWeightKg,
      cfg.maxWeightKg,
      partnerCap > 0 ? partnerCap : cfg.maxWeightKg
    );

    if (load.requiresManualReview) {
      reasons.push(load.manualReviewReason || 'Order requires manual weight review.');
    } else if (load.totalWeightKg > effectiveMaxWeightKg) {
      reasons.push(
        `Order weight (${load.totalWeightKg} kg) exceeds ${cfg.label} limit (${effectiveMaxWeightKg} kg).`
      );
    }

    if (load.maxItemLengthCm > cfg.maxLengthCm || load.maxItemWidthCm > cfg.maxWidthCm || load.maxItemHeightCm > cfg.maxHeightCm) {
      reasons.push(`Order dimensions exceed ${cfg.label} cargo dimensions.`);
    }

    if (load.packageCount > cfg.maxPackageCount) {
      reasons.push(`Package count (${load.packageCount}) exceeds ${cfg.label} limit (${cfg.maxPackageCount}).`);
    }

    if (activeWorkloadCount > 0) {
      reasons.push('Partner currently has an active delivery.');
    }

    // Tighter-fitting vehicle gets higher suitability score (prefer Two Wheeler for 5kg over 12t truck)
    const utilization =
      effectiveMaxWeightKg > 0 && load.totalWeightKg > 0
        ? Math.min(1, load.totalWeightKg / effectiveMaxWeightKg)
        : 0.1;
    const suitabilityScore = Math.round(utilization * 100);

    return {
      eligible: reasons.length === 0,
      reasons,
      effectiveMaxWeightKg,
      vehicleCode: code,
      suitabilityScore,
    };
  }
}

export const vehicleEligibilityService = new VehicleEligibilityService();
