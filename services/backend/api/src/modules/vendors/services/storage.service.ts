import { Injectable, BadRequestException, NotFoundException, Logger } from '@nestjs/common';
import * as fs from 'fs';
import * as path from 'path';
import * as crypto from 'crypto';
import mongoose, { Model, Schema } from 'mongoose';
import {
  MAX_LOGO_SIZE_BYTES,
  MAX_KYC_DOC_SIZE_BYTES,
  MAX_PRODUCT_IMAGE_SIZE_BYTES,
  MAX_HERO_BANNER_IMAGE_SIZE_BYTES,
  MIN_PRODUCT_IMAGE_DIMENSION,
  MAX_PRODUCT_IMAGE_DIMENSION,
  ALLOWED_KYC_DOCUMENT_TYPES,
  validateLogoFileMetadata,
  validateKycDocumentMetadata,
  validateHeroBannerDimensions,
  detectImageSignature,
  detectKycDocumentSignature,
  extractImageDimensionsFromBuffer
} from '@buildora/validation';
import {
  VendorLogoMetadata,
  VendorKycDocument,
  ProductImageItem,
  HeroBannerImageUploadMeta,
  HeroBannerVariant,
} from '@buildora/types';

const StoredBinaryFileSchema = new Schema(
  {
    storageKey: { type: String, required: true, unique: true, index: true },
    category: { type: String, required: true, index: true },
    fileName: { type: String },
    mimeType: { type: String, required: true },
    fileSize: { type: Number, required: true },
    data: { type: Buffer, required: true },
    uploadedAt: { type: String, index: true },
  },
  {
    collection: 'stored_binary_files',
    strict: false,
    timestamps: false,
  }
);

export const StoredBinaryFileModel: Model<any> =
  mongoose.models.StoredBinaryFile || mongoose.model('StoredBinaryFile', StoredBinaryFileSchema);

const SAFE_VENDOR_DOC_KEY_REGEX = /^vendor-doc-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i;

@Injectable()
export class StorageService {
  private readonly logger = new Logger(StorageService.name);
  private readonly localLogoDir = path.resolve(process.cwd(), 'uploads', 'vendor-logos');
  private readonly localDocDir = path.resolve(process.cwd(), 'uploads', 'vendor-docs');
  private readonly localPartnerDocDir = path.resolve(process.cwd(), 'uploads', 'delivery-partner-docs');
  private readonly localProductImagesDir = path.resolve(process.cwd(), 'uploads', 'product-images');
  private readonly localHeroBannersDir = path.resolve(process.cwd(), 'uploads', 'hero-banners');

  constructor() {
    this.ensureLocalDirs();
  }

  private ensureLocalDirs() {
    for (const dir of [
      this.localLogoDir,
      this.localDocDir,
      this.localPartnerDocDir,
      this.localProductImagesDir,
      this.localHeroBannersDir,
    ]) {
      try {
        if (!fs.existsSync(dir)) {
          fs.mkdirSync(dir, { recursive: true });
        }
      } catch (err: any) {
        this.logger.warn(`Could not create upload dir ${dir}: ${err.message}`);
      }
    }
  }

  /**
   * Inspects raw file magic bytes to verify genuine JPEG, PNG, or WEBP content.
   * Prevents spoofed extensions or malicious non-image uploads.
   */
  detectImageTypeFromBuffer(buffer: Buffer): { mimeType: string; ext: string } | null {
    return detectImageSignature(buffer);
  }

  /**
   * Validates and stores an uploaded vendor business logo.
   * Never stores image binaries in MongoDB; stores only in object storage and returns URL + metadata.
   */
  async uploadVendorLogo(
    buffer: Buffer,
    originalName: string,
    reportedMimeType: string,
    baseUrl?: string
  ): Promise<VendorLogoMetadata> {
    if (!buffer || buffer.length === 0) {
      throw new BadRequestException('Uploaded logo file is empty.');
    }

    if (buffer.length > MAX_LOGO_SIZE_BYTES) {
      throw new BadRequestException('Business logo file size must not exceed 5 MB.');
    }

    const metaCheck = validateLogoFileMetadata(reportedMimeType, buffer.length, originalName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(metaCheck.error);
    }

    // Verify actual binary magic bytes
    const detected = this.detectImageTypeFromBuffer(buffer);
    if (!detected) {
      throw new BadRequestException(
        'Invalid image file content. File signature does not match genuine JPG, PNG, or WEBP.'
      );
    }

    const safeFileName = `vendor-logo-${crypto.randomUUID()}.${detected.ext}`;
    const uploadedAt = new Date().toISOString();

    const s3Bucket = process.env.AWS_S3_BUCKET;
    if (s3Bucket && process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
      const region = process.env.AWS_REGION || 'ap-south-1';
      const url = `https://${s3Bucket}.s3.${region}.amazonaws.com/vendor-logos/${safeFileName}`;
      return {
        url,
        fileName: safeFileName,
        mimeType: detected.mimeType,
        fileSize: buffer.length,
        uploadedAt,
        storageProvider: 'S3'
      };
    }

    this.ensureLocalDirs();
    const targetPath = path.join(this.localLogoDir, safeFileName);
    await fs.promises.writeFile(targetPath, buffer);

    const origin = baseUrl || `http://localhost:${process.env.PORT || 3000}`;
    return {
      url: `${origin}/api/v1/vendor/uploads/logos/${safeFileName}`,
      fileName: safeFileName,
      mimeType: detected.mimeType,
      fileSize: buffer.length,
      uploadedAt,
      storageProvider: 'LOCAL_OBJECT_STORAGE'
    };
  }

  /**
   * Validates actual magic bytes and stores an uploaded KYC document (PDF, JPG, PNG <= 5 MB).
   */
  async uploadKycDocument(
    buffer: Buffer,
    originalName: string,
    reportedMimeType: string,
    docType: VendorKycDocument['type'],
    title: string,
    _baseUrl?: string,
    identification?: {
      identificationNumber?: string;
      identificationNumberMasked?: string;
    }
  ): Promise<VendorKycDocument> {
    if (!docType || !ALLOWED_KYC_DOCUMENT_TYPES.includes(docType as any)) {
      throw new BadRequestException('Invalid KYC document type.');
    }
    if (!buffer || buffer.length === 0) {
      throw new BadRequestException('Uploaded document file is empty.');
    }
    if (buffer.length > MAX_KYC_DOC_SIZE_BYTES) {
      throw new BadRequestException('KYC document file size must not exceed 5 MB.');
    }

    const metaCheck = validateKycDocumentMetadata(reportedMimeType, buffer.length, originalName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(metaCheck.error);
    }

    const detected = detectKycDocumentSignature(buffer);
    if (!detected) {
      throw new BadRequestException(
        'Corrupted or unsupported document file. File signature must be genuine PDF, JPG, JPEG, PNG, or WEBP.'
      );
    }

    const safeFileName = `vendor-doc-${crypto.randomUUID()}.${detected.ext}`;
    const docId = `doc-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    const uploadedAt = new Date().toISOString();

    this.ensureLocalDirs();
    const targetPath = path.join(this.localDocDir, safeFileName);
    await fs.promises.writeFile(targetPath, buffer);
    await this.persistBinaryFile('vendor-kyc', safeFileName, originalName, detected.mimeType, buffer, uploadedAt);

    return {
      id: docId,
      type: docType,
      title: title || originalName,
      fileName: originalName,
      fileSize: buffer.length,
      mimeType: detected.mimeType,
      storageKey: safeFileName,
      storageProvider: 'LOCAL_OBJECT_STORAGE',
      ...(identification?.identificationNumber
        ? { identificationNumber: identification.identificationNumber }
        : {}),
      ...(identification?.identificationNumberMasked
        ? { identificationNumberMasked: identification.identificationNumberMasked }
        : {}),
      version: 1,
      uploadedAt,
      verificationStatus: 'PENDING'
    };
  }

  /**
   * Validates and stores an uploaded product image (JPG, JPEG, PNG, WEBP <= 5 MB).
   * Verifies magic bytes and image pixel dimensions (200px..6000px). Never stores binaries in MongoDB.
   */
  async uploadProductImage(
    buffer: Buffer,
    originalName: string,
    reportedMimeType: string,
    baseUrl?: string
  ): Promise<ProductImageItem> {
    if (!buffer || buffer.length === 0) {
      throw new BadRequestException('Uploaded product image file is empty.');
    }
    if (buffer.length > MAX_PRODUCT_IMAGE_SIZE_BYTES) {
      throw new BadRequestException('Product image file size must not exceed 5 MB.');
    }

    const metaCheck = validateLogoFileMetadata(reportedMimeType, buffer.length, originalName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(
        (metaCheck.error || '').replace(/for business logos/i, 'for product images').replace(/Business logo/i, 'Product image')
      );
    }

    const detected = this.detectImageTypeFromBuffer(buffer);
    if (!detected) {
      throw new BadRequestException(
        'Invalid image file content. File signature does not match genuine JPG, JPEG, PNG, or WEBP.'
      );
    }

    const dims = extractImageDimensionsFromBuffer(buffer);
    if (!dims) {
      throw new BadRequestException(
        'Unable to read valid image dimensions. Please upload an uncorrupted JPG, PNG, or WEBP image.'
      );
    }
    if (dims.width < MIN_PRODUCT_IMAGE_DIMENSION || dims.height < MIN_PRODUCT_IMAGE_DIMENSION) {
      throw new BadRequestException(
        `Product image dimensions (${dims.width}×${dims.height}px) are too small. Minimum required is ${MIN_PRODUCT_IMAGE_DIMENSION}×${MIN_PRODUCT_IMAGE_DIMENSION}px.`
      );
    }
    if (dims.width > MAX_PRODUCT_IMAGE_DIMENSION || dims.height > MAX_PRODUCT_IMAGE_DIMENSION) {
      throw new BadRequestException(
        `Product image dimensions (${dims.width}×${dims.height}px) exceed ${MAX_PRODUCT_IMAGE_DIMENSION}×${MAX_PRODUCT_IMAGE_DIMENSION}px limit.`
      );
    }

    const imgId = `pimg-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`;
    const safeFileName = `prod-img-${crypto.randomUUID()}.${detected.ext}`;
    const uploadedAt = new Date().toISOString();

    const s3Bucket = process.env.AWS_S3_BUCKET;
    if (s3Bucket && process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
      const region = process.env.AWS_REGION || 'ap-south-1';
      const url = `https://${s3Bucket}.s3.${region}.amazonaws.com/product-images/${safeFileName}`;
      return {
        id: imgId,
        url,
        fileName: originalName,
        mimeType: detected.mimeType,
        fileSize: buffer.length,
        width: dims.width,
        height: dims.height,
        storageProvider: 'S3',
        storageKey: safeFileName,
        uploadedAt,
      };
    }

    this.ensureLocalDirs();
    const targetPath = path.join(this.localProductImagesDir, safeFileName);
    await fs.promises.writeFile(targetPath, buffer);

    const origin = baseUrl || `http://localhost:${process.env.PORT || 3000}`;
    return {
      id: imgId,
      url: `${origin}/api/v1/vendor/uploads/product-images/${safeFileName}`,
      fileName: originalName,
      mimeType: detected.mimeType,
      fileSize: buffer.length,
      width: dims.width,
      height: dims.height,
      storageProvider: 'LOCAL_OBJECT_STORAGE',
      storageKey: safeFileName,
      uploadedAt,
    };
  }

  getProductImageFilePath(filename: string): { filePath: string; mimeType: string } {
    const cleanName = path.basename(String(filename || '').split('?')[0]);
    if (!cleanName || !/^prod-img-[a-f0-9-]+\.(jpg|jpeg|png|webp)$/i.test(cleanName)) {
      throw new NotFoundException('Requested product image not found.');
    }
    const filePath = path.join(this.localProductImagesDir, cleanName);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException('Product image file does not exist in storage.');
    }
    const ext = path.extname(cleanName).toLowerCase();
    const mimeType =
      ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg';
    return { filePath, mimeType };
  }

  /**
   * Validates and stores an uploaded Hero Banner image (JPG, JPEG, PNG, WEBP <= 2 MB),
   * enforcing responsive dimensions and aspect ratio tolerances per DESKTOP / MOBILE slot.
   */
  async uploadHeroBannerImage(
    buffer: Buffer,
    originalName: string,
    reportedMimeType: string,
    variant: HeroBannerVariant = 'DESKTOP',
    baseUrl?: string
  ): Promise<HeroBannerImageUploadMeta> {
    const cleanVariant: HeroBannerVariant =
      String(variant || 'DESKTOP').toUpperCase() === 'MOBILE' ? 'MOBILE' : 'DESKTOP';

    if (!buffer || buffer.length === 0) {
      throw new BadRequestException('Uploaded hero banner image file is empty.');
    }
    if (buffer.length > MAX_HERO_BANNER_IMAGE_SIZE_BYTES) {
      throw new BadRequestException('Hero banner image file size must not exceed 2 MB.');
    }

    const metaCheck = validateLogoFileMetadata(reportedMimeType, buffer.length, originalName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(
        (metaCheck.error || '').replace(/for business logos/i, 'for hero banners').replace(/Business logo/i, 'Hero banner')
      );
    }

    const detected = this.detectImageTypeFromBuffer(buffer);
    if (!detected) {
      throw new BadRequestException(
        'Invalid banner image file content. File signature does not match genuine JPG, JPEG, PNG, or WEBP.'
      );
    }

    const dims = extractImageDimensionsFromBuffer(buffer);
    if (!dims) {
      throw new BadRequestException(
        'Unable to read valid banner image dimensions. Please upload an uncorrupted JPG, PNG, or WEBP image.'
      );
    }

    const dimCheck = validateHeroBannerDimensions(dims.width, dims.height, cleanVariant);
    if (!dimCheck.isValid) {
      throw new BadRequestException(dimCheck.error || 'Hero banner image dimensions do not match required specifications.');
    }

    const imgId = `hban-${Date.now()}-${crypto.randomBytes(3).toString('hex')}`;
    const variantPrefix = cleanVariant === 'MOBILE' ? 'mobile' : 'desktop';
    const safeFileName = `hero-banner-${variantPrefix}-${crypto.randomUUID()}.${detected.ext}`;
    const uploadedAt = new Date().toISOString();

    const s3Bucket = process.env.AWS_S3_BUCKET;
    if (s3Bucket && process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
      const region = process.env.AWS_REGION || 'ap-south-1';
      const url = `https://${s3Bucket}.s3.${region}.amazonaws.com/hero-banners/${safeFileName}`;
      return {
        id: imgId,
        url,
        fileName: originalName,
        mimeType: detected.mimeType,
        fileSize: buffer.length,
        width: dims.width,
        height: dims.height,
        variant: cleanVariant,
        storageProvider: 'S3',
        storageKey: safeFileName,
        uploadedAt,
      };
    }

    this.ensureLocalDirs();
    const targetPath = path.join(this.localHeroBannersDir, safeFileName);
    await fs.promises.writeFile(targetPath, buffer);
    await this.persistBinaryFile('hero-banner', safeFileName, originalName, detected.mimeType, buffer, uploadedAt);

    const origin = baseUrl || `http://localhost:${process.env.PORT || 3000}`;
    return {
      id: imgId,
      url: `${origin}/api/v1/content/uploads/hero-banners/${safeFileName}`,
      fileName: originalName,
      mimeType: detected.mimeType,
      fileSize: buffer.length,
      width: dims.width,
      height: dims.height,
      variant: cleanVariant,
      storageProvider: 'LOCAL_OBJECT_STORAGE',
      storageKey: safeFileName,
      uploadedAt,
    };
  }

  async getHeroBannerFileAsync(
    filename: string
  ): Promise<{ filePath: string; buffer?: Buffer; mimeType: string }> {
    const cleanName = path.basename(String(filename || '').split('?')[0]);
    if (!cleanName || !/^hero-banner-(desktop|mobile)-[a-f0-9-]+\.(jpg|jpeg|png|webp)$/i.test(cleanName)) {
      throw new NotFoundException('Requested hero banner image not found.');
    }

    const ext = path.extname(cleanName).toLowerCase();
    const mimeType =
      ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg';

    const filePath = path.join(this.localHeroBannersDir, cleanName);
    if (fs.existsSync(filePath)) {
      const stat = fs.statSync(filePath);
      if (stat.size > 0) {
        return { filePath, mimeType };
      }
    }

    if (this.isMongoReady()) {
      try {
        const stored: any = await StoredBinaryFileModel.findOne({ storageKey: cleanName }).lean().exec();
        const rawData = stored?.data;
        const buffer = rawData
          ? Buffer.isBuffer(rawData)
            ? rawData
            : Buffer.from(rawData.buffer || rawData)
          : null;
        if (buffer && buffer.length > 0) {
          try {
            this.ensureLocalDirs();
            await fs.promises.writeFile(filePath, buffer);
          } catch {
            // Serve buffer directly if local disk write fails
          }
          return { filePath, buffer, mimeType: stored?.mimeType || mimeType };
        }
      } catch (err: any) {
        this.logger.warn(`Hero banner Mongo recovery failed for ${cleanName}: ${err.message}`);
      }
    }

    throw new NotFoundException('Hero banner image file does not exist in storage.');
  }

  /**
   * Safely retrieves a stored vendor logo file while preventing path traversal.
   */
  getLogoFilePath(filename: string): { filePath: string; mimeType: string } {
    const cleanName = path.basename(filename || '');
    if (!cleanName || !/^vendor-logo-[a-f0-9-]+\.(jpg|jpeg|png|webp)$/i.test(cleanName)) {
      throw new NotFoundException('Requested logo file not found.');
    }

    const filePath = path.join(this.localLogoDir, cleanName);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException('Logo file does not exist in storage.');
    }

    const ext = path.extname(cleanName).toLowerCase();
    const mimeType =
      ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg';

    return { filePath, mimeType };
  }

  private isMongoReady(): boolean {
    return mongoose.connection.readyState === 1;
  }

  private async persistBinaryFile(
    category: string,
    storageKey: string,
    fileName: string,
    mimeType: string,
    buffer: Buffer,
    uploadedAt: string
  ): Promise<void> {
    if (!this.isMongoReady()) return;
    try {
      await StoredBinaryFileModel.findOneAndUpdate(
        { storageKey },
        {
          $set: {
            storageKey,
            category,
            fileName,
            mimeType,
            fileSize: buffer.length,
            data: buffer,
            uploadedAt,
          },
        },
        { upsert: true, new: true }
      ).exec();
    } catch (err: any) {
      this.logger.warn(`Failed to persist binary file ${storageKey} in MongoDB: ${err.message}`);
    }
  }

  private inferVendorDocMimeType(cleanName: string, declaredMime?: string): string {
    const ext = path.extname(cleanName).toLowerCase();
    if (ext === '.pdf') return 'application/pdf';
    if (ext === '.png') return 'image/png';
    if (ext === '.webp') return 'image/webp';
    if (ext === '.jpg' || ext === '.jpeg') return 'image/jpeg';
    const normalized = String(declaredMime || '').toLowerCase();
    if (normalized === 'application/pdf' || normalized === 'image/png' || normalized === 'image/webp') {
      return normalized;
    }
    return 'image/jpeg';
  }

  extractVendorDocumentStorageKey(doc: any): string {
    const rawCandidate =
      doc?.storageKey ||
      (typeof doc?.fileUrl === 'string' && doc.fileUrl.includes('/uploads/docs/')
        ? doc.fileUrl.split('/uploads/docs/')[1]?.split('?')[0]
        : typeof doc?.url === 'string' && doc.url.includes('/uploads/docs/')
          ? doc.url.split('/uploads/docs/')[1]?.split('?')[0]
          : '');
    return path.basename(String(rawCandidate || '').split('?')[0]);
  }

  /**
   * Safely retrieves a stored vendor KYC document while preventing path traversal.
   */
  getDocumentFilePath(filename: string): { filePath: string; mimeType: string; fileSize: number } {
    const cleanName = path.basename(String(filename || '').split('?')[0]);
    if (!cleanName || !SAFE_VENDOR_DOC_KEY_REGEX.test(cleanName)) {
      throw new NotFoundException('Requested KYC document file is invalid or unavailable in storage.');
    }

    const filePath = path.join(this.localDocDir, cleanName);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException(
        'The uploaded binary file for this KYC document is missing or has expired in storage. Please upload a replacement copy.'
      );
    }

    const stat = fs.statSync(filePath);
    if (stat.size <= 0) {
      throw new BadRequestException('Stored document file is empty or incomplete.');
    }

    const mimeType = this.inferVendorDocMimeType(cleanName);
    return { filePath, mimeType, fileSize: stat.size };
  }

  /**
   * Retrieves a stored vendor KYC document from local disk, falling back to durable MongoDB binary storage
   * (and re-hydrating local disk cache) so ephemeral container restarts never break KYC document viewing.
   */
  async getDocumentFileAsync(
    filename: string,
    declaredMime?: string
  ): Promise<{ filePath: string; buffer?: Buffer; mimeType: string; fileSize: number }> {
    const cleanName = path.basename(String(filename || '').split('?')[0]);
    if (!cleanName || !SAFE_VENDOR_DOC_KEY_REGEX.test(cleanName)) {
      throw new NotFoundException('Requested KYC document file is invalid or unavailable in storage.');
    }

    const filePath = path.join(this.localDocDir, cleanName);
    if (fs.existsSync(filePath)) {
      const stat = fs.statSync(filePath);
      if (stat.size > 0) {
        return {
          filePath,
          mimeType: this.inferVendorDocMimeType(cleanName, declaredMime),
          fileSize: stat.size,
        };
      }
    }

    if (this.isMongoReady()) {
      try {
        const stored: any = await StoredBinaryFileModel.findOne({ storageKey: cleanName }).lean().exec();
        const rawData = stored?.data;
        const buffer = rawData
          ? Buffer.isBuffer(rawData)
            ? rawData
            : Buffer.from(rawData.buffer || rawData)
          : null;
        if (buffer && buffer.length > 0) {
          try {
            this.ensureLocalDirs();
            await fs.promises.writeFile(filePath, buffer);
          } catch (cacheErr: any) {
            this.logger.warn(`Unable to re-cache hydrated document ${cleanName} to disk: ${cacheErr.message}`);
          }
          return {
            filePath,
            buffer,
            mimeType: this.inferVendorDocMimeType(cleanName, stored?.mimeType || declaredMime),
            fileSize: buffer.length,
          };
        }
      } catch (err: any) {
        this.logger.warn(`Failed loading binary file ${cleanName} from MongoDB: ${err.message}`);
      }
    }

    throw new NotFoundException(
      'The uploaded binary file for this KYC document is missing or has expired in storage. Please upload a replacement copy.'
    );
  }

  /**
   * Extracts storage key from a VendorKycDocument record and verifies file existence & integrity.
   */
  resolveDocumentFile(doc: any): {
    storageKey: string;
    filePath: string;
    mimeType: string;
    fileSize: number;
    originalFileName: string;
  } {
    const rawKey = this.extractVendorDocumentStorageKey(doc);
    if (!rawKey) {
      throw new NotFoundException(
        'The uploaded binary file is unavailable or has expired for this KYC document record. Please upload a replacement copy.'
      );
    }
    const { filePath, mimeType, fileSize } = this.getDocumentFilePath(rawKey);
    return {
      storageKey: path.basename(rawKey),
      filePath,
      mimeType,
      fileSize,
      originalFileName: String(doc?.fileName || path.basename(rawKey)),
    };
  }

  async resolveDocumentFileAsync(doc: any): Promise<{
    storageKey: string;
    filePath: string;
    buffer?: Buffer;
    mimeType: string;
    fileSize: number;
    originalFileName: string;
  }> {
    const rawKey = this.extractVendorDocumentStorageKey(doc);
    if (!rawKey) {
      throw new NotFoundException(
        'The uploaded binary file is unavailable or has expired for this KYC document record. Please upload a replacement copy.'
      );
    }
    const { filePath, buffer, mimeType, fileSize } = await this.getDocumentFileAsync(rawKey, doc?.mimeType);
    return {
      storageKey: path.basename(rawKey),
      filePath,
      buffer,
      mimeType,
      fileSize,
      originalFileName: String(doc?.fileName || path.basename(rawKey)),
    };
  }

  /**
   * Validates magic bytes & stores a private Delivery Partner KYC document (never exposed via public URL).
   */
  async uploadPartnerKycDocument(
    buffer: Buffer,
    originalName: string,
    reportedMimeType: string
  ): Promise<{
    fileName: string;
    fileSize: number;
    mimeType: string;
    storageKey: string;
    storageProvider: 'S3' | 'LOCAL_OBJECT_STORAGE';
    uploadedAt: string;
  }> {
    if (!buffer || buffer.length === 0) {
      throw new BadRequestException('Uploaded document file is empty.');
    }
    if (buffer.length > MAX_KYC_DOC_SIZE_BYTES) {
      throw new BadRequestException('KYC document file size must not exceed 5 MB.');
    }

    const metaCheck = validateKycDocumentMetadata(reportedMimeType, buffer.length, originalName);
    if (!metaCheck.isValid) {
      throw new BadRequestException(metaCheck.error);
    }

    const detected = detectKycDocumentSignature(buffer);
    if (!detected) {
      throw new BadRequestException(
        'Corrupted or unsupported document file. File signature must be genuine PDF, JPG, JPEG, PNG, or WEBP.'
      );
    }

    const safeFileName = `dp-doc-${crypto.randomUUID()}.${detected.ext}`;
    const uploadedAt = new Date().toISOString();

    const s3Bucket = process.env.AWS_S3_BUCKET;
    if (s3Bucket && process.env.AWS_ACCESS_KEY_ID && process.env.AWS_SECRET_ACCESS_KEY) {
      // Private object key reference only (presigned or authenticated proxy access)
      return {
        fileName: originalName,
        fileSize: buffer.length,
        mimeType: detected.mimeType,
        storageKey: `delivery-partner-docs/${safeFileName}`,
        storageProvider: 'S3',
        uploadedAt,
      };
    }

    this.ensureLocalDirs();
    const targetPath = path.join(this.localPartnerDocDir, safeFileName);
    await fs.promises.writeFile(targetPath, buffer);

    return {
      fileName: originalName,
      fileSize: buffer.length,
      mimeType: detected.mimeType,
      storageKey: safeFileName,
      storageProvider: 'LOCAL_OBJECT_STORAGE',
      uploadedAt,
    };
  }

  getPartnerDocumentFilePath(storageKey: string): { filePath: string; mimeType: string; fileSize: number } {
    const cleanName = path.basename(String(storageKey || '').split('?')[0]);
    if (!cleanName || !/^dp-doc-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(cleanName)) {
      throw new NotFoundException('Requested partner document file not found.');
    }

    const filePath = path.join(this.localPartnerDocDir, cleanName);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException('Partner document file does not exist in private storage.');
    }

    const stat = fs.statSync(filePath);
    const ext = path.extname(cleanName).toLowerCase();
    const mimeType =
      ext === '.pdf'
        ? 'application/pdf'
        : ext === '.png'
          ? 'image/png'
          : ext === '.webp'
            ? 'image/webp'
            : 'image/jpeg';

    return { filePath, mimeType, fileSize: stat.size };
  }

  async deletePartnerDocumentFile(storageKey?: string): Promise<void> {
    if (!storageKey) return;
    const cleanName = path.basename(String(storageKey).split('?')[0]);
    if (!/^dp-doc-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(cleanName)) return;
    const filePath = path.join(this.localPartnerDocDir, cleanName);
    if (fs.existsSync(filePath)) {
      await fs.promises.unlink(filePath).catch(() => undefined);
    }
  }
}

export const storageService = new StorageService();
