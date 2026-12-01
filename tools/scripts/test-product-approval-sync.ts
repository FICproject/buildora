import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { dbStore } from '../../services/backend/api/src/database/store';
import {
  PlatformNotificationModel,
  PlatformProductModel,
  PlatformStockMovementModel,
} from '../../services/backend/api/src/database/platform-persistence.service';
import { VendorMongoModel } from '../../services/backend/api/src/modules/vendors/services/vendor-persistence.service';
import {
  DEFAULT_TENANT_ID,
  vendorNotifications,
  vendorProducts,
  vendorRecords,
  vendorStockMovements,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Product Approval Sync E2E Assertion failed: ${msg}`);
  }
}

async function apiReq(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string; headers?: Record<string, string> } = {}
) {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    'X-Tenant-ID': DEFAULT_TENANT_ID,
    ...(options.headers || {}),
  };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
  });
  const json: any = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data: json };
}

const delay = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function main() {
  const app = await NestFactory.create(AppModule, { logger: false });
  const port = 3098;
  await app.listen(port);
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const createdVendorIds: string[] = [];
  const createdProductIds: string[] = [];
  const ts = Date.now();
  let toggledChildCategoryId: string | null = null;
  let originalChildCategoryActive: boolean | undefined;

  try {
    // 1. Provision two isolated approved Vendors (Vendor A & Vendor B) + Admin token
    const createAndApproveVendor = async (suffix: string, gst: string) => {
      const s1 = await apiReq(baseUrl, '/vendor/registration/step1', {
        method: 'POST',
        body: {
          ownerName: `Owner ${suffix}`,
          email: `pa-${suffix}-${ts}@buildora-test.in`,
          phone: suffix === 'A' ? '9882200001' : '9882200002',
          password: 'Password@2026',
          confirmPassword: 'Password@2026',
        },
      });
      assert(s1.ok && s1.data?.vendorId && s1.data?.token, `Vendor ${suffix} registration failed`);
      const rec = vendorRecords.get(s1.data.vendorId)!;
      rec.status = 'APPROVED';
      rec.storeName = `ApprovalTestVendor ${suffix}`;
      rec.businessInfo = {
        ...rec.businessInfo,
        businessName: `ApprovalTestVendor ${suffix} Pvt Ltd`,
        gstin: gst,
        address: {
          building: `Plot ${suffix}`,
          street: 'Industrial Estate',
          area: 'Peenya',
          city: 'Bengaluru',
          state: 'Karnataka',
          pincode: '560058',
          country: 'India',
        },
      };
      createdVendorIds.push(rec.id);
      return { id: rec.id, storeName: rec.storeName, token: s1.data.token as string };
    };

    const vendorA = await createAndApproveVendor('A', '29AABCA1111F1Z1');
    const vendorB = await createAndApproveVendor('B', '29AABCB2222F1Z2');

    // Sync Vendor A & B to Admin vendor map and log in Admin
    const adminLogin = await apiReq(baseUrl, '/company-admin/auth/login', {
      method: 'POST',
      body: { email: 'admin@buildora.in', password: 'Admin@123' },
    });
    const adminToken = (adminLogin.data?.data?.accessToken || adminLogin.data?.accessToken) as string;
    assert(
      adminLogin.ok && adminToken,
      `Admin login failed (${adminLogin.status}): ${JSON.stringify(adminLogin.data)}`
    );

    // Fetch active taxonomy
    const taxRes = await apiReq(baseUrl, '/company-admin/catalog/categories', { token: adminToken });
    assert(taxRes.ok, 'Failed to fetch admin catalog taxonomy');
    const activeMain = (taxRes.data?.data?.mainCategories || []).find((m: any) => m.isActive !== false);
    const activeChild = (taxRes.data?.data?.childCategories || []).find(
      (c: any) => c.isActive !== false && (!activeMain || c.mainCategoryId === activeMain.id)
    );
    assert(activeMain && activeChild, 'Expected active main + child category');

    // Baseline Overview pending count
    const baseOverview = await apiReq(baseUrl, '/company-admin/dashboard', { token: adminToken });
    assert(baseOverview.ok, `Failed to fetch baseline overview (${baseOverview.status})`);
    const initialPendingCount = Number(baseOverview.data?.data?.kpis?.pendingProductApprovals || 0);

    const buildPayload = (label: string, sku: string) => ({
      name: `E2E Sync Test ${label} ${ts}`,
      sku,
      brand: 'Buildora Test Brand',
      mainCategoryId: activeMain.id,
      childCategoryId: activeChild.id,
      price: 450,
      mrp: 520,
      gstRate: 18,
      stockCount: 80,
      unit: 'Piece',
      description:
        'High-durability construction testing product submitted through the E2E verification suite with complete technical specifications and verified grading.',
      shortDescription: 'E2E product approval test item',
      highlights: [
        'Tested industrial durability standard',
        'Verified GST B2B compliance invoice',
        'Ready for fast site dispatch',
      ],
      images: [
        'https://images.unsplash.com/photo-1581092160562-40aa08e78837?auto=format&fit=crop&w=600&q=80',
        'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',
        'https://images.unsplash.com/photo-1541888946425-d0fbb1861593?auto=format&fit=crop&w=600&q=80',
      ],
      returnExchangePolicy: {
        policyType: 'RETURN_AND_EXCHANGE',
        returnWindowDays: 7,
        exchangeWindowDays: 7,
        returnEligibilityConditions: 'Unused original packaging within 7 days of delivery.',
        exchangeEligibilityConditions: 'Manufacturing defect or damage reported within 7 days.',
        acceptedReasons: ['DAMAGED_ON_DELIVERY', 'MANUFACTURING_DEFECT'],
        productConditionRequirements: 'Original unopened factory seal or unused state.',
        packagingRequirements: 'Original box and barcode intact.',
      },
      // Security test: attempt to spoof vendorId (must be ignored by backend)
      vendorId: 'vnd-spoofed-9999',
    });

    // -------------------------------------------------------------------------
    // TEST 1 & 2 & 3: Sequential submissions A (Vendor A) -> B (Vendor B) -> C (Vendor A)
    // -------------------------------------------------------------------------
    const skuA = `SKU-E2E-A-${ts}`;
    const skuB = `SKU-E2E-B-${ts}`;
    const skuC = `SKU-E2E-C-${ts}`;

    const idemKeyA = `idem-a-${ts}`;
    const resA = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorA.token,
      headers: { 'Idempotency-Key': idemKeyA },
      body: { ...buildPayload('Alpha', skuA), idempotencyKey: idemKeyA },
    });
    assert(resA.ok && resA.data?.data?.id, `Product A creation failed: ${JSON.stringify(resA.data)}`);
    const prodA = resA.data.data;
    createdProductIds.push(prodA.id);
    assert(prodA.approvalStatus === 'PENDING_APPROVAL', 'Prod A must be PENDING_APPROVAL');
    assert(prodA.isActive === false, 'Prod A must have isActive=false');
    assert(Boolean(prodA.submittedAt), 'Prod A must have submittedAt');
    assert(prodA.vendorId === vendorA.id, 'Backend must bind product to authenticated vendorA.id');

    // Retry with same idempotency key -> must NOT create duplicate
    const retryA = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorA.token,
      headers: { 'Idempotency-Key': idemKeyA },
      body: { ...buildPayload('Alpha', skuA), idempotencyKey: idemKeyA },
    });
    assert(retryA.ok && retryA.data?.data?.id === prodA.id && retryA.data?.idempotent === true, 'Idempotent retry should return existing product A without duplicate');

    // Duplicate SKU without matching idempotency key -> 409 Conflict
    const dupSkuRes = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorA.token,
      body: buildPayload('Alpha Dup', skuA),
    });
    assert(dupSkuRes.status === 409, `Expected 409 Conflict for duplicate SKU, got ${dupSkuRes.status}`);

    await delay(30);
    // Submit Prod B from Vendor B (multi-vendor verification!)
    const resB = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorB.token,
      body: buildPayload('Beta', skuB),
    });
    assert(resB.ok && resB.data?.data?.id, 'Product B (Vendor B) creation failed');
    const prodB = resB.data.data;
    createdProductIds.push(prodB.id);
    assert(prodB.vendorId === vendorB.id, 'Prod B must belong to Vendor B');

    await delay(30);
    const resC = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorA.token,
      body: buildPayload('Charlie', skuC),
    });
    assert(resC.ok && resC.data?.data?.id, 'Product C creation failed');
    const prodC = resC.data.data;
    createdProductIds.push(prodC.id);

    // Must NOT appear on Customer Website before approval
    const custSearchBefore = await apiReq(baseUrl, `/products?search=${encodeURIComponent(skuC)}`);
    const custItemsBefore = custSearchBefore.data?.data?.items || custSearchBefore.data?.data || [];
    assert(!custItemsBefore.some((p: any) => p.sku === skuC), 'Pending product C must NOT appear on customer website');

    // -------------------------------------------------------------------------
    // TEST 2 & 3: Dedicated Admin Approvals Endpoint — Multi-Vendor + Newest First BEFORE Pagination
    // -------------------------------------------------------------------------
    const page1Res = await apiReq(
      baseUrl,
      '/company-admin/products/approvals?status=PENDING_APPROVAL&page=1&limit=2',
      { token: adminToken }
    );
    assert(page1Res.ok, 'GET /company-admin/products/approvals page 1 failed');
    const page1Items = page1Res.data?.data?.items || [];
    assert(page1Items.length === 2, `Expected 2 items on page 1, got ${page1Items.length}`);
    assert(
      page1Items[0].id === prodC.id && page1Items[1].id === prodB.id,
      `Expected [C (Vendor A), B (Vendor B)] on page 1 newest-first, got [${page1Items.map((x: any) => x.sku).join(', ')}]`
    );

    const page2Res = await apiReq(
      baseUrl,
      '/company-admin/products/approvals?status=PENDING_APPROVAL&page=2&limit=2',
      { token: adminToken }
    );
    assert(page2Res.ok, 'GET /company-admin/products/approvals page 2 failed');
    const page2Items = page2Res.data?.data?.items || [];
    assert(page2Items.some((x: any) => x.id === prodA.id), 'Expected Product A on page 2');

    // Admin Overview live counts & /product-approvals action route
    const afterSubOverview = await apiReq(baseUrl, '/company-admin/dashboard', { token: adminToken });
    const afterSubPendingCount = Number(afterSubOverview.data?.data?.kpis?.pendingProductApprovals || 0);
    assert(
      afterSubPendingCount === initialPendingCount + 3,
      `Expected overview pendingProductApprovals ${initialPendingCount + 3}, got ${afterSubPendingCount}`
    );
    const prodPendingAction = (afterSubOverview.data?.data?.pendingActions || []).find(
      (a: any) => a.id === 'product-approvals'
    );
    assert(prodPendingAction?.route === '/product-approvals', `Expected overview action route /product-approvals, got ${prodPendingAction?.route}`);
    assert(
      String(prodPendingAction?.reference || '').includes(prodC.name),
      `Expected overview pending action reference to include newest submission (${prodC.name}), got "${prodPendingAction?.reference}"`
    );

    // Search + Category filter
    const searchRes = await apiReq(
      baseUrl,
      `/company-admin/products/approvals?status=PENDING_APPROVAL&search=${encodeURIComponent(skuB)}&mainCategoryId=${encodeURIComponent(activeMain.id)}`,
      { token: adminToken }
    );
    assert(searchRes.data?.data?.items?.length === 1 && searchRes.data.data.items[0].id === prodB.id, 'Search + category filter should match only Prod B');

    // -------------------------------------------------------------------------
    // TEST 7: Security & Cross-Vendor Authorization Checks
    // -------------------------------------------------------------------------
    const vendorApproveAttempt = await apiReq(
      baseUrl,
      `/company-admin/products/${prodC.id}/approve`,
      { method: 'PATCH', token: vendorA.token }
    );
    assert(
      vendorApproveAttempt.status === 401 || vendorApproveAttempt.status === 403,
      `Vendor must NOT be permitted to approve products (got HTTP ${vendorApproveAttempt.status})`
    );

    const crossVendorEdit = await apiReq(
      baseUrl,
      `/vendor/products/${prodB.id}`,
      { method: 'PUT', token: vendorA.token, body: { name: 'Hijacked' } }
    );
    assert(
      crossVendorEdit.status === 403 || crossVendorEdit.status === 404,
      `Vendor A must NOT edit Vendor B's product (got HTTP ${crossVendorEdit.status})`
    );

    // -------------------------------------------------------------------------
    // TEST 4: Admin Approval Flow -> Customer Visibility & Vendor Status Sync
    // -------------------------------------------------------------------------
    const approveCRes = await apiReq(baseUrl, `/company-admin/products/${prodC.id}/approve`, {
      method: 'PATCH',
      token: adminToken,
      body: { notes: 'Verified specifications and images' },
    });
    assert(approveCRes.ok, 'Admin approve C failed');
    assert(approveCRes.data?.data?.approvalStatus === 'APPROVED', 'Prod C approvalStatus must be APPROVED');
    assert(approveCRes.data?.data?.isActive === true, 'Prod C isActive must be true');
    assert(Boolean(approveCRes.data?.data?.approvedById), 'Prod C must record approvedById');

    // Customer catalog MUST return Prod C
    const custSearchAfter = await apiReq(baseUrl, `/products?search=${encodeURIComponent(skuC)}`);
    const custItemsAfter = custSearchAfter.data?.data?.items || custSearchAfter.data?.data || [];
    assert(custItemsAfter.some((p: any) => p.sku === skuC), 'Approved product C MUST be visible on customer website');

    // Vendor portal MUST reflect ACTIVE status
    const vendorProdsAfterApprove = await apiReq(baseUrl, '/vendor/products', { token: vendorA.token });
    const vendorViewC = (vendorProdsAfterApprove.data?.data || []).find((p: any) => p.id === prodC.id);
    assert(vendorViewC?.status === 'ACTIVE' && vendorViewC?.approvalStatus === 'APPROVED', 'Vendor Portal must show Prod C as ACTIVE / APPROVED');

    // -------------------------------------------------------------------------
    // TEST 5: Rejection (Reason Mandatory) + Customer Hidden + Vendor Reason Sync + Resubmission
    // -------------------------------------------------------------------------
    const rejectWithoutReason = await apiReq(baseUrl, `/company-admin/products/${prodB.id}/reject`, {
      method: 'PATCH',
      token: adminToken,
      body: { reason: '   ' },
    });
    assert(rejectWithoutReason.status === 400, `Reject without reason must return 400, got ${rejectWithoutReason.status}`);

    const rejectReason = 'Product image unclear & GST rate needs verification';
    const rejectBRes = await apiReq(baseUrl, `/company-admin/products/${prodB.id}/reject`, {
      method: 'PATCH',
      token: adminToken,
      body: { reason: rejectReason },
    });
    assert(rejectBRes.ok, 'Admin reject B failed');
    assert(rejectBRes.data?.data?.approvalStatus === 'REJECTED', 'Prod B must be REJECTED');
    assert(rejectBRes.data?.data?.isActive === false, 'Prod B isActive must be false');
    assert(rejectBRes.data?.data?.rejectionReason === rejectReason, 'Prod B must store rejectionReason');

    const vendorBProdsAfterReject = await apiReq(baseUrl, '/vendor/products', { token: vendorB.token });
    const vendorViewB = (vendorBProdsAfterReject.data?.data || []).find((p: any) => p.id === prodB.id);
    assert(
      vendorViewB?.status === 'REJECTED' && vendorViewB?.rejectionReason === rejectReason,
      'Vendor B Portal must display REJECTED status and exact rejectionReason'
    );

    // Resubmit Prod B by Vendor B -> should move to TOP of Pending Review & preserve rejectionHistory
    await delay(30);
    const resubmitBRes = await apiReq(baseUrl, `/vendor/products/${prodB.id}`, {
      method: 'PUT',
      token: vendorB.token,
      body: {
        name: `E2E Sync Test Beta Revised ${ts}`,
        price: 440,
        mrp: 520,
        submitForApproval: true,
      },
    });
    assert(resubmitBRes.ok, 'Resubmitting Prod B failed');
    assert(resubmitBRes.data?.data?.approvalStatus === 'PENDING_APPROVAL', 'Resubmitted B must return to PENDING_APPROVAL');
    assert(
      Array.isArray(resubmitBRes.data?.data?.rejectionHistory) &&
        resubmitBRes.data.data.rejectionHistory.some((h: any) => h.reason === rejectReason),
      'Resubmitted B must preserve previous rejectionReason in rejectionHistory'
    );

    const pendingAfterResubmit = await apiReq(
      baseUrl,
      '/company-admin/products/approvals?status=PENDING_APPROVAL&page=1&limit=5',
      { token: adminToken }
    );
    const pendingListAfterResubmit = pendingAfterResubmit.data?.data?.items || [];
    const idxB = pendingListAfterResubmit.findIndex((p: any) => p.id === prodB.id);
    const idxA = pendingListAfterResubmit.findIndex((p: any) => p.id === prodA.id);
    assert(idxB === 0, `Resubmitted Prod B should now be index 0 (newest), got index ${idxB}`);
    assert(idxA > idxB, 'Older Prod A must appear below resubmitted Prod B');

    // Verify Products & Inventory matches Product Approvals count & details consistently
    const invPendingRes = await apiReq(
      baseUrl,
      '/company-admin/products?status=PENDING_APPROVAL&sortBy=submittedAt&sortDir=desc&includeMeta=1&limit=15',
      { token: adminToken }
    );
    assert(invPendingRes.ok, 'Products & Inventory pending query failed');
    assert(
      invPendingRes.data?.data?.meta?.total === pendingAfterResubmit.data?.data?.meta?.total,
      'Products & Inventory and Product Approvals pending counts must match exactly'
    );

    // -------------------------------------------------------------------------
    // TEST 6: Category Inactive Rule (Approved product hidden when child category inactive)
    // -------------------------------------------------------------------------
    originalChildCategoryActive = activeChild.isActive;
    toggledChildCategoryId = activeChild.id;
    const toggleOffRes = await apiReq(
      baseUrl,
      `/company-admin/catalog/child-categories/${activeChild.id}`,
      { method: 'PATCH', token: adminToken, body: { isActive: false } }
    );
    if (toggleOffRes.ok) {
      const custSearchInactiveCat = await apiReq(baseUrl, `/products?search=${encodeURIComponent(skuC)}`);
      const custItemsInactiveCat =
        custSearchInactiveCat.data?.data?.items || custSearchInactiveCat.data?.data || [];
      assert(
        !custItemsInactiveCat.some((p: any) => p.sku === skuC),
        'Approved product C must NOT appear on customer website when its child category is INACTIVE'
      );
      await apiReq(baseUrl, `/company-admin/catalog/child-categories/${activeChild.id}`, {
        method: 'PATCH',
        token: adminToken,
        body: { isActive: originalChildCategoryActive !== false },
      });
      toggledChildCategoryId = null;
    }

    // Re-suppress Admin audit side-effects aren't needed, check customer visibility restored
    const custSearchRestored = await apiReq(baseUrl, `/products?search=${encodeURIComponent(skuC)}`);
    const custItemsRestored = custSearchRestored.data?.data?.items || custSearchRestored.data?.data || [];
    assert(
      custItemsRestored.some((p: any) => p.sku === skuC),
      'Approved product C must become visible again once child category is active'
    );

    void companyAdminDataService;
    console.log('ALL PRODUCT APPROVAL SYNCHRONIZATION E2E TESTS PASSED!');
  } finally {
    if (toggledChildCategoryId) {
      const adminLogin2 = await apiReq(baseUrl, '/company-admin/auth/login', {
        method: 'POST',
        body: { email: 'admin@buildora.in', password: 'Admin@123' },
      }).catch(() => null);
      const adminToken2 = adminLogin2?.data?.data?.accessToken || adminLogin2?.data?.accessToken;
      if (adminToken2) {
        await apiReq(
          baseUrl,
          `/company-admin/catalog/child-categories/${toggledChildCategoryId}`,
          {
            method: 'PATCH',
            token: adminToken2,
            body: { isActive: originalChildCategoryActive !== false },
          }
        ).catch(() => {});
      }
    }
    for (const pid of createdProductIds) {
      for (let i = vendorProducts.length - 1; i >= 0; i--) {
        if (vendorProducts[i].id === pid) vendorProducts.splice(i, 1);
      }
      for (let i = dbStore.products.length - 1; i >= 0; i--) {
        if (dbStore.products[i].id === pid) dbStore.products.splice(i, 1);
      }
      for (let i = vendorStockMovements.length - 1; i >= 0; i--) {
        if ((vendorStockMovements[i] as any).productId === pid) vendorStockMovements.splice(i, 1);
      }
      for (let i = vendorNotifications.length - 1; i >= 0; i--) {
        if ((vendorNotifications[i] as any).metadata?.productId === pid) vendorNotifications.splice(i, 1);
      }
      await PlatformProductModel.deleteOne({ id: pid }).catch(() => {});
      await PlatformStockMovementModel.deleteMany({ productId: pid }).catch(() => {});
      await PlatformNotificationModel.deleteMany({ 'metadata.productId': pid }).catch(() => {});
    }
    for (const vid of createdVendorIds) {
      vendorRecords.delete(vid);
      await VendorMongoModel.deleteOne({ id: vid }).catch(() => {});
    }
    await app.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
