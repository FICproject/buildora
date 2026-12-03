import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import { vendorOrders } from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { vendorSecurityService } from '../../services/backend/api/src/modules/vendors/services/vendor-security.service';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [DeliveryController],
})
class Phase11EarningsTestModule {}

async function reqJson(
  baseUrl: string,
  method: string,
  path: string,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      'x-tenant-id': 'tenant-blr-01',
      ...headers,
    },
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function run() {
  const app = await NestFactory.create(Phase11EarningsTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);

  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;
  const suffix = Date.now().toString().slice(-6);

  const partnerAId = `dp-p11-a-${suffix}`;
  const partnerBId = `dp-p11-b-${suffix}`;
  const partnerPendId = `dp-p11-pend-${suffix}`;
  const ordNum = `BLD-P11-${suffix}`;
  const voId = `vord-${ordNum}`;
  const shipId = `shp-${ordNum}`;
  const rawAccNo = '44556677889900';

  let passed = 0;

  try {
    await deliveryPartnerPersistenceService.createPartner({
      id: partnerAId,
      tenantId: 'tenant-blr-01',
      fullName: 'Karthik Finance',
      phone: `96${suffix}11`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560001',
      role: 'DELIVERY_PARTNER',
      status: 'APPROVED',
      kycStatus: 'APPROVED',
      availabilityStatus: 'ONLINE',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: new Date().toISOString(),
      bankDetails: {
        accountHolderName: 'Karthik Finance',
        bankName: 'State Bank of India',
        accountNumberEncrypted: vendorSecurityService.encryptSensitive(rawAccNo),
        accountNumberMasked: 'XXXXXXXXXX8900',
        ifsc: 'SBIN0001234',
        accountType: 'SAVINGS',
      },
      kycDocuments: [
        {
          id: `doc-bank-${suffix}`,
          docType: 'BANK_PROOF',
          title: 'Cancelled Cheque',
          fileName: 'cheque.pdf',
          fileSize: 1200,
          mimeType: 'application/pdf',
          storageKey: `local/bank-${suffix}.pdf`,
          storageProvider: 'LOCAL_OBJECT_STORAGE',
          version: 1,
          uploadedAt: new Date().toISOString(),
          verificationStatus: 'APPROVED',
        },
      ],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    await deliveryPartnerPersistenceService.createPartner({
      id: partnerBId,
      tenantId: 'tenant-blr-01',
      fullName: 'Peer Partner',
      phone: `96${suffix}22`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560001',
      role: 'DELIVERY_PARTNER',
      status: 'APPROVED',
      kycStatus: 'APPROVED',
      availabilityStatus: 'ONLINE',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: new Date().toISOString(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    await deliveryPartnerPersistenceService.createPartner({
      id: partnerPendId,
      tenantId: 'tenant-blr-01',
      fullName: 'Pending Partner',
      phone: `96${suffix}33`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560001',
      role: 'DELIVERY_PARTNER',
      status: 'KYC_PENDING',
      kycStatus: 'SUBMITTED',
      availabilityStatus: 'OFFLINE',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: new Date().toISOString(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    const tokenA = signDeliveryPartnerAccessToken({
      partnerId: partnerAId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}11`,
      fullName: 'Karthik Finance',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}22`,
      fullName: 'Peer Partner',
      accountStatus: 'APPROVED',
    });
    const tokenPend = signDeliveryPartnerAccessToken({
      partnerId: partnerPendId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}33`,
      fullName: 'Pending Partner',
      accountStatus: 'KYC_PENDING',
    });
    const custToken = signCustomerToken({
      sub: 'cust-wallet-holder',
      tenantId: 'tenant-blr-01',
      phone: '9999988888',
      name: 'Customer Wallet User',
    });

    // Seed Customer wallet txns to verify zero leakage into Partner Wallet
    dbStore.walletTransactions.push({
      id: `wtxn-cust-${suffix}`,
      customerId: 'cust-wallet-holder',
      type: 'CREDIT',
      amount: 9999,
      description: 'Customer wallet topup',
      createdAt: new Date().toISOString(),
    } as any);

    // Seed 1 completed order 1 hour ago for Partner A
    const orderCreatedIso = new Date(Date.now() - 3 * 3600 * 1000).toISOString();
    const orderDeliveredIso = new Date(Date.now() - 3600 * 1000).toISOString();
    dbStore.orders.push({
      id: `ord-${ordNum}`,
      orderNumber: ordNum,
      tenantId: 'tenant-blr-01',
      customerId: 'cust-wallet-holder',
      customerName: 'Builder Co',
      status: 'DELIVERED',
      createdAt: orderCreatedIso,
      updatedAt: orderDeliveredIso,
    } as any);
    vendorOrders.push({
      id: voId,
      orderNumber: ordNum,
      customerOrderId: `ord-${ordNum}`,
      vendorId: 'vnd-p11-1',
      vendorName: 'BuildMart Cement',
      tenantId: 'tenant-blr-01',
      createdAt: orderCreatedIso,
      updatedAt: orderDeliveredIso,
      deliveredAt: orderDeliveredIso,
      status: 'DELIVERED',
      items: [{ productId: 'p1', sku: 'CEM', name: 'Cement', quantity: 5 }],
      deliveryAddress: { city: 'Bengaluru', pincode: '560001' },
      deliveryOption: 'STANDARD',
      subtotal: 2000,
      gstTotal: 360,
      commissionTotal: 0,
      netPayout: 2000,
      timeline: [],
    } as any);
    dbStore.shipments.push({
      id: shipId,
      orderId: `ord-${ordNum}`,
      orderNumber: ordNum,
      vendorOrderId: voId,
      vendorId: 'vnd-p11-1',
      tenantId: 'tenant-blr-01',
      status: 'DELIVERED',
      partnerId: partnerAId,
      deliveredAt: orderDeliveredIso,
      trackingEvents: [],
      createdAt: orderCreatedIso,
      updatedAt: orderDeliveredIso,
    } as any);

    const hA = { Authorization: `Bearer ${tokenA}` };
    const hB = { Authorization: `Bearer ${tokenB}` };

    // 1. Auth/Role guards
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/summary', { Authorization: `Bearer ${custToken}` })).status, 401);
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/summary', { Authorization: `Bearer ${tokenPend}` })).status, 403);
    passed += 1;
    console.log('✓ 1. Customer JWT (401) and unapproved partner (403) rejected on earnings endpoints');

    // 2. Summary honest unconfigured response + period validation + bank masking
    const sumRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/summary?period=monthly', hA);
    assert.equal(sumRes.status, 200);
    assert.equal(sumRes.data.data.configured, false);
    assert.equal(sumRes.data.data.period, 'monthly');
    assert.equal(sumRes.data.data.overview.totalEarnings, null);
    assert.equal(sumRes.data.data.deliveredCountInPeriod, 1);
    assert.equal(sumRes.data.data.capabilities.walletSupported, false);
    assert.equal(sumRes.data.data.capabilities.withdrawalSupported, false);
    assert.equal(sumRes.data.data.capabilities.incentivesSupported, false);
    assert.equal(JSON.stringify(sumRes.data).includes(rawAccNo), false, 'Raw account number must NEVER leak');
    assert.equal(sumRes.data.data.bankAccount.accountNumberMasked, 'XXXXXXXXXX8900');
    assert.equal(sumRes.data.data.bankAccount.verificationStatus, 'VERIFIED');
    assert.equal(sumRes.data.data.bankAccount.canEditInKyc, false);
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/summary?period=yearly', hA)).status, 400);
    passed += 1;
    console.log('✓ 2. Earnings summary honest unconfigured state, period validation & masked bank details verified');

    // 3. Delivery-wise earnings reuse Phase 10 safely + cross-partner isolation
    const delivRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/deliveries', hA);
    assert.equal(delivRes.status, 200);
    assert.equal(delivRes.data.configured, false);
    assert.equal(delivRes.data.items.length, 1);
    assert.equal(delivRes.data.items[0].vendorOrderId, voId);
    assert.equal(delivRes.data.items[0].financialStatus, 'UNCONFIGURED');
    assert.equal(delivRes.data.items[0].netEarning, null);

    const detailA = await reqJson(baseUrl, 'GET', `/delivery-partner/earnings/deliveries/${voId}`, hA);
    assert.equal(detailA.status, 200);
    assert.equal(detailA.data.data.orderNumber, ordNum);

    const crossDeliv = await reqJson(baseUrl, 'GET', `/delivery-partner/earnings/deliveries/${voId}`, hB);
    assert.equal(crossDeliv.status, 403);
    passed += 1;
    console.log('✓ 3. Delivery-wise earnings linkage & cross-partner 403 isolation verified');

    // 4. Customer wallet & Vendor settlements strict segregation
    const walletRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/wallet', hA);
    assert.equal(walletRes.status, 200);
    assert.equal(walletRes.data.data.supported, false);
    assert.equal(walletRes.data.data.transactions.length, 0);
    assert.equal(JSON.stringify(walletRes.data).includes('9999'), false, 'Customer wallet must never appear');

    const settRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/settlements', hA);
    assert.equal(settRes.status, 200);
    assert.equal(settRes.data.supported, false);
    assert.equal(settRes.data.withdrawalSupported, false);
    assert.equal(settRes.data.items.length, 0);
    assert.equal((await reqJson(baseUrl, 'GET', `/delivery-partner/earnings/settlements/${shipId}`, hB)).status, 403);
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/settlements/non-existent', hA)).status, 404);
    passed += 1;
    console.log('✓ 4. Wallet & settlement strict segregation (Customer/Vendor isolated) verified');

    // 5. Transactions, incentives & bank-account dedicated endpoints + read-only withdrawal guard
    const txRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/transactions', hA);
    assert.equal(txRes.status, 200);
    assert.equal(txRes.data.supported, false);

    const incRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/incentives', hA);
    assert.equal(incRes.status, 200);
    assert.equal(incRes.data.data.supported, false);

    const bankRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/bank-account', hA);
    assert.equal(bankRes.status, 200);
    assert.equal(bankRes.data.data.ifsc, 'SBIN0001234');
    assert.equal(JSON.stringify(bankRes.data).includes(rawAccNo), false);

    const noWithdrawRes = await reqJson(baseUrl, 'POST', '/delivery-partner/earnings/withdraw', hA);
    assert.equal(noWithdrawRes.status, 404);
    passed += 1;
    console.log('✓ 5. Transactions, incentives, bank-account masking & no-shadow-withdrawal enforcement verified');

    console.log(`\nALL PHASE 11 BACKEND EARNINGS & SETTLEMENTS TESTS PASSED (${passed}/5)`);
  } finally {
    for (const pid of [partnerAId, partnerBId, partnerPendId]) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(pid);
    }
    const voIdx = vendorOrders.findIndex((o) => o.id === voId);
    if (voIdx >= 0) vendorOrders.splice(voIdx, 1);
    const oIdx = dbStore.orders.findIndex((o) => o.orderNumber === ordNum);
    if (oIdx >= 0) dbStore.orders.splice(oIdx, 1);
    const sIdx = dbStore.shipments.findIndex((s) => s.id === shipId);
    if (sIdx >= 0) dbStore.shipments.splice(sIdx, 1);
    const wIdx = dbStore.walletTransactions.findIndex((w) => w.id === `wtxn-cust-${suffix}`);
    if (wIdx >= 0) dbStore.walletTransactions.splice(wIdx, 1);

    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 11 backend earnings verification failed:', err);
  process.exit(1);
});
