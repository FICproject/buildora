import 'reflect-metadata';
import { describe, it, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { companyAdminDataService } from '../src/modules/company-admin/services/company-admin-data.service';
import { dbStore } from '../src/database/store';
import {
  DEFAULT_TENANT_ID,
  vendorInvoices,
  vendorOrders,
  vendorProducts,
  vendorRecords,
  vendorWarehouses,
  VendorController,
} from '../src/modules/vendors/controllers/vendor.controller';
import { orderSyncService } from '../src/modules/orders/services/order-sync.service';
import { gstInvoiceService } from '../src/modules/orders/services/gst-invoice.service';
import {
  createAuthoritativeOrder,
  finalizeSuccessfulOnlinePayment,
} from '../src/modules/payments/payment-ledger.service';
import { fulfilmentLifecycleService } from '../src/modules/orders/services/fulfilment-lifecycle.service';
import { OrdersController } from '../src/modules/orders/controllers/orders.controller';
import { signCustomerToken } from '../src/common/customer-auth.util';

const ordersController = new OrdersController();
const vendorController = new VendorController();

function makeCustomerAuthHeader(customerId: string) {
  const { accessToken } = signCustomerToken({
    id: customerId,
    role: 'CUSTOMER',
    tenantId: DEFAULT_TENANT_ID,
    name: 'Test Site Engineer',
    phone: '+919988776655',
  });
  return `Bearer ${accessToken}`;
}

function makeVendorAuthHeader(vendorId: string) {
  return `Bearer test-token-${vendorId}`;
}

function setupSeedFixtures() {
  gstInvoiceService.registerStores(
    (vendorId: string) => vendorRecords.get(vendorId),
    () => vendorInvoices
  );
  fulfilmentLifecycleService.registerStores({
    getVendorOrders: () => vendorOrders,
    getVendorProducts: () => vendorProducts,
    getVendorRecords: () => vendorRecords,
    getVendorWarehouses: () => vendorWarehouses,
    getVendorInvoices: () => vendorInvoices,
    releaseStockForVendorOrder: async (vo, reason) => {
      const custOrder = dbStore.orders.find((o) => o.orderNumber === vo.orderNumber);
      await orderSyncService.releaseVendorOrderSplitStock(vo, custOrder, reason);
    },
    ensureFinancials: async (vo, masterOrder) => {
      await orderSyncService.ensureDeliveredFinancials(vo, masterOrder);
    },
  });

  const vendorAId = 'vendor-wf-a';
  const vendorBId = 'vendor-wf-b';
  const partnerId = 'dp-wf-1';
  const customerId = 'cust-wf-1';

  vendorRecords.set(vendorAId, {
    id: vendorAId,
    tenantId: DEFAULT_TENANT_ID,
    name: 'Alpha Cement Depot',
    storeName: 'Alpha Cement Depot',
    status: 'APPROVED',
    onboardingStatus: 'APPROVED',
    isActive: true,
    businessInfo: {
      businessName: 'Alpha Cement Depot Pvt Ltd',
      address: { city: 'Bengaluru', state: 'Karnataka', pincode: '560001' },
    },
  } as any);

  vendorRecords.set(vendorBId, {
    id: vendorBId,
    tenantId: DEFAULT_TENANT_ID,
    name: 'Beta Steel Yard',
    storeName: 'Beta Steel Yard',
    status: 'APPROVED',
    onboardingStatus: 'APPROVED',
    isActive: true,
    businessInfo: {
      businessName: 'Beta Steel Yard Pvt Ltd',
      address: { city: 'Bengaluru', state: 'Karnataka', pincode: '560002' },
    },
  } as any);

  const upsertWh = (id: string, vendorId: string, name: string, pin: string) => {
    const idx = vendorWarehouses.findIndex((w: any) => w.id === id);
    const rec = {
      id,
      vendorId,
      tenantId: DEFAULT_TENANT_ID,
      name,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: pin,
      address: `${name}, Industrial Estate, Bengaluru - ${pin}`,
      isActive: true,
      status: 'ACTIVE',
      latitude: 12.9716,
      longitude: 77.5946,
    };
    if (idx >= 0) vendorWarehouses[idx] = rec as any;
    else vendorWarehouses.push(rec as any);
  };
  upsertWh('wh-wf-a', vendorAId, 'Alpha Main Yard', '560001');
  upsertWh('wh-wf-b', vendorBId, 'Beta Steel Yard', '560002');

  const seedProd = (dbStore.products[0] || {}) as any;

  const upsertProd = (
    id: string,
    vendorId: string,
    sku: string,
    name: string,
    price: number,
    whId: string
  ) => {
    const custProd = {
      id,
      tenantId: DEFAULT_TENANT_ID,
      vendorId,
      sku,
      name,
      category: seedProd.category || 'Cement & Concrete',
      categorySlug: seedProd.categorySlug || 'cement-concrete',
      mainCategoryId: seedProd.mainCategoryId,
      childCategoryId: seedProd.childCategoryId,
      productTypeId: seedProd.productTypeId,
      brand: 'BuildoraTest',
      price,
      mrp: price + 50,
      gstRate: 18,
      unit: 'Bag',
      inStock: true,
      isActive: true,
      isPublished: true,
      approvalStatus: 'APPROVED',
      stockCount: 500,
      reservedStock: 0,
      weightKg: 25,
      defaultWarehouseId: whId,
    };
    const pIdx = dbStore.products.findIndex((p: any) => p.id === id);
    if (pIdx >= 0) dbStore.products[pIdx] = custProd as any;
    else dbStore.products.push(custProd as any);

    const vp = {
      ...custProd,
      id: `vp-${id}`,
      approvalStatus: 'APPROVED',
      status: 'APPROVED',
      isActive: true,
    };
    const vpIdx = vendorProducts.findIndex((p: any) => p.id === vp.id);
    if (vpIdx >= 0) vendorProducts[vpIdx] = vp as any;
    else vendorProducts.push(vp as any);
  };
  upsertProd('prod-wf-a', vendorAId, 'WF-SKU-A', 'OPC 53 Cement Bag', 395, 'wh-wf-a');
  upsertProd('prod-wf-b', vendorBId, 'WF-SKU-B', 'TMT Steel Bar 12mm', 650, 'wh-wf-b');

  companyAdminDataService.deliveryPartners.set(partnerId, {
    id: partnerId,
    tenantId: DEFAULT_TENANT_ID,
    name: 'Ravi Logistics Fleet',
    code: 'RLF-01',
    contactPerson: 'Ravi Kumar',
    phone: '+919876543210',
    status: 'ACTIVE',
    vehicleTypes: ['Mini Truck', 'Tata Ace'],
    servicePincodes: ['560001', '560002', '560072'],
    baseCharge: 199,
    perKmCharge: 18,
    activeDeliveries: 0,
  } as any);

  return { vendorAId, vendorBId, partnerId, customerId };
}

describe('Order Status Lifecycle & Delivery Partner Assignment Parity', () => {
  beforeEach(() => {
    dbStore.orders.length = 0;
    dbStore.payments.length = 0;
    vendorOrders.length = 0;
    (fulfilmentLifecycleService as any).shipments?.clear?.();
    companyAdminDataService.dispatchAssignments.clear();
  });

  it('never assigns delivery partner on checkout or payment confirmation, and blocks premature steps', async () => {
    const { vendorAId, partnerId, customerId } = setupSeedFixtures();
    const custAuth = makeCustomerAuthHeader(customerId);
    const vendAuth = makeVendorAuthHeader(vendorAId);

    const createResult = await createAuthoritativeOrder({
      customerId,
      tenantId: DEFAULT_TENANT_ID,
      body: {
        items: [{ productId: 'prod-wf-a', quantity: 2 }],
        paymentMethod: 'NETBANKING',
        deliverySpeed: 'ASAP_60',
        deliveryAddress: {
          recipientName: 'Kathir',
          mobile: '+919988776655',
          building: 'Plot 12',
          area: 'Nagarabhavi',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560072',
        },
      },
      paymentMethod: 'NETBANKING',
      reserveOnly: true,
    });
    const created = createResult.order;

    assert.equal(created.status, 'ORDER_PLACED');
    assert.equal(created.deliveryPartner, undefined);
    assert.equal(
      created.timeline.some((t: any) => t.title === 'Vendor Dispatch Allocation'),
      false,
      'Must never inject synthetic Vendor Dispatch Allocation step at checkout'
    );

    const vo = vendorOrders.find((v) => v.orderNumber === created.orderNumber)!;
    assert.ok(vo, 'Vendor order split created');

    // Negative check: Vendor cannot accept before online payment succeeds
    await assert.rejects(
      () => fulfilmentLifecycleService.vendorAcceptOrder(vendorAId, vo.id, 'Vendor A'),
      BadRequestException
    );

    // Negative check: Delivery partner assignment fails while ORDER_PLACED & unpaid
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.assignDispatchVehicle(DEFAULT_TENANT_ID, {
          orderIdOrNumber: created.orderNumber,
          partnerId,
          vehicleNumber: 'KA-01-WF-1001',
        }),
      BadRequestException
    );

    // Verify online payment -> PAYMENT_VERIFIED (NOT ASSIGNED, no partner)
    const payRes = await finalizeSuccessfulOnlinePayment({
      order: created,
      razorpayOrderId: 'rzp_ord_wf_1',
      razorpayPaymentId: 'pay_wf_1',
      paymentMethod: 'NETBANKING',
      verifiedBy: 'RECONCILIATION',
    });
    assert.equal(payRes.order.status, 'PAYMENT_VERIFIED');
    assert.equal(payRes.order.deliveryPartner, undefined);

    const customerDetailAfterPay = ordersController.getOrderById(created.orderNumber, custAuth);
    assert.equal(customerDetailAfterPay.data.status, 'PAYMENT_VERIFIED');
    assert.equal(customerDetailAfterPay.data.deliveryPartner, null);

    // Negative check: Still cannot assign delivery partner at PAYMENT_VERIFIED
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.assignDispatchVehicle(DEFAULT_TENANT_ID, {
          orderIdOrNumber: created.orderNumber,
          partnerId,
          vehicleNumber: 'KA-01-WF-1001',
        }),
      BadRequestException
    );

    // Negative check: Cannot mark Ready for Pickup directly from NEW or VENDOR_ACCEPTED (skipping PREPARING)
    await assert.rejects(
      () => fulfilmentLifecycleService.vendorMarkReadyForPickup(vendorAId, vo.id, 'Vendor A'),
      BadRequestException
    );

    // Step 3: Vendor Accept
    await fulfilmentLifecycleService.vendorAcceptOrder(vendorAId, vo.id, 'Vendor A');
    assert.equal(vo.status, 'VENDOR_ACCEPTED');

    // Negative check: Still cannot mark Ready for Pickup directly from VENDOR_ACCEPTED without preparation
    await assert.rejects(
      () => fulfilmentLifecycleService.vendorMarkReadyForPickup(vendorAId, vo.id, 'Vendor A'),
      BadRequestException
    );
    // Negative check: Vendor cannot assign delivery partner before READY_FOR_PICKUP
    await assert.rejects(
      () =>
        vendorController.assignDeliveryPartner(
          vo.id,
          { partnerId, vehicleNumber: 'KA-01-WF-1001' },
          vendAuth
        ),
      BadRequestException
    );
    // Negative check: Vendor cannot impersonate Delivery Partner & mark PICKED_UP/DELIVERED
    await assert.rejects(
      () =>
        vendorController.updateOrderStatus(vo.id, { status: 'DELIVERED' as any }, vendAuth),
      ForbiddenException
    );

    // Step 4: Start Preparing -> still cannot assign Delivery Partner!
    await fulfilmentLifecycleService.vendorStartPreparing(vendorAId, vo.id, 'Preparing cement sacks');
    assert.equal(vo.status, 'PREPARING');
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.assignDispatchVehicle(DEFAULT_TENANT_ID, {
          orderIdOrNumber: created.orderNumber,
          partnerId,
          vehicleNumber: 'KA-01-WF-1001',
        }),
      BadRequestException
    );

    // Step 5: Mark Ready for Pickup -> shipment created WITHOUT partner yet
    await fulfilmentLifecycleService.vendorMarkReadyForPickup(vendorAId, vo.id, 'Vendor A', {
      confirmItemsPrepared: true,
      confirmQuantitiesVerified: true,
    });
    assert.equal(vo.status, 'READY_FOR_PICKUP');

    // Negative check: Cannot mark PICKED_UP before a Delivery Partner is assigned
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.updateShipmentTransitStatus({
          orderIdOrNumber: created.orderNumber,
          status: 'PICKED_UP',
        }),
      BadRequestException
    );

    // Step 6: Assign Delivery Partner (NOW succeeds!)
    const assignRes = await fulfilmentLifecycleService.assignDispatchVehicle(DEFAULT_TENANT_ID, {
      orderIdOrNumber: created.orderNumber,
      vendorOrderId: vo.id,
      partnerId,
      driverName: 'Ravi Kumar',
      driverPhone: '+919876543210',
      vehicleNumber: 'KA-01-WF-1001',
      vehicleType: 'Mini Truck',
    });
    assert.equal(assignRes.shipments[0].status, 'ASSIGNED');
    assert.equal(assignRes.shipments[0].partnerId, partnerId);

    const detailAfterAssign = ordersController.getOrderById(created.orderNumber, custAuth);
    assert.ok(detailAfterAssign.data.deliveryPartner, 'Delivery partner visible after Ready for Pickup assignment');
    assert.equal(detailAfterAssign.data.deliveryPartner.vehicleNumber, 'KA-01-WF-1001');

    // Negative check: Cannot skip PICKED_UP directly to OUT_FOR_DELIVERY or DELIVERED
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.updateShipmentTransitStatus({
          orderIdOrNumber: created.orderNumber,
          vendorOrderId: vo.id,
          status: 'OUT_FOR_DELIVERY',
        }),
      BadRequestException
    );
    await assert.rejects(
      () =>
        fulfilmentLifecycleService.confirmSiteDelivery({
          orderIdOrNumber: created.orderNumber,
          vendorOrderId: vo.id,
          otp: assignRes.shipments[0].deliveryOtp,
          recipientName: 'Site Supervisor',
          actorRole: 'DELIVERY_PARTNER',
          actorId: partnerId,
          actorName: 'Ravi Kumar',
        }),
      BadRequestException
    );

    // Step 7: Picked Up -> Step 8: Out for Delivery -> Step 9: Delivered
    await fulfilmentLifecycleService.updateShipmentTransitStatus({
      orderIdOrNumber: created.orderNumber,
      vendorOrderId: vo.id,
      status: 'PICKED_UP',
      location: 'Alpha Main Yard',
    });
    assert.equal(vo.status, 'PICKED_UP');

    await fulfilmentLifecycleService.updateShipmentTransitStatus({
      orderIdOrNumber: created.orderNumber,
      vendorOrderId: vo.id,
      status: 'OUT_FOR_DELIVERY',
      location: 'Nagarabhavi Ring Road',
    });
    assert.equal(vo.status, 'OUT_FOR_DELIVERY');

    await fulfilmentLifecycleService.confirmSiteDelivery({
      orderIdOrNumber: created.orderNumber,
      vendorOrderId: vo.id,
      otp: assignRes.shipments[0].deliveryOtp,
      recipientName: 'Kathir (Site Engineer)',
      actorRole: 'DELIVERY_PARTNER',
      actorId: partnerId,
      actorName: 'Ravi Kumar',
    });
    assert.equal(vo.status, 'DELIVERED');
    assert.equal(created.status, 'DELIVERED');
  });

  it('isolates multi-vendor split partner assignments and suppresses legacy premature checkout partners without mutating history', async () => {
    const { vendorAId, vendorBId, partnerId, customerId } = setupSeedFixtures();
    const custAuth = makeCustomerAuthHeader(customerId);

    const multiResult = await createAuthoritativeOrder({
      customerId,
      tenantId: DEFAULT_TENANT_ID,
      body: {
        items: [
          { productId: 'prod-wf-a', quantity: 1 },
          { productId: 'prod-wf-b', quantity: 1 },
        ],
        paymentMethod: 'COD',
        deliverySpeed: 'ASAP_60',
        deliveryAddress: {
          recipientName: 'Kathir',
          mobile: '+919988776655',
          building: 'Site B',
          area: 'Nagarabhavi',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560072',
        },
      },
      paymentMethod: 'COD',
      reserveOnly: false,
    });
    const multiOrder = multiResult.order;

    const splitA = vendorOrders.find((v) => v.orderNumber === multiOrder.orderNumber && v.vendorId === vendorAId)!;
    const splitB = vendorOrders.find((v) => v.orderNumber === multiOrder.orderNumber && v.vendorId === vendorBId)!;
    assert.ok(splitA && splitB);

    await fulfilmentLifecycleService.vendorAcceptOrder(vendorAId, splitA.id, 'Vendor A');
    await fulfilmentLifecycleService.vendorStartPreparing(vendorAId, splitA.id, 'Preparing A');
    await fulfilmentLifecycleService.vendorMarkReadyForPickup(vendorAId, splitA.id, 'Vendor A', {
      confirmItemsPrepared: true,
      confirmQuantitiesVerified: true,
    });
    await fulfilmentLifecycleService.vendorAcceptOrder(vendorBId, splitB.id, 'Vendor B');

    await fulfilmentLifecycleService.assignDispatchVehicle(DEFAULT_TENANT_ID, {
      orderIdOrNumber: multiOrder.orderNumber,
      vendorOrderId: splitA.id,
      partnerId,
      vehicleNumber: 'KA-01-SPLIT-A',
    });

    const custView = ordersController.getOrderById(multiOrder.orderNumber, custAuth).data;
    const viewSplitA = custView.vendorSplits.find((s: any) => s.vendorId === vendorAId);
    const viewSplitB = custView.vendorSplits.find((s: any) => s.vendorId === vendorBId);
    assert.ok(viewSplitA.driver, 'Ready split A should have its assigned driver');
    assert.equal(viewSplitB.driver, null, 'Unready split B must NEVER inherit split A driver');
    assert.notEqual(custView.status, 'DELIVERED');

    // Historical order read-time safeguard & non-destructive audit test
    const legacyOrder: any = {
      id: 'ord-legacy-1',
      orderNumber: 'BLD-LEGACY-2987',
      tenantId: DEFAULT_TENANT_ID,
      customerId,
      status: 'PAYMENT_VERIFIED',
      paymentStatus: 'PAID',
      paymentMethod: 'NETBANKING',
      grandTotal: 693,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
      deliveryPartner: {
        name: 'Pre-Assigned Legacy Fleet',
        phone: '+919999999999',
        vehicleNumber: 'KA-OLD-0001',
      },
      timeline: [
        { status: 'ORDER_PLACED', title: 'Order Placed', timestamp: new Date().toISOString(), completed: true },
        { status: 'CONFIRMED', title: 'Vendor Dispatch Allocation', timestamp: new Date().toISOString(), completed: true },
        { status: 'PAYMENT_VERIFIED', title: 'Payment Confirmed', timestamp: new Date().toISOString(), completed: true },
      ],
    };
    dbStore.orders.push(legacyOrder);

    const auditReport = ordersController.auditPrematureAssignments();
    assert.equal(auditReport.length, 1);
    assert.equal(auditReport[0]?.orderNumber, 'BLD-LEGACY-2987');
    assert.equal(auditReport[0]?.hasPrematurePartnerField, true);
    assert.equal(auditReport[0]?.hasSyntheticAllocationStep, true);

    const readLegacy = ordersController.getOrderById('BLD-LEGACY-2987', custAuth).data;
    assert.equal(readLegacy.deliveryPartner, null, 'Customer API must suppress premature legacy partner');
    assert.equal(
      readLegacy.timeline.some((t: any) => t.title === 'Vendor Dispatch Allocation'),
      false,
      'Customer API must suppress fake legacy Vendor Dispatch Allocation event'
    );
    // Verify original record & financial fields were not mutably wiped
    assert.equal(legacyOrder.grandTotal, 693);
    assert.equal(legacyOrder.paymentStatus, 'PAID');
  });
});
