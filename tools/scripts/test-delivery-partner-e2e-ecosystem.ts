import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import * as fs from 'node:fs';
import * as path from 'node:path';
import { io as ioClient } from 'socket.io-client';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { CompanyAdminController } from '../../services/backend/api/src/modules/company-admin/controllers/company-admin.controller';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { ContentController } from '../../services/backend/api/src/modules/content/controllers/content.controller';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { NotificationsController } from '../../services/backend/api/src/modules/notifications/notifications.controller';
import { OrdersController } from '../../services/backend/api/src/modules/orders/controllers/orders.controller';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import { SupportController } from '../../services/backend/api/src/modules/support/controllers/support.controller';
import {
  VendorController,
  vendorOrders,
  vendorRecords,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { vendorSecurityService } from '../../services/backend/api/src/modules/vendors/services/vendor-security.service';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [
    DeliveryController,
    OrdersController,
    VendorController,
    CompanyAdminController,
    NotificationsController,
    SupportController,
    ContentController,
  ],
})
class Phase14FullEcosystemE2eModule {}

const PNG_1X1 = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53,
]);

async function reqJson(
  baseUrl: string,
  method: string,
  pathStr: string,
  body?: unknown,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${pathStr}`, {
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

async function uploadForm(
  url: string,
  token: string,
  fields: Record<string, string>,
  fileName: string,
  bytes: Buffer
) {
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) {
    form.append(k, v);
  }
  form.append('file', new Blob([new Uint8Array(bytes)], { type: 'image/png' }), fileName);
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'x-tenant-id': 'tenant-blr-01',
    },
    body: form,
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function run() {
  process.env.NODE_ENV = 'test';
  process.env.DELIVERY_PARTNER_OTP_MODE = 'DEV';
  process.env.DELIVERY_PARTNER_JWT_SECRET = 'phase14-e2e-dp-secret-key';

  const app = await NestFactory.create(Phase14FullEcosystemE2eModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);

  const addr = app.getHttpServer().address() as { port: number };
  const origin = `http://127.0.0.1:${addr.port}`;
  const baseUrl = `${origin}/api/v1`;
  const suffix = Date.now().toString().slice(-6);

  const phoneA = `98${suffix}01`;
  const ordNum = `BLD-P14-${suffix}`;
  const vo1Id = `vord-${ordNum}-v1`;
  const vo2Id = `vord-${ordNum}-v2`;
  const wh1Id = `wh-p14-1-${suffix}`;
  const wh2Id = `wh-p14-2-${suffix}`;
  const uploadedFiles: string[] = [];
  let partnerSocket: ReturnType<typeof ioClient> | null = null;
  let customerSocket: ReturnType<typeof ioClient> | null = null;

  const trackCleanupFiles = async (partnerId: string) => {
    const p = await deliveryPartnerPersistenceService.findById(partnerId);
    for (const d of p?.kycDocuments || []) {
      if (d.storageKey) uploadedFiles.push(d.storageKey);
    }
  };

  let partnerAId = '';
  const partnerBId = `dp-p14-b-${suffix}`;

  try {
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-p14',
      email: 'admin@buildora.in',
      name: 'Buildora Admin',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
      permissions: ['*'],
    }).accessToken;
    const vendor1Tok = vendorSecurityService.generateTokens('v1', 'v1@buildora.in').accessToken;
    const vendor2Tok = vendorSecurityService.generateTokens('v2', 'v2@buildora.in').accessToken;
    const custTok = signCustomerToken({
      id: `cust-p14-${suffix}`,
      name: 'Arjun Builder',
      email: 'arjun@buildora.in',
      phone: `99${suffix}00`,
      tenantId: 'tenant-blr-01',
    }).accessToken;

    const hAdmin = { Authorization: `Bearer ${adminToken}` };

    // SCENARIO 1: New Delivery Partner Onboarding, KYC & Admin Portal Approval
    const regOtp = await reqJson(baseUrl, 'POST', '/delivery-partner/auth/request-otp', {
      phone: phoneA,
      purpose: 'REGISTER',
    });
    assert.equal(regOtp.status, 200);
    const otpVer = await reqJson(baseUrl, 'POST', '/delivery-partner/auth/verify-otp', {
      phone: phoneA,
      otp: regOtp.data.devOtp,
      challengeToken: regOtp.data.challengeToken,
      purpose: 'REGISTER',
    });
    assert.equal(otpVer.status, 200);

    const regRes = await reqJson(baseUrl, 'POST', '/delivery-partner/auth/register', {
      fullName: 'Vikram Logistics',
      phone: phoneA,
      email: `vikram.${suffix}@buildora.in`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560068',
      termsAccepted: true,
      registrationToken: otpVer.data.registrationToken,
    });
    assert.equal(regRes.status, 201);
    partnerAId = regRes.data.partner.id;
    let tokA = regRes.data.token as string;
    const refreshA = regRes.data.refreshToken as string;
    let hA = { Authorization: `Bearer ${tokA}` };

    // Partner blocked from dashboard before KYC approval
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, hA)).status, 403);

    // Upload all 7 mandatory KYC documents cleanly
    const mandatoryDocs = [
      { docType: 'PROFILE_PHOTO', file: 'face.png' },
      { docType: 'AADHAAR_FRONT', file: 'aad_f.png', docNumber: '234567890123' },
      { docType: 'AADHAAR_BACK', file: 'aad_b.png' },
      { docType: 'PAN_CARD', file: 'pan.png', docNumber: 'ABCPD1234F' },
      { docType: 'DRIVING_LICENCE_FRONT', file: 'dl.png', docNumber: 'KA0120180012345' },
      { docType: 'VEHICLE_RC', file: 'rc.png' },
      { docType: 'BANK_PROOF', file: 'bank.png', docNumber: '123456789012' },
    ];
    for (const d of mandatoryDocs) {
      const up = await uploadForm(
        `${baseUrl}/delivery-partner/kyc/upload`,
        tokA,
        { docType: d.docType, ...(d.docNumber ? { docNumber: d.docNumber } : {}) },
        d.file,
        PNG_1X1
      );
      assert.equal(up.status, 200);
    }

    const submitKyc = await reqJson(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      {
        mode: 'SUBMIT',
        personalInfo: {
          fullName: 'Vikram Logistics',
          dateOfBirth: '1994-06-15',
          gender: 'MALE',
          residentialAddress: '101 Hosur Road, Bommanahalli',
          state: 'Karnataka',
          district: 'Bengaluru Urban',
          city: 'Bengaluru',
          pincode: '560068',
        },
        identityInfo: { aadhaarNumber: '234567890123', panNumber: 'ABCPD1234F' },
        drivingLicence: {
          licenceNumber: 'KA0120180012345',
          holderName: 'Vikram Logistics',
          issueDate: '2016-01-10',
          expiryDate: '2036-01-09',
          category: 'LMV',
        },
        vehicleDetails: {
          vehicleType: 'TATA_ACE',
          registrationNumber: `KA01EA${suffix.slice(-4)}`,
          makeModel: 'Tata Ace Gold',
          ownershipType: 'OWNED',
        },
        bankDetails: {
          accountHolderName: 'Vikram Logistics',
          bankName: 'HDFC Bank',
          accountNumber: '123456789012',
          ifsc: 'HDFC0000123',
          accountType: 'SAVINGS',
        },
        termsAccepted: true,
      },
      hA
    );
    assert.equal(submitKyc.status, 200);
    assert.equal(submitKyc.data.kycStatus, 'SUBMITTED');

    const adminApprove = await reqJson(
      baseUrl,
      'PATCH',
      `/company-admin/delivery-partners/${partnerAId}/verify`,
      { decision: 'APPROVED', remarks: 'All documents verified cleanly.' },
      hAdmin
    );
    assert.equal(adminApprove.status, 200);
    assert.equal(adminApprove.data.data.accountStatus, 'APPROVED');

    // Create approved Partner B for multi-vendor & race verification
    await deliveryPartnerPersistenceService.createPartner({
      id: partnerBId,
      tenantId: 'tenant-blr-01',
      fullName: 'Peer Rider B',
      phone: `98${suffix}02`,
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
      vehicleDetails: {
        vehicleType: 'MINI_TRUCK',
        vehicleLabel: 'Mini Truck (Eicher 14ft)',
        maxWeightKg: 2500,
        registrationNumber: 'KA02ZZ9999',
        ownershipType: 'OWNED',
      },
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });
    const tokB = signDeliveryPartnerAccessToken({
      partnerId: partnerBId,
      phone: `98${suffix}02`,
      fullName: 'Peer Rider B',
      tenantId: 'tenant-blr-01',
    });
    const hB = { Authorization: `Bearer ${tokB}` };
    console.log('✓ Scenario 1: Partner registration, 7 KYC docs, SUBMIT & Admin Approval verified');

    // SCENARIO 2: Availability & Operational Restrictions
    const goOnline = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/availability',
      { online: true, locationReady: true },
      hA
    );
    assert.equal(goOnline.status, 200);
    assert.equal(goOnline.data.data.isOnline, true);
    assert.equal((await reqJson(baseUrl, 'GET', '/delivery-partner/dashboard', undefined, hA)).status, 200);
    console.log('✓ Scenario 2: Availability toggle Online/Dashboard operational access verified');

    // SCENARIO 3, 4 & 7: Customer Multi-Vendor Order -> Vendor Ready for Pickup -> Atomic Split Claims
    for (const [vid, vname] of [
      ['v1', 'Steel Yard Bengaluru'],
      ['v2', 'Cement Hub Whitefield'],
    ] as const) {
      if (!vendorRecords.has(vid)) {
        vendorRecords.set(vid, {
          id: vid,
          tenantId: 'tenant-blr-01',
          name: vname,
          storeName: vname,
          email: `${vid}@buildora.in`,
          phone: `98450000${vid.slice(1)}1`,
          status: 'APPROVED',
          approvalStatus: 'APPROVED',
          kycStatus: 'APPROVED',
          isVerified: true,
        } as any);
      }
    }

    vendorWarehouses.push(
      {
        id: wh1Id,
        vendorId: 'v1',
        warehouseName: 'Bommanahalli Steel Yard',
        address: 'Plot 8, Bommanahalli, Bengaluru',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560068',
        latitude: 12.9081,
        longitude: 77.6245,
        contactPerson: 'Suresh',
        phone: '9845011223',
        isPrimary: true,
      } as any,
      {
        id: wh2Id,
        vendorId: 'v2',
        warehouseName: 'Whitefield Cement Yard',
        address: 'ITPL Rd, Whitefield, Bengaluru',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
        latitude: 12.9698,
        longitude: 77.7499,
        contactPerson: 'Anil',
        phone: '9845011224',
        isPrimary: true,
      } as any
    );

    dbStore.orders.push({
      id: `ord-${ordNum}`,
      orderNumber: ordNum,
      customerId: `cust-p14-${suffix}`,
      tenantId: 'tenant-blr-01',
      status: 'ORDER_PLACED',
      paymentMethod: 'UPI',
      paymentStatus: 'PAID',
      deliveryOtp: '6428',
      totalAmount: 14000,
      deliveryAddress: {
        label: 'Site Office',
        addressLine1: 'HSR Sector 2 Site Plot 19',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560102',
        latitude: 12.9121,
        longitude: 77.6446,
        deliveryInstructions: 'Call supervisor on site gate',
      },
      createdAt: new Date().toISOString(),
    } as any);

    const prodId = `prod-p14-${suffix}`;
    dbStore.products.push({
      id: prodId,
      sku: `TMT-${suffix}`,
      name: 'TMT Steel Bar 12mm',
      vendorId: 'v1',
      price: 1750,
      stock: 100,
      stockCount: 100,
      stockQuantity: 100,
      reservedStock: 0,
    } as any);

    for (const cfg of [
      { voId: vo1Id, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Steel Yard' },
      { voId: vo2Id, vendorId: 'v2', whId: wh2Id, whName: 'Whitefield Cement Yard' },
    ]) {
      vendorOrders.push({
        id: cfg.voId,
        orderNumber: ordNum,
        customerOrderId: `ord-${ordNum}`,
        vendorId: cfg.vendorId,
        vendorName: `Vendor ${cfg.vendorId}`,
        tenantId: 'tenant-blr-01',
        status: 'NEW',
        pickupWarehouseId: cfg.whId,
        pickupWarehouseName: cfg.whName,
        pickupAddressSnapshot: `${cfg.whName}, Bengaluru`,
        items: [
          {
            productId: prodId,
            sku: `TMT-${suffix}`,
            name: 'TMT Steel Bar 12mm',
            unit: 'Bundle',
            quantity: 4,
            unitPrice: 1750,
            gstAmount: 0,
            totalAmount: 7000,
          },
        ],
        packingDetails: {
          packageCount: 4,
          totalWeightKg: 280,
          dimensions: '300x40x30 cm',
        },
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      } as any);
    }

    // Vendors transition orders through real lifecycle endpoints -> Ready for Pickup
    for (const [voId, vTok] of [
      [vo1Id, vendor1Tok],
      [vo2Id, vendor2Tok],
    ] as const) {
      const hV = { Authorization: `Bearer ${vTok}` };
      assert.equal((await reqJson(baseUrl, 'POST', `/vendor/orders/${voId}/accept`, {}, hV)).status, 201);
      assert.equal((await reqJson(baseUrl, 'POST', `/vendor/orders/${voId}/start-preparing`, {}, hV)).status, 201);
      const rfp = await reqJson(
        baseUrl,
        'POST',
        `/vendor/orders/${voId}/ready-for-pickup`,
        { confirmItemsPrepared: true, confirmQuantitiesVerified: true },
        hV
      );
      assert.equal(rfp.status, 201);
    }

    // Concurrent race on Split 1: Partner A claims it, Partner B gets 409; Partner B claims Split 2
    const [raceA, raceB] = await Promise.all([
      reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/accept`, { vendorOrderId: vo1Id }, hA),
      reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/accept`, { vendorOrderId: vo1Id }, hB),
    ]);
    const winner = raceA.status === 201 ? 'A' : 'B';
    assert.equal(raceA.status + raceB.status, 201 + 409);

    const winHdr = winner === 'A' ? hA : hB;
    const winTok = winner === 'A' ? tokA : tokB;
    const loseHdr = winner === 'A' ? hB : hA;
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/accept`, { vendorOrderId: vo2Id }, loseHdr)).status, 201);

    // Offline transition locked while active delivery in progress
    assert.equal(
      (await reqJson(baseUrl, 'PATCH', '/delivery-partner/availability', { online: false }, hA)).status,
      409
    );
    console.log('✓ Scenarios 3, 4 & 7: Vendor prep -> Ready for Pickup -> Atomic multi-vendor splits & active offline lock verified');

    // Connect real Socket.IO clients for Partner & Customer
    partnerSocket = ioClient(`${origin}/realtime`, {
      auth: { token: tokA, tenantId: 'tenant-blr-01', portal: 'DELIVERY_PARTNER' },
      transports: ['websocket'],
    });
    customerSocket = ioClient(`${origin}/realtime`, {
      auth: { token: custTok, tenantId: 'tenant-blr-01', portal: 'CUSTOMER' },
      transports: ['websocket'],
    });
    await Promise.all([
      new Promise<void>((res) => partnerSocket!.on('realtime:connected', () => res())),
      new Promise<void>((res) => customerSocket!.on('realtime:connected', () => res())),
    ]);

    // SCENARIO 5 & 6: Pickup, Pre/Post-Pickup GPS Tracking Privacy, OTP Verification & POD
    // Pre-pickup GPS ping visible to Admin portal, hidden from Customer view
    const preGps = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.905, lng: 77.621, accuracyMeters: 10, vendorOrderId: vo1Id },
      winHdr
    );
    assert.equal(preGps.status, 201);
    const adminLive = await reqJson(baseUrl, 'GET', '/company-admin/delivery/live-tracking', undefined, hAdmin);
    assert.equal(adminLive.status, 200);
    assert.ok(Array.isArray(adminLive.data.data));

    const custTrackPre = await reqJson(baseUrl, 'GET', `/orders/${ordNum}/track`, undefined, {
      Authorization: `Bearer ${custTok}`,
    });
    const vo1Pre = (custTrackPre.data.data.shipments as any[]).find((s) => s.vendorOrderId === vo1Id);
    assert.equal(vo1Pre?.liveCoordinates ?? null, null);

    // Arrive & Upload pickup evidence -> Confirm Pickup Split 1
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/arrive-pickup`, { vendorOrderId: vo1Id }, winHdr)).status, 201);
    const upPickup = await uploadForm(
      `${baseUrl}/delivery/assignments/${ordNum}/pickup-evidence`,
      winTok,
      { vendorOrderId: vo1Id },
      'pickup.png',
      PNG_1X1
    );
    assert.equal(upPickup.status, 201);
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/pickup`, { vendorOrderId: vo1Id }, winHdr)).status, 201);

    // Post-pickup GPS ping (after rate-limit cooldown) + Out For Delivery
    await new Promise((r) => setTimeout(r, 2200));
    const postGps = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/location',
      { lat: 12.911, lng: 77.64, accuracyMeters: 8, vendorOrderId: vo1Id },
      winHdr
    );
    assert.equal(postGps.status, 201);
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/out-for-delivery`, { vendorOrderId: vo1Id }, winHdr)).status, 201);

    // Customer tracks order & obtains live split OTP; Partner verifies OTP + POD -> Delivers Split 1 ONLY
    const custTrack = await reqJson(baseUrl, 'GET', `/orders/${ordNum}/track`, undefined, {
      Authorization: `Bearer ${custTok}`,
    });
    assert.equal(custTrack.status, 200);
    const vo1Shp = (custTrack.data.data.shipments as any[]).find((s) => s.vendorOrderId === vo1Id);
    const vo2PreShp = (custTrack.data.data.shipments as any[]).find((s) => s.vendorOrderId === vo2Id);
    assert.ok(vo1Shp?.deliveryOtp);
    const otp1 = String(vo1Shp.deliveryOtp);
    assert.equal(vo1Shp.liveCoordinates?.latitude, 12.911);
    assert.equal(vo2PreShp?.liveCoordinates ?? null, null);

    const podUp = await uploadForm(
      `${baseUrl}/delivery/assignments/${ordNum}/pod-evidence`,
      winTok,
      { vendorOrderId: vo1Id, evidenceType: 'PHOTO' },
      'pod.png',
      PNG_1X1
    );
    assert.equal(podUp.status, 201);
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/verify-delivery-otp`, { vendorOrderId: vo1Id, otp: otp1 }, winHdr)).status,
      201
    );
    const del1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${ordNum}/deliver`,
      { vendorOrderId: vo1Id, recipientName: 'Arjun Builder', otp: otp1, evidenceId: podUp.data.data.id },
      winHdr
    );
    assert.equal(del1.status, 201);

    // Parent order must be PARTIALLY_DELIVERED (not yet DELIVERED) while Split 2 remains active
    const parentMid = dbStore.orders.find((o: any) => o.orderNumber === ordNum);
    assert.notEqual(String(parentMid?.status || '').toUpperCase(), 'DELIVERED');

    // Deliver Split 2 with second partner -> Parent order completes to DELIVERED
    const loseTok = winner === 'A' ? tokB : tokA;
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/pickup`, { vendorOrderId: vo2Id }, loseHdr)).status, 201);
    assert.equal((await reqJson(baseUrl, 'POST', `/delivery/assignments/${ordNum}/out-for-delivery`, { vendorOrderId: vo2Id }, loseHdr)).status, 201);
    const custTrack2 = await reqJson(baseUrl, 'GET', `/orders/${ordNum}/track`, undefined, {
      Authorization: `Bearer ${custTok}`,
    });
    const vo2Shp = (custTrack2.data.data.shipments as any[]).find((s) => s.vendorOrderId === vo2Id);
    const otp2 = String(vo2Shp?.deliveryOtp || '');
    const pod2 = await uploadForm(
      `${baseUrl}/delivery/assignments/${ordNum}/pod-evidence`,
      loseTok,
      { vendorOrderId: vo2Id, evidenceType: 'PHOTO' },
      'pod2.png',
      PNG_1X1
    );
    assert.equal(pod2.status, 201);
    const del2 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${ordNum}/deliver`,
      { vendorOrderId: vo2Id, recipientName: 'Arjun Builder', otp: otp2, evidenceId: pod2.data.data.id },
      loseHdr
    );
    assert.equal(del2.status, 201);
    const parentDone = dbStore.orders.find((o: any) => o.orderNumber === ordNum);
    assert.equal(String(parentDone?.status || '').toUpperCase(), 'DELIVERED');
    console.log('✓ Scenarios 5 & 6: Pickup, live tracking privacy, OTP POD, & multi-vendor parent order completion verified');

    // SCENARIO 8 & 9: History & Earnings (Authoritative / No Fabricated Payouts)
    const histRes = await reqJson(baseUrl, 'GET', '/delivery/assignments/history', undefined, hA);
    assert.equal(histRes.status, 200);
    assert.ok(histRes.data.items.length >= 1);
    assert.equal(histRes.data.items[0].deliveryOtp, undefined);

    const earnRes = await reqJson(baseUrl, 'GET', '/delivery-partner/earnings/summary', undefined, hA);
    assert.equal(earnRes.status, 200);
    assert.equal(earnRes.data.data.configured, false);
    assert.equal(earnRes.data.data.bankAccount.accountNumberMasked, 'XXXX9012');
    console.log('✓ Scenarios 8 & 9: History timeline & honest unconfigured earnings/masked bank verified');

    // SCENARIO 10: Notifications, Support Ticket & Admin Portal Resolution Sync
    const tktCreate = await reqJson(
      baseUrl,
      'POST',
      '/delivery-partner/support/tickets',
      {
        category: 'PICKUP',
        priority: 'MEDIUM',
        subject: 'Gate access code check',
        description: 'Bommanahalli gate pass verification log',
        orderId: ordNum,
      },
      { ...hA, 'Idempotency-Key': `idem-e2e-${suffix}` }
    );
    assert.equal(tktCreate.status, 201);
    const tktId = tktCreate.data.data.id;

    const notifPromise = new Promise<any>((resolve, reject) => {
      const t = setTimeout(() => reject(new Error('Notification socket timeout')), 4000);
      partnerSocket!.once('notification.created', (payload) => {
        clearTimeout(t);
        resolve(payload);
      });
    });
    const adminResolve = await reqJson(
      baseUrl,
      'PATCH',
      `/company-admin/tickets/${tktId}`,
      { status: 'RESOLVED', resolutionNote: 'Gate clearance approved by admin.' },
      hAdmin
    );
    assert.equal(adminResolve.status, 200);
    const liveNotif = await notifPromise;
    assert.ok(liveNotif);

    // Resolved ticket locks new partner replies (400)
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery-partner/support/tickets/${tktId}/messages`, { message: 'Follow-up' }, hA)).status,
      400
    );
    console.log('✓ Scenario 10: Support ticket, Admin resolution -> Socket.IO notification & reply lock verified');

    // SCENARIO 11: Profile Update, Security Policy & Secure Logout / Token Revocation
    const profPatch = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { email: `vikram.e2e.${suffix}@buildora.in`, pincode: '560037' },
      hA
    );
    assert.equal(profPatch.status, 200);
    assert.equal(profPatch.data.data.personalInfo.pincode, '560037');
    assert.equal(profPatch.data.data.security.deactivationSupported, false);

    // Verified identity locked (409)
    assert.equal((await reqJson(baseUrl, 'PATCH', '/delivery-partner/profile', { phone: '9000000000' }, hA)).status, 409);

    // Logout revokes refresh token
    assert.equal((await reqJson(baseUrl, 'POST', '/delivery-partner/auth/logout', { refreshToken: refreshA })).status, 200);
    assert.equal((await reqJson(baseUrl, 'POST', '/delivery-partner/auth/refresh', { refreshToken: refreshA })).status, 401);
    console.log('✓ Scenario 11: Profile update, verified locks, logout & refresh token revocation verified');

    console.log('\nALL 11 ECOSYSTEM CROSS-APP E2E SCENARIOS PASSED!');
  } finally {
    if (partnerSocket) partnerSocket.disconnect();
    if (customerSocket) customerSocket.disconnect();
    if (partnerAId) await trackCleanupFiles(partnerAId);

    const kycDir = path.resolve(__dirname, '../../services/backend/api/uploads/delivery-partner-docs');
    for (const key of uploadedFiles) {
      const f = path.join(kycDir, path.basename(key));
      if (fs.existsSync(f)) fs.unlinkSync(f);
    }

    const podDir = path.resolve(__dirname, '../../services/backend/api/uploads/delivery-pod');
    if (fs.existsSync(podDir)) {
      for (const f of fs.readdirSync(podDir)) {
        if (f.includes(ordNum) || f.startsWith('pickup-') || f.startsWith('pod-')) {
          try { fs.unlinkSync(path.join(podDir, f)); } catch {}
        }
      }
    }

    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 14 Ecosystem E2E failed:', err);
  process.exit(1);
});
