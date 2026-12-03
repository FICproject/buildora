import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { io as ioClient } from 'socket.io-client';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { CompanyAdminController } from '../../services/backend/api/src/modules/company-admin/controllers/company-admin.controller';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { deliveryDispatchOfferService } from '../../services/backend/api/src/modules/delivery/services/delivery-dispatch-offer.service';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryLocationService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-location.service';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { OrdersController } from '../../services/backend/api/src/modules/orders/controllers/orders.controller';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import {
  VendorController,
  vendorOrders,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [
    DeliveryController,
    OrdersController,
    VendorController,
    CompanyAdminController,
  ],
})
class Phase9LocationTestModule {}

async function reqJson(
  baseUrl: string,
  method: string,
  path: string,
  body?: Record<string, unknown>,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      'x-tenant-id': 'tenant-blr-01',
      ...headers,
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function run() {
  const app = await NestFactory.create(Phase9LocationTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);
  const addr = app.getHttpServer().address() as { port: number };
  const origin = `http://127.0.0.1:${addr.port}`;
  const baseUrl = `${origin}/api/v1`;

  const suffix = Date.now().toString().slice(-6);
  const partnerAId = `dp-p9-a-${suffix}`;
  const partnerBId = `dp-p9-b-${suffix}`;
  const partnerIdleId = `dp-p9-idle-${suffix}`;
  const partnerOfflineId = `dp-p9-off-${suffix}`;
  const partnerKycPendingId = `dp-p9-kyc-${suffix}`;

  const mvOrderNum = `BLD-P9-MV-${suffix}`;
  const mvVo1Id = `vord-${mvOrderNum}-v1`;
  const mvVo2Id = `vord-${mvOrderNum}-v2`;
  const cancelOrderNum = `BLD-P9-CAN-${suffix}`;
  const cancelVoId = `vord-${cancelOrderNum}-v1`;

  const createdPartnerIds = [
    partnerAId,
    partnerBId,
    partnerIdleId,
    partnerOfflineId,
    partnerKycPendingId,
  ];
  const createdOrderNums = [mvOrderNum, cancelOrderNum];
  const createdVoIds = [mvVo1Id, mvVo2Id, cancelVoId];

  try {
    for (const cfg of [
      { id: partnerAId, phone: `97${suffix}11`, name: 'Surya Tracker', avail: 'ONLINE', status: 'APPROVED', kyc: 'APPROVED' },
      { id: partnerBId, phone: `97${suffix}22`, name: 'Ravi Peer', avail: 'ONLINE', status: 'APPROVED', kyc: 'APPROVED' },
      { id: partnerIdleId, phone: `97${suffix}33`, name: 'Idle Partner', avail: 'ONLINE', status: 'APPROVED', kyc: 'APPROVED' },
      { id: partnerOfflineId, phone: `97${suffix}44`, name: 'Offline Partner', avail: 'OFFLINE', status: 'APPROVED', kyc: 'APPROVED' },
      { id: partnerKycPendingId, phone: `97${suffix}55`, name: 'Pending Partner', avail: 'ONLINE', status: 'KYC_PENDING', kyc: 'SUBMITTED' },
    ]) {
      await deliveryPartnerPersistenceService.createPartner({
        id: cfg.id,
        tenantId: 'tenant-blr-01',
        fullName: cfg.name,
        phone: cfg.phone,
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560001',
        role: 'DELIVERY_PARTNER',
        status: cfg.status as any,
        kycStatus: cfg.kyc as any,
        availabilityStatus: cfg.avail as any,
        isPhoneVerified: true,
        termsAccepted: true,
        termsAcceptedAt: new Date().toISOString(),
        vehicleDetails: {
          vehicleType: 'TATA_ACE',
          vehicleLabel: 'Tata Ace',
          maxWeightKg: 1000,
          registrationNumber: `KA01P9${suffix.slice(-4)}`,
          ownershipType: 'OWNED',
        },
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      });
    }

    const tokenA = signDeliveryPartnerAccessToken({
      sub: partnerAId,
      partnerId: partnerAId,
      tenantId: 'tenant-blr-01',
      phone: `97${suffix}11`,
      fullName: 'Surya Tracker',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      sub: partnerBId,
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `97${suffix}22`,
      fullName: 'Ravi Peer',
      accountStatus: 'APPROVED',
    });
    const tokenIdle = signDeliveryPartnerAccessToken({
      sub: partnerIdleId,
      partnerId: partnerIdleId,
      tenantId: 'tenant-blr-01',
      phone: `97${suffix}33`,
      fullName: 'Idle Partner',
      accountStatus: 'APPROVED',
    });
    const tokenOffline = signDeliveryPartnerAccessToken({
      sub: partnerOfflineId,
      partnerId: partnerOfflineId,
      tenantId: 'tenant-blr-01',
      phone: `97${suffix}44`,
      fullName: 'Offline Partner',
      accountStatus: 'APPROVED',
    });
    const tokenKyc = signDeliveryPartnerAccessToken({
      sub: partnerKycPendingId,
      partnerId: partnerKycPendingId,
      tenantId: 'tenant-blr-01',
      phone: `97${suffix}55`,
      fullName: 'Pending Partner',
      accountStatus: 'KYC_PENDING',
    });

    const custAToken = signCustomerToken({
      id: 'cust-p9-a',
      name: 'Customer Alpha',
      email: 'a@buildora.in',
      phone: '9888855555',
      tenantId: 'tenant-blr-01',
    }).accessToken;
    const custBToken = signCustomerToken({
      id: 'cust-p9-b',
      name: 'Customer Beta',
      email: 'b@buildora.in',
      phone: '9888844444',
      tenantId: 'tenant-blr-01',
    }).accessToken;

    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-p9-1',
      tenantId: 'tenant-blr-01',
      name: 'Ops Admin',
      email: 'ops@buildora.in',
      role: 'COMPANY_OWNER',
      permissions: ['*'],
    }).accessToken;

    const wh1Id = `wh-p9-v1-${suffix}`;
    const wh2Id = `wh-p9-v2-${suffix}`;
    vendorWarehouses.push(
      {
        id: wh1Id,
        vendorId: 'v1',
        warehouseName: 'Bommanahalli Depot',
        address: 'Plot 8, Hosur Rd, Bommanahalli',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560068',
        latitude: 12.9081,
        longitude: 77.6245,
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any,
      {
        id: wh2Id,
        vendorId: 'v2',
        warehouseName: 'Whitefield Hub',
        address: 'ITPL Rd, Whitefield',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
        latitude: 12.9698,
        longitude: 77.7499,
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any
    );

    const seedOrder = (
      ordNum: string,
      customerId: string,
      splits: Array<{ voId: string; vendorId: string; whId: string; whName: string }>
    ) => {
      dbStore.orders.push({
        id: `ord-${ordNum}`,
        orderNumber: ordNum,
        tenantId: 'tenant-blr-01',
        customerId,
        customerName: 'Customer Alpha',
        customerPhone: '9888855555',
        status: 'READY_FOR_DISPATCH',
        paymentMethod: 'COD',
        paymentStatus: 'PENDING',
        items: [],
        grandTotal: 5500,
        deliveryAddress: {
          recipientName: 'Site Alpha',
          mobile: '9888855555',
          building: 'Plot 24',
          area: 'HSR Layout',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560102',
          latitude: 12.9121,
          longitude: 77.6446,
        },
        createdAt: new Date().toISOString(),
      } as any);

      for (const sp of splits) {
        vendorOrders.push({
          id: sp.voId,
          orderNumber: ordNum,
          customerOrderId: `ord-${ordNum}`,
          vendorId: sp.vendorId,
          vendorName: `Supplier ${sp.vendorId}`,
          tenantId: 'tenant-blr-01',
          status: 'READY_FOR_PICKUP',
          readyForPickupAt: new Date().toISOString(),
          pickupWarehouseId: sp.whId,
          pickupWarehouseName: sp.whName,
          pickupAddressSnapshot: `${sp.whName}, Bengaluru`,
          items: [
            {
              productId: 'prod-1',
              sku: 'CEM-53',
              name: 'Ultratech OPC 53',
              unit: 'Bag',
              quantity: 6,
              unitPrice: 400,
              gstAmount: 240,
              totalAmount: 2640,
              commissionRate: 5,
              commissionAmount: 120,
              netPayout: 2520,
            },
          ],
          packingDetails: { packageCount: 6, totalWeightKg: 300 },
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString(),
        } as any);
      }
    };

    seedOrder(mvOrderNum, 'cust-p9-a', [
      { voId: mvVo1Id, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
      { voId: mvVo2Id, vendorId: 'v2', whId: wh2Id, whName: 'Whitefield Hub' },
    ]);
    seedOrder(cancelOrderNum, 'cust-p9-a', [
      { voId: cancelVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
    ]);

    const hA = { Authorization: `Bearer ${tokenA}` };
    const hB = { Authorization: `Bearer ${tokenB}` };

    // 1. Offline / KYC_PENDING / Idle partners blocked cleanly
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 12.91, lng: 77.62 }, { Authorization: `Bearer ${tokenKyc}` })).status,
      403
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 12.91, lng: 77.62 }, { Authorization: `Bearer ${tokenOffline}` })).status,
      409
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 12.91, lng: 77.62 }, { Authorization: `Bearer ${tokenIdle}` })).status,
      409
    );
    const idleActiveRes = await reqJson(baseUrl, 'GET', '/delivery-partner/location/active', undefined, {
      Authorization: `Bearer ${tokenIdle}`,
    });
    assert.equal(idleActiveRes.status, 200);
    assert.equal(idleActiveRes.data.trackingAuthorized, false);
    console.log('1. Unapproved (403), Offline (409), and Idle partner without active delivery (409) blocked');

    // Accept Split 1 (A) and Split 2 (B)
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/accept`, { vendorOrderId: mvVo1Id }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/accept`, { vendorOrderId: mvVo2Id }, hB)).status,
      201
    );

    // 2. Bounds, Zero Island, Negative Accuracy & Cross-Partner Ownership checks
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 200, lng: 77.62 }, hA)).status,
      400
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 0, lng: 0 }, hA)).status,
      400
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 12.91, lng: 77.62, accuracyMeters: -5 }, hA)).status,
      400
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', '/delivery-partner/location', { lat: 12.91, lng: 77.62, vendorOrderId: mvVo2Id }, hA)).status,
      403
    );
    console.log('2. Bounds, zero-coord (400), negative accuracy (400), and cross-partner assignment (403) rejected');

    // 3. Pre-pickup (ASSIGNED): Partner A sends ping -> visible to Admin, hidden from Customer until pickup
    const tPre = new Date(Date.now() - 10_000).toISOString();
    const prePing = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.905, lng: 77.621, accuracyMeters: 12.4, recordedAt: tPre },
      hA
    );
    assert.equal(prePing.status, 201);
    assert.equal(prePing.data.accepted, true);

    const custPreTrack = await reqJson(baseUrl, 'GET', `/orders/${mvOrderNum}/track`, undefined, {
      Authorization: `Bearer ${custAToken}`,
    });
    assert.equal(custPreTrack.status, 200);
    const custSplit1Pre = custPreTrack.data.data.shipments.find((s: any) => s.vendorOrderId === mvVo1Id);
    assert.equal(custSplit1Pre.liveCoordinates, null, 'Customer must NOT see partner GPS prior to pickup');

    const adminPre = await reqJson(baseUrl, 'GET', '/company-admin/delivery/live-tracking', undefined, {
      Authorization: `Bearer ${adminToken}`,
    });
    assert.equal(adminPre.status, 200);
    const adminEntry = adminPre.data.data.find((d: any) => d.vendorOrderId === mvVo1Id);
    assert.equal(adminEntry.liveCoordinates.latitude, 12.905);
    console.log('3. Pre-pickup GPS visible to Admin monitor and hidden from Customer privacy view');

    // 4. Monotonic Timestamp Rejection + Rapid Rate Limiting
    const olderIso = new Date(Date.now() - 60_000).toISOString();
    // Same instant (< 2000ms) -> 429
    const burstRes = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.906, lng: 77.622, recordedAt: new Date().toISOString() },
      hA
    );
    assert.equal(burstRes.status, 429);

    deliveryLocationService.resetPartnerRateLimitForTest(partnerAId);
    const staleRes = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.899, lng: 77.599, recordedAt: olderIso },
      hA
    );
    assert.equal(staleRes.status, 201);
    assert.equal(staleRes.data.accepted, false);
    assert.equal(staleRes.data.reason, 'STALE_TIMESTAMP');
    console.log('4. Burst rate-limit returns 429 and out-of-order stale timestamp is ignored safely');

    // 5. Post-Pickup + Out for Delivery: Partner A ping -> Authorized Customer sees live coords, Customer B blocked (403), Split B isolated
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/pickup`, { vendorOrderId: mvVo1Id }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/out-for-delivery`, { vendorOrderId: mvVo1Id }, hA)).status,
      201
    );

    deliveryLocationService.resetPartnerRateLimitForTest(partnerAId);
    const tPost = new Date().toISOString();
    const postPing = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.911, lng: 77.641, accuracyMeters: 8.5, speedMps: 6.2, recordedAt: tPost },
      hA
    );
    assert.equal(postPing.status, 201);
    assert.equal(postPing.data.accepted, true);

    const custPostTrack = await reqJson(baseUrl, 'GET', `/orders/${mvOrderNum}/track`, undefined, {
      Authorization: `Bearer ${custAToken}`,
    });
    const custSplit1 = custPostTrack.data.data.shipments.find((s: any) => s.vendorOrderId === mvVo1Id);
    const custSplit2 = custPostTrack.data.data.shipments.find((s: any) => s.vendorOrderId === mvVo2Id);
    assert.equal(custSplit1.liveCoordinates.latitude, 12.911);
    assert.equal(custSplit1.isLiveLocationStale, false);
    assert.equal(custSplit2.liveCoordinates, null, 'Split B must remain isolated from Split A GPS');

    // Customer B cannot track Customer A's order; non-admin blocked from Admin live tracking
    assert.equal(
      (await reqJson(baseUrl, 'GET', `/orders/${mvOrderNum}/track`, undefined, { Authorization: `Bearer ${custBToken}` })).status,
      403
    );
    const partnerAdminAttempt = await reqJson(
      baseUrl,
      'GET',
      '/company-admin/delivery/live-tracking',
      undefined,
      hA
    );
    assert.ok(
      partnerAdminAttempt.status === 401 || partnerAdminAttempt.status === 403
    );
    const limitedAdminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-limited',
      tenantId: 'tenant-blr-01',
      name: 'Limited Staff',
      email: 'staff@buildora.in',
      role: 'SUPPORT',
      permissions: ['tickets:read'],
    }).accessToken;
    assert.equal(
      (
        await reqJson(baseUrl, 'GET', '/company-admin/delivery/live-tracking', undefined, {
          Authorization: `Bearer ${limitedAdminToken}`,
        })
      ).status,
      403
    );
    console.log('5. Post-pickup live GPS feeds Customer A Split 1 only; Customer B & Partner rejected on unauthorized tracking (403)');

    // 6. Socket.IO authenticated ping & cross-role socket authorization + broadcast test
    const custSocket = ioClient(`${origin}/realtime`, {
      transports: ['websocket'],
      auth: { token: custAToken, tenantId: 'tenant-blr-01', portal: 'CUSTOMER' },
      forceNew: true,
    });
    const adminSocket = ioClient(`${origin}/realtime`, {
      transports: ['websocket'],
      auth: { token: adminToken, tenantId: 'tenant-blr-01', portal: 'COMPANY_ADMIN' },
      forceNew: true,
    });
    const partnerSocket = ioClient(`${origin}/realtime`, {
      transports: ['websocket'],
      auth: { token: tokenA, tenantId: 'tenant-blr-01', portal: 'DELIVERY_PARTNER' },
      forceNew: true,
    });

    await Promise.all([
      new Promise<void>((res) => custSocket.once('connect', () => res())),
      new Promise<void>((res) => adminSocket.once('connect', () => res())),
      new Promise<void>((res) => partnerSocket.once('connect', () => res())),
    ]);

    // Unauthorized customer socket ping rejected with realtime:error
    const custErrPromise = new Promise<any>((res) =>
      custSocket.once('realtime:error', (p) => res(p))
    );
    custSocket.emit('delivery.location.ping', { lat: 12.912, lng: 77.643 });
    const custErr = await custErrPromise;
    assert.ok(String(custErr.message).includes('Unauthorized'));

    // Authenticated Partner socket ping broadcasts to Customer A & Admin
    deliveryLocationService.resetPartnerRateLimitForTest(partnerAId);
    const custUpdatePromise = new Promise<any>((res) =>
      custSocket.once('delivery.location.updated', (p) => res(p))
    );
    const adminUpdatePromise = new Promise<any>((res) =>
      adminSocket.once('delivery.location.updated', (p) => res(p))
    );
    partnerSocket.emit('delivery.location.ping', {
      lat: 12.9119,
      lng: 77.6442,
      accuracyMeters: 6.0,
    });
    const [custEvt, adminEvt] = await Promise.all([custUpdatePromise, adminUpdatePromise]);
    assert.equal(custEvt.liveCoordinates.latitude, 12.9119);
    assert.equal(adminEvt.coordinates.latitude, 12.9119);

    custSocket.disconnect();
    adminSocket.disconnect();
    partnerSocket.disconnect();
    console.log('6. Socket.IO /realtime blocks Customer GPS ping & broadcasts authorized Partner ping to Customer A + Admin');

    // 7. Terminal DELIVERED + Customer CANCELLED automatically terminate live tracking
    assert.equal(
      (
        await reqJson(
          baseUrl,
          'POST',
          `/delivery/assignments/${mvOrderNum}/deliver`,
          {
            vendorOrderId: mvVo1Id,
            otp: custSplit1.deliveryOtp,
            recipientName: 'Site Alpha Eng',
          },
          hA
        )
      ).status,
      201
    );

    const activeAfterDeliver = await reqJson(
      baseUrl,
      'GET',
      '/delivery-partner/location/active',
      undefined,
      hA
    );
    assert.equal(activeAfterDeliver.data.trackingAuthorized, false);

    const pingAfterDeliver = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.9121, lng: 77.6446 },
      hA
    );
    assert.equal(pingAfterDeliver.status, 409);

    const trackAfterDeliver = await reqJson(
      baseUrl,
      'GET',
      `/orders/${mvOrderNum}/track`,
      undefined,
      { Authorization: `Bearer ${custAToken}` }
    );
    const split1After = trackAfterDeliver.data.data.shipments.find(
      (s: any) => s.vendorOrderId === mvVo1Id
    );
    assert.equal(split1After.liveCoordinates, null);

    // Accept then cancel cancelOrderNum -> stops tracking automatically
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${cancelOrderNum}/accept`, { vendorOrderId: cancelVoId }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/orders/${cancelOrderNum}/cancel`, { reason: 'CHANGED_MIND' }, { Authorization: `Bearer ${custAToken}` })).status,
      201
    );
    const pingAfterCancel = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.912, lng: 77.644 },
      hA
    );
    assert.equal(pingAfterCancel.status, 409);
    console.log('7. DELIVERED and CANCELLED automatically stop GPS tracking & block further updates (409)');

    console.log('ALL 7 PHASE 9 MAPS, LIVE GPS TRACKING & PRIVACY BACKEND TESTS PASSED!');
  } finally {
    for (const pid of createdPartnerIds) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(pid);
    }
    for (const voId of createdVoIds) {
      await deliveryDispatchOfferService.deleteOfferForTest(voId);
    }
    for (let i = vendorOrders.length - 1; i >= 0; i--) {
      if (createdVoIds.includes(vendorOrders[i].id)) vendorOrders.splice(i, 1);
    }
    for (let i = vendorWarehouses.length - 1; i >= 0; i--) {
      if (vendorWarehouses[i]?.id?.startsWith('wh-p9-') && vendorWarehouses[i]?.id?.endsWith(suffix)) {
        vendorWarehouses.splice(i, 1);
      }
    }
    for (let i = dbStore.shipments.length - 1; i >= 0; i--) {
      if (createdOrderNums.includes(dbStore.shipments[i].orderNumber)) {
        dbStore.shipments.splice(i, 1);
      }
    }
    for (let i = dbStore.orders.length - 1; i >= 0; i--) {
      if (createdOrderNums.includes(dbStore.orders[i].orderNumber)) {
        dbStore.orders.splice(i, 1);
      }
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 9 Location test failed:', err);
  process.exit(1);
});
