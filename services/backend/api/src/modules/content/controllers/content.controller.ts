import { Controller, Get, Post, Param, Body, Headers, Header, Query, Res } from '@nestjs/common';
import type { Response } from 'express';
import { dbStore } from '../../../database/store';
import { companyAdminDataService } from '../../company-admin/services/company-admin-data.service';
import { DEFAULT_TENANT_ID } from '../../vendors/controllers/vendor.controller';
import { storageService } from '../../vendors/services/storage.service';

@Controller('api/v1')
export class ContentController {
  @Get('content/uploads/hero-banners/:filename')
  async serveHeroBannerImage(
    @Param('filename') filename: string,
    @Res() res: Response
  ) {
    const fileMeta = await storageService.getHeroBannerFileAsync(filename);
    res.setHeader('Content-Type', fileMeta.mimeType);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    if (fileMeta.buffer) {
      return res.send(fileMeta.buffer);
    }
    return res.sendFile(fileMeta.filePath);
  }

  @Get('content/storefront')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  getPublishedStorefront(@Headers('x-tenant-id') tenantId?: string) {
    return {
      success: true,
      data: companyAdminDataService.getPublishedStorefrontContent(
        tenantId || DEFAULT_TENANT_ID
      ),
    };
  }

  @Get('knowledge-hub')
  getArticles(@Headers('x-tenant-id') tenantId?: string) {
    const activeTenant = tenantId || DEFAULT_TENANT_ID;
    const articles = dbStore.knowledgeArticles.filter(
      (a: any) => a.isPublished !== false && (!a.tenantId || a.tenantId === activeTenant)
    );
    return {
      success: true,
      data: articles
    };
  }

  @Get('knowledge-hub/:slug')
  getArticleBySlug(@Param('slug') slug: string, @Headers('x-tenant-id') tenantId?: string) {
    const activeTenant = tenantId || DEFAULT_TENANT_ID;
    const article = dbStore.knowledgeArticles.find(
      (a: any) => a.slug === slug && a.isPublished !== false && (!a.tenantId || a.tenantId === activeTenant)
    );
    return {
      success: !!article,
      data: article
    };
  }

  @Get('faqs')
  getFaqs(
    @Headers('x-tenant-id') tenantId?: string,
    @Query('category') category?: string,
    @Query('q') query?: string
  ) {
    const activeTenant = tenantId || DEFAULT_TENANT_ID;
    let faqs = dbStore.faqs.filter(
      (f: any) => f.isActive !== false && (!f.tenantId || f.tenantId === activeTenant)
    );
    const cat = String(category || '').trim().toLowerCase();
    if (cat && cat !== 'all') {
      faqs = faqs.filter(
        (f: any) => String(f.category || '').trim().toLowerCase() === cat
      );
    }
    const q = String(query || '').trim().toLowerCase();
    if (q) {
      faqs = faqs.filter(
        (f: any) =>
          String(f.question || '').toLowerCase().includes(q) ||
          String(f.answer || '').toLowerCase().includes(q) ||
          String(f.category || '').toLowerCase().includes(q)
      );
    }
    return {
      success: true,
      data: faqs
    };
  }

  @Post('contact')
  submitContactForm(@Body() body: any) {
    const inquiry = {
      id: 'inq-' + Date.now(),
      ...body,
      receivedAt: new Date().toISOString()
    };
    dbStore.contactInquiries.push(inquiry);

    return {
      success: true,
      message: 'Inquiry received. A site advisor will contact you within 30 minutes.',
      data: inquiry
    };
  }
}
