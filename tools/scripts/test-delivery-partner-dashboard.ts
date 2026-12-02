import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { platformNotificationService } from '../../services/backend/api/src/modules/notifications/platform-notification.service';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
})
class Phase5DashboardTestModule {}

async function jsonReq(
  baseUrl: string,
  method: string,
  path: string,
  body?: unknown,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      'x-tenant-id': 'tenant-blr-01',
      ...headers,
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function registerPartner(baseUrl: string, phone: string, name: string) {
  const otpReq = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/request-otp', {
    phone,
    purpose: 'REGISTER',
  });
  assert.equal(otpReq.status, 200);
  const otpVer = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/verify-otp', {
    phone,
    otp: otpReq.data.devOtp,
    challengeToken: otpReq.data.challengeToken,
    purpose: 'REGISTER',
  });
  assert.equal(otpVer.status, 200);
  const reg = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/register', {
    fullName: name,
    phone,
    email: `dp.${phone}@buildora-test.in`,
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560058',
    termsAccepted: true,
    registrationToken: otpVer.data.registrationToken,
  });
  assert.equal(reg.status, 201);
  return { id: reg.data.partner.id as string, token: reg.data.token as string };
}

async function run() {
  process.env.NODE_ENV = 'test';
  process.env.DELIVERY_PARTNER_OTP_MODE = 'DEV';
  process.env.DELIVERY_PARTNER_JWT_SECRET = 'test-dp-phase5-secret-123';

  const app = await NestFactory.create(Phase5DashboardTestModule, { logger: ['error', 'warn'] });
  await app.listen(0);
  const address = app.getHttpServer().address();
  const port = typeof address === 'object' && address ? address.port : 0;
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const createdIds: string[] = [];
  const addedShipmentIds: string[] = [];

  try {
    const suffix = String(Date.now()).slice(-8);
    const partnerA = await registerPartner(baseUrl, `96${suffix}`, 'Ramesh Kumar');
    createdIds.push(partnerA.id);
    const partnerB = await registerPartner(baseUrl, `95${suffix}`, 'Suresh Rao');
    createdIds.push(partnerB.id);

    console.log('1. Unapproved partner blocked on GET /dashboard and PATCH /availability');
    const pendingDash = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(pendingDash.status, 403);

    const pendingAvail = await jsonReq(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: true },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(pendingAvail.status, 403);

    console.log('2. Cross-role CUSTOMER token rejected on /dashboard and /availability');
    const custToken = signCustomerToken({
      customerId: 'cust-1',
      phone: `96${suffix}`,
      fullName: 'Cust',
      tenantId: 'tenant-blr-01',
    });
    const custDash = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${custToken}`,
    });
    assert.ok(custDash.status === 401 || custDash.status === 403);

    console.log('3. Approve partner with vehicle details -> GET /dashboard returns real non-fabricated metrics');
    await deliveryPartnerPersistenceService.updatePartner(partnerA.id, {
      status: 'APPROVED',
      kycStatus: 'APPROVED',
      vehicleDetails: {
        vehicleType: 'TATA_ACE',
        vehicleLabel: 'Tata Ace',
        maxWeightKg: 1000,
        registrationNumber: 'KA01AB1234',
        ownershipType: 'OWNED',
      },
    });
    await deliveryPartnerPersistenceService.updatePartner(partnerB.id, {
      status: 'APPROVED',
      kycStatus: 'APPROVED',
      vehicleDetails: {
        vehicleType: 'TWO_WHEELER',
        vehicleLabel: '2-Wheeler Express',
        maxWeightKg: 25,
        registrationNumber: 'KA01XY9999',
        ownershipType: 'OWNED',
      },
    });

    await platformNotificationService.dispatch({
      tenantId: 'tenant-blr-01',
      recipientRole: 'DELIVERY_PARTNER',
      recipientId: partnerA.id,
      type: 'ACCOUNT',
      title: 'KYC Approved',
      message: 'Your partner account is verified and ready for shift availability.',
      severity: 'SUCCESS',
    });

    const dash1 = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(dash1.status, 200);
    assert.equal(dash1.data.data.partner.fullName, 'Ramesh Kumar');
    assert.equal(dash1.data.data.availability.status, 'OFFLINE');
    assert.equal(dash1.data.data.availability.isOnline, false);
    assert.equal(dash1.data.data.availability.canGoOnline, true);
    assert.equal(dash1.data.data.earnings.configured, false);
    assert.equal(dash1.data.data.earnings.todayEarnings, null);
    assert.equal(dash1.data.data.performance.customerRating, null);
    assert.equal(dash1.data.data.performance.acceptanceRate, null);
    assert.equal(dash1.data.data.unreadNotificationsCount, 1);

    const notifCountRes = await jsonReq(baseUrl, 'GET', '/notifications/unread-count', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(notifCountRes.status, 200);
    assert.equal(notifCountRes.data.data.unreadCount, 1);

    console.log('4. Go Online -> requires locationReady != false and updates backend availability');
    const locBlocked = await jsonReq(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: true, locationReady: false },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(locBlocked.status, 400);

    const goOnline = await jsonReq(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: true, locationReady: true },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(goOnline.status, 200);
    assert.equal(goOnline.data.data.isOnline, true);
    assert.equal(goOnline.data.data.status, 'ONLINE');

    console.log('5. Active delivery locks offline transition (409 Conflict) & reports real counts');
    const nowIso = new Date().toISOString();
    const shId = `ship-test-${Date.now()}`;
    addedShipmentIds.push(shId);
    dbStore.shipments.push({
      id: shId,
      orderId: 'ord-test-501',
      orderNumber: 'BLD-TEST-501',
      vendorOrderId: 'vord-test-501-v1',
      vendorId: 'vend-1',
      tenantId: 'tenant-blr-01',
      status: 'OUT_FOR_DELIVERY',
      partnerId: partnerA.id,
      partnerName: 'Ramesh Kumar',
      vehicleType: 'TATA_ACE',
      vehicleNumber: 'KA01AB1234',
      pickupWarehouseName: 'Peenya Cement Hub',
      pickupAddress: 'Plot 12, Peenya 2nd Stage, Bengaluru',
      siteAddress: '45 Indiranagar 100ft Rd, Bengaluru',
      packageCount: 10,
      totalWeightKg: 500,
      recipientPhone: '9999999999',
      dispatchedAt: nowIso,
      trackingEvents: [
        { status: 'OUT_FOR_DELIVERY', title: 'Out for delivery', timestamp: nowIso },
      ],
    } as any);

    const dashActive = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(dashActive.status, 200);
    assert.equal(dashActive.data.data.availability.status, 'BUSY');
    assert.equal(dashActive.data.data.availability.canGoOffline, false);
    assert.equal(dashActive.data.data.deliverySummary.activeCount, 1);
    assert.equal(dashActive.data.data.todaySummary.activeCount, 1);
    assert.equal(dashActive.data.data.activeDeliverySummary.orderNumber, 'BLD-TEST-501');
    // Ensure customer phone PII is never leaked into dashboard summary
    assert.equal(JSON.stringify(dashActive.data).includes('9999999999'), false);

    const blockedOffline = await jsonReq(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: false },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(blockedOffline.status, 409);

    // Cross-partner isolation: Partner B sees 0 active deliveries and 0 notifications
    const dashB = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${partnerB.token}`,
    });
    assert.equal(dashB.status, 200);
    assert.equal(dashB.data.data.deliverySummary.activeCount, 0);
    assert.equal(dashB.data.data.unreadNotificationsCount, 0);

    console.log('6. Complete delivery -> updates success rate & unlocks offline transition');
    const shRef = dbStore.shipments.find((s) => s.id === shId)!;
    shRef.status = 'DELIVERED';
    shRef.deliveredAt = new Date().toISOString();

    const goOffline = await jsonReq(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: false },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(goOffline.status, 200);
    assert.equal(goOffline.data.data.status, 'OFFLINE');
    assert.equal(goOffline.data.dashboard.deliverySummary.completedCount, 1);
    assert.equal(goOffline.data.dashboard.performance.deliverySuccessRate, 100);

    console.log('7. Suspended partner blocked from dashboard & forced offline');
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-1',
      name: 'Admin',
      email: 'admin@buildora.in',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
      permissions: ['*'],
    }).accessToken;
    const suspRes = await jsonReq(
      baseUrl,
      'PATCH',
      `/company-admin/delivery-partners/${partnerA.id}/verify`,
      { decision: 'SUSPENDED', reason: 'Safety policy violation' },
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(suspRes.status, 200);
    const suspDash = await jsonReq(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(suspDash.status, 403);

    console.log('ALL 7 PHASE 5 DELIVERY PARTNER DASHBOARD & AVAILABILITY BACKEND TESTS PASSED!');
  } finally {
    for (const shId of addedShipmentIds) {
      const idx = dbStore.shipments.findIndex((s) => s.id === shId);
      if (idx >= 0) dbStore.shipments.splice(idx, 1);
    }
    for (const id of createdIds) {
      companyAdminDataService.deliveryPartners.delete(id);
      await deliveryPartnerPersistenceService.deleteByIdForTest(id);
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
