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
import { sanitizeSupportPhone } from '@buildora/utils';
import { dbStore } from '../../../database/store';
import { requireCustomer, verifyCustomerToken } from '../../../common/customer-auth.util';
import { companyAdminSecurityService } from '../../company-admin/services/company-admin-security.service';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';
import { supportService } from '../services/support.service';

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

async function submitCustomerContactInquiry(
  body: {
    name?: string;
    phone?: string;
    email?: string;
    subject?: string;
    message?: string;
    idempotencyKey?: string;
  },
  authHeader?: string,
  headerTenantId?: string
) {
  const verifiedCust = authHeader ? verifyCustomerToken(authHeader) : null;
  const cleanName = String(body?.name || verifiedCust?.name || '').trim();
  const cleanPhone = String(body?.phone || verifiedCust?.phone || '')
    .replace(/\D/g, '')
    .slice(-10);
  const cleanEmail = String(body?.email || verifiedCust?.email || '').trim();
  const cleanSubject = String(body?.subject || '').trim();
  const cleanMessage = String(body?.message || '').trim();

  if (cleanSubject.length < 3) {
    throw new BadRequestException('Please enter a subject (at least 3 characters).');
  }
  if (cleanMessage.length < 5) {
    throw new BadRequestException('Please describe your query (at least 5 characters).');
  }

  const actor = verifiedCust?.sub
    ? {
        sub: verifiedCust.sub,
        name: cleanName || verifiedCust.name || 'Customer',
        email: cleanEmail || verifiedCust.email,
        phone: cleanPhone || verifiedCust.phone,
        tenantId: verifiedCust.tenantId || headerTenantId || DEFAULT_TENANT_ID,
      }
    : {
        // Scope anonymous contact queries to a unique guest ID so private customer inboxes remain isolated
        sub: `guest-${crypto.randomUUID().slice(0, 12)}`,
        name: cleanName || 'Website Visitor',
        email: cleanEmail || undefined,
        phone: cleanPhone || undefined,
        tenantId: headerTenantId || DEFAULT_TENANT_ID,
      };

  const res = await supportService.createCustomerTicket(
    actor,
    {
      category: 'OTHER',
      priority: 'NORMAL',
      preferredContactMethod: cleanPhone ? 'PHONE' : cleanEmail ? 'EMAIL' : 'IN_APP',
      subject: cleanSubject.slice(0, 200),
      description: cleanMessage.slice(0, 4000),
      customerName: actor.name,
    },
    () => [],
    body?.idempotencyKey
  );

  dbStore.contactInquiries.unshift({
    id: res.ticket.id,
    ticketNumber: res.ticket.ticketNumber,
    name: actor.name,
    phone: actor.phone,
    email: actor.email,
    subject: res.ticket.subject,
    message: res.ticket.description,
    status: 'PENDING',
    createdAt: res.ticket.createdAt,
  });

  return {
    success: true,
    message: `Inquiry ${res.ticket.ticketNumber} submitted to Company Admin support.`,
    data: res.ticket,
  };
}

@Controller('api/v1/support')
export class SupportController implements OnModuleInit {
  private readonly attachmentDir = path.resolve(
    process.cwd(),
    'uploads',
    'support-attachments'
  );
  private readonly attachmentOwners = new Map<string, string>();

  async onModuleInit() {
    this.ensureAttachmentDir();
    await supportService.ensureInitialized();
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
  async getCategories(@Headers('x-tenant-id') headerTenantId?: string) {
    const tenantId = headerTenantId || DEFAULT_TENANT_ID;
    const storeCfg = companyAdminDataService.getPublicStoreConfig(tenantId);
    const categories = await supportService.getCategories('CUSTOMER', tenantId);
    return {
      success: true,
      data: {
        categories: categories.map((c) => ({
          id: c.id,
          code: c.code,
          name: c.name,
          label: c.name,
          description: c.description || '',
          issueTypes: (c.issueTypes || []).map((it) => ({
            ...it,
            label: it.name,
          })),
        })),
        priorities: [
          { code: 'LOW', label: 'Low' },
          { code: 'NORMAL', label: 'Normal' },
          { code: 'HIGH', label: 'High (Urgent Site Issue)' },
          { code: 'URGENT', label: 'Urgent (Critical Blocker)' },
        ],
        statuses: [
          'NEW',
          'OPEN',
          'ASSIGNED',
          'IN_PROGRESS',
          'WAITING_FOR_CUSTOMER',
          'ESCALATED',
          'RESOLVED',
          'CLOSED',
          'REOPENED',
        ],
        refundPolicySummary: {
          note: 'Refund and return requests are reviewed against product eligibility, delivery condition, and payment method rules. Submitting a ticket does not automatically approve a refund or alter payment status.',
          preDispatchCancelAllowed: true,
        },
        attachments: {
          supported: true,
          maxFiles: MAX_ATTACHMENTS_PER_REQUEST,
          maxSizeBytes: MAX_SUPPORT_ATTACHMENT_BYTES,
          allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        },
        contact: {
          phone: sanitizeSupportPhone(storeCfg.supportPhone),
          email: storeCfg.supportEmail,
          supportPhone: sanitizeSupportPhone(storeCfg.supportPhone),
          supportEmail: storeCfg.supportEmail,
          websiteUrl: storeCfg.websiteUrl,
          operatingHours: storeCfg.deliveryConfig?.standardEtaText || null,
        },
      },
    };
  }

  @Get('tickets')
  async getTickets(
    @Headers('authorization') authHeader?: string,
    @Query('status') status?: string,
    @Query('category') category?: string,
    @Query('issueType') issueType?: string,
    @Query('search') search?: string,
    @Query('page') rawPage?: string,
    @Query('limit') rawLimit?: string
  ) {
    const cust = requireCustomer(authHeader);
    const result = await supportService.listRequesterTickets({
      actorRole: 'CUSTOMER',
      actorId: cust.sub,
      status,
      category,
      issueType,
      search,
      page: rawPage ? Number(rawPage) : undefined,
      limit: rawLimit ? Number(rawLimit) : undefined,
    });
    return {
      success: true,
      data: result.data,
      statusCounts: result.statusCounts,
      meta: result.meta,
    };
  }

  @Get('tickets/:id')
  async getTicketById(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const tkt = await supportService.getRequesterTicketById('CUSTOMER', cust.sub, id);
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
    supportService.registerAttachmentOwner(storageKey, cust.sub, 'CUSTOMER');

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
      if (!this.attachmentOwners.has(cleanKey)) {
        const registered = supportService.getAttachmentOwner(cleanKey);
        if (registered) this.attachmentOwners.set(cleanKey, registered.ownerId);
      }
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
    @Headers('idempotency-key') idempotencyHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const cust = requireCustomer(authHeader);
    const resolvedCust = {
      ...cust,
      tenantId: cust.tenantId || headerTenantId || DEFAULT_TENANT_ID,
    };
    const idemRaw = String(idempotencyHeader || body?.idempotencyKey || '').trim();
    const res = await supportService.createCustomerTicket(
      resolvedCust,
      body,
      (raw, ownerId) => this.sanitizeAttachments(raw, ownerId),
      idemRaw || undefined
    );
    return {
      success: true,
      ...(res.duplicatePrevented ? { duplicatePrevented: true } : {}),
      data: res.ticket,
    };
  }

  @Post('contact')
  async createContactQuery(
    @Body()
    body: {
      name?: string;
      phone?: string;
      email?: string;
      subject?: string;
      message?: string;
      idempotencyKey?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    return submitCustomerContactInquiry(body, authHeader, headerTenantId);
  }

  @Post('tickets/:id/messages')
  async addMessage(
    @Param('id') id: string,
    @Body() body: { message?: string; text?: string; attachments?: any[] },
    @Headers('authorization') authHeader?: string
  ) {
    const cust = requireCustomer(authHeader);
    const attachments = this.sanitizeAttachments(body?.attachments, cust.sub);
    const res = await supportService.addRequesterReply({
      idOrNumber: id,
      actorId: cust.sub,
      actorName: cust.name || 'Customer',
      actorRole: 'CUSTOMER',
      message: String(body?.message || body?.text || ''),
      attachments,
    });
    return { success: true, data: res.ticket, messageRecord: res.messageRecord };
  }
}

@Controller('api/v1/contact')
export class ContactSupportController {
  @Post()
  async createContactQuery(
    @Body()
    body: {
      name?: string;
      phone?: string;
      email?: string;
      subject?: string;
      message?: string;
      idempotencyKey?: string;
    },
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    return submitCustomerContactInquiry(body, authHeader, headerTenantId);
  }
}
