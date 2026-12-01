import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { dbStore } from '../../services/backend/api/src/database/store';
import {
  PlatformOrderModel,
  PlatformProductModel,
  PlatformShipmentModel,
  PlatformWarehouseModel,
  platformPersistenceService,
} from '../../services/backend/api/src/database/platform-persistence.service';
import {
  syncAllVendorWarehousesIdempotent,
  vendorOrders,
  vendorProducts,
  vendorRecords,
  vendorWarehouses,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { VendorMongoModel } from '../../services/backend/api/src/modules/vendors/services/vendor-persistence.service';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';
import { validateVendorStep3 } from '../../packages/validation/src';

const VALID_PNG_BYTES = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89,
]);

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Vendor Warehouse E2E failed: ${msg}`);
  }
}

async function apiJson(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string; tenantId?: string } = {}
) {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  if (options.tenantId) headers['x-tenant-id'] = options.tenantId;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
  });
  const json: any = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data: json };
}

async function uploadDoc(
  baseUrl: string,
  type: string,
  fileName: string,
  title: string,
  identificationNumber?: string
) {
  const form = new FormData();
  const blob = new Blob([new Uint8Array(VALID_PNG_BYTES)], { type: 'image/png' });
  form.append('document', blob, fileName);
  form.append('type', type);
  form.append('title', title);
  if (identificationNumber) form.append('identificationNumber', identificationNumber);
  const res = await fetch(`${baseUrl}/vendor/registration/upload-doc-file`, {
    method: 'POST',
    body: form,
  });
  const json: any = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`Upload failed for ${type}: ${JSON.stringify(json)}`);
  return json.document || json.data?.document || json;
}

async function registerVendorFull(
  baseUrl: string,
  opts: {
    suffix: string;
    storeName: string;
    businessName: string;
    city: string;
    state: string;
    pincode: string;
    address: string;
    warehouses: Array<{ id: string; name: string; warehouseName?: string }>;
  }
) {
  const email = `wh.test.${opts.suffix}@example.com`;
  const phone = `98${String(Math.floor(10000000 + Math.random() * 89999999)).slice(0, 8)}`;

  const ownerName = opts.city === 'Bengaluru' ? 'Ramesh Sharma' : 'Kiran Gowda';

  const signup = await apiJson(baseUrl, '/vendor/registration/step1', {
    method: 'POST',
    body: {
      ownerName,
      email,
      phone,
      password: 'Password@2026',
      confirmPassword: 'Password@2026',
    },
  });
  assert(signup.ok, `Signup failed (${opts.suffix}): ${JSON.stringify(signup.data)}`);
  const vendorToken = signup.data.token || signup.data.accessToken;
  const vendorId = signup.data.vendorId || signup.data.vendor?.id;
  assert(vendorToken && vendorId, 'Missing vendor token or ID on signup');

  const docs = await Promise.all([
    uploadDoc(baseUrl, 'AADHAAR_CARD', 'aadhaar.png', 'Aadhaar Card Document', '456712349876'),
    uploadDoc(baseUrl, 'PAN_CARD', 'pan.png', 'PAN Card Document', 'AABCG1234F'),
    uploadDoc(baseUrl, 'BUSINESS_REGISTRATION', 'trade.png', 'Trade License Certificate'),
    uploadDoc(baseUrl, 'CANCELLED_CHEQUE', 'cheque.png', 'Cancelled Cheque', '50200012345678'),
  ]);

  const submit = await apiJson(baseUrl, '/vendor/registration/submit', {
    method: 'POST',
    token: vendorToken,
    body: {
      vendorId,
      wizardData: {
        ownerName,
        email,
        phone,
        isEmailVerified: true,
        isPhoneVerified: true,
        legalBusinessName: opts.businessName,
        storeName: opts.storeName,
        businessType: 'MANUFACTURER',
        businessRegistrationType: 'LLP',
        yearOfEstablishment: '2021',
        country: 'India',
        state: opts.state,
        city: opts.city,
        pincode: opts.pincode,
        completeAddress: opts.address,
        warehouses: opts.warehouses,
        aadhaarNumber: '456712349876',
        gstStatus: 'NOT_REGISTERED',
        pan: 'AABCG1234F',
        msmeStatus: 'NOT_REGISTERED',
        documents: docs,
        bankDetails: {
          accountHolderName: ownerName,
          bankName: 'HDFC Bank',
          accountNumber: '50200012345678',
          confirmAccountNumber: '50200012345678',
          ifsc: 'HDFC0000123',
          accountType: 'CURRENT',
        },
        termsAccepted: true,
        privacyAccepted: true,
        currentStep: 5,
      },
    },
  });
  assert(submit.ok, `Register submit failed (${opts.suffix}): ${JSON.stringify(submit.data)}`);
  return {
    vendorId,
    token: submit.data.token || submit.data.accessToken || vendorToken,
    vendor: submit.data.vendor || vendorRecords.get(vendorId),
  };
}

async function run() {
  let app: any;
  const createdVendorIds: string[] = [];
  const createdWhIds: string[] = [];
  const createdProductIds: string[] = [];
  const createdOrderIds: string[] = [];
  const createdShipmentIds: string[] = [];
  const createdOrderNumbers: string[] = [];

  try {
    app = await NestFactory.create(AppModule, { logger: ['error', 'warn'] });
    await app.init();
    const server = await app.listen(0);
    const addr = server.address();
    const baseUrl = `http://127.0.0.1:${typeof addr === 'string' ? addr : addr.port}/api/v1`;

    // 1. Validate empty warehouse row rejection in shared validation package
    const badStep3 = validateVendorStep3({
      pincode: '560038',
      country: 'India',
      state: 'Karnataka',
      city: 'Bengaluru',
      completeAddress: '42 Indiranagar 100ft Road',
      warehouses: [{ name: '' }],
    });
    assert(!badStep3.isValid && Boolean(badStep3.errors.warehouses), 'Empty warehouse name must fail Step 3 validation');

    const zeroWhStep3 = validateVendorStep3({
      pincode: '560038',
      country: 'India',
      state: 'Karnataka',
      city: 'Bengaluru',
      completeAddress: '42 Indiranagar 100ft Road',
      warehouses: [],
    });
    assert(zeroWhStep3.isValid, 'Zero custom warehouses must remain valid');

    // Login Company Admin
    const adminLogin = await apiJson(baseUrl, '/company-admin/auth/login', {
      method: 'POST',
      body: { email: 'admin@buildora.in', password: 'Admin@123' },
    });
    assert(adminLogin.ok, `Admin login failed: ${JSON.stringify(adminLogin.data)}`);
    const adminToken = adminLogin.data.data?.accessToken || adminLogin.data.data?.token || adminLogin.data.token;
    assert(adminToken, 'Missing admin JWT token');

    // 2. Register Vendor A with 2 name-only warehouses & Vendor B with 0 custom warehouses
    const ts = Date.now();
    const vendorA = await registerVendorFull(baseUrl, {
      suffix: `a-${ts}`,
      storeName: `Indiranagar Builders ${ts}`,
      businessName: `Indiranagar Builders Pvt Ltd ${ts}`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560038',
      address: '42 Indiranagar 100ft Road',
      warehouses: [
        { id: `wh-a1-${ts}`, name: `Indiranagar Dispatch Hub ${ts}` },
        { id: `wh-a2-${ts}`, name: `Domlur Supply Point ${ts}` },
      ],
    });
    createdVendorIds.push(vendorA.vendorId);

    const vendorB = await registerVendorFull(baseUrl, {
      suffix: `b-${ts}`,
      storeName: `Mysuru Aggregates ${ts}`,
      businessName: `Mysuru Aggregates LLP ${ts}`,
      city: 'Mysuru',
      state: 'Karnataka',
      pincode: '570001',
      address: '18 Sayyaji Rao Road',
      warehouses: [],
    });
    createdVendorIds.push(vendorB.vendorId);

    const whsA = vendorWarehouses.filter((w) => w.vendorId === vendorA.vendorId);
    const whsB = vendorWarehouses.filter((w) => w.vendorId === vendorB.vendorId);
    createdWhIds.push(...whsA.map((w) => w.id), ...whsB.map((w) => w.id));

    assert(whsA.length === 2, `Expected 2 warehouses for Vendor A, got ${whsA.length}`);
    assert(
      whsA.every(
        (w) =>
          w.locationSource === 'registeredBusinessAddress' &&
          w.address?.includes('42 Indiranagar') &&
          w.pincode === '560038' &&
          w.ownershipType === 'VENDOR_OWNED'
      ),
      'Vendor A warehouses should inherit registered business address cleanly'
    );
    assert(whsB.length === 1, `Expected 1 default warehouse for Vendor B (0 input rows), got ${whsB.length}`);
    assert(
      whsB[0].locationSource === 'registeredBusinessAddress' && whsB[0].pincode === '570001',
      'Vendor B default warehouse must inherit Vendor B registered address'
    );

    // 3. Test Idempotent Migration & Legacy Data Preservation
    const beforeCount = vendorWarehouses.length;
    await syncAllVendorWarehousesIdempotent({ persist: false });
    await syncAllVendorWarehousesIdempotent({ persist: false });
    assert(vendorWarehouses.length === beforeCount, 'Idempotent migration must not create duplicate warehouses');

    const legacyWh = vendorWarehouses.find((w) => w.id === 'wh-blr-02');
    assert(
      legacyWh && legacyWh.ownershipType === 'LEGACY_PLATFORM' && legacyWh.needsManualReview === true,
      'Legacy unlinked warehouse records must be preserved and flagged for manual review'
    );

    // 4. Test Company Admin Vendor Warehouse Directory API & Filtering
    const dirAll = await apiJson(baseUrl, '/company-admin/warehouses?includeMeta=1', { token: adminToken });
    assert(dirAll.ok, `Directory fetch failed: ${JSON.stringify(dirAll.data)}`);
    const payloadAll = dirAll.data.data;
    assert(Array.isArray(payloadAll.warehouses), 'Directory must return warehouses array');
    assert(
      !payloadAll.warehouses.some((w: any) => w.id === 'wh-blr-02'),
      'Legacy unlinked company hubs must NOT appear in Vendor Warehouse Directory rows'
    );
    assert(payloadAll.flaggedLegacyCount >= 1, 'flaggedLegacyCount should report preserved unmatched legacy hubs');

    const searchByWhName = await apiJson(
      baseUrl,
      `/company-admin/warehouses?search=${encodeURIComponent(`Domlur Supply Point ${ts}`)}&includeMeta=1`,
      { token: adminToken }
    );
    assert(
      searchByWhName.data.data.warehouses.length === 1 &&
        searchByWhName.data.data.warehouses[0].vendorId === vendorA.vendorId,
      'Search by warehouse name must match Vendor A Domlur warehouse'
    );

    const filterByState = await apiJson(
      baseUrl,
      `/company-admin/warehouses?state=Karnataka&city=Mysuru&includeMeta=1`,
      { token: adminToken }
    );
    assert(
      filterByState.data.data.warehouses.some((w: any) => w.vendorId === vendorB.vendorId),
      'City + State filter must return Mysuru warehouse in Karnataka'
    );

    // View Details API check
    const detailRes = await apiJson(
      baseUrl,
      `/company-admin/warehouses/${encodeURIComponent(whsA[1].id)}`,
      { token: adminToken }
    );
    assert(detailRes.ok, 'Warehouse detail fetch failed');
    assert(
      detailRes.data.data.vendorDetails?.id === vendorA.vendorId &&
        detailRes.data.data.pickupLocation?.pincode === '560038' &&
        String(detailRes.data.data.ownershipNotice || '').includes('BUILDORA 60 does not own'),
      'Detail endpoint must include vendor details, pickup location, and vendor ownership notice'
    );

    // Block Company Admin from creating non-vendor warehouse or reassigning ownership
    const adminCreateAttempt = await apiJson(baseUrl, '/company-admin/warehouses', {
      method: 'POST',
      token: adminToken,
      body: { name: 'Fake Buildora Hub', pincode: '560001', city: 'Bengaluru', state: 'Karnataka' },
    });
    assert(adminCreateAttempt.status === 400, 'Creating non-vendor BUILDORA warehouse must be rejected');

    const adminReassignAttempt = await apiJson(
      baseUrl,
      `/company-admin/warehouses/${encodeURIComponent(whsA[0].id)}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { vendorId: vendorB.vendorId },
      }
    );
    assert(adminReassignAttempt.status === 400, 'Reassigning vendor warehouse ownership must be blocked');

    // 5. Vendor Isolation & Profile Business Address Sync
    const crossVendorEdit = await apiJson(
      baseUrl,
      `/vendor/warehouses/${encodeURIComponent(whsB[0].id)}`,
      {
        method: 'PUT',
        token: vendorA.token,
        body: { name: 'Hijacked Warehouse' },
      }
    );
    assert(crossVendorEdit.status === 403, 'Vendor A must receive 403 editing Vendor B warehouse');

    const vendorAMine = await apiJson(baseUrl, '/vendor/warehouses', { token: vendorA.token });
    assert(
      vendorAMine.ok &&
        vendorAMine.data.data.length === 2 &&
        vendorAMine.data.data.every((w: any) => w.vendorId === vendorA.vendorId),
      'Vendor GET /vendor/warehouses must strictly return only own warehouses'
    );

    // Approve Vendor A so order flow can run
    const approveRes = await apiJson(
      baseUrl,
      `/company-admin/vendors/${encodeURIComponent(vendorA.vendorId)}/approve`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { notes: 'Approved for warehouse pickup E2E verification' },
      }
    );
    assert(approveRes.ok, `Approve Vendor A failed: ${JSON.stringify(approveRes.data)}`);

    // Update Vendor A registered business address -> active warehouses must sync address
    const profileUpd = await apiJson(baseUrl, '/vendor/profile', {
      method: 'PUT',
      token: vendorA.token,
      body: {
        businessInfo: {
          address: {
            building: '99 HAL Old Airport Road',
            city: 'Bengaluru',
            state: 'Karnataka',
            pincode: '560017',
          },
        },
      },
    });
    assert(profileUpd.ok, `Profile address update failed: ${JSON.stringify(profileUpd.data)}`);
    const updatedWhRes = await apiJson(baseUrl, '/vendor/warehouses', { token: vendorA.token });
    const latestWhsA = updatedWhRes.data?.data || [];
    assert(
      latestWhsA.length === 2 &&
        latestWhsA.every((w: any) => w.pincode === '560017' && String(w.address).includes('99 HAL')),
      `Updating vendor registered business address must sync active registeredBusinessAddress warehouses (got ${JSON.stringify(latestWhsA)})`
    );

    // 6. Order & Delivery Partner Pickup Integration + Deactivation Check
    const prodId = `prod-wh-test-${ts}`;
    createdProductIds.push(prodId);
    const prodRecord: any = {
      id: prodId,
      vendorId: vendorA.vendorId,
      tenantId: 'tenant-buildora-blr',
      name: 'OPC 53 Cement Bag',
      sku: `CEM-${ts}`,
      sellingPrice: 410,
      mrp: 450,
      stockCount: 50,
      status: 'APPROVED',
      approvalStatus: 'APPROVED',
      isActive: true,
      unit: 'Bag',
      packSize: '50 kg',
    };
    vendorProducts.push(prodRecord);
    dbStore.products.push(prodRecord);

    const ordNo = `BLD-WH-${ts}`;
    const voId = `vo-wh-${ts}`;
    createdOrderIds.push(voId);
    createdOrderNumbers.push(ordNo);

    const masterOrder: any = {
      id: `ord-wh-${ts}`,
      orderNumber: ordNo,
      customerId: 'cust-wh-test',
      customerName: 'Site Engineer Test',
      status: 'CONFIRMED',
      tenantId: 'tenant-buildora-blr',
      deliveryAddress: {
        building: 'Site 12 Whitefield',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560066',
      },
      items: [{ productId: prodId, sku: prodRecord.sku, name: prodRecord.name, quantity: 2, price: 410, vendorId: vendorA.vendorId }],
      totalAmount: 820,
      createdAt: new Date().toISOString(),
    };
    dbStore.orders.push(masterOrder);

    const vo: any = {
      id: voId,
      orderNumber: ordNo,
      vendorId: vendorA.vendorId,
      vendorName: vendorA.vendor.storeName,
      tenantId: 'tenant-buildora-blr',
      customerId: 'cust-wh-test',
      customerName: 'Site Engineer Test',
      status: 'ACCEPTED',
      items: [{ productId: prodId, sku: prodRecord.sku, name: prodRecord.name, quantity: 2, price: 410 }],
      subtotal: 820,
      total: 820,
      deliveryAddress: masterOrder.deliveryAddress,
      createdAt: new Date().toISOString(),
    };
    vendorOrders.push(vo);

    // Mark Ready for Dispatch selecting 2nd warehouse (Domlur Supply Point)
    const stage1 = await apiJson(
      baseUrl,
      `/vendor/orders/${encodeURIComponent(voId)}/ready-for-dispatch`,
      {
        method: 'POST',
        token: vendorA.token,
        body: { warehouseId: whsA[1].id },
      }
    );
    assert(stage1.ok, `Stage ready for dispatch failed: ${JSON.stringify(stage1.data)}`);
    const shp1 = stage1.data.data?.shipment;
    if (shp1?.id) createdShipmentIds.push(shp1.id);
    assert(
      shp1 &&
        shp1.pickupWarehouseId === whsA[1].id &&
        shp1.pickupWarehouseName === whsA[1].name &&
        String(shp1.pickupAddress).includes('99 HAL'),
      'Shipment pickup must record selected vendor warehouse name and current address snapshot'
    );

    const deliveryOverview = await apiJson(baseUrl, '/company-admin/delivery/overview', {
      token: adminToken,
    });
    assert(deliveryOverview.ok, 'Delivery overview fetch failed');
    const overviewOrd = (deliveryOverview.data.data?.readyForDispatchOrders || []).find(
      (o: any) => o.orderNumber === ordNo
    );
    assert(
      overviewOrd && overviewOrd.pickupWarehouseName === whsA[1].name,
      'Admin delivery dispatch queue must display vendor pickup warehouse name'
    );

    // Admin deactivates Domlur Supply Point (whsA[1])
    const deactRes = await apiJson(
      baseUrl,
      `/company-admin/warehouses/${encodeURIComponent(whsA[1].id)}/status`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { isActive: false },
      }
    );
    assert(deactRes.ok, 'Deactivate warehouse failed');

    // Historical shipment must retain its original pickupWarehouseName & pickupAddress!
    const storedShp1 = dbStore.shipments.find((s: any) => s.id === shp1.id) as any;
    assert(
      storedShp1?.pickupWarehouseName === whsA[1].name &&
        String(storedShp1?.pickupAddress).includes('99 HAL'),
      'Deactivating a warehouse must preserve historical shipment pickup snapshot'
    );

    // Admin delivery assignment for an order pointing to a deactivated warehouse must be rejected
    const blockedAssign = await apiJson(baseUrl, '/company-admin/delivery/assign', {
      method: 'POST',
      token: adminToken,
      body: {
        orderId: ordNo,
        partnerId: companyAdminDataService.deliveryPartners.keys().next().value,
        vehicleNumber: 'KA-01-TEST-1234',
        vehicleType: 'Tata Ace',
        driverName: 'Test Driver',
        driverPhone: '9845011223',
      },
    });
    assert(
      blockedAssign.status === 400,
      'Assigning delivery for a deactivated pickup warehouse must be rejected with 400'
    );

    // Create a second order selecting the ACTIVE warehouse (whsA[0]) -> dispatch assignment must succeed!
    const ordNo2 = `BLD-WH2-${ts}`;
    const voId2 = `vo-wh2-${ts}`;
    createdOrderIds.push(voId2);
    createdOrderNumbers.push(ordNo2);
    dbStore.orders.push({ ...masterOrder, id: `ord-wh2-${ts}`, orderNumber: ordNo2, status: 'CONFIRMED' });
    vendorOrders.push({
      ...vo,
      id: voId2,
      orderNumber: ordNo2,
      status: 'ACCEPTED',
      pickupWarehouseId: undefined,
      pickupWarehouseName: undefined,
      pickupAddressSnapshot: undefined,
      shipmentId: undefined,
      statusHistory: [],
    });

    // Attempting to stage order 2 against deactivated warehouse must be rejected
    const blockedStage = await apiJson(
      baseUrl,
      `/vendor/orders/${encodeURIComponent(voId2)}/ready-for-dispatch`,
      {
        method: 'POST',
        token: vendorA.token,
        body: { warehouseId: whsA[1].id },
      }
    );
    assert(blockedStage.status === 400, 'Selecting an inactive warehouse for new pickup must fail');

    // Stage order 2 with active primary warehouse (whsA[0]) and assign delivery
    const stage2 = await apiJson(
      baseUrl,
      `/vendor/orders/${encodeURIComponent(voId2)}/ready-for-dispatch`,
      {
        method: 'POST',
        token: vendorA.token,
        body: { warehouseId: whsA[0].id },
      }
    );
    assert(stage2.ok, `Stage order 2 with active warehouse failed: ${JSON.stringify(stage2.data)}`);
    if (stage2.data.data?.shipment?.id) createdShipmentIds.push(stage2.data.data.shipment.id);

    const assign2 = await apiJson(baseUrl, '/company-admin/delivery/assign', {
      method: 'POST',
      token: adminToken,
      body: {
        orderId: ordNo2,
        partnerId: companyAdminDataService.deliveryPartners.keys().next().value,
        vehicleNumber: 'KA-01-TEST-5678',
        vehicleType: 'Tata Ace',
        driverName: 'Active Driver',
        driverPhone: '9845099112',
      },
    });
    assert(assign2.ok, `Assign delivery for active warehouse failed: ${JSON.stringify(assign2.data)}`);
    assert(
      assign2.data.data?.pickupWarehouseId === whsA[0].id &&
        assign2.data.data?.dispatchHub === whsA[0].name,
      'Assigned delivery must propagate exact active vendor pickup warehouse details'
    );

    console.log('✅ ALL VENDOR WAREHOUSE DIRECTORY E2E CHECKS PASSED');
  } finally {
    // Cleanup synthetic test records from Mongo & in-memory stores
    try {
      for (const vid of createdVendorIds) {
        vendorRecords.delete(vid);
        await VendorMongoModel.deleteOne({ id: vid }).catch(() => {});
      }
      for (const wid of createdWhIds) {
        const idx = vendorWarehouses.findIndex((w) => w.id === wid);
        if (idx >= 0) vendorWarehouses.splice(idx, 1);
        await platformPersistenceService.remove(PlatformWarehouseModel, wid).catch(() => {});
      }
      for (const pid of createdProductIds) {
        const pIdx = vendorProducts.findIndex((p) => p.id === pid);
        if (pIdx >= 0) vendorProducts.splice(pIdx, 1);
        const dbPIdx = dbStore.products.findIndex((p) => p.id === pid);
        if (dbPIdx >= 0) dbStore.products.splice(dbPIdx, 1);
        await platformPersistenceService.remove(PlatformProductModel, pid).catch(() => {});
      }
      for (const oid of createdOrderIds) {
        const voIdx = vendorOrders.findIndex((o) => o.id === oid);
        if (voIdx >= 0) vendorOrders.splice(voIdx, 1);
        await platformPersistenceService.remove(PlatformOrderModel, oid).catch(() => {});
      }
      for (const ordNo of createdOrderNumbers) {
        companyAdminDataService.dispatchAssignments.delete(ordNo);
        const oIdx = dbStore.orders.findIndex((o) => o.orderNumber === ordNo);
        if (oIdx >= 0) dbStore.orders.splice(oIdx, 1);
      }
      for (const sid of createdShipmentIds) {
        const sIdx = dbStore.shipments.findIndex((s) => s.id === sid);
        if (sIdx >= 0) dbStore.shipments.splice(sIdx, 1);
        await platformPersistenceService.remove(PlatformShipmentModel, sid).catch(() => {});
      }
    } catch {
      // ignore cleanup failures
    }
    if (app) {
      await app.close().catch(() => {});
    }
  }
}

run()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('❌ E2E failed:', err);
    process.exit(1);
  });
