import * as fs from 'fs';
import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { VendorMongoModel } from '../../services/backend/api/src/modules/vendors/services/vendor-persistence.service';
import { vendorRecords } from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';

const VALID_PDF_BYTES = Buffer.from('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF\n');
const VALID_PNG_BYTES = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89,
]);

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`KYC E2E Assertion failed: ${msg}`);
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

async function uploadMultipartDoc(
  baseUrl: string,
  endpoint: string,
  fileBuf: Buffer,
  fileName: string,
  mimeType: string,
  fields: Record<string, string>,
  token?: string
) {
  const form = new FormData();
  const blob = new Blob([new Uint8Array(fileBuf)], { type: mimeType });
  form.append('document', blob, fileName);
  for (const [k, v] of Object.entries(fields)) {
    form.append(k, v);
  }
  const headers: Record<string, string> = {};
  if (token) headers['Authorization'] = `Bearer ${token}`;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: 'POST',
    headers,
    body: form,
  });
  const json: any = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data: json };
}

async function main() {
  const createdVendorIds: string[] = [];
  const createdStorageKeys: string[] = [];
  const app = await NestFactory.create(AppModule, { logger: false });
  const port = 3098;
  await app.listen(port);
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  try {
    const ts = Date.now();
    // 1. Register Vendor 1 & upload all 5 required original KYC docs (GST REGISTERED, MSME NOT_REGISTERED, LLP -> Trade License required)
    const v1Email = `kyc-dyn-${ts}@buildora-test.in`;
    const step1 = await apiJson(baseUrl, '/vendor/registration/step1', {
      method: 'POST',
      body: {
        ownerName: 'Ramesh Kumar',
        email: v1Email,
        phone: '9876509988',
        password: 'Password@2026',
        confirmPassword: 'Password@2026',
      },
    });
    assert(step1.ok && step1.data?.vendorId && step1.data?.token, 'Vendor 1 draft created');
    const v1Id = step1.data.vendorId;
    const v1Token = step1.data.token;
    createdVendorIds.push(v1Id);

    // Register Vendor 2 (for cross-vendor security check)
    const step1V2 = await apiJson(baseUrl, '/vendor/registration/step1', {
      method: 'POST',
      body: {
        ownerName: 'Suresh Other',
        email: `kyc-other-${ts}@buildora-test.in`,
        phone: '9876507766',
        password: 'Password@2026',
        confirmPassword: 'Password@2026',
      },
    });
    assert(step1V2.ok && step1V2.data?.vendorId && step1V2.data?.token, 'Vendor 2 draft created');
    createdVendorIds.push(step1V2.data.vendorId);
    const v2Token = step1V2.data.token;

    const up1 = await uploadMultipartDoc(baseUrl, '/vendor/registration/upload-doc-file', VALID_PNG_BYTES, 'aadhaar.png', 'image/png', { type: 'AADHAAR_CARD', title: 'Aadhaar Card Document', identificationNumber: '456789014412' });
    const up2 = await uploadMultipartDoc(baseUrl, '/vendor/registration/upload-doc-file', VALID_PDF_BYTES, 'pan-v1.pdf', 'application/pdf', { type: 'PAN_CARD', title: 'PAN Card Document', identificationNumber: 'AABCG1234F' });
    const up3 = await uploadMultipartDoc(baseUrl, '/vendor/registration/upload-doc-file', VALID_PDF_BYTES, 'gst.pdf', 'application/pdf', { type: 'GST_CERTIFICATE', title: 'GST Registration Certificate (REG-06)', identificationNumber: '29AABCG1234F1Z5' });
    const up4 = await uploadMultipartDoc(baseUrl, '/vendor/registration/upload-doc-file', VALID_PDF_BYTES, 'trade.pdf', 'application/pdf', { type: 'BUSINESS_REGISTRATION', title: 'Trade License / Incorporation Certificate' });
    const up5 = await uploadMultipartDoc(baseUrl, '/vendor/registration/upload-doc-file', VALID_PNG_BYTES, 'cheque.png', 'image/png', { type: 'CANCELLED_CHEQUE', title: 'Bank Passbook / Cancelled Cheque', identificationNumber: '50200049188901' });

    const docs = [up1.data.document, up2.data.document, up3.data.document, up4.data.document, up5.data.document];
    for (const d of docs) if (d?.storageKey) createdStorageKeys.push(d.storageKey);

    const submitRes = await apiJson(baseUrl, '/vendor/registration/submit', {
      method: 'POST',
      token: v1Token,
      body: {
        vendorId: v1Id,
        wizardData: {
          ownerName: 'Ramesh Kumar',
          email: v1Email,
          phone: '9876509988',
          isEmailVerified: true,
          isPhoneVerified: true,
          legalBusinessName: 'Surya Works LLP',
          storeName: 'Surya Mart',
          businessType: 'MANUFACTURER',
          businessRegistrationType: 'LLP',
          country: 'India',
          state: 'Karnataka',
          district: 'Bengaluru Urban',
          city: 'Bengaluru',
          area: 'Yelahanka',
          pincode: '560064',
          completeAddress: 'Plot 77, KIADB Yelahanka',
          aadhaarNumber: '456789014412',
          pan: 'AABCG1234F',
          gstStatus: 'REGISTERED',
          gstin: '29AABCG1234F1Z5',
          msmeStatus: 'NOT_REGISTERED',
          documents: docs,
          bankDetails: {
            accountHolderName: 'Surya Works LLP',
            bankName: 'Axis Bank',
            accountNumber: '50200049188901',
            confirmAccountNumber: '50200049188901',
            ifsc: 'UTIB0000412',
            accountType: 'CURRENT',
          },
          termsAccepted: true,
          privacyAccepted: true,
          currentStep: 5,
        },
      },
    });
    assert(submitRes.ok && submitRes.data?.status === 'SUBMITTED', 'Vendor 1 registration submitted cleanly');

    // Admin login (Bengaluru + Cross-tenant Hyderabad)
    const adminLogin = await apiJson(baseUrl, '/company-admin/auth/login', {
      method: 'POST',
      body: { email: 'admin@buildora.in', password: 'Admin@123' },
    });
    const adminToken = adminLogin.data?.data?.accessToken;
    assert(Boolean(adminToken), 'Admin logged in cleanly');

    // 2. Admin inspects & verifies 4 documents, rejects ONLY PAN with reason + instructions
    const inspect1 = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}`, { token: adminToken });
    const adminDocs = inspect1.data?.data?.vendor?.documents || [];
    assert(adminDocs.length === 5, `Expected 5 uploaded original docs, got ${adminDocs.length}`);

    for (const d of adminDocs) {
      const streamRes = await fetch(`${baseUrl}/company-admin/vendors/${v1Id}/documents/${d.id}/file`, {
        headers: { Authorization: `Bearer ${adminToken}` },
      });
      assert(streamRes.ok && (await streamRes.arrayBuffer()).byteLength > 0, `Admin viewed binary bytes for ${d.type}`);
    }

    const panDoc = adminDocs.find((d: any) => d.type === 'PAN_CARD');
    for (const d of adminDocs.filter((x: any) => x.type !== 'PAN_CARD')) {
      const vr = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/documents/${d.id}/verify`, {
        method: 'PATCH',
        token: adminToken,
        body: { status: 'VERIFIED' },
      });
      assert(vr.ok, `Verified ${d.type}`);
    }

    const panRej = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/documents/${panDoc.id}/verify`, {
      method: 'PATCH',
      token: adminToken,
      body: {
        status: 'REJECTED',
        reason: 'Document is unclear or blurred.',
        additionalInstructions: 'Please upload an uncropped high-DPI scan of the PAN card.',
      },
    });
    assert(
      panRej.ok &&
        panRej.data?.data?.kycSummary?.verifiedCount === 4 &&
        panRej.data?.data?.kycSummary?.totalApplicable === 5 &&
        panRej.data?.data?.kycSummary?.rejectedCount === 1,
      'Rejecting PAN keeps 4 verified docs VERIFIED and sets progress to 4/5'
    );
    console.log('[OK] Original docs verified 4/5, PAN rejected with instructions');

    // 3. Vendor sees PAN rejection reason & instructions in /vendor/kyc-documents and /vendor/profile
    const vDocsAfterRej = await apiJson(baseUrl, '/vendor/kyc-documents', { token: v1Token });
    const vPanDoc = vDocsAfterRej.data.documents.find((d: any) => d.type === 'PAN_CARD');
    assert(
      vPanDoc?.verificationStatus === 'REJECTED' &&
        vPanDoc?.rejectionReason === 'Document is unclear or blurred.' &&
        vPanDoc?.additionalInstructions?.includes('high-DPI scan'),
      'Vendor portal receives rejection reason & instructions for PAN only'
    );

    // 4. Vendor re-uploads corrected PAN (v2)
    const panV2Up = await uploadMultipartDoc(
      baseUrl,
      '/vendor/profile/kyc-documents/replace',
      VALID_PNG_BYTES,
      'pan-clear-v2.png',
      'image/png',
      {
        docId: vPanDoc.id,
        type: 'PAN_CARD',
        title: 'PAN Card Document',
        identificationNumber: 'AABCG1234F',
      },
      v1Token
    );
    if (panV2Up.data?.document?.storageKey) createdStorageKeys.push(panV2Up.data.document.storageKey);
    assert(
      panV2Up.ok &&
        panV2Up.data?.document?.version === 2 &&
        panV2Up.data?.document?.previousVersions?.length === 1 &&
        panV2Up.data?.document?.previousVersions?.[0]?.fileName === 'pan-v1.pdf' &&
        panV2Up.data?.document?.displayStatus === 'RESUBMITTED',
      'Corrected PAN creates v2 while preserving v1 + rejection history'
    );

    // Admin verifies v2 PAN -> 5/5 Verified
    const panV2Id = panV2Up.data.document.id;
    const verifyPanV2 = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/documents/${panV2Id}/verify`, {
      method: 'PATCH',
      token: adminToken,
      body: { status: 'VERIFIED' },
    });
    assert(
      verifyPanV2.ok &&
        verifyPanV2.data?.data?.kycSummary?.verifiedCount === 5 &&
        verifyPanV2.data?.data?.kycSummary?.totalApplicable === 5,
      'Verifying PAN v2 updates overall progress to 5/5'
    );
    console.log('[OK] Corrected PAN v2 verified (5/5) with v1 preserved in history');

    // 5. Admin dynamically requests 1 Mandatory Additional Document & 1 Optional Additional Document
    const reqMandatory = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/kyc-requests`, {
      method: 'POST',
      token: adminToken,
      body: {
        documentName: 'Factory Ownership Certificate',
        description: 'Upload proof of factory ownership.',
        reasonForRequest: 'Required for manufacturer site verification',
        documentNumberRequired: true,
        isMandatory: true,
        instructions: 'Upload a clear and valid certificate.',
        dueDate: '2026-12-15',
      },
    });
    assert(
      reqMandatory.ok &&
        reqMandatory.data?.data?.kycSummary?.verifiedCount === 5 &&
        reqMandatory.data?.data?.kycSummary?.totalApplicable === 6 &&
        reqMandatory.data?.data?.kycSummary?.notUploadedCount === 1,
      'Mandatory additional request updates progress dynamically from 5/5 to 5/6'
    );
    const factoryReqId = reqMandatory.data.request.id;

    const reqOptional = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/kyc-requests`, {
      method: 'POST',
      token: adminToken,
      body: {
        documentName: 'ISO 9001 Certificate',
        documentNumberRequired: false,
        isMandatory: false,
        instructions: 'Optional quality accreditation',
      },
    });
    assert(
      reqOptional.ok && reqOptional.data?.data?.kycSummary?.totalApplicable === 6,
      'Optional requested document does NOT count toward mandatory denominator (stays 5/6)'
    );
    console.log('[OK] Dynamic mandatory (5/6) & optional additional document requests created');

    // 6. Vendor sees new additional document requests dynamically without redeployment
    const vProfileWithReqs = await apiJson(baseUrl, '/vendor/kyc-documents', { token: v1Token });
    assert(
      vProfileWithReqs.data?.kycDocumentRequests?.some((r: any) => r.id === factoryReqId && r.status === 'NOT_UPLOADED'),
      'Vendor immediately sees Factory Ownership Certificate request with NOT_UPLOADED status'
    );

    // Missing required document number -> must fail validation 400
    const missingDocNumRes = await uploadMultipartDoc(
      baseUrl,
      '/vendor/kyc-documents/submit',
      VALID_PDF_BYTES,
      'factory-ownership.pdf',
      'application/pdf',
      { requestId: factoryReqId, type: 'OTHER', title: 'Factory Ownership Certificate' },
      v1Token
    );
    assert(missingDocNumRes.status === 400, 'Submitting additional document without required doc number returns 400');

    // 7. Vendor uploads Factory Ownership Certificate with doc number -> SUBMITTED
    const factoryUp1 = await uploadMultipartDoc(
      baseUrl,
      '/vendor/kyc-documents/submit',
      VALID_PDF_BYTES,
      'factory-ownership-v1.pdf',
      'application/pdf',
      {
        requestId: factoryReqId,
        type: 'OTHER',
        title: 'Factory Ownership Certificate',
        identificationNumber: 'KA-FACT-2026-8891',
      },
      v1Token
    );
    if (factoryUp1.data?.document?.storageKey) createdStorageKeys.push(factoryUp1.data.document.storageKey);
    assert(
      factoryUp1.ok && factoryUp1.data?.document?.version === 1 && Boolean(factoryUp1.data?.document?.identificationNumberMasked),
      'Vendor submitted Factory Ownership Certificate with masked doc number'
    );
    const factoryDoc1Id = factoryUp1.data.document.id;

    // Approval must be blocked while mandatory Factory Ownership Certificate is still SUBMITTED (not verified)
    const blockedApprove = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/approve`, {
      method: 'PATCH',
      token: adminToken,
      body: { notes: 'Attempting early approve' },
    });
    assert(blockedApprove.status === 400, 'Admin cannot approve vendor while mandatory additional doc is unverified');

    // 8. Admin rejects Factory Ownership Certificate -> Vendor re-uploads v2 -> Admin verifies v2
    const rejFactory = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/documents/${factoryDoc1Id}/verify`, {
      method: 'PATCH',
      token: adminToken,
      body: {
        status: 'REJECTED',
        reason: 'Document is incomplete.',
        additionalInstructions: 'Please attach signed schedule page 2.',
      },
    });
    assert(rejFactory.ok && rejFactory.data?.data?.kycSummary?.rejectedCount === 1, 'Admin rejected Factory Ownership Certificate v1');

    const factoryUp2 = await uploadMultipartDoc(
      baseUrl,
      '/vendor/kyc-documents/submit',
      VALID_PDF_BYTES,
      'factory-ownership-v2.pdf',
      'application/pdf',
      {
        requestId: factoryReqId,
        docId: factoryDoc1Id,
        type: 'OTHER',
        title: 'Factory Ownership Certificate',
      },
      v1Token
    );
    if (factoryUp2.data?.document?.storageKey) createdStorageKeys.push(factoryUp2.data.document.storageKey);
    assert(
      factoryUp2.ok &&
        factoryUp2.data?.document?.version === 2 &&
        factoryUp2.data?.document?.previousVersions?.length === 1,
      'Vendor re-uploaded Factory Ownership Certificate v2 preserving v1'
    );

    const verifyFactoryV2 = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/documents/${factoryUp2.data.document.id}/verify`, {
      method: 'PATCH',
      token: adminToken,
      body: { status: 'VERIFIED' },
    });
    assert(
      verifyFactoryV2.ok &&
        verifyFactoryV2.data?.data?.kycSummary?.verifiedCount === 6 &&
        verifyFactoryV2.data?.data?.kycSummary?.totalApplicable === 6 &&
        verifyFactoryV2.data?.data?.kycSummary?.isFullyVerified === true,
      'Verifying Factory Ownership v2 completes 6/6 Mandatory KYC (even though optional ISO doc is unuploaded)'
    );
    console.log('[OK] Additional document rejection -> v2 re-upload -> verification (6/6) passed');

    // 9. History check & Security isolation
    const adminHistory = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/kyc-history`, { token: adminToken });
    const histPanDoc = adminHistory.data?.data?.documents?.find((d: any) => d.type === 'PAN_CARD');
    assert(
      adminHistory.ok && histPanDoc?.previousVersions?.length === 1 && histPanDoc?.auditHistory?.length >= 2,
      'Admin KYC history endpoint returns full version & audit trail'
    );

    const crossVendorHist = await apiJson(baseUrl, `/vendor/kyc-documents/${panV2Id}/history`, { token: v2Token });
    assert(crossVendorHist.status === 404 || crossVendorHist.status === 403, 'Vendor 2 blocked from reading Vendor 1 doc history');

    const crossVendorSubmit = await uploadMultipartDoc(
      baseUrl,
      '/vendor/kyc-documents/submit',
      VALID_PDF_BYTES,
      'spoof.pdf',
      'application/pdf',
      { requestId: factoryReqId, type: 'OTHER', title: 'Spoof' },
      v2Token
    );
    assert(crossVendorSubmit.status === 404 || crossVendorSubmit.status === 403, 'Vendor 2 blocked from uploading to Vendor 1 request');

    const hydAdminLogin = await apiJson(baseUrl, '/company-admin/auth/login', {
      method: 'POST',
      body: { email: 'hyd-admin@buildora.in', password: 'Admin@123' },
    });
    const hydToken = hydAdminLogin.data?.data?.accessToken;
    const crossTenantReq = await apiJson(baseUrl, `/company-admin/vendors/${v1Id}/kyc-requests`, {
      method: 'POST',
      token: hydToken,
      body: { documentName: 'Cross Tenant Probe' },
    });
    assert(crossTenantReq.status === 403, 'Cross-tenant admin blocked from requesting KYC documents (403)');

    console.log('\nALL DYNAMIC KYC E2E WORKFLOW CHECKS PASSED!');
  } finally {
    for (const vid of createdVendorIds) {
      vendorRecords.delete(vid);
      await VendorMongoModel.deleteOne({ id: vid }).catch(() => {});
    }
    const uploadDir = path.resolve(process.cwd(), 'uploads', 'vendor-docs');
    for (const key of createdStorageKeys) {
      try {
        const p = path.join(uploadDir, key);
        if (fs.existsSync(p)) fs.unlinkSync(p);
      } catch {}
    }
    await app.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
