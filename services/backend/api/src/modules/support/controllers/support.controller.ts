import {
  BadRequestException,
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  NotFoundException,
  OnModuleInit,
  Param,
  Post,
  Query,
  Res,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import * as fs from 'fs';
import * as path from 'path';
import * as crypto from 'crypto';
import {
  detectKycDocumentSignature,
  MAX_KYC_DOC_SIZE_BYTES,
  validateKycDocumentMetadata,
} from '@buildora/validation';
import { dbStore } from '../../../database/store';
import { SupportTicket } from '@buildora/types';
import { requireCustomer } from '../../../common/customer-auth.util';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import {
  PlatformSupportTicketModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { membershipService } from '../../subscriptions/membership.service';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';

const VALID_TICKET_CATEGORIES = [
  'ORDER',
  'DELIVERY',
  'PAYMENT',
  'PRODUCT',
  'REFUND',
  'ACCOUNT',
  'OTHER',
] as const;

const VALID_TICKET_PRIORITIES = ['LOW', 'MEDIUM', 'HIGH'] as const;
const MAX_SUPPORT_ATTACHMENT_BYTES = MAX_KYC_DOC_SIZE_BYTES; // 5 MB
const MAX_ATTACHMENTS_PER_REQUEST = 3;

export interface SupportAttachmentRef {
  id: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storageKey: string;
  uploadedAt: string;
}

@Controller('api/v1/support')
export class SupportController implements OnModuleInit {
  private readonly attachmentDir = path.resolve(
    process.cwd(),
    'uploads',
    'support-attachments'
  );
  private readonly attachmentOwners = new Map<string, string>();
  private readonly idempotencyCache = new Map<string, SupportTicket>();

  async onModuleInit() {
    this.ensureAttachmentDir();
    try {
      const persisted = await platformPersistenceService.loadAll<any>(
        PlatformSupportTicketModel
      );
      const seen = new Set(dbStore.tickets.map((t: any) => t.id));
      for (const row of persisted) {
        // PlatformSupportTicketModel is shared with VendorSupportTicket; load customer & delivery partner tickets here.
        if (!row?.id || (row.vendorId && row.source !== 'DELIVERY_PARTNER')) continue;
        if (!seen.has(row.id)) {
          dbStore.tickets.push(row);
          seen.add(row.id);
        } else {
          const idx = dbStore.tickets.findIndex((t: any) => t.id === row.id);
          if (idx >= 0) dbStore.tickets[idx] = { ...dbStore.tickets[idx], ...row };
        }
      }
      dbStore.tickets.sort(
        (a: any, b: any) =>
          new Date(b.updatedAt || b.createdAt || 0).getTime() -
          new Date(a.updatedAt || a.createdAt || 0).getTime()
      );
    } catch {
      // Fall back safely to in-memory tickets
    }
  }

  private ensureAttachmentDir() {
    try {
      if (!fs.existsSync(this.attachmentDir)) {
        fs.mkdirSync(this.attachmentDir, { recursive: true });
      }
    } catch {
      // Handled at write time
    }
  }

  private isSeedDemoCustomer(customerId: string): boolean {
    return customerId === 'cust-9876543210' || customerId === 'cust-demo-1';
  }

  private ownsTicket(ticket: any, customerId: string): boolean {
    return ticket?.customerId
      ? ticket.customerId === customerId
      : this.isSeedDemoCustomer(customerId);
  }

  private sanitizeAttachments(
    rawAttachments: any,
    customerId: string
  ): SupportAttachmentRef[] {
    if (!Array.isArray(rawAttachments)) return [];
    const cleaned: SupportAttachmentRef[] = [];
    for (const item of rawAttachments.slice(0, MAX_ATTACHMENTS_PER_REQUEST)) {
      if (!item || typeof item !== 'object') continue;
      const storageKey = path.basename(String(item.storageKey || '').trim());
      if (!/^sup-att-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(storageKey)) {
        continue;
      }
      const owner = this.attachmentOwners.get(storageKey);
      if (owner && owner !== customerId) {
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
  getCategories(@Headers('x-tenant-id') headerTenantId?: string) {
    const tenantId = headerTenantId || DEFAULT_TENANT_ID;
    const storeCfg = companyAdminDataService.getPublicStoreConfig(tenantId);
    return {
      success: true,
      data: {
        categories: [
          {
            code: 'DELIVERY',
            label: 'Delivery & Offloading',
            description: 'Site gate access, driver ETA, or vehicle offloading requests.',
          },
          {
            code: 'ORDER',
            label: 'Order Assistance',
            description: 'Order items, invoice, or fulfilment status queries.',
          },
          {
            code: 'PAYMENT',
            label: 'Payment & GST Billing',
            description: 'UPI, card, Razorpay verification, or GST invoice queries.',
          },
          {
            code: 'PRODUCT',
            label: 'Damaged / Incorrect Material',
            description: 'Damaged bags, shortages, or wrong material delivered.',
          },
          {
            code: 'REFUND',
            label: 'Returns & Refunds',
            description: 'Refund tracking, cancellation credits, or wallet refunds.',
          },
          {
            code: 'ACCOUNT',
            label: 'Account & Membership',
            description: 'Profile, addresses, or Buildora Membership questions.',
          },
          {
            code: 'OTHER',
            label: 'General Inquiry',
            description: 'Other assistance with BUILDORA 60 services.',
          },
        ],
        priorities: [
          { code: 'LOW', label: 'Low' },
          { code: 'MEDIUM', label: 'Medium' },
          { code: 'HIGH', label: 'High (Urgent Site Issue)' },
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
          operatingHours: storeCfg.deliveryConfig?.standardEtaText || null,
        },
      },
    };
  }

  @Get('tickets')
  getTickets(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('category') category?: string,
    @Query('search') search?: string,
    @Query('page') rawPage?: string,
    @Query('limit') rawLimit?: string
  ) {
    const cust = requireCustomer(authHeader);
    let list = dbStore.tickets
      .filter((t: any) => this.ownsTicket(t, cust.sub))
      .sort(
        (a: any, b: any) =>
          new Date(b.updatedAt || b.createdAt || 0).getTime() -
          new Date(a.updatedAt || a.createdAt || 0).getTime()
      );

    const statusFilter = String(status || 'ALL').trim().toUpperCase();
    if (statusFilter && statusFilter !== 'ALL') {
      list = list.filter(
        (t: any) => String(t.status || '').toUpperCase() === statusFilter
      );
    }

    const catFilter = String(category || 'ALL').trim().toUpperCase();
    if (catFilter && catFilter !== 'ALL') {
      list = list.filter(
        (t: any) => String(t.category || '').toUpperCase() === catFilter
      );
    }

    const needle = String(search || '').trim().toLowerCase();
    if (needle) {
      list = list.filter(
        (t: any) =>
          String(t.ticketNumber || '').toLowerCase().includes(needle) ||
          String(t.subject || '').toLowerCase().includes(needle) ||
          String(t.description || '').toLowerCase().includes(needle) ||
          String(t.orderId || '').toLowerCase().includes(needle)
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
    const limit = hasPagination ? Math.min(50, Math.floor(parsedLimit)) : Math.max(1, total);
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
  getTicketById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tkt = dbStore.tickets.find(
      (t) => t.id === id || t.ticketNumber === id
    ) as any;
    if (!tkt) throw new NotFoundException('Ticket not found');
    if (!this.ownsTicket(tkt, cust.sub)) {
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
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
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
    this.attachmentOwners.set(storageKey, cust.sub);

    const attachment: SupportAttachmentRef = {
      id: `att-${Date.now()}-${crypto.randomBytes(2).toString('hex')}`,
      fileName: path.basename(file.originalname || storageKey).slice(0, 120),
      mimeType: detected.mimeType,
      fileSize: file.buffer.length,
      storageKey,
      uploadedAt: new Date().toISOString(),
    };

    return {
      success: true,
      data: attachment,
    };
  }

  @Get('attachments/:storageKey')
  getAttachment(
    @Param('storageKey') rawStorageKey: string,
    @Headers('authorization') authHeader?: string,
    @Res() res?: Response
  ) {
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new ForbiddenException('Authorization bearer token is required.');
    }

    let isAdmin = false;
    let customerId: string | null = null;
    try {
      companyAdminSecurityService.verifyAccessToken(authHeader);
      isAdmin = true;
    } catch {
      const cust = requireCustomer(authHeader);
      customerId = cust.sub;
    }

    const cleanKey = path.basename(String(rawStorageKey || '').split('?')[0]);
    if (!/^sup-att-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(cleanKey)) {
      throw new NotFoundException('Support attachment not found.');
    }

    if (!isAdmin && customerId) {
      const owner = this.attachmentOwners.get(cleanKey);
      const referencedInOwnedTicket = dbStore.tickets.some((t: any) => {
        if (!this.ownsTicket(t, customerId!)) return false;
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
      if (owner !== customerId && !referencedInOwnedTicket) {
        throw new ForbiddenException(
          'You do not have permission to access this attachment.'
        );
      }
    }

    const filePath = path.join(this.attachmentDir, cleanKey);
    if (!fs.existsSync(filePath)) {
      throw new NotFoundException('Support attachment file does not exist.');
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
    @Headers('idempotency-key') idempotencyHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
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
    if (!VALID_TICKET_CATEGORIES.includes(rawCat as any)) {
      throw new BadRequestException('Invalid support ticket category.');
    }
    const priority = VALID_TICKET_PRIORITIES.includes(rawPriority as any)
      ? (rawPriority as 'LOW' | 'MEDIUM' | 'HIGH')
      : 'MEDIUM';

    const idemRaw = String(idempotencyHeader || body?.idempotencyKey || '').trim();
    const idemKey = idemRaw ? `${cust.sub}:${idemRaw}` : '';
    if (idemKey && this.idempotencyCache.has(idemKey)) {
      return {
        success: true,
        duplicatePrevented: true,
        data: this.idempotencyCache.get(idemKey),
      };
    }

    // Prevent accidental rapid double-submit within 15 seconds with identical subject & description
    const recentDuplicate = dbStore.tickets.find((t: any) => {
      if (!this.ownsTicket(t, cust.sub)) return false;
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
    if (cleanOrderId) {
      const matchedOrder = dbStore.orders.find(
        (o: any) => o.id === cleanOrderId || o.orderNumber === cleanOrderId
      ) as any;
      if (!matchedOrder) {
        throw new BadRequestException(
          `Order '${cleanOrderId}' was not found for your account.`
        );
      }
      const orderOwned = matchedOrder.customerId
        ? matchedOrder.customerId === cust.sub
        : this.isSeedDemoCustomer(cust.sub);
      if (!orderOwned) {
        throw new ForbiddenException(
          'You cannot create a support ticket for another customer’s order.'
        );
      }
      cleanOrderId = matchedOrder.orderNumber || matchedOrder.id;
    }

    const membershipTxId = body?.membershipTransactionId
      ? String(body.membershipTransactionId).trim()
      : undefined;
    if (membershipTxId) {
      const mTx = membershipService.findTransaction({
        transactionId: membershipTxId,
      });
      if (mTx && mTx.customerId !== cust.sub) {
        throw new ForbiddenException(
          'You cannot reference another customer’s membership transaction.'
        );
      }
    }

    const attachments = this.sanitizeAttachments(body?.attachments, cust.sub);
    const id = 'tkt-' + Date.now();
    const ticketNumber =
      'TKT-' +
      new Date().getFullYear() +
      '-' +
      Math.floor(1000 + Math.random() * 9000);
    const now = new Date().toISOString();

    const newTicket: SupportTicket & {
      customerId?: string;
      customerName?: string;
      tenantId?: string;
      paymentId?: string;
      membershipTransactionId?: string;
      attachments?: SupportAttachmentRef[];
    } = {
      id,
      ticketNumber,
      customerId: cust.sub,
      customerName: cust.name || body?.customerName || 'Customer',
      tenantId: cust.tenantId || DEFAULT_TENANT_ID,
      category: rawCat as SupportTicket['category'],
      orderId: cleanOrderId,
      paymentId: body?.paymentId ? String(body.paymentId).trim() : undefined,
      membershipTransactionId: membershipTxId,
      priority,
      subject,
      description,
      status: 'OPEN',
      attachments,
      createdAt: now,
      updatedAt: now,
      messages: [
        {
          sender: 'CUSTOMER',
          message: description,
          timestamp: now,
          ...(attachments.length > 0 ? { attachments } : {}),
        } as any,
      ],
    };

    dbStore.tickets.unshift(newTicket);
    await platformPersistenceService.upsert(PlatformSupportTicketModel, newTicket);

    if (idemKey) {
      this.idempotencyCache.set(idemKey, newTicket);
    }

    await platformNotificationService.dispatch({
      tenantId: newTicket.tenantId,
      recipientRole: 'ADMIN',
      recipientId: 'TENANT_ADMIN',
      type: 'SUPPORT',
      title: `New Customer Ticket ${ticketNumber}`,
      message: `${newTicket.customerName}: ${newTicket.subject}`,
      severity: newTicket.priority === 'HIGH' ? 'WARNING' : 'INFO',
      actionUrl: '/notifications',
      metadata: { ticketId: id, ticketNumber },
    });

    return { success: true, data: newTicket };
  }

  @Post('tickets/:id/messages')
  async addMessage(
    @Param('id') id: string,
    @Body() body: { message?: string; attachments?: any[] },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tkt = dbStore.tickets.find(
      (t) => t.id === id || t.ticketNumber === id
    ) as any;
    if (!tkt) throw new NotFoundException('Ticket not found');
    if (!this.ownsTicket(tkt, cust.sub)) {
      throw new ForbiddenException(
        'You do not have permission to post to this support ticket.'
      );
    }

    if (String(tkt.status || '').toUpperCase() === 'CLOSED') {
      throw new BadRequestException(
        'This support ticket is closed. Please create a new support request.'
      );
    }

    const message = String(body?.message || '').trim();
    const attachments = this.sanitizeAttachments(body?.attachments, cust.sub);
    if (!message && attachments.length === 0) {
      throw new BadRequestException('Please enter a reply message.');
    }

    const now = new Date().toISOString();
    tkt.messages = Array.isArray(tkt.messages) ? tkt.messages : [];
    tkt.messages.push({
      sender: 'CUSTOMER',
      message: message || 'Attached file(s)',
      timestamp: now,
      ...(attachments.length > 0 ? { attachments } : {}),
    });
    tkt.updatedAt = now;
    await platformPersistenceService.upsert(PlatformSupportTicketModel, tkt);

    realtimeBus.emitToAdmin(
      'notification.created',
      { ticketId: tkt.id, ticketNumber: tkt.ticketNumber, replyFrom: 'CUSTOMER' },
      tkt.tenantId || DEFAULT_TENANT_ID
    );

    return { success: true, data: tkt };
  }
}
