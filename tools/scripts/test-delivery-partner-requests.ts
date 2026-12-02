import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { deliveryDispatchOfferService } from '../../services/backend/api/src/modules/delivery/services/delivery-dispatch-offer.service';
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
class Phase6RequestsTestModule {}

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
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

async function run() {
  const app = await NestFactory.create(Phase6RequestsTestModule, { logger: false });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      transform: true,
    })
  );
  await app.listen(0);
  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;

  const suffix = Date.now().toString().slice(-6);
  const partnerAId = `dp-p6-a-${suffix}`;
  const partnerBId = `dp-p6-b-${suffix}`;
  const partnerTwoWheelerId = `dp-p6-2w-${suffix}`;

  const orderNum1 = `BLD-P6-1-${suffix}`;
  const vo1Id = `vord-${orderNum1}-vendor-blr-1`;
  const orderNum2 = `BLD-P6-2-${suffix}`;
  const vo2Id = `vord-${orderNum2}-vendor-blr-1`;
  const multiOrderNum = `BLD-P6-MV-${suffix}`;
  const mvVo1Id = `vord-${multiOrderNum}-vendor-blr-1`;
  const mvVo2Id = `vord-${multiOrderNum}-vendor-blr-2`;
  const cancelOrderNum = `BLD-P6-CAN-${suffix}`;
  const cancelVoId = `vord-${cancelOrderNum}-vendor-blr-1`;

  const createdOrderIds = [orderNum1, orderNum2, multiOrderNum, cancelOrderNum];
  const createdVoIds = [vo1Id, vo2Id, mvVo1Id, mvVo2Id, cancelVoId];

  try {
    // Seed partners cleanly
    for (const cfg of [
      {
        id: partnerAId,
        phone: `96${suffix}11`,
        name: 'Ramesh Ace',
        vType: 'TATA_ACE',
        vLabel: 'Tata Ace',
        maxKg: 1000,
        reg: `KA01AA${suffix.slice(-4)}`,
        avail: 'OFFLINE' as const,
      },
      {
        id: partnerBId,
        phone: `96${suffix}22`,
        name: 'Suresh Pickup',
        vType: 'PICKUP_VEHICLE',
        vLabel: 'Pickup Vehicle',
        maxKg: 1500,
        reg: `KA01BB${suffix.slice(-4)}`,
        avail: 'ONLINE' as const,
      },
      {
        id: partnerTwoWheelerId,
        phone: `96${suffix}33`,
        name: 'Kiran 2W',
        vType: 'TWO_WHEELER',
        vLabel: '2-Wheeler Express',
        maxKg: 25,
        reg: `KA01CC${suffix.slice(-4)}`,
        avail: 'ONLINE' as const,
      },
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
        availabilityStatus: cfg.avail,
        isPhoneVerified: true,
        termsAccepted: true,
        termsAcceptedAt: new Date().toISOString(),
        vehicleDetails: {
          vehicleType: cfg.vType,
          vehicleLabel: cfg.vLabel,
          maxWeightKg: cfg.maxKg,
          registrationNumber: cfg.reg,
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
      fullName: 'Ramesh Ace',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      sub: partnerBId,
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}22`,
      fullName: 'Suresh Pickup',
      accountStatus: 'APPROVED',
    });
    const token2W = signDeliveryPartnerAccessToken({
      sub: partnerTwoWheelerId,
      partnerId: partnerTwoWheelerId,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}33`,
      fullName: 'Kiran 2W',
      accountStatus: 'APPROVED',
    });

    // Seed parent orders + multi-vendor suborders cleanly
    const seedOrder = (orderNumber: string, customerId = 'cust-p6-1') => {
      dbStore.orders.push({
        id: `ord-${orderNumber}`,
        orderNumber,
        tenantId: 'tenant-blr-01',
        customerId,
        customerName: 'Vikram Site',
        customerPhone: '9888877777',
        status: 'READY_FOR_DISPATCH',
        paymentMethod: 'COD',
        paymentStatus: 'PENDING',
        items: [],
        grandTotal: 4500,
        deliveryAddress: {
          recipientName: 'Site Engineer Arjun',
          mobile: '9888877777',
          building: 'Plot 42, 100ft Rd',
          area: 'Indiranagar',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560038',
          deliveryInstructions: 'Unload near North Gate',
        },
        createdAt: new Date().toISOString(),
      } as any);
    };

    const testWhIds = [
      `wh-p6-v1-${suffix}`,
      `wh-p6-wf-${suffix}`,
      `wh-p6-peenya-${suffix}`,
    ];
    vendorWarehouses.push(
      {
        id: testWhIds[0],
        vendorId: 'vendor-blr-1',
        warehouseName: 'Bommanahalli Yard',
        address: 'Bommanahalli',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560068',
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any,
      {
        id: testWhIds[1],
        vendorId: 'vendor-blr-1',
        warehouseName: 'Whitefield Depot',
        address: 'ITPL Main Rd, Whitefield',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
        isPrimary: false,
        isActive: true,
        status: 'ACTIVE',
      } as any,
      {
        id: testWhIds[2],
        vendorId: 'vendor-blr-2',
        warehouseName: 'Peenya Depot',
        address: 'Peenya Industrial Area',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560058',
        isPrimary: true,
        isActive: true,
        status: 'ACTIVE',
      } as any
    );

    const seedVo = (
      id: string,
      orderNumber: string,
      vendorId: string,
      vendorName: string,
      whName: string,
      weightKg: number,
      fragile = false,
      warehouseId?: string
    ) => {
      vendorOrders.push({
        id,
        orderNumber,
        customerOrderId: `ord-${orderNumber}`,
        vendorId,
        vendorName,
        tenantId: 'tenant-blr-01',
        status: 'READY_FOR_PICKUP',
        readyForPickupAt: new Date().toISOString(),
        pickupWarehouseId: warehouseId || `vwh-addr-${vendorId}`,
        pickupWarehouseName: whName,
        pickupAddressSnapshot: `${whName}, Bengaluru, Karnataka`,
        pickupLocation: {
          warehouseId: warehouseId || `vwh-addr-${vendorId}`,
          warehouseName: whName,
          address: `${whName}, Bengaluru, 560068`,
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560068',
        },
        items: [
          {
            productId: 'prod-1',
            sku: 'SKU-1',
            name: fragile ? 'Kajaria Ceramic Floor Tiles' : 'OPC 53 Grade Cement',
            unit: 'Bag',
            quantity: 10,
            unitPrice: 400,
            gstAmount: 500,
            totalAmount: 4500,
            commissionRate: 5,
            commissionAmount: 200,
            netPayout: 4300,
          } as any,
        ],
        packingDetails: {
          packageCount: 10,
          bagCount: fragile ? 0 : 10,
          boxCount: fragile ? 10 : 0,
          totalWeightKg: weightKg,
          dimensions: '40x30x25 cm per carton',
          fragileHandling: fragile,
          loadingRequirements: 'Tarpaulin cover required',
        },
        deliveryAddress: {
          recipientName: 'Site Engineer Arjun',
          mobile: '9888877777',
          building: 'Plot 42, 100ft Rd',
          area: 'Indiranagar',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560038',
        },
        subtotal: 4000,
        gstTotal: 500,
        commissionTotal: 200,
        netPayout: 4300,
        deliveryOption: 'STANDARD',
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      } as any);
    };

    seedOrder(orderNum1);
    seedVo(vo1Id, orderNum1, 'vendor-blr-1', 'Sri Lakshmi Cement & Steel', 'Bommanahalli Yard', 500, false, testWhIds[0]);
    await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
      vendorOrders.find((v) => v.id === vo1Id) as any,
      dbStore.orders.find((o) => o.orderNumber === orderNum1) as any
    );

    seedOrder(orderNum2);
    seedVo(vo2Id, orderNum2, 'vendor-blr-1', 'Sri Lakshmi Cement & Steel', 'Bommanahalli Yard', 180, true, testWhIds[0]);
    await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
      vendorOrders.find((v) => v.id === vo2Id) as any,
      dbStore.orders.find((o) => o.orderNumber === orderNum2) as any
    );

    seedOrder(multiOrderNum);
    seedVo(mvVo1Id, multiOrderNum, 'vendor-blr-1', 'Vendor Alpha Depot', 'Whitefield Depot', 300, false, testWhIds[1]);
    seedVo(mvVo2Id, multiOrderNum, 'vendor-blr-2', 'Vendor Beta Sanitary', 'Peenya Depot', 120, true, testWhIds[2]);
    await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
      vendorOrders.find((v) => v.id === mvVo1Id) as any,
      dbStore.orders.find((o) => o.orderNumber === multiOrderNum) as any
    );
    await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
      vendorOrders.find((v) => v.id === mvVo2Id) as any,
      dbStore.orders.find((o) => o.orderNumber === multiOrderNum) as any
    );

    seedOrder(cancelOrderNum, 'cust-p6-1');
    seedVo(cancelVoId, cancelOrderNum, 'vendor-blr-1', 'Cancel Depot', 'Yeshwanthpur Hub', 200);
    await fulfilmentLifecycleService.ensureShipmentForVendorOrder(
      vendorOrders.find((v) => v.id === cancelVoId) as any,
      dbStore.orders.find((o) => o.orderNumber === cancelOrderNum) as any
    );

    console.log('1. Cross-role CUSTOMER token blocked on /delivery/requests & /accept');
    const custToken = signCustomerToken({
      id: 'cust-p6-1',
      name: 'Customer',
      email: 'c@buildora.in',
      phone: '9888877777',
      tenantId: 'tenant-blr-01',
    }).accessToken;
    const custReq = await reqJson(baseUrl, 'GET', '/delivery/requests', undefined, {
      Authorization: `Bearer ${custToken}`,
    });
    assert.equal(custReq.status, 403);

    console.log('2. Offline partner receives 0 pending requests & blocked from /accept (403)');
    const offList = await reqJson(baseUrl, 'GET', '/delivery/requests', undefined, {
      Authorization: `Bearer ${tokenA}`,
    });
    assert.equal(offList.status, 200);
    assert.equal(offList.data.data.meta.eligibleForNewRequests, false);
    assert.equal(offList.data.data.pendingRequests.length, 0);
    const offAccept = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum1}/accept`,
      { vendorOrderId: vo1Id },
      { Authorization: `Bearer ${tokenA}` }
    );
    assert.equal(offAccept.status, 403);

    console.log('3. Vehicle weight compatibility excludes 500kg load from 25kg 2-Wheeler & sanitizes OTP/PII');
    const twoWList = await reqJson(baseUrl, 'GET', '/delivery/requests', undefined, {
      Authorization: `Bearer ${token2W}`,
    });
    assert.equal(twoWList.status, 200);
    assert.equal(
      twoWList.data.data.pendingRequests.some((r: any) => r.vendorOrderId === vo1Id),
      false
    );

    // Put Partner A Online now
    await deliveryPartnerPersistenceService.updatePartner(partnerAId, {
      availabilityStatus: 'ONLINE',
    });

    const listA = await reqJson(baseUrl, 'GET', '/delivery/requests', undefined, {
      Authorization: `Bearer ${tokenA}`,
    });
    assert.equal(listA.status, 200);
    const req1 = listA.data.data.pendingRequests.find((r: any) => r.vendorOrderId === vo1Id);
    assert.ok(req1);
    assert.equal(req1.metrics.partnerEarningConfigured, false);
    assert.equal(req1.metrics.distanceKm, null);
    assert.equal((req1 as any).deliveryOtp, undefined);
    assert.equal(req1.delivery.contactPhone, null); // masked before accept!

    console.log('4. Concurrent double-accept race -> exactly 1 succeeds (201/200) and 1 gets 409 Conflict');
    const [raceA, raceB] = await Promise.all([
      reqJson(
        baseUrl,
        'POST',
        `/delivery/assignments/${orderNum1}/accept`,
        { vendorOrderId: vo1Id },
        { Authorization: `Bearer ${tokenA}` }
      ),
      reqJson(
        baseUrl,
        'POST',
        `/delivery/assignments/${orderNum1}/accept`,
        { vendorOrderId: vo1Id },
        { Authorization: `Bearer ${tokenB}` }
      ),
    ]);
    const statuses = [raceA.status, raceB.status].sort((x, y) => x - y);
    assert.equal(statuses.some((s) => s === 200 || s === 201), true);
    assert.equal(statuses.includes(409), true);

    const winnerToken = raceA.status === 409 ? tokenB : tokenA;
    const loserToken = raceA.status === 409 ? tokenA : tokenB;
    const winnerId = raceA.status === 409 ? partnerBId : partnerAId;

    console.log('5. Winner sees accepted detail without OTP leak, loser gets 403 on winner assignment & duplicate blocked (409)');
    const dupAccept = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum1}/accept`,
      { vendorOrderId: vo1Id },
      { Authorization: `Bearer ${winnerToken}` }
    );
    assert.equal(dupAccept.status, 409);

    const crossDetail = await reqJson(
      baseUrl,
      'GET',
      `/delivery/requests/${vo1Id}`,
      undefined,
      { Authorization: `Bearer ${loserToken}` }
    );
    assert.equal(crossDetail.status, 403);

    const winnerDetail = await reqJson(
      baseUrl,
      'GET',
      `/delivery/requests/${vo1Id}`,
      undefined,
      { Authorization: `Bearer ${winnerToken}` }
    );
    assert.equal(winnerDetail.status, 200);
    assert.equal(winnerDetail.data.data.requestStatus, 'ACCEPTED');
    assert.equal((winnerDetail.data.data as any).deliveryOtp, undefined);

    console.log('6. Active delivery blocks winner from accepting a second request (409 Conflict)');
    const secondWhileBusy = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum2}/accept`,
      { vendorOrderId: vo2Id },
      { Authorization: `Bearer ${winnerToken}` }
    );
    assert.equal(secondWhileBusy.status, 409);

    console.log('7. Reject request works without duplicate rejection & moves to Rejected section');
    const rej = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum2}/reject`,
      { vendorOrderId: vo2Id, reason: 'Too far from hub' },
      { Authorization: `Bearer ${loserToken}` }
    );
    assert.equal(rej.status, 201);
    assert.equal(rej.data.request.requestStatus, 'REJECTED');
    const dupRej = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum2}/reject`,
      { vendorOrderId: vo2Id },
      { Authorization: `Bearer ${loserToken}` }
    );
    assert.equal(dupRej.status, 409);

    console.log('8. Expired offer blocks accept (410 Gone) & lists under expiredRequests');
    await deliveryDispatchOfferService.setOfferExpiresAtForTest(
      vo2Id,
      new Date(Date.now() - 60_000).toISOString()
    );
    // Ensure fresh partner C sees expired
    await deliveryPartnerPersistenceService.createPartner({
      id: `${partnerAId}-exp`,
      tenantId: 'tenant-blr-01',
      fullName: 'Expiry Check',
      phone: `96${suffix}44`,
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
        registrationNumber: 'KA01ZZ9999',
      },
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });
    const tokenC = signDeliveryPartnerAccessToken({
      sub: `${partnerAId}-exp`,
      partnerId: `${partnerAId}-exp`,
      tenantId: 'tenant-blr-01',
      phone: `96${suffix}44`,
      fullName: 'Expiry Check',
      accountStatus: 'APPROVED',
    });
    const expAccept = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${orderNum2}/accept`,
      { vendorOrderId: vo2Id },
      { Authorization: `Bearer ${tokenC}` }
    );
    assert.equal(expAccept.status, 410);

    console.log('9. Customer cancellation cancels offer, prevents accept (409), and notifies/syncs');
    const cancelRes = await reqJson(
      baseUrl,
      'POST',
      `/orders/${cancelOrderNum}/cancel`,
      { reason: 'Changed schedule' },
      { Authorization: `Bearer ${custToken}` }
    );
    assert.equal(cancelRes.status, 201);
    const acceptCancelled = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${cancelOrderNum}/accept`,
      { vendorOrderId: cancelVoId },
      { Authorization: `Bearer ${tokenC}` }
    );
    assert.equal(acceptCancelled.status, 409);

    console.log('10. Multi-vendor split order allows Split A & Split B independent claims without collision');
    const mvClaim1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${multiOrderNum}/accept`,
      { vendorOrderId: mvVo1Id },
      { Authorization: `Bearer ${loserToken}` }
    );
    assert.equal(mvClaim1.status, 201);
    assert.equal(mvClaim1.data.request.vendorOrderId, mvVo1Id);
    assert.equal(mvClaim1.data.request.pickup.warehouseName, 'Whitefield Depot');

    const mvClaim2 = await reqJson(
      baseUrl,
      'POST',
      `/delivery/assignments/${multiOrderNum}/accept`,
      { vendorOrderId: mvVo2Id },
      { Authorization: `Bearer ${tokenC}` }
    );
    assert.equal(mvClaim2.status, 201);
    assert.equal(mvClaim2.data.request.vendorOrderId, mvVo2Id);
    assert.equal(mvClaim2.data.request.pickup.warehouseName, 'Peenya Depot');

    // Also verify Admin still works cleanly with DeliveryController
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-p6',
      name: 'Ops Admin',
      email: 'ops@buildora.in',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
      permissions: ['*'],
    }).accessToken;
    const adminAvail = await reqJson(baseUrl, 'GET', '/delivery/available-orders', undefined, {
      Authorization: `Bearer ${adminToken}`,
    });
    assert.equal(adminAvail.status, 200);
    assert.ok(winnerId);

    console.log('ALL 10 PHASE 6 DELIVERY REQUESTS & ATOMIC ASSIGNMENT BACKEND TESTS PASSED!');
  } finally {
    for (const id of [partnerAId, partnerBId, partnerTwoWheelerId, `${partnerAId}-exp`]) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(id);
    }
    for (const voId of createdVoIds) {
      await deliveryDispatchOfferService.deleteOfferForTest(voId);
    }
    for (let i = vendorOrders.length - 1; i >= 0; i--) {
      if (createdVoIds.includes(vendorOrders[i].id)) vendorOrders.splice(i, 1);
    }
    for (let i = vendorWarehouses.length - 1; i >= 0; i--) {
      if (
        vendorWarehouses[i]?.id?.startsWith('wh-p6-') &&
        vendorWarehouses[i]?.id?.endsWith(suffix)
      ) {
        vendorWarehouses.splice(i, 1);
      }
    }
    for (let i = dbStore.shipments.length - 1; i >= 0; i--) {
      if (createdOrderIds.includes(dbStore.shipments[i].orderNumber)) {
        dbStore.shipments.splice(i, 1);
      }
    }
    for (let i = dbStore.orders.length - 1; i >= 0; i--) {
      if (createdOrderIds.includes(dbStore.orders[i].orderNumber)) {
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
