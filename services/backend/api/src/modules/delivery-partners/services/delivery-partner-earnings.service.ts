import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { dbStore } from '../../../database/store';
import { deliveryHistoryService } from '../../delivery/services/delivery-history.service';
import { canPartnerEditKyc } from '../delivery-partner-kyc.util';
import { DeliveryPartnerProfileRecord } from './delivery-partner-persistence.service';

export type EarningsPeriod = 'daily' | 'weekly' | 'monthly';

const VALID_PERIODS = new Set<string>(['daily', 'weekly', 'monthly']);

function parseBoundary(raw: string | undefined, endOfDay: boolean): number | null {
  if (!raw || !raw.trim()) return null;
  const clean = raw.trim();
  const isDateOnly = /^\d{4}-\d{2}-\d{2}$/.test(clean);
  const normalized = isDateOnly
    ? `${clean}T${endOfDay ? '23:59:59.999' : '00:00:00.000'}Z`
    : clean;
  const ms = Date.parse(normalized);
  if (!Number.isFinite(ms)) {
    throw new BadRequestException(
      `Invalid date filter "${clean}". Expected ISO date or YYYY-MM-DD.`
    );
  }
  return ms;
}

class DeliveryPartnerEarningsService {
  public buildMaskedBankAccount(partner: DeliveryPartnerProfileRecord) {
    const docs = Array.isArray(partner.kycDocuments) ? partner.kycDocuments : [];
    const bankDocs = docs
      .filter((d) => d.docType === 'BANK_PROOF')
      .sort((a, b) => Number(b.version || 1) - Number(a.version || 1));
    const latestBankDoc = bankDocs[0] || null;
    const bank = partner.bankDetails;
    const editableInKyc = canPartnerEditKyc(partner);

    const kycApproved =
      partner.kycStatus === 'APPROVED' || partner.kycStatus === 'VERIFIED';

    let verificationStatus = 'NOT_SUBMITTED';
    if (latestBankDoc?.verificationStatus === 'APPROVED' || kycApproved) {
      verificationStatus = 'VERIFIED';
    } else if (latestBankDoc?.verificationStatus === 'REJECTED') {
      verificationStatus = 'REJECTED';
    } else if (bank?.accountNumberEncrypted) {
      verificationStatus = 'PENDING_VERIFICATION';
    }

    return {
      isRegistered: Boolean(bank?.accountNumberEncrypted || bank?.ifsc),
      accountHolderName: bank?.accountHolderName || null,
      bankName: bank?.bankName || null,
      accountNumberMasked: bank?.accountNumberMasked || null,
      ifsc: bank?.ifsc || null,
      accountType: bank?.accountType || null,
      verificationStatus,
      bankProofDocumentStatus: latestBankDoc?.verificationStatus || null,
      bankProofRejectionReason: latestBankDoc?.rejectionReason || null,
      kycStatus: partner.kycStatus,
      canEditInKyc: editableInKyc,
      editLockReason: editableInKyc
        ? null
        : 'Bank details are locked after KYC approval. Contact Support or wait for Admin bank-change workflow.',
    };
  }

  private resolvePeriodBounds(
    period: EarningsPeriod,
    fromRaw?: string,
    toRaw?: string
  ): {
    fromIso?: string;
    toIso?: string;
  } {
    const fromMs = parseBoundary(fromRaw, false);
    const toMs = parseBoundary(toRaw, true);
    if (fromMs !== null && toMs !== null && fromMs > toMs) {
      throw new BadRequestException(
        'The "from" date filter cannot be after the "to" date filter.'
      );
    }
    if (fromMs !== null || toMs !== null) {
      return {
        fromIso: fromMs !== null ? new Date(fromMs).toISOString() : undefined,
        toIso: toMs !== null ? new Date(toMs).toISOString() : undefined,
      };
    }

    const now = new Date();
    const todayStart = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate())
    );
    if (period === 'daily') {
      return {
        fromIso: todayStart.toISOString(),
        toIso: now.toISOString(),
      };
    }
    if (period === 'weekly') {
      const weekStart = new Date(todayStart.getTime() - 6 * 86400000);
      return {
        fromIso: weekStart.toISOString(),
        toIso: now.toISOString(),
      };
    }
    const monthStart = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1)
    );
    return {
      fromIso: monthStart.toISOString(),
      toIso: now.toISOString(),
    };
  }

  private getCapabilitiesMeta() {
    return {
      earningsConfigured: false,
      walletSupported: false,
      settlementsSupported: false,
      withdrawalSupported: false,
      automaticSettlementSupported: false,
      incentivesSupported: false,
      breakdownConfigured: false,
      bankRegistrationSupportedInKyc: true,
      postKycBankEditSupported: false,
      missingCapabilities: [
        'Delivery Partner tariff / payout commission rules are not configured on the backend yet.',
        'Delivery Partner Wallet (delivery_partner_wallet_txns) does not exist yet; Customer & Vendor wallets remain strictly segregated.',
        'Delivery Partner settlements, automatic payout jobs, and RazorpayX bank transfer rails are not configured yet.',
        'Delivery Partner manual withdrawal requests are not configured on the backend.',
        'Incentive & bonus campaign configuration engine is not configured yet.',
      ],
    };
  }

  async getBankAccount(partner: DeliveryPartnerProfileRecord) {
    return {
      success: true,
      data: this.buildMaskedBankAccount(partner),
    };
  }

  async getSummary(
    partner: DeliveryPartnerProfileRecord,
    query: { period?: string; from?: string; to?: string }
  ) {
    const rawPeriod = String(query.period || 'weekly').trim().toLowerCase();
    if (!VALID_PERIODS.has(rawPeriod)) {
      throw new BadRequestException(
        `Unsupported period "${query.period}". Allowed values: daily, weekly, monthly.`
      );
    }
    const period = rawPeriod as EarningsPeriod;
    const bounds = this.resolvePeriodBounds(period, query.from, query.to);

    const historyInWindow = await deliveryHistoryService.listHistory(
      {
        role: 'DELIVERY_PARTNER',
        id: partner.id,
        name: partner.fullName,
        tenantId: partner.tenantId,
      },
      {
        status: 'COMPLETED',
        from: bounds.fromIso,
        to: bounds.toIso,
        page: 1,
        limit: 1,
      }
    );

    const totalCompletedAllTime = await deliveryHistoryService.listHistory(
      {
        role: 'DELIVERY_PARTNER',
        id: partner.id,
        name: partner.fullName,
        tenantId: partner.tenantId,
      },
      { status: 'COMPLETED', page: 1, limit: 1 }
    );

    const caps = this.getCapabilitiesMeta();

    return {
      success: true,
      data: {
        configured: false,
        period,
        currency: 'INR',
        from: bounds.fromIso || null,
        to: bounds.toIso || null,
        overview: {
          todayEarnings: null,
          weekEarnings: null,
          monthEarnings: null,
          periodEarnings: null,
          totalEarnings: null,
          pendingEarnings: null,
          availableBalance: null,
          totalSettled: null,
        },
        deliveredCountInPeriod: historyInWindow.pagination.totalItems,
        totalCompletedDeliveries: totalCompletedAllTime.pagination.totalItems,
        lastUpdatedAt: new Date().toISOString(),
        unavailableReason:
          'Earnings & settlement ledger is not configured yet on the backend. Completed deliveries are tracked while payout rules await backend configuration.',
        bankAccount: this.buildMaskedBankAccount(partner),
        capabilities: caps,
      },
    };
  }

  async listDeliveryEarnings(
    partner: DeliveryPartnerProfileRecord,
    query: {
      status?: string;
      from?: string;
      to?: string;
      search?: string;
      page?: string | number;
      limit?: string | number;
    }
  ) {
    const rawStatus = String(query.status || 'COMPLETED').trim().toUpperCase();
    const mappedHistoryStatus =
      rawStatus === 'ALL' ||
      rawStatus === 'COMPLETED' ||
      rawStatus === 'FAILED' ||
      rawStatus === 'CANCELLED'
        ? rawStatus
        : 'COMPLETED';

    const historyRes = await deliveryHistoryService.listHistory(
      {
        role: 'DELIVERY_PARTNER',
        id: partner.id,
        name: partner.fullName,
        tenantId: partner.tenantId,
      },
      {
        status: mappedHistoryStatus,
        from: query.from,
        to: query.to,
        search: query.search,
        page: query.page,
        limit: query.limit,
        sort: 'newest',
      }
    );

    const items = historyRes.items.map((h: any) => ({
      id: `earn-${h.vendorOrderId}`,
      vendorOrderId: h.vendorOrderId,
      orderNumber: h.orderNumber,
      shipmentId: h.shipmentId,
      vendorName: h.vendorName,
      deliveryDate: h.delivery?.deliveredAt || h.eventTimestamp || null,
      deliveryStatus: h.historyCategory,
      isMultiVendorSplit: Boolean(h.isMultiVendorSplit),
      financialStatus: 'UNCONFIGURED',
      configured: false,
      baseEarning: null,
      incentive: null,
      bonus: null,
      deduction: null,
      netEarning: null,
      currency: 'INR',
      breakdown: [] as Array<Record<string, any>>,
      unavailableReason:
        'Per-delivery earning tariff rules are pending backend configuration.',
    }));

    return {
      success: true,
      configured: false,
      currency: 'INR',
      items,
      pagination: historyRes.pagination,
      unavailableReason:
        'Delivery-wise payouts await backend commission & tariff ledger configuration.',
    };
  }

  async getDeliveryEarningDetail(
    partner: DeliveryPartnerProfileRecord,
    id: string
  ) {
    const detailRes = await deliveryHistoryService.getHistoryDetail(
      {
        role: 'DELIVERY_PARTNER',
        id: partner.id,
        name: partner.fullName,
        tenantId: partner.tenantId,
      },
      id
    );
    const h = detailRes.data as any;

    return {
      success: true,
      data: {
        id: `earn-${h.vendorOrderId}`,
        vendorOrderId: h.vendorOrderId,
        orderNumber: h.orderNumber,
        shipmentId: h.shipmentId,
        vendorName: h.vendorName,
        deliveryDate: h.delivery?.deliveredAt || h.eventTimestamp || null,
        deliveryStatus: h.historyCategory,
        financialStatus: 'UNCONFIGURED',
        configured: false,
        baseEarning: null,
        incentive: null,
        bonus: null,
        deduction: null,
        netEarning: null,
        currency: 'INR',
        breakdown: [],
        unavailableReason:
          'Detailed earning components are pending backend tariff configuration.',
      },
    };
  }

  async getWallet(
    partner: DeliveryPartnerProfileRecord,
    query: { from?: string; to?: string; page?: string | number; limit?: string | number }
  ) {
    parseBoundary(query.from, false);
    parseBoundary(query.to, true);
    const page = Math.max(1, Number.parseInt(String(query.page ?? '1'), 10) || 1);
    const limit = Math.min(
      50,
      Math.max(1, Number.parseInt(String(query.limit ?? '15'), 10) || 15)
    );

    // Strictly isolated: NEVER query dbStore.walletTransactions (Customer-only).
    return {
      success: true,
      data: {
        partnerId: partner.id,
        supported: false,
        currency: 'INR',
        currentBalance: null,
        availableBalance: null,
        pendingBalance: null,
        transactions: [],
        pagination: {
          page,
          limit,
          totalItems: 0,
          totalPages: 0,
          hasNextPage: false,
          hasPreviousPage: false,
        },
        unavailableReason:
          'A dedicated Delivery Partner Wallet ledger does not exist in BUILDORA 60 yet. Customer and Vendor wallets remain strictly segregated.',
      },
    };
  }

  async listSettlements(
    partner: DeliveryPartnerProfileRecord,
    query: {
      status?: string;
      search?: string;
      from?: string;
      to?: string;
      page?: string | number;
      limit?: string | number;
    }
  ) {
    parseBoundary(query.from, false);
    parseBoundary(query.to, true);
    const page = Math.max(1, Number.parseInt(String(query.page ?? '1'), 10) || 1);
    const limit = Math.min(
      50,
      Math.max(1, Number.parseInt(String(query.limit ?? '15'), 10) || 15)
    );

    // Strictly isolated: NEVER read vendorSettlements (`platform_settlements`, vendor-only).
    return {
      success: true,
      supported: false,
      withdrawalSupported: false,
      automaticSettlementSupported: false,
      currency: 'INR',
      items: [],
      pagination: {
        page,
        limit,
        totalItems: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      },
      bankAccount: this.buildMaskedBankAccount(partner),
      unavailableReason:
        'Delivery Partner settlement batches & bank payout rails are not configured on the backend yet.',
    };
  }

  async getSettlementDetail(
    partner: DeliveryPartnerProfileRecord,
    settlementId: string
  ) {
    const cleanId = String(settlementId || '').trim();
    if (!cleanId) {
      throw new BadRequestException('Settlement ID is required.');
    }

    // Check if an unauthorized shipment ID or foreign entity was passed cleanly vs missing settlement.
    const shipMatch = (dbStore.shipments || []).find(
      (s) => s.tenantId === partner.tenantId && s.id === cleanId
    );
    if (shipMatch && shipMatch.partnerId && shipMatch.partnerId !== partner.id) {
      throw new ForbiddenException(
        'You are not authorized to access another partner’s financial record.'
      );
    }

    throw new NotFoundException(
      `Settlement record "${cleanId}" was not found. Delivery Partner settlement batches are not configured yet.`
    );
  }

  async listTransactions(
    _partner: DeliveryPartnerProfileRecord,
    query: {
      type?: string;
      from?: string;
      to?: string;
      page?: string | number;
      limit?: string | number;
    }
  ) {
    parseBoundary(query.from, false);
    parseBoundary(query.to, true);
    const page = Math.max(1, Number.parseInt(String(query.page ?? '1'), 10) || 1);
    const limit = Math.min(
      50,
      Math.max(1, Number.parseInt(String(query.limit ?? '15'), 10) || 15)
    );

    return {
      success: true,
      supported: false,
      currency: 'INR',
      items: [],
      pagination: {
        page,
        limit,
        totalItems: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      },
      unavailableReason:
        'Delivery Partner financial ledger transactions are not enabled yet on the backend.',
    };
  }

  async listIncentives(_partner: DeliveryPartnerProfileRecord) {
    return {
      success: true,
      data: {
        supported: false,
        currency: 'INR',
        activeCampaigns: [],
        completedIncentives: [],
        unavailableReason:
          'Delivery Partner incentive and bonus campaigns are not configured on the backend yet.',
      },
    };
  }
}

export const deliveryPartnerEarningsService =
  new DeliveryPartnerEarningsService();
