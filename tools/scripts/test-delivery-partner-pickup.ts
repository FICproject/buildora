import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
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
class Phase7PickupTestModule {}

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

async function uploadEvidence(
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
  const res = await fetch(`${baseUrl}/delivery/assignments/${orderNum}/pickup-evidence`, {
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
  const app = await NestFactory.create(Phase7PickupTestModule, { logger: false });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);
  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;

  const suffix = Date.now().toString().slice(-6);
  const partnerAId = `dp-p7-a-${suffix}`;
  const partnerBId = `dp-p7-b-${suffix}`;

  const mvOrderNum = `BLD-P7-MV-${suffix}`;
  const mvVo1Id = `vord-${mvOrderNum}-v1`;
  const mvVo2Id = `vord-${mvOrderNum}-v2`;
  const unassignedOrderNum = `BLD-P7-UN-${suffix}`;
  const unassignedVoId = `vord-${unassignedOrderNum}-v1`;
  const cancelOrderNum = `BLD-P7-CAN-${suffix}`;
  const cancelVoId = `vord-${cancelOrderNum}-v1`;

  const createdOrderNums = [mvOrderNum, unassignedOrderNum, cancelOrderNum];
  const createdVoIds = [mvVo1Id, mvVo2Id, unassignedVoId, cancelVoId];

  try {
    for (const cfg of [
      { id: partnerAId, phone: `95${suffix}11`, name: 'Arun Pickup' },
      { id: partnerBId, phone: `95${suffix}22`, name: 'Deepak Peer' },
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
          registrationNumber: `KA01P7${suffix.slice(-4)}`,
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
      phone: `95${suffix}11`,
      fullName: 'Arun Pickup',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      sub: partnerBId,
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `95${suffix}22`,
      fullName: 'Deepak Peer',
      accountStatus: 'APPROVED',
    });
    const custToken = signCustomerToken({
      id: 'cust-p7-1',
      name: 'Vikram Site',
      email: 'v@buildora.in',
      phone: '9888877777',
      tenantId: 'tenant-blr-01',
    }).accessToken;

    const wh1Id = `wh-p7-v1-${suffix}`;
    const wh2Id = `wh-p7-v2-${suffix}`;
    vendorWarehouses.push(
      {
        id: wh1Id,
        vendorId: 'v1',
        warehouseName: 'Bommanahalli Main Yard',
        address: 'Plot 8, Hosur Rd, Bommanahalli',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560068',
        latitude: 12.9081,
        longitude: 77.6245,
        contactPerson: 'Suresh Yard Lead',
        phone: '9845011223',
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any,
      {
        id: wh2Id,
        vendorId: 'v2',
        warehouseName: 'Whitefield Sanitary Hub',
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
        customerId: 'cust-p7-1',
        customerName: 'Vikram Site',
        customerPhone: '9888877777',
        status: 'READY_FOR_DISPATCH',
        paymentMethod: 'COD',
        paymentStatus: 'PENDING',
        items: [],
        grandTotal: 6000,
        deliveryAddress: {
          recipientName: 'Vikram Site',
          mobile: '9888877777',
          building: 'Site 12',
          area: 'Indiranagar',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560038',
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
              quantity: 10,
              unitPrice: 400,
              gstAmount: 400,
              totalAmount: 4400,
              commissionRate: 5,
              commissionAmount: 200,
              netPayout: 4200,
            },
          ],
          packingDetails: {
            packageCount: 10,
            bagCount: 10,
            totalWeightKg: 500,
            fragileHandling: false,
            loadingRequirements: 'Dry pallet bay',
          },
          deliveryAddress: {
            recipientName: 'Vikram Site',
            mobile: '9888877777',
            area: 'Indiranagar',
            city: 'Bengaluru',
            state: 'Karnataka',
            pincode: '560038',
          },
          subtotal: 4000,
          gstTotal: 400,
          commissionTotal: 200,
          netPayout: 4200,
          deliveryOption: 'STANDARD',
          createdAt: new Date().toISOString(),
          updatedAt: new Date().toISOString(),
        };
        vendorOrders.push(vo);
        await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
          vo,
          dbStore.orders.find((o) => o.orderNumber === ordNum) as any,
          { warehouseId: sp.whId }
        );
      }
    };

    await seed(mvOrderNum, [
      { voId: mvVo1Id, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Main Yard' },
      { voId: mvVo2Id, vendorId: 'v2', whId: wh2Id, whName: 'Whitefield Sanitary Hub' },
    ]);
    await seed(unassignedOrderNum, [
      { voId: unassignedVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Main Yard' },
    ]);
    await seed(cancelOrderNum, [
      { voId: cancelVoId, vendorId: 'v1', whId: wh1Id, whName: 'Bommanahalli Main Yard' },
    ]);

    // Accept mvVo1Id cleanly as Partner A
    const acc1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/accept`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(acc1.status, 201);

    console.log('1. Active detail returns real warehouse coords, honest OTP/QR flags & strips deliveryOtp');
    const activeRes = await reqJson(baseUrl, 'GET', '/delivery/assignments/active', undefined, {
      Authorization: `Bearer ${tokenA}`,
    });
    assert.equal(activeRes.status, 200);
    assert.equal(activeRes.data.count, 1);
    const activeItem = activeRes.data.data[0];
    assert.equal(activeItem.pickup.warehouseName, 'Bommanahalli Main Yard');
    assert.equal(activeItem.pickup.latitude, 12.9081);
    assert.equal(activeItem.pickup.longitude, 77.6245);
    assert.equal(activeItem.pickup.contactPerson, 'Suresh Yard Lead');
    assert.equal(activeItem.pickupVerification.otpRequired, false);
    assert.equal(activeItem.pickupVerification.qrRequired, false);
    assert.equal((activeItem as any).deliveryOtp, undefined);

    console.log('2. Arrival checkpoint succeeds for owner, is idempotent, & blocks cross-partner (403) / unassigned (403)');
    const crossArrive = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/arrive-pickup`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${tokenB}` }
    );
    assert.equal(crossArrive.status, 403);

    const unassignedArrive = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${unassignedOrderNum}/arrive-pickup`,
      { vendorOrderId: unassignedVoId },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(unassignedArrive.status, 403);

    const arrive1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/arrive-pickup`,
      { vendorOrderId: mvVo1Id, lat: 12.9082, lng: 77.6246 },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(arrive1.status, 201);
    assert.equal(arrive1.data.arrival.alreadyArrived, false);
    assert.ok(arrive1.data.request.pickup.arrivedAtPickupAt);

    const arrive2 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/arrive-pickup`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(arrive2.status, 201);
    assert.equal(arrive2.data.arrival.alreadyArrived, true);

    console.log('3. Pickup evidence rejects spoofed magic bytes, stores valid PNG, & blocks cross-partner download');
    const badFile = await uploadEvidence(
      baseUrl,
      mvOrderNum,
      mvVo1Id,
      tokenA,
      new TextEncoder().encode('not-an-image'),
      'fake.png',
      'image/png'
    );
    assert.equal(badFile.status, 400);

    const validPng = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3, 4]);
    const okFile = await uploadEvidence(
      baseUrl,
      mvOrderNum,
      mvVo1Id,
      tokenA,
      validPng,
      'damaged-bag.png',
      'image/png'
    );
    assert.equal(okFile.status, 201);
    const evidId = okFile.data.data.id;

    const dlCross = await fetch(
      `${baseUrl}/delivery/assignments/${mvOrderNum}/pickup-evidence/${evidId}`,
      { headers: { Authorization: `Bearer ${tokenB}`, 'x-tenant-id': 'tenant-blr-01' } }
    );
    assert.equal(dlCross.status, 403);

    const dlOwner = await fetch(
      `${baseUrl}/delivery/assignments/${mvOrderNum}/pickup-evidence/${evidId}`,
      { headers: { Authorization: `Bearer ${tokenA}`, 'x-tenant-id': 'tenant-blr-01' } }
    );
    assert.equal(dlOwner.status, 200);

    console.log('4. Report pickup issue logs ticket cleanly without cancelling order & blocks duplicates (409)');
    const issue1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/pickup-issue`,
      {
        vendorOrderId: mvVo1Id,
        category: 'DAMAGED_PACKAGING',
        description: 'Two cement bags torn near forklift ramp',
        evidenceIds: [evidId],
      },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(issue1.status, 201);
    assert.equal(issue1.data.issue.status, 'OPEN');
    assert.equal(issue1.data.request.orderStatus, 'READY_FOR_PICKUP'); // Not auto-cancelled!
    assert.equal(issue1.data.request.pickupIssues.length, 1);

    const dupIssue = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/pickup-issue`,
      {
        vendorOrderId: mvVo1Id,
        category: 'DAMAGED_PACKAGING',
        description: 'Duplicate tap',
      },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(dupIssue.status, 409);

    console.log('5. Confirm pickup enforces ownership (403), prevents duplicate (409), & keeps multi-vendor parent order partial');
    const crossPickup = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/pickup`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${tokenB}` }
    );
    assert.equal(crossPickup.status, 403);

    const pickupRes = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/pickup`,
      {
        vendorOrderId: mvVo1Id,
        verifiedItemSkus: ['CEM-53'],
        packageCountVerified: true,
        note: 'Verified 10 dry bags loaded',
      },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(pickupRes.status, 201);
    assert.equal(pickupRes.data.request.orderStatus, 'PICKED_UP');
    assert.equal(pickupRes.data.request.shipmentStatus, 'PICKED_UP');

    // Verify Master Order is PARTIALLY_DISPATCHED (NOT DELIVERED) & sibling mvVo2Id remains READY_FOR_PICKUP!
    const masterOrd = dbStore.orders.find((o) => o.orderNumber === mvOrderNum) as any;
    const siblingVo2 = vendorOrders.find((v) => v.id === mvVo2Id) as any;
    assert.equal(masterOrd.status, 'PARTIALLY_DISPATCHED');
    assert.equal(siblingVo2.status, 'READY_FOR_PICKUP');

    // Duplicate pickup attempt blocked with 409 Conflict
    const dupPickup = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${mvOrderNum}/pickup`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(dupPickup.status, 409);

    console.log('6. Cancelled order blocks /pickup with 409 Conflict');
    await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${cancelOrderNum}/accept`,
      { vendorOrderId: cancelVoId },
      { Authorization: `Bearer ${tokenB}` }
    );
    await reqJson(
      baseUrl,
      'POST',
      `/orders/${cancelOrderNum}/cancel`,
      { reason: 'Customer cancelled before truck loaded' },
      { Authorization: `Bearer ${custToken}` }
    );
    const pickupCancelled = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${cancelOrderNum}/pickup`,
      { vendorOrderId: cancelVoId },
      { Authorization: `Bearer ${tokenB}` }
    );
    assert.equal(pickupCancelled.status, 409);

    console.log('ALL 6 PHASE 7 VENDOR PICKUP & SECURITY BACKEND TESTS PASSED!');
  } finally {
    for (const id of [partnerAId, partnerBId]) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(id);
    }
    for (const voId of createdVoIds) {
      await deliveryDispatchOfferService.deleteOfferForTest(voId);
      await deliveryPickupService.deleteTestData(voId);
    }
    for (let i = vendorOrders.length - 1; i >= 0; i--) {
      if (createdVoIds.includes(vendorOrders[i].id)) vendorOrders.splice(i, 1);
    }
    for (let i = vendorWarehouses.length - 1; i >= 0; i--) {
      if (vendorWarehouses[i]?.id?.startsWith('wh-p7-') && vendorWarehouses[i]?.id?.endsWith(suffix)) {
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
  console.error('TEST FAILED:', err);
  process.exit(1);
});
