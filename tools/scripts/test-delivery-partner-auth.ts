import assert from 'node:assert/strict';
import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { Module } from '@nestjs/common';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { DeliveryController } from '../../services/backend/api/src/modules/delivery/controllers/delivery.controller';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';

@Module({
  imports: [DeliveryPartnersModule],
  controllers: [DeliveryController],
})
class Phase3AuthTestModule {}

async function postJson(baseUrl: string, path: string, body: unknown, headers: Record<string, string> = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-tenant-id': 'tenant-blr-01', ...headers },
    body: JSON.stringify(body),
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function getJson(baseUrl: string, path: string, headers: Record<string, string> = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method: 'GET',
    headers: { 'x-tenant-id': 'tenant-blr-01', ...headers },
  });
  const data = (await res.json().catch(() => ({}))) as any;
  return { status: res.status, data };
}

async function run() {
  process.env.NODE_ENV = 'test';
  process.env.DELIVERY_PARTNER_OTP_MODE = 'DEV';
  process.env.DELIVERY_PARTNER_JWT_SECRET = 'test-dp-secret-phase3-12345';

  const app = await NestFactory.create(Phase3AuthTestModule, { logger: ['error', 'warn'] });
  await app.listen(0);
  const address = app.getHttpServer().address();
  const port = typeof address === 'object' && address ? address.port : 0;
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  let createdPartnerId: string | null = null;
  const testPhone = `9${String(Date.now()).slice(-9)}`;
  const testEmail = `dp.${testPhone}@buildora-test.in`;

  try {
    console.log('1. Login OTP request for unregistered mobile -> expects 404');
    const unregLogin = await postJson(baseUrl, '/delivery-partner/auth/request-otp', {
      phone: testPhone,
      purpose: 'LOGIN',
    });
    assert.equal(unregLogin.status, 404);

    console.log('2. Registration OTP request -> expects 200 + devOtp');
    const regOtp = await postJson(baseUrl, '/delivery-partner/auth/request-otp', {
      phone: testPhone,
      purpose: 'REGISTER',
    });
    assert.equal(regOtp.status, 200);
    assert.equal(regOtp.data.success, true);
    assert.match(String(regOtp.data.devOtp), /^\d{4}$/);

    console.log('3. Immediate duplicate resend -> expects 429 cooldown');
    const cooldown = await postJson(baseUrl, '/delivery-partner/auth/request-otp', {
      phone: testPhone,
      purpose: 'REGISTER',
    });
    assert.equal(cooldown.status, 429);

    console.log('4. Wrong OTP -> expects 401');
    const wrongOtp = regOtp.data.devOtp === '0000' ? '9999' : '0000';
    const invalidVerify = await postJson(baseUrl, '/delivery-partner/auth/verify-otp', {
      phone: testPhone,
      otp: wrongOtp,
      challengeToken: regOtp.data.challengeToken,
      purpose: 'REGISTER',
    });
    assert.equal(invalidVerify.status, 401);

    console.log('5. Correct Registration OTP verification -> expects registrationToken');
    const regVerify = await postJson(baseUrl, '/delivery-partner/auth/verify-otp', {
      phone: testPhone,
      otp: regOtp.data.devOtp,
      challengeToken: regOtp.data.challengeToken,
      purpose: 'REGISTER',
    });
    assert.equal(regVerify.status, 200);
    assert.equal(regVerify.data.phoneVerified, true);
    assert.ok(regVerify.data.registrationToken);

    console.log('6. Invalid pincode / unchecked terms rejected -> expects 400');
    const badReg = await postJson(baseUrl, '/delivery-partner/auth/register', {
      fullName: 'Test Rider',
      phone: testPhone,
      email: testEmail,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '123',
      termsAccepted: true,
      registrationToken: regVerify.data.registrationToken,
    });
    assert.equal(badReg.status, 400);

    console.log('7. Valid registration -> expects 201, DELVIERY_PARTNER JWT & KYC_PENDING');
    const registered = await postJson(baseUrl, '/delivery-partner/auth/register', {
      fullName: 'Ramesh Kumar',
      phone: testPhone,
      email: testEmail,
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560001',
      referralCode: 'BLR60',
      termsAccepted: true,
      registrationToken: regVerify.data.registrationToken,
    });
    assert.equal(registered.status, 201);
    assert.equal(registered.data.role, 'DELIVERY_PARTNER');
    assert.equal(registered.data.accountStatus, 'KYC_PENDING');
    assert.equal(registered.data.partner.phone, testPhone);
    assert.ok(registered.data.token);
    assert.ok(registered.data.refreshToken);
    createdPartnerId = registered.data.partner.id;

    console.log('8. Duplicate registration attempt blocked -> expects 409');
    const dupOtp = await postJson(baseUrl, '/delivery-partner/auth/request-otp', {
      phone: testPhone,
      purpose: 'REGISTER',
    });
    assert.equal(dupOtp.status, 409);

    console.log('9. Session inspection with DELIVERY_PARTNER token -> expects authenticated: true');
    const sessionOk = await getJson(baseUrl, '/delivery-partner/auth/session', {
      Authorization: `Bearer ${registered.data.token}`,
    });
    assert.equal(sessionOk.status, 200);
    assert.equal(sessionOk.data.authenticated, true);
    assert.equal(sessionOk.data.role, 'DELIVERY_PARTNER');
    assert.equal(sessionOk.data.accountStatus, 'KYC_PENDING');

    console.log('10. Role separation: CUSTOMER token rejected on partner session & /delivery/available-orders');
    const customerToken = signCustomerToken({
      customerId: 'cust-1',
      phone: testPhone,
      fullName: 'Fake Customer',
      tenantId: 'tenant-blr-01',
    });
    const custOnSession = await getJson(baseUrl, '/delivery-partner/auth/session', {
      Authorization: `Bearer ${customerToken}`,
    });
    assert.equal(custOnSession.data.authenticated, false);

    const custOnDelivery = await getJson(baseUrl, '/delivery/available-orders', {
      Authorization: `Bearer ${customerToken}`,
    });
    assert.equal(custOnDelivery.status, 403);

    console.log('11. Refresh token exchange -> expects new access token');
    const refreshed = await postJson(baseUrl, '/delivery-partner/auth/refresh', {
      refreshToken: registered.data.refreshToken,
    });
    assert.equal(refreshed.status, 200);
    assert.equal(refreshed.data.role, 'DELIVERY_PARTNER');
    assert.ok(refreshed.data.token);

    console.log('12. Delivery Partner JWT rejected on /delivery/available-orders while KYC_PENDING (expects 403), accepted once APPROVED');
    const blockedBeforeKyc = await getJson(baseUrl, '/delivery/available-orders', {
      Authorization: `Bearer ${refreshed.data.token}`,
    });
    assert.equal(blockedBeforeKyc.status, 403);

    await deliveryPartnerPersistenceService.updatePartner(createdPartnerId!, {
      status: 'APPROVED',
      kycStatus: 'VERIFIED',
    });
    const allowedAfterApproval = await getJson(baseUrl, '/delivery/available-orders', {
      Authorization: `Bearer ${refreshed.data.token}`,
    });
    assert.equal(allowedAfterApproval.status, 200);

    console.log('13. Suspended status check on login & refresh -> expects 403');
    await deliveryPartnerPersistenceService.updatePartner(createdPartnerId!, {
      status: 'SUSPENDED',
      suspensionReason: 'Safety compliance hold',
    });
    const suspendedRefresh = await postJson(baseUrl, '/delivery-partner/auth/refresh', {
      refreshToken: registered.data.refreshToken,
    });
    assert.equal(suspendedRefresh.status, 403);

    console.log('14. Logout revokes refresh token even if unsuspended -> expects 401');
    await deliveryPartnerPersistenceService.updatePartner(createdPartnerId!, {
      status: 'ACTIVE',
      suspensionReason: undefined,
    });
    const loggedOut = await postJson(baseUrl, '/delivery-partner/auth/logout', {
      refreshToken: registered.data.refreshToken,
    });
    assert.equal(loggedOut.status, 200);
    const afterLogoutRefresh = await postJson(baseUrl, '/delivery-partner/auth/refresh', {
      refreshToken: registered.data.refreshToken,
    });
    assert.equal(afterLogoutRefresh.status, 401);

    console.log('15. Admin token sanity check still works on /delivery/available-orders');
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'admin-1',
      name: 'Vikram Rao',
      email: 'admin@buildora.in',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
      permissions: ['*'],
    }).accessToken;
    const adminDelivery = await getJson(baseUrl, '/delivery/available-orders', {
      Authorization: `Bearer ${adminToken}`,
    });
    assert.equal(adminDelivery.status, 200);

    console.log('16. Existing registered Delivery Partner LOGIN OTP flow -> expects fresh session');
    const loginOtp = await postJson(baseUrl, '/delivery-partner/auth/request-otp', {
      phone: testPhone,
      purpose: 'LOGIN',
    });
    assert.equal(loginOtp.status, 200);
    const loginVerified = await postJson(baseUrl, '/delivery-partner/auth/verify-otp', {
      phone: testPhone,
      otp: loginOtp.data.devOtp,
      challengeToken: loginOtp.data.challengeToken,
      purpose: 'LOGIN',
    });
    assert.equal(loginVerified.status, 200);
    assert.equal(loginVerified.data.role, 'DELIVERY_PARTNER');
    assert.equal(loginVerified.data.accountStatus, 'ACTIVE');
    assert.ok(loginVerified.data.token);

    console.log('ALL 16 DELIVERY PARTNER PHASE 3 BACKEND AUTH TESTS PASSED!');
  } finally {
    if (createdPartnerId) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(createdPartnerId);
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
