import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { dbStore } from '../../services/backend/api/src/database/store';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { deliveryDispatchOfferService } from '../../services/backend/api/src/modules/delivery/services/delivery-dispatch-offer.service';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import {
  VendorController,
  vendorOrders,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [DeliveryController, VendorController],
})
class Phase10HistoryTestModule { }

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
  const app = await NestFactory.create(Phase10HistoryTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);

  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;
  const suffix = Date.now().toString().slice(-6);

  const partnerAId = `dp-p10-a-${suffix}`;
  const partnerBId = `dp-p10-b-${suffix}`;

  const ordComp = `BLD-P10-CMP-${suffix}`;
  const ordFail = `BLD-P10-FAL-${suffix}`;
  const ordMv = `BLD-P10-MV-${suffix}`;
  const ordRej = `BLD-P10-REJ-${suffix}`;
  const ordExp = `BLD-P10-EXP-${suffix}`;
  const ordAct = `BLD-P10-ACT-${suffix}`;
  const ordOpen = `BLD-P10-OPN-${suffix}`;

  const voComp = `vord-${ordComp}`;
  const voFail = `vord-${ordFail}`;
  const voMv1 = `vord-${ordMv}-1`;
  const voMv2 = `vord-${ordMv}-2`;
  const voRej = `vord-${ordRej}`;
  const voExp = `vord-${ordExp}`;
  const voAct = `vord-${ordAct}`;
  const voOpen = `vord-${ordOpen}`;

  const createdVoIds = [voComp, voFail, voMv1, voMv2, voRej, voExp, voAct, voOpen];
  const createdOrderNums = [ordComp, ordFail, ordMv, ordRej, ordExp, ordAct, ordOpen];
  const createdShipIds = [
    `shp-${ordComp}`,
    `shp-${ordFail}`,
    `shp-${ordMv}-1`,
    `shp-${ordMv}-2`,
    `shp-${ordAct}`,
  ];
  const createdTicketId = `dlvtkt-p10-${suffix}`;
  const whId = `wh-p10-${suffix}`;

  let passed = 0;

  try {
    for (const cfg of [
      { id: partnerAId, phone: `98${suffix}11`, name: 'Arun History' },
      { id: partnerBId, phone: `98${suffix}22`, name: 'Bhaskar Peer' },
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
        status: 'APPROVED',
        kycStatus: 'APPROVED',
        availabilityStatus: 'ONLINE',
        isPhoneVerified: true,
        termsAccepted: true,
        termsAcceptedAt: new Date().toISOString(),
        vehicleDetails: {
          vehicleType: 'TATA_ACE',
          vehicleLabel: 'Tata Ace',
          maxWeightKg: 1200,
          registrationNumber: `KA01H${suffix.slice(-4)}`,
          ownershipType: 'OWNED',
        },
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      });
    }

    const tokenA = signDeliveryPartnerAccessToken({
      partnerId: partnerAId,
      tenantId: 'tenant-blr-01',
      phone: `98${suffix}11`,
      fullName: 'Arun History',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `98${suffix}22`,
      fullName: 'Bhaskar Peer',
      accountStatus: 'APPROVED',
    });
    const authA = { Authorization: `Bearer ${tokenA}` };
    const authB = { Authorization: `Bearer ${tokenB}` };

    // Test 1: Empty state for fresh Partner B
    const emptyRes = await reqJson(baseUrl, 'GET', '/delivery/assignments/history', authB);
    assert.equal(emptyRes.status, 200);
    assert.equal(emptyRes.data.items.length, 0);
    assert.equal(emptyRes.data.counts.all, 0);
    assert.equal(emptyRes.data.meta.earningsConfigured, false);
    passed += 1;
    console.log('✓ 1. Empty delivery history state verified for partner with zero historical deliveries');

    // Seed warehouse & test records
    vendorWarehouses.push({
      id: whId,
      vendorId: 'vnd-p10-01',
      tenantId: 'tenant-blr-01',
      warehouseName: 'Peenya Cement Yard',
      addressLine1: 'Plot 18, Peenya Industrial Estate',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560058',
      latitude: 13.0285,
      longitude: 77.5197,
      contactPerson: 'Suresh',
      contactPhone: '9880011223',
      isDefault: true,
      isActive: true,
    } as any);

    const addrTemplate = {
      recipientName: 'Site Supervisor',
      mobile: '9988776655',
      line1: 'Plot 9, Whitefield Main Road',
      area: 'Whitefield',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560066',
      latitude: 12.9698,
      longitude: 77.75,
    };

    const seedVo = (
      id: string,
      orderNumber: string,
      vendorId: string,
      vendorName: string,
      status: string,
      ts: string,
      extra: Record<string, any> = {}
    ) => {
      const existingMaster = dbStore.orders.find((o) => o.orderNumber === orderNumber) as any;
      if (!existingMaster) {
        dbStore.orders.push({
          id: `ord-${orderNumber}`,
          orderNumber,
          tenantId: 'tenant-blr-01',
          customerId: 'cust-p10-01',
          customerName: 'Vikram Builders',
          customerPhone: '9988776655',
          deliveryAddress: addrTemplate,
          status,
          createdAt: ts,
          updatedAt: ts,
          ...extra.masterExtra,
        } as any);
      } else if (extra.masterExtra) {
        Object.assign(existingMaster, extra.masterExtra);
      }

      vendorOrders.push({
        id,
        orderNumber,
        customerOrderId: `ord-${orderNumber}`,
        vendorId,
        vendorName,
        tenantId: 'tenant-blr-01',
        createdAt: ts,
        updatedAt: ts,
        status,
        pickupWarehouseId: whId,
        pickupWarehouseName: 'Peenya Cement Yard',
        pickupAddressSnapshot: 'Plot 18, Peenya Industrial Estate, Bengaluru',
        deliveryAddress: addrTemplate,
        deliveryOption: 'STANDARD',
        items: [
          {
            productId: 'prod-1',
            sku: 'CEM-53',
            name: 'OPC 53 Cement',
            unit: 'Bag',
            quantity: 10,
          },
        ],
        subtotal: 4200,
        gstTotal: 756,
        commissionTotal: 0,
        netPayout: 4200,
        statusHistory: extra.statusHistory || [],
        timeline: extra.timeline || [],
        ...extra.voExtra,
      } as any);
    };

    // 1) Completed delivery (2026-12-01T14:00:00.000Z)
    seedVo(voComp, ordComp, 'vnd-p10-01', 'Apex Cements', 'DELIVERED', '2026-12-01T14:00:00.000Z', {
      voExtra: {
        pickedUpAt: '2026-12-01T12:30:00.000Z',
        outForDeliveryAt: '2026-12-01T12:45:00.000Z',
        deliveredAt: '2026-12-01T14:00:00.000Z',
      },
      statusHistory: [
        {
          previousStatus: 'OUT_FOR_DELIVERY',
          newStatus: 'DELIVERED',
          updatedBy: 'Arun History',
          role: 'DELIVERY_PARTNER',
          remarks: 'OTP verified & signed by site engineer',
          timestamp: '2026-12-01T14:00:00.000Z',
        },
      ],
    });
    dbStore.shipments.push({
      id: `shp-${ordComp}`,
      orderId: `ord-${ordComp}`,
      orderNumber: ordComp,
      vendorOrderId: voComp,
      vendorId: 'vnd-p10-01',
      tenantId: 'tenant-blr-01',
      status: 'DELIVERED',
      partnerId: partnerAId,
      partnerName: 'Arun History',
      pickupWarehouseId: whId,
      pickupWarehouseName: 'Peenya Cement Yard',
      pickupAddress: 'Plot 18, Peenya Industrial Estate, Bengaluru',
      siteAddress: 'Plot 9, Whitefield Main Road, Whitefield, Bengaluru 560066',
      deliveryOtp: '849201', // Must NEVER leak in history!
      deliveryOtpVerifiedAt: '2026-12-01T13:58:00.000Z',
      deliveredAt: '2026-12-01T14:00:00.000Z',
      recipientName: 'Ramesh Site Engg',
      proofOfDeliveryUrl: '/api/v1/delivery/pod/sample.jpg',
      recipientSignature: 'data:image/png;base64,SIG',
      deliveryRemarks: 'Unloaded safely at Gate B',
      trackingEvents: [
        {
          status: 'PICKED_UP',
          title: 'Goods Collected from Vendor',
          location: 'Peenya Cement Yard',
          timestamp: '2026-12-01T12:30:00.000Z',
          actor: 'Arun History',
        },
        {
          status: 'DELIVERED',
          title: 'Delivered to Customer',
          location: 'Whitefield',
          timestamp: '2026-12-01T14:00:00.000Z',
          actor: 'Arun History',
        },
      ],
      createdAt: '2026-12-01T12:00:00.000Z',
      updatedAt: '2026-12-01T14:00:00.000Z',
    } as any);

    // 2) Failed Delivery Attempt (2026-12-02T10:30:00.000Z)
    seedVo(voFail, ordFail, 'vnd-p10-01', 'Apex Cements', 'FAILED_ATTEMPT', '2026-12-02T10:30:00.000Z', {
      voExtra: {
        failedDeliveryAt: '2026-12-02T10:30:00.000Z',
        failedDeliveryReason: 'Site gate locked, recipient unreachable',
      },
    });
    dbStore.shipments.push({
      id: `shp-${ordFail}`,
      orderId: `ord-${ordFail}`,
      orderNumber: ordFail,
      vendorOrderId: voFail,
      vendorId: 'vnd-p10-01',
      tenantId: 'tenant-blr-01',
      status: 'FAILED_DELIVERY',
      partnerId: partnerAId,
      pickupWarehouseId: whId,
      pickupWarehouseName: 'Peenya Cement Yard',
      siteAddress: 'Plot 9, Whitefield',
      delayReason: 'Site gate locked, recipient unreachable',
      trackingEvents: [
        {
          status: 'FAILED_ATTEMPT',
          title: 'Failed Delivery Attempt',
          description: 'Site gate locked, recipient unreachable',
          timestamp: '2026-12-02T10:30:00.000Z',
          actor: 'Arun History',
        },
      ],
      createdAt: '2026-12-02T09:00:00.000Z',
      updatedAt: '2026-12-02T10:30:00.000Z',
    } as any);
    dbStore.tickets.unshift({
      id: createdTicketId,
      ticketNumber: 'DLV-2026-7711',
      source: 'DELIVERY_PARTNER',
      tenantId: 'tenant-blr-01',
      partnerId: partnerAId,
      vendorOrderId: voFail,
      orderNumber: ordFail,
      category: 'DELIVERY',
      deliveryIssueCategory: 'CUSTOMER_UNAVAILABLE',
      subject: `Failed Delivery Attempt #${ordFail}`,
      description: 'Site gate locked, recipient unreachable',
      status: 'OPEN',
      attachments: [],
      createdAt: '2026-12-02T10:30:00.000Z',
      updatedAt: '2026-12-02T10:30:00.000Z',
    } as any);

    // 3) Multi-vendor split order: Split 1 COMPLETED, Split 2 CANCELLED by CUSTOMER
    seedVo(voMv1, ordMv, 'vnd-p10-01', 'Apex Cements', 'DELIVERED', '2026-11-28T11:00:00.000Z', {
      voExtra: { deliveredAt: '2026-11-28T11:00:00.000Z' },
    });
    dbStore.shipments.push({
      id: `shp-${ordMv}-1`,
      orderId: `ord-${ordMv}`,
      orderNumber: ordMv,
      vendorOrderId: voMv1,
      vendorId: 'vnd-p10-01',
      tenantId: 'tenant-blr-01',
      status: 'DELIVERED',
      partnerId: partnerAId,
      deliveredAt: '2026-11-28T11:00:00.000Z',
      trackingEvents: [],
      createdAt: '2026-11-28T09:00:00.000Z',
      updatedAt: '2026-11-28T11:00:00.000Z',
    } as any);

    seedVo(voMv2, ordMv, 'vnd-p10-02', 'SteelKraft India', 'CANCELLED', '2026-11-29T16:00:00.000Z', {
      masterExtra: {
        cancelledBy: 'CUSTOMER',
        cancellationReason: 'Customer changed site schedule',
        cancelledAt: '2026-11-29T16:00:00.000Z',
      },
      voExtra: { cancelledAt: '2026-11-29T16:00:00.000Z' },
    });
    dbStore.shipments.push({
      id: `shp-${ordMv}-2`,
      orderId: `ord-${ordMv}`,
      orderNumber: ordMv,
      vendorOrderId: voMv2,
      vendorId: 'vnd-p10-02',
      tenantId: 'tenant-blr-01',
      status: 'CANCELLED',
      partnerId: partnerAId,
      trackingEvents: [],
      createdAt: '2026-11-29T14:00:00.000Z',
      updatedAt: '2026-11-29T16:00:00.000Z',
    } as any);

    // 4) Rejected offer by Partner A
    seedVo(voRej, ordRej, 'vnd-p10-01', 'Apex Cements', 'READY_FOR_PICKUP', '2026-11-30T09:00:00.000Z');
    await deliveryDispatchOfferService.ensureOfferOpen(
      { id: voRej, orderNumber: ordRej, readyForPickupAt: '2026-11-30T08:45:00.000Z' },
      'tenant-blr-01',
      [partnerAId]
    );
    await deliveryDispatchOfferService.recordPartnerRejection(
      { id: voRej, orderNumber: ordRej },
      'tenant-blr-01',
      partnerAId,
      'Truck capacity full on north route'
    );

    // 5) Expired offer for Partner A
    seedVo(voExp, ordExp, 'vnd-p10-01', 'Apex Cements', 'READY_FOR_PICKUP', '2026-11-27T09:00:00.000Z');
    await deliveryDispatchOfferService.ensureOfferOpen(
      { id: voExp, orderNumber: ordExp, readyForPickupAt: '2026-11-27T08:45:00.000Z' },
      'tenant-blr-01',
      [partnerAId]
    );
    await deliveryDispatchOfferService.setOfferExpiresAtForTest(
      voExp,
      '2026-11-27T09:00:00.000Z'
    );

    // 6) Active shipment (MUST be excluded from history)
    seedVo(voAct, ordAct, 'vnd-p10-01', 'Apex Cements', 'OUT_FOR_DELIVERY', '2026-12-03T09:00:00.000Z');
    dbStore.shipments.push({
      id: `shp-${ordAct}`,
      orderId: `ord-${ordAct}`,
      orderNumber: ordAct,
      vendorOrderId: voAct,
      vendorId: 'vnd-p10-01',
      tenantId: 'tenant-blr-01',
      status: 'OUT_FOR_DELIVERY',
      partnerId: partnerAId,
      trackingEvents: [],
      createdAt: '2026-12-03T08:00:00.000Z',
      updatedAt: '2026-12-03T09:00:00.000Z',
    } as any);

    // 7) Open pending offer (MUST be excluded from history)
    seedVo(voOpen, ordOpen, 'vnd-p10-01', 'Apex Cements', 'READY_FOR_PICKUP', '2026-12-03T09:30:00.000Z');
    await deliveryDispatchOfferService.ensureOfferOpen(
      { id: voOpen, orderNumber: ordOpen },
      'tenant-blr-01',
      [partnerAId],
      { forceResetExpiry: true }
    );

    // Test 2: Full history list + exact category counts + active/pending exclusion
    const listAll = await reqJson(baseUrl, 'GET', '/delivery/assignments/history', authA);
    if (listAll.status !== 200) {
      console.error('listAll failed:', listAll.status, listAll.data);
    }
    assert.equal(listAll.status, 200);
    assert.equal(listAll.data.counts.all, 6);
    assert.equal(listAll.data.counts.completed, 2);
    assert.equal(listAll.data.counts.cancelled, 1);
    assert.equal(listAll.data.counts.failed, 1);
    assert.equal(listAll.data.counts.rejected, 1);
    assert.equal(listAll.data.counts.expired, 1);
    const returnedVoIds = listAll.data.items.map((x: any) => x.vendorOrderId);
    assert.ok(!returnedVoIds.includes(voAct), 'Active delivery must not appear in history');
    assert.ok(!returnedVoIds.includes(voOpen), 'Open offer must not appear in history');
    passed += 1;
    console.log('✓ 2. History counts (6 total: 2 completed, 1 cancelled, 1 failed, 1 rejected, 1 expired) & active/open exclusion verified');

    // Test 3: Multi-vendor split independence + Cancelled vs Failed attribution
    const mvRecords = listAll.data.items.filter((x: any) => x.orderNumber === ordMv);
    assert.equal(mvRecords.length, 2, 'Both vendor splits of multi-vendor order must appear independently');
    assert.ok(mvRecords.every((r: any) => r.isMultiVendorSplit === true));
    const mvCancelled = mvRecords.find((r: any) => r.vendorOrderId === voMv2);
    assert.equal(mvCancelled.historyCategory, 'CANCELLED');
    assert.equal(mvCancelled.cancellation.cancelledBy, 'CUSTOMER');
    assert.equal(mvCancelled.cancellation.cancelledByLabel, 'Customer');

    const failItem = listAll.data.items.find((x: any) => x.vendorOrderId === voFail);
    assert.equal(failItem.historyCategory, 'FAILED');
    assert.equal(failItem.failure.category, 'CUSTOMER_UNAVAILABLE');
    assert.equal(failItem.failure.ticketNumber, 'DLV-2026-7711');
    passed += 1;
    console.log('✓ 3. Multi-vendor split separation and Cancelled vs Failed attribution verified');

    // Test 4: Filters (status, search, date boundary, sort, invalid date)
    const statusFail = await reqJson(
      baseUrl,
      'GET',
      '/delivery/assignments/history?status=FAILED',
      authA
    );
    assert.equal(statusFail.status, 200);
    assert.equal(statusFail.data.items.length, 1);
    assert.equal(statusFail.data.items[0].vendorOrderId, voFail);

    const searchSteel = await reqJson(
      baseUrl,
      'GET',
      `/delivery/assignments/history?search=${encodeURIComponent('SteelKraft')}`,
      authA
    );
    assert.equal(searchSteel.status, 200);
    assert.equal(searchSteel.data.items.length, 1);
    assert.equal(searchSteel.data.items[0].vendorOrderId, voMv2);

    const dateFiltered = await reqJson(
      baseUrl,
      'GET',
      '/delivery/assignments/history?from=2026-12-01&to=2026-12-02&sort=oldest',
      authA
    );
    assert.equal(dateFiltered.status, 200);
    assert.equal(dateFiltered.data.items.length, 2);
    assert.equal(dateFiltered.data.items[0].vendorOrderId, voComp);
    assert.equal(dateFiltered.data.items[1].vendorOrderId, voFail);

    const badDate = await reqJson(
      baseUrl,
      'GET',
      '/delivery/assignments/history?from=not-a-date',
      authA
    );
    assert.equal(badDate.status, 400);
    passed += 1;
    console.log('✓ 4. Status filter, search, date-range filter, oldest/newest sort, and 400 validation verified');

    // Test 5: Pagination without duplicate entries
    const p1 = await reqJson(baseUrl, 'GET', '/delivery/assignments/history?limit=2&page=1', authA);
    const p2 = await reqJson(baseUrl, 'GET', '/delivery/assignments/history?limit=2&page=2', authA);
    const p3 = await reqJson(baseUrl, 'GET', '/delivery/assignments/history?limit=2&page=3', authA);
    assert.equal(p1.data.items.length, 2);
    assert.equal(p1.data.pagination.hasNextPage, true);
    assert.equal(p1.data.pagination.totalPages, 3);
    assert.equal(p2.data.pagination.hasPreviousPage, true);
    assert.equal(p3.data.pagination.hasNextPage, false);
    const allPagedIds = [
      ...p1.data.items.map((x: any) => x.vendorOrderId),
      ...p2.data.items.map((x: any) => x.vendorOrderId),
      ...p3.data.items.map((x: any) => x.vendorOrderId),
    ];
    assert.equal(new Set(allPagedIds).size, 6);
    passed += 1;
    console.log('✓ 5. Pagination pages 1..3 verified with zero duplicate records');

    // Test 6: Detail view (timeline, POD/OTP stripping, no fake earnings/distance)
    const detailByVo = await reqJson(
      baseUrl,
      'GET',
      `/delivery/assignments/history/${voComp}`,
      authA
    );
    assert.equal(detailByVo.status, 200);
    const d = detailByVo.data.data;
    assert.equal(d.isReadOnly, true);
    assert.equal(d.pod.otpRequired, true);
    assert.equal(d.pod.otpVerified, true);
    assert.equal('deliveryOtp' in d.pod, false, 'deliveryOtp must NEVER be serialized');
    assert.equal(JSON.stringify(d).includes('849201'), false, 'OTP digits must not appear anywhere in detail JSON');
    assert.equal(d.metrics.partnerEarningConfigured, false);
    assert.equal(d.metrics.partnerEarning, null);
    assert.equal(d.metrics.distanceKm, null);
    assert.ok(Array.isArray(d.timeline) && d.timeline.length >= 2);

    // Lookup by shipmentId also resolves
    const detailByShip = await reqJson(
      baseUrl,
      'GET',
      `/delivery/assignments/history/shp-${ordComp}`,
      authA
    );
    assert.equal(detailByShip.status, 200);
    assert.equal(detailByShip.data.data.vendorOrderId, voComp);
    passed += 1;
    console.log('✓ 6. History detail endpoint, authentic timeline, OTP stripping, and non-fabricated metrics verified');

    // Test 7: Cross-partner 403 & Active order exclusion 404
    const crossPartner = await reqJson(
      baseUrl,
      'GET',
      `/delivery/assignments/history/${voComp}`,
      authB
    );
    assert.equal(crossPartner.status, 403);

    const activeLookup = await reqJson(
      baseUrl,
      'GET',
      `/delivery/assignments/history/${voAct}`,
      authA
    );
    assert.equal(activeLookup.status, 404);
    passed += 1;
    console.log('✓ 7. Cross-partner 403 isolation and active assignment 404 exclusion verified');

    console.log(`\nALL PHASE 10 BACKEND HISTORY TESTS PASSED (${passed}/7)`);
  } finally {
    for (const pid of [partnerAId, partnerBId]) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(pid);
    }
    for (const vid of createdVoIds) {
      await deliveryDispatchOfferService.deleteOfferForTest(vid).catch(() => { });
      const idx = vendorOrders.findIndex((o) => o.id === vid);
      if (idx >= 0) vendorOrders.splice(idx, 1);
    }
    for (const num of createdOrderNums) {
      const idx = dbStore.orders.findIndex((o) => o.orderNumber === num);
      if (idx >= 0) dbStore.orders.splice(idx, 1);
    }
    for (const sid of createdShipIds) {
      const idx = dbStore.shipments.findIndex((s) => s.id === sid);
      if (idx >= 0) dbStore.shipments.splice(idx, 1);
    }
    const tIdx = dbStore.tickets.findIndex((t: any) => t.id === createdTicketId);
    if (tIdx >= 0) dbStore.tickets.splice(tIdx, 1);
    const wIdx = vendorWarehouses.findIndex((w: any) => w.id === whId);
    if (wIdx >= 0) vendorWarehouses.splice(wIdx, 1);

    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 10 backend history verification failed:', err);
  process.exit(1);
});
