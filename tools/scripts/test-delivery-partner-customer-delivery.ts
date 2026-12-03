import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { deliveryCustomerService } from '../../services/backend/api/src/modules/delivery/services/delivery-customer.service';
import { deliveryDispatchOfferService } from '../../services/backend/api/src/modules/delivery/services/delivery-dispatch-offer.service';
import { deliveryPickupService } from '../../services/backend/api/src/modules/delivery/services/delivery-pickup.service';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { OrdersController } from '../../services/backend/api/src/modules/orders/controllers/orders.controller';
import { fulfilmentLifecycleService } from '../../services/backend/api/src/modules/orders/services/fulfilment-lifecycle.service';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import {
  VendorController,
  vendorOrders,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [DeliveryController, OrdersController, VendorController],
})
class Phase8CustomerDeliveryTestModule {}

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

async function uploadPod(
  baseUrl: string,
  orderNum: string,
  voId: string,
  token: string,
  bytes: Uint8Array,
  fileName: string,
  mimeType: string
) {
  const form = new FormData();
  form.append('vendorOrderId', voId);
  form.append('file', new Blob([Buffer.from(bytes)], { type: mimeType }), fileName);
  const res = await fetch(`${baseUrl}/delivery/assignments/${orderNum}/pod-evidence`, {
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
  const app = await NestFactory.create(Phase8CustomerDeliveryTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);
  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;

  const suffix = Date.now().toString().slice(-6);
  const partnerAId = `dp-p8-a-${suffix}`;
  const partnerBId = `dp-p8-b-${suffix}`;

  const mvOrderNum = `BLD-P8-MV-${suffix}`;
  const mvVo1Id = `vord-${mvOrderNum}-v1`;
  const mvVo2Id = `vord-${mvOrderNum}-v2`;
  const failOrderNum = `BLD-P8-FAIL-${suffix}`;
  const failVoId = `vord-${failOrderNum}-v1`;
  const lockOrderNum = `BLD-P8-LOCK-${suffix}`;
  const lockVoId = `vord-${lockOrderNum}-v1`;
  const cancelOrderNum = `BLD-P8-CAN-${suffix}`;
  const cancelVoId = `vord-${cancelOrderNum}-v1`;

  const createdOrderNums = [mvOrderNum, failOrderNum, lockOrderNum, cancelOrderNum];
  const createdVoIds = [mvVo1Id, mvVo2Id, failVoId, lockVoId, cancelVoId];

  try {
    for (const cfg of [
      { id: partnerAId, phone: `96${suffix}11`, name: 'Karthik Rider' },
      { id: partnerBId, phone: `96${suffix}22`, name: 'Manoj Rider' },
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
          maxWeightKg: 1000,
          registrationNumber: `KA01P8${suffix.slice(-4)}`,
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
      phone: `96${suffix}11`,
      fullName: 'Karthik Rider',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      sub: partnerBId,
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}22`,
      fullName: 'Manoj Rider',
      accountStatus: 'APPROVED',
    });
    const custToken = signCustomerToken({
      id: 'cust-p8-1',
      name: 'Ramesh Builder',
      email: 'ramesh@buildora.in',
      phone: '9888866666',
      tenantId: 'tenant-blr-01',
    }).accessToken;

    const wh1Id = `wh-p8-v1-${suffix}`;
    const wh2Id = `wh-p8-v2-${suffix}`;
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
        contactPerson: 'Suresh',
        phone: '9845011223',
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
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any
    );

    const seed = async (
      ordNum: string,
      splits: Array<{ voId: string; vendorId: string; whId: string; whName: string }>
    ) => {
      dbStore.orders.push({
        id: `ord-${ordNum}`,
        orderNumber: ordNum,
        tenantId: 'tenant-blr-01',
        customerId: 'cust-p8-1',
        customerName: 'Ramesh Builder',
        customerPhone: '9888866666',
        status: 'READY_FOR_DISPATCH',
        paymentMethod: 'COD',
        paymentStatus: 'PENDING',
        items: [],
        grandTotal: 7500,
        deliveryAddress: {
          recipientName: 'Ramesh Site Eng',
          mobile: '9888866666',
          building: 'Plot 24, HSR Sector 2',
          area: 'HSR Layout',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560102',
          latitude: 12.9121,
          longitude: 77.6446,
          deliveryInstructions: 'Call 10 mins before gate arrival',
        },
        createdAt: new Date().toISOString(),
      } as any);

      for (const sp of splits) {
        const vo: any = {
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
              name: 'Ultratech OPC 53 Cement',
              unit: 'Bag',
              quantity: 8,
              unitPrice: 450,
              gstAmount: 324,
              totalAmount: 3924,
              commissionRate: 5,
              commissionAmount: 180,
              netPayout: 3744,
            },
          ],
          packingDetails: {
            packageCount: 8,
            bagCount: 8,
            totalWeightKg: 400,
            dimensions: '100x80x60 cm',
            fragileHandling: false,
          },
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString(),
        };
        vendorOrders.push(vo);
      }
    };

    await seed(mvOrderNum, [
      { voId: mvVo1Id, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
      { voId: mvVo2Id, vendorId: 'v2', whId: wh2Id, whName: 'Whitefield Hub' },
    ]);
    await seed(failOrderNum, [
      { voId: failVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
    ]);
    await seed(lockOrderNum, [
      { voId: lockVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
    ]);
    await seed(cancelOrderNum, [
      { voId: cancelVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Depot' },
    ]);

    const hA = { Authorization: `Bearer ${tokenA}` };
    const hB = { Authorization: `Bearer ${tokenB}` };

    // Accept mvVo1 (A) and mvVo2 (B)
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/accept`, { vendorOrderId: mvVo1Id }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/accept`, { vendorOrderId: mvVo2Id }, hB)).status,
      201
    );

    // 1. Pre-pickup block on /out-for-delivery, /verify-delivery-otp, /deliver, /failed-delivery
    const preOfd = await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/out-for-delivery`, { vendorOrderId: mvVo1Id }, hA);
    assert.equal(preOfd.status, 400);
    const preDeliver = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      { vendorOrderId: mvVo1Id, recipientName: 'Ramesh', otp: '1234' },
      hA
    );
    assert.equal(preDeliver.status, 400);
    console.log('1. Pre-pickup blocks /out-for-delivery & /deliver with 400');

    // Pickup both splits
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/pickup`, { vendorOrderId: mvVo1Id }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/pickup`, { vendorOrderId: mvVo2Id }, hB)).status,
      201
    );

    // 2. OUT_FOR_DELIVERY + Customer OTP visibility + Partner OTP stripping + real customer coords
    const ofdRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/out-for-delivery`,
      { vendorOrderId: mvVo1Id },
      hA
    );
    assert.equal(ofdRes.status, 201);
    assert.equal(ofdRes.data.request.shipmentStatus, 'OUT_FOR_DELIVERY');
    assert.equal(ofdRes.data.request.delivery.latitude, 12.9121);
    assert.equal(ofdRes.data.request.delivery.longitude, 77.6446);
    assert.equal(ofdRes.data.request.deliveryVerification.otpRequired, true);
    assert.equal(ofdRes.data.request.deliveryVerification.qrSupported, false);
    assert.equal(JSON.stringify(ofdRes.data).includes('deliveryOtp"'), false);

    // Cross-partner check: Partner B cannot transition Partner A's split
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${mvOrderNum}/out-for-delivery`, { vendorOrderId: mvVo1Id }, hB)).status,
      403
    );

    // Fetch real customer OTP from customer tracking endpoint
    const trackRes = await reqJson(baseUrl, 'GET', `/orders/${mvOrderNum}/track`, undefined, {
      Authorization: `Bearer ${custToken}`,
    });
    assert.equal(trackRes.status, 200);
    const vo1Shipment = (trackRes.data.data.shipments as any[]).find(
      (s) => s.vendorOrderId === mvVo1Id
    );
    assert.ok(vo1Shipment?.deliveryOtp, 'Customer tracking should show 4-digit OTP once OFD');
    const realOtp = String(vo1Shipment.deliveryOtp);
    console.log('2. /out-for-delivery exposes customer coords & honest caps, hides OTP from partner, & unlocks customer OTP');

    // 3. Valid OTP verification + POD upload + spoofed magic byte check + cross-partner block + signature validation
    const verifyOk = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/verify-delivery-otp`,
      { vendorOrderId: mvVo1Id, otp: realOtp },
      hA
    );
    assert.equal(verifyOk.status, 201);
    assert.equal(verifyOk.data.verified, true);
    assert.equal(verifyOk.data.request.deliveryVerification.otpVerified, true);

    const spoofRes = await uploadPod(
      baseUrl,
      mvOrderNum,
      mvVo1Id,
      tokenA,
      new TextEncoder().encode('fake-binary'),
      'spoof.png',
      'image/png'
    );
    assert.equal(spoofRes.status, 400);

    const pngHeader = new Uint8Array([
      0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
      0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89,
    ]);
    const validUpload = await uploadPod(
      baseUrl,
      mvOrderNum,
      mvVo1Id,
      tokenA,
      pngHeader,
      'site-pod.png',
      'image/png'
    );
    assert.equal(validUpload.status, 201);
    const podEvId = validUpload.data.data.id as string;

    const peerDl = await fetch(
      `${baseUrl}/delivery/assignments/${mvOrderNum}/pod-evidence/${podEvId}`,
      { headers: { Authorization: `Bearer ${tokenB}`, 'x-tenant-id': 'tenant-blr-01' } }
    );
    assert.equal(peerDl.status, 403);
    console.log('4. Valid OTP verifies, spoofed POD blocked (400), valid PNG stored, peer download blocked (403)');

    // 5. Complete delivery for split 1 with POD photo + valid PNG signature + idempotencyKey
    const sigDataUrl = `data:image/png;base64,${Buffer.from(pngHeader).toString('base64')}`;
    const badSig = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      {
        vendorOrderId: mvVo1Id,
        otp: realOtp,
        recipientName: 'Ramesh Site Eng',
        signatureDataUrl: 'data:text/plain;base64,ZmFrZQ==',
      },
      hA
    );
    assert.equal(badSig.status, 400);

    const idemKey = `deliv-${mvVo1Id}-1`;
    const deliv1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      {
        vendorOrderId: mvVo1Id,
        otp: realOtp,
        recipientName: 'Ramesh Site Eng',
        evidenceId: podEvId,
        signatureDataUrl: sigDataUrl,
        notes: 'Unloaded cleanly near Gate B',
        idempotencyKey: idemKey,
      },
      hA
    );
    assert.equal(deliv1.status, 201);
    assert.equal(deliv1.data.request.shipmentStatus, 'DELIVERED');
    assert.equal(deliv1.data.request.delivery.hasSignature, true);
    assert.ok(deliv1.data.request.delivery.proofOfDeliveryUrl?.includes(podEvId));

    // Parent order stays PARTIALLY_DELIVERED while Split 2 is still PICKED_UP
    const masterAfter1 = dbStore.orders.find((o) => o.orderNumber === mvOrderNum) as any;
    assert.equal(masterAfter1.status, 'PARTIALLY_DELIVERED');

    // Replay with same idempotency key succeeds idempotently; duplicate without matching key returns 409
    const replayRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      { vendorOrderId: mvVo1Id, recipientName: 'Ramesh Site Eng', idempotencyKey: idemKey },
      hA
    );
    assert.equal(replayRes.status, 201);
    assert.equal(replayRes.data.idempotentReplay, true);

    const dupRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      { vendorOrderId: mvVo1Id, recipientName: 'Ramesh Site Eng', idempotencyKey: 'other-key' },
      hA
    );
    assert.equal(dupRes.status, 409);
    console.log('5. Split 1 delivered with POD photo + PNG sig -> PARTIALLY_DELIVERED, idempotent replay & 409 duplicate guard');

    // 6. Complete Split 2 (by Partner B using Split 2 OTP) -> Parent order DELIVERED
    const vo2Shipment = dbStore.shipments.find((s) => s.vendorOrderId === mvVo2Id)!;
    const deliv2 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/deliver`,
      {
        vendorOrderId: mvVo2Id,
        otp: vo2Shipment.deliveryOtp,
        recipientName: 'Ramesh Site Eng',
      },
      hB
    );
    assert.equal(deliv2.status, 201);
    const masterAfter2 = dbStore.orders.find((o) => o.orderNumber === mvOrderNum) as any;
    assert.equal(masterAfter2.status, 'DELIVERED');
    console.log('6. Multi-vendor Split 2 delivered -> Parent order reaches DELIVERED cleanly');

    // 6b. Wrong OTP fails & locks on 5th failed attempt (429), then unlocks partner via failed-delivery report
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${lockOrderNum}/accept`, { vendorOrderId: lockVoId }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${lockOrderNum}/pickup`, { vendorOrderId: lockVoId }, hA)).status,
      201
    );
    for (let i = 0; i < 4; i++) {
      const badOtp = await reqJson(
        baseUrl,
        'POST',
        `/delivery/assignments/${lockOrderNum}/verify-delivery-otp`,
        { vendorOrderId: lockVoId, otp: '0000' },
        hA
      );
      assert.equal(badOtp.status, 400);
    }
    const lockRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${lockOrderNum}/verify-delivery-otp`,
      { vendorOrderId: lockVoId, otp: '0000' },
      hA
    );
    assert.equal(lockRes.status, 429);
    await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${lockOrderNum}/failed-delivery`,
      { vendorOrderId: lockVoId, category: 'VERIFICATION_FAILED', description: 'Customer OTP locked after 5 invalid attempts' },
      hA
    );
    console.log('6b. Wrong OTP rejected & locks on 5th failed attempt (429)');

    // 7. Failed delivery attempt + Admin exception detection + Cancelled order 409 guard
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${failOrderNum}/accept`, { vendorOrderId: failVoId }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${failOrderNum}/pickup`, { vendorOrderId: failVoId }, hA)).status,
      201
    );
    const failRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${failOrderNum}/failed-delivery`,
      {
        vendorOrderId: failVoId,
        category: 'CUSTOMER_UNAVAILABLE',
        description: 'Site gate locked and phone switched off for 15 mins',
        idempotencyKey: `fail-${failVoId}-1`,
      },
      hA
    );
    assert.equal(failRes.status, 201);
    assert.equal(failRes.data.request.shipmentStatus, 'FAILED_DELIVERY');
    assert.equal(failRes.data.request.deliveryIssues.length, 1);

    const dupFail = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${failOrderNum}/failed-delivery`,
      {
        vendorOrderId: failVoId,
        category: 'CUSTOMER_UNAVAILABLE',
        description: 'Duplicate failure click',
        idempotencyKey: `fail-${failVoId}-1`,
      },
      hA
    );
    assert.equal(dupFail.status, 409);

    const exceptions = fulfilmentLifecycleService.detectOrderExceptions('tenant-blr-01');
    assert.ok(
      exceptions.some((e) => e.type === 'DELIVERY_FAILED' && e.orderNumber === failOrderNum)
    );

    // Cancelled order blocks /deliver (409)
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${cancelOrderNum}/accept`, { vendorOrderId: cancelVoId }, hA)).status,
      201
    );
    assert.equal(
      (await reqJson(baseUrl, 'POST', `/delivery/assignments/${cancelOrderNum}/pickup`, { vendorOrderId: cancelVoId }, hA)).status,
      201
    );
    const canVo = vendorOrders.find((v) => v.id === cancelVoId)!;
    canVo.status = 'CANCELLED';
    const canDeliv = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${cancelOrderNum}/deliver`,
      { vendorOrderId: cancelVoId, recipientName: 'Ramesh', otp: '1234' },
      hA
    );
    assert.equal(canDeliv.status, 409);
    console.log('7. Failed delivery logs ticket + FAILED_ATTEMPT + Admin DELIVERY_FAILED exception, & cancelled order blocks /deliver (409)');

    console.log('ALL 7 PHASE 8 CUSTOMER DELIVERY, POD & SECURITY BACKEND TESTS PASSED!');
  } finally {
    await deliveryPartnerPersistenceService.deleteByIdForTest(partnerAId);
    await deliveryPartnerPersistenceService.deleteByIdForTest(partnerBId);
    for (const voId of createdVoIds) {
      await deliveryPickupService.deleteTestData(voId);
      await deliveryCustomerService.deleteTestData(voId);
      await deliveryDispatchOfferService.deleteOfferForTest(voId);
    }
    for (let i = vendorWarehouses.length - 1; i >= 0; i--) {
      if (vendorWarehouses[i]?.id?.startsWith('wh-p8-') && vendorWarehouses[i]?.id?.endsWith(suffix)) {
        vendorWarehouses.splice(i, 1);
      }
    }
    for (let i = vendorOrders.length - 1; i >= 0; i--) {
      if (createdVoIds.includes(vendorOrders[i].id)) vendorOrders.splice(i, 1);
    }
    for (let i = dbStore.orders.length - 1; i >= 0; i--) {
      if (createdOrderNums.includes(dbStore.orders[i].orderNumber)) dbStore.orders.splice(i, 1);
    }
    for (let i = dbStore.shipments.length - 1; i >= 0; i--) {
      if (createdOrderNums.includes(dbStore.shipments[i].orderNumber)) {
        dbStore.shipments.splice(i, 1);
      }
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 8 Customer Delivery test failed:', err);
  process.exit(1);
});
