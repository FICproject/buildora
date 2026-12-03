import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import * as fs from 'node:fs';
import * as path from 'node:path';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';

@Module({
  imports: [DeliveryPartnersModule],
})
class Phase13ProfileTestModule {}

async function reqJson(
  baseUrl: string,
  method: string,
  pathStr: string,
  body?: Record<string, unknown>,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${pathStr}`, {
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

async function run() {
  const app = await NestFactory.create(Phase13ProfileTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);

  const addr = app.getHttpServer().address() as { port: number };
  const baseUrl = `http://127.0.0.1:${addr.port}/api/v1`;
  const suffix = Date.now().toString().slice(-6);

  const approvedId = `dp-p13-app-${suffix}`;
  const draftId = `dp-p13-drf-${suffix}`;
  const suspendedId = `dp-p13-sus-${suffix}`;
  const uploadedFiles: string[] = [];

  let passed = 0;

  try {
    await deliveryPartnerPersistenceService.createPartner({
      id: approvedId,
      tenantId: 'tenant-blr-01',
      fullName: 'Ramesh Steel',
      phone: `96${suffix}11`,
      email: `ramesh.${suffix}@buildora.in`,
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
      lastLoginAt: new Date().toISOString(),
      personalInfo: {
        fullName: 'Ramesh Steel',
        dateOfBirth: '1993-04-12',
        gender: 'MALE',
        residentialAddress: '12 Whitefield Road, Hoodi',
        district: 'Bengaluru Urban',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560048',
      },
      identityInfo: {
        aadhaarNumberEncrypted: 'enc-a',
        aadhaarNumberMasked: 'XXXX XXXX 1122',
        panNumberEncrypted: 'enc-p',
        panNumberMasked: 'ABCDEXXXXF',
      },
      drivingLicence: {
        licenceNumberEncrypted: 'enc-dl',
        licenceNumberMasked: 'KA01XXXXXXXX234',
        holderName: 'Ramesh Steel',
        issueDate: '2016-01-10',
        expiryDate: '2036-01-09',
        category: 'LMV',
      },
      vehicleDetails: {
        vehicleType: 'TATA_ACE',
        vehicleLabel: 'Tata Ace / Mini Pickup',
        maxWeightKg: 750,
        registrationNumber: 'KA01AB4567',
        makeModel: 'Tata Ace Gold',
        ownershipType: 'OWNED',
      },
      bankDetails: {
        accountHolderName: 'Ramesh Steel',
        bankName: 'HDFC Bank',
        accountNumberEncrypted: 'enc-bank',
        accountNumberMasked: 'XXXX XXXX 7788',
        ifsc: 'HDFC0000123',
        accountType: 'SAVINGS',
      },
      kycDocuments: [],
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    await deliveryPartnerPersistenceService.createPartner({
      id: draftId,
      tenantId: 'tenant-blr-01',
      fullName: 'Mohan Draft',
      phone: `96${suffix}22`,
      email: `mohan.${suffix}@buildora.in`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560002',
      role: 'DELIVERY_PARTNER',
      status: 'KYC_PENDING',
      kycStatus: 'DRAFT',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: new Date().toISOString(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    await deliveryPartnerPersistenceService.createPartner({
      id: suspendedId,
      tenantId: 'tenant-blr-01',
      fullName: 'Suspended Rider',
      phone: `96${suffix}33`,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560003',
      role: 'DELIVERY_PARTNER',
      status: 'SUSPENDED',
      kycStatus: 'APPROVED',
      suspensionReason: 'Repeated dispatch policy breach',
      isPhoneVerified: true,
      termsAccepted: true,
      termsAcceptedAt: new Date().toISOString(),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });

    const appTok = signDeliveryPartnerAccessToken({
      partnerId: approvedId,
      phone: `96${suffix}11`,
      fullName: 'Ramesh Steel',
      tenantId: 'tenant-blr-01',
    });
    const draftTok = signDeliveryPartnerAccessToken({
      partnerId: draftId,
      phone: `96${suffix}22`,
      fullName: 'Mohan Draft',
      tenantId: 'tenant-blr-01',
    });
    const suspTok = signDeliveryPartnerAccessToken({
      partnerId: suspendedId,
      phone: `96${suffix}33`,
      fullName: 'Suspended Rider',
      tenantId: 'tenant-blr-01',
    });
    const customerTok = signCustomerToken({
      id: `cust-${suffix}`,
      phone: '9999999999',
      name: 'Cust',
    });

    // 1. Profile load returns masked bank/identity, vehicle capacity & capability flags
    const profileRes = await reqJson(baseUrl, 'GET', '/delivery-partner/profile', undefined, {
      Authorization: `Bearer ${appTok}`,
    });
    assert.equal(profileRes.status, 200);
    assert.equal(profileRes.data.data.partner.id, approvedId);
    assert.equal(profileRes.data.data.vehicleDetails.maxWeightKg, 750);
    assert.equal(profileRes.data.data.bankDetails.accountNumberMasked, 'XXXX XXXX 7788');
    assert.equal(profileRes.data.data.security.authMethod, 'MOBILE_OTP');
    assert.equal(profileRes.data.data.security.passwordAuthSupported, false);
    assert.equal(profileRes.data.data.security.deactivationSupported, false);
    assert.equal(profileRes.data.data.capabilities.canEditFullName, false);
    passed++;
    console.log('✓ 1. Unified profile load returns masked identity/bank, vehicle specs & honest security flags');

    // 2. Permitted fields update cleanly & reflect across GET /profile; draft allows name update
    const patchRes = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      {
        email: `ramesh.updated.${suffix}@buildora.in`,
        residentialAddress: '45 Outer Ring Road, Mahadevapura',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560037',
      },
      { Authorization: `Bearer ${appTok}` }
    );
    assert.equal(patchRes.status, 200);
    assert.equal(patchRes.data.data.personalInfo.pincode, '560037');
    assert.equal(patchRes.data.data.personalInfo.email, `ramesh.updated.${suffix}@buildora.in`);

    const draftPatch = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { fullName: 'Mohan Kumar Draft' },
      { Authorization: `Bearer ${draftTok}` }
    );
    assert.equal(draftPatch.status, 200);
    assert.equal(draftPatch.data.data.partner.fullName, 'Mohan Kumar Draft');
    passed++;
    console.log('✓ 2. Permitted personal fields update cleanly & sync top-level + personalInfo records');

    // 3. Verification-locked fields, post-approval name edits, duplicate emails & suspended edits blocked
    const lockedPhone = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { phone: '9888877777' },
      { Authorization: `Bearer ${appTok}` }
    );
    assert.equal(lockedPhone.status, 409);

    const lockedName = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { fullName: 'Tampered Name' },
      { Authorization: `Bearer ${appTok}` }
    );
    assert.equal(lockedName.status, 409);

    const dupEmail = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { email: `mohan.${suffix}@buildora.in` },
      { Authorization: `Bearer ${appTok}` }
    );
    assert.equal(dupEmail.status, 409);

    const suspEdit = await reqJson(
      baseUrl,
      'PATCH',
      '/delivery-partner/profile',
      { city: 'Mysuru' },
      { Authorization: `Bearer ${suspTok}` }
    );
    assert.equal(suspEdit.status, 403);
    passed++;
    console.log('✓ 3. Locked identity fields (409), duplicate email (409), and suspended edits (403) rejected');

    // 4. Profile photo upload validates magic bytes, serves authenticated owner & preserves draft removal policy
    const badPdf = new FormData();
    badPdf.append(
      'file',
      new Blob([Buffer.from('%PDF-1.4\n')], { type: 'application/pdf' }),
      'doc.pdf'
    );
    const pdfRes = await fetch(`${baseUrl}/delivery-partner/profile/photo`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${appTok}`, 'x-tenant-id': 'tenant-blr-01' },
      body: badPdf,
    });
    assert.equal(pdfRes.status, 400);

    // Valid PNG magic bytes
    const pngBytes = Buffer.from([
      0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
      0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
    ]);
    for (const [label, tok] of [
      ['approved', appTok],
      ['draft', draftTok],
    ] as const) {
      const fd = new FormData();
      fd.append('file', new Blob([pngBytes], { type: 'image/png' }), `${label}.png`);
      const up = await fetch(`${baseUrl}/delivery-partner/profile/photo`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${tok}`, 'x-tenant-id': 'tenant-blr-01' },
        body: fd,
      });
      assert.equal(up.status, 200);
      const body = (await up.json()) as any;
      const key = body?.data?.partner?.profilePhotoDocument?.downloadPath;
      assert.ok(key);
    }

    const photoFetch = await fetch(`${baseUrl}/delivery-partner/profile/photo/file`, {
      headers: { Authorization: `Bearer ${appTok}`, 'x-tenant-id': 'tenant-blr-01' },
    });
    assert.equal(photoFetch.status, 200);
    assert.equal(photoFetch.headers.get('content-type'), 'image/png');

    // Approved partner cannot delete mandatory profile photo (409), Draft can (200)
    const delApproved = await reqJson(
      baseUrl,
      'DELETE',
      '/delivery-partner/profile/photo',
      undefined,
      { Authorization: `Bearer ${appTok}` }
    );
    assert.equal(delApproved.status, 409);

    const delDraft = await reqJson(
      baseUrl,
      'DELETE',
      '/delivery-partner/profile/photo',
      undefined,
      { Authorization: `Bearer ${draftTok}` }
    );
    assert.equal(delDraft.status, 200);

    // Track uploaded file for cleanup
    const updatedApp = await deliveryPartnerPersistenceService.findById(approvedId);
    const appDocKey = (updatedApp?.kycDocuments || []).find(
      (d) => d.docType === 'PROFILE_PHOTO'
    )?.storageKey;
    if (appDocKey) uploadedFiles.push(appDocKey);

    passed++;
    console.log('✓ 4. Profile photo magic-byte check, authenticated download & draft-only deletion verified');

    // 5. Role & auth isolation rejects unauthenticated / customer tokens
    const unauth = await reqJson(baseUrl, 'GET', '/delivery-partner/profile');
    assert.equal(unauth.status, 401);

    const custAccess = await reqJson(baseUrl, 'GET', '/delivery-partner/profile', undefined, {
      Authorization: `Bearer ${customerTok}`,
    });
    assert.ok(custAccess.status === 401 || custAccess.status === 403);
    passed++;
    console.log('✓ 5. Unauthenticated & Customer role access strictly denied on partner profile');

    console.log(`\nALL PHASE 13 BACKEND PROFILE TESTS PASSED (${passed}/5)`);
  } finally {
    const dir = path.resolve(
      __dirname,
      '../../services/backend/api/uploads/delivery-partner-docs'
    );
    for (const k of uploadedFiles) {
      const f = path.join(dir, path.basename(k));
      if (fs.existsSync(f)) fs.unlinkSync(f);
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 13 backend test failed:', err);
  process.exit(1);
});
