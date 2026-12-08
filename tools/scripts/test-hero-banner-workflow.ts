import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import {
  DEFAULT_TENANT_ID,
  vendorRecords,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { vendorSecurityService } from '../../services/backend/api/src/modules/vendors/services/vendor-security.service';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';
import {
  companyAdminPersistenceService,
  CompanyContentModel,
} from '../../services/backend/api/src/modules/company-admin/services/company-admin-persistence.service';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Hero Banner E2E Assertion failed: ${msg}`);
  }
}

/** Builds a minimal valid PNG binary with custom width & height in its IHDR chunk. */
function makeMinimalPng(width: number, height: number): Buffer {
  const buf = Buffer.alloc(33, 0);
  // PNG signature
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]).copy(buf, 0);
  // IHDR length = 13
  buf.writeUInt32BE(13, 8);
  buf.write('IHDR', 12, 'ascii');
  buf.writeUInt32BE(width, 16);
  buf.writeUInt32BE(height, 20);
  buf[24] = 8; // bit depth
  buf[25] = 2; // color type RGB
  return buf;
}

async function apiReq(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string; headers?: Record<string, string> } = {}
) {
  const headers: Record<string, string> = {
    'X-Tenant-ID': DEFAULT_TENANT_ID,
    ...(options.headers || {}),
  };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  if (!(options.body instanceof FormData) && options.body !== undefined) {
    headers['Content-Type'] = 'application/json';
  }
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined
      ? { body: options.body instanceof FormData ? options.body : JSON.stringify(options.body) }
      : {}),
  });
  const text = await res.text();
  let json: any = {};
  try {
    json = JSON.parse(text);
  } catch {
    json = { raw: text };
  }
  return { status: res.status, json };
}

async function main() {
  const app = await NestFactory.create(AppModule, { logger: false });
  await app.listen(0);
  const address = app.getHttpServer().address();
  const baseUrl = `http://127.0.0.1:${address.port}/api/v1`;

  const createdIds: string[] = [];

  try {
    const adminUser = Array.from(companyAdminDataService.adminUsers.values()).find(
      (u) => u.tenantId === DEFAULT_TENANT_ID
    );
    assert(adminUser, 'Default tenant admin seed must exist');
    const adminToken = companyAdminSecurityService.generateTokens({
      id: adminUser.id,
      email: adminUser.email,
      name: adminUser.name,
      role: adminUser.role,
      tenantId: DEFAULT_TENANT_ID,
    }).accessToken;

    const primaryVendor =
      vendorRecords.get('vnd-apex-01') ||
      Array.from(vendorRecords.values()).find((v) => v.status === 'APPROVED' || (v.status as string) === 'ACTIVE');
    assert(primaryVendor, 'Primary approved vendor must exist');
    const otherVendor = Array.from(vendorRecords.values()).find(
      (v) => v.id !== primaryVendor.id && (v.status === 'APPROVED' || (v.status as string) === 'ACTIVE')
    );
    const otherVendorId = otherVendor?.id || 'vnd-test-other-banner';
    const otherVendorEmail = otherVendor?.email || 'other-banner@buildora.in';
    if (!otherVendor) {
      vendorRecords.set(otherVendorId, {
        ...primaryVendor,
        id: otherVendorId,
        email: otherVendorEmail,
        storeName: 'Other Test Vendor',
      });
    }

    const vendorToken = vendorSecurityService.generateTokens(
      primaryVendor.id,
      primaryVendor.email
    ).accessToken;
    const otherVendorToken = vendorSecurityService.generateTokens(
      otherVendorId,
      otherVendorEmail
    ).accessToken;

    // 1. Upload validation tests (bad aspect / small image vs valid DESKTOP 1280x800 & MOBILE 1080x600)
    const badSmallFd = new FormData();
    badSmallFd.append('image', new Blob([new Uint8Array(makeMinimalPng(300, 200))], { type: 'image/png' }), 'small.png');
    const badSmallRes = await apiReq(baseUrl, '/vendor/content/banners/upload-image?variant=DESKTOP', {
      method: 'POST',
      token: vendorToken,
      body: badSmallFd,
    });
    assert(badSmallRes.status === 400, `Expected 400 for undersized desktop image, got ${badSmallRes.status}`);

    const badSpoofFd = new FormData();
    badSpoofFd.append('image', new Blob(['not-an-image-script'], { type: 'image/png' }), 'evil.png');
    const badSpoofRes = await apiReq(baseUrl, '/vendor/content/banners/upload-image?variant=DESKTOP', {
      method: 'POST',
      token: vendorToken,
      body: badSpoofFd,
    });
    assert(badSpoofRes.status === 400, `Expected 400 for spoofed PNG magic bytes, got ${badSpoofRes.status}`);

    const desktopFd = new FormData();
    desktopFd.append('image', new Blob([new Uint8Array(makeMinimalPng(1280, 800))], { type: 'image/png' }), 'desktop.png');
    const desktopUpload = await apiReq(baseUrl, '/vendor/content/banners/upload-image?variant=DESKTOP', {
      method: 'POST',
      token: vendorToken,
      body: desktopFd,
    });
    assert(desktopUpload.status === 200 || desktopUpload.status === 201, `Expected desktop upload 201, got ${desktopUpload.status}: ${JSON.stringify(desktopUpload.json)}`);
    const desktopUrl = desktopUpload.json.data.url;
    assert(desktopUpload.json.data.width === 1280 && desktopUpload.json.data.height === 800, 'Desktop metadata dimensions mismatch');

    const mobileFd = new FormData();
    mobileFd.append('image', new Blob([new Uint8Array(makeMinimalPng(1080, 600))], { type: 'image/png' }), 'mobile.png');
    const mobileUpload = await apiReq(baseUrl, '/vendor/content/banners/upload-image?variant=MOBILE', {
      method: 'POST',
      token: vendorToken,
      body: mobileFd,
    });
    assert(mobileUpload.status === 200 || mobileUpload.status === 201, `Expected mobile upload 201, got ${mobileUpload.status}`);
    const mobileUrl = mobileUpload.json.data.url;
    assert(mobileUpload.json.data.width === 1080 && mobileUpload.json.data.height === 600, 'Mobile metadata dimensions mismatch');

    // Verify public image serving endpoint works
    const uploadedPath = new URL(desktopUrl).pathname.replace(/^\/api\/v1/, '');
    const imgFetch = await fetch(`${baseUrl}${uploadedPath}`);
    assert(imgFetch.status === 200, `Expected uploaded banner image URL to serve 200, got ${imgFetch.status}`);

    // 2. Security: invalid CTA rejected
    const badCtaRes = await apiReq(baseUrl, '/vendor/content/banners', {
      method: 'POST',
      token: vendorToken,
      body: {
        title: 'Phishing Banner Attempt',
        ctaUrl: 'https://evil.example/steal',
        desktopImageUrl: desktopUrl,
        mobileImageUrl: mobileUrl,
      },
    });
    assert(badCtaRes.status === 400, `Expected 400 for external vendor CTA URL, got ${badCtaRes.status}`);

    // 3. Vendor creates proposal trying to self-approve -> server MUST force PENDING & DRAFT
    const createRes = await apiReq(baseUrl, '/vendor/content/banners', {
      method: 'POST',
      token: vendorToken,
      body: {
        title: 'Apex Monsoon Cement Offer',
        subtitle: 'Flat 6% off on 50-bag UltraTech orders',
        badge: 'LIMITED OFFER',
        ctaLabel: 'Shop Cement',
        ctaUrl: '/categories/cement-concrete',
        desktopImageUrl: desktopUrl,
        mobileImageUrl: mobileUrl,
        approvalStatus: 'APPROVED',
        status: 'PUBLISHED',
      },
    });
    assert(createRes.status === 200 || createRes.status === 201, `Expected 201 on vendor banner create, got ${createRes.status}`);
    const bannerId = createRes.json.data.id;
    createdIds.push(bannerId);
    assert(createRes.json.data.approvalStatus === 'PENDING', 'Server must force PENDING on vendor submission');
    assert(createRes.json.data.status === 'DRAFT', 'Server must force DRAFT status on vendor submission');

    // 4. Confirm PENDING vendor banner is NEVER visible on Storefront or Store Config
    const storefrontPending = await apiReq(baseUrl, '/content/storefront');
    assert(
      !(storefrontPending.json.data.banners || []).some((b: any) => b.id === bannerId),
      'Pending vendor banner must NOT appear in /content/storefront'
    );
    const configPending = await apiReq(baseUrl, '/config/store');
    assert(
      !(configPending.json.data.content?.banners || []).some((b: any) => b.id === bannerId),
      'Pending vendor banner must NOT appear in /config/store'
    );

    // 5. Security: Vendor cannot approve own banner & Other Vendor cannot modify it
    const vendorSelfApprove = await apiReq(baseUrl, `/company-admin/content/${bannerId}/approve`, {
      method: 'POST',
      token: vendorToken,
      body: { publishNow: true },
    });
    assert(
      vendorSelfApprove.status === 401 || vendorSelfApprove.status === 403,
      `Vendor must NOT be able to call admin approve endpoint (got ${vendorSelfApprove.status})`
    );

    const otherVendorEdit = await apiReq(baseUrl, `/vendor/content/banners/${bannerId}`, {
      method: 'PATCH',
      token: otherVendorToken,
      body: { title: 'Hijacked Title' },
    });
    assert(otherVendorEdit.status === 403, `Expected 403 when another vendor edits banner, got ${otherVendorEdit.status}`);

    // 6. Admin requests changes (empty notes blocked -> valid notes accepted)
    const badReqChanges = await apiReq(baseUrl, `/company-admin/content/${bannerId}/request-changes`, {
      method: 'POST',
      token: adminToken,
      body: { notes: '   ' },
    });
    assert(badReqChanges.status === 400, 'Empty change request notes must return 400');

    const reqChanges = await apiReq(baseUrl, `/company-admin/content/${bannerId}/request-changes`, {
      method: 'POST',
      token: adminToken,
      body: { notes: 'Please mention 60-minute delivery in subtitle.' },
    });
    assert(reqChanges.status === 200 || reqChanges.status === 201, `Expected 201 on request-changes, got ${reqChanges.status}`);
    assert(reqChanges.json.data.approvalStatus === 'CHANGES_REQUESTED', 'Expected CHANGES_REQUESTED status');

    // Vendor resubmits
    const resubmitRes = await apiReq(baseUrl, `/vendor/content/banners/${bannerId}`, {
      method: 'PATCH',
      token: vendorToken,
      body: {
        subtitle: '60-minute delivery across Bengaluru on 50-bag UltraTech orders',
        submitForReview: true,
      },
    });
    assert(resubmitRes.status === 200, `Expected 200 on vendor resubmit, got ${resubmitRes.status}`);
    assert(resubmitRes.json.data.approvalStatus === 'PENDING', 'Resubmitted banner must transition back to PENDING');

    // 7. Admin approves and publishes
    const approveRes = await apiReq(baseUrl, `/company-admin/content/${bannerId}/approve`, {
      method: 'POST',
      token: adminToken,
      body: { publishNow: true, notes: 'Looks crisp on desktop & mobile!' },
    });
    assert(approveRes.status === 200 || approveRes.status === 201, `Expected 201 on approve, got ${approveRes.status}`);
    assert(approveRes.json.data.approvalStatus === 'APPROVED', 'Expected APPROVED');
    assert(approveRes.json.data.status === 'PUBLISHED', 'Expected PUBLISHED');
    assert(Array.isArray(approveRes.json.data.auditHistory) && approveRes.json.data.auditHistory.length >= 4, 'Expected full auditHistory entries');

    // 8. Verify live Customer Storefront + Config expose responsive Desktop & Mobile URLs
    const storefrontLive = await apiReq(baseUrl, '/content/storefront');
    const liveBanner = (storefrontLive.json.data.banners || []).find((b: any) => b.id === bannerId);
    assert(liveBanner, 'Approved + Published vendor banner MUST appear on /content/storefront');
    assert(liveBanner.desktopImageUrl === desktopUrl, 'Storefront banner must return desktopImageUrl');
    assert(liveBanner.mobileImageUrl === mobileUrl, 'Storefront banner must return mobileImageUrl');

    // 9. Vendor edits live banner -> MUST revert to PENDING/DRAFT and disappear from storefront
    const editLiveRes = await apiReq(baseUrl, `/vendor/content/banners/${bannerId}`, {
      method: 'PATCH',
      token: vendorToken,
      body: { title: 'Apex Monsoon Offer Updated 10% Off', submitForReview: true },
    });
    assert(editLiveRes.status === 200, 'Expected 200 on vendor edit of live banner');
    assert(editLiveRes.json.data.approvalStatus === 'PENDING', 'Editing live banner must reset approvalStatus to PENDING');
    assert(editLiveRes.json.data.status === 'DRAFT', 'Editing live banner must unpublish back to DRAFT');

    const storefrontAfterEdit = await apiReq(baseUrl, '/content/storefront');
    assert(
      !(storefrontAfterEdit.json.data.banners || []).some((b: any) => b.id === bannerId),
      'Edited live banner must immediately disappear from customer storefront until re-approved'
    );

    console.log('ALL HERO BANNER E2E WORKFLOW & SECURITY CHECKS PASSED!');
  } finally {
    for (const id of createdIds) {
      companyAdminDataService.contentItems.delete(id);
      await companyAdminPersistenceService.remove(CompanyContentModel, id);
    }
    await app.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
