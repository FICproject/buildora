import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  Param,
  Post,
  Query,
  Res,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import {
  detectKycDocumentSignature,
  MAX_KYC_DOC_SIZE_BYTES,
  validateKycDocumentMetadata,
} from '@buildora/validation';
import { Response } from 'express';
import * as crypto from 'crypto';
import * as fs from 'fs';
import * as path from 'path';
import {
  PlatformSupportTicketModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import {
  DEFAULT_TENANT_ID,
  vendorOrders,
} from '../../vendors/controllers/vendor.controller';
import { requireDeliveryPartner } from '../delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../services/delivery-partner-persistence.service';

const VALID_PARTNER_TICKET_CATEGORIES = [
  'ACCOUNT',
  'KYC',
  'ASSIGNMENT',
  'PICKUP',
  'DELIVERY',
  'NAVIGATION',
  'EARNINGS',
  'TECHNICAL',
  'OTHER',
] as const;

const VALID_TICKET_PRIORITIES = ['LOW', 'MEDIUM', 'HIGH'] as const;
const MAX_SUPPORT_ATTACHMENT_BYTES = MAX_KYC_DOC_SIZE_BYTES; // 5 MB
const MAX_ATTACHMENTS_PER_REQUEST = 3;

export interface PartnerSupportAttachmentRef {
  id: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  uploadedAt: string;
}

@Controller('api/v1/delivery-partner/support')
export class DeliveryPartnerSupportController {
  private readonly attachmentDir = path.resolve(
    process.cwd(),
    'uploads',
    'support-attachments'
  );
  private readonly attachmentOwners = new Map<string, string>();
  private readonly idempotencyCache = new Map<string, any>();

  private ensureAttachmentDir() {
    try {
      if (!fs.existsSync(this.attachmentDir)) {
        fs.mkdirSync(this.attachmentDir, { recursive: true });
      }
    } catch {
      // Handled at write time
    }
  }

  private async loadPartnerActor(authHeader?: string, headerTenantId?: string) {
    const actor = requireDeliveryPartner(authHeader);
    const partner = await deliveryPartnerPersistenceService.findById(
      actor.partnerId
    );
    if (!partner) {
      throw new NotFoundException('Delivery Partner account not found.');
    }
    const resolvedTenant = headerTenantId?.trim() || actor.tenantId;
    if (
      partner.tenantId !== actor.tenantId ||
      partner.tenantId !== resolvedTenant
    ) {
      throw new ForbiddenException('Tenant access mismatch.');
    }
    if (partner.status === 'SUSPENDED') {
      throw new ForbiddenException(
        partner.suspensionReason
          ? `Your Delivery Partner account is suspended: ${partner.suspensionReason}`
          : 'Your Delivery Partner account is suspended.'
      );
    }
    if (partner.status === 'INACTIVE') {
      throw new ForbiddenException(
        'Your Delivery Partner account is inactive. Contact support to reactivate.'
      );
    }
    return partner;
  }

  private ownsPartnerTicket(ticket: any, partnerId: string): boolean {
    return ticket?.source === 'DELIVERY_PARTNER' && ticket?.partnerId === partnerId;
  }

  private sanitizeAttachments(
    rawAttachments: any,
    partnerId: string
  ): PartnerSupportAttachmentRef[] {
    if (!Array.isArray(rawAttachments)) return [];
    const cleaned: PartnerSupportAttachmentRef[] = [];
    for (const item of rawAttachments.slice(0, MAX_ATTACHMENTS_PER_REQUEST)) {
      if (!item || typeof item !== 'object') continue;
      const storageKey = path.basename(String(item.storageKey || '').trim());
      if (!/^sup-att-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(storageKey)) {
        continue;
      }
      const owner = this.attachmentOwners.get(storageKey);
      if (owner && owner !== partnerId) {
        throw new ForbiddenException(
          'You cannot attach a file uploaded by another account.'
        );
      }
      cleaned.push({
        id: String(item.id || `att-${Date.now()}`),
        fileName: String(item.fileName || storageKey).slice(0, 120),
        mimeType: String(item.mimeType || 'application/octet-stream'),
        fileSize: Math.max(0, Number(item.fileSize) || 0),
        storageKey,
        uploadedAt: String(item.uploadedAt || new Date().toISOString()),
      });
    }
    return cleaned;
  }

  @Get('categories')
  async getCategories(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    const storeCfg = companyAdminDataService.getPublicStoreConfig(
      partner.tenantId
    );
    return {
      success: true,
      data: {
        categories: [
          {
            code: 'ASSIGNMENT',
            label: 'Delivery Assignment Issues',
            description: 'Dispatch request claims, expiry, or route assignments.',
          },
          {
            code: 'PICKUP',
            label: 'Vendor Pickup Issues',
            description: 'Warehouse wait time, item mismatch, or packaging concerns.',
          },
          {
            code: 'DELIVERY',
            label: 'Customer Delivery & POD Issues',
            description: 'OTP challenges, site access, or recipient unavailability.',
          },
          {
            code: 'NAVIGATION',
            label: 'GPS & Navigation Issues',
            description: 'Map pins, coordinates, or live tracking connectivity.',
          },
          {
            code: 'EARNINGS',
            label: 'Earnings, Wallet & Settlement Queries',
            description: 'Payout schedule, verified bank updates, or settlement status.',
          },
          {
            code: 'KYC',
            label: 'KYC & Verification',
            description: 'Document review, rejection clarifications, or vehicle RC.',
          },
          {
            code: 'ACCOUNT',
            label: 'Account & Availability',
            description: 'Login access, online/offline toggle, or compliance hold.',
          },
          {
            code: 'TECHNICAL',
            label: 'App Technical Issue',
            description: 'Crash, upload issue, or push/realtime synchronization.',
          },
          {
            code: 'OTHER',
            label: 'Other Inquiry',
            description: 'General Delivery Partner support request.',
          },
        ],
        priorities: [
          { code: 'LOW', label: 'Low' },
          { code: 'MEDIUM', label: 'Medium' },
          { code: 'HIGH', label: 'High (Urgent Dispatch Issue)' },
        ],
        statuses: ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'],
        attachments: {
          supported: true,
          maxFiles: MAX_ATTACHMENTS_PER_REQUEST,
          maxSizeBytes: MAX_SUPPORT_ATTACHMENT_BYTES,
          allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        },
        contact: {
          supportPhone: storeCfg.supportPhone,
          supportEmail: storeCfg.supportEmail,
          websiteUrl: storeCfg.websiteUrl,
        },
      },
    };
  }

  @Get('tickets')
  async listTickets(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('status') status?: string,
    @Query('category') category?: string,
    @Query('search') search?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('page') rawPage?: string,
    @Query('limit') rawLimit?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    let list = (dbStore.tickets as any[])
      .filter(
        (t) =>
          (t.tenantId || DEFAULT_TENANT_ID) === partner.tenantId &&
          this.ownsPartnerTicket(t, partner.id)
      )
      .sort(
        (a, b) =>
          new Date(b.updatedAt || b.createdAt || 0).getTime() -
          new Date(a.updatedAt || a.createdAt || 0).getTime()
      );

    const statusFilter = String(status || 'ALL').trim().toUpperCase();
    if (statusFilter && statusFilter !== 'ALL') {
      list = list.filter(
        (t) => String(t.status || '').toUpperCase() === statusFilter
      );
    }

    const catFilter = String(category || 'ALL').trim().toUpperCase();
    if (catFilter && catFilter !== 'ALL') {
      list = list.filter(
        (t) => String(t.category || '').toUpperCase() === catFilter
      );
    }

    if (from?.trim()) {
      const fromMs = Date.parse(from.trim());
      if (Number.isFinite(fromMs)) {
        list = list.filter(
          (t) => Date.parse(String(t.createdAt || '')) >= fromMs
        );
      }
    }
    if (to?.trim()) {
      const toMs = Date.parse(
        /^\d{4}-\d{2}-\d{2}$/.test(to.trim())
          ? `${to.trim()}T23:59:59.999Z`
          : to.trim()
      );
      if (Number.isFinite(toMs)) {
        list = list.filter(
          (t) => Date.parse(String(t.createdAt || '')) <= toMs
        );
      }
    }

    const needle = String(search || '').trim().toLowerCase();
    if (needle) {
      list = list.filter(
        (t) =>
          String(t.ticketNumber || '').toLowerCase().includes(needle) ||
          String(t.subject || '').toLowerCase().includes(needle) ||
          String(t.description || '').toLowerCase().includes(needle) ||
          String(t.orderNumber || t.orderId || '').toLowerCase().includes(needle) ||
          String(t.vendorOrderId || '').toLowerCase().includes(needle)
      );
    }

    const total = list.length;
    const parsedPage = Number(rawPage);
    const parsedLimit = Number(rawLimit);
    const hasPagination =
      Number.isFinite(parsedPage) &&
      parsedPage >= 1 &&
      Number.isFinite(parsedLimit) &&
      parsedLimit >= 1;
    const page = hasPagination ? Math.floor(parsedPage) : 1;
    const limit = hasPagination
      ? Math.min(50, Math.floor(parsedLimit))
      : Math.max(1, total);
    const paged = hasPagination
      ? list.slice((page - 1) * limit, page * limit)
      : list;

    return {
      success: true,
      data: paged,
      meta: {
        total,
        page,
        limit: hasPagination ? limit : total,
        totalPages: hasPagination ? Math.max(1, Math.ceil(total / limit)) : 1,
        hasMore: hasPagination ? page * limit < total : false,
      },
    };
  }

  @Get('tickets/:id')
  async getTicketById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    const tkt = (dbStore.tickets as any[]).find(
      (t) => t.id === id || t.ticketNumber === id
    );
    if (!tkt) throw new NotFoundException('Support ticket not found.');
    if (
      (tkt.tenantId || DEFAULT_TENANT_ID) !== partner.tenantId ||
      !this.ownsPartnerTicket(tkt, partner.id)
    ) {
      throw new ForbiddenException(
        'You do not have permission to view this support ticket.'
      );
    }
    return { success: true, data: tkt };
  }

  @Post('attachments')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_SUPPORT_ATTACHMENT_BYTES },
    })
  )
  async uploadAttachment(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    if (!file || !file.buffer || file.buffer.length === 0) {
      throw new BadRequestException('Please select a valid file to upload.');
    }
    if (file.buffer.length > MAX_SUPPORT_ATTACHMENT_BYTES) {
      throw new BadRequestException(
        'Attachment file size must not exceed 5 MB.'
      );
    }

    const metaCheck = validateKycDocumentMetadata(
      file.mimetype,
      file.buffer.length,
      file.originalname
    );
    if (!metaCheck.isValid) {
      throw new BadRequestException(
        metaCheck.error || 'Unsupported attachment file format.'
      );
    }

    const detected = detectKycDocumentSignature(file.buffer);
    if (!detected) {
      throw new BadRequestException(
        'Invalid or corrupted attachment. Allowed formats: PDF, JPG, JPEG, PNG, WEBP.'
      );
    }

    this.ensureAttachmentDir();
    const storageKey = `sup-att-${crypto.randomUUID()}.${detected.ext}`;
    const targetPath = path.join(this.attachmentDir, storageKey);
    await fs.promises.writeFile(targetPath, file.buffer);
    this.attachmentOwners.set(storageKey, partner.id);

    const attachment: PartnerSupportAttachmentRef = {
      id: `att-${Date.now()}-${crypto.randomBytes(2).toString('hex')}`,
      fileName: path.basename(file.originalname || storageKey).slice(0, 120),
      mimeType: detected.mimeType,
      fileSize: file.buffer.length,
      storageKey,
      uploadedAt: new Date().toISOString(),
    };

    return { success: true, data: attachment };
  }

  @Get('attachments/:storageKey')
  async getAttachment(
    @Param('storageKey') rawStorageKey: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Res() res?: Response
  ) {
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new ForbiddenException('Authorization bearer token is required.');
    }

    let isAdmin = false;
    let partnerId: string | null = null;
    try {
      companyAdminSecurityService.verifyAccessToken(authHeader);
      isAdmin = true;
    } catch {
      const partner = await this.loadPartnerActor(authHeader, headerTenantId);
      partnerId = partner.id;
    }

    const cleanKey = path.basename(String(rawStorageKey || '').split('?')[0]);
    if (!/^sup-att-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(cleanKey)) {
      throw new NotFoundException('Support attachment not found.');
    }

    if (!isAdmin && partnerId) {
      const owner = this.attachmentOwners.get(cleanKey);
      const referencedInOwnedTicket = (dbStore.tickets as any[]).some((t) => {
        if (!this.ownsPartnerTicket(t, partnerId!)) return false;
        const topMatch =
          Array.isArray(t.attachments) &&
          t.attachments.some((a: any) => a?.storageKey === cleanKey);
        const msgMatch =
          Array.isArray(t.messages) &&
          t.messages.some(
            (m: any) =>
              Array.isArray(m?.attachments) &&
              m.attachments.some((a: any) => a?.storageKey === cleanKey)
          );
        return topMatch || msgMatch;
      });
      if ((owner && owner !== partnerId) || (!owner && !referencedInOwnedTicket)) {
        throw new ForbiddenException(
          'You do not have permission to access this support attachment.'
        );
      }
    }

    const filePath = path.join(this.attachmentDir, cleanKey);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException('Support attachment file was not found.');
    }

    const ext = path.extname(cleanKey).toLowerCase();
    const mimeType =
      ext === '.pdf'
        ? 'application/pdf'
        : ext === '.png'
          ? 'image/png'
          : ext === '.webp'
            ? 'image/webp'
            : 'image/jpeg';

    res!.setHeader('Content-Type', mimeType);
    res!.setHeader('Cache-Control', 'private, max-age=300');
    return res!.sendFile(filePath);
  }

  @Post('tickets')
  async createTicket(
    @Body() body: any,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    const subject = String(body?.subject || '').trim();
    const description = String(body?.description || '').trim();
    const rawCat = String(body?.category || 'OTHER').trim().toUpperCase();
    const rawPriority = String(body?.priority || 'MEDIUM').trim().toUpperCase();

    if (subject.length < 3 || subject.length > 200) {
      throw new BadRequestException(
        'Subject must be between 3 and 200 characters.'
      );
    }
    if (description.length < 5 || description.length > 4000) {
      throw new BadRequestException(
        'Description must be between 5 and 4000 characters.'
      );
    }
    if (!VALID_PARTNER_TICKET_CATEGORIES.includes(rawCat as any)) {
      throw new BadRequestException('Invalid Delivery Partner support category.');
    }
    const priority = VALID_TICKET_PRIORITIES.includes(rawPriority as any)
      ? (rawPriority as 'LOW' | 'MEDIUM' | 'HIGH')
      : 'MEDIUM';

    const idemRaw = String(idempotencyHeader || body?.idempotencyKey || '').trim();
    const idemKey = idemRaw ? `${partner.id}:${idemRaw}` : '';
    if (idemKey && this.idempotencyCache.has(idemKey)) {
      return {
        success: true,
        duplicatePrevented: true,
        data: this.idempotencyCache.get(idemKey),
      };
    }

    const recentDuplicate = (dbStore.tickets as any[]).find((t) => {
      if (!this.ownsPartnerTicket(t, partner.id)) return false;
      const ageMs = Date.now() - new Date(t.createdAt || 0).getTime();
      return (
        ageMs >= 0 &&
        ageMs < 15000 &&
        String(t.subject || '').trim() === subject &&
        String(t.description || '').trim() === description
      );
    });
    if (recentDuplicate) {
      return {
        success: true,
        duplicatePrevented: true,
        data: recentDuplicate,
      };
    }

    let cleanOrderId = body?.orderId ? String(body.orderId).trim() : undefined;
    let cleanVendorOrderId = body?.vendorOrderId
      ? String(body.vendorOrderId).trim()
      : undefined;

    if (cleanOrderId || cleanVendorOrderId) {
      const matchingShipments = (dbStore.shipments || []).filter(
        (s) =>
          (s.tenantId || DEFAULT_TENANT_ID) === partner.tenantId &&
          ((cleanVendorOrderId && s.vendorOrderId === cleanVendorOrderId) ||
            (cleanOrderId &&
              (s.orderNumber === cleanOrderId ||
                s.id === cleanOrderId ||
                s.vendorOrderId === cleanOrderId)))
      );
      const ownedShipment = matchingShipments.find(
        (s) => s.partnerId === partner.id
      );
      const matchingVos = vendorOrders.filter(
        (v: any) =>
          (v.tenantId || DEFAULT_TENANT_ID) === partner.tenantId &&
          ((cleanVendorOrderId && v.id === cleanVendorOrderId) ||
            (cleanOrderId &&
              (v.id === cleanOrderId || v.orderNumber === cleanOrderId)))
      );
      const matchedVo =
        (ownedShipment?.vendorOrderId
          ? matchingVos.find((v: any) => v.id === ownedShipment.vendorOrderId)
          : undefined) || matchingVos[0];

      if (matchingShipments.length === 0 && !matchedVo) {
        throw new BadRequestException(
          `Referenced delivery/order "${cleanVendorOrderId || cleanOrderId}" was not found.`
        );
      }
      if (
        !ownedShipment &&
        matchingShipments.some((s) => Boolean(s.partnerId))
      ) {
        throw new ForbiddenException(
          'You cannot link a support ticket to another delivery partner’s assignment.'
        );
      }
      const chosenShipment = ownedShipment || matchingShipments[0];
      cleanOrderId =
        chosenShipment?.orderNumber || matchedVo?.orderNumber || cleanOrderId;
      cleanVendorOrderId =
        chosenShipment?.vendorOrderId || matchedVo?.id || cleanVendorOrderId;
    }

    const attachments = this.sanitizeAttachments(body?.attachments, partner.id);
    const id = `dptkt-${Date.now()}-${crypto.randomInt(100, 999)}`;
    const ticketNumber = `DPS-${new Date().getFullYear()}-${crypto.randomInt(1000, 9999)}`;
    const now = new Date().toISOString();

    const newTicket: any = {
      id,
      ticketNumber,
      source: 'DELIVERY_PARTNER',
      partnerId: partner.id,
      partnerName: partner.fullName,
      tenantId: partner.tenantId,
      category: rawCat,
      orderId: cleanOrderId,
      orderNumber: cleanOrderId,
      vendorOrderId: cleanVendorOrderId,
      priority,
      subject,
      description,
      status: 'OPEN',
      attachments,
      createdAt: now,
      updatedAt: now,
      messages: [
        {
          sender: 'DELIVERY_PARTNER',
          senderName: partner.fullName,
          message: description,
          timestamp: now,
          ...(attachments.length > 0 ? { attachments } : {}),
        },
      ],
    };

    dbStore.tickets.unshift(newTicket);
    await platformPersistenceService.upsert(PlatformSupportTicketModel, newTicket);

    if (idemKey) {
      this.idempotencyCache.set(idemKey, newTicket);
    }

    await platformNotificationService.dispatch({
      tenantId: partner.tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SUPPORT',
      title: `Delivery Partner Ticket ${ticketNumber}`,
      message: `${partner.fullName}: ${subject}`,
      severity: priority === 'HIGH' ? 'WARNING' : 'INFO',
      actionUrl: '/notifications',
      metadata: { ticketId: id, ticketNumber, partnerId: partner.id },
    });

    return { success: true, data: newTicket };
  }

  @Post('tickets/:id/messages')
  async addMessage(
    @Param('id') id: string,
    @Body() body: { message?: string; attachments?: any[] },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const partner = await this.loadPartnerActor(authHeader, headerTenantId);
    const tkt = (dbStore.tickets as any[]).find(
      (t) => t.id === id || t.ticketNumber === id
    );
    if (!tkt) throw new NotFoundException('Support ticket not found.');
    if (
      (tkt.tenantId || DEFAULT_TENANT_ID) !== partner.tenantId ||
      !this.ownsPartnerTicket(tkt, partner.id)
    ) {
      throw new ForbiddenException(
        'You do not have permission to reply to this support ticket.'
      );
    }

    const st = String(tkt.status || '').toUpperCase();
    if (st === 'CLOSED' || st === 'RESOLVED') {
      throw new BadRequestException(
        `This support ticket is ${st.toLowerCase()}. Please create a new support ticket for further assistance.`
      );
    }

    const message = String(body?.message || '').trim();
    const attachments = this.sanitizeAttachments(body?.attachments, partner.id);
    if (!message && attachments.length === 0) {
      throw new BadRequestException('Please enter a reply message.');
    }

    const now = new Date().toISOString();
    tkt.messages = Array.isArray(tkt.messages) ? tkt.messages : [];
    tkt.messages.push({
      sender: 'DELIVERY_PARTNER',
      senderName: partner.fullName,
      message: message || 'Attached file(s)',
      timestamp: now,
      ...(attachments.length > 0 ? { attachments } : {}),
    });
    tkt.updatedAt = now;
    await platformPersistenceService.upsert(PlatformSupportTicketModel, tkt);

    realtimeBus.emitToAdmin(
      'support.ticket.updated',
      {
        ticketId: tkt.id,
        ticketNumber: tkt.ticketNumber,
        partnerId: partner.id,
        replyFrom: 'DELIVERY_PARTNER',
      },
      partner.tenantId
    );
    realtimeBus.emitToAdmin(
      'notification.created',
      {
        ticketId: tkt.id,
        ticketNumber: tkt.ticketNumber,
        replyFrom: 'DELIVERY_PARTNER',
      },
      partner.tenantId
    );

    return { success: true, data: tkt };
  }
}
