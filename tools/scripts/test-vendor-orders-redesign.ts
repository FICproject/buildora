import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { dbStore } from '../../services/backend/api/src/database/store';
import {
  PlatformNotificationModel,
  PlatformOrderModel,
  PlatformProductModel,
  PlatformSettlementModel,
  PlatformShipmentModel,
  PlatformStockMovementModel,
  PlatformWarehouseModel,
  VendorInvoiceModel,
  platformPersistenceService,
} from '../../services/backend/api/src/database/platform-persistence.service';
import { VendorMongoModel } from '../../services/backend/api/src/modules/vendors/services/vendor-persistence.service';
import {
  DEFAULT_TENANT_ID,
  vendorInvoices,
  vendorOrders,
  vendorProducts,
  vendorRecords,
  vendorSettlements,
  vendorStockMovements,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';
import { platformNotificationService } from '../../services/backend/api/src/modules/notifications/platform-notification.service';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Vendor Orders E2E Assertion failed: ${msg}`);
  }
}

async function apiReq(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string; headers?: Record<string, string> } = {}
) {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...(options.headers || {}),
  };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
  });
  const contentType = res.headers.get('content-type') || '';
  if (contentType.includes('application/pdf')) {
    const buf = Buffer.from(await res.arrayBuffer());
    return { status: res.status, ok: res.ok, pdfBytes: buf.length, data: null };
  }
  const json: any = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data: json };
}

async function main() {
  const app = await NestFactory.create(AppModule, { logger: false });
  const port = 3097;
  await app.listen(port);
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const ts = Date.now();
  const createdVendorIds: string[] = [];
  const createdWhIds: string[] = [];
  const createdProductIds: string[] = [];
  const createdOrderIds: string[] = [];
  const createdOrderNumbers: string[] = [];
  const createdShipmentIds: string[] = [];
  const createdInvoiceIds: string[] = [];
  const createdSettlementIds: string[] = [];
  const createdPartnerIds: string[] = [];

  try {
    // 1. Setup Customer token, Vendor A (multi-warehouse) & Vendor B (approved) + Delivery Partner
    const customerId = `cust-ord-${ts}`;
    const custTokens = signCustomerToken({
      id: customerId,
      name: 'Arjun Contractor',
      email: `cust-${ts}@buildora-test.in`,
      phone: '9880011223',
      role: 'CUSTOMER',
    });
    const custToken = custTokens.accessToken;

    const createAndApproveVendor = async (suffix: string, gst: string) => {
      const s1 = await apiReq(baseUrl, '/vendor/registration/step1', {
        method: 'POST',
        body: {
          ownerName: `Owner ${suffix}`,
          email: `vo-${suffix}-${ts}@buildora-test.in`,
          phone: suffix === 'A' ? '9881100001' : '9881100002',
          password: 'Password@2026',
          confirmPassword: 'Password@2026',
        },
      });
      assert(s1.ok && s1.data?.vendorId && s1.data?.token, `Vendor ${suffix} created`);
      const rec = vendorRecords.get(s1.data.vendorId)!;
      rec.status = 'APPROVED';
      rec.storeName = `BuildSupply ${suffix}`;
      rec.businessInfo = {
        ...rec.businessInfo,
        businessName: `BuildSupply ${suffix} Pvt Ltd`,
        gstin: gst,
        address: {
          building: `Plot ${suffix}`,
          street: 'Industrial Main',
          area: 'Peenya',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560058',
          country: 'India',
        },
      };
      createdVendorIds.push(rec.id);
      return { id: rec.id, token: s1.data.token as string };
    };

    const vendorA = await createAndApproveVendor('A', '29AABCB1111F1Z1');
    const vendorB = await createAndApproveVendor('B', '29AABCB2222F1Z2');

    // Multiple pickup locations for Vendor A
    const whA1: any = {
      id: `vwh-a1-${ts}`,
      vendorId: vendorA.id,
      tenantId: DEFAULT_TENANT_ID,
      warehouseName: 'Vendor A Peenya Depot',
      name: 'Vendor A Peenya Depot',
      address: 'Plot 12, Peenya',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560058',
      isPrimary: true,
      isActive: true,
      status: 'ACTIVE',
    };
    const whA2: any = {
      id: `vwh-a2-${ts}`,
      vendorId: vendorA.id,
      tenantId: DEFAULT_TENANT_ID,
      warehouseName: 'Vendor A Hosur Branch',
      name: 'Vendor A Hosur Branch',
      address: 'Plot 88, Bommasandra',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560099',
      isPrimary: false,
      isActive: true,
      status: 'ACTIVE',
    };
    vendorWarehouses.push(whA1, whA2);
    createdWhIds.push(whA1.id, whA2.id);

    // Products: ProdA (10 units in whA1, 0 in whA2) & ProdB (20 units), inheriting active taxonomy fields
    const sampleTax = (dbStore.products.find((p: any) => p.categorySlug && p.subcategorySlug) || {}) as any;
    const taxFields = {
      mainCategoryId: sampleTax.mainCategoryId,
      mainCategorySlug: sampleTax.mainCategorySlug,
      mainCategoryName: sampleTax.mainCategoryName,
      childCategoryId: sampleTax.childCategoryId,
      childCategorySlug: sampleTax.childCategorySlug,
      childCategoryName: sampleTax.childCategoryName,
      categoryId: sampleTax.categoryId,
      category: sampleTax.category || 'Civil & Interiors',
      categorySlug: sampleTax.categorySlug || 'civil-interiors',
      subcategoryId: sampleTax.subcategoryId,
      subcategory: sampleTax.subcategory || 'Cement',
      subcategorySlug: sampleTax.subcategorySlug || 'cement',
      approvalStatus: 'APPROVED',
      isActive: true,
      isSuspended: false,
    };

    const prodA: any = {
      ...taxFields,
      id: `vp-orda-${ts}`,
      vendorId: vendorA.id,
      tenantId: DEFAULT_TENANT_ID,
      name: 'UltraTech Portland Cement 50kg',
      slug: `ut-cement-${ts}`,
      sku: `SKU-CEM-${ts}`,
      brand: 'UltraTech',
      price: 400,
      mrp: 450,
      discount: 11,
      unit: '50kg Bag',
      gstRate: 28,
      hsnCode: '2523',
      inStock: true,
      stockCount: 10,
      stock: 10,
      reservedStock: 0,
      status: 'APPROVED',
      warehouseId: whA1.id,
      warehouseStocks: { [whA1.id]: 10, [whA2.id]: 0 },
      images: ['https://example.com/cement.jpg'],
      deliverySpeedAvailable: ['ASAP_60'],
      specifications: {},
      createdAt: new Date().toISOString(),
    };
    const prodB: any = {
      ...taxFields,
      id: `vp-ordb-${ts}`,
      vendorId: vendorB.id,
      tenantId: DEFAULT_TENANT_ID,
      name: 'Astral CPVC Pipe 1 Inch',
      slug: `cpvc-${ts}`,
      sku: `SKU-PIPE-${ts}`,
      brand: 'Astral',
      price: 500,
      mrp: 550,
      discount: 9,
      unit: 'Piece',
      gstRate: 18,
      hsnCode: '3917',
      inStock: true,
      stockCount: 20,
      stock: 20,
      reservedStock: 0,
      status: 'APPROVED',
      images: ['https://example.com/pipe.jpg'],
      deliverySpeedAvailable: ['ASAP_60'],
      specifications: {},
      createdAt: new Date().toISOString(),
    };
    vendorProducts.push(prodA, prodB);
    dbStore.products.push(prodA, prodB);
    createdProductIds.push(prodA.id, prodB.id);

    // Active Delivery Partner
    const partnerId = `dp-ord-${ts}`;
    const dp: any = {
      id: partnerId,
      tenantId: DEFAULT_TENANT_ID,
      name: 'Buildora Fleet Express',
      code: `DP-${ts}`,
      contactPerson: 'Karthik Rider',
      phone: '9900112233',
      vehicleTypes: ['Tata Ace', 'Mini Truck'],
      servicePincodes: ['560058', '560038'],
      status: 'ACTIVE',
      activeDeliveries: 0,
    };
    companyAdminDataService.deliveryPartners.set(partnerId, dp);
    createdPartnerIds.push(partnerId);

    // 2. Customer places multi-vendor COD order (ProdA x 4 from Vendor A + ProdB x 3 from Vendor B)
    const createOrderRes = await apiReq(baseUrl, '/orders', {
      method: 'POST',
      token: custToken,
      body: {
        items: [
          { productId: prodA.id, quantity: 4 },
          { productId: prodB.id, quantity: 3 },
        ],
        paymentMethod: 'COD',
        deliverySpeed: 'ASAP_60',
        deliveryAddress: {
          recipientName: 'Arjun Contractor',
          mobile: '9880011223',
          building: 'Site 42',
          street: '100ft Rd',
          area: 'Indiranagar',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560038',
        },
      },
    });
    assert(createOrderRes.ok && createOrderRes.data?.data?.orderNumber, `Order creation failed: ${JSON.stringify(createOrderRes.data)}`);
    const masterOrder = createOrderRes.data.data;
    const orderNumber = masterOrder.orderNumber;
    createdOrderIds.push(masterOrder.id);
    createdOrderNumbers.push(orderNumber);

    // Verify Vendor A sees ONLY Vendor A items (400*4 = 1600) & Vendor B sees ONLY Vendor B items (500*3 = 1500)
    const listA = await apiReq(baseUrl, `/vendor/orders?search=${encodeURIComponent(orderNumber)}`, {
      token: vendorA.token,
    });
    assert(listA.ok && listA.data.data.length === 1, 'Vendor A sees 1 split order without duplicates');
    const voA = listA.data.data[0];
    createdOrderIds.push(voA.id);
    assert(voA.items.length === 1 && voA.items[0].sku === prodA.sku, 'Vendor A sees only Vendor A product');
    assert(voA.totalAmount === 1600, `Vendor A total must be 1600 (GST-inclusive), got ${voA.totalAmount}`);
    assert(listA.data.summaryCounts?.newOrders >= 1, 'Vendor A summaryCounts populated');

    const listB = await apiReq(baseUrl, `/vendor/orders?search=${encodeURIComponent(orderNumber)}`, {
      token: vendorB.token,
    });
    assert(listB.ok && listB.data.data.length === 1, 'Vendor B sees 1 split order');
    const voB = listB.data.data[0];
    createdOrderIds.push(voB.id);
    assert(voB.items.length === 1 && voB.items[0].sku === prodB.sku, 'Vendor B sees only Vendor B product');
    assert(voB.totalAmount === 1500, `Vendor B total must be 1500, got ${voB.totalAmount}`);

    // Cross-vendor isolation check
    const crossGet = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}`, {
      token: vendorB.token,
    });
    assert(crossGet.status === 403, `Expected 403 on cross-vendor GET, got ${crossGet.status}`);
    const crossAccept = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/accept`, {
      method: 'POST',
      token: vendorB.token,
    });
    assert(crossAccept.status === 403, `Expected 403 on cross-vendor accept, got ${crossAccept.status}`);

    // 3. Accept Vendor A -> Prevent Double Accept -> Start Preparing
    const accA = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/accept`, {
      method: 'POST',
      token: vendorA.token,
    });
    assert(accA.ok && accA.data.data.status === 'VENDOR_ACCEPTED', 'Vendor A accepted order');

    const dupAcc = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/accept`, {
      method: 'POST',
      token: vendorA.token,
    });
    assert(dupAcc.status === 400, `Double acceptance must be blocked (got ${dupAcc.status})`);

    const prepA = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/start-preparing`, {
      method: 'POST',
      token: vendorA.token,
    });
    assert(prepA.ok && prepA.data.data.status === 'PREPARING', 'Vendor A moved order to PREPARING');

    // 4. Multi-location stock validation on Ready for Pickup (whA2 has 0 stock -> 400; whA1 has 10 -> 200)
    const badWhReady = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/ready-for-pickup`, {
      method: 'POST',
      token: vendorA.token,
      body: { warehouseId: whA2.id, confirmItemsPrepared: true, confirmQuantitiesVerified: true },
    });
    assert(badWhReady.status === 400, 'Selecting warehouse with 0 mapped stock must be rejected');

    const goodReady = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/ready-for-pickup`, {
      method: 'POST',
      token: vendorA.token,
      body: { warehouseId: whA1.id, confirmItemsPrepared: true, confirmQuantitiesVerified: true },
    });
    assert(goodReady.ok && goodReady.data.data.vendorOrder.status === 'READY_FOR_PICKUP', 'Vendor A marked Ready for Pickup');
    const shpA = goodReady.data.data.shipment;
    createdShipmentIds.push(shpA.id);
    assert(shpA.eligibleForAssignment === true && shpA.eligiblePartnersCount >= 1, 'Shipment eligible & matched active partners');

    // Vendor MUST NOT manually override to Picked Up / Delivered / Handover
    const blockedHandover = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/handover`, {
      method: 'POST',
      token: vendorA.token,
      body: { vehicleNumber: 'KA01-9999' },
    });
    assert(blockedHandover.status === 403, `Vendor handover must be blocked with 403 (got ${blockedHandover.status})`);
    const blockedDeliver = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/status`, {
      method: 'PUT',
      token: vendorA.token,
      body: { status: 'DELIVERED' },
    });
    assert(blockedDeliver.status === 403, 'Vendor status=DELIVERED override must return 403');

    // Vendor Token MUST NOT call delivery partner pickup endpoint
    const vendorTryPartner = await apiReq(baseUrl, `/delivery/assignments/${encodeURIComponent(orderNumber)}/pickup`, {
      method: 'POST',
      token: vendorA.token,
      body: { vendorOrderId: voA.id },
    });
    assert(vendorTryPartner.status === 403, 'Vendor token calling delivery partner pickup endpoint must return 403');

    // 5. Delivery Partner accepts -> picks up -> out for delivery -> delivers with OTP
    const dpAvail = await apiReq(baseUrl, '/delivery/available-orders', {
      headers: { 'x-partner-id': partnerId },
    });
    assert(dpAvail.ok && dpAvail.data.data.some((d: any) => d.vendorOrderId === voA.id), 'Order visible in Delivery Partner queue');

    const dpAccept = await apiReq(baseUrl, `/delivery/assignments/${encodeURIComponent(orderNumber)}/accept`, {
      method: 'POST',
      headers: { 'x-partner-id': partnerId },
      body: { vendorOrderId: voA.id, vehicleNumber: 'KA-01-DL-5544', vehicleType: 'Mini Truck' },
    });
    assert(dpAccept.ok, `Delivery partner accept failed: ${JSON.stringify(dpAccept.data)}`);

    const dpPickup = await apiReq(baseUrl, `/delivery/assignments/${encodeURIComponent(orderNumber)}/pickup`, {
      method: 'POST',
      headers: { 'x-partner-id': partnerId },
      body: { vendorOrderId: voA.id },
    });
    assert(dpPickup.ok, 'Delivery partner pickup succeeded');

    const detailAfterPickup = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}`, {
      token: vendorA.token,
    });
    assert(detailAfterPickup.ok && detailAfterPickup.data.data.status === 'PICKED_UP', 'Vendor sees status PICKED_UP');
    assert(detailAfterPickup.data.data.deliveryPartner?.vehicleNumber === 'KA-01-DL-5544', 'Vendor sees authorized partner details');

    const dpOfd = await apiReq(baseUrl, `/delivery/assignments/${encodeURIComponent(orderNumber)}/out-for-delivery`, {
      method: 'POST',
      headers: { 'x-partner-id': partnerId },
      body: { vendorOrderId: voA.id, location: 'Indiranagar 100ft Rd' },
    });
    assert(dpOfd.ok, 'Delivery partner marked OUT_FOR_DELIVERY');

    const dpDeliv = await apiReq(baseUrl, `/delivery/assignments/${encodeURIComponent(orderNumber)}/deliver`, {
      method: 'POST',
      headers: { 'x-partner-id': partnerId },
      body: { vendorOrderId: voA.id, otp: shpA.deliveryOtp, recipientName: 'Site Supervisor' },
    });
    assert(dpDeliv.ok, `Delivery completion failed: ${JSON.stringify(dpDeliv.data)}`);

    const detailAfterDeliv = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}`, {
      token: vendorA.token,
    });
    assert(detailAfterDeliv.ok && detailAfterDeliv.data.data.status === 'DELIVERED', 'Vendor sees DELIVERED status');
    assert(detailAfterDeliv.data.data.paymentStatus === 'PAID', 'COD payment marked PAID upon verified delivery');
    assert(Boolean(detailAfterDeliv.data.data.invoice?.invoiceNumber), 'GST Invoice generated');
    createdInvoiceIds.push(detailAfterDeliv.data.data.invoice.id);

    const settl = vendorSettlements.find((s: any) => s.orderNumber === orderNumber && s.vendorId === vendorA.id);
    assert(Boolean(settl), 'Vendor settlement accrued after delivery');
    if (settl) createdSettlementIds.push(settl.id);

    const invPdf = await apiReq(
      baseUrl,
      `/vendor/invoices/${encodeURIComponent(detailAfterDeliv.data.data.invoice.id)}/pdf`,
      { token: vendorA.token }
    );
    assert(invPdf.ok && (invPdf.pdfBytes || 0) > 100, 'GST Invoice PDF downloadable when generated');

    // Verify customer tracking & order details API reflects Partner pickup & Delivery
    const custTrack = await apiReq(baseUrl, `/orders/${encodeURIComponent(orderNumber)}/details`, {
      token: custToken,
    });
    assert(custTrack.ok && custTrack.data?.data?.vendorSplits?.some((s: any) => s.status === 'DELIVERED'), 'Customer tracking/details reflects DELIVERED vendor split');

    // Verify backend combined filters & pagination on GET /vendor/orders
    const todayStr = new Date().toISOString().slice(0, 10);
    const filteredList = await apiReq(
      baseUrl,
      `/vendor/orders?status=DELIVERED&paymentStatus=PAID&paymentMethod=COD&date=${todayStr}&search=${encodeURIComponent(orderNumber)}&page=1&limit=5`,
      { token: vendorA.token }
    );
    assert(
      filteredList.ok &&
        filteredList.data.data.length === 1 &&
        filteredList.data.data[0].id === voA.id &&
        filteredList.data.page === 1 &&
        filteredList.data.totalPages >= 1,
      'Combined status + payment + date + search + pagination query works accurately'
    );

    // Rejection blocked after delivery
    const postDelivReject = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voA.id)}/reject`, {
      method: 'POST',
      token: vendorA.token,
      body: { reason: 'Late reject attempt' },
    });
    assert(postDelivReject.status === 400, 'Rejection after delivery blocked with 400');

    // 6. Test Vendor B rejection releases stock cleanly & Customer tracking reflects update
    const stockBeforeRejectB = prodB.stockCount; // 17 (20 - 3 from checkout)
    const rejB = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voB.id)}/reject`, {
      method: 'POST',
      token: vendorB.token,
      body: { reason: 'Batch quality failed inspection' },
    });
    assert(rejB.ok && rejB.data.data.status === 'REJECTED', 'Vendor B rejected split');
    assert(prodB.stockCount === stockBeforeRejectB + 3, `Vendor B stock must restore to 20, got ${prodB.stockCount}`);

    // 7. Test Razorpay pending payment blocks vendor acceptance + Paid online rejection sets REFUND_INITIATED (not REFUNDED) + Insufficient Stock check
    const rzpRes = await apiReq(baseUrl, '/orders', {
      method: 'POST',
      token: custToken,
      body: {
        items: [{ productId: prodB.id, quantity: 2 }],
        paymentMethod: 'RAZORPAY',
        reserveOnly: true,
        deliverySpeed: 'ASAP_60',
        deliveryAddress: masterOrder.deliveryAddress,
      },
    });
    assert(rzpRes.ok && rzpRes.data?.data?.orderNumber, 'Razorpay pending order created');
    const rzpOrdJson = rzpRes.data.data;
    const rzpOrd = dbStore.orders.find((o) => o.orderNumber === rzpOrdJson.orderNumber) as any;
    createdOrderIds.push(rzpOrdJson.id);
    createdOrderNumbers.push(rzpOrdJson.orderNumber);
    const voRzp = vendorOrders.find((vo) => vo.orderNumber === rzpOrdJson.orderNumber && vo.vendorId === vendorB.id)!;
    createdOrderIds.push(voRzp.id);

    const pendingPayAccept = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voRzp.id)}/accept`, {
      method: 'POST',
      token: vendorB.token,
    });
    assert(pendingPayAccept.status === 400, `Vendor cannot accept unverified Razorpay payment order (got ${pendingPayAccept.status})`);

    // Mark payment PAID on authoritative store & simulate insufficient reserved yard stock -> accept must fail stock validation
    rzpOrd.paymentStatus = 'PAID';
    rzpOrd.stockReservedOnly = true;
    (voRzp as any).paymentStatus = 'PAID';
    const prevStockB = prodB.stockCount;
    const prevReservedB = prodB.reservedStock;
    prodB.stockCount = 1; // Below ordered qty=2
    prodB.reservedStock = 2;
    const stockFailAcc = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voRzp.id)}/accept`, {
      method: 'POST',
      token: vendorB.token,
    });
    assert(stockFailAcc.status === 400, 'Accept with insufficient live stock fails validation');

    // Restore stock & reject paid order -> refundStatus REFUND_INITIATED (never falsely REFUNDED without webhook!)
    prodB.stockCount = prevStockB;
    prodB.reservedStock = prevReservedB;
    rzpOrd.stockReservedOnly = false;
    const rejPaid = await apiReq(baseUrl, `/vendor/orders/${encodeURIComponent(voRzp.id)}/reject`, {
      method: 'POST',
      token: vendorB.token,
      body: { reason: 'Out of stock in yard' },
    });
    assert(
      rejPaid.ok && rejPaid.data?.data?.refundStatus === 'REFUND_INITIATED',
      `Paid order rejection triggers REFUND_INITIATED without faking completion (got status=${rejPaid.status}, body=${JSON.stringify(rejPaid.data)})`
    );
    assert(rzpOrd.paymentStatus === 'PAID', 'paymentStatus stays PAID until gateway webhook confirms refund.processed');

    // Test Customer Cancellation -> vendor split moves to CANCELLED cleanly & history preserved
    const cancelOrdRes = await apiReq(baseUrl, '/orders', {
      method: 'POST',
      token: custToken,
      body: {
        items: [{ productId: prodB.id, quantity: 1 }],
        paymentMethod: 'COD',
        deliverySpeed: 'ASAP_60',
        deliveryAddress: masterOrder.deliveryAddress,
      },
    });
    assert(cancelOrdRes.ok, 'Order created for customer cancellation test');
    const cOrd = cancelOrdRes.data.data;
    createdOrderIds.push(cOrd.id);
    createdOrderNumbers.push(cOrd.orderNumber);
    const voCancel = vendorOrders.find((vo) => vo.orderNumber === cOrd.orderNumber && vo.vendorId === vendorB.id)!;
    createdOrderIds.push(voCancel.id);

    const custCancelRes = await apiReq(baseUrl, `/orders/${encodeURIComponent(cOrd.orderNumber)}/cancel`, {
      method: 'POST',
      token: custToken,
      body: { reason: 'Site schedule shifted' },
    });
    assert(custCancelRes.ok, 'Customer cancellation succeeded');
    assert(voCancel.status === 'CANCELLED', `Vendor split should transition to CANCELLED, got ${voCancel.status}`);

    // 8. Dedup check on idempotent dispatch + Persistence in MongoDB check
    const dedupKey = `test-dedup-${ts}`;
    const n1 = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: vendorA.id,
      type: 'ORDER',
      title: 'Test Event',
      message: 'Message 1',
      metadata: { dedupKey },
    });
    const n2 = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: vendorA.id,
      type: 'ORDER',
      title: 'Test Event',
      message: 'Message 1',
      metadata: { dedupKey },
    });
    assert(n1.id === n2.id, 'Duplicate notifications prevented for same dedupKey');
    await PlatformNotificationModel.deleteOne({ id: n1.id }).catch(() => {});

    const persistedVo = await PlatformOrderModel.findOne({ id: voA.id }).lean();
    assert(Boolean(persistedVo) && (persistedVo as any).status === 'DELIVERED', 'Final order status persisted in MongoDB');

    console.log('✅ All Vendor Portal Orders Redesign E2E tests passed!');
  } finally {
    // Cleanup ONLY synthetic fixtures created by this test
    for (const id of createdShipmentIds) {
      const idx = dbStore.shipments.findIndex((s: any) => s.id === id);
      if (idx >= 0) dbStore.shipments.splice(idx, 1);
      await PlatformShipmentModel.deleteOne({ id }).catch(() => {});
    }
    for (const id of createdInvoiceIds) {
      const idx = vendorInvoices.findIndex((i) => i.id === id);
      if (idx >= 0) vendorInvoices.splice(idx, 1);
      await VendorInvoiceModel.deleteOne({ id }).catch(() => {});
    }
    for (const id of createdSettlementIds) {
      const idx = vendorSettlements.findIndex((s) => s.id === id);
      if (idx >= 0) vendorSettlements.splice(idx, 1);
      await PlatformSettlementModel.deleteOne({ id }).catch(() => {});
    }
    for (const ordNo of createdOrderNumbers) {
      companyAdminDataService.dispatchAssignments.delete(ordNo);
      await PlatformStockMovementModel.deleteMany({ referenceNumber: ordNo }).catch(() => {});
      for (let i = vendorStockMovements.length - 1; i >= 0; i--) {
        if ((vendorStockMovements[i] as any).referenceNumber === ordNo) {
          vendorStockMovements.splice(i, 1);
        }
      }
    }
    for (const id of createdOrderIds) {
      const vIdx = vendorOrders.findIndex((o) => o.id === id);
      if (vIdx >= 0) vendorOrders.splice(vIdx, 1);
      const mIdx = dbStore.orders.findIndex((o) => o.id === id);
      if (mIdx >= 0) dbStore.orders.splice(mIdx, 1);
      await PlatformOrderModel.deleteOne({ id }).catch(() => {});
    }
    for (const id of createdProductIds) {
      const vpIdx = vendorProducts.findIndex((p) => p.id === id);
      if (vpIdx >= 0) vendorProducts.splice(vpIdx, 1);
      const dpIdx = dbStore.products.findIndex((p) => p.id === id);
      if (dpIdx >= 0) dbStore.products.splice(dpIdx, 1);
      await PlatformProductModel.deleteOne({ id }).catch(() => {});
    }
    for (const id of createdWhIds) {
      const wIdx = vendorWarehouses.findIndex((w: any) => w.id === id);
      if (wIdx >= 0) vendorWarehouses.splice(wIdx, 1);
      await PlatformWarehouseModel.deleteOne({ id }).catch(() => {});
    }
    for (const id of createdPartnerIds) {
      companyAdminDataService.deliveryPartners.delete(id);
    }
    for (const vid of createdVendorIds) {
      await PlatformNotificationModel.deleteMany({ recipientId: vid }).catch(() => {});
      await VendorMongoModel.deleteOne({ id: vid }).catch(() => {});
      vendorRecords.delete(vid);
    }
    await app.close().catch(() => {});
  }
}

main().catch((err) => {
  console.error('❌ Test failed:', err);
  process.exit(1);
});
