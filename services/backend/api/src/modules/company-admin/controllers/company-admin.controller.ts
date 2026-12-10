import {
  Controller,
  Get,
  Post,
  Patch,
  Put,
  Delete,
  Header,
  Param,
  Query,
  Body,
  Headers,
  Req,
  Res,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import type { Response } from 'express';
import { FileInterceptor } from '@nestjs/platform-express';
import { storageService } from '../../vendors/services/storage.service';
import { deliveryDispatchOfferService } from '../../delivery/services/delivery-dispatch-offer.service';
import { vehicleEligibilityService } from '../../delivery/services/vehicle-eligibility.service';
import { deliveryLocationService } from '../../delivery-partners/services/delivery-location.service';
import { deliveryPartnerPersistenceService } from '../../delivery-partners/services/delivery-partner-persistence.service';
import { dbStore } from '../../../database/store';
import { taxonomyService } from '../../catalogue/services/taxonomy.service';
import {
  DEFAULT_TENANT_ID,
  DEFAULT_VENDOR_ID,
  vendorRecords,
  vendorProducts,
  vendorOrders,
  vendorSettlements,
  vendorStockMovements,
  vendorWarehouses,
  vendorReturns,
  vendorPromotions,
  vendorSupportTickets,
  vendorNotifications,
} from '../../vendors/controllers/vendor.controller';
import { vendorPersistenceService } from '../../vendors/services/vendor-persistence.service';
import { vendorNotificationService } from '../../vendors/services/vendor-notification.service';
import {
  PlatformProductModel,
  PlatformStockMovementModel,
  PlatformOrderModel,
  PlatformReturnModel,
  PlatformSettlementModel,
  PlatformSupportTicketModel,
  PlatformWarehouseModel,
  CatalogBrandModel,
  CatalogAttributeModel,
  PlatformCouponModel,
  PlatformPromotionModel,
  KnowledgeArticleModel,
  FaqModel,
  ServiceableZoneModel,
  NotificationTemplateModel,
  DispatchAssignmentModel,
  platformPersistenceService,
} from '../../../database/platform-persistence.service';
import { realtimeBus } from '../../realtime/realtime-bus';
import { platformNotificationService } from '../../notifications/platform-notification.service';
import { orderSyncService, resolvePaymentStatusOnOrderCancel } from '../../orders/services/order-sync.service';
import { gstInvoiceService } from '../../orders/services/gst-invoice.service';
import {
  fulfilmentLifecycleService,
  VEHICLE_CAPACITY_SPECS,
} from '../../orders/services/fulfilment-lifecycle.service';
import { companyAdminSecurityService, CompanyAdminRole, CompanyAdminTokenPayload, COMPANY_ADMIN_PERMISSION_MATRIX } from '../services/company-admin-security.service';
import { supportService } from '../../support/services/support.service';
import {
  companyAdminDataService,
  CompanyContentRecord,
} from '../services/company-admin-data.service';
import {
  companyAdminPersistenceService,
  CompanyTenantModel,
  CompanyAdminUserModel,
  CompanyContentModel,
  CompanyDeliveryPartnerModel,
  CompanyCustomerModel,
} from '../services/company-admin-persistence.service';

@Controller('api/v1/company-admin')
export class CompanyAdminController {
  private requireAdmin(
    authHeader: string | undefined,
    permission: string,
    headerTenantId?: string,
    queryTenantId?: string
  ): { admin: CompanyAdminTokenPayload; tenantId: string } {
    const admin = companyAdminSecurityService.verifyAccessToken(authHeader);
    companyAdminSecurityService.checkRateLimit(`ca-api:${admin.sub}`, 300, 60_000);
    companyAdminSecurityService.assertTenantAccess(admin, headerTenantId);
    companyAdminSecurityService.assertTenantAccess(admin, queryTenantId);
    companyAdminSecurityService.assertPermission(admin, permission);
    return { admin, tenantId: admin.tenantId };
  }

  private isInRange(isoDate: string | undefined, startMs: number, endMs: number): boolean {
    if (!isoDate) return false;
    const ms = new Date(isoDate).getTime();
    if (Number.isNaN(ms)) return false;
    return ms >= startMs && ms <= endMs;
  }

  private resolveDateRange(period = '30d', from?: string, to?: string) {
    // Business timezone: IST (UTC+05:30)
    const IST_OFFSET_MS = 330 * 60 * 1000;
    const istNow = new Date(Date.now() + IST_OFFSET_MS);
    const y = istNow.getUTCFullYear();
    const m = istNow.getUTCMonth();
    const d = istNow.getUTCDate();
    const startOfTodayMs = Date.UTC(y, m, d, 0, 0, 0, 0) - IST_OFFSET_MS;
    const endOfTodayMs = Date.UTC(y, m, d, 23, 59, 59, 999) - IST_OFFSET_MS;

    if (period === 'today') {
      return { startMs: startOfTodayMs, endMs: endOfTodayMs, label: 'Today' };
    }
    if (period === 'yesterday') {
      return {
        startMs: startOfTodayMs - 86400000,
        endMs: startOfTodayMs - 1,
        label: 'Yesterday',
      };
    }
    if (period === '7d') {
      return {
        startMs: startOfTodayMs - 6 * 86400000,
        endMs: endOfTodayMs,
        label: 'Last 7 Days',
      };
    }
    if (period === 'month') {
      const mStartMs = Date.UTC(y, m, 1, 0, 0, 0, 0) - IST_OFFSET_MS;
      return { startMs: mStartMs, endMs: endOfTodayMs, label: 'This Month' };
    }
    if (period === 'custom' && from && to) {
      const fMs = new Date(`${from}T00:00:00+05:30`).getTime();
      const tMs = new Date(`${to}T23:59:59.999+05:30`).getTime();
      if (!Number.isNaN(fMs) && !Number.isNaN(tMs)) {
        return { startMs: fMs, endMs: tMs, label: `${from} to ${to}` };
      }
    }
    return {
      startMs: startOfTodayMs - 29 * 86400000,
      endMs: endOfTodayMs,
      label: 'Last 30 Days',
    };
  }

  // ==================== 1. DASHBOARD & OVERVIEW ====================

  @Get('dashboard')
  async getDashboard(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('tenantId') queryTenantId?: string,
    @Query('period') period = '30d',
    @Query('from') from?: string,
    @Query('to') to?: string
  ) {
    const { tenantId } = this.requireAdmin(
      authHeader,
      'dashboard:read',
      headerTenantId,
      queryTenantId
    );
    const range = this.resolveDateRange(period, from, to);

    const vendors = companyAdminDataService.getTenantVendors(tenantId);
    const products = companyAdminDataService.getTenantProducts(tenantId);
    const allOrders = companyAdminDataService.getTenantOrders(tenantId);
    const filteredOrders = allOrders.filter((o) =>
      this.isInRange(o.createdAt, range.startMs, range.endMs)
    );
    const settlements = companyAdminDataService.getTenantSettlements(tenantId);
    const returns = companyAdminDataService.getTenantReturns(tenantId);
    const customerStats = await companyAdminDataService.getCustomerStats(tenantId);
    const alerts = await companyAdminDataService.getTenantAlertsAsync(tenantId);
    const tickets = companyAdminDataService.getTenantSupportTickets(tenantId);

    const isSuccessfulOrder = (o: any) => {
      const st = String(o.status || '').toUpperCase();
      const pay = String(o.paymentStatus || 'PAID').toUpperCase();
      return st !== 'CANCELLED' && st !== 'FAILED' && pay !== 'FAILED' && pay !== 'PAYMENT_FAILED';
    };

    const revenueOrders = filteredOrders.filter(isSuccessfulOrder);
    const totalRevenue = revenueOrders.reduce((acc, o) => acc + Number(o.totalAmount || 0), 0);

    // Vendors & KYC breakdown (current records, independent of period filter)
    const activeVendors = vendors.filter(
      (v) => (v.approvalStatus === 'APPROVED' || v.approvalStatus === 'ACTIVE') && v.isActive
    );
    const inactiveVendors = vendors.length - activeVendors.length;
    const pendingKycStatuses = new Set([
      'PENDING_VERIFICATION',
      'UNDER_REVIEW',
      'SUBMITTED',
      'RESUBMISSION_REQUIRED',
    ]);
    const excludedKycStatuses = new Set(['DRAFT', 'REJECTED', 'SUSPENDED']);
    const hasPendingDocs = (v: any) =>
      Array.isArray(v.documents) &&
      v.documents.some((d: any) => ['PENDING', 'UNDER_REVIEW'].includes(String(d.status || '').toUpperCase()));

    const vendorsAwaitingKyc = vendors.filter(
      (v) =>
        !excludedKycStatuses.has(v.approvalStatus) &&
        (pendingKycStatuses.has(v.approvalStatus) || hasPendingDocs(v))
    );
    const newVendorApplications = vendors.filter((v) =>
      ['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW'].includes(v.approvalStatus)
    );
    const vendorsPendingGst = vendors.filter(
      (v) =>
        pendingKycStatuses.has(v.approvalStatus) &&
        (!v.gstin ||
          (Array.isArray(v.documents) &&
            v.documents.some(
              (d: any) =>
                String(d.type || d.documentType || '').toUpperCase().includes('GST') &&
                String(d.status || '').toUpperCase() !== 'VERIFIED'
            )))
    );

    // Product approvals & inventory (current records)
    const pendingProducts = products
      .filter((p) => this.isProductPendingApproval(p))
      .sort(
        (a, b) =>
          this.getProductSubmittedMs(b) - this.getProductSubmittedMs(a) ||
          String(b.id || '').localeCompare(String(a.id || ''))
      );
    const approvedProducts = products.filter((p) => this.isProductApproved(p));
    const rejectedProducts = products.filter((p) => this.isProductRejected(p));
    const liveProducts = approvedProducts.filter((p) => p.isActive);
    const lowStockAlerts = products.filter((p) => {
      const avail = Number(p.availableStock ?? Math.max(0, Number(p.stock ?? p.stockCount ?? 0) - Number(p.reservedStock ?? 0)));
      return avail > 0 && avail <= Number(p.lowStockThreshold || 25);
    });
    const outOfStockProducts = products.filter((p) => {
      const avail = Number(p.availableStock ?? Math.max(0, Number(p.stock ?? p.stockCount ?? 0) - Number(p.reservedStock ?? 0)));
      return avail <= 0;
    });

    // Customers count is resolved dynamically from MongoDB aggregation above

    // Orders (total in date range; pending is current operational queue)
    const pendingOrderStatuses = new Set([
      'NEW',
      'PLACED',
      'ORDER_PLACED',
      'CONFIRMED',
      'ACCEPTED',
      'PREPARING',
      'PROCESSING',
      'READY_FOR_PICKUP',
      'READY_FOR_DISPATCH',
    ]);
    const pendingOrders = allOrders.filter((o) =>
      pendingOrderStatuses.has(String(o.status || '').toUpperCase())
    );
    const activeDispatches = allOrders.filter((o) =>
      ['PICKED_UP', 'DISPATCHED', 'OUT_FOR_DELIVERY'].includes(String(o.status || '').toUpperCase())
    );
    const deliveredOrders = filteredOrders.filter(
      (o) => String(o.status || '').toUpperCase() === 'DELIVERED'
    );

    // Payments, Refunds & Settlements
    const capturedStatuses = new Set(['PAID', 'CAPTURED', 'SUCCESS', 'SETTLED']);
    const failedPayStatuses = new Set(['FAILED', 'PAYMENT_FAILED']);
    const pendingPayStatuses = new Set(['PENDING', 'UNPAID', 'AUTHORIZED']);

    const successfulPaymentsInPeriod = filteredOrders.filter((o) => {
      const st = String(o.status || '').toUpperCase();
      const pay = String(o.paymentStatus || 'PAID').toUpperCase();
      return st !== 'CANCELLED' && capturedStatuses.has(pay);
    });
    const totalSuccessfulPayments = successfulPaymentsInPeriod.reduce(
      (sum, o) => sum + Number(o.totalAmount || 0),
      0
    );

    const periodReturns = returns.filter((r) =>
      this.isInRange(r.resolvedAt || r.requestedAt, range.startMs, range.endMs)
    );
    const refundedReturnsInPeriod = periodReturns.filter(
      (r) => String(r.status || '').toUpperCase() === 'REFUNDED'
    );
    const totalRefundedAmount = refundedReturnsInPeriod.reduce(
      (sum, r) => sum + Number(r.totalRefundAmount || 0),
      0
    );
    const pendingRefundActions = returns.filter((r) =>
      ['REQUESTED', 'APPROVED'].includes(String(r.status || '').toUpperCase())
    );

    const failedPaymentOrders = allOrders.filter((o) =>
      failedPayStatuses.has(String(o.paymentStatus || '').toUpperCase())
    );
    const pendingPaymentOrders = allOrders.filter((o) => {
      const st = String(o.status || '').toUpperCase();
      const pay = String(o.paymentStatus || '').toUpperCase();
      return st !== 'CANCELLED' && pendingPayStatuses.has(pay);
    });

    const pendingSettlements = settlements.filter(
      (s) => !['PAID', 'COMPLETED'].includes(String(s.status || '').toUpperCase())
    );
    const completedSettlements = settlements.filter((s) =>
      ['PAID', 'COMPLETED'].includes(String(s.status || '').toUpperCase())
    );
    const failedSettlements = settlements.filter(
      (s) => String(s.status || '').toUpperCase() === 'FAILED'
    );
    const pendingSettlementAmount = pendingSettlements.reduce(
      (sum, s) => sum + Number(s.netAmount ?? s.netPayable ?? 0),
      0
    );
    const completedSettlementAmount = completedSettlements.reduce(
      (sum, s) => sum + Number(s.netAmount ?? s.netPayable ?? 0),
      0
    );

    // Support tickets (open customer/vendor issues)
    const openCustomerTickets = tickets.filter(
      (t) =>
        ['OPEN', 'IN_PROGRESS'].includes(String(t.status || '').toUpperCase()) &&
        (!t.source || t.source === 'CUSTOMER')
    );

    const earliestIso = (items: any[], fields: string[] = ['createdAt', 'requestedAt', 'updatedAt']) => {
      let minMs = Infinity;
      let minIso: string | undefined;
      for (const item of items) {
        for (const f of fields) {
          if (item?.[f]) {
            const ms = new Date(item[f]).getTime();
            if (!Number.isNaN(ms) && ms < minMs) {
              minMs = ms;
              minIso = item[f];
            }
            break;
          }
        }
      }
      return minIso;
    };

    const rawPendingActions = [
      {
        id: 'new-vendor-apps',
        actionType: 'New Vendor Applications',
        count: newVendorApplications.length,
        reference:
          newVendorApplications[0]?.businessName ||
          (newVendorApplications.length > 0 ? `${newVendorApplications.length} application(s)` : ''),
        pendingSince: earliestIso(newVendorApplications),
        status: newVendorApplications[0]?.approvalStatus || 'PENDING_VERIFICATION',
        actionLabel: 'Review',
        route: '/vendors?status=PENDING_VERIFICATION',
      },
      {
        id: 'kyc-verification',
        actionType: 'Pending KYC Verification',
        count: vendorsAwaitingKyc.length,
        reference:
          vendorsAwaitingKyc.map((v) => v.businessName).slice(0, 2).join(', ') || '',
        pendingSince: earliestIso(vendorsAwaitingKyc),
        status: 'KYC_PENDING',
        actionLabel: 'Review',
        route: '/vendors?status=PENDING_VERIFICATION',
      },
      {
        id: 'gst-verification',
        actionType: 'Pending GST Verification',
        count: vendorsPendingGst.length,
        reference: vendorsPendingGst[0]?.businessName || '',
        pendingSince: earliestIso(vendorsPendingGst),
        status: 'GST_PENDING',
        actionLabel: 'Review',
        route: '/vendors?status=PENDING_VERIFICATION',
      },
      {
        id: 'product-approvals',
        actionType: 'Pending Product Approvals',
        count: pendingProducts.length,
        reference:
          pendingProducts[0]?.name
            ? `${pendingProducts[0].name}${pendingProducts.length > 1 ? ` (+${pendingProducts.length - 1} more)` : ''}`
            : '',
        pendingSince: earliestIso(pendingProducts),
        status: 'PENDING_APPROVAL',
        actionLabel: 'Review',
        route: '/product-approvals',
      },
      {
        id: 'payment-refund-actions',
        actionType: 'Pending Payment or Refund Actions',
        count: failedPaymentOrders.length + pendingPaymentOrders.length + pendingRefundActions.length,
        reference:
          failedPaymentOrders[0]?.orderNumber ||
          pendingRefundActions[0]?.orderNumber ||
          pendingPaymentOrders[0]?.orderNumber ||
          '',
        pendingSince: earliestIso([
          ...failedPaymentOrders,
          ...pendingPaymentOrders,
          ...pendingRefundActions,
        ]),
        status: failedPaymentOrders.length > 0 ? 'PAYMENT_FAILED' : 'ACTION_REQUIRED',
        actionLabel: failedPaymentOrders.length > 0 ? 'Investigate' : 'View',
        route: pendingRefundActions.length > 0 && failedPaymentOrders.length === 0 ? '/orders?view=returns' : '/finance',
      },
      {
        id: 'pending-settlements',
        actionType: 'Vendor Settlements Awaiting Processing',
        count: pendingSettlements.length,
        reference:
          pendingSettlements[0]?.settlementNumber ||
          pendingSettlements[0]?.vendorName ||
          '',
        pendingSince: earliestIso(pendingSettlements),
        status: pendingSettlements[0]?.status || 'PENDING',
        actionLabel: 'View',
        route: '/finance',
      },
      {
        id: 'orders-attention',
        actionType: 'Orders Requiring Admin Attention',
        count: pendingOrders.length,
        reference: pendingOrders[0]?.orderNumber || pendingOrders[0]?.id || '',
        pendingSince: earliestIso(pendingOrders),
        status: pendingOrders[0]?.status || 'PENDING',
        actionLabel: 'View',
        route: '/orders?status=PENDING',
      },
      {
        id: 'support-issues',
        actionType: 'Open Customer Support Issues',
        count: openCustomerTickets.length,
        reference:
          openCustomerTickets[0]?.ticketNumber || openCustomerTickets[0]?.subject || '',
        pendingSince: earliestIso(openCustomerTickets),
        status: openCustomerTickets[0]?.status || 'OPEN',
        actionLabel: 'View',
        route: '/support',
      },
    ];

    const pendingActions = rawPendingActions.filter((item) => item.count > 0);

    const recentOrders = allOrders.slice(0, 5).map((o) => ({
      id: o.id,
      orderNumber: o.orderNumber || o.id,
      customerName: o.customerName || 'Customer',
      totalAmount: Number(o.totalAmount || 0),
      createdAt: o.createdAt,
      status: o.status,
      paymentStatus: o.paymentStatus || 'PAID',
    }));

    const recentVendors = [...vendors]
      .sort(
        (a, b) =>
          new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      )
      .slice(0, 5)
      .map((v) => ({
        id: v.id,
        businessName: v.businessName,
        contactPerson: v.contactPerson || v.name || '',
        createdAt: v.createdAt,
        kycStatus: pendingKycStatuses.has(v.approvalStatus)
          ? 'PENDING_VERIFICATION'
          : v.approvalStatus === 'APPROVED' || v.approvalStatus === 'ACTIVE'
            ? 'VERIFIED'
            : v.approvalStatus,
        accountStatus: v.isActive ? 'ACTIVE' : v.approvalStatus,
        approvalStatus: v.approvalStatus,
        needsVerification: pendingKycStatuses.has(v.approvalStatus),
      }));

    const importantAlerts = [...alerts]
      .sort(
        (a, b) =>
          new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      )
      .slice(0, 5);

    return {
      success: true,
      data: {
        tenant: companyAdminDataService.tenants.get(tenantId),
        dateRange: { period, label: range.label },
        kpis: {
          // Vendors
          totalVendors: vendors.length,
          activeVendors: activeVendors.length,
          inactiveVendors,
          // Pending KYC
          pendingKycCount: vendorsAwaitingKyc.length,
          pendingVendorApprovals: vendorsAwaitingKyc.length,
          newVendorApplications: newVendorApplications.length,
          pendingGstVerification: vendorsPendingGst.length,
          // Products
          totalProducts: products.length,
          pendingProductApprovals: pendingProducts.length,
          approvedProducts: approvedProducts.length,
          rejectedProducts: rejectedProducts.length,
          liveProducts: liveProducts.length,
          // Customers
          totalCustomers: customerStats.totalCustomers,
          activeCustomers: customerStats.activeCustomers,
          inactiveCustomers: customerStats.inactiveCustomers,
          // Orders
          totalOrders: filteredOrders.length,
          allTimeOrders: allOrders.length,
          pendingOrders: pendingOrders.length,
          activeDispatches: activeDispatches.length,
          deliveredOrders: deliveredOrders.length,
          // Revenue
          totalRevenue,
          revenueOrderCount: revenueOrders.length,
          // Payments & Settlements
          pendingSettlementCount: pendingSettlements.length,
          pendingSettlementAmount,
          failedPaymentsCount: failedPaymentOrders.length + failedSettlements.length,
          // Inventory
          lowStockCount: lowStockAlerts.length,
          outOfStockCount: outOfStockProducts.length,
          // Support & Returns
          pendingReturns: pendingRefundActions.length,
          openTickets: openCustomerTickets.length,
        },
        pendingActions,
        recentOrders,
        recentVendors,
        paymentSummary: {
          successfulPaymentsAmount: totalSuccessfulPayments,
          successfulPaymentsCount: successfulPaymentsInPeriod.length,
          totalRefundedAmount,
          refundedCount: refundedReturnsInPeriod.length,
          pendingSettlementCount: pendingSettlements.length,
          pendingSettlementAmount,
          completedSettlementCount: completedSettlements.length,
          completedSettlementAmount,
          failedTransactionsCount: failedPaymentOrders.length + failedSettlements.length,
          pendingRefundCount: pendingRefundActions.length,
        },
        recentNotifications: importantAlerts,
      },
    };
  }

  @Get('audit-logs')
  getAuditLogs(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('module') mod?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'dashboard:read', headerTenantId);
    let logs = companyAdminDataService.auditLogs.filter((l) => l.tenantId === tenantId);
    if (mod) logs = logs.filter((l) => l.module.toLowerCase() === mod.toLowerCase());
    return { success: true, data: logs.slice(0, 150) };
  }

  @Get('logs')
  getGlobalActivityLogs(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('module') mod?: string,
    @Query('category') category?: string,
    @Query('activityType') activityType?: string,
    @Query('severity') severity?: string,
    @Query('status') status?: string,
    @Query('warehouseId') warehouseId?: string,
    @Query('vendorId') vendorId?: string,
    @Query('productSearch') productSearch?: string,
    @Query('performedBy') performedBy?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('search') search?: string,
    @Query('sortDir') sortDir?: string,
    @Query('page') pageStr?: string,
    @Query('limit') limitStr?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'dashboard:read', headerTenantId);
    const data = companyAdminDataService.getGlobalLogs(tenantId, {
      module: mod,
      category,
      activityType,
      severity,
      status,
      warehouseId,
      vendorId,
      productSearch,
      performedBy,
      from,
      to,
      search,
      sortDir: sortDir === 'asc' ? 'asc' : 'desc',
      page: pageStr ? Number(pageStr) : 1,
      limit: limitStr ? Number(limitStr) : 25,
    });
    return { success: true, data };
  }

  // ==================== 2. VENDOR MANAGEMENT ====================

  @Get('vendors')
  listVendors(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('sort') sort = 'newest',
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Query('includeMeta') includeMeta?: string
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:read', headerTenantId);
    const includeSensitiveSearch =
      admin.role === 'COMPANY_OWNER' ||
      admin.permissions.includes('*') ||
      admin.permissions.includes('vendors:manage') ||
      admin.permissions.includes('vendors:read');

    const rawTenantVendors = Array.from(vendorRecords.values()).filter(
      (v) => (v.tenantId || DEFAULT_TENANT_ID) === tenantId
    );
    const dedupedPairsMap = new Map<string, { raw: any; normalized: any }>();
    for (const raw of rawTenantVendors) {
      const normalized = companyAdminDataService.normalizeVendor(raw);
      const key = String(normalized.id || raw.id);
      if (!dedupedPairsMap.has(key)) {
        dedupedPairsMap.set(key, { raw, normalized });
      }
    }
    const pairs = Array.from(dedupedPairsMap.values());

    const tabCounts = {
      ALL: pairs.length,
      DRAFT: pairs.filter(({ normalized: v }) => v.approvalStatus === 'DRAFT').length,
      SUBMITTED: pairs.filter(({ normalized: v }) => v.approvalStatus === 'SUBMITTED').length,
      PENDING_VERIFICATION: pairs.filter(({ normalized: v }) =>
        ['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW'].includes(v.approvalStatus)
      ).length,
      RESUBMISSION_REQUIRED: pairs.filter(
        ({ normalized: v }) => v.approvalStatus === 'RESUBMISSION_REQUIRED'
      ).length,
      APPROVED: pairs.filter(
        ({ normalized: v }) => v.approvalStatus === 'APPROVED' || v.approvalStatus === 'ACTIVE'
      ).length,
      REJECTED: pairs.filter(({ normalized: v }) => v.approvalStatus === 'REJECTED').length,
      SUSPENDED: pairs.filter(({ normalized: v }) => v.approvalStatus === 'SUSPENDED').length,
    };

    const summary = {
      totalVendors: tabCounts.ALL,
      draftVendors: tabCounts.DRAFT,
      newApplications: tabCounts.SUBMITTED,
      pendingKyc: pairs.filter(({ normalized: v }) =>
        ['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW', 'RESUBMISSION_REQUIRED'].includes(
          v.approvalStatus
        )
      ).length,
      documentsAwaitingVerification: pairs.reduce(
        (sum, { normalized: v }) => sum + Number(v.kycSummary?.pendingCount || 0),
        0
      ),
      approvedVendors: tabCounts.APPROVED,
      rejectedOrSuspendedVendors: tabCounts.REJECTED + tabCounts.SUSPENDED,
    };

    let filteredPairs = pairs;

    if (status && status !== 'ALL') {
      const upper = status.toUpperCase();
      if (upper === 'ACTIVE' || upper === 'APPROVED') {
        filteredPairs = filteredPairs.filter(
          ({ normalized: v }) => v.approvalStatus === 'APPROVED' || v.approvalStatus === 'ACTIVE'
        );
      } else if (upper === 'NEW_APPLICATIONS' || upper === 'SUBMITTED') {
        filteredPairs = filteredPairs.filter(({ normalized: v }) => v.approvalStatus === 'SUBMITTED');
      } else if (upper === 'PENDING_VERIFICATION' || upper === 'KYC_QUEUE' || upper === 'PENDING_APPROVALS') {
        filteredPairs = filteredPairs.filter(({ normalized: v }) =>
          ['SUBMITTED', 'PENDING_VERIFICATION', 'UNDER_REVIEW'].includes(v.approvalStatus)
        );
      } else if (upper === 'REJECTED_OR_SUSPENDED') {
        filteredPairs = filteredPairs.filter(({ normalized: v }) =>
          ['REJECTED', 'SUSPENDED'].includes(v.approvalStatus)
        );
      } else {
        filteredPairs = filteredPairs.filter(({ normalized: v }) => v.approvalStatus === upper);
      }
    }

    if (search && search.trim()) {
      filteredPairs = filteredPairs.filter(({ raw, normalized }) =>
        companyAdminDataService.matchesVendorSearch(raw, normalized, search, includeSensitiveSearch)
      );
    }

    const toMs = (iso?: string | null) => {
      if (!iso) return 0;
      const t = new Date(iso).getTime();
      return Number.isNaN(t) ? 0 : t;
    };

    const sorted = filteredPairs
      .map(({ normalized }) => normalized)
      .sort((a, b) => {
        if (sort === 'oldest') {
          const aTime = toMs(a.applicationSubmittedAt || a.createdAt);
          const bTime = toMs(b.applicationSubmittedAt || b.createdAt);
          return aTime - bTime;
        }
        if (sort === 'updated') {
          return toMs(b.lastKycUpdatedAt || b.updatedAt) - toMs(a.lastKycUpdatedAt || a.updatedAt);
        }
        // Default: Newest KYC Application First
        const aSubmitted = toMs(a.latestKycSubmittedAt || a.submittedAt);
        const bSubmitted = toMs(b.latestKycSubmittedAt || b.submittedAt);
        if ((aSubmitted > 0) !== (bSubmitted > 0)) {
          return bSubmitted > 0 ? 1 : -1;
        }
        const aPrimary = aSubmitted || toMs(a.lastDocumentUploadedAt || a.updatedAt || a.createdAt);
        const bPrimary = bSubmitted || toMs(b.lastDocumentUploadedAt || b.updatedAt || b.createdAt);
        return bPrimary - aPrimary;
      });

    if (includeMeta === '1' || includeMeta === 'true' || page !== undefined) {
      const pageNum = Math.max(1, Number(page) || 1);
      const limitNum = Math.min(100, Math.max(1, Number(limit) || 10));
      const total = sorted.length;
      const totalPages = Math.max(1, Math.ceil(total / limitNum));
      const safePage = Math.min(pageNum, totalPages);
      const start = (safePage - 1) * limitNum;
      const items = sorted.slice(start, start + limitNum);
      return {
        success: true,
        data: {
          items,
          summary,
          tabCounts,
          meta: {
            total,
            page: safePage,
            limit: limitNum,
            totalPages,
          },
        },
      };
    }

    return { success: true, data: sorted };
  }

  @Get('vendors/:id')
  getVendorDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'vendors:read', headerTenantId);
    const rawVendor = vendorRecords.get(id);
    if (!rawVendor) throw new NotFoundException('Vendor not found.');
    if ((rawVendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error: Vendor belongs to another company.');
    }
    const vendor = companyAdminDataService.normalizeVendor(rawVendor);
    const products = companyAdminDataService
      .getTenantProducts(tenantId)
      .filter((p) => p.vendorId === id);
    const settlements = companyAdminDataService
      .getTenantSettlements(tenantId)
      .filter((s) => s.vendorId === id);
    const orders = companyAdminDataService
      .getTenantOrders(tenantId)
      .filter((o) => o.vendorId === id);

    return {
      success: true,
      data: {
        vendor,
        metrics: {
          totalProducts: products.length,
          liveProducts: products.filter((p) => p.approvalStatus === 'APPROVED' && p.isActive).length,
          pendingProductApprovals: products.filter((p) => p.approvalStatus === 'PENDING_APPROVAL')
            .length,
          totalOrders: orders.length,
          completedOrders: orders.filter(
            (o) => String(o.status || '').toUpperCase() === 'DELIVERED'
          ).length,
          pendingSettlementAmount: settlements
            .filter((s) => s.status !== 'PAID')
            .reduce((sum, s) => sum + Number(s.netAmount || 0), 0),
        },
        products,
        settlements,
      },
    };
  }

  @Patch('vendors/:id/approve')
  async approveVendor(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { notes?: string; commissionRate?: number },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }
    if (vendor.status === 'DRAFT') {
      throw new BadRequestException(
        'Cannot approve a DRAFT vendor. Registration and KYC submission must be completed first.'
      );
    }
    if (!vendor.businessInfo?.businessName || (!vendor.businessInfo?.bankDetails?.accountNumber && !vendor.businessInfo?.gstin)) {
      throw new BadRequestException(
        'Incomplete business or bank settlement information. Request correction before approving.'
      );
    }

    const docs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
    const cancelledRequestIds = new Set(
      (Array.isArray(vendor.kycDocumentRequests) ? vendor.kycDocumentRequests : [])
        .filter(
          (r: any) =>
            Boolean(r?.isCancelled) ||
            ['CANCELLED', 'WITHDRAWN'].includes(String(r?.status || '').toUpperCase())
        )
        .map((r: any) => r.id)
    );
    const hasRejectedDoc = docs.some(
      (d: any) =>
        !(d.requestId && cancelledRequestIds.has(d.requestId)) &&
        String(d.verificationStatus || d.status || '').toUpperCase() === 'REJECTED'
    );
    if (hasRejectedDoc) {
      throw new BadRequestException(
        'Cannot approve vendor while rejected KYC documents remain unreplaced.'
      );
    }
    const preCheck = companyAdminDataService.normalizeVendor(vendor);
    if (vendor.registrationData && (preCheck.kycSummary?.notUploadedCount || 0) > 0) {
      throw new BadRequestException(
        `All ${preCheck.kycSummary.totalApplicable} applicable KYC & bank proof documents must be uploaded before final vendor approval.`
      );
    }
    const pendingMandatoryAdditional = (preCheck.additionalDocumentRequests || []).find(
      (r: any) =>
        !r.isCancelled &&
        !['CANCELLED', 'WITHDRAWN'].includes(String(r.status || '').toUpperCase()) &&
        r.isMandatory !== false &&
        r.status !== 'VERIFIED'
    );
    if (pendingMandatoryAdditional) {
      throw new BadRequestException(
        `Mandatory additional KYC document "${pendingMandatoryAdditional.documentName}" must be uploaded and verified before vendor approval.`
      );
    }

    vendor.status = 'APPROVED';
    vendor.approvedBy = admin.email;
    vendor.approvedAt = new Date().toISOString();
    if (typeof body?.commissionRate === 'number') {
      vendor.commissionRate = body.commissionRate;
    }
    if (Array.isArray(vendor.kycDocuments)) {
      const nowIso = new Date().toISOString();
      vendor.kycDocuments = vendor.kycDocuments.map((d: any) => {
        if (d.requestId && cancelledRequestIds.has(d.requestId)) {
          return d;
        }
        return {
          ...d,
          verificationStatus: 'VERIFIED',
          status: 'VERIFIED',
          reviewedAt: d.reviewedAt || nowIso,
          reviewedBy: d.reviewedBy || admin.email,
        };
      });
    }
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    vendorNotifications.unshift({
      id: `vnotif-${Date.now()}`,
      vendorId: vendor.id,
      title: 'Vendor Application Approved',
      message: body?.notes || 'Your KYC and business profile have been verified and approved.',
      type: 'SYSTEM',
      read: false,
      createdAt: new Date().toISOString(),
    } as any);

    void vendorNotificationService.notify(
      vendor.id,
      'APPLICATION_APPROVED',
      'Your Buildora 60 Vendor Account is Approved',
      `Congratulations ${normalized.businessName}! Your vendor account is now active.`,
      '/overview',
      { email: normalized.email, phone: normalized.phone }
    );

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_APPROVED',
      module: 'Vendors',
      entityType: 'Vendor',
      entityId: vendor.id,
      details: `Approved vendor ${normalized.businessName} (${normalized.gstin || 'No GSTIN'}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: 'Vendor Application Approved',
      message: body?.notes || `Congratulations ${normalized.businessName}! Your account is approved.`,
      severity: 'SUCCESS',
      actionUrl: '/business-profile',
      metadata: { vendorId: vendor.id, status: 'APPROVED' },
      email: normalized.email,
      phone: normalized.phone,
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.application.approved',
      { vendor: normalized, notes: body?.notes },
      tenantId
    );

    return { success: true, data: normalized, message: 'Vendor approved and activated.' };
  }

  @Patch('vendors/:id/reject')
  async rejectVendor(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }
    if (!body?.reason?.trim()) {
      throw new BadRequestException('Rejection reason is required.');
    }

    vendor.status = 'REJECTED';
    vendor.rejectionReason = body.reason.trim();
    vendor.rejectedBy = admin.email;
    vendor.rejectedAt = new Date().toISOString();
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    for (const vp of vendorProducts) {
      if (vp.vendorId === id) {
        vp.isActive = false;
        companyAdminDataService.syncCustomerPortalProduct(vp);
      }
    }

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_REJECTED',
      module: 'Vendors',
      entityType: 'Vendor',
      entityId: vendor.id,
      details: `Rejected vendor ${normalized.businessName}: ${body.reason.trim()}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: 'Vendor Application Rejected',
      message: body.reason.trim(),
      severity: 'WARNING',
      actionUrl: '/application-status',
      metadata: { vendorId: vendor.id, status: 'REJECTED', reason: body.reason.trim() },
      email: normalized.email,
      phone: normalized.phone,
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.application.rejected',
      { vendor: normalized, reason: body.reason.trim() },
      tenantId
    );

    return { success: true, data: normalized, message: 'Vendor application rejected.' };
  }

  @Patch('vendors/:id/request-correction')
  async requestVendorCorrection(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string; docId?: string; docType?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }
    if (!body?.reason?.trim()) {
      throw new BadRequestException('Correction notes are required.');
    }

    const cleanReason = body.reason.trim();
    const nowIso = new Date().toISOString();
    const docs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
    const targetDoc =
      (body.docId && docs.find((d) => d.id === body.docId)) ||
      (body.docType && docs.find((d) => d.type === body.docType)) ||
      null;

    if (targetDoc) {
      targetDoc.verificationStatus = 'REJECTED';
      targetDoc.status = 'REJECTED';
      targetDoc.rejectionReason = cleanReason;
      targetDoc.reviewedAt = nowIso;
      targetDoc.reviewedBy = admin.email;
      if (!Array.isArray(targetDoc.auditHistory)) targetDoc.auditHistory = [];
      targetDoc.auditHistory.unshift({
        action: 'CORRECTION_REQUESTED',
        actor: admin.email,
        timestamp: nowIso,
        notes: cleanReason,
      });
    }

    vendor.status = 'RESUBMISSION_REQUIRED';
    vendor.resubmissionReason = targetDoc
      ? `${targetDoc.title || targetDoc.type}: ${cleanReason}`
      : cleanReason;
    vendor.updatedAt = nowIso;
    await vendorPersistenceService.saveVendorRecord(vendor);

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    vendorNotifications.unshift({
      id: `vnotif-${Date.now()}`,
      vendorId: vendor.id,
      title: 'Document / Profile Correction Requested',
      message: body.reason.trim(),
      type: 'SYSTEM',
      read: false,
      createdAt: new Date().toISOString(),
    } as any);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_CORRECTION_REQUESTED',
      module: 'Vendors',
      entityType: 'Vendor',
      entityId: vendor.id,
      details: `Requested corrections for ${normalized.businessName}: ${body.reason.trim()}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: 'Action Required: Profile/KYC Corrections Needed',
      message: body.reason.trim(),
      severity: 'WARNING',
      actionUrl: '/application-status',
      metadata: { vendorId: vendor.id, status: 'RESUBMISSION_REQUIRED', reason: body.reason.trim() },
      email: normalized.email,
      phone: normalized.phone,
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.application.rejected',
      { vendor: normalized, reason: body.reason.trim(), action: 'CORRECTION_REQUESTED' },
      tenantId
    );

    return { success: true, data: normalized, message: 'Correction request sent to vendor.' };
  }

  @Patch('vendors/:id/suspend')
  async suspendVendor(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }

    vendor.status = 'SUSPENDED';
    vendor.suspendedReason = body?.reason || 'Suspended by Company Admin';
    vendor.suspendedAt = new Date().toISOString();
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    for (const vp of vendorProducts) {
      if (vp.vendorId === id) {
        vp.isActive = false;
        companyAdminDataService.syncCustomerPortalProduct(vp);
        await platformPersistenceService.upsert(PlatformProductModel, vp);
        realtimeBus.emitPublic('product.suspended', { productId: vp.id, vendorId: id }, tenantId);
      }
    }

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_SUSPENDED',
      module: 'Vendors',
      entityType: 'Vendor',
      entityId: vendor.id,
      details: `Suspended vendor ${normalized.businessName}. Products hidden from storefront.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: 'Vendor Account Suspended',
      message: vendor.suspendedReason,
      severity: 'CRITICAL',
      actionUrl: '/account-restricted',
      metadata: { vendorId: vendor.id, status: 'SUSPENDED' },
      email: normalized.email,
      phone: normalized.phone,
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.application.rejected',
      { vendor: normalized, reason: vendor.suspendedReason, action: 'SUSPENDED' },
      tenantId
    );

    return { success: true, data: normalized };
  }

  @Patch('vendors/:id/activate')
  async activateVendor(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }

    vendor.status = 'APPROVED';
    vendor.updatedAt = new Date().toISOString();
    await vendorPersistenceService.saveVendorRecord(vendor);

    for (const vp of vendorProducts) {
      if (vp.vendorId === id && vp.approvalStatus === 'APPROVED' && !(vp as any).isSuspended) {
        vp.isActive = true;
        companyAdminDataService.syncCustomerPortalProduct(vp);
        await platformPersistenceService.upsert(PlatformProductModel, vp);
        realtimeBus.emitPublic('product.updated', { product: vp }, tenantId);
      }
    }

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_ACTIVATED',
      module: 'Vendors',
      entityType: 'Vendor',
      entityId: vendor.id,
      details: `Re-activated vendor ${normalized.businessName}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: 'Vendor Account Re-activated',
      message: `${normalized.businessName} has been re-activated. Approved catalog items are live.`,
      severity: 'SUCCESS',
      actionUrl: '/dashboard',
      metadata: { vendorId: vendor.id, status: 'APPROVED' },
      email: normalized.email,
      phone: normalized.phone,
    });
    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.application.approved',
      { vendor: normalized, action: 'ACTIVATED' },
      tenantId
    );

    return { success: true, data: normalized };
  }

  private findVendorDocumentById(vendor: any, docId: string): any | null {
    const candidateArrays = [
      vendor?.kycDocuments,
      vendor?.registrationData?.documents,
      vendor?.businessInfo?.documents,
      vendor?.documents,
    ];
    for (const docs of candidateArrays) {
      if (!Array.isArray(docs)) continue;
      for (const d of docs) {
        if (!d) continue;
        if (d.id === docId) return d;
        if (Array.isArray(d.previousVersions)) {
          const prev = d.previousVersions.find((pv: any) => pv && pv.id === docId);
          if (prev) return { ...prev, type: d.type, title: `${d.title || d.type} (Previous Version)` };
        }
      }
    }
    return null;
  }

  private async streamAuthorizedVendorDocument(
    vendor: any,
    doc: any,
    res: Response,
    options: { download?: boolean; actorId: string; actorName: string; actorRole: string; tenantId: string; ip?: string }
  ) {
    const resolved = await storageService.resolveDocumentFileAsync(doc);
    const safeName = resolved.originalFileName.replace(/["\\\r\n]/g, '_');
    const encodedName = encodeURIComponent(safeName);
    const disposition = options.download ? 'attachment' : 'inline';

    res.setHeader('Content-Type', resolved.mimeType);
    res.setHeader('Content-Disposition', `${disposition}; filename="${safeName}"; filename*=UTF-8''${encodedName}`);
    res.setHeader('Content-Length', String(resolved.fileSize));
    res.setHeader('Cache-Control', 'no-store, private');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Access-Control-Expose-Headers', 'Content-Disposition, Content-Type');

    companyAdminDataService.recordAuditLog({
      tenantId: options.tenantId,
      actorId: options.actorId,
      actorName: options.actorName,
      actorRole: options.actorRole,
      action: options.download ? 'VENDOR_DOCUMENT_DOWNLOADED' : 'VENDOR_DOCUMENT_OPENED',
      module: 'Vendors',
      entityType: 'VendorDocument',
      entityId: doc.id,
      details: `${options.download ? 'Downloaded' : 'Opened for inspection'} ${doc.type} (${safeName}) for vendor ${vendor.id}.`,
      ipAddress: options.ip || '127.0.0.1',
    });

    if (resolved.buffer) {
      return res.send(resolved.buffer);
    }
    return res.sendFile(resolved.filePath);
  }

  @Get('vendors/:id/documents/:docId/access-url')
  async getVendorDocumentAccessUrl(
    @Param('id') id: string,
    @Param('docId') docId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:read', headerTenantId);
    const vendor = (vendorRecords.get(id) || (await vendorPersistenceService.loadVendorById(id, vendorRecords))) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error: Cannot access another company’s vendor documents.');
    }

    const doc = this.findVendorDocumentById(vendor, docId);
    if (!doc) throw new NotFoundException('KYC document not found for this vendor.');

    const resolved = await storageService.resolveDocumentFileAsync(doc);
    const inlineSigned = companyAdminSecurityService.signDocumentAccessToken(
      {
        scope: 'ADMIN',
        vendorId: vendor.id,
        docId: doc.id,
        tenantId,
        actorId: admin.sub,
        disposition: 'inline',
      },
      300
    );
    const downloadSigned = companyAdminSecurityService.signDocumentAccessToken(
      {
        scope: 'ADMIN',
        vendorId: vendor.id,
        docId: doc.id,
        tenantId,
        actorId: admin.sub,
        disposition: 'attachment',
      },
      300
    );

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VENDOR_DOCUMENT_OPENED',
      module: 'Vendors',
      entityType: 'VendorDocument',
      entityId: doc.id,
      details: `Issued short-lived KYC inspection URL for ${doc.type} (${doc.fileName}) of vendor ${vendor.id}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return {
      success: true,
      data: {
        docId: doc.id,
        vendorId: vendor.id,
        fileName: doc.fileName,
        mimeType: resolved.mimeType,
        fileSize: resolved.fileSize,
        expiresAt: inlineSigned.expiresAt,
        inlineStreamPath: `/company-admin/documents/stream?token=${encodeURIComponent(inlineSigned.token)}`,
        downloadStreamPath: `/company-admin/documents/stream?token=${encodeURIComponent(downloadSigned.token)}&download=true`,
      },
    };
  }

  @Get('vendors/:id/documents/:docId/file')
  async serveVendorDocumentFile(
    @Param('id') id: string,
    @Param('docId') docId: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('download') download?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:read', headerTenantId);
    const vendor = (vendorRecords.get(id) || (await vendorPersistenceService.loadVendorById(id, vendorRecords))) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error: Cannot access another company’s vendor documents.');
    }

    const doc = this.findVendorDocumentById(vendor, docId);
    if (!doc) throw new NotFoundException('KYC document not found for this vendor.');

    return this.streamAuthorizedVendorDocument(vendor, doc, res, {
      download: download === 'true' || download === '1',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      tenantId,
      ip: req?.ip,
    });
  }

  @Get('documents/stream')
  async streamSignedVendorDocument(
    @Res() res: Response,
    @Query('token') token?: string,
    @Query('download') download?: string,
    @Req() req?: any
  ) {
    const verified = companyAdminSecurityService.verifyDocumentAccessToken(token);
    if (verified.scope !== 'ADMIN') {
      throw new ForbiddenException('Access denied: Invalid scope for admin document stream.');
    }
    const vendor = (vendorRecords.get(verified.vendorId) ||
      (await vendorPersistenceService.loadVendorById(verified.vendorId, vendorRecords))) as any;
    if (!vendor) throw new NotFoundException('Vendor record no longer exists.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== verified.tenantId) {
      throw new ForbiddenException('Tenant isolation violation.');
    }
    const doc = this.findVendorDocumentById(vendor, verified.docId);
    if (!doc) throw new NotFoundException('Document record not found.');

    return this.streamAuthorizedVendorDocument(vendor, doc, res, {
      download: download === 'true' || verified.disposition === 'attachment',
      actorId: verified.actorId,
      actorName: verified.actorId,
      actorRole: 'COMPANY_ADMIN',
      tenantId: verified.tenantId,
      ip: req?.ip,
    });
  }

  @Patch('vendors/:id/documents/:docId/verify')
  async verifyVendorDocument(
    @Param('id') id: string,
    @Param('docId') docId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      status?: 'VERIFIED' | 'REJECTED' | 'UNDER_REVIEW';
      notes?: string;
      reason?: string;
      additionalInstructions?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }

    const docs = vendor.kycDocuments || vendor.documents || [];
    const doc = docs.find((d: any) => d.id === docId);
    if (!doc) throw new NotFoundException('Document not found.');

    const rawStatus = String(body?.status || 'VERIFIED').toUpperCase();
    const targetStatus: 'VERIFIED' | 'REJECTED' | 'UNDER_REVIEW' =
      rawStatus === 'REJECTED'
        ? 'REJECTED'
        : rawStatus === 'UNDER_REVIEW'
          ? 'UNDER_REVIEW'
          : 'VERIFIED';

    const currentDocStatus = String(doc.verificationStatus || doc.status || 'PENDING').toUpperCase();
    const isCurrentlyVerified = currentDocStatus === 'VERIFIED' || currentDocStatus === 'APPROVED';
    const hasAdminOverride = Boolean((body as any)?.adminOverride);
    const canOverride = ['SUPER_ADMIN', 'COMPANY_OWNER', 'ADMIN'].includes(String(admin.role || '').toUpperCase());

    if (isCurrentlyVerified && targetStatus !== 'VERIFIED') {
      if (!hasAdminOverride || !canOverride) {
        throw new BadRequestException(
          'Verified documents cannot be rejected or moved back to review without an authorized administrative override.'
        );
      }
    }

    const cleanReason = String(body?.reason || body?.notes || '').trim();
    const cleanInstructions = String(body?.additionalInstructions || '').trim() || undefined;
    if (targetStatus === 'REJECTED' && !cleanReason) {
      throw new BadRequestException('A rejection reason is required when rejecting a KYC document.');
    }

    const nowIso = new Date().toISOString();
    doc.verificationStatus = targetStatus;
    doc.status = targetStatus;
    doc.reviewedAt = nowIso;
    doc.reviewedBy = admin.email;
    doc.rejectionReason = targetStatus === 'REJECTED' ? cleanReason : undefined;
    doc.additionalInstructions = targetStatus === 'REJECTED' ? cleanInstructions : undefined;
    if (targetStatus === 'REJECTED') {
      doc.rejectedAt = nowIso;
      doc.rejectedBy = admin.email;
    }

    if (!Array.isArray(doc.auditHistory)) doc.auditHistory = [];
    doc.auditHistory.unshift({
      id: `hist-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      version: doc.version || 1,
      action:
        targetStatus === 'REJECTED'
          ? 'DOCUMENT_REJECTED'
          : targetStatus === 'UNDER_REVIEW'
            ? 'DOCUMENT_UNDER_REVIEW'
            : 'DOCUMENT_VERIFIED',
      actor: admin.email,
      actorId: admin.sub,
      timestamp: nowIso,
      status: targetStatus,
      fileName: doc.fileName,
      notes:
        targetStatus === 'REJECTED'
          ? cleanReason
          : targetStatus === 'UNDER_REVIEW'
            ? cleanReason || 'Marked Under Review by Company Admin'
            : 'Verified by Company Admin',
      ...(targetStatus === 'REJECTED' && cleanInstructions ? { instructions: cleanInstructions } : {}),
    });

    // Keep linked Additional Document Request synchronized if applicable
    if (doc.requestId && Array.isArray(vendor.kycDocumentRequests)) {
      const linkedReq = vendor.kycDocumentRequests.find((r: any) => r.id === doc.requestId);
      if (linkedReq) {
        linkedReq.status = targetStatus;
        linkedReq.reviewedAt = nowIso;
        linkedReq.reviewedBy = admin.email;
        linkedReq.rejectionReason = targetStatus === 'REJECTED' ? cleanReason : undefined;
        linkedReq.additionalInstructions = targetStatus === 'REJECTED' ? cleanInstructions : undefined;
        linkedReq.updatedAt = nowIso;
      }
    }

    if (targetStatus === 'REJECTED' && vendor.status !== 'REJECTED') {
      vendor.resubmissionReason = `KYC document "${doc.title || doc.type}" rejected: ${cleanReason}`;
    } else if (targetStatus === 'VERIFIED') {
      const stillRejected = docs.some(
        (d: any) => String(d.verificationStatus || d.status || '').toUpperCase() === 'REJECTED'
      );
      if (!stillRejected) {
        vendor.resubmissionReason = undefined;
      }
    }

    vendor.updatedAt = nowIso;
    if (!Array.isArray(vendor.auditLogs)) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      action:
        targetStatus === 'REJECTED'
          ? 'KYC_DOCUMENT_REJECTED'
          : targetStatus === 'UNDER_REVIEW'
            ? 'KYC_DOCUMENT_UNDER_REVIEW'
            : 'KYC_DOCUMENT_VERIFIED',
      performedBy: admin.email,
      performedAt: nowIso,
      details: `${targetStatus === 'REJECTED' ? 'Rejected' : targetStatus === 'UNDER_REVIEW' ? 'Marked under review' : 'Verified'} ${doc.title || doc.type} v${doc.version || 1} (${doc.fileName})${targetStatus === 'REJECTED' ? ` — Reason: ${cleanReason}${cleanInstructions ? ` (Instructions: ${cleanInstructions})` : ''}` : ''}.`,
    });

    await vendorPersistenceService.saveVendorRecord(vendor);

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action:
        targetStatus === 'REJECTED'
          ? 'VENDOR_DOCUMENT_REJECTED'
          : targetStatus === 'UNDER_REVIEW'
            ? 'VENDOR_DOCUMENT_UNDER_REVIEW'
            : 'VENDOR_DOCUMENT_VERIFIED',
      module: 'Vendors',
      entityType: 'VendorDocument',
      entityId: docId,
      details: `${targetStatus === 'REJECTED' ? 'Rejected' : targetStatus === 'UNDER_REVIEW' ? 'Marked under review' : 'Verified'} ${doc.title || doc.type} v${doc.version || 1} (${doc.fileName}) for ${normalized.businessName} (Vendor ID: ${vendor.id})${targetStatus === 'REJECTED' ? ` — Reason: ${cleanReason}` : ''}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (targetStatus === 'REJECTED') {
      const rejectMsg = `Your uploaded file "${doc.fileName}" was rejected: ${cleanReason}.${cleanInstructions ? ` Instructions: ${cleanInstructions}` : ''} Please upload a corrected replacement document.`;
      vendorNotifications.unshift({
        id: `vnotif-${Date.now()}`,
        vendorId: vendor.id,
        title: `KYC Document Rejected: ${doc.title || doc.type}`,
        message: rejectMsg,
        type: 'SYSTEM',
        read: false,
        createdAt: nowIso,
      } as any);

      void vendorNotificationService.notify(
        vendor.id,
        'DOCUMENTS_REQUESTED',
        `KYC Document Rejected: ${doc.title || doc.type}`,
        rejectMsg,
        '/profile',
        { email: normalized.email, phone: normalized.phone }
      );

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'VENDOR_ONBOARDING',
        title: `KYC Document Rejected: ${doc.title || doc.type}`,
        message: rejectMsg,
        severity: 'WARNING',
        actionUrl: '/business-profile',
        metadata: {
          vendorId: vendor.id,
          docId,
          type: doc.type,
          rejectionReason: cleanReason,
          additionalInstructions: cleanInstructions,
        },
        email: normalized.email,
        phone: normalized.phone,
      });
    } else if (targetStatus === 'VERIFIED') {
      const verifyMsg = `Your KYC document "${doc.title || doc.type}" (v${doc.version || 1}) has been verified by Company Admin.`;
      vendorNotifications.unshift({
        id: `vnotif-${Date.now()}`,
        vendorId: vendor.id,
        title: `KYC Document Verified: ${doc.title || doc.type}`,
        message: verifyMsg,
        type: 'SYSTEM',
        read: false,
        createdAt: nowIso,
      } as any);

      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'VENDOR_ONBOARDING',
        title: `KYC Document Verified: ${doc.title || doc.type}`,
        message: verifyMsg,
        severity: 'SUCCESS',
        actionUrl: '/business-profile',
        metadata: { vendorId: vendor.id, docId, type: doc.type, status: 'VERIFIED' },
        email: normalized.email,
        phone: normalized.phone,
      });
    }

    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.document.reviewed',
      {
        vendorId: vendor.id,
        docId,
        requestId: doc.requestId,
        status: targetStatus,
        rejectionReason: doc.rejectionReason,
        additionalInstructions: doc.additionalInstructions,
      },
      tenantId
    );

    return { success: true, data: normalized };
  }

  @Post('vendors/:id/kyc-requests')
  async createAdditionalKycRequest(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      documentName?: string;
      description?: string;
      reasonForRequest?: string;
      documentNumberRequired?: boolean;
      isMandatory?: boolean;
      instructions?: string;
      dueDate?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }

    const docName = String(body?.documentName || '').trim();
    if (docName.length < 2) {
      throw new BadRequestException('Document Name (minimum 2 characters) is required.');
    }

    const nowIso = new Date().toISOString();
    const requestId = `kycreq-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    const newReq = {
      id: requestId,
      vendorId: vendor.id,
      tenantId,
      documentName: docName,
      description: String(body?.description || '').trim() || undefined,
      reasonForRequest: String(body?.reasonForRequest || '').trim() || undefined,
      documentNumberRequired: Boolean(body?.documentNumberRequired),
      isMandatory: body?.isMandatory !== false,
      instructions: String(body?.instructions || '').trim() || undefined,
      dueDate: String(body?.dueDate || '').trim() || undefined,
      status: 'NOT_UPLOADED',
      displayStatus: 'NOT_UPLOADED',
      requestedBy: admin.email || admin.sub,
      requestedByName: admin.name || admin.email || 'Company Admin',
      requestedAt: nowIso,
      updatedAt: nowIso,
    };

    if (!Array.isArray(vendor.kycDocumentRequests)) vendor.kycDocumentRequests = [];
    vendor.kycDocumentRequests.unshift(newReq);
    vendor.updatedAt = nowIso;

    if (!Array.isArray(vendor.auditLogs)) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      action: 'KYC_ADDITIONAL_DOCUMENT_REQUESTED',
      performedBy: admin.email || admin.sub,
      performedAt: nowIso,
      details: `Requested ${newReq.isMandatory ? 'mandatory' : 'optional'} additional KYC document "${docName}"${newReq.dueDate ? ` (Due: ${newReq.dueDate})` : ''}.`,
    });

    await vendorPersistenceService.saveVendorRecord(vendor);
    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'KYC_ADDITIONAL_DOCUMENT_REQUESTED',
      module: 'Vendors',
      entityType: 'VendorKycRequest',
      entityId: requestId,
      details: `Requested ${newReq.isMandatory ? 'mandatory' : 'optional'} document "${docName}" from ${normalized.businessName} (Vendor ID: ${vendor.id}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    const notifMsg = `Company Admin requested ${newReq.isMandatory ? 'a mandatory' : 'an optional'} document: "${docName}".${newReq.instructions ? ` Instructions: ${newReq.instructions}` : ''}`;
    vendorNotifications.unshift({
      id: `vnotif-${Date.now()}`,
      vendorId: vendor.id,
      title: `Additional Document Requested: ${docName}`,
      message: notifMsg,
      type: 'SYSTEM',
      read: false,
      createdAt: nowIso,
    } as any);

    void vendorNotificationService.notify(
      vendor.id,
      'DOCUMENTS_REQUESTED',
      `Additional Document Requested: ${docName}`,
      notifMsg,
      '/profile',
      { email: normalized.email, phone: normalized.phone }
    );

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: `Additional Document Requested: ${docName}`,
      message: notifMsg,
      severity: 'WARNING',
      actionUrl: '/business-profile',
      metadata: {
        vendorId: vendor.id,
        requestId,
        documentName: docName,
        isMandatory: newReq.isMandatory,
        dueDate: newReq.dueDate,
      },
      email: normalized.email,
      phone: normalized.phone,
    });

    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.kyc.request_created',
      { vendorId: vendor.id, request: newReq, vendor: normalized },
      tenantId
    );

    return { success: true, data: normalized, request: newReq };
  }

  @Delete('vendors/:id/kyc-requests/:requestId')
  async removeAdditionalKycRequest(
    @Param('id') id: string,
    @Param('requestId') requestId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    return this.cancelAdditionalKycRequest(id, requestId, authHeader, headerTenantId, body?.reason, req);
  }

  @Patch('vendors/:id/kyc-requests/:requestId/cancel')
  async cancelAdditionalKycRequestEndpoint(
    @Param('id') id: string,
    @Param('requestId') requestId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    return this.cancelAdditionalKycRequest(id, requestId, authHeader, headerTenantId, body?.reason, req);
  }

  private async cancelAdditionalKycRequest(
    id: string,
    requestId: string,
    authHeader?: string,
    headerTenantId?: string,
    reason?: string,
    req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }

    const requests: any[] = Array.isArray(vendor.kycDocumentRequests)
      ? vendor.kycDocumentRequests
      : [];
    const targetReq = requests.find((r: any) => r.id === requestId);
    if (!targetReq) {
      throw new NotFoundException('Additional document request not found.');
    }

    if (
      Boolean(targetReq.isCancelled) ||
      ['CANCELLED', 'WITHDRAWN'].includes(String(targetReq.status || '').toUpperCase())
    ) {
      throw new BadRequestException('This additional document request has already been cancelled.');
    }

    const nowIso = new Date().toISOString();
    const cancelReason =
      String(reason || '').trim() || 'Removed by Company Admin as no longer required.';
    const prevStatus = String(targetReq.status || 'NOT_UPLOADED');

    // Safely withdraw/cancel without deleting the request record or any uploaded documents/versions
    targetReq.status = 'CANCELLED';
    targetReq.displayStatus = 'CANCELLED';
    targetReq.isCancelled = true;
    targetReq.cancelledAt = nowIso;
    targetReq.cancelledBy = admin.email || admin.sub;
    targetReq.cancelledByName = admin.name || admin.email || 'Company Admin';
    targetReq.cancellationReason = cancelReason;
    targetReq.updatedAt = nowIso;

    // Preserve linked uploaded document and versions; record audit note on document auditHistory if uploaded
    const docs: any[] = Array.isArray(vendor.kycDocuments) ? vendor.kycDocuments : [];
    const linkedDoc = docs.find(
      (d: any) =>
        (targetReq.latestDocumentId && d.id === targetReq.latestDocumentId) ||
        (d.requestId && d.requestId === targetReq.id)
    );
    if (linkedDoc) {
      linkedDoc.auditHistory = Array.isArray(linkedDoc.auditHistory) ? linkedDoc.auditHistory : [];
      linkedDoc.auditHistory.unshift({
        id: `hist-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
        version: linkedDoc.version || 1,
        action: 'ADDITIONAL_REQUEST_CANCELLED',
        actor: admin.email || admin.sub,
        actorId: admin.sub,
        timestamp: nowIso,
        status: 'CANCELLED',
        fileName: linkedDoc.fileName,
        notes: `Additional document request cancelled (${cancelReason}). Uploaded file & history preserved.`,
      });
    }

    vendor.updatedAt = nowIso;
    if (!Array.isArray(vendor.auditLogs)) vendor.auditLogs = [];
    vendor.auditLogs.unshift({
      id: `audit-${Date.now()}-${Math.floor(Math.random() * 1000)}`,
      action: 'KYC_ADDITIONAL_DOCUMENT_CANCELLED',
      performedBy: admin.email || admin.sub,
      performedAt: nowIso,
      details: `Cancelled additional document request "${targetReq.documentName}" (ID: ${requestId}). Original reason preserved: ${targetReq.reasonForRequest || targetReq.description || 'N/A'}.${linkedDoc ? ` Preserved uploaded document ${linkedDoc.fileName} (v${linkedDoc.version || 1}).` : ''}`,
    });

    await vendorPersistenceService.saveVendorRecord(vendor);
    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'KYC_ADDITIONAL_DOCUMENT_CANCELLED',
      module: 'Vendors',
      entityType: 'VendorKycRequest',
      entityId: requestId,
      referenceId: requestId,
      details: `Cancelled additional KYC document request "${targetReq.documentName}" for ${normalized.businessName} (Vendor ID: ${vendor.id}).`,
      status: 'SUCCESS',
      severity: 'WARNING',
      previousValues: {
        status: prevStatus,
        documentName: targetReq.documentName,
        isMandatory: targetReq.isMandatory !== false,
        reasonForRequest: targetReq.reasonForRequest || null,
      },
      updatedValues: {
        status: 'CANCELLED',
        isCancelled: true,
        cancelledBy: targetReq.cancelledBy,
        cancelledAt: nowIso,
        uploadedDocumentPreserved: Boolean(linkedDoc),
      },
      ipAddress: req?.ip || '127.0.0.1',
    });

    vendorNotifications.unshift({
      id: `vnotif-${Date.now()}`,
      vendorId: vendor.id,
      title: `Document Request Removed: ${targetReq.documentName}`,
      message: `Company Admin has removed the additional document request for "${targetReq.documentName}". It is no longer required.`,
      type: 'SYSTEM',
      read: false,
      createdAt: nowIso,
    } as any);

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: vendor.id,
      type: 'VENDOR_ONBOARDING',
      title: `Document Request Removed: ${targetReq.documentName}`,
      message: `Company Admin removed the additional document request for "${targetReq.documentName}". You do not need to upload this document.`,
      severity: 'SUCCESS',
      actionUrl: '/business-profile',
      metadata: {
        vendorId: vendor.id,
        requestId,
        documentName: targetReq.documentName,
        status: 'CANCELLED',
      },
    });

    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.kyc.request_created',
      { vendorId: vendor.id, cancelledRequestId: requestId, vendor: normalized },
      tenantId
    );

    return {
      success: true,
      message: 'Additional document request removed successfully.',
      data: normalized,
      cancelledRequest: targetReq,
    };
  }

  @Get('vendors/:id/kyc-history')
  getVendorKycHistory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'vendors:read', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }
    const normalized = companyAdminDataService.normalizeVendor(vendor);
    return {
      success: true,
      data: {
        vendorId: vendor.id,
        kycSummary: normalized.kycSummary,
        documents: normalized.documents,
        additionalDocumentRequests: normalized.additionalDocumentRequests,
      },
    };
  }

  @Patch('vendors/:id/bank/verify')
  async verifyVendorBankAccount(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status?: 'VERIFIED' | 'REJECTED'; notes?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'vendors:manage', headerTenantId);
    const vendor = vendorRecords.get(id) as any;
    if (!vendor) throw new NotFoundException('Vendor not found.');
    if ((vendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new ForbiddenException('Tenant isolation error.');
    }
    if (!vendor.businessInfo?.bankDetails) {
      throw new BadRequestException('Vendor has not submitted settlement bank account details yet.');
    }

    const targetStatus = body?.status === 'REJECTED' ? 'REJECTED' : 'VERIFIED';
    const cleanReason = String(body?.notes || '').trim();
    if (targetStatus === 'REJECTED' && !cleanReason) {
      throw new BadRequestException('A rejection reason is required when rejecting bank account verification.');
    }

    const nowIso = new Date().toISOString();
    vendor.businessInfo.bankDetails = {
      ...vendor.businessInfo.bankDetails,
      isVerified: targetStatus === 'VERIFIED',
      verificationStatus: targetStatus,
      reviewedAt: nowIso,
      reviewedBy: admin.email,
      rejectionReason: targetStatus === 'REJECTED' ? cleanReason : undefined,
    };
    if (vendor.registrationData?.bankDetails) {
      vendor.registrationData.bankDetails = {
        ...vendor.registrationData.bankDetails,
        isVerified: targetStatus === 'VERIFIED',
        verificationStatus: targetStatus,
        reviewedAt: nowIso,
        reviewedBy: admin.email,
        rejectionReason: targetStatus === 'REJECTED' ? cleanReason : undefined,
      };
    }

    vendor.updatedAt = nowIso;
    await vendorPersistenceService.saveVendorRecord(vendor);

    const normalized = companyAdminDataService.normalizeVendor(vendor);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: targetStatus === 'REJECTED' ? 'VENDOR_BANK_REJECTED' : 'VENDOR_BANK_VERIFIED',
      module: 'Vendors',
      entityType: 'VendorBank',
      entityId: vendor.id,
      details: `${targetStatus === 'REJECTED' ? 'Rejected' : 'Verified'} settlement bank account for ${normalized.businessName}${targetStatus === 'REJECTED' ? ` — Reason: ${cleanReason}` : ''}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (targetStatus === 'REJECTED') {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: vendor.id,
        type: 'VENDOR_ONBOARDING',
        title: 'Settlement Bank Verification Rejected',
        message: `Your bank settlement verification was rejected: ${cleanReason}. Please update your bank details or upload a clearer passbook/cancelled cheque.`,
        severity: 'WARNING',
        actionUrl: '/business-profile',
        metadata: { vendorId: vendor.id, rejectionReason: cleanReason },
        email: normalized.email,
        phone: normalized.phone,
      });
    }

    realtimeBus.emitVendorAndAdmin(
      vendor.id,
      'vendor.document.reviewed',
      { vendorId: vendor.id, bankVerificationStatus: targetStatus, rejectionReason: cleanReason || undefined },
      tenantId
    );

    return { success: true, data: normalized };
  }

  // ==================== 3. PRODUCT & CATALOG MANAGEMENT ====================

  private isProductPendingApproval(p: any): boolean {
    if (!p || p.isSuspended) return false;
    return (
      p.approvalStatus === 'PENDING_APPROVAL' ||
      p.revisionStatus === 'PENDING_APPROVAL' ||
      Boolean(p.hasPendingChanges) ||
      Boolean(p.hasPendingRevision)
    );
  }

  private isProductApproved(p: any): boolean {
    if (!p || p.isSuspended) return false;
    if (this.isProductPendingApproval(p)) return false;
    return p.approvalStatus === 'APPROVED';
  }

  private isProductRejected(p: any): boolean {
    if (!p || p.isSuspended) return false;
    if (this.isProductPendingApproval(p)) return false;
    return p.approvalStatus === 'REJECTED';
  }

  private getProductSubmittedMs(p: any): number {
    return (
      new Date(p?.lastSubmittedAt || p?.submittedAt || p?.createdAt || p?.updatedAt || 0).getTime() ||
      0
    );
  }

  private queryTenantProducts(
    tenantId: string,
    params: {
      status?: string;
      stockStatus?: string;
      categoryId?: string;
      mainCategoryId?: string;
      childCategoryId?: string;
      submittedDate?: string;
      vendorId?: string;
      vendorSearch?: string;
      search?: string;
      sortBy?: string;
      sortDir?: string;
      includeMeta?: string;
      page?: string;
      limit?: string;
      excludeDraftsWhenAll?: boolean;
    }
  ) {
    const {
      status,
      stockStatus,
      categoryId,
      mainCategoryId,
      childCategoryId,
      submittedDate,
      vendorId,
      vendorSearch,
      search,
      sortBy,
      sortDir,
      includeMeta,
      page: pageStr,
      limit: limitStr,
      excludeDraftsWhenAll,
    } = params;

    const allTenantProducts = companyAdminDataService.getTenantProducts(tenantId);
    let list = [...allTenantProducts];

    if (status && status !== 'ALL') {
      if (status === 'SUSPENDED') {
        list = list.filter((p) => Boolean(p.isSuspended));
      } else if (status === 'PENDING_APPROVAL') {
        list = list.filter((p) => this.isProductPendingApproval(p));
      } else if (status === 'APPROVED') {
        list = list.filter((p) => this.isProductApproved(p));
      } else if (status === 'REJECTED') {
        list = list.filter((p) => this.isProductRejected(p));
      } else {
        list = list.filter((p) => p.approvalStatus === status && !p.isSuspended);
      }
    } else if (excludeDraftsWhenAll) {
      list = list.filter((p) => p.approvalStatus !== 'DRAFT' || this.isProductPendingApproval(p));
    }

    if (stockStatus && stockStatus !== 'ALL') {
      if (stockStatus === 'RESERVED') {
        list = list.filter((p) => Number(p.reservedStock || 0) > 0);
      } else {
        list = list.filter((p) => p.stockHealth === stockStatus);
      }
    }
    if (categoryId && categoryId !== 'ALL') {
      list = list.filter(
        (p) =>
          p.mainCategoryId === categoryId ||
          p.childCategoryId === categoryId ||
          p.productTypeId === categoryId ||
          p.categoryId === categoryId ||
          p.categoryName === categoryId
      );
    }
    if (mainCategoryId && mainCategoryId !== 'ALL') {
      list = list.filter((p) => p.mainCategoryId === mainCategoryId);
    }
    if (childCategoryId && childCategoryId !== 'ALL') {
      list = list.filter(
        (p) => p.childCategoryId === childCategoryId || p.categoryId === childCategoryId
      );
    }
    if (submittedDate && submittedDate.trim()) {
      const targetDate = submittedDate.trim();
      list = list.filter((p) => {
        const iso = String(p.lastSubmittedAt || p.submittedAt || p.createdAt || '');
        return iso.slice(0, 10) === targetDate;
      });
    }
    if (vendorId && vendorId !== 'ALL') {
      list = list.filter((p) => p.vendorId === vendorId);
    }
    if (vendorSearch && vendorSearch.trim()) {
      const vq = vendorSearch.trim().toLowerCase();
      list = list.filter(
        (p) =>
          p.vendorName?.toLowerCase().includes(vq) ||
          p.vendorBusinessName?.toLowerCase().includes(vq) ||
          p.vendorId?.toLowerCase().includes(vq)
      );
    }
    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      list = list.filter(
        (p) =>
          p.name?.toLowerCase().includes(q) ||
          p.sku?.toLowerCase().includes(q) ||
          p.brand?.toLowerCase().includes(q) ||
          p.vendorName?.toLowerCase().includes(q) ||
          p.vendorBusinessName?.toLowerCase().includes(q) ||
          p.vendorId?.toLowerCase().includes(q)
      );
    }

    const effectiveSortBy = sortBy || (status === 'PENDING_APPROVAL' ? 'submittedAt' : undefined);
    const effectiveSortDir = sortDir || (effectiveSortBy === 'submittedAt' ? 'desc' : 'asc');

    if (effectiveSortBy) {
      const dir = effectiveSortDir === 'desc' ? -1 : 1;
      list.sort((a, b) => {
        if (effectiveSortBy === 'submittedAt') {
          const diff = (this.getProductSubmittedMs(a) - this.getProductSubmittedMs(b)) * dir;
          if (diff !== 0) return diff;
          return String(a.id || '').localeCompare(String(b.id || '')) * dir;
        }
        if (
          effectiveSortBy === 'sellingPrice' ||
          effectiveSortBy === 'availableStock' ||
          effectiveSortBy === 'reservedStock'
        ) {
          const diff = (Number(a[effectiveSortBy] || 0) - Number(b[effectiveSortBy] || 0)) * dir;
          if (diff !== 0) return diff;
          return String(a.id || '').localeCompare(String(b.id || '')) * dir;
        }
        if (effectiveSortBy === 'updatedAt') {
          const diff =
            (new Date(a.updatedAt || 0).getTime() - new Date(b.updatedAt || 0).getTime()) * dir;
          if (diff !== 0) return diff;
          return String(a.id || '').localeCompare(String(b.id || '')) * dir;
        }
        const nameDiff = String(a.name || '').localeCompare(String(b.name || '')) * dir;
        if (nameDiff !== 0) return nameDiff;
        return String(a.id || '').localeCompare(String(b.id || '')) * dir;
      });
    }

    const approvalSummary = {
      pendingCount: allTenantProducts.filter((p) => this.isProductPendingApproval(p)).length,
      approvedCount: allTenantProducts.filter((p) => this.isProductApproved(p)).length,
      rejectedCount: allTenantProducts.filter((p) => this.isProductRejected(p)).length,
      suspendedCount: allTenantProducts.filter((p) => Boolean(p.isSuspended)).length,
      allSubmittedCount: allTenantProducts.filter(
        (p) => p.approvalStatus !== 'DRAFT' || this.isProductPendingApproval(p)
      ).length,
    };

    if (includeMeta === '1') {
      const total = list.length;
      const page = Math.max(1, Number(pageStr || 1));
      const limit = Math.min(100, Math.max(1, Number(limitStr || 20)));
      const totalPages = Math.max(1, Math.ceil(total / limit));
      const safePage = Math.min(page, totalPages);
      const paged = list.slice((safePage - 1) * limit, safePage * limit);
      const summary = {
        totalProducts: allTenantProducts.length,
        totalAvailableStock: allTenantProducts.reduce(
          (s, p) => s + Number(p.availableStock || 0),
          0
        ),
        lowStockCount: allTenantProducts.filter((p) => p.stockHealth === 'LOW_STOCK').length,
        outOfStockCount: allTenantProducts.filter((p) => p.stockHealth === 'OUT_OF_STOCK').length,
        reservedStockUnits: allTenantProducts.reduce(
          (s, p) => s + Number(p.reservedStock || 0),
          0
        ),
        reservedProductsCount: allTenantProducts.filter(
          (p) => Number(p.reservedStock || 0) > 0
        ).length,
        ...approvalSummary,
      };
      return {
        success: true,
        data: {
          items: paged,
          summary,
          approvalSummary,
          meta: { total, page: safePage, limit, totalPages },
        },
      };
    }

    return { success: true, data: list, approvalSummary };
  }

  @Get('products')
  listProducts(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('status') status?: string,
    @Query('stockStatus') stockStatus?: string,
    @Query('categoryId') categoryId?: string,
    @Query('mainCategoryId') mainCategoryId?: string,
    @Query('childCategoryId') childCategoryId?: string,
    @Query('submittedDate') submittedDate?: string,
    @Query('vendorId') vendorId?: string,
    @Query('vendorSearch') vendorSearch?: string,
    @Query('search') search?: string,
    @Query('sortBy') sortBy?: string,
    @Query('sortDir') sortDir?: string,
    @Query('includeMeta') includeMeta?: string,
    @Query('page') pageStr?: string,
    @Query('limit') limitStr?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    return this.queryTenantProducts(tenantId, {
      status,
      stockStatus,
      categoryId,
      mainCategoryId,
      childCategoryId,
      submittedDate,
      vendorId,
      vendorSearch,
      search,
      sortBy,
      sortDir,
      includeMeta,
      page: pageStr,
      limit: limitStr,
    });
  }

  @Get('products/approvals')
  listProductApprovals(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('status') status?: string,
    @Query('categoryId') categoryId?: string,
    @Query('mainCategoryId') mainCategoryId?: string,
    @Query('childCategoryId') childCategoryId?: string,
    @Query('submittedDate') submittedDate?: string,
    @Query('vendorId') vendorId?: string,
    @Query('vendorSearch') vendorSearch?: string,
    @Query('search') search?: string,
    @Query('sortBy') sortBy?: string,
    @Query('sortDir') sortDir?: string,
    @Query('includeMeta') includeMeta?: string,
    @Query('page') pageStr?: string,
    @Query('limit') limitStr?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    return this.queryTenantProducts(tenantId, {
      status: status || 'APPROVED',
      categoryId,
      mainCategoryId,
      childCategoryId,
      submittedDate,
      vendorId,
      vendorSearch,
      search,
      sortBy: sortBy || 'submittedAt',
      sortDir: sortDir || 'desc',
      includeMeta: includeMeta || '1',
      page: pageStr,
      limit: limitStr,
      excludeDraftsWhenAll: true,
    });
  }

  @Get('products/:id')
  getProductDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const detail = companyAdminDataService.getTenantProductDetail(tenantId, id);
    if (!detail) {
      throw new NotFoundException('Product not found in this company.');
    }
    return { success: true, data: detail };
  }

  private findTenantProduct(tenantId: string, productId: string) {
    const vp = vendorProducts.find((p) => p.id === productId || p.sku === productId);
    if (vp) {
      const vpTenant = (vp as any).tenantId || DEFAULT_TENANT_ID;
      if (vpTenant !== tenantId) {
        throw new ForbiddenException('Tenant isolation violation: Product belongs to another company.');
      }
      return { source: 'vendor' as const, product: vp as any };
    }
    if (tenantId === DEFAULT_TENANT_ID) {
      const cp = dbStore.products.find((p) => p.id === productId || p.sku === productId);
      if (cp) return { source: 'storefront' as const, product: cp as any };
    }
    throw new NotFoundException('Product not found.');
  }

  @Patch('products/:id/approve')
  async approveProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { notes?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);

    if (
      product.approvalStatus === 'APPROVED' &&
      !product.hasPendingChanges &&
      !product.pendingRevision &&
      product.isActive !== false &&
      !product.isSuspended
    ) {
      return {
        success: true,
        alreadyApproved: true,
        data: product,
        message: 'Product is already approved and live.',
      };
    }

    // Apply staged pending revision changes upon approval
    if (product.pendingRevision && typeof product.pendingRevision === 'object') {
      Object.assign(product, product.pendingRevision);
      if (product.mrp && product.price) {
        product.discount = Math.max(0, Math.round(((Number(product.mrp) - Number(product.price)) / Number(product.mrp)) * 100));
        product.sellingPrice = Number(product.price);
      }
      delete product.pendingRevision;
      product.revisionStatus = 'APPROVED';
      product.hasPendingChanges = false;
    }

    const nowIso = new Date().toISOString();
    product.approvalStatus = 'APPROVED';
    product.isActive = true;
    product.isSuspended = false;
    product.rejectionReason = undefined;
    product.approvedBy = admin.email;
    product.approvedById = admin.sub;
    product.approvedAt = nowIso;
    product.version = (Number(product.version) || 1) + 1;
    if (!Array.isArray(product.versionHistory)) product.versionHistory = [];
    product.versionHistory.unshift({
      version: product.version,
      action: 'APPROVED',
      actor: admin.email,
      notes: body?.notes || 'Approved for Customer Storefront',
      timestamp: nowIso,
      snapshot: {
        name: product.name,
        price: product.price ?? product.sellingPrice,
        mrp: product.mrp,
        stockCount: product.stockCount ?? product.stock,
      },
    });
    product.updatedAt = nowIso;
    companyAdminDataService.syncCustomerPortalProduct(product);
    if (product.newLaunchCollectionId) {
      await taxonomyService.attachProductToNewLaunchCollection(tenantId, product);
    }
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_APPROVED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `Approved & published SKU ${product.sku} (${product.name}) to Customer Storefront.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: product.vendorId,
        type: 'PRODUCT',
        title: `Product Approved: ${product.name}`,
        message: body?.notes || `SKU ${product.sku} is now live on the BUILDORA 60 customer website.`,
        severity: 'SUCCESS',
        actionUrl: '/products',
        metadata: { productId: product.id, sku: product.sku, approvalStatus: 'APPROVED' },
      });
      realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.approved', { product }, tenantId);
    }
    realtimeBus.emitPublic('product.approved', { product }, tenantId);
    if (product.newLaunchCollectionId) {
      realtimeBus.emitPublic('newLaunches.updated', { collectionId: product.newLaunchCollectionId }, tenantId);
    }

    return {
      success: true,
      data: product,
      message: 'Product approved and synced to Customer Website.',
    };
  }

  @Patch('products/:id/reject')
  async rejectProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    if (!body?.reason?.trim()) throw new BadRequestException('Rejection reason is required.');
    const { product } = this.findTenantProduct(tenantId, id);

    // Clear pending revision without overwriting public snapshot if already approved
    if (product.pendingRevision) {
      delete product.pendingRevision;
      product.revisionStatus = 'REJECTED';
      product.hasPendingChanges = false;
    }

    const nowIso = new Date().toISOString();
    const reasonTrimmed = body.reason.trim();
    product.approvalStatus = 'REJECTED';
    product.isActive = false;
    product.rejectionReason = reasonTrimmed;
    product.rejectedBy = admin.email;
    product.rejectedById = admin.sub;
    product.rejectedAt = nowIso;
    if (!Array.isArray(product.rejectionHistory)) product.rejectionHistory = [];
    product.rejectionHistory.unshift({
      reason: reasonTrimmed,
      rejectedAt: nowIso,
      rejectedBy: admin.email,
      rejectedById: admin.sub,
      version: product.version || 1,
    });
    if (!Array.isArray(product.versionHistory)) product.versionHistory = [];
    product.versionHistory.unshift({
      version: product.version || 1,
      action: 'REJECTED',
      actor: admin.email,
      notes: reasonTrimmed,
      timestamp: nowIso,
    });
    product.updatedAt = nowIso;
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_REJECTED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `Rejected SKU ${product.sku}: ${body.reason.trim()}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: product.vendorId,
        type: 'PRODUCT',
        title: `Product Rejected: ${product.name}`,
        message: `Reason: ${body.reason.trim()}`,
        severity: 'WARNING',
        actionUrl: '/products',
        metadata: { productId: product.id, sku: product.sku, reason: body.reason.trim() },
      });
      realtimeBus.emitVendorAndAdmin(
        product.vendorId,
        'product.rejected',
        { product, reason: body.reason.trim() },
        tenantId
      );
    }

    return { success: true, data: product };
  }

  @Patch('products/:id/suspend')
  async suspendProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);

    const nowIso = new Date().toISOString();
    product.isSuspended = true;
    product.isActive = false;
    product.suspendedReason = body?.reason || 'Suspended by Company Admin';
    product.suspendedAt = nowIso;
    product.suspendedBy = admin.email || admin.name;
    product.updatedAt = nowIso;
    if (!Array.isArray(product.versionHistory)) product.versionHistory = [];
    product.versionHistory.push({
      action: 'SUSPENDED',
      status: 'SUSPENDED',
      actor: admin.email || admin.name,
      timestamp: nowIso,
      reason: product.suspendedReason,
    });
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_SUSPENDED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `Suspended SKU ${product.sku}: ${product.suspendedReason}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: product.vendorId,
        type: 'PRODUCT',
        title: `Product Suspended: ${product.name}`,
        message: product.suspendedReason,
        severity: 'CRITICAL',
        actionUrl: '/products',
        metadata: { productId: product.id, sku: product.sku },
      });
      realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.suspended', { product }, tenantId);
    }
    realtimeBus.emitPublic('product.suspended', { productId: product.id, sku: product.sku }, tenantId);

    return { success: true, data: product, message: 'Product suspended and hidden from customers.' };
  }

  @Patch('products/:id/unsuspend')
  async unsuspendProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);

    const nowIso = new Date().toISOString();
    product.isSuspended = false;
    product.suspendedReason = undefined;
    if (product.approvalStatus === 'APPROVED') {
      product.isActive = true;
    }
    product.updatedAt = nowIso;
    if (!Array.isArray(product.versionHistory)) product.versionHistory = [];
    product.versionHistory.push({
      action: 'REACTIVATED',
      status: product.approvalStatus || 'APPROVED',
      actor: admin.email || admin.name,
      timestamp: nowIso,
      notes: 'Product suspension lifted',
    });
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_UNSUSPENDED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `Unsuspended SKU ${product.sku}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.updated', { product }, tenantId);
    }
    if (product.approvalStatus === 'APPROVED' && product.isActive) {
      realtimeBus.emitPublic('product.updated', { product }, tenantId);
    }

    return { success: true, data: product, message: 'Product suspension lifted.' };
  }

  @Post('products/bulk-approve')
  async bulkApproveProducts(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { productIds?: string[] },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const rawIds = body?.productIds || [];
    const ids = Array.from(
      new Set(
        (Array.isArray(rawIds) ? rawIds : [])
          .map((x) => String(x || '').trim())
          .filter(Boolean)
      )
    );
    if (ids.length === 0) {
      throw new BadRequestException('Select at least one product to approve.');
    }

    const updated: any[] = [];
    const skipped: { id: string; name?: string; reason: string }[] = [];
    const failed: { id: string; name?: string; reason: string }[] = [];
    const nowIso = new Date().toISOString();

    for (const id of ids) {
      let product: any;
      try {
        ({ product } = this.findTenantProduct(tenantId, id));
      } catch (err: any) {
        failed.push({ id, reason: err?.message || 'Product not found or outside tenant scope.' });
        continue;
      }

      if (product.isSuspended) {
        failed.push({ id, name: product.name, reason: 'Suspended products cannot be bulk approved.' });
        continue;
      }

      const pendingCheck = this.isProductPendingApproval(product);
      if (product.approvalStatus === 'APPROVED' && !pendingCheck && product.isActive !== false) {
        skipped.push({ id, name: product.name, reason: 'Already approved.' });
        continue;
      }
      if (product.approvalStatus === 'REJECTED' && !pendingCheck) {
        failed.push({ id, name: product.name, reason: 'Rejected products cannot be bulk approved.' });
        continue;
      }
      if (product.approvalStatus === 'DRAFT' && !pendingCheck) {
        failed.push({ id, name: product.name, reason: 'Draft products cannot be bulk approved.' });
        continue;
      }
      if (!product.name || !(Number(product.sellingPrice ?? product.price ?? 0) > 0)) {
        failed.push({ id, name: product.name, reason: 'Missing required product name or valid selling price.' });
        continue;
      }

      if (product.pendingRevision && typeof product.pendingRevision === 'object') {
        Object.assign(product, product.pendingRevision);
        if (product.mrp && product.price) {
          product.discount = Math.max(0, Math.round(((Number(product.mrp) - Number(product.price)) / Number(product.mrp)) * 100));
          product.sellingPrice = Number(product.price);
        }
        delete product.pendingRevision;
        product.revisionStatus = 'APPROVED';
        product.hasPendingChanges = false;
        product.hasPendingRevision = false;
      }
      product.approvalStatus = 'APPROVED';
      product.isActive = true;
      product.isSuspended = false;
      product.rejectionReason = undefined;
      product.approvedBy = admin.email;
      product.approvedById = admin.sub;
      product.approvedAt = nowIso;
      product.version = (Number(product.version) || 1) + 1;
      if (!Array.isArray(product.versionHistory)) product.versionHistory = [];
      product.versionHistory.unshift({
        version: product.version,
        action: 'APPROVED',
        actor: admin.email,
        notes: 'Bulk Approved for Customer Storefront',
        timestamp: nowIso,
      });
      product.updatedAt = nowIso;
      companyAdminDataService.syncCustomerPortalProduct(product);
      if (product.newLaunchCollectionId) {
        await taxonomyService.attachProductToNewLaunchCollection(tenantId, product);
        realtimeBus.emitPublic('newLaunches.updated', { collectionId: product.newLaunchCollectionId }, tenantId);
      }
      await platformPersistenceService.upsert(PlatformProductModel, product);
      if (product.vendorId) {
        await platformNotificationService.dispatch({
          tenantId,
          recipientRole: 'VENDOR',
          recipientId: product.vendorId,
          type: 'PRODUCT',
          title: `Product Approved: ${product.name}`,
          message: `SKU ${product.sku} is now live on the BUILDORA 60 customer website.`,
          severity: 'SUCCESS',
          actionUrl: '/products',
          metadata: { productId: product.id, sku: product.sku, approvalStatus: 'APPROVED' },
        });
        realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.approved', { product }, tenantId);
      }
      realtimeBus.emitPublic('product.approved', { product }, tenantId);
      updated.push(product);
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCTS_BULK_APPROVED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: updated.map((u) => u.id).join(',') || ids.join(','),
      details: `Bulk approved ${updated.length} product(s) (${skipped.length} skipped, ${failed.length} failed).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return {
      success: true,
      data: {
        items: updated,
        approvedCount: updated.length,
        skippedCount: skipped.length,
        failedCount: failed.length,
        skipped,
        failed,
      },
      count: updated.length,
    };
  }

  @Patch('products/:id')
  async updateProduct(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);

    const allowed = [
      'name',
      'description',
      'mainCategoryId',
      'mainCategorySlug',
      'mainCategoryName',
      'childCategoryId',
      'childCategorySlug',
      'childCategoryName',
      'productTypeId',
      'productTypeSlug',
      'productTypeName',
      'categoryId',
      'categoryName',
      'categorySlug',
      'subcategoryId',
      'subcategorySlug',
      'subcategory',
      'brand',
      'mrp',
      'sellingPrice',
      'price',
      'gstRate',
      'hsnCode',
      'unit',
      'packSize',
      'lowStockThreshold',
      'isActive',
      'isNewLaunch',
      'specifications',
      'bulkPricing',
      'variants',
    ];
    for (const key of allowed) {
      if (body && body[key] !== undefined) {
        product[key] = body[key];
      }
    }
    const taxChanged =
      body?.mainCategoryId !== undefined ||
      body?.childCategoryId !== undefined ||
      body?.productTypeId !== undefined ||
      body?.categoryId !== undefined ||
      body?.categorySlug !== undefined ||
      body?.categoryName !== undefined;
    if (taxChanged) {
      const resolved = taxonomyService.resolveAndValidateProductTaxonomy(
        {
          mainCategoryId: body?.mainCategoryId ?? product.mainCategoryId,
          childCategoryId: body?.childCategoryId ?? body?.categoryId ?? body?.categorySlug ?? body?.categoryName ?? product.childCategoryId,
          productTypeId: body?.productTypeId ?? body?.subcategoryId ?? body?.subcategorySlug ?? product.productTypeId,
          brand: body?.brand ?? product.brand,
        },
        { strictChildMatch: Boolean(body?.mainCategoryId && (body?.childCategoryId || body?.categoryId)), tenantId }
      );
      if (resolved.mainCategoryId && resolved.childCategoryId) {
        Object.assign(product, {
          ...resolved,
          categoryId: resolved.childCategoryId,
          categorySlug: resolved.childCategorySlug,
          category: resolved.childCategoryName,
          categoryName: resolved.childCategoryName,
          subcategoryId: resolved.productTypeId,
          subcategorySlug: resolved.productTypeSlug,
          subcategory: resolved.productTypeName,
        });
      }
    }
    if (body?.sellingPrice !== undefined) product.price = body.sellingPrice;
    if (body?.price !== undefined && body.sellingPrice === undefined) {
      product.sellingPrice = body.price;
    }
    product.updatedAt = new Date().toISOString();
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_UPDATED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `Updated catalog fields for SKU ${product.sku}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.updated', { product }, tenantId);
    }
    if (product.approvalStatus === 'APPROVED' && product.isActive !== false) {
      realtimeBus.emitPublic('product.updated', { product }, tenantId);
    }

    return { success: true, data: product };
  }

  @Patch('products/:id/visibility')
  async toggleProductVisibility(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { isActive: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);

    product.isActive = Boolean(body?.isActive);
    product.updatedAt = new Date().toISOString();
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'PRODUCT_VISIBILITY_CHANGED',
      module: 'Catalog',
      entityType: 'Product',
      entityId: product.id,
      details: `${product.name} visibility set to ${body?.isActive ? 'VISIBLE' : 'HIDDEN'}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      realtimeBus.emitVendorAndAdmin(product.vendorId, 'product.updated', { product }, tenantId);
    }
    realtimeBus.emitPublic(
      product.isActive && product.approvalStatus === 'APPROVED' ? 'product.updated' : 'product.suspended',
      { productId: product.id, product },
      tenantId
    );

    return { success: true, data: product };
  }

  @Get('catalog/categories')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  listCategories(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const draft = taxonomyService.getDraftState(tenantId);
    const publishedPool = taxonomyService.getTenantPool(tenantId);
    const publishMetadata = taxonomyService.getPublishMetadata(tenantId);
    const report = taxonomyService.migrationRecords;
    const tenantProducts = companyAdminDataService.getTenantProducts(tenantId);
    const mainCounts = new Map<string, number>();
    const childCounts = new Map<string, number>();
    const typeCounts = new Map<string, number>();
    for (const p of tenantProducts) {
      const mId = (p as any).mainCategoryId;
      const cId = (p as any).childCategoryId || (p as any).categoryId;
      const ptId = (p as any).productTypeId || (p as any).subcategoryId;
      if (mId) mainCounts.set(mId, (mainCounts.get(mId) || 0) + 1);
      if (cId) childCounts.set(cId, (childCounts.get(cId) || 0) + 1);
      if (ptId) typeCounts.set(ptId, (typeCounts.get(ptId) || 0) + 1);
    }

    const sortedMains = [...draft.mainCategories].sort((a, b) => a.sortOrder - b.sortOrder);
    const sortedChildren = [...draft.childCategories].sort((a, b) => a.sortOrder - b.sortOrder);
    const sortedTypes = [...draft.productTypes].sort((a, b) => a.sortOrder - b.sortOrder);
    const sortedNav = [...draft.desktopNavigation].sort((a, b) => a.displayOrder - b.displayOrder);
    const pubMainMap = new Map(publishedPool.mainCategories.map((m) => [m.id, m]));
    const pubChildMap = new Map(publishedPool.childCategories.map((c) => [c.id, c]));
    const pubTypeMap = new Map(publishedPool.productTypes.map((pt) => [pt.id, pt]));
    const pubNavMap = new Map(
      taxonomyService.getPublishedDesktopNavigation(tenantId, true).map((n) => [n.id, n])
    );

    const resolvePublishStatus = (draftItem: any, pubItem: any) => {
      if (!pubItem) return 'DRAFT' as const;
      if (!publishMetadata.hasUnpublishedChanges) return 'PUBLISHED' as const;
      return JSON.stringify({ ...draftItem, updatedAt: undefined }) ===
        JSON.stringify({ ...pubItem, updatedAt: undefined })
        ? ('PUBLISHED' as const)
        : ('DRAFT' as const);
    };

    return {
      success: true,
      data: {
        categories: dbStore.categories,
        mainCategories: sortedMains.map((m) => {
          const groupCount = sortedChildren.filter((c) => c.mainCategoryId === m.id).length;
          const childCategoryCount = sortedTypes.filter((pt) => pt.mainCategoryId === m.id).length;
          return {
            ...m,
            productCount: mainCounts.get(m.id) || 0,
            childCount: groupCount,
            groupCount,
            childCategoryCount,
            createdAt: m.createdAt || publishMetadata.lastPublishedAt,
            publishStatus: resolvePublishStatus(m, pubMainMap.get(m.id)),
          };
        }),
        childCategories: sortedChildren.map((c) => ({
          ...c,
          productCount: childCounts.get(c.id) || 0,
          fieldCount: taxonomyService.getVendorCombinedCategoryFields(tenantId, c.id).length,
          filterCount: taxonomyService.getCategoryFilterConfigs(tenantId, {
            childCategoryId: c.id,
            useDraft: true,
            includeInactive: true,
          }).length,
          publishStatus: resolvePublishStatus(c, pubChildMap.get(c.id)),
        })),
        productTypes: sortedTypes.map((pt) => ({
          ...pt,
          productCount: typeCounts.get(pt.id) || 0,
          publishStatus: resolvePublishStatus(pt, pubTypeMap.get(pt.id)),
        })),
        desktopNavigation: sortedNav.map((nav) => ({
          ...nav,
          publishStatus: resolvePublishStatus(nav, pubNavMap.get(nav.id)),
        })),
        publishMetadata,
        publishedSummary: {
          mainCount: publishedPool.mainCategories.length,
          childCount: publishedPool.childCategories.length,
          typeCount: publishedPool.productTypes.length,
          navCount: taxonomyService.getPublishedDesktopNavigation(tenantId, true).length,
          filterCount: taxonomyService.getCategoryFilterConfigs(tenantId, { useDraft: false }).length,
        },
        fieldSchemas: taxonomyService.getTenantFieldSchemas(tenantId, undefined, true),
        filterConfigs: taxonomyService.getCategoryFilterConfigs(tenantId, {
          useDraft: true,
          includeInactive: true,
        }),
        brands: dbStore.brands,
        attributes: companyAdminDataService.attributes,
        newLaunchCollections: taxonomyService.getNewLaunchCollections(tenantId, false),
        newLaunchDraftState: taxonomyService.getNewLaunchAdminState(tenantId),
        civilMigrationReport: taxonomyService.civilMigrationReport,
        furnitureMigrationReport: taxonomyService.furnitureMigrationReport,
        electricalMigrationReport: taxonomyService.electricalMigrationReport,
        plumbingMigrationReport: taxonomyService.plumbingMigrationReport,
        newLaunchesMigrationReport: taxonomyService.newLaunchesMigrationReport,
        migrationSummary: {
          totalRecords: report.length,
          migrated: report.filter((r) => r.status === 'MIGRATED').length,
          unmapped: report.filter((r) => r.status === 'UNMAPPED').length,
          sampleMappings: report.slice(0, 20),
        },
      },
    };
  }

  @Get('catalog/navigation')
  listDesktopNavigation(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const draft = taxonomyService.getDraftState(tenantId);
    return {
      success: true,
      data: [...draft.desktopNavigation].sort((a, b) => a.displayOrder - b.displayOrder),
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Post('catalog/navigation')
  async createDesktopNavItem(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createDesktopNavItem(tenantId, body || {});
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { navigationId: created.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true, navigationId: created.id }, tenantId);
      realtimeBus.emitPublic('navigation.updated', { navigationId: created.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitToAdmin('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    }
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'NAVIGATION_DRAFT_CREATED' : 'NAVIGATION_ITEM_CREATED',
      module: 'Catalog',
      entityType: 'DesktopNavItem',
      entityId: created.id,
      details: `${body?.saveAsDraft ? 'Staged draft' : 'Published'} nav item "${created.label}".`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    return { success: true, data: created, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Put('catalog/navigation/reorder')
  async reorderDesktopNav(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[]; saveAsDraft?: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const reordered = await taxonomyService.reorderDesktopNavItems(tenantId, body?.orderedIds || [], {
      saveAsDraft: Boolean(body?.saveAsDraft),
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { reordered: true }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('navigation.updated', { reordered: true }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitToAdmin('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    }
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'NAVIGATION_DRAFT_REORDERED' : 'NAVIGATION_REORDERED',
      module: 'Catalog',
      entityType: 'DesktopNavItem',
      entityId: tenantId,
      details: `Updated desktop navigation display order (${reordered.length} items).`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    return { success: true, data: reordered, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Patch('catalog/navigation/:id')
  async updateDesktopNavItem(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateDesktopNavItem(tenantId, id, body || {});
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { navigationId: updated.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true, navigationId: updated.id }, tenantId);
      realtimeBus.emitPublic('navigation.updated', { navigationId: updated.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitToAdmin('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: updated, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Delete('catalog/navigation/:id')
  async deleteDesktopNavItem(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('saveAsDraft') saveAsDraft?: string,
    @Query('cascade') cascade?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const isCascade = cascade === 'true';
    const result = await taxonomyService.deleteDesktopNavItem(tenantId, id, {
      saveAsDraft: isDraft,
      cascade: isCascade,
    });
    if (isDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { deletedNavId: id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('navigation.updated', { deletedNavId: id }, tenantId);
      realtimeBus.emitPublic('filters.updated', { deletedNavId: id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitToAdmin('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    }
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'DESKTOP_NAVIGATION_DELETED',
      module: 'Catalog',
      entityType: 'DesktopNavigation',
      entityId: id,
      details: `Deleted navigation "${id}"${isCascade ? ` (archived ${result.archivedMainCategories || 0} main, ${result.archivedChildCategories || 0} child categories, deactivated ${result.deactivatedProducts || 0} storefront products)` : ''}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    return { success: true, data: result, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Post('catalog/publish')
  async publishCatalogChanges(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const result = await taxonomyService.publishCatalogDraft(tenantId, admin.email || admin.name, vendorProducts);
    for (const vp of vendorProducts) {
      if (vp.tenantId === tenantId) {
        await platformPersistenceService.upsert(PlatformProductModel, vp);
      }
    }
    realtimeBus.emitPublic(
      'taxonomy.published',
      {
        taxonomyUpdated: true,
        filtersUpdated: true,
        publishedVersion: result.metadata.publishedVersion,
        publishedAt: result.metadata.lastPublishedAt,
      },
      tenantId
    );
    realtimeBus.emitPublic('filters.updated', { publishedVersion: result.metadata.publishedVersion }, tenantId);
    realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    realtimeBus.emitToAdmin('taxonomy.published', result, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CATALOG_AND_NAV_PUBLISHED',
      module: 'Catalog',
      entityType: 'TaxonomySnapshot',
      entityId: `v${result.metadata.publishedVersion}`,
      details: `Published Catalog & Desktop Navigation v${result.metadata.publishedVersion} (${result.mainCategoriesCount} main, ${result.childCategoriesCount} child, ${result.desktopNavigationCount} nav items).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: result };
  }

  @Post('catalog/discard-draft')
  async discardCatalogDraft(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const draft = await taxonomyService.discardCatalogDraft(tenantId);
    realtimeBus.emitToAdmin('taxonomy.draft_saved', { discarded: true }, tenantId);
    return { success: true, data: draft, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Post('catalog/main-categories')
  async createMainCategory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createMainCategory(tenantId, body || {});
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'MAIN_CATEGORY_DRAFT_CREATED' : 'MAIN_CATEGORY_CREATED',
      module: 'Catalog',
      entityType: 'MainCategory',
      entityId: created.id,
      details: `${body?.saveAsDraft ? 'Staged draft' : 'Created'} main category ${created.name}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { mainCategoryId: created.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('category.updated', { mainCategoryId: created.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: created, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Patch('catalog/main-categories/:id')
  async updateMainCategory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateMainCategory(tenantId, id, body || {});
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { mainCategoryId: updated.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('category.updated', { mainCategoryId: updated.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: updated, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Delete('catalog/main-categories/:id')
  async deleteMainCategory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('reassignToMainId') reassignToMainId?: string,
    @Query('saveAsDraft') saveAsDraft?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const res = await taxonomyService.deleteMainCategory(
      tenantId,
      id,
      { reassignToMainId, saveAsDraft: isDraft },
      vendorProducts
    );
    if (isDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { deletedMainId: id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('category.updated', { deletedMainId: id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: res, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Post('catalog/child-categories')
  async createChildCategory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createChildCategory(tenantId, body || {});
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'CHILD_CATEGORY_DRAFT_CREATED' : 'CHILD_CATEGORY_CREATED',
      module: 'Catalog',
      entityType: 'ChildCategory',
      entityId: created.id,
      details: `${body?.saveAsDraft ? 'Staged draft' : 'Created'} child category ${created.name} under ${created.mainCategoryId}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { childCategoryId: created.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('childCategory.updated', { childCategoryId: created.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: created, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Patch('catalog/child-categories/:id')
  async updateChildCategory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateChildCategory(tenantId, id, body || {}, vendorProducts);
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { childCategoryId: updated.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('childCategory.updated', { childCategoryId: updated.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: updated, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Delete('catalog/child-categories/:id')
  async deleteChildCategory(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('reassignToChildId') reassignToChildId?: string,
    @Query('saveAsDraft') saveAsDraft?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const res = await taxonomyService.deleteChildCategory(
      tenantId,
      id,
      { reassignToChildId, saveAsDraft: isDraft },
      vendorProducts
    );
    if (isDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { deletedChildId: id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('childCategory.updated', { deletedChildId: id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: res, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Post('catalog/upload-image')
  @UseInterceptors(
    FileInterceptor('image', {
      limits: { fileSize: 5 * 1024 * 1024 },
    })
  )
  async uploadCatalogImage(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    if (!file) throw new BadRequestException('Please attach an image file (JPG, PNG, or WEBP).');
    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;
    const meta = await storageService.uploadVendorLogo(file.buffer, file.originalname, file.mimetype, baseUrl);
    return { success: true, data: { url: meta.url, fileName: file.originalname } };
  }

  @Get('catalog/fields')
  listCategoryFields(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('childCategoryId') childCategoryId?: string,
    @Query('includeInactive') includeInactive?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const fields = taxonomyService.getTenantFieldSchemas(
      tenantId,
      childCategoryId,
      includeInactive !== 'false'
    );
    return { success: true, data: fields };
  }

  @Post('catalog/fields')
  async createCategoryField(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createCategoryField(tenantId, body || {});
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CATEGORY_FIELD_CREATED',
      module: 'Catalog',
      entityType: 'CategoryFieldSchema',
      entityId: created.id,
      details: `Added dynamic field "${created.label}" for ${created.childCategorySlug}.`,
      ipAddress: '127.0.0.1',
    });
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true, fieldsUpdated: true }, tenantId);
    realtimeBus.emitPublic('filters.updated', { childCategoryId: created.childCategoryId }, tenantId);
    return { success: true, data: created };
  }

  @Patch('catalog/fields/:id')
  async updateCategoryField(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateCategoryField(tenantId, id, body || {});
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true, fieldsUpdated: true }, tenantId);
    realtimeBus.emitPublic('filters.updated', { childCategoryId: updated.childCategoryId }, tenantId);
    return { success: true, data: updated };
  }

  @Delete('catalog/fields/:id')
  async deleteCategoryField(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const result = await taxonomyService.deleteCategoryField(tenantId, id);
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true, fieldsUpdated: true }, tenantId);
    realtimeBus.emitPublic('filters.updated', { deletedFieldId: id }, tenantId);
    return { success: true, data: result };
  }

  @Get('catalog/filters')
  @Header('Cache-Control', 'no-store, no-cache, must-revalidate')
  listCategoryFilterConfigs(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('childCategoryId') childCategoryId?: string,
    @Query('newLaunchCollectionId') newLaunchCollectionId?: string,
    @Query('productTypeId') productTypeId?: string,
    @Query('useDraft') useDraft?: string,
    @Query('includeInactive') includeInactive?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const configs = taxonomyService.getCategoryFilterConfigs(tenantId, {
      childCategoryId,
      newLaunchCollectionId,
      productTypeId,
      useDraft: useDraft !== 'false',
      includeInactive: includeInactive !== 'false',
    });
    const catalogOptions =
      childCategoryId || newLaunchCollectionId
        ? taxonomyService.getRealCatalogOptionsMap(tenantId, childCategoryId, productTypeId, newLaunchCollectionId)
        : {};
    return {
      success: true,
      data: configs,
      catalogOptions,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
      metadata: taxonomyService.getPublishMetadata(tenantId),
      civilMigrationReport: taxonomyService.civilMigrationReport,
    };
  }

  private emitFilterSyncSafe(
    tenantId: string,
    payload: { childCategoryId?: string; newLaunchCollectionId?: string; productTypeId?: string; filterId?: string; deletedFilterId?: string }
  ) {
    const version = taxonomyService.getFilterSyncVersion(tenantId);
    const enriched = { ...payload, filterConfigVersion: version, taxonomyUpdated: true, filtersUpdated: true };
    const attempts = 2;
    for (let i = 1; i <= attempts; i++) {
      try {
        realtimeBus.emitPublic('taxonomy.published', enriched, tenantId);
        realtimeBus.emitPublic('filters.updated', enriched, tenantId);
        realtimeBus.emitToAdmin('filters.updated', enriched, tenantId);
        if (payload.newLaunchCollectionId) {
          realtimeBus.emitPublic('newLaunches.updated', { collectionId: payload.newLaunchCollectionId, ...enriched }, tenantId);
        }
        return;
      } catch (err: any) {
        if (i === attempts) {
          console.error(`[FilterSync] Socket.IO broadcast failed for tenant ${tenantId}:`, err?.message || err);
        }
      }
    }
  }

  @Put('catalog/filters/sync')
  async syncCategoryFilters(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const saved = await taxonomyService.syncCategoryFilters(tenantId, body || {});
    const colScope = body?.newLaunchCollectionId || saved[0]?.newLaunchCollectionId;
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CATEGORY_FILTERS_SYNCHRONIZED',
      module: 'Catalog',
      entityType: 'CategoryFilterConfiguration',
      entityId: colScope || body?.productTypeId || body?.childCategoryId || 'catalog-filters',
      details: `Synchronized ${saved.length} filters for ${colScope || body?.childCategoryId || ''}${body?.productTypeId ? ` (${body.productTypeId})` : ''}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    this.emitFilterSyncSafe(tenantId, {
      childCategoryId: body?.childCategoryId,
      newLaunchCollectionId: colScope,
      productTypeId: body?.productTypeId,
    });
    return {
      success: true,
      data: saved,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Post('catalog/filters')
  async createCategoryFilterConfig(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createCategoryFilterConfig(tenantId, body || {});
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'CATEGORY_FILTER_DRAFT_CREATED' : 'CATEGORY_FILTER_CREATED',
      module: 'Catalog',
      entityType: 'CategoryFilterConfiguration',
      entityId: created.id,
      details: `${body?.saveAsDraft ? 'Staged draft' : 'Created & published'} filter "${created.filterName}" for ${created.childCategoryName}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { filterId: created.id }, tenantId);
    } else {
      this.emitFilterSyncSafe(tenantId, {
        childCategoryId: created.childCategoryId,
        newLaunchCollectionId: created.newLaunchCollectionId,
        filterId: created.id,
      });
    }
    return {
      success: true,
      data: created,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Patch('catalog/filters/:id')
  async updateCategoryFilterConfig(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateCategoryFilterConfig(tenantId, id, body || {});
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'CATEGORY_FILTER_DRAFT_UPDATED' : 'CATEGORY_FILTER_UPDATED',
      module: 'Catalog',
      entityType: 'CategoryFilterConfiguration',
      entityId: updated.id,
      details: `${body?.saveAsDraft ? 'Updated draft' : 'Updated & published'} filter "${updated.filterName}" for ${updated.childCategoryName}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { filterId: updated.id }, tenantId);
    } else {
      this.emitFilterSyncSafe(tenantId, {
        childCategoryId: updated.childCategoryId,
        newLaunchCollectionId: updated.newLaunchCollectionId,
        filterId: updated.id,
      });
    }
    return {
      success: true,
      data: updated,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Delete('catalog/filters/:id')
  async deleteCategoryFilterConfig(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('saveAsDraft') saveAsDraft?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const result = await taxonomyService.deleteCategoryFilterConfig(tenantId, id, { saveAsDraft: isDraft });
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: isDraft ? 'CATEGORY_FILTER_DRAFT_DELETED' : 'CATEGORY_FILTER_DELETED',
      module: 'Catalog',
      entityType: 'CategoryFilterConfiguration',
      entityId: id,
      details: `${isDraft ? 'Staged draft deletion' : 'Deleted'} filter configuration ${id}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (isDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { deletedFilterId: id }, tenantId);
    } else {
      this.emitFilterSyncSafe(tenantId, { deletedFilterId: id });
    }
    return {
      success: true,
      data: result,
      filterConfigVersion: taxonomyService.getFilterSyncVersion(tenantId),
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Get('catalog/categories/:id/products')
  listProductsForCategoryNode(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:read', headerTenantId);
    const needle = id.trim().toLowerCase();
    const tenantProducts = companyAdminDataService.getTenantProducts(tenantId);
    const matched = tenantProducts.filter((p: any) => {
      if (needle.startsWith('sub-')) {
        return (
          p.productTypeId?.toLowerCase() === needle ||
          p.subcategoryId?.toLowerCase() === needle
        );
      }
      if (needle.startsWith('cat-')) {
        return (
          p.childCategoryId?.toLowerCase() === needle ||
          p.categoryId?.toLowerCase() === needle
        );
      }
      if (needle.startsWith('mc-')) {
        return p.mainCategoryId?.toLowerCase() === needle;
      }
      return (
        p.mainCategoryId?.toLowerCase() === needle ||
        p.mainCategorySlug?.toLowerCase() === needle ||
        p.childCategoryId?.toLowerCase() === needle ||
        p.childCategorySlug?.toLowerCase() === needle ||
        p.categoryId?.toLowerCase() === needle ||
        p.categorySlug?.toLowerCase() === needle ||
        p.productTypeId?.toLowerCase() === needle ||
        p.subcategoryId?.toLowerCase() === needle
      );
    });
    return {
      success: true,
      data: matched,
      total: matched.length,
    };
  }

  @Post('catalog/reconcile-civil')
  reconcileCivilTaxonomy(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const report = taxonomyService.reconcileCivilAndInteriorsTaxonomySync(tenantId);
    taxonomyService.syncDbStoreCategories(tenantId);
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    return { success: true, data: report };
  }

  @Post('catalog/reconcile-furniture')
  reconcileFurnitureTaxonomy(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const report = taxonomyService.reconcileFurnitureHardwareTaxonomySync(tenantId);
    taxonomyService.syncDbStoreCategories(tenantId);
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    return { success: true, data: report };
  }

  @Post('catalog/reconcile-electrical')
  reconcileElectricalTaxonomy(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const report = taxonomyService.reconcileElectricalTaxonomySync(tenantId);
    taxonomyService.syncDbStoreCategories(tenantId);
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    return { success: true, data: report };
  }

  @Post('catalog/reconcile-plumbing')
  reconcilePlumbingTaxonomy(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const report = taxonomyService.reconcilePlumbingTaxonomySync(tenantId);
    taxonomyService.syncDbStoreCategories(tenantId);
    realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
    return { success: true, data: report };
  }

  @Put('catalog/child-categories/reorder')
  async reorderChildCategories(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[]; saveAsDraft?: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const result = await taxonomyService.reorderChildCategories(
      tenantId,
      body?.orderedIds || [],
      { saveAsDraft: body?.saveAsDraft }
    );
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'CHILD_CATEGORIES_DRAFT_REORDERED' : 'CHILD_CATEGORIES_REORDERED',
      module: 'Catalog',
      entityType: 'ChildCategory',
      entityId: 'reorder',
      details: `Reordered ${body?.orderedIds?.length || 0} category groups.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { reorderedChildCategories: true }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('childCategory.updated', { reordered: true }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: result, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Put('catalog/product-types/reorder')
  async reorderProductTypes(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[]; saveAsDraft?: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const result = await taxonomyService.reorderProductTypes(
      tenantId,
      body?.orderedIds || [],
      { saveAsDraft: body?.saveAsDraft }
    );
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: body?.saveAsDraft ? 'PRODUCT_TYPES_DRAFT_REORDERED' : 'PRODUCT_TYPES_REORDERED',
      module: 'Catalog',
      entityType: 'ProductTypeNode',
      entityId: 'reorder',
      details: `Reordered ${body?.orderedIds?.length || 0} child categories.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { reorderedProductTypes: true }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('productType.updated', { reordered: true }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: result, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Post('catalog/product-types')
  async createProductType(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createProductType(tenantId, body || {});
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { productTypeId: created.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('productType.updated', { productTypeId: created.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: created, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Patch('catalog/product-types/:id')
  async updateProductType(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateProductType(tenantId, id, body || {}, vendorProducts);
    if (body?.saveAsDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { productTypeId: updated.id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('productType.updated', { productTypeId: updated.id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: updated, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Delete('catalog/product-types/:id')
  async deleteProductType(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('reassignToTypeId') reassignToTypeId?: string,
    @Query('saveAsDraft') saveAsDraft?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const res = await taxonomyService.deleteProductType(
      tenantId,
      id,
      { reassignToTypeId, saveAsDraft: isDraft },
      vendorProducts
    );
    if (isDraft) {
      realtimeBus.emitToAdmin('taxonomy.draft_saved', { deletedProductTypeId: id }, tenantId);
    } else {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('productType.updated', { deletedProductTypeId: id }, tenantId);
      realtimeBus.emitPublic('product.updated', { taxonomyUpdated: true }, tenantId);
    }
    return { success: true, data: res, metadata: taxonomyService.getPublishMetadata(tenantId) };
  }

  @Put('catalog/main-categories/reorder')
  async reorderMainCategories(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[]; saveAsDraft?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const list = await taxonomyService.reorderMainCategories(
      tenantId,
      Array.isArray(body?.orderedIds) ? body!.orderedIds : [],
      { saveAsDraft: Boolean(body?.saveAsDraft) }
    );
    if (!body?.saveAsDraft) {
      realtimeBus.emitPublic('taxonomy.published', { taxonomyUpdated: true }, tenantId);
      realtimeBus.emitPublic('category.updated', { reordered: true }, tenantId);
    }
    return {
      success: true,
      data: list,
      metadata: taxonomyService.getPublishMetadata(tenantId),
    };
  }

  @Get('catalog/new-launches')
  getNewLaunchesAdmin(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const state = taxonomyService.getNewLaunchAdminState(tenantId);
    const pool = taxonomyService.getTenantPool(tenantId);
    const desktopNavigation = taxonomyService.getPublishedDesktopNavigation(tenantId, true);
    const approvedProducts = dbStore.products
      .filter((p) => {
        const anyP = p as any;
        if (anyP.tenantId && anyP.tenantId !== tenantId) return false;
        const approvalStatus = anyP.approvalStatus || 'APPROVED';
        if (approvalStatus !== 'APPROVED') return false;
        if (anyP.isActive === false || anyP.isSuspended === true) return false;
        return taxonomyService.isProductCategoryHierarchyActive(p, tenantId);
      })
      .map((p) => {
        const anyP = p as any;
        const mainCat = pool.mainCategories.find((m) => m.id === anyP.mainCategoryId);
        const childCat = pool.childCategories.find(
          (c) => c.id === (anyP.childCategoryId || anyP.categoryId)
        );
        const typeNode = pool.productTypes.find(
          (pt) => pt.id === (anyP.productTypeId || anyP.subcategoryId)
        );
        return {
          id: p.id,
          name: p.name,
          sku: p.sku,
          brand: p.brand,
          price: p.price,
          image: Array.isArray(p.images) && p.images.length > 0 ? p.images[0] : anyP.image || '',
          images: Array.isArray(p.images) ? p.images : anyP.image ? [anyP.image] : [],
          approvalStatus: anyP.approvalStatus || 'APPROVED',
          isActive: anyP.isActive !== false && anyP.isSuspended !== true,
          mainCategoryId: anyP.mainCategoryId || childCat?.mainCategoryId,
          mainCategoryName: anyP.mainCategoryName || mainCat?.name || '',
          childCategoryId: anyP.childCategoryId || anyP.categoryId || typeNode?.childCategoryId,
          productTypeId: anyP.productTypeId || anyP.subcategoryId,
          childCategoryName: anyP.childCategoryName || childCat?.name || anyP.category || '',
          productTypeName: anyP.productTypeName || typeNode?.name || anyP.subcategory || '',
        };
      });
    return {
      success: true,
      data: {
        ...state,
        permanentTaxonomy: {
          desktopNavigation,
          mainCategories: pool.mainCategories,
          childCategories: pool.childCategories,
          productTypes: pool.productTypes,
        },
        approvedProducts,
      },
    };
  }

  @Get('catalog/new-launches/preview')
  previewNewLaunches(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    return {
      success: true,
      data: {
        collections: taxonomyService.getNewLaunchPreview(tenantId),
      },
    };
  }

  @Put('catalog/new-launches/reorder')
  async reorderNewLaunchCollections(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[]; saveAsDraft?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const list = await taxonomyService.reorderNewLaunchCollections(
      tenantId,
      Array.isArray(body?.orderedIds) ? body!.orderedIds : [],
      Boolean(body?.saveAsDraft)
    );
    if (!body?.saveAsDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: list };
  }

  @Post('catalog/new-launches/publish')
  async publishAllNewLaunchDrafts(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { confirmIncompleteMappings?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const list = await taxonomyService.publishAllNewLaunchDrafts(tenantId, {
      confirmIncompleteMappings: Boolean(body?.confirmIncompleteMappings),
    });
    realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
    realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
    return { success: true, data: list };
  }

  @Post('catalog/reconcile-new-launches')
  reconcileNewLaunches(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const report = taxonomyService.reconcileNewLaunchesCollectionsSync(tenantId);
    realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
    return { success: true, data: report };
  }

  @Post('catalog/new-launches')
  async createNewLaunchCollection(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const created = await taxonomyService.createNewLaunchCollection(tenantId, body || {});
    if (!body?.saveAsDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: created };
  }

  @Patch('catalog/new-launches/:id')
  async updateNewLaunchCollection(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.updateNewLaunchCollection(tenantId, id, body || {});
    if (!body?.saveAsDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: updated };
  }

  @Post('catalog/new-launches/:id/mappings')
  async upsertNewLaunchMapping(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const updated = await taxonomyService.upsertNewLaunchMapping(tenantId, id, body || {});
    if (!body?.saveAsDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: updated };
  }

  @Delete('catalog/new-launches/:id/mappings/:mappingId')
  async removeNewLaunchMapping(
    @Param('id') id: string,
    @Param('mappingId') mappingId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('saveAsDraft') saveAsDraft?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const updated = await taxonomyService.removeNewLaunchMapping(tenantId, id, mappingId, isDraft);
    if (!isDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: updated };
  }

  @Post('catalog/new-launches/:id/publish')
  async publishOneNewLaunchCollection(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { confirmIncompleteMappings?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const published = await taxonomyService.publishNewLaunchCollection(tenantId, id, {
      confirmIncompleteMappings: Boolean(body?.confirmIncompleteMappings),
    });
    realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
    realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
    return { success: true, data: published };
  }

  @Post('catalog/new-launches/:id/unpublish')
  async unpublishOneNewLaunchCollection(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const unpublished = await taxonomyService.unpublishNewLaunchCollection(tenantId, id);
    realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
    realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
    return { success: true, data: unpublished };
  }

  @Delete('catalog/new-launches/:id')
  async deleteNewLaunchCollection(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('saveAsDraft') saveAsDraft?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const isDraft = saveAsDraft === 'true';
    const removed = await taxonomyService.deleteNewLaunchCollection(tenantId, id, isDraft);
    if (!isDraft) {
      realtimeBus.emitPublic('product.updated', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('taxonomy.published', { newLaunchesUpdated: true }, tenantId);
      realtimeBus.emitPublic('newLaunches.updated', { newLaunchesUpdated: true }, tenantId);
    }
    return { success: true, data: removed };
  }

  @Post('catalog/categories')
  async createCategory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; slug?: string; description?: string; parentId?: string; mainCategoryId?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    if (!body?.name?.trim()) throw new BadRequestException('Category name is required.');
    const mainId = body.mainCategoryId || body.parentId || 'mc-1';
    const cat = await taxonomyService.createChildCategory(tenantId, {
      mainCategoryId: mainId,
      name: body.name,
      slug: body.slug,
      description: body.description,
    });
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CATEGORY_CREATED',
      module: 'Catalog',
      entityType: 'ChildCategory',
      entityId: cat.id,
      details: `Created child category ${cat.name}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    return { success: true, data: cat };
  }

  @Post('catalog/brands')
  async createBrand(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; description?: string; logo?: string; featured?: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    if (!body?.name?.trim()) throw new BadRequestException('Brand name is required.');
    const slug = body.name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
    if (dbStore.brands.some((b: any) => b.slug === slug)) {
      throw new BadRequestException(`Brand "${body.name.trim()}" already exists.`);
    }
    const brand: any = {
      id: `brd-${Date.now()}`,
      tenantId,
      name: body.name.trim(),
      slug,
      logo: body.logo?.trim() || '',
      description: body.description?.trim() || 'Verified Buildora Partner Brand',
      categories: [],
      featured: body.featured !== false,
      isActive: true,
    };
    dbStore.brands.push(brand);
    await platformPersistenceService.upsert(CatalogBrandModel, brand);
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'BRAND_CREATED',
      module: 'Catalog',
      entityType: 'Brand',
      entityId: brand.id,
      details: `Added verified brand ${brand.name}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    realtimeBus.emitPublic('taxonomy.published', { brandUpdated: true }, tenantId);
    return { success: true, data: brand };
  }

  @Patch('catalog/brands/:id')
  async updateBrand(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; description?: string; logo?: string; featured?: boolean; isActive?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const brand = dbStore.brands.find((b) => b.id === id) as any;
    if (!brand) throw new NotFoundException('Brand not found.');
    if (body?.name !== undefined && body.name.trim()) {
      brand.name = body.name.trim();
      brand.slug = body.name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
    }
    if (body?.description !== undefined) brand.description = body.description;
    if (body?.logo !== undefined) brand.logo = body.logo;
    if (body?.featured !== undefined) brand.featured = Boolean(body.featured);
    if (body?.isActive !== undefined) brand.isActive = Boolean(body.isActive);
    await platformPersistenceService.upsert(CatalogBrandModel, brand);
    realtimeBus.emitPublic('taxonomy.published', { brandUpdated: true }, tenantId);
    return { success: true, data: brand };
  }

  @Delete('catalog/brands/:id')
  async deleteBrand(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const idx = dbStore.brands.findIndex((b) => b.id === id);
    if (idx < 0) throw new NotFoundException('Brand not found.');
    dbStore.brands.splice(idx, 1);
    await platformPersistenceService.remove(CatalogBrandModel, id);
    realtimeBus.emitPublic('taxonomy.published', { brandUpdated: true }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  @Post('catalog/attributes')
  async createAttribute(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; categoryName?: string; values?: string[]; isRequired?: boolean; isFilterable?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    if (!body?.name?.trim()) throw new BadRequestException('Attribute name required.');
    const attr = {
      id: `attr-${Date.now()}`,
      tenantId,
      name: body.name.trim(),
      code: body.name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '_'),
      categoryName: body.categoryName || 'General',
      values: body.values || [],
      isRequired: Boolean(body.isRequired),
      isFilterable: body.isFilterable !== false,
    };
    companyAdminDataService.attributes.push(attr);
    await platformPersistenceService.upsert(CatalogAttributeModel, attr);
    realtimeBus.emitPublic('filters.updated', { attributeId: attr.id }, tenantId);
    return { success: true, data: attr };
  }

  @Patch('catalog/attributes/:id')
  async updateAttribute(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; categoryName?: string; values?: string[]; isRequired?: boolean; isFilterable?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const attr = companyAdminDataService.attributes.find((a) => a.id === id && a.tenantId === tenantId);
    if (!attr) throw new NotFoundException('Attribute not found.');
    if (body?.name !== undefined && body.name.trim()) {
      attr.name = body.name.trim();
      attr.code = body.name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '_');
    }
    if (body?.categoryName !== undefined) attr.categoryName = body.categoryName;
    if (body?.values !== undefined) attr.values = body.values;
    if (body?.isRequired !== undefined) attr.isRequired = Boolean(body.isRequired);
    if (body?.isFilterable !== undefined) attr.isFilterable = Boolean(body.isFilterable);
    await platformPersistenceService.upsert(CatalogAttributeModel, attr);
    realtimeBus.emitPublic('filters.updated', { attributeId: attr.id }, tenantId);
    return { success: true, data: attr };
  }

  @Delete('catalog/attributes/:id')
  async deleteAttribute(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'products:manage', headerTenantId);
    const idx = companyAdminDataService.attributes.findIndex((a) => a.id === id && a.tenantId === tenantId);
    if (idx < 0) throw new NotFoundException('Attribute not found.');
    companyAdminDataService.attributes.splice(idx, 1);
    await platformPersistenceService.remove(CatalogAttributeModel, id);
    realtimeBus.emitPublic('filters.updated', { deletedAttributeId: id }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  // ==================== 4. INVENTORY & WAREHOUSES ====================

  @Get('inventory')
  getInventory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('filter') filter?: string,
    @Query('search') search?: string,
    @Query('warehouseId') warehouseId?: string,
    @Query('vendorId') vendorId?: string,
    @Query('movementType') movementType?: string,
    @Query('referenceNumber') referenceNumber?: string,
    @Query('from') fromDate?: string,
    @Query('to') toDate?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'inventory:read', headerTenantId);
    const allItems = companyAdminDataService.getTenantProducts(tenantId);
    let items = [...allItems];
    const warehouses = companyAdminDataService.getTenantWarehouses(tenantId);
    let movements = companyAdminDataService.getTenantStockMovements(tenantId);

    if (filter === 'LOW_STOCK') {
      items = items.filter((i) => i.stockHealth === 'LOW_STOCK');
    } else if (filter === 'OUT_OF_STOCK') {
      items = items.filter((i) => i.stockHealth === 'OUT_OF_STOCK');
    } else if (filter === 'RESERVED') {
      items = items.filter((i) => (i.reservedStock || 0) > 0);
    } else if (filter === 'HEALTHY') {
      items = items.filter((i) => i.stockHealth === 'HEALTHY');
    }
    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      items = items.filter(
        (i) =>
          i.name?.toLowerCase().includes(q) ||
          i.sku?.toLowerCase().includes(q) ||
          i.vendorName?.toLowerCase().includes(q)
      );
      movements = movements.filter(
        (m) =>
          m.productName?.toLowerCase().includes(q) ||
          m.sku?.toLowerCase().includes(q) ||
          m.referenceNumber?.toLowerCase().includes(q) ||
          m.reason?.toLowerCase().includes(q)
      );
    }
    if (warehouseId && warehouseId !== 'ALL') {
      movements = movements.filter((m) => m.warehouseId === warehouseId);
    }
    if (vendorId && vendorId !== 'ALL') {
      movements = movements.filter((m) => m.vendorId === vendorId);
    }
    if (movementType && movementType !== 'ALL') {
      movements = movements.filter((m) => String(m.type || '').toUpperCase() === movementType);
    }
    if (referenceNumber && referenceNumber.trim()) {
      const rq = referenceNumber.trim().toLowerCase();
      movements = movements.filter((m) =>
        String(m.referenceNumber || m.id || '').toLowerCase().includes(rq)
      );
    }
    if (fromDate) {
      const fromTs = new Date(fromDate).getTime();
      if (!Number.isNaN(fromTs)) {
        movements = movements.filter((m) => new Date(m.createdAt || 0).getTime() >= fromTs);
      }
    }
    if (toDate) {
      const toTs = new Date(toDate).getTime() + 86400000 - 1;
      if (!Number.isNaN(toTs)) {
        movements = movements.filter((m) => new Date(m.createdAt || 0).getTime() <= toTs);
      }
    }

    const summary = {
      totalProducts: allItems.length,
      totalAvailableStock: allItems.reduce((s, p) => s + Number(p.availableStock || 0), 0),
      lowStockCount: allItems.filter((p) => p.stockHealth === 'LOW_STOCK').length,
      outOfStockCount: allItems.filter((p) => p.stockHealth === 'OUT_OF_STOCK').length,
      reservedStockUnits: allItems.reduce((s, p) => s + Number(p.reservedStock || 0), 0),
      reservedProductsCount: allItems.filter((p) => Number(p.reservedStock || 0) > 0).length,
    };

    return {
      success: true,
      data: {
        summary,
        items,
        warehouses,
        movements: movements.slice(0, 200),
      },
    };
  }

  @Post('inventory/adjust')
  async adjustInventory(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      productId: string;
      adjustmentType: 'ADD' | 'SUBTRACT' | 'SET' | 'RESERVE' | 'RELEASE' | 'RETURN';
      quantity: number;
      reason?: string;
      remarks?: string;
      warehouseId?: string;
      referenceNumber?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'inventory:manage', headerTenantId);
    const qty = Number(body?.quantity);
    if (!body?.productId || Number.isNaN(qty) || !Number.isFinite(qty) || qty < 0) {
      throw new BadRequestException('Valid productId and non-negative quantity are required.');
    }
    if (body.adjustmentType !== 'SET' && qty <= 0) {
      throw new BadRequestException('Adjustment quantity must be greater than zero.');
    }

    const { product } = this.findTenantProduct(tenantId, body.productId);
    const tenantWarehouses = companyAdminDataService.getTenantWarehouses(tenantId);
    const prevAllocations = companyAdminDataService.resolveProductWarehouseAllocations(
      product,
      tenantWarehouses
    );

    let resolvedWh: any = null;
    if (body.warehouseId) {
      resolvedWh = tenantWarehouses.find((w: any) => w.id === body.warehouseId);
      if (!resolvedWh) {
        throw new BadRequestException('Selected warehouse was not found in this company tenant.');
      }
    } else {
      const firstAlloc = prevAllocations.find((a) => a.warehouseId !== 'unassigned');
      resolvedWh =
        (firstAlloc && tenantWarehouses.find((w: any) => w.id === firstAlloc.warehouseId)) ||
        tenantWarehouses.find(
          (w: any) =>
            (Array.isArray(w.assignedVendorIds) && w.assignedVendorIds.includes(product.vendorId)) ||
            w.vendorId === product.vendorId
        ) ||
        tenantWarehouses[0];
    }

    const warehouseId = resolvedWh?.id || 'wh-1';
    const warehouseName = resolvedWh?.name || 'Central Hub';

    // Reconstruct deterministic physical + reserved maps per warehouse without double-counting
    const currentWhMap: Record<string, number> = {};
    const currentResMap: Record<string, number> = {};
    for (const a of prevAllocations) {
      const targetId = a.warehouseId === 'unassigned' ? warehouseId : a.warehouseId;
      currentWhMap[targetId] = (currentWhMap[targetId] || 0) + a.physicalQty;
      currentResMap[targetId] = (currentResMap[targetId] || 0) + a.reservedQty;
    }
    if (currentWhMap[warehouseId] === undefined) currentWhMap[warehouseId] = 0;
    if (currentResMap[warehouseId] === undefined) currentResMap[warehouseId] = 0;

    const prevWhQty = currentWhMap[warehouseId];
    const prevWhRes = currentResMap[warehouseId];
    const prevTotalStock = Object.values(currentWhMap).reduce((s, n) => s + n, 0);
    const prevTotalReserved = Math.max(0, Number(product.reservedStock ?? 0));

    let nextWhQty = prevWhQty;
    let nextWhRes = prevWhRes;
    let nextTotalStock = prevTotalStock;
    let nextTotalReserved = prevTotalReserved;
    let movementType: string = 'ADJUSTMENT';
    let autoPrefix = '';

    if (body.adjustmentType === 'ADD' || body.adjustmentType === 'RETURN') {
      nextWhQty = prevWhQty + qty;
      nextTotalStock = prevTotalStock + qty;
      movementType = body.adjustmentType === 'RETURN' ? 'RETURN' : 'INWARD';
    } else if (body.adjustmentType === 'SUBTRACT') {
      if (qty > prevWhQty) {
        throw new BadRequestException(
          `Cannot reduce ${qty} units from ${warehouseName} (current physical stock: ${prevWhQty}). Negative stock is not permitted.`
        );
      }
      if (prevWhQty - qty < prevWhRes) {
        throw new BadRequestException(
          `Cannot reduce stock at ${warehouseName} below reserved quantity (${prevWhRes}).`
        );
      }
      nextWhQty = prevWhQty - qty;
      nextTotalStock = prevTotalStock - qty;
      movementType = 'OUTWARD';
    } else if (body.adjustmentType === 'SET') {
      if (qty < prevWhRes) {
        throw new BadRequestException(
          `Cannot set stock at ${warehouseName} to ${qty} below active reserved quantity (${prevWhRes}).`
        );
      }
      nextWhQty = qty;
      nextTotalStock = prevTotalStock + (qty - prevWhQty);
      movementType = 'ADJUSTMENT';
    } else if (body.adjustmentType === 'RESERVE') {
      const whAvailable = Math.max(0, prevWhQty - prevWhRes);
      if (qty > whAvailable) {
        throw new BadRequestException(
          `Cannot reserve ${qty} units at ${warehouseName}. Only ${whAvailable} available units.`
        );
      }
      nextWhRes = prevWhRes + qty;
      nextTotalReserved = prevTotalReserved + qty;
      movementType = 'ADJUSTMENT';
      autoPrefix = `Stock reserved (${qty} units) `;
    } else if (body.adjustmentType === 'RELEASE') {
      const releasable = Math.max(0, Math.min(prevWhRes, prevTotalReserved));
      if (qty > prevTotalReserved || (prevWhRes > 0 && qty > releasable)) {
        throw new BadRequestException(
          `Cannot release ${qty} units; reserved quantity is ${prevWhRes || prevTotalReserved}.`
        );
      }
      nextWhRes = Math.max(0, prevWhRes - qty);
      nextTotalReserved = Math.max(0, prevTotalReserved - qty);
      movementType = 'RETURN';
      autoPrefix = `Reserved stock released (${qty} units) `;
    } else {
      throw new BadRequestException(
        'Invalid adjustmentType. Allowed: ADD, SUBTRACT, SET, RESERVE, RELEASE, RETURN.'
      );
    }

    if (nextTotalStock < 0 || nextTotalReserved < 0 || nextTotalStock < nextTotalReserved) {
      throw new BadRequestException('Resulting stock or reservation invariant failed.');
    }

    currentWhMap[warehouseId] = nextWhQty;
    currentResMap[warehouseId] = nextWhRes;
    product.warehouseStocks = currentWhMap;
    product.warehouseReservedStocks = currentResMap;

    const availableStock = Math.max(0, nextTotalStock - nextTotalReserved);
    product.stock = nextTotalStock;
    product.stockCount = nextTotalStock;
    product.reservedStock = nextTotalReserved;
    product.inStock = availableStock > 0;
    product.updatedAt = new Date().toISOString();
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    const cp = dbStore.products.find((p) => p.id === product.id || p.sku === product.sku);
    if (cp) {
      cp.stockCount = nextTotalStock;
      (cp as any).reservedStock = nextTotalReserved;
      cp.inStock = availableStock > 0;
    }

    const cleanReason =
      String(body.reason || '').trim() || `Company Admin adjustment (${body.adjustmentType})`;
    const cleanRemarks = String(body.remarks || '').trim();
    const combinedReason = `${autoPrefix}${cleanRemarks ? `${cleanReason} — ${cleanRemarks}` : cleanReason}`;

    const isReservationOp = body.adjustmentType === 'RESERVE' || body.adjustmentType === 'RELEASE';
    const movement: any = {
      id: `stk-${Date.now()}-${Math.floor(100 + Math.random() * 900)}`,
      vendorId: product.vendorId || DEFAULT_VENDOR_ID,
      productId: product.id,
      productName: product.name,
      sku: product.sku,
      warehouseId,
      warehouseName,
      type: movementType,
      quantityDelta: isReservationOp ? 0 : nextWhQty - prevWhQty,
      quantityBefore: isReservationOp ? prevWhRes : prevWhQty,
      quantityAfter: isReservationOp ? nextWhRes : nextWhQty,
      reason: combinedReason,
      remarks: cleanRemarks || undefined,
      referenceNumber:
        String(body.referenceNumber || '').trim() || `ADM-ADJ-${Date.now().toString().slice(-6)}`,
      performedBy: admin.email,
      createdAt: new Date().toISOString(),
    };
    vendorStockMovements.unshift(movement);
    await platformPersistenceService.upsert(PlatformStockMovementModel, movement);

    const threshold = Number(product.lowStockThreshold ?? 25);
    if (availableStock <= threshold && product.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: product.vendorId,
        type: 'STOCK',
        title: availableStock === 0 ? `Out of Stock: ${product.name}` : `Low Stock Alert: ${product.name}`,
        message: `Available stock is ${availableStock} units (threshold: ${threshold}).`,
        severity: availableStock === 0 ? 'CRITICAL' : 'WARNING',
        actionUrl: '/inventory',
        metadata: { productId: product.id, stockCount: nextTotalStock, availableStock },
      });
    }

    realtimeBus.emitPublic(
      'inventory.updated',
      {
        productId: product.id,
        sku: product.sku,
        stockCount: nextTotalStock,
        availableStock,
        reservedStock: nextTotalReserved,
        inStock: availableStock > 0,
      },
      tenantId
    );
    if (product.vendorId) {
      realtimeBus.emitVendorAndAdmin(
        product.vendorId,
        'inventory.updated',
        { productId: product.id, sku: product.sku, stockCount: nextTotalStock, availableStock, movement },
        tenantId
      );
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'STOCK_ADJUSTED',
      module: 'Inventory',
      entityType: 'Product',
      entityId: product.id,
      details: `${product.sku} @ ${warehouseName}: ${prevWhQty} -> ${nextWhQty} (${combinedReason}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: { product, movement } };
  }

  @Post('warehouses/transfer')
  async transferWarehouseStock(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      productId: string;
      fromWarehouseId: string;
      toWarehouseId: string;
      quantity: number;
      reason?: string;
      remarks?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'inventory:manage', headerTenantId);
    const qty = Number(body?.quantity);
    if (!body?.productId || !body?.fromWarehouseId || !body?.toWarehouseId || !Number.isFinite(qty) || qty <= 0) {
      throw new BadRequestException('productId, fromWarehouseId, toWarehouseId, and positive quantity are required.');
    }
    if (body.fromWarehouseId === body.toWarehouseId) {
      throw new BadRequestException('Source and destination warehouses must be different.');
    }

    const { product } = this.findTenantProduct(tenantId, body.productId);
    const tenantWarehouses = companyAdminDataService.getTenantWarehouses(tenantId);
    const fromWh = tenantWarehouses.find((w: any) => w.id === body.fromWarehouseId);
    const toWh = tenantWarehouses.find((w: any) => w.id === body.toWarehouseId);
    if (!fromWh || !toWh) {
      throw new BadRequestException('Both source and destination warehouses must belong to this company tenant.');
    }
    if (toWh.isActive === false) {
      throw new BadRequestException('Destination warehouse is inactive.');
    }

    const allocations = companyAdminDataService.resolveProductWarehouseAllocations(product, tenantWarehouses);
    const whMap: Record<string, number> = {};
    const resMap: Record<string, number> = {};
    for (const a of allocations) {
      if (a.warehouseId !== 'unassigned') {
        whMap[a.warehouseId] = a.physicalQty;
        resMap[a.warehouseId] = a.reservedQty;
      }
    }

    const fromPhysical = Number(whMap[fromWh.id] || 0);
    const fromReserved = Number(resMap[fromWh.id] || 0);
    const fromAvailable = Math.max(0, fromPhysical - fromReserved);
    if (qty > fromAvailable) {
      throw new BadRequestException(
        `Cannot transfer ${qty} units from ${fromWh.name}. Only ${fromAvailable} available units (reserved: ${fromReserved}).`
      );
    }

    const toPhysical = Number(whMap[toWh.id] || 0);
    whMap[fromWh.id] = fromPhysical - qty;
    whMap[toWh.id] = toPhysical + qty;
    product.warehouseStocks = whMap;
    product.warehouseReservedStocks = resMap;

    const totalStock = Object.values(whMap).reduce((s, n) => s + n, 0);
    const totalReserved = Math.max(0, Number(product.reservedStock || 0));
    product.stock = totalStock;
    product.stockCount = totalStock;
    product.inStock = Math.max(0, totalStock - totalReserved) > 0;
    product.updatedAt = new Date().toISOString();
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);

    const refNo = `TRF-${Date.now().toString().slice(-6)}`;
    const nowIso = new Date().toISOString();
    const note = [String(body.reason || 'Inter-warehouse stock transfer').trim(), body.remarks]
      .filter(Boolean)
      .join(' — ');

    const outMove: any = {
      id: `stk-${Date.now()}-out`,
      vendorId: product.vendorId || DEFAULT_VENDOR_ID,
      productId: product.id,
      productName: product.name,
      sku: product.sku,
      warehouseId: fromWh.id,
      warehouseName: fromWh.name,
      type: 'TRANSFER',
      quantityDelta: -qty,
      quantityBefore: fromPhysical,
      quantityAfter: whMap[fromWh.id],
      reason: `Transfer out to ${toWh.name}: ${note}`,
      referenceNumber: refNo,
      performedBy: admin.email,
      createdAt: nowIso,
    };
    const inMove: any = {
      id: `stk-${Date.now()}-in`,
      vendorId: product.vendorId || DEFAULT_VENDOR_ID,
      productId: product.id,
      productName: product.name,
      sku: product.sku,
      warehouseId: toWh.id,
      warehouseName: toWh.name,
      type: 'TRANSFER',
      quantityDelta: qty,
      quantityBefore: toPhysical,
      quantityAfter: whMap[toWh.id],
      reason: `Transfer in from ${fromWh.name}: ${note}`,
      referenceNumber: refNo,
      performedBy: admin.email,
      createdAt: nowIso,
    };
    vendorStockMovements.unshift(inMove, outMove);
    await Promise.all([
      platformPersistenceService.upsert(PlatformStockMovementModel, outMove),
      platformPersistenceService.upsert(PlatformStockMovementModel, inMove),
    ]);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'STOCK_TRANSFERRED',
      module: 'Warehouses',
      entityType: 'Product',
      entityId: product.id,
      details: `Transferred ${qty} unit(s) of ${product.sku} from ${fromWh.name} to ${toWh.name} (${refNo}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (product.vendorId) {
      realtimeBus.emitVendorAndAdmin(
        product.vendorId,
        'inventory.updated',
        { productId: product.id, sku: product.sku, transferRef: refNo, fromWarehouseId: fromWh.id, toWarehouseId: toWh.id },
        tenantId
      );
    }

    return { success: true, data: { product, transferRef: refNo, movements: [outMove, inMove] } };
  }

  @Get('warehouses')
  listWarehouses(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('search') search?: string,
    @Query('vendorId') vendorId?: string,
    @Query('city') city?: string,
    @Query('state') state?: string,
    @Query('status') status?: string,
    @Query('includeLegacy') includeLegacy?: string,
    @Query('includeMeta') includeMeta?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    const result = companyAdminDataService.getWarehouseDirectory(tenantId, {
      search,
      vendorId,
      city,
      state,
      status,
      includeLegacy: includeLegacy === '1',
    });
    if (includeMeta === '1') {
      return { success: true, data: result };
    }
    return { success: true, data: result.warehouses };
  }

  @Get('warehouses/:id')
  getWarehouseDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('filter') filter?: string,
    @Query('search') search?: string,
    @Query('vendorId') vendorId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    const detail = companyAdminDataService.getWarehouseDetail(tenantId, id, {
      filter,
      search,
      vendorId,
    });
    if (!detail) {
      throw new NotFoundException('Warehouse not found in this company.');
    }
    return { success: true, data: detail };
  }

  @Post('warehouses')
  createWarehouse(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    throw new ForbiddenException(
      'Company Admin Warehouse Directory is strictly read-only. Vendors register and manage their own warehouses via the Vendor Portal.'
    );
  }

  @Patch('warehouses/:id/status')
  async updateVendorWarehouseStatus(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    throw new ForbiddenException(
      'Company Admin Warehouse Directory is strictly read-only. Vendor warehouse activation/deactivation is managed exclusively by the owning vendor.'
    );
  }

  @Patch('warehouses/:id')
  async updateWarehouse(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    throw new ForbiddenException(
      'Company Admin Warehouse Directory is strictly read-only. Vendor warehouses cannot be modified by Company Admin.'
    );
  }

  @Delete('warehouses/:id')
  async deleteWarehouse(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    this.requireAdmin(authHeader, 'warehouses:read', headerTenantId);
    throw new ForbiddenException(
      'Company Admin Warehouse Directory is strictly read-only. Vendor warehouse records cannot be deleted by Company Admin.'
    );
  }

  // ==================== 5. ORDERS & RETURNS ====================

  @Post('orders/backfill-customer-names')
  async backfillOrderCustomerNames(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    this.requireAdmin(authHeader, 'orders:manage', headerTenantId);
    const report = await companyAdminDataService.backfillHistoricalOrderCustomerNames();
    return {
      success: true,
      data: report,
    };
  }

  @Get('orders')
  listOrders(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('status') status?: string,
    @Query('search') search?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'orders:read', headerTenantId);
    let orders = companyAdminDataService.getTenantOrders(tenantId).map((o: any) => {
      const splits = vendorOrders
        .filter((vo) => vo.orderNumber === o.orderNumber)
        .map((vo: any) => {
          const rec = vendorRecords.get(vo.vendorId);
          return {
            vendorOrderId: vo.id,
            vendorId: vo.vendorId,
            vendorName: rec?.storeName || rec?.businessInfo?.businessName || vo.vendorId,
            status: vo.status,
            items: vo.items || [],
            packingDetails: vo.packingDetails,
            hasShortage: vo.hasShortage,
          };
        });
      const shipments = fulfilmentLifecycleService.getOrderShipments(o.orderNumber);
      const invoices = gstInvoiceService.getOrderInvoices(o.orderNumber, o.id);
      return {
        ...o,
        vendorSplits: splits,
        shipments,
        invoices,
      };
    });

    const exceptions = fulfilmentLifecycleService.detectOrderExceptions(tenantId);
    const exceptionOrderSet = new Set(exceptions.map((e) => e.orderNumber));

    if (status && status !== 'ALL') {
      const st = status.toUpperCase();
      if (st === 'EXCEPTIONS' || st === 'FAILED_DELAYED') {
        orders = orders.filter(
          (o) =>
            exceptionOrderSet.has(o.orderNumber) ||
            ['FAILED_ATTEMPT', 'DELIVERY_DELAYED'].includes(String(o.status).toUpperCase())
        );
      } else {
        orders = orders.filter((o) => String(o.status).toUpperCase() === st);
      }
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      orders = orders.filter((o: any) => {
        const hay = [
          o.orderNumber,
          o.id,
          o.customerName,
          o.customerPhone,
          o.customerEmail,
          o.gstin,
          o.deliveryAddress?.city,
          o.deliveryAddress?.pincode,
          ...(o.items || []).flatMap((i: any) => [i.name, i.sku, i.hsnCode]),
          ...(o.vendorSplits || []).map((v: any) => v.vendorName),
          ...(o.invoices || []).map((inv: any) => inv.invoiceNumber),
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();
        return hay.includes(q);
      });
    }
    return { success: true, data: orders };
  }

  @Get('orders/kpis')
  getOrdersKpisAndExceptions(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'orders:read', headerTenantId);
    const all = companyAdminDataService.getTenantOrders(tenantId);
    const exceptions = fulfilmentLifecycleService.detectOrderExceptions(tenantId);
    const byStatus: Record<string, number> = {};
    for (const o of all) {
      const st = String(o.status || 'ORDER_PLACED').toUpperCase();
      byStatus[st] = (byStatus[st] || 0) + 1;
    }
    return {
      success: true,
      data: {
        totalOrders: all.length,
        pendingAcceptance: (byStatus['ORDER_PLACED'] || 0) + (byStatus['PAYMENT_VERIFIED'] || 0) + (byStatus['PARTIALLY_ACCEPTED'] || 0),
        pickingPacking: (byStatus['PICKING_IN_PROGRESS'] || 0) + (byStatus['PACKING_IN_PROGRESS'] || 0),
        readyForDispatch: byStatus['READY_FOR_DISPATCH'] || 0,
        inTransit: (byStatus['DISPATCHED'] || 0) + (byStatus['IN_TRANSIT'] || 0) + (byStatus['OUT_FOR_DELIVERY'] || 0) + (byStatus['PARTIALLY_DISPATCHED'] || 0),
        deliveredCompleted: (byStatus['DELIVERED'] || 0) + (byStatus['COMPLETED'] || 0) + (byStatus['PARTIALLY_DELIVERED'] || 0),
        cancelledRejected: (byStatus['CANCELLED'] || 0) + (byStatus['REJECTED'] || 0),
        exceptionsCount: exceptions.length,
        byStatus,
        exceptions,
        vehicleCapacitySpecs: VEHICLE_CAPACITY_SPECS,
      },
    };
  }

  @Get('orders/:id')
  getOrderDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'orders:read', headerTenantId);
    const all = companyAdminDataService.getTenantOrders(tenantId);
    const order = all.find((o) => o.id === id || o.orderNumber === id) as any;
    if (!order) {
      const foreign = companyAdminDataService.tenantOrders.find((o) => o.id === id);
      if (foreign && foreign.tenantId !== tenantId) {
        throw new ForbiddenException('Tenant isolation violation: Order belongs to another company.');
      }
      throw new NotFoundException('Order not found.');
    }
    const shipments = fulfilmentLifecycleService.getOrderShipments(order.orderNumber);
    const invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    const splits = vendorOrders
      .filter((vo) => vo.orderNumber === order.orderNumber)
      .map((vo: any) => {
        const rec = vendorRecords.get(vo.vendorId);
        return {
          vendorOrderId: vo.id,
          vendorId: vo.vendorId,
          vendorName: rec?.storeName || rec?.businessInfo?.businessName || vo.vendorId,
          vendorGstin: rec?.businessInfo?.gstin,
          status: vo.status,
          items: vo.items || [],
          packingDetails: vo.packingDetails,
          hasShortage: vo.hasShortage,
          shortageReport: vo.shortageReport || [],
          statusHistory: vo.statusHistory || [],
          shipment: shipments.find((s) => s.vendorOrderId === vo.id) || null,
          invoice: invoices.find((inv) => inv.vendorOrderId === vo.id || inv.vendorId === vo.vendorId) || null,
        };
      });
    const exceptions = fulfilmentLifecycleService
      .detectOrderExceptions(tenantId)
      .filter((e) => e.orderNumber === order.orderNumber);
    return {
      success: true,
      data: {
        ...order,
        vendorSplits: splits,
        shipments,
        invoices,
        exceptions,
        vehicleCapacitySpecs: VEHICLE_CAPACITY_SPECS,
      },
    };
  }

  @Get('orders/:id/invoices/:invoiceId/pdf')
  async downloadAdminOrderInvoicePdf(
    @Param('id') id: string,
    @Param('invoiceId') invoiceId: string,
    @Res() res: Response,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'orders:read', headerTenantId);
    const order = companyAdminDataService
      .getTenantOrders(tenantId)
      .find((o) => o.id === id || o.orderNumber === id) as any;
    if (!order) throw new NotFoundException('Order not found.');
    let invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    if (invoices.length === 0) {
      const splits = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
      for (const vo of splits) {
        await gstInvoiceService.buildVendorGstInvoice(vo as any, order);
      }
      invoices = gstInvoiceService.getOrderInvoices(order.orderNumber, order.id);
    }
    const invoice =
      invoices.find((i) => i.id === invoiceId || i.invoiceNumber === invoiceId) ||
      invoices[0];
    if (!invoice) throw new NotFoundException('Invoice not found.');
    const pdfBuf = await gstInvoiceService.renderGstInvoicePdfBuffer(invoice);
    res.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${invoice.invoiceNumber}.pdf"`,
      'Content-Length': pdfBuf.length,
    });
    res.end(pdfBuf);
  }

  @Patch('orders/:id/status')
  async updateOrderStatus(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status: string; note?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'orders:manage', headerTenantId);
    if (!body?.status) throw new BadRequestException('New order status is required.');

    const target = companyAdminDataService
      .getTenantOrders(tenantId)
      .find((o) => o.id === id || o.orderNumber === id);
    if (!target) throw new NotFoundException('Order not found in your company.');

    const nextStatus = body.status.toUpperCase();
    const nowIso = new Date().toISOString();

    for (const o of dbStore.orders) {
      if ((o.id === id || o.orderNumber === id || o.orderNumber === target.orderNumber) && tenantId === DEFAULT_TENANT_ID) {
        (o as any).status = nextStatus;
        (o as any).updatedAt = nowIso;
        if (!Array.isArray(o.timeline)) o.timeline = [];
        o.timeline.push({
          status: nextStatus as any,
          title: `Admin updated: ${nextStatus.replace(/_/g, ' ')}`,
          description: body.note || `Order marked ${nextStatus} by ${admin.name}`,
          timestamp: nowIso,
          completed: true,
        });
        await platformPersistenceService.upsert(PlatformOrderModel, o);
        if ((o as any).customerId) {
          await platformNotificationService.dispatch({
            tenantId,
            recipientRole: 'CUSTOMER',
            recipientId: (o as any).customerId,
            type: 'ORDER',
            title: `Order #${o.orderNumber} Updated`,
            message: body.note || `Your order is now ${nextStatus.replace(/_/g, ' ')}.`,
            severity: 'INFO',
            actionUrl: `/orders/${o.orderNumber}`,
          });
          realtimeBus.emitToCustomer(
            (o as any).customerId,
            'order.status.updated',
            { orderNumber: o.orderNumber, status: nextStatus, order: o },
            tenantId
          );
        }
      }
    }
    for (const vo of vendorOrders) {
      if ((vo.id === id || vo.orderNumber === id || vo.orderNumber === target.orderNumber) && tenantId === DEFAULT_TENANT_ID) {
        (vo as any).status = nextStatus;
        (vo as any).updatedAt = nowIso;
        if (nextStatus === 'CANCELLED' || nextStatus === 'REJECTED') {
          (vo as any).paymentStatus = resolvePaymentStatusOnOrderCancel(vo as any);
        }
        if (!Array.isArray(vo.timeline)) vo.timeline = [];
        vo.timeline.push({
          status: nextStatus as any,
          title: `Admin override: ${nextStatus}`,
          description: body.note || `Updated by Company Admin (${admin.email})`,
          timestamp: nowIso,
        });
        await platformPersistenceService.upsert(PlatformOrderModel, vo);
        realtimeBus.emitToVendor(vo.vendorId, 'order.status.updated', {
          orderId: vo.id,
          orderNumber: vo.orderNumber,
          status: nextStatus,
        }, tenantId);
        if (nextStatus === 'CANCELLED' || nextStatus === 'REJECTED') {
          await deliveryDispatchOfferService.handleOrderCancelled(
            vo,
            body.note || `Order marked ${nextStatus} by Admin`
          );
        }
      }
    }
    for (const to of companyAdminDataService.tenantOrders) {
      if (to.tenantId === tenantId && (to.id === id || to.orderNumber === id)) {
        to.status = nextStatus;
        to.updatedAt = nowIso;
      }
    }

    if (nextStatus === 'CANCELLED') {
      const custOrd = dbStore.orders.find(
        (o) => o.id === id || o.orderNumber === id || o.orderNumber === target.orderNumber
      );
      if (custOrd) {
        (custOrd as any).paymentStatus = resolvePaymentStatusOnOrderCancel(custOrd as any);
        await platformPersistenceService.upsert(PlatformOrderModel, custOrd);
        await orderSyncService.releaseOrderStock(custOrd, `Cancelled by Admin (${admin.email})`);
      }
    }

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'ORDER_STATUS_UPDATED',
      module: 'Orders',
      entityType: 'Order',
      entityId: target.id,
      details: `Order ${target.orderNumber || target.id} moved to ${nextStatus}. ${body.note || ''}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    realtimeBus.emitToAdmin('order.status.updated', { orderNumber: target.orderNumber || target.id, status: nextStatus }, tenantId);

    return { success: true, data: { ...target, status: nextStatus } };
  }

  @Get('returns')
  listReturns(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'orders:read', headerTenantId);
    return { success: true, data: companyAdminDataService.getTenantReturns(tenantId) };
  }

  @Patch('returns/:id')
  async reviewReturn(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status: 'APPROVED' | 'REJECTED' | 'REFUNDED'; resolutionNote?: string; restockDecision?: boolean },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'orders:manage', headerTenantId);
    const tenantVendorIds = new Set(
      companyAdminDataService.getTenantVendors(tenantId).map((v) => v.id)
    );
    const ret = vendorReturns.find((r) => r.id === id) as any;
    if (!ret || !tenantVendorIds.has(ret.vendorId)) {
      throw new NotFoundException('Return request not found in this tenant.');
    }
    ret.status = body?.status || 'APPROVED';
    ret.adminNote = body?.resolutionNote || '';
    ret.resolvedAt = new Date().toISOString();
    await platformPersistenceService.upsert(PlatformReturnModel, ret);

    await platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: ret.vendorId,
      type: 'ORDER',
      title: `Return #${ret.id} ${ret.status}`,
      message: body?.resolutionNote || `Company Admin marked return for order #${ret.orderNumber} as ${ret.status}.`,
      severity: ret.status === 'REJECTED' ? 'WARNING' : 'INFO',
      actionUrl: '/returns',
    });
    if (ret.customerId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'CUSTOMER',
        recipientId: ret.customerId,
        type: 'ORDER',
        title: `Return ${ret.status}: #${ret.orderNumber}`,
        message: body?.resolutionNote || `Your return request status was updated to ${ret.status}.`,
        severity: 'INFO',
        actionUrl: `/orders/${ret.orderNumber}`,
      });
    }
    realtimeBus.emitVendorAndAdmin(ret.vendorId, 'order.status.updated', { returnId: ret.id, status: ret.status }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'RETURN_REVIEWED',
      module: 'Orders',
      entityType: 'Return',
      entityId: ret.id,
      details: `Return ${ret.id} set to ${ret.status}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: ret };
  }

  // ==================== 7. PRICING & PROMOTIONS ====================

  @Get('pricing-promotions')
  getPricingPromotions(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:read', headerTenantId);
    const products = companyAdminDataService.getTenantProducts(tenantId);
    const { coupons, promotions } = companyAdminDataService.getTenantPromotions(tenantId);
    return {
      success: true,
      data: {
        productsWithBulkPricing: products.filter(
          (p) => Array.isArray(p.bulkPricing) && p.bulkPricing.length > 0
        ),
        discountedProducts: products.filter((p) => p.mrp > p.sellingPrice),
        coupons,
        vendorPromotions: promotions,
      },
    };
  }

  @Post('coupons')
  async createCoupon(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      code: string;
      type?: 'PERCENTAGE' | 'FIXED';
      discountType?: 'PERCENTAGE' | 'FIXED';
      value?: number;
      discountValue?: number;
      minOrderValue?: number;
      maxDiscount?: number;
      expiryDate?: string;
      usageLimit?: number;
      description?: string;
      isActive?: boolean;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    const val = Number(body?.value ?? body?.discountValue);
    if (!body?.code?.trim() || Number.isNaN(val) || val <= 0) {
      throw new BadRequestException('Coupon code and positive numeric value are required.');
    }
    const cleanCode = body.code.trim().toUpperCase();
    if (dbStore.coupons.some((c: any) => c.code.toUpperCase() === cleanCode)) {
      throw new BadRequestException(`Coupon '${cleanCode}' already exists.`);
    }
    const dType = body.discountType || body.type || 'PERCENTAGE';
    const coupon: any = {
      id: `cpn-${Date.now()}`,
      tenantId,
      code: cleanCode,
      title: `${cleanCode} Offer`,
      discountType: dType,
      discountValue: val,
      minOrderValue: Number(body.minOrderValue ?? 1000),
      ...(dType === 'FIXED' ? {} : { maxDiscount: Number(body.maxDiscount ?? 2000) }),
      description: body.description || `${val}${dType === 'PERCENTAGE' ? '%' : ' Rs'} off via Company Admin campaign`,
      expiryDate: body.expiryDate || new Date(Date.now() + 90 * 86400000).toISOString().split('T')[0],
      usageLimit: body.usageLimit ? Number(body.usageLimit) : undefined,
      isActive: body.isActive !== false,
    };
    dbStore.coupons.push(coupon);
    await platformPersistenceService.upsert(PlatformCouponModel, coupon, 'code');
    realtimeBus.emitPublic('pricing.updated', { couponCode: coupon.code }, tenantId);
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'COUPON_CREATED',
      module: 'Pricing',
      entityType: 'Coupon',
      entityId: coupon.code,
      details: `Created storefront coupon ${coupon.code}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });
    return { success: true, data: coupon };
  }

  @Patch('coupons/:code')
  async updateCoupon(
    @Param('code') code: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    const coupon = dbStore.coupons.find((c: any) => c.code.toUpperCase() === code.toUpperCase()) as any;
    if (!coupon) throw new NotFoundException('Coupon not found.');
    for (const k of ['title', 'discountType', 'discountValue', 'minOrderValue', 'maxDiscount', 'description', 'expiryDate', 'usageLimit', 'isActive']) {
      if (body && body[k] !== undefined) coupon[k] = body[k];
    }
    if (body?.value !== undefined) coupon.discountValue = Number(body.value);
    if (body?.type !== undefined) coupon.discountType = body.type;
    await platformPersistenceService.upsert(PlatformCouponModel, coupon, 'code');
    realtimeBus.emitPublic('pricing.updated', { couponCode: coupon.code }, tenantId);
    return { success: true, data: coupon };
  }

  @Delete('coupons/:code')
  async deleteCoupon(
    @Param('code') code: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    const idx = dbStore.coupons.findIndex((c: any) => c.code.toUpperCase() === code.toUpperCase());
    if (idx < 0) throw new NotFoundException('Coupon not found.');
    const [removed] = dbStore.coupons.splice(idx, 1);
    await platformPersistenceService.remove(PlatformCouponModel, removed.code, 'code');
    realtimeBus.emitPublic('pricing.updated', { deletedCoupon: removed.code }, tenantId);
    return { success: true, data: { code: removed.code, deleted: true } };
  }

  @Post('promotions')
  async createPromotion(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    if (!body?.title?.trim()) throw new BadRequestException('Promotion title is required.');
    const promo: any = {
      id: `promo-${Date.now()}`,
      vendorId: body.vendorId || companyAdminDataService.getTenantVendors(tenantId)[0]?.id || DEFAULT_VENDOR_ID,
      tenantId,
      title: body.title.trim(),
      description: body.description || '',
      discountPercent: Number(body.discountPercent ?? body.discountValue ?? 10),
      bannerText: body.bannerText || body.title.trim(),
      startDate: body.startDate || new Date().toISOString().split('T')[0],
      endDate: body.endDate || new Date(Date.now() + 30 * 86400000).toISOString().split('T')[0],
      status: body.status || 'ACTIVE',
      applicableProductIds: Array.isArray(body.applicableProductIds) ? body.applicableProductIds : [],
      salesGenerated: 0,
      usageCount: 0,
    };
    vendorPromotions.unshift(promo);
    await platformPersistenceService.upsert(PlatformPromotionModel, promo);
    realtimeBus.emitPublic('pricing.updated', { promotionId: promo.id }, tenantId);
    return { success: true, data: promo };
  }

  @Patch('promotions/:id/status')
  async updateVendorPromotionStatus(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status: 'ACTIVE' | 'EXPIRED' }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    const promo = vendorPromotions.find((p) => p.id === id);
    if (!promo) throw new NotFoundException('Promotion not found.');
    promo.status = body?.status || 'ACTIVE';
    await platformPersistenceService.upsert(PlatformPromotionModel, promo);
    realtimeBus.emitPublic('pricing.updated', { promotionId: promo.id }, tenantId);
    return { success: true, data: promo };
  }

  @Patch('products/:id/bulk-pricing')
  async updateProductBulkPricing(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { bulkPricing?: any[] }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'pricing:manage', headerTenantId);
    const { product } = this.findTenantProduct(tenantId, id);
    product.bulkPricing = Array.isArray(body?.bulkPricing) ? body.bulkPricing : [];
    product.isBulkEligible = product.bulkPricing.length > 0;
    product.updatedAt = new Date().toISOString();
    companyAdminDataService.syncCustomerPortalProduct(product);
    await platformPersistenceService.upsert(PlatformProductModel, product);
    realtimeBus.emitPublic('pricing.updated', { productId: product.id }, tenantId);
    return { success: true, data: product };
  }

  // ==================== 8. WEBSITE CONTENT MANAGEMENT ====================

  @Post('content/upload-banner-image')
  @UseInterceptors(
    FileInterceptor('image', {
      limits: { fileSize: 2 * 1024 * 1024 },
    })
  )
  async uploadBannerImage(
    @UploadedFile() file: Express.Multer.File,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('variant') queryVariant?: string,
    @Body('variant') bodyVariant?: string,
    @Req() req?: any
  ) {
    this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    if (!file) {
      throw new BadRequestException('Please attach a banner image file (JPG, JPEG, PNG, or WEBP).');
    }
    const rawVariant = String(queryVariant || bodyVariant || 'DESKTOP').trim().toUpperCase();
    const variant = rawVariant === 'MOBILE' ? 'MOBILE' : 'DESKTOP';
    const host = req?.get?.('host') || `localhost:${process.env.PORT || 3000}`;
    const protocol = req?.protocol || 'http';
    const baseUrl = `${protocol}://${host}`;
    const meta = await storageService.uploadHeroBannerImage(
      file.buffer,
      file.originalname,
      file.mimetype,
      variant,
      baseUrl
    );
    return { success: true, data: meta };
  }

  @Get('content')
  listContent(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('type') type?: string,
    @Query('approvalStatus') approvalStatus?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:read', headerTenantId);
    let list = Array.from(companyAdminDataService.contentItems.values())
      .filter((c) => c.tenantId === tenantId)
      .map((c) => companyAdminDataService.normalizeContentRecord(c));
    if (type && type !== 'ALL') {
      list = list.filter((c) => c.contentType === type);
    }
    if (approvalStatus && approvalStatus !== 'ALL') {
      list = list.filter((c) => String(c.approvalStatus || '').toUpperCase() === approvalStatus.toUpperCase());
    }
    return {
      success: true,
      data: list.sort((a, b) => Number(a.position ?? 999) - Number(b.position ?? 999)),
    };
  }

  @Post('content')
  createContent(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Partial<CompanyContentRecord>,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    if (!body?.title?.trim() || !body?.contentType) {
      throw new BadRequestException('Content title and contentType are required.');
    }
    const cleanCtaLabel = String(body.ctaLabel || '').trim();
    const cleanCtaUrl = String(body.ctaUrl || '').trim();
    const cleanStartDate = body.startDate ? String(body.startDate).trim() : undefined;
    const cleanEndDate = body.endDate ? String(body.endDate).trim() : undefined;
    const cleanDesktopImg = String(body.desktopImageUrl || body.imageUrl || '').trim();
    const cleanMobileImg = String(body.mobileImageUrl || cleanDesktopImg || '').trim();
    const nowIso = new Date().toISOString();
    const publishImmediately = (body as any).publishNow === true || body.status === 'PUBLISHED';
    const draftPayload = {
      headline: body.title.trim(),
      subheadline: body.subtitle || '',
      badge: String(body.badge || '').trim(),
      ctaLabel: cleanCtaLabel,
      ctaUrl: cleanCtaUrl,
      imageUrl: cleanDesktopImg,
      desktopImageUrl: cleanDesktopImg,
      mobileImageUrl: cleanMobileImg,
    };
    const record: CompanyContentRecord = {
      id: `cnt-${Date.now()}`,
      tenantId,
      contentType: body.contentType,
      title: body.title.trim(),
      subtitle: body.subtitle || '',
      badge: String(body.badge || '').trim(),
      ctaLabel: cleanCtaLabel,
      ctaUrl: cleanCtaUrl,
      imageUrl: cleanDesktopImg,
      desktopImageUrl: cleanDesktopImg || undefined,
      mobileImageUrl: cleanMobileImg || undefined,
      position:
        body.position !== undefined &&
          body.position !== null &&
          String(body.position).trim() !== '' &&
          Number.isFinite(Number(body.position))
          ? Number(body.position)
          : 1,
      status: publishImmediately ? 'PUBLISHED' : 'DRAFT',
      isActive: body.isActive !== false,
      approvalStatus: 'APPROVED',
      submittedByRole: 'ADMIN',
      submittedById: admin.sub,
      submittedAt: nowIso,
      reviewedBy: admin.email,
      reviewedById: admin.sub,
      reviewedAt: nowIso,
      auditHistory: [
        {
          id: `aud-${Date.now()}`,
          action: publishImmediately ? 'ADMIN_CREATED_AND_PUBLISHED' : 'ADMIN_DRAFT_CREATED',
          actorId: admin.sub,
          actorName: admin.name,
          actorRole: 'ADMIN',
          toApprovalStatus: 'APPROVED',
          toStatus: publishImmediately ? 'PUBLISHED' : 'DRAFT',
          notes: publishImmediately ? 'Created and published by Company Admin' : 'Created as draft by Company Admin',
          timestamp: nowIso,
        },
      ],
      startDate: cleanStartDate || undefined,
      endDate: cleanEndDate || undefined,
      draftPayload,
      ...(publishImmediately ? { publishedPayload: { ...draftPayload }, publishedAt: nowIso } : {}),
      updatedBy: admin.email,
      updatedAt: nowIso,
    };
    companyAdminDataService.contentItems.set(record.id, record);
    void companyAdminPersistenceService.upsert(CompanyContentModel, record);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: publishImmediately ? 'CONTENT_PUBLISHED' : 'CONTENT_DRAFT_CREATED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: record.id,
      details: `${publishImmediately ? 'Published' : 'Saved draft'} ${record.contentType}: ${record.title}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (publishImmediately) {
      realtimeBus.emitPublic('content.published', { contentId: record.id, status: 'PUBLISHED' }, tenantId);
      realtimeBus.emitToAdmin('content.published', { contentId: record.id, status: 'PUBLISHED' }, tenantId);
    }

    return { success: true, data: record };
  }

  @Post('content/reorder')
  reorderContent(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { orderedIds?: string[] }
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const orderedIds = Array.isArray(body?.orderedIds) ? body.orderedIds : [];
    const nowIso = new Date().toISOString();
    let updatedCount = 0;

    orderedIds.forEach((id, idx) => {
      const item = companyAdminDataService.contentItems.get(id);
      if (item && item.tenantId === tenantId) {
        item.position = idx + 1;
        item.updatedBy = admin.email;
        item.updatedAt = nowIso;
        void companyAdminPersistenceService.upsert(CompanyContentModel, item);
        updatedCount += 1;
      }
    });

    if (updatedCount > 0) {
      realtimeBus.emitPublic('content.published', { reordered: true }, tenantId);
    }

    return { success: true, data: { updatedCount } };
  }

  @Patch('content/:id')
  updateContentDraft(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Partial<CompanyContentRecord>
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Content item not found.');

    if (body?.contentType !== undefined) item.contentType = body.contentType;
    if (body?.title !== undefined) item.title = String(body.title).trim();
    if (body?.subtitle !== undefined) item.subtitle = body.subtitle;
    if (body?.badge !== undefined) item.badge = String(body.badge).trim();
    if (body?.ctaLabel !== undefined) item.ctaLabel = String(body.ctaLabel).trim();
    if (body?.ctaUrl !== undefined) item.ctaUrl = String(body.ctaUrl).trim();
    if (body?.desktopImageUrl !== undefined) {
      item.desktopImageUrl = String(body.desktopImageUrl || '').trim() || undefined;
      item.imageUrl = item.desktopImageUrl || '';
    }
    if (body?.mobileImageUrl !== undefined) {
      item.mobileImageUrl = String(body.mobileImageUrl || '').trim() || undefined;
    }
    if (body?.imageUrl !== undefined && body?.desktopImageUrl === undefined) {
      item.imageUrl = String(body.imageUrl || '').trim();
      item.desktopImageUrl = item.imageUrl || undefined;
    }
    if (body?.isActive !== undefined) {
      item.isActive = Boolean(body.isActive);
    }
    if (body?.startDate !== undefined) {
      item.startDate = body.startDate ? String(body.startDate).trim() : undefined;
    }
    if (body?.endDate !== undefined) {
      item.endDate = body.endDate ? String(body.endDate).trim() : undefined;
    }
    if (body?.position !== undefined && Number.isFinite(Number(body.position))) {
      item.position = Number(body.position);
    }
    item.draftPayload = {
      ...(item.draftPayload || {}),
      headline: item.title,
      subheadline: item.subtitle,
      badge: item.badge,
      ctaLabel: item.ctaLabel,
      ctaUrl: item.ctaUrl,
      imageUrl: item.desktopImageUrl || item.imageUrl || '',
      desktopImageUrl: item.desktopImageUrl || item.imageUrl || '',
      mobileImageUrl: item.mobileImageUrl || item.desktopImageUrl || item.imageUrl || '',
    };
    if (item.status === 'PUBLISHED') {
      item.publishedPayload = { ...item.draftPayload };
    }
    const nowIso = new Date().toISOString();
    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: 'ADMIN_UPDATED',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: 'ADMIN',
      notes: 'Updated banner settings/assets by Admin',
      timestamp: nowIso,
    });
    item.updatedBy = admin.email;
    item.updatedAt = nowIso;
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);
    if (item.status === 'PUBLISHED') {
      realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'PUBLISHED' }, tenantId);
    }

    return { success: true, data: companyAdminDataService.normalizeContentRecord(item) };
  }

  @Post('content/:id/approve')
  async approveVendorBanner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { publishNow?: boolean; notes?: string; position?: number },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Banner item not found.');

    const nowIso = new Date().toISOString();
    const prevApproval = item.approvalStatus || 'PENDING';
    const prevStatus = item.status;
    const shouldPublish = body?.publishNow !== false;

    item.approvalStatus = 'APPROVED';
    item.reviewedBy = admin.email;
    item.reviewedById = admin.sub;
    item.reviewedAt = nowIso;
    item.rejectionReason = undefined;
    item.changeRequestNotes = undefined;
    if (body?.position !== undefined && Number.isFinite(Number(body.position))) {
      item.position = Math.max(1, Number(body.position));
    }

    item.draftPayload = {
      ...(item.draftPayload || {}),
      headline: item.title,
      subheadline: item.subtitle,
      badge: item.badge,
      ctaLabel: item.ctaLabel,
      ctaUrl: item.ctaUrl,
      imageUrl: item.desktopImageUrl || item.imageUrl || '',
      desktopImageUrl: item.desktopImageUrl || item.imageUrl || '',
      mobileImageUrl: item.mobileImageUrl || item.desktopImageUrl || item.imageUrl || '',
    };

    if (shouldPublish) {
      item.status = 'PUBLISHED';
      item.isActive = true;
      item.publishedPayload = { ...item.draftPayload };
      item.publishedAt = nowIso;
    }

    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: shouldPublish ? 'APPROVED_AND_PUBLISHED' : 'APPROVED',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: 'ADMIN',
      fromApprovalStatus: prevApproval,
      toApprovalStatus: 'APPROVED',
      fromStatus: prevStatus,
      toStatus: item.status,
      notes: body?.notes?.trim() || (shouldPublish ? 'Approved and published to storefront' : 'Approved by Admin'),
      timestamp: nowIso,
    });

    item.updatedBy = admin.email;
    item.updatedAt = nowIso;
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: shouldPublish ? 'BANNER_APPROVED_AND_PUBLISHED' : 'BANNER_APPROVED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: item.id,
      details: `Approved hero banner "${item.title}"${item.vendorName ? ` from vendor ${item.vendorName}` : ''}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (item.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: item.vendorId,
        type: 'SYSTEM',
        title: `Hero Banner Approved: ${item.title}`,
        message: shouldPublish
          ? 'Your hero banner proposal has been approved and is now live on Customer Website & Mobile App.'
          : 'Your hero banner proposal has been approved by BUILDORA Admin.',
        severity: 'SUCCESS',
        actionUrl: '/website-content',
        metadata: { bannerId: item.id, approvalStatus: 'APPROVED', status: item.status },
      });
      realtimeBus.emitVendorAndAdmin(item.vendorId, 'banner.approved', { banner: item }, tenantId);
    }

    if (shouldPublish) {
      realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'PUBLISHED' }, tenantId);
      realtimeBus.emitToAdmin('content.published', { contentId: item.id, status: 'PUBLISHED' }, tenantId);
    }

    return {
      success: true,
      data: companyAdminDataService.normalizeContentRecord(item),
      message: shouldPublish ? 'Banner approved and published live.' : 'Banner approved.',
    };
  }

  @Post('content/:id/reject')
  async rejectVendorBanner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { reason?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const reason = String(body?.reason || '').trim();
    if (!reason) {
      throw new BadRequestException('A rejection reason is required.');
    }
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Banner item not found.');

    const nowIso = new Date().toISOString();
    const prevApproval = item.approvalStatus || 'PENDING';
    const prevStatus = item.status;

    item.approvalStatus = 'REJECTED';
    item.status = 'DRAFT';
    item.publishedAt = undefined;
    item.rejectionReason = reason;
    item.changeRequestNotes = undefined;
    item.reviewedBy = admin.email;
    item.reviewedById = admin.sub;
    item.reviewedAt = nowIso;

    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: 'REJECTED',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: 'ADMIN',
      fromApprovalStatus: prevApproval,
      toApprovalStatus: 'REJECTED',
      fromStatus: prevStatus,
      toStatus: 'DRAFT',
      notes: reason,
      timestamp: nowIso,
    });

    item.updatedBy = admin.email;
    item.updatedAt = nowIso;
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'BANNER_REJECTED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: item.id,
      details: `Rejected hero banner "${item.title}". Reason: ${reason}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (item.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: item.vendorId,
        type: 'SYSTEM',
        title: `Hero Banner Rejected: ${item.title}`,
        message: `Reason: ${reason}`,
        severity: 'WARNING',
        actionUrl: '/website-content',
        metadata: { bannerId: item.id, approvalStatus: 'REJECTED', reason },
      });
      realtimeBus.emitVendorAndAdmin(item.vendorId, 'banner.rejected', { banner: item, reason }, tenantId);
    }

    if (prevStatus === 'PUBLISHED') {
      realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'DRAFT' }, tenantId);
    }

    return { success: true, data: companyAdminDataService.normalizeContentRecord(item) };
  }

  @Post('content/:id/request-changes')
  async requestVendorBannerChanges(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { notes?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const notes = String(body?.notes || '').trim();
    if (!notes) {
      throw new BadRequestException('Feedback notes are required when requesting banner changes.');
    }
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Banner item not found.');

    const nowIso = new Date().toISOString();
    const prevApproval = item.approvalStatus || 'PENDING';
    const prevStatus = item.status;

    item.approvalStatus = 'CHANGES_REQUESTED';
    item.status = 'DRAFT';
    item.publishedAt = undefined;
    item.changeRequestNotes = notes;
    item.rejectionReason = undefined;
    item.reviewedBy = admin.email;
    item.reviewedById = admin.sub;
    item.reviewedAt = nowIso;

    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: 'CHANGES_REQUESTED',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: 'ADMIN',
      fromApprovalStatus: prevApproval,
      toApprovalStatus: 'CHANGES_REQUESTED',
      fromStatus: prevStatus,
      toStatus: 'DRAFT',
      notes,
      timestamp: nowIso,
    });

    item.updatedBy = admin.email;
    item.updatedAt = nowIso;
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'BANNER_CHANGES_REQUESTED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: item.id,
      details: `Requested changes for hero banner "${item.title}": ${notes}`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    if (item.vendorId) {
      await platformNotificationService.dispatch({
        tenantId,
        recipientRole: 'VENDOR',
        recipientId: item.vendorId,
        type: 'SYSTEM',
        title: `Changes Requested: ${item.title}`,
        message: notes,
        severity: 'WARNING',
        actionUrl: '/website-content',
        metadata: { bannerId: item.id, approvalStatus: 'CHANGES_REQUESTED', notes },
      });
      realtimeBus.emitVendorAndAdmin(item.vendorId, 'banner.changes_requested', { banner: item, notes }, tenantId);
    }

    if (prevStatus === 'PUBLISHED') {
      realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'DRAFT' }, tenantId);
    }

    return { success: true, data: companyAdminDataService.normalizeContentRecord(item) };
  }

  @Post('content/:id/publish')
  publishContent(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Content item not found.');

    const normalized = companyAdminDataService.normalizeContentRecord(item);
    if (normalized.contentType === 'BANNER' && normalized.approvalStatus !== 'APPROVED') {
      throw new BadRequestException(
        'Unapproved vendor banner cannot be published directly. Please approve the banner first.'
      );
    }

    const nowIso = new Date().toISOString();
    item.status = 'PUBLISHED';
    item.isActive = true;
    item.publishedPayload = { ...item.draftPayload };
    item.publishedAt = nowIso;
    item.updatedBy = admin.email;
    item.updatedAt = nowIso;
    if (!Array.isArray(item.auditHistory)) item.auditHistory = [];
    item.auditHistory.unshift({
      id: `aud-${Date.now()}`,
      action: 'PUBLISHED',
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: 'ADMIN',
      toStatus: 'PUBLISHED',
      timestamp: nowIso,
    });
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CONTENT_PUBLISHED',
      module: 'WebsiteContent',
      entityType: 'ContentItem',
      entityId: item.id,
      details: `Published ${item.contentType} "${item.title}" to Customer Website.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'PUBLISHED' }, tenantId);
    realtimeBus.emitToAdmin('content.published', { contentId: item.id, status: 'PUBLISHED' }, tenantId);

    return {
      success: true,
      data: companyAdminDataService.normalizeContentRecord(item),
      message: 'Published to live Customer Storefront.',
    };
  }

  @Post('content/:id/unpublish')
  unpublishContent(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Content item not found.');
    item.status = 'UNPUBLISHED';
    item.updatedBy = admin.email;
    item.updatedAt = new Date().toISOString();
    void companyAdminPersistenceService.upsert(CompanyContentModel, item);
    realtimeBus.emitPublic('content.published', { contentId: item.id, status: 'UNPUBLISHED' }, tenantId);
    return { success: true, data: item };
  }

  @Delete('content/:id')
  async deleteContent(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const item = companyAdminDataService.contentItems.get(id);
    if (!item || item.tenantId !== tenantId) throw new NotFoundException('Content item not found.');
    companyAdminDataService.contentItems.delete(id);
    await companyAdminPersistenceService.remove(CompanyContentModel, id);
    realtimeBus.emitPublic('content.published', { deletedContentId: id }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  @Get('content/knowledge-hub')
  listKnowledgeHub(@Headers('authorization') authHeader?: string) {
    this.requireAdmin(authHeader, 'content:read');
    return { success: true, data: { articles: dbStore.knowledgeArticles, faqs: dbStore.faqs } };
  }

  @Post('content/knowledge-hub')
  async createKnowledgeArticle(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { title: string; category: string; readTimeMinutes?: number; summary: string; content?: string }
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    if (!body?.title || !body?.summary) {
      throw new BadRequestException('Title and summary are required.');
    }
    const art: any = {
      id: `kh-${Date.now()}`,
      tenantId,
      slug: body.title.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, ''),
      title: body.title.trim(),
      category: body.category || 'Construction Guide',
      readTimeMinutes: Number(body.readTimeMinutes || 4),
      summary: body.summary,
      content: body.content || body.summary,
      author: admin.name || 'Buildora Editorial',
      image: '',
      tags: [body.category || 'Guide'],
      publishedAt: new Date().toISOString().split('T')[0],
    };
    dbStore.knowledgeArticles.unshift(art);
    await platformPersistenceService.upsert(KnowledgeArticleModel, art);
    realtimeBus.emitPublic('content.published', { knowledgeArticleId: art.id }, tenantId);
    return { success: true, data: art };
  }

  @Patch('content/knowledge-hub/:id')
  async updateKnowledgeArticle(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const art = dbStore.knowledgeArticles.find((a) => a.id === id) as any;
    if (!art) throw new NotFoundException('Article not found.');
    for (const k of ['title', 'category', 'readTimeMinutes', 'summary', 'content', 'image', 'tags']) {
      if (body && body[k] !== undefined) art[k] = body[k];
    }
    await platformPersistenceService.upsert(KnowledgeArticleModel, art);
    realtimeBus.emitPublic('content.published', { knowledgeArticleId: art.id }, tenantId);
    return { success: true, data: art };
  }

  @Delete('content/knowledge-hub/:id')
  async deleteKnowledgeArticle(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const idx = dbStore.knowledgeArticles.findIndex((a) => a.id === id);
    if (idx < 0) throw new NotFoundException('Article not found.');
    dbStore.knowledgeArticles.splice(idx, 1);
    await platformPersistenceService.remove(KnowledgeArticleModel, id);
    realtimeBus.emitPublic('content.published', { deletedArticleId: id }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  @Post('content/faqs')
  async createFaq(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { question?: string; answer?: string; category?: string }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    if (!body?.question?.trim() || !body?.answer?.trim()) {
      throw new BadRequestException('FAQ question and answer are required.');
    }
    const faq: any = {
      id: `faq-${Date.now()}`,
      tenantId,
      question: body.question.trim(),
      answer: body.answer.trim(),
      category: body.category || 'General',
    };
    dbStore.faqs.unshift(faq);
    await platformPersistenceService.upsert(FaqModel, faq);
    realtimeBus.emitPublic('content.published', { faqId: faq.id }, tenantId);
    return { success: true, data: faq };
  }

  @Patch('content/faqs/:id')
  async updateFaq(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { question?: string; answer?: string; category?: string }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const faq = dbStore.faqs.find((f) => f.id === id) as any;
    if (!faq) throw new NotFoundException('FAQ not found.');
    if (body?.question !== undefined) faq.question = body.question;
    if (body?.answer !== undefined) faq.answer = body.answer;
    if (body?.category !== undefined) faq.category = body.category;
    await platformPersistenceService.upsert(FaqModel, faq);
    realtimeBus.emitPublic('content.published', { faqId: faq.id }, tenantId);
    return { success: true, data: faq };
  }

  @Delete('content/faqs/:id')
  async deleteFaq(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'content:publish', headerTenantId);
    const idx = dbStore.faqs.findIndex((f) => f.id === id);
    if (idx < 0) throw new NotFoundException('FAQ not found.');
    dbStore.faqs.splice(idx, 1);
    await platformPersistenceService.remove(FaqModel, id);
    realtimeBus.emitPublic('content.published', { deletedFaqId: id }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  // ==================== 9. CUSTOMERS ====================

  @Get('customers/stats')
  async getCustomerStatsEndpoint(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'customers:read', headerTenantId);
    const stats = await companyAdminDataService.getCustomerStats(tenantId);
    return {
      success: true,
      data: {
        totalCustomers: stats.totalCustomers,
        activeCustomers: stats.activeCustomers,
        inactiveCustomers: stats.inactiveCustomers,
      },
    };
  }

  @Get('customers')
  async listCustomers(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('type') customerType?: string,
    @Query('search') search?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'customers:read', headerTenantId);
    let list = await companyAdminDataService.listTenantCustomers(tenantId);
    if (customerType && customerType !== 'ALL') {
      list = list.filter((c) => c.customerType === customerType);
    }
    if (search) {
      const q = search.toLowerCase();
      list = list.filter(
        (c) =>
          String(c.name || '').toLowerCase().includes(q) ||
          String(c.email || '').toLowerCase().includes(q) ||
          String(c.phone || '').includes(q)
      );
    }
    return { success: true, data: list };
  }

  @Get('customers/:id')
  async getCustomerDetail(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'customers:read', headerTenantId);
    let customer = companyAdminDataService.customers.get(id);
    if (!customer) {
      await companyAdminDataService.listTenantCustomers(tenantId);
      customer = companyAdminDataService.customers.get(id);
    }
    if (!customer || customer.isDeleted || customer.deletedAt) {
      throw new NotFoundException('Customer not found.');
    }
    if (customer.tenantId !== tenantId) {
      throw new ForbiddenException('Tenant isolation violation: Customer belongs to another company.');
    }
    const orders = companyAdminDataService.getCustomerOrders(tenantId, customer);
    const [enrichedCustomer] = companyAdminDataService.attachCustomerOrderMetrics(tenantId, [
      customer,
    ]);
    return { success: true, data: { customer: enrichedCustomer, orders } };
  }

  @Patch('customers/:id/status')
  async toggleCustomerStatus(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status: 'ACTIVE' | 'INACTIVE' | 'BLOCKED' },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'customers:manage', headerTenantId);
    let customer = companyAdminDataService.customers.get(id);
    if (!customer) {
      await companyAdminDataService.listTenantCustomers(tenantId);
      customer = companyAdminDataService.customers.get(id);
    }
    if (!customer || customer.tenantId !== tenantId || customer.isDeleted || customer.deletedAt) {
      throw new NotFoundException('Customer not found in this company.');
    }
    const requestedStatus = String(body?.status || 'ACTIVE').toUpperCase();
    if (!['ACTIVE', 'INACTIVE', 'BLOCKED'].includes(requestedStatus)) {
      throw new BadRequestException('Invalid customer status. Allowed: ACTIVE, INACTIVE, BLOCKED.');
    }
    customer.status = requestedStatus as 'ACTIVE' | 'INACTIVE' | 'BLOCKED';
    (customer as any).updatedAt = new Date().toISOString();
    await companyAdminPersistenceService.upsert(CompanyCustomerModel, customer);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CUSTOMER_STATUS_UPDATED',
      module: 'Customers',
      entityType: 'Customer',
      entityId: customer.id,
      details: `Customer ${customer.name} set to ${customer.status}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    realtimeBus.emitToAdmin(
      'customer.status.updated',
      { customerId: customer.id, status: customer.status },
      tenantId
    );

    return { success: true, data: customer };
  }

  @Delete('customers/:id')
  async deleteCustomer(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'customers:manage', headerTenantId);
    let customer = companyAdminDataService.customers.get(id);
    if (!customer) {
      await companyAdminDataService.listTenantCustomers(tenantId);
      customer = companyAdminDataService.customers.get(id);
    }
    if (!customer || customer.tenantId !== tenantId || customer.isDeleted || customer.deletedAt) {
      throw new NotFoundException('Customer not found in this company.');
    }
    const nowIso = new Date().toISOString();
    customer.isDeleted = true;
    customer.deletedAt = nowIso;
    customer.status = 'DELETED';
    (customer as any).updatedAt = nowIso;
    await companyAdminPersistenceService.upsert(CompanyCustomerModel, customer);
    companyAdminDataService.customers.delete(id);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'CUSTOMER_DELETED',
      module: 'Customers',
      entityType: 'Customer',
      entityId: customer.id,
      details: `Customer ${customer.name} removed (${nowIso}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    realtimeBus.emitToAdmin('customer.deleted', { customerId: id }, tenantId);
    return { success: true, data: { id, deleted: true } };
  }

  // ==================== 10. DELIVERY & LOGISTICS ====================

  @Get('delivery/live-tracking')
  getLiveDeliveryTracking(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:read', headerTenantId);
    const activeDeliveries = deliveryLocationService.listAdminLiveDeliveries(tenantId);
    return {
      success: true,
      count: activeDeliveries.length,
      data: activeDeliveries,
    };
  }

  @Get('delivery/overview')
  getDeliveryOverview(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:read', headerTenantId);
    const partners = Array.from(companyAdminDataService.deliveryPartners.values()).filter(
      (p) => p.tenantId === tenantId
    );
    const orders = companyAdminDataService.getTenantOrders(tenantId);
    const dispatches = Array.from(companyAdminDataService.dispatchAssignments.values()).filter(
      (d) => d.tenantId === tenantId
    );
    const readyForDispatchOrders = orders
      .filter((o) =>
        [
          'CONFIRMED',
          'ACCEPTED',
          'PREPARING',
          'PROCESSING',
          'READY_FOR_PICKUP',
          'READY_FOR_DISPATCH',
          'ORDER_PLACED',
        ].includes(String(o.status).toUpperCase())
      )
      .map((o: any) => {
        const orderKey = o.orderNumber || o.id;
        const shp = (dbStore.shipments || []).find((s: any) => s.orderNumber === orderKey) as any;
        const vo = vendorOrders.find((v: any) => v.orderNumber === orderKey || v.id === o.vendorOrderId) as any;
        const resolvedPickup =
          vo?.vendorId
            ? fulfilmentLifecycleService.resolveVendorPickupWarehouse(
              vo.vendorId,
              vo.pickupWarehouseId
            )
            : null;
        return {
          ...o,
          pickupWarehouseId: shp?.pickupWarehouseId || vo?.pickupWarehouseId || resolvedPickup?.pickupWarehouseId,
          pickupWarehouseName: shp?.pickupWarehouseName || vo?.pickupWarehouseName || resolvedPickup?.pickupWarehouseName,
          pickupAddress: shp?.pickupAddress || vo?.pickupAddressSnapshot || resolvedPickup?.pickupAddress,
          dispatchHub: shp?.dispatchHub || shp?.pickupWarehouseName || vo?.pickupWarehouseName || resolvedPickup?.pickupWarehouseName,
        };
      });

    return {
      success: true,
      data: {
        partners,
        dispatches,
        readyForDispatchOrders,
        pincodes:
          tenantId === DEFAULT_TENANT_ID
            ? Array.isArray(dbStore.pincodes)
              ? dbStore.pincodes
              : Object.entries(dbStore.pincodes || {}).map(([code, info]: any) => ({
                pincode: code,
                ...(typeof info === 'object' && info !== null ? info : { info }),
              }))
            : [],
      },
    };
  }

  @Post('delivery/partners')
  createDeliveryPartner(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: any
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    if (!body?.name || !body?.phone) {
      throw new BadRequestException('Partner name and phone are required.');
    }
    const partner = {
      id: `dp-${Date.now()}`,
      tenantId,
      name: body.name,
      code: (body.code || body.name.slice(0, 6)).toUpperCase(),
      contactPerson: body.contactPerson || 'Dispatch Desk',
      phone: body.phone,
      vehicleTypes: body.vehicleTypes || ['Tata Ace'],
      servicePincodes: body.servicePincodes || ['560034'],
      activeDeliveries: 0,
      completedDeliveries: 0,
      onTimeRate: 100,
      status: 'ACTIVE' as const,
      baseCharge: Number(body.baseCharge || 199),
      perKmCharge: Number(body.perKmCharge || 18),
      createdAt: new Date().toISOString(),
    };
    companyAdminDataService.deliveryPartners.set(partner.id, partner);
    void companyAdminPersistenceService.upsert(CompanyDeliveryPartnerModel, partner);
    return { success: true, data: partner };
  }

  @Get('delivery/vehicle-configs')
  async getVehicleConfigs(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const configs = await vehicleEligibilityService.listConfigs();
    const partners = await deliveryPartnerPersistenceService.listByTenant(tenantId);
    const countByCode = new Map<string, { total: number; approved: number; online: number }>();
    for (const p of partners) {
      const code = vehicleEligibilityService.normalizeVehicleCode(p.vehicleDetails?.vehicleType);
      if (!code) continue;
      const cur = countByCode.get(code) || { total: 0, approved: 0, online: 0 };
      cur.total += 1;
      const statusOk = p.status === 'APPROVED' || p.status === 'ACTIVE';
      const kycOk = p.kycStatus === 'APPROVED' || p.kycStatus === 'VERIFIED';
      if (statusOk && kycOk) cur.approved += 1;
      if (statusOk && kycOk && p.availabilityStatus === 'ONLINE') cur.online += 1;
      countByCode.set(code, cur);
    }
    return {
      success: true,
      data: configs.map((c) => ({
        ...c,
        partnerStats: countByCode.get(c.code) || { total: 0, approved: 0, online: 0 },
      })),
    };
  }

  @Patch('delivery/vehicle-configs/:code')
  async updateVehicleConfig(
    @Param('code') code: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      maxWeightKg?: number;
      maxLengthCm?: number;
      maxWidthCm?: number;
      maxHeightCm?: number;
      maxPackageCount?: number | null;
      supportedCategories?: string[];
      isActive?: boolean;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const updated = await vehicleEligibilityService.updateConfig(code, body || {}, admin.name);
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'VEHICLE_CAPACITY_CONFIG_UPDATED',
      module: 'Delivery',
      entityType: 'VehicleCapacityConfig',
      entityId: updated.code,
      details: `${updated.label} updated: maxWeightKg=${updated.maxWeightKg}, active=${updated.isActive}`,
      ipAddress: req?.ip,
    });
    realtimeBus.emitToAdmin('vehicle_config.updated', updated, tenantId);
    return { success: true, data: updated };
  }

  @Get('delivery/assignments-overview')
  async getSmartAssignmentsOverview(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const [offers, partners, configs] = await Promise.all([
      deliveryDispatchOfferService.listOffers(tenantId),
      deliveryPartnerPersistenceService.listByTenant(tenantId),
      vehicleEligibilityService.listConfigs(),
    ]);

    const partnerSummaries = partners.map((p) => {
      const code = vehicleEligibilityService.normalizeVehicleCode(p.vehicleDetails?.vehicleType);
      const workload = deliveryDispatchOfferService.getActiveWorkloadCount(p.id);
      const docs = Array.isArray((p as any).kycDocuments) ? (p as any).kycDocuments : [];
      const rcOk = docs.some(
        (d: any) =>
          (d.docType === 'VEHICLE_RC' || d.documentType === 'VEHICLE_RC' || d.type === 'VEHICLE_RC' || d.type === 'RC') &&
          (d.verificationStatus === 'APPROVED' || d.status === 'APPROVED' || d.status === 'VERIFIED')
      );
      const insOk = docs.some(
        (d: any) =>
          (d.docType === 'INSURANCE' || d.docType === 'VEHICLE_INSURANCE' || d.documentType === 'VEHICLE_INSURANCE' || d.type === 'VEHICLE_INSURANCE' || d.type === 'INSURANCE') &&
          (d.verificationStatus === 'APPROVED' || d.status === 'APPROVED' || d.status === 'VERIFIED')
      );
      const vAny = (p.vehicleDetails || {}) as any;
      const dlExpiry = (p as any).drivingLicence?.expiryDate || vAny.drivingLicenceValidity || vAny.drivingLicenceExpiry;
      const dlExpired = dlExpiry ? Date.parse(dlExpiry) < Date.now() : false;
      return {
        id: p.id,
        fullName: p.fullName,
        phone: p.phone,
        status: p.status,
        kycStatus: p.kycStatus,
        availabilityStatus: p.availabilityStatus || 'ONLINE',
        vehicleType: p.vehicleDetails?.vehicleType || null,
        vehicleCode: code,
        registrationNumber: p.vehicleDetails?.registrationNumber || null,
        maxPayloadKg: vAny.maxPayloadKg || null,
        rcApproved: Boolean(rcOk),
        insuranceApproved: Boolean(insOk),
        drivingLicenceExpiry: dlExpiry || null,
        drivingLicenceExpired: dlExpired,
        activeWorkload: workload,
      };
    });

    const partnerNameMap = new Map(partners.map((p) => [p.id, p.fullName]));
    const enrichedOffers = offers.map((o) => ({
      ...o,
      currentTargetPartnerName: o.currentTargetPartnerId
        ? partnerNameMap.get(o.currentTargetPartnerId) || o.currentTargetPartnerId
        : null,
      assignedPartnerName: o.assignedPartnerId
        ? partnerNameMap.get(o.assignedPartnerId) || o.assignedPartnerId
        : null,
    }));

    return {
      success: true,
      data: {
        offers: enrichedOffers,
        partners: partnerSummaries,
        configs,
      },
    };
  }

  @Post('delivery/assign')
  async assignDelivery(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      orderId: string;
      vendorOrderId?: string;
      partnerId: string;
      vehicleNumber?: string;
      vehicleType?: string;
      driverName?: string;
      driverPhone?: string;
      dispatchHub?: string;
      estimatedDispatchTime?: string;
      estimatedArrivalTime?: string;
      reassignReason?: string;
      eta?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    if (!body?.orderId || !body?.partnerId) {
      throw new BadRequestException('orderId and partnerId are required.');
    }

    const registeredPartner = await deliveryPartnerPersistenceService.findById(body.partnerId);
    const fleetPartner = companyAdminDataService.deliveryPartners.get(body.partnerId);
    if (!registeredPartner && (!fleetPartner || fleetPartner.tenantId !== tenantId)) {
      throw new NotFoundException('Delivery partner not found in company.');
    }
    if (registeredPartner && (registeredPartner.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new NotFoundException('Delivery partner not found in company.');
    }

    const vo = (vendorOrders || []).find(
      (item: any) =>
        (item.tenantId || DEFAULT_TENANT_ID) === tenantId &&
        (body.vendorOrderId
          ? item.id === body.vendorOrderId
          : item.orderNumber === body.orderId || item.id === body.orderId)
    );

    if (registeredPartner) {
      const load = vehicleEligibilityService.computeOrderLoadRequirements(
        (vo as any)?.items || [],
        (item: any) =>
          (dbStore.products || []).find(
            (p: any) => p.id === item.productId || p.sku === item.sku
          )
      );
      const activeWorkload = deliveryDispatchOfferService.getActiveWorkloadCount(registeredPartner.id);
      const eligibility = vehicleEligibilityService.evaluatePartnerEligibility(
        registeredPartner,
        load,
        activeWorkload
      );
      if (!eligibility.eligible) {
        throw new BadRequestException(
          `Partner ${registeredPartner.fullName} is not eligible: ${eligibility.reasons.join(' ')}`
        );
      }
    }

    const lockKey = vo?.id || body.vendorOrderId || body.orderId;
    const resData = await deliveryDispatchOfferService.withClaimLock(lockKey, () =>
      fulfilmentLifecycleService.assignDispatchVehicle(tenantId, {
        orderIdOrNumber: body.orderId,
        vendorOrderId: body.vendorOrderId || vo?.id,
        partnerId: body.partnerId,
        driverName: body.driverName || registeredPartner?.fullName || fleetPartner?.contactPerson || 'Delivery Partner',
        driverPhone: body.driverPhone || registeredPartner?.phone || fleetPartner?.phone || '',
        vehicleNumber:
          body.vehicleNumber ||
          registeredPartner?.vehicleDetails?.registrationNumber ||
          'KA-01-BLD-6060',
        vehicleType:
          body.vehicleType ||
          registeredPartner?.vehicleDetails?.vehicleLabel ||
          registeredPartner?.vehicleDetails?.vehicleType,
        dispatchHub: body.dispatchHub,
        estimatedDispatchTime: body.estimatedDispatchTime,
        estimatedArrivalTime: body.estimatedArrivalTime,
        reassignReason: body.reassignReason,
        actorName: admin.name,
      })
    );
    if (fleetPartner) {
      fleetPartner.activeDeliveries += 1;
    }
    if (registeredPartner) {
      await deliveryPartnerPersistenceService.updatePartner(registeredPartner.id, {
        availabilityStatus: 'BUSY',
        availabilityUpdatedAt: new Date().toISOString(),
        lastAssignedAt: new Date().toISOString(),
      } as any);
    }
    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'DELIVERY_VEHICLE_ASSIGNED',
      module: 'Delivery',
      entityType: 'Dispatch',
      entityId: resData.assignment.orderId,
      details: `${resData.assignment.vehicleType} (${resData.assignment.vehicleNumber}) assigned to ${resData.assignment.partnerName}`,
      ipAddress: req?.ip,
    });

    return { success: true, data: resData.assignment, shipments: resData.shipments };
  }

  @Patch('delivery/partners/:id')
  async updateDeliveryPartner(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const partner = companyAdminDataService.deliveryPartners.get(id);
    if (!partner || partner.tenantId !== tenantId) throw new NotFoundException('Delivery partner not found.');
    for (const k of ['name', 'code', 'contactPerson', 'phone', 'vehicleTypes', 'servicePincodes', 'status', 'baseCharge', 'perKmCharge']) {
      if (body && body[k] !== undefined) (partner as any)[k] = body[k];
    }
    await companyAdminPersistenceService.upsert(CompanyDeliveryPartnerModel, partner);
    realtimeBus.emitPublic('serviceability.updated', { partnerId: id }, tenantId);
    return { success: true, data: partner };
  }

  @Post('delivery/pincodes')
  async upsertPincodeZone(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const pin = String(body?.pincode || '').trim();
    if (!/^[1-9][0-9]{5}$/.test(pin)) {
      throw new BadRequestException('Valid 6-digit Indian pincode is required.');
    }
    const existing = (dbStore.pincodes as Record<string, any>)[pin];
    const zone: any = {
      ...(existing || {}),
      id: existing?.id || `pin-${pin}`,
      tenantId,
      pincode: pin,
      locality: body?.locality || body?.area || existing?.locality || 'Custom Service Zone',
      area: body?.area || body?.locality || existing?.area || existing?.locality || 'Custom Service Zone',
      city: body?.city || existing?.city || companyAdminDataService.getTenantConfig(tenantId).city || 'Bengaluru',
      state: body?.state || existing?.state || companyAdminDataService.getTenantConfig(tenantId).state || 'Karnataka',
      warehouseId: body?.warehouseId || existing?.warehouseId || '',
      warehouse: body?.assignedWarehouse || body?.warehouse || existing?.warehouse || 'Primary Warehouse Hub',
      assignedWarehouse: body?.assignedWarehouse || body?.warehouse || existing?.assignedWarehouse || existing?.warehouse || 'Primary Warehouse Hub',
      zone: body?.zone || existing?.zone || 'CENTRAL',
      etaMinutes: Number(body?.etaMinutes ?? existing?.etaMinutes ?? 60),
      expressAvailable: body?.expressAvailable !== undefined ? body.expressAvailable !== false : true,
      deliveryCharge: body?.deliveryCharge !== undefined ? Number(body.deliveryCharge) : existing?.deliveryCharge,
      isActive: body?.isActive !== false,
    };
    (dbStore.pincodes as Record<string, any>)[pin] = zone;
    await platformPersistenceService.upsert(ServiceableZoneModel, zone, 'pincode');
    realtimeBus.emitPublic('serviceability.updated', { pincode: pin }, tenantId);
    return { success: true, data: zone };
  }

  @Delete('delivery/pincodes/:pincode')
  async deletePincodeZone(
    @Param('pincode') pincode: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const storeMap = dbStore.pincodes as Record<string, any>;
    if (!storeMap[pincode]) throw new NotFoundException('Pincode zone not found.');
    delete storeMap[pincode];
    await platformPersistenceService.remove(ServiceableZoneModel, pincode, 'pincode');
    realtimeBus.emitPublic('serviceability.updated', { deletedPincode: pincode }, tenantId);
    return { success: true, data: { pincode, deleted: true } };
  }

  @Patch('delivery/assignments/:orderId/status')
  async updateDeliveryStatus(
    @Param('orderId') orderId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      status: 'PICKED_UP' | 'DISPATCHED' | 'IN_TRANSIT' | 'OUT_FOR_DELIVERY' | 'DELIVERED' | 'FAILED_ATTEMPT' | 'DELIVERY_DELAYED' | 'FAILED';
      vendorOrderId?: string;
      location?: string;
      note?: string;
      delayReason?: string;
      failureReason?: string;
      otp?: string;
      recipientName?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const requested = String(body?.status || 'IN_TRANSIT').toUpperCase();

    if (requested === 'DELIVERED') {
      if (!body?.otp && !body?.recipientName) {
        throw new BadRequestException(
          'Site Delivery confirmation requires verified OTP and Recipient Name.'
        );
      }
      const resData = await fulfilmentLifecycleService.confirmSiteDelivery({
        orderIdOrNumber: orderId,
        vendorOrderId: body?.vendorOrderId,
        otp: body?.otp,
        recipientName: body?.recipientName || 'Site Receiver',
        notes: body?.note,
        actorRole: 'ADMIN',
        actorId: admin.sub,
        actorName: admin.name,
      });
      return { success: true, data: resData };
    }

    const mapped = requested === 'FAILED' ? 'FAILED_ATTEMPT' : requested;
    const resData = await fulfilmentLifecycleService.updateShipmentTransitStatus({
      orderIdOrNumber: orderId,
      vendorOrderId: body?.vendorOrderId,
      status: mapped as any,
      location: body?.location,
      note: body?.note,
      delayReason: body?.delayReason,
      failureReason: body?.failureReason,
      actorName: admin.name,
    });

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'DELIVERY_STATUS_UPDATED',
      module: 'Delivery',
      entityType: 'Dispatch',
      entityId: orderId,
      details: `${mapped}${body?.location ? ` (${body.location})` : ''}`,
      ipAddress: req?.ip,
    });

    return { success: true, data: resData };
  }

  @Post('delivery/assignments/:orderId/confirm-delivery')
  async confirmAdminSiteDelivery(
    @Param('orderId') orderId: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      vendorOrderId?: string;
      otp: string;
      recipientName: string;
      proofOfDeliveryUrl?: string;
      notes?: string;
      markCompleted?: boolean;
    }
  ) {
    const { admin } = this.requireAdmin(authHeader, 'delivery:manage', headerTenantId);
    const resData = await fulfilmentLifecycleService.confirmSiteDelivery({
      orderIdOrNumber: orderId,
      vendorOrderId: body?.vendorOrderId,
      otp: body?.otp,
      recipientName: body?.recipientName || '',
      proofOfDeliveryUrl: body?.proofOfDeliveryUrl,
      notes: body?.notes,
      markCompleted: body?.markCompleted,
      actorRole: 'ADMIN',
      actorId: admin.sub,
      actorName: admin.name,
    });
    return {
      success: true,
      message: `Site delivery verified for #${resData.orderNumber}.`,
      data: resData,
    };
  }

  @Post('orders/:id/complete')
  async completeAdminOrder(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'orders:manage', headerTenantId);
    const order = companyAdminDataService
      .getTenantOrders(tenantId)
      .find((o) => o.id === id || o.orderNumber === id);
    if (!order) throw new NotFoundException('Order not found.');
    const siblings = vendorOrders.filter((vo) => vo.orderNumber === order.orderNumber);
    for (const vo of siblings) {
      if (String(vo.status).toUpperCase() === 'DELIVERED') {
        await fulfilmentLifecycleService.completeVendorOrder(vo.id, admin.name);
      }
    }
    return { success: true, message: `Order #${order.orderNumber} marked COMPLETED.` };
  }

  // ==================== 11. PAYMENTS, SETTLEMENTS & FINANCE ====================

  @Get('finance/overview')
  getFinanceOverview(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'finance:read', headerTenantId);
    const orders = companyAdminDataService.getTenantOrders(tenantId);
    const settlements = companyAdminDataService.getTenantSettlements(tenantId);
    const invoices = companyAdminDataService.getTenantInvoices(tenantId);
    const tenant = companyAdminDataService.tenants.get(tenantId);

    const grossSales = orders
      .filter((o) => o.status !== 'CANCELLED')
      .reduce((s, o) => s + Number(o.totalAmount || 0), 0);
    const paidSettlements = settlements.filter((s) => s.status === 'PAID');
    const pendingSettlements = settlements.filter((s) => s.status !== 'PAID');
    const totalSettled = paidSettlements.reduce((s, x) => s + Number(x.netAmount || 0), 0);
    const totalPendingPayout = pendingSettlements.reduce((s, x) => s + Number(x.netAmount || 0), 0);
    const commissionRate = tenant?.paymentConfig?.platformCommissionPercent ?? 6;
    const defaultGstRate = tenant?.taxConfig?.defaultGstRate ?? 18;
    const totalCommission = Math.round((grossSales * commissionRate) / 100);
    const gstCollected = Math.round(
      orders
        .filter((o) => o.status !== 'CANCELLED')
        .reduce((s, o) => {
          if (o.gstTotal !== undefined || o.gstAmount !== undefined) {
            return s + Number(o.gstTotal ?? o.gstAmount ?? 0);
          }
          return s + (Number(o.totalAmount || 0) * defaultGstRate) / (100 + defaultGstRate);
        }, 0)
    );

    const paymentMethodBreakdown = orders.reduce((acc: Record<string, { count: number; amount: number }>, o: any) => {
      const m = String(o.paymentMethod || 'RAZORPAY').toUpperCase();
      if (!acc[m]) acc[m] = { count: 0, amount: 0 };
      acc[m].count += 1;
      if (o.status !== 'CANCELLED') acc[m].amount += Number(o.totalAmount || 0);
      return acc;
    }, {});

    return {
      success: true,
      data: {
        summary: {
          grossSales,
          totalCommission,
          gstCollected,
          gstRatePercent: defaultGstRate,
          totalSettled,
          totalPendingPayout,
          pendingSettlementCount: pendingSettlements.length,
        },
        paymentMethodBreakdown,
        settlements,
        invoices,
        transactions: orders.slice(0, 25).map((o: any) => ({
          id: `txn-${o.id}`,
          orderNumber: o.orderNumber || o.id,
          customerName: o.customerName,
          amount: o.totalAmount,
          method: o.paymentMethod || 'RAZORPAY',
          paymentChannelDetails: o.paymentChannelDetails || undefined,
          razorpayPaymentId: o.razorpayPaymentId || undefined,
          paymentStatus: o.paymentStatus || 'PAID',
          date: o.createdAt,
        })),
      },
    };
  }

  @Post('finance/settlements/generate')
  generateSettlementBatch(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { vendorId: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'finance:settle', headerTenantId);
    const rawVendor = vendorRecords.get(body?.vendorId || '');
    if (!rawVendor || (rawVendor.tenantId || DEFAULT_TENANT_ID) !== tenantId) {
      throw new NotFoundException('Vendor not found in your company.');
    }
    const vendor = companyAdminDataService.normalizeVendor(rawVendor);

    const orders = companyAdminDataService
      .getTenantOrders(tenantId)
      .filter((o) => o.vendorId === vendor.id && o.status === 'DELIVERED');
    const tenant = companyAdminDataService.getTenantConfig(tenantId);
    const gross = orders.reduce((s, o) => s + Number(o.totalAmount || 0), 0);
    const commissionRate = vendor.commissionRate ?? tenant?.paymentConfig?.platformCommissionPercent ?? 6;
    const tdsRate = tenant?.taxConfig?.tdsRate ?? 1;
    const commission = Math.round((gross * commissionRate) / 100);
    const tdsAmount = Math.round((gross * tdsRate) / 100);
    const netAmount = Math.max(0, gross - commission - tdsAmount);

    const batch: any = {
      id: `stl-${Date.now()}`,
      settlementNumber: `STL-${Math.floor(10000 + Math.random() * 90000)}`,
      vendorId: vendor.id,
      period: 'Admin Weekly Settlement',
      periodStart: new Date(Date.now() - 7 * 86400000).toISOString().split('T')[0],
      periodEnd: new Date().toISOString().split('T')[0],
      grossAmount: gross,
      grossRevenue: gross,
      commissionAmount: commission,
      platformCommission: commission,
      tdsAmount,
      taxDeductions: tdsAmount,
      netAmount,
      netPayable: netAmount,
      ordersCount: orders.length || 1,
      orderCount: orders.length || 1,
      status: 'PENDING',
      createdAt: new Date().toISOString(),
    };
    vendorSettlements.unshift(batch);
    void platformPersistenceService.upsert(PlatformSettlementModel, batch);
    realtimeBus.emitVendorAndAdmin(vendor.id, 'settlement.status.updated', { settlement: batch }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'SETTLEMENT_GENERATED',
      module: 'Finance',
      entityType: 'Settlement',
      entityId: batch.id,
      details: `Generated settlement ${batch.settlementNumber} (Net Rs ${batch.netAmount}) for ${vendor.businessName}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: batch };
  }

  @Patch('finance/settlements/:id/mark-paid')
  markSettlementPaid(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      paymentReference?: string;
      paymentMode?: 'NEFT' | 'IMPS' | 'RTGS' | 'RAZORPAYX';
      remarks?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'finance:settle', headerTenantId);
    const tenantVendorIds = new Set(
      companyAdminDataService.getTenantVendors(tenantId).map((v) => v.id)
    );
    const settlement = vendorSettlements.find((s) => s.id === id) as any;
    if (!settlement || !tenantVendorIds.has(settlement.vendorId)) {
      throw new NotFoundException('Settlement not found in your company.');
    }
    if (settlement.status === 'PAID') {
      throw new BadRequestException('Settlement is already marked PAID.');
    }

    const utr = (body?.paymentReference || '').trim();
    if (utr.length < 6) {
      throw new BadRequestException(
        'Verified bank UTR / payout reference number (min 6 characters) is strictly required before completing settlement.'
      );
    }

    settlement.status = 'PAID';
    settlement.utrNumber = utr;
    settlement.paymentReference = utr;
    settlement.paymentMode = body?.paymentMode || 'NEFT';
    settlement.paidAt = new Date().toISOString();
    settlement.settledBy = admin.email;
    settlement.remarks = body?.remarks || 'Settled via Company Admin Finance Desk';
    if (settlement.netAmount === undefined) settlement.netAmount = settlement.netPayable ?? 0;
    if (settlement.netPayable === undefined) settlement.netPayable = settlement.netAmount ?? 0;
    void platformPersistenceService.upsert(PlatformSettlementModel, settlement);

    vendorNotifications.unshift({
      id: `vnotif-${Date.now()}`,
      vendorId: settlement.vendorId,
      title: 'Settlement Paid',
      message: `Rs ${settlement.netAmount} credited via ${settlement.paymentMode} (UTR: ${utr}).`,
      type: 'SETTLEMENT',
      read: false,
      createdAt: new Date().toISOString(),
    } as any);

    void platformNotificationService.dispatch({
      tenantId,
      recipientRole: 'VENDOR',
      recipientId: settlement.vendorId,
      type: 'SETTLEMENT',
      title: `Settlement Paid: ${settlement.settlementNumber || settlement.id}`,
      message: `₹${Number(settlement.netAmount || 0).toLocaleString()} credited via ${settlement.paymentMode} (UTR: ${utr}).`,
      severity: 'SUCCESS',
      actionUrl: '/earnings',
      metadata: { settlementId: settlement.id, utrNumber: utr },
    });
    realtimeBus.emitVendorAndAdmin(
      settlement.vendorId,
      'settlement.status.updated',
      { settlement },
      tenantId
    );

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'SETTLEMENT_PAID',
      module: 'Finance',
      entityType: 'Settlement',
      entityId: settlement.id,
      details: `Marked settlement ${settlement.settlementNumber || settlement.id} PAID (Rs ${settlement.netAmount}, UTR: ${utr}).`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: settlement };
  }

  // ==================== 12. EMPLOYEES, ROLES & TEAM ====================

  @Get('team')
  listTeam(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'team:read', headerTenantId);
    const members = Array.from(companyAdminDataService.adminUsers.values())
      .filter((u) => u.tenantId === tenantId)
      .map(({ passwordHash, ...safe }) => safe);
    return {
      success: true,
      data: {
        members,
        roles: Object.keys(COMPANY_ADMIN_PERMISSION_MATRIX),
        permissionMatrix: COMPANY_ADMIN_PERMISSION_MATRIX,
      },
    };
  }

  @Post('team')
  inviteEmployee(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: {
      name: string;
      email: string;
      phone?: string;
      role: CompanyAdminRole;
      department?: string;
      password?: string;
    },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'team:manage', headerTenantId);
    if (!body?.name?.trim() || !body?.email?.trim() || !body?.role) {
      throw new BadRequestException('Name, email and role are required.');
    }
    const cleanEmail = body.email.trim().toLowerCase();
    const exists = Array.from(companyAdminDataService.adminUsers.values()).some(
      (u) => u.email.toLowerCase() === cleanEmail
    );
    if (exists) {
      throw new BadRequestException('An admin user with this email already exists.');
    }

    const rolePerms = COMPANY_ADMIN_PERMISSION_MATRIX[body.role];
    if (!rolePerms) throw new BadRequestException('Invalid Company Admin role.');

    const record = {
      id: `ca-usr-${Date.now()}`,
      tenantId,
      name: body.name.trim(),
      email: cleanEmail,
      phone: body.phone || '+91 98450 00000',
      role: body.role,
      permissions: [...rolePerms],
      passwordHash: companyAdminSecurityService.hashPassword(body.password || 'Buildora@123'),
      status: 'ACTIVE' as const,
      department: body.department || 'Operations',
      createdAt: new Date().toISOString(),
    };

    companyAdminDataService.adminUsers.set(record.id, record);
    void companyAdminPersistenceService.upsert(CompanyAdminUserModel, record);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'TEAM_MEMBER_ADDED',
      module: 'Team',
      entityType: 'CompanyAdminUser',
      entityId: record.id,
      details: `Invited ${record.email} as ${record.role}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    const { passwordHash, ...safe } = record;
    return { success: true, data: safe };
  }

  @Patch('team/:id')
  updateEmployee(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body()
    body?: { role?: CompanyAdminRole; status?: 'ACTIVE' | 'SUSPENDED'; permissions?: string[] },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'team:manage', headerTenantId);
    const user = companyAdminDataService.adminUsers.get(id);
    if (!user || user.tenantId !== tenantId) {
      throw new NotFoundException('Team member not found in this company.');
    }

    if (body?.role && COMPANY_ADMIN_PERMISSION_MATRIX[body.role]) {
      user.role = body.role;
      user.permissions = [...COMPANY_ADMIN_PERMISSION_MATRIX[body.role]];
    }
    if (body?.permissions) user.permissions = body.permissions;
    if (body?.status) user.status = body.status;
    void companyAdminPersistenceService.upsert(CompanyAdminUserModel, user);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'TEAM_MEMBER_UPDATED',
      module: 'Team',
      entityType: 'CompanyAdminUser',
      entityId: user.id,
      details: `Updated ${user.email} -> role=${user.role}, status=${user.status}.`,
      ipAddress: req?.ip || '127.0.0.1',
    });

    const { passwordHash, ...safe } = user;
    return { success: true, data: safe };
  }

  // ==================== 13. REPORTS & ANALYTICS ====================

  @Get('reports')
  async getReports(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Query('type') reportType = 'sales',
    @Query('from') fromDate?: string,
    @Query('to') toDate?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'reports:read', headerTenantId);
    const vendors = companyAdminDataService.getTenantVendors(tenantId);
    const products = companyAdminDataService.getTenantProducts(tenantId);
    const allOrders = companyAdminDataService.getTenantOrders(tenantId);
    const fromTs = fromDate ? new Date(fromDate).getTime() : 0;
    const toTs = toDate ? new Date(toDate).getTime() + 86400000 - 1 : Number.MAX_SAFE_INTEGER;
    const orders = allOrders.filter((o) => {
      const ts = new Date(o.createdAt || Date.now()).getTime();
      return ts >= fromTs && ts <= toTs;
    });
    const settlements = companyAdminDataService.getTenantSettlements(tenantId);
    const customers = await companyAdminDataService.listTenantCustomers(tenantId);
    const partners = Array.from(companyAdminDataService.deliveryPartners.values()).filter(
      (p) => p.tenantId === tenantId
    );

    const pool = taxonomyService.getTenantPool(tenantId);
    const salesByCategory = pool.childCategories.map((cat) => {
      const catProds = products.filter(
        (p) => p.childCategoryId === cat.id || p.categoryId === cat.id || p.categoryName === cat.name
      );
      return {
        category: cat.name,
        skuCount: catProds.length,
        stockValue: catProds.reduce(
          (s, p) => s + Number(p.stock || 0) * Number(p.sellingPrice || 0),
          0
        ),
      };
    });

    const reportRowsMap: Record<string, any[]> = {
      sales: salesByCategory,
      orders: orders.slice(0, 50).map((o: any) => ({
        orderNumber: o.orderNumber || o.id,
        customerName: o.customerName,
        status: o.status,
        paymentMethod: o.paymentMethod || 'RAZORPAY',
        paymentStatus: o.paymentStatus || 'PAID',
        razorpayPaymentId: o.razorpayPaymentId || '—',
        totalAmount: o.totalAmount,
        createdAt: o.createdAt,
      })),
      payments: orders.slice(0, 50).map((o: any) => ({
        orderNumber: o.orderNumber || o.id,
        customerName: o.customerName,
        paymentMethod: o.paymentMethod || 'RAZORPAY',
        paymentChannel: o.paymentChannelDetails || '—',
        paymentStatus: o.paymentStatus || 'PAID',
        razorpayOrderId: o.razorpayOrderId || '—',
        razorpayPaymentId: o.razorpayPaymentId || '—',
        amount: o.totalAmount,
        createdAt: o.createdAt,
      })),
      vendors: vendors.map((v) => ({
        businessName: v.businessName,
        approvalStatus: v.approvalStatus,
        skuCount: products.filter((p) => p.vendorId === v.id).length,
        commissionRate: v.commissionRate,
        fulfillmentRate: v.fulfillmentRate,
      })),
      products: products.slice(0, 50).map((p) => ({
        sku: p.sku,
        name: p.name,
        category: p.childCategoryName || p.categoryName,
        price: p.sellingPrice,
        stock: p.stock,
        approvalStatus: p.approvalStatus,
      })),
      inventory: products
        .filter((p) => p.stock <= (p.lowStockThreshold || 25))
        .map((p) => ({
          sku: p.sku,
          name: p.name,
          stock: p.stock,
          threshold: p.lowStockThreshold || 25,
          status: p.stock <= 0 ? 'OUT_OF_STOCK' : 'LOW_STOCK',
        })),
      customers: customers.map((c) => ({
        name: c.name,
        customerType: c.customerType,
        city: c.city,
        totalOrders: c.totalOrders,
        totalSpent: c.totalSpent,
      })),
      delivery: partners.map((d) => ({
        name: d.name,
        code: d.code,
        activeDeliveries: d.activeDeliveries,
        completedDeliveries: d.completedDeliveries,
        onTimeRate: d.onTimeRate,
      })),
      financial: settlements.map((s) => ({
        settlementNumber: s.settlementNumber,
        vendorName: s.vendorName || s.vendorId,
        grossAmount: s.grossRevenue,
        commissionAmount: s.platformCommission,
        netAmount: s.netPayable,
        status: s.status,
      })),
    };

    return {
      success: true,
      data: {
        reportType,
        dateRange: { from: fromDate || null, to: toDate || null },
        reportRows: reportRowsMap[reportType] || salesByCategory,
        generatedAt: new Date().toISOString(),
        salesSummary: {
          totalGross: orders.reduce((s, o) => s + Number(o.totalAmount || 0), 0),
          averageOrderValue: orders.length
            ? Math.round(
              orders.reduce((s, o) => s + Number(o.totalAmount || 0), 0) / orders.length
            )
            : 0,
          salesByCategory,
        },
        vendorPerformance: vendors.map((v) => ({
          id: v.id,
          businessName: v.businessName,
          approvalStatus: v.approvalStatus,
          fulfillmentRate: v.fulfillmentRate,
          onTimeDispatchRate: v.onTimeDispatchRate,
          skuCount: products.filter((p) => p.vendorId === v.id).length,
        })),
        inventorySummary: {
          totalSkus: products.length,
          totalStockValue: products.reduce(
            (s, p) => s + Number(p.stock || 0) * Number(p.sellingPrice || 0),
            0
          ),
          lowStockCount: products.filter(
            (p) => p.stock > 0 && p.stock <= (p.lowStockThreshold || 25)
          ).length,
          outOfStockCount: products.filter((p) => p.stock <= 0).length,
        },
        customerInsights: customers,
        deliveryMetrics: partners,
        financialSummary: {
          paidSettlements: settlements
            .filter((s) => s.status === 'PAID')
            .reduce((a, s) => a + Number(s.netAmount || 0), 0),
          pendingSettlements: settlements
            .filter((s) => s.status !== 'PAID')
            .reduce((a, s) => a + Number(s.netAmount || 0), 0),
        },
      },
    };
  }

  // ==================== 14. NOTIFICATIONS & SUPPORT ====================

  @Get('support-notifications')
  async getSupportNotifications(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'dashboard:read', headerTenantId);
    const alerts = await companyAdminDataService.getTenantAlertsAsync(tenantId);
    const adminTickets = await supportService.listAdminTickets(tenantId, {
      page: '1',
      limit: '50',
    });
    return {
      success: true,
      data: {
        alerts,
        unreadCount: alerts.filter((a) => !a.isRead).length,
        tickets: adminTickets.items,
        templates: companyAdminDataService.notificationTemplates.filter(
          (t) => t.tenantId === tenantId
        ),
      },
    };
  }

  @Patch('alerts/:id/read')
  async markAlertRead(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'dashboard:read', headerTenantId);
    const result = await companyAdminDataService.markSystemAlertRead(tenantId, id, admin);
    realtimeBus.emitToAdmin(
      'notification.updated',
      {
        action: 'MARK_READ',
        alertId: id,
        alert: result.alert,
        unreadCount: result.unreadCount,
      },
      tenantId
    );
    return {
      success: true,
      data: {
        ...result.alert,
        alert: result.alert,
        unreadCount: result.unreadCount,
      },
      unreadCount: result.unreadCount,
    };
  }

  @Post('alerts/read-all')
  async markAllAlertsRead(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'dashboard:read', headerTenantId);
    const result = await companyAdminDataService.markAllSystemAlertsRead(tenantId, admin);
    realtimeBus.emitToAdmin(
      'notification.updated',
      {
        action: 'MARK_ALL_READ',
        updatedCount: result.updatedCount,
        unreadCount: result.unreadCount,
      },
      tenantId
    );
    return {
      success: true,
      data: {
        updatedCount: result.updatedCount,
        unreadCount: result.unreadCount,
      },
      updatedCount: result.updatedCount,
      unreadCount: result.unreadCount,
    };
  }

  @Patch('tickets/:id')
  async updateTicket(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { status?: string; priority?: string; assignedTo?: string; resolutionNote?: string },
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const ticket = await supportService.adminUpdateTicket(
      tenantId,
      admin,
      id,
      body || {},
      req?.ip || '127.0.0.1'
    );
    return { success: true, data: ticket };
  }

  @Post('templates')
  async createNotificationTemplate(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; channel?: 'EMAIL' | 'SMS' | 'WHATSAPP' | 'IN_APP'; eventKey?: string; subject?: string; body?: string }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    if (!body?.name?.trim() || !body?.body?.trim()) {
      throw new BadRequestException('Template name and body are required.');
    }
    const tpl = {
      id: `tpl-${Date.now()}`,
      tenantId,
      name: body.name.trim(),
      channel: body.channel || 'EMAIL',
      eventKey: body.eventKey || 'CUSTOM_EVENT',
      subject: body.subject || body.name.trim(),
      body: body.body,
      isActive: true,
      updatedAt: new Date().toISOString(),
    };
    companyAdminDataService.notificationTemplates.push(tpl);
    await platformPersistenceService.upsert(NotificationTemplateModel, tpl);
    return { success: true, data: tpl };
  }

  @Put('templates/:id')
  async updateNotificationTemplate(
    @Param('id') id: string,
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: { name?: string; channel?: any; subject?: string; body?: string; isActive?: boolean }
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'support:manage', headerTenantId);
    const tpl = companyAdminDataService.notificationTemplates.find(
      (t) => t.id === id && t.tenantId === tenantId
    );
    if (!tpl) throw new NotFoundException('Template not found.');
    if (body?.name !== undefined) tpl.name = body.name;
    if (body?.channel !== undefined) tpl.channel = body.channel;
    if (body?.subject !== undefined) tpl.subject = body.subject;
    if (body?.body !== undefined) tpl.body = body.body;
    if (body?.isActive !== undefined) tpl.isActive = body.isActive;
    tpl.updatedAt = new Date().toISOString();
    await platformPersistenceService.upsert(NotificationTemplateModel, tpl);
    return { success: true, data: tpl };
  }

  // ==================== 15. COMPANY SETTINGS ====================

  @Get('settings')
  getSettings(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string
  ) {
    const { tenantId } = this.requireAdmin(authHeader, 'settings:read', headerTenantId);
    return {
      success: true,
      data: companyAdminDataService.tenants.get(tenantId),
    };
  }

  @Put('settings')
  updateSettings(
    @Headers('authorization') authHeader?: string,
    @Headers('x-tenant-id') headerTenantId?: string,
    @Body() body?: Record<string, any>,
    @Req() req?: any
  ) {
    const { admin, tenantId } = this.requireAdmin(authHeader, 'settings:manage', headerTenantId);
    const tenant = companyAdminDataService.tenants.get(tenantId);
    if (!tenant) throw new NotFoundException('Tenant settings not found.');

    if (body && Object.prototype.hasOwnProperty.call(body, 'supportPhone')) {
      const rawPhone = String(body.supportPhone ?? '');
      if (!/^[6-9][0-9]{9}$/.test(rawPhone)) {
        throw new BadRequestException(
          'Support phone must contain exactly 10 digits starting with 6, 7, 8, or 9 (no spaces, letters, or symbols).'
        );
      }
    }

    const updated = {
      ...tenant,
      ...body,
      id: tenantId,
      bankDetails: { ...tenant.bankDetails, ...(body?.bankDetails || {}) },
      paymentConfig: { ...tenant.paymentConfig, ...(body?.paymentConfig || {}) },
      deliveryConfig: { ...tenant.deliveryConfig, ...(body?.deliveryConfig || {}) },
      taxConfig: { ...tenant.taxConfig, ...(body?.taxConfig || {}) },
      vendorApprovalConfig: {
        ...(tenant.vendorApprovalConfig || {
          requireGstDoc: true,
          requirePanDoc: true,
          requireBankProof: true,
          autoApproveVerifiedGst: false,
          defaultCommissionPercent: 6,
        }),
        ...(body?.vendorApprovalConfig || {}),
      },
      notificationPrefs: { ...tenant.notificationPrefs, ...(body?.notificationPrefs || {}) },
      securitySettings: { ...tenant.securitySettings, ...(body?.securitySettings || {}) },
      updatedAt: new Date().toISOString(),
    };
    companyAdminDataService.tenants.set(tenantId, updated);
    void companyAdminPersistenceService.upsert(CompanyTenantModel, updated);
    realtimeBus.emitPublic('settings.updated', { updatedAt: updated.updatedAt }, tenantId);
    realtimeBus.emitToAdmin('settings.updated', { settings: updated }, tenantId);

    companyAdminDataService.recordAuditLog({
      tenantId,
      actorId: admin.sub,
      actorName: admin.name,
      actorRole: admin.role,
      action: 'COMPANY_SETTINGS_UPDATED',
      module: 'Settings',
      entityType: 'CompanyTenant',
      entityId: tenantId,
      details: 'Updated company profile, tax, payment, vendor approval, or delivery settings.',
      ipAddress: req?.ip || '127.0.0.1',
    });

    return { success: true, data: updated };
  }
}
