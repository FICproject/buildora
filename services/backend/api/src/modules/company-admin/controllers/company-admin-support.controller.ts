import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Headers,
  NotFoundException,
  Param,
  Patch,
  Post,
  Put,
  Query,
  Req,
  Res,
} from '@nestjs/common';
import { Response } from 'express';
import * as fs from 'fs';
import * as path from 'path';
import { companyAdminSecurityService } from '../services/company-admin-security.service';
import { supportService, SupportTicketStatus } from '../../support/services/support.service';
import { storageService } from '../../vendors/services/storage.service';

@Controller('api/v1/company-admin/support')
export class CompanyAdminSupportController {
  private requireAdmin(
    authHeader: string | undefined,
    permission: string,
    headerTenantId?: string
  ) {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    companyAdminSecurityService.checkRateLimit(`ca-sup:${admin.sub}`, 300, 60_000);
    companyAdminSecurityService.assertTenantAccess(admin, headerTenantId);
    companyAdminSecurityService.assertPermission(admin, permission);
    return { admin, tenantId: admin.tenantId };
  }

  @Get('tickets')
  async listTickets(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('sourceType') sourceType?: string,
    @Query('ticketId') ticketId?: string,
    @Query('categoryId') categoryId?: string,
    @Query('issueTypeId') issueTypeId?: string,
    @Query('priority') priority?: string,
    @Query('status') status?: string,
    @Query('assignedTo') assignedTo?: string,
    @Query('createdDate') createdDate?: string,
    @Query('updatedDate') updatedDate?: string,
    @Query('relatedOrderId') relatedOrderId?: string,
    @Query('relatedProduct') relatedProduct?: string,
    @Query('vendorName') vendorName?: string,
    @Query('overdueOnly') overdueOnly?: string,
    @Query('search') search?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:read', headerTenantId);
    const data = await supportService.listAdminTickets(tenantId, {
      sourceType,
      ticketId,
      categoryId,
      issueTypeId,
      priority,
      status,
      assignedTo,
      createdDate,
      updatedDate,
      relatedOrderId,
      relatedProduct,
      vendorName,
      overdueOnly,
      search,
      page,
      limit,
    });
    return { success: true, data };
  }

  @Get('tickets/:id')
  async getTicketDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:read', headerTenantId);
    const data = await supportService.getAdminTicketDetail(tenantId, id);
    return { success: true, data };
  }

  @Patch('tickets/:id')
  async updateTicket(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      status?: string;
      priority?: string;
      assignedTo?: string;
      resolutionNote?: string;
      resolutionSummary?: string;
      escalationReason?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.adminUpdateTicket(
      tenantId,
      admin,
      id,
      body || {},
      req?.ip || '127.0.0.1'
    );
    return { success: true, data };
  }

  @Post('tickets/:id/assign')
  async assignTicket(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { assignedTo?: string; assignedToId?: string | null },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.adminUpdateTicket(
      tenantId,
      admin,
      id,
      { assignedTo: (body?.assignedTo ?? body?.assignedToId ?? '') as string },
      req?.ip || '127.0.0.1'
    );
    return { success: true, data };
  }

  @Post('tickets/:id/escalate')
  async escalateTicket(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string; priority?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.adminUpdateTicket(
      tenantId,
      admin,
      id,
      {
        status: 'ESCALATED',
        priority: body?.priority || 'URGENT',
        escalationReason: body?.reason || 'Escalated for senior review.',
      },
      req?.ip || '127.0.0.1'
    );
    return { success: true, data };
  }

  @Post('tickets/:id/reply')
  async replyTicket(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      message?: string;
      text?: string;
      visibility?: 'EXTERNAL' | 'INTERNAL';
      nextStatus?: SupportTicketStatus;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.adminAddReply(
      tenantId,
      admin,
      id,
      body || {},
      req?.ip || '127.0.0.1'
    );
    return { success: true, data };
  }

  @Get('categories')
  async listCategories(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('sourceType') sourceType?: 'CUSTOMER' | 'VENDOR'
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:read', headerTenantId);
    const data = await supportService.getCategories(sourceType, tenantId, true);
    return { success: true, data };
  }

  @Post('categories')
  async createCategory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.upsertCategory(tenantId, body || {});
    return { success: true, data };
  }

  @Put('categories/:id')
  async updateCategory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const data = await supportService.upsertCategory(tenantId, { ...(body || {}), id });
    return { success: true, data };
  }

  @Get('sla-configs')
  async listSlaConfigs(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:read', headerTenantId);
    const data = await supportService.getSlaConfigs(tenantId);
    return { success: true, data };
  }

  @Put('sla-configs')
  async saveSlaConfig(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { id?: string; categoryId?: string; priority?: string; targetMinutes?: number; escalationMinutes?: number; resolutionHours?: number; firstResponseHours?: number; isActive?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const targetMinutes =
      Number(body?.targetMinutes) ||
      (body?.resolutionHours ? Math.max(15, Number(body.resolutionHours) * 60) : 0);
    if (!body?.priority || !targetMinutes) {
      throw new BadRequestException('priority and targetMinutes are required.');
    }
    const escalationMinutes =
      Number(body?.escalationMinutes) ||
      (body?.firstResponseHours ? Math.max(10, Number(body.firstResponseHours) * 60) : undefined);
    const data = await supportService.upsertSlaConfig(tenantId, {
      ...body,
      priority: body.priority,
      targetMinutes,
      escalationMinutes,
    });
    return { success: true, data };
  }

  @Put('sla-configs/:priority')
  async saveSlaConfigByPriority(
    @Param('priority') priority: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { id?: string; categoryId?: string; targetMinutes?: number; escalationMinutes?: number; resolutionHours?: number; firstResponseHours?: number; isActive?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const targetMinutes =
      Number(body?.targetMinutes) ||
      (body?.resolutionHours ? Math.max(15, Number(body.resolutionHours) * 60) : 240);
    const escalationMinutes =
      Number(body?.escalationMinutes) ||
      (body?.firstResponseHours ? Math.max(10, Number(body.firstResponseHours) * 60) : undefined);
    const data = await supportService.upsertSlaConfig(tenantId, {
      ...(body || {}),
      priority,
      targetMinutes,
      escalationMinutes,
    });
    return { success: true, data };
  }

  @Get('attachments/:storageKey')
  getAdminAttachment(
    @Param('storageKey') rawStorageKey: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Res() res?: Response
  ) {
    this.requireAdmin(authHeader, 'support:read', headerTenantId);
    const cleanKey = path.basename(String(rawStorageKey || '').split('?')[0]);

    if (/^sup-att-[a-f0-9-]+\.(pdf|jpg|jpeg|png|webp)$/i.test(cleanKey)) {
      const custPath = path.resolve(process.cwd(), 'uploads', 'support-attachments', cleanKey);
      if (!fs.existsSync(custPath)) {
        throw new NotFoundException('Support attachment not found.');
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
      return res!.sendFile(custPath);
    }

    const resolved = storageService.getDocumentFilePath(cleanKey);
    res!.setHeader('Content-Type', resolved.mimeType);
    res!.setHeader('Content-Disposition', `inline; filename="${cleanKey}"`);
    res!.setHeader('Content-Length', String(resolved.fileSize));
    res!.setHeader('Cache-Control', 'no-store, private');
    return res!.sendFile(resolved.filePath);
  }
}
