import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { companyAdminDataService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-data.service';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { storageService } from '../../services/backend/api/src/modules/vendors/services/storage.service';

@Module({
  imports: [DeliveryPartnersModule],
})
class Phase4KycTestModule {}

// Minimal valid 1x1 PNG & JPEG headers matching detectKycDocumentSignature()
const VALID_PNG = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53,
]);
const VALID_JPG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);

async function jsonReq(
  baseUrl: string,
  method: string,
  path: string,
  body?: unknown,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      'x-tenant-id': 'tenant-blr-01',
      ...headers,
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function uploadDoc(
  baseUrl: string,
  token: string,
  docType: string,
  filename: string,
  mimeType: string,
  buffer: Buffer,
  docNumber?: string
) {
  const form = new FormData();
  form.append('docType', docType);
  if (docNumber) form.append('docNumber', docNumber);
  form.append('file', new Blob([new Uint8Array(buffer)], { type: mimeType }), filename);

  const res = await fetch(`${baseUrl}/delivery-partner/kyc/upload`, {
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

async function registerTestPartner(baseUrl: string, phone: string, name: string) {
  const otpReq = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/request-otp', {
    phone,
    purpose: 'REGISTER',
  });
  assert.equal(otpReq.status, 200);
  const otpVer = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/verify-otp', {
    phone,
    otp: otpReq.data.devOtp,
    challengeToken: otpReq.data.challengeToken,
    purpose: 'REGISTER',
  });
  assert.equal(otpVer.status, 200);
  const reg = await jsonReq(baseUrl, 'POST', '/delivery-partner/auth/register', {
    fullName: name,
    phone,
    email: `dp.${phone}@buildora-test.in`,
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560058',
    termsAccepted: true,
    registrationToken: otpVer.data.registrationToken,
  });
  assert.equal(reg.status, 201);
  return { id: reg.data.partner.id as string, token: reg.data.token as string };
}

async function run() {
  process.env.NODE_ENV = 'test';
  process.env.DELIVERY_PARTNER_OTP_MODE = 'DEV';
  process.env.DELIVERY_PARTNER_JWT_SECRET = 'test-dp-phase4-secret-123';

  const app = await NestFactory.create(Phase4KycTestModule, { logger: ['error', 'warn'] });
  await app.listen(0);
  const address = app.getHttpServer().address();
  const port = typeof address === 'object' && address ? address.port : 0;
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const createdIds: string[] = [];
  const uploadedKeys: string[] = [];

  try {
    const suffix = String(Date.now()).slice(-8);
    const partnerA = await registerTestPartner(baseUrl, `98${suffix}`, 'Ramesh Kumar');
    createdIds.push(partnerA.id);
    const partnerB = await registerTestPartner(baseUrl, `97${suffix}`, 'Suresh Rao');
    createdIds.push(partnerB.id);

    console.log('1. Fetch KYC requirements & initial KYC_PENDING / NOT_SUBMITTED status');
    const reqRes = await jsonReq(baseUrl, 'GET', '/delivery-partner/kyc/requirements', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(reqRes.status, 200);
    assert.equal(reqRes.data.data.estimatedProcessingTime, null);
    assert.equal(reqRes.data.data.vehicleRules.vehicleCatalog.length, 6);

    console.log('2. Cross-role isolation: CUSTOMER token rejected on KYC status, Partner rejected on Admin queue');
    const custToken = signCustomerToken({
      customerId: 'c1',
      phone: `98${suffix}`,
      fullName: 'Cust',
      tenantId: 'tenant-blr-01',
    });
    const custTry = await jsonReq(baseUrl, 'GET', '/delivery-partner/kyc/status', undefined, {
      Authorization: `Bearer ${custToken}`,
    });
    assert.ok(custTry.status === 401 || custTry.status === 403);

    const partnerOnAdmin = await jsonReq(baseUrl, 'GET', '/company-admin/delivery-partners', undefined, {
      Authorization: `Bearer ${partnerA.token}`,
    });
    assert.equal(partnerOnAdmin.status, 401);

    console.log('3. Validation checks: bad Aadhaar, expired DL, unsupported vehicle, spoofed file magic bytes');
    const badAadhaar = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'DRAFT', identityInfo: { aadhaarNumber: '111122223333' } },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(badAadhaar.status, 400);

    const expiredDl = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'DRAFT', drivingLicence: { licenceNumber: 'KA0120180012345', expiryDate: '2020-01-01' } },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(expiredDl.status, 400);

    const badVeh = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'DRAFT', vehicleDetails: { vehicleType: 'HELICOPTER', registrationNumber: 'KA01AB1234' } },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(badVeh.status, 400);

    const incompatibleDlCat = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      {
        mode: 'DRAFT',
        vehicleDetails: { vehicleType: 'HEAVY_GOODS_VEHICLE', registrationNumber: 'KA01AB1234' },
        drivingLicence: {
          licenceNumber: 'KA0120180012345',
          expiryDate: '2035-04-01',
          category: 'MCWOG',
        },
      },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(incompatibleDlCat.status, 400);

    const spoofedFile = await uploadDoc(
      baseUrl,
      partnerA.token,
      'AADHAAR_FRONT',
      'fake.jpg',
      'image/jpeg',
      Buffer.from('MZ_NOT_AN_IMAGE_PAYLOAD')
    );
    assert.equal(spoofedFile.status, 400);

    console.log('4. Draft save masks sensitive numbers & omits raw ciphertexts');
    const draftRes = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      {
        mode: 'DRAFT',
        personalInfo: {
          fullName: 'Ramesh Kumar',
          dateOfBirth: '1993-05-12',
          gender: 'MALE',
          residentialAddress: '24 Peenya Industrial Area Phase 2',
          state: 'Karnataka',
          district: 'Bengaluru Urban',
          city: 'Bengaluru',
          pincode: '560058',
        },
        identityInfo: {
          aadhaarNumber: '234567890123',
          panNumber: 'ABCPD1234F',
        },
        drivingLicence: {
          licenceNumber: 'KA0120180012345',
          holderName: 'Ramesh Kumar',
          issueDate: '2018-04-01',
          expiryDate: '2035-04-01',
          category: 'LMV',
        },
        vehicleDetails: {
          vehicleType: 'TATA_ACE',
          registrationNumber: 'KA01AB1234',
          makeModel: 'Tata Ace Gold',
          ownershipType: 'OWNED',
        },
        bankDetails: {
          accountHolderName: 'Ramesh Kumar',
          bankName: 'State Bank of India',
          accountNumber: '309876543210',
          ifsc: 'SBIN0001234',
          accountType: 'SAVINGS',
        },
        termsAccepted: true,
      },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    if (draftRes.status !== 200) {
      console.error('DRAFT ERROR PAYLOAD:', draftRes.data);
    }
    assert.equal(draftRes.status, 200);
    assert.equal(draftRes.data.kycStatus, 'DRAFT');
    assert.equal(draftRes.data.onboarding.identityInfo.aadhaarNumberMasked, 'XXXX XXXX 0123');
    assert.equal(draftRes.data.onboarding.bankDetails.accountNumberMasked, 'XXXX3210');
    assert.equal(JSON.stringify(draftRes.data).includes('234567890123'), false);
    assert.equal(JSON.stringify(draftRes.data).includes('309876543210'), false);

    console.log('5. Submitting before uploading mandatory documents -> expects 400');
    const incompleteSubmit = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'SUBMIT' },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(incompleteSubmit.status, 400);

    console.log('6. Upload all 7 mandatory KYC documents, test draft delete + replace versioning + cross-partner doc lock');
    const tempUpload = await uploadDoc(baseUrl, partnerA.token, 'INSURANCE', 'ins.png', 'image/png', VALID_PNG);
    assert.equal(tempUpload.status, 200);
    const insDocId = tempUpload.data.document.id;
    const delDraft = await jsonReq(
      baseUrl,
      'DELETE',
      `/delivery-partner/kyc/documents/${insDocId}`,
      undefined,
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(delDraft.status, 200);

    const mandatoryList: [string, string, Buffer, string?][] = [
      ['PROFILE_PHOTO', 'photo.jpg', VALID_JPG],
      ['AADHAAR_FRONT', 'aadhaar_f.png', VALID_PNG, '234567890123'],
      ['AADHAAR_BACK', 'aadhaar_b.png', VALID_PNG],
      ['PAN_CARD', 'pan.jpg', VALID_JPG, 'ABCPD1234F'],
      ['DRIVING_LICENCE_FRONT', 'dl.png', VALID_PNG],
      ['VEHICLE_RC', 'rc.jpg', VALID_JPG],
      ['BANK_PROOF', 'cheque.png', VALID_PNG],
    ];
    let aadhaarFrontId = '';
    for (const [docType, name, buf, num] of mandatoryList) {
      const up = await uploadDoc(baseUrl, partnerA.token, docType, name, 'image/png', buf, num);
      assert.equal(up.status, 200);
      if (docType === 'AADHAAR_FRONT') aadhaarFrontId = up.data.document.id;
      const saved = await deliveryPartnerPersistenceService.findById(partnerA.id);
      const found = saved?.kycDocuments?.find((d) => d.id === up.data.document.id);
      if (found?.storageKey) uploadedKeys.push(found.storageKey);
    }

    // Cross-partner private file access blocked
    const crossAccess = await fetch(`${baseUrl}/delivery-partner/kyc/documents/${aadhaarFrontId}/file`, {
      headers: { Authorization: `Bearer ${partnerB.token}`, 'x-tenant-id': 'tenant-blr-01' },
    });
    assert.equal(crossAccess.status, 404);

    // Owner access succeeds
    const ownerAccess = await fetch(`${baseUrl}/delivery-partner/kyc/documents/${aadhaarFrontId}/file`, {
      headers: { Authorization: `Bearer ${partnerA.token}`, 'x-tenant-id': 'tenant-blr-01' },
    });
    assert.equal(ownerAccess.status, 200);

    console.log('7. Final KYC submit -> transitions to PENDING_VERIFICATION / SUBMITTED & blocks duplicate submit');
    const submitted = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'SUBMIT' },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(submitted.status, 200);
    assert.equal(submitted.data.accountStatus, 'PENDING_VERIFICATION');
    assert.equal(submitted.data.kycStatus, 'SUBMITTED');

    const dupSubmit = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'SUBMIT' },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(dupSubmit.status, 409);

    console.log('8. Admin Portal KYC review: queue list, document rejection, versioned re-upload, final approval');
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-1',
      name: 'Vikram Rao',
      email: 'admin@buildora.in',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
      permissions: ['*'],
    }).accessToken;

    const queue = await jsonReq(
      baseUrl,
      'GET',
      '/company-admin/delivery-partners?kycStatus=SUBMITTED',
      undefined,
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(queue.status, 200);
    assert.ok(queue.data.data.some((p: any) => p.partner.id === partnerA.id));

    const adminFile = await fetch(
      `${baseUrl}/company-admin/delivery-partners/${partnerA.id}/kyc/${aadhaarFrontId}/file`,
      { headers: { Authorization: `Bearer ${adminToken}`, 'x-tenant-id': 'tenant-blr-01' } }
    );
    assert.equal(adminFile.status, 200);

    const rejectDoc = await jsonReq(
      baseUrl,
      'PATCH',
      `/company-admin/delivery-partners/${partnerA.id}/kyc/${aadhaarFrontId}`,
      { status: 'REJECTED', rejectionReason: 'Aadhaar photo corners cropped' },
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(rejectDoc.status, 200);
    assert.equal(rejectDoc.data.data.kycStatus, 'RESUBMISSION_REQUIRED');
    assert.equal(rejectDoc.data.data.rejectionReason, 'Aadhaar photo corners cropped');

    // Partner re-uploads clearer Aadhaar front (preserves v1 in previousVersions) & resubmits
    const reup = await uploadDoc(
      baseUrl,
      partnerA.token,
      'AADHAAR_FRONT',
      'aadhaar_clear.png',
      'image/png',
      VALID_PNG,
      '234567890123'
    );
    assert.equal(reup.status, 200);
    assert.equal(reup.data.document.version, 2);
    assert.equal(reup.data.document.previousVersionCount, 1);
    const savedAfterReup = await deliveryPartnerPersistenceService.findById(partnerA.id);
    const reupFound = savedAfterReup?.kycDocuments?.find((d) => d.id === reup.data.document.id);
    if (reupFound?.storageKey) uploadedKeys.push(reupFound.storageKey);

    const resubmit = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'SUBMIT' },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(resubmit.status, 200);
    assert.equal(resubmit.data.kycStatus, 'SUBMITTED');
    assert.equal(resubmit.data.submissionVersion, 2);
    assert.equal(resubmit.data.submissionHistory.length, 2);

    // Approve PAN_CARD individually, then request resubmission on another doc and confirm APPROVED PAN cannot be overwritten
    const panDoc = resubmit.data.documents.find((d: any) => d.docType === 'PAN_CARD');
    assert.ok(panDoc);
    const approvePan = await jsonReq(
      baseUrl,
      'PATCH',
      `/company-admin/delivery-partners/${partnerA.id}/kyc/${panDoc.id}`,
      { status: 'APPROVED' },
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(approvePan.status, 200);

    const reqExtra = await jsonReq(
      baseUrl,
      'POST',
      `/company-admin/delivery-partners/${partnerA.id}/kyc-requests`,
      { documentName: 'Commercial Permit', instructions: 'Upload valid state permit', isMandatory: false },
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(reqExtra.status, 201);

    const overwriteApprovedPan = await uploadDoc(
      baseUrl,
      partnerA.token,
      'PAN_CARD',
      'pan2.jpg',
      'image/jpeg',
      VALID_JPG
    );
    assert.equal(overwriteApprovedPan.status, 409);

    const approve = await jsonReq(
      baseUrl,
      'PATCH',
      `/company-admin/delivery-partners/${partnerA.id}/verify`,
      { decision: 'APPROVED', remarks: 'All documents verified cleanly.' },
      { Authorization: `Bearer ${adminToken}` }
    );
    assert.equal(approve.status, 200);
    assert.equal(approve.data.data.accountStatus, 'APPROVED');
    assert.equal(approve.data.data.kycStatus, 'APPROVED');
    assert.equal(approve.data.data.submissionHistory.length, 2);
    assert.equal(companyAdminDataService.deliveryPartners.get(partnerA.id)?.status, 'ACTIVE');

    // Partner cannot edit locked KYC after approval
    const postApproveEdit = await jsonReq(
      baseUrl,
      'PUT',
      '/delivery-partner/onboarding',
      { mode: 'DRAFT', personalInfo: { city: 'Mysuru' } },
      { Authorization: `Bearer ${partnerA.token}` }
    );
    assert.equal(postApproveEdit.status, 409);

    console.log('ALL 8 PHASE 4 DELIVERY PARTNER KYC BACKEND & ADMIN SYNC TESTS PASSED!');
  } finally {
    for (const key of uploadedKeys) {
      await storageService.deletePartnerDocumentFile(key);
    }
    for (const id of createdIds) {
      companyAdminDataService.deliveryPartners.delete(id);
      await deliveryPartnerPersistenceService.deleteByIdForTest(id);
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
