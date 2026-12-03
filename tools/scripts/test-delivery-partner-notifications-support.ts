import assert from 'node:assert/strict';
import 'reflect-metadata';
import { Module, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import * as fs from 'node:fs';
import * as path from 'node:path';
import { io as ioClient } from 'socket.io-client';
import { signCustomerToken } from '../../services/backend/api/src/common/customer-auth.util';
import { dbStore } from '../../services/backend/api/src/database/store';
import { CompanyAdminController } from '../../services/backend/api/src/modules/company-admin/controllers/company-admin.controller';
import { companyAdminSecurityService } from '../../services/backend/api/src/modules/company-admin/services/company-admin-security.service';
import { ContentController } from '../../services/backend/api/src/modules/content/controllers/content.controller';
import { DeliveryPartnersModule } from '../../services/backend/api/src/modules/delivery-partners/delivery-partners.module';
import { signDeliveryPartnerAccessToken } from '../../services/backend/api/src/modules/delivery-partners/delivery-partner-auth.util';
import { deliveryPartnerPersistenceService } from '../../services/backend/api/src/modules/delivery-partners/services/delivery-partner-persistence.service';
import { NotificationsController } from '../../services/backend/api/src/modules/notifications/notifications.controller';
import { platformNotificationService } from '../../services/backend/api/src/modules/notifications/platform-notification.service';
import { RealtimeModule } from '../../services/backend/api/src/modules/realtime/realtime.module';
import { SupportController } from '../../services/backend/api/src/modules/support/controllers/support.controller';

@Module({
  imports: [DeliveryPartnersModule, RealtimeModule],
  controllers: [
    NotificationsController,
    SupportController,
    ContentController,
    CompanyAdminController,
  ],
})
class Phase12NotificationsSupportTestModule {}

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
  const app = await NestFactory.create(Phase12NotificationsSupportTestModule, {
    logger: false,
  });
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
  await app.listen(0);

  const addr = app.getHttpServer().address() as { port: number };
  const origin = `http://127.0.0.1:${addr.port}`;
  const baseUrl = `${origin}/api/v1`;
  const suffix = Date.now().toString().slice(-6);

  const partnerAId = `dp-p12-a-${suffix}`;
  const partnerBId = `dp-p12-b-${suffix}`;
  const uploadedFiles: string[] = [];
  const createdTicketIds: string[] = [];

  let passed = 0;
  let socketA: ReturnType<typeof ioClient> | null = null;

  try {
    for (const cfg of [
      { id: partnerAId, phone: `95${suffix}11`, name: 'Vikram Notify' },
      { id: partnerBId, phone: `95${suffix}22`, name: 'Suresh Peer' },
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
        availabilityStatus: 'ONLINE',
        isPhoneVerified: true,
        termsAccepted: true,
        termsAcceptedAt: new Date().toISOString(),
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      });
    }

    const tokenA = signDeliveryPartnerAccessToken({
      partnerId: partnerAId,
      tenantId: 'tenant-blr-01',
      phone: `95${suffix}11`,
      fullName: 'Vikram Notify',
      accountStatus: 'APPROVED',
    });
    const tokenB = signDeliveryPartnerAccessToken({
      partnerId: partnerBId,
      tenantId: 'tenant-blr-01',
      phone: `95${suffix}22`,
      fullName: 'Suresh Peer',
      accountStatus: 'APPROVED',
    });
    const custToken = signCustomerToken({
      sub: 'cust-p12-1',
      tenantId: 'tenant-blr-01',
      phone: '9911223344',
      name: 'Customer One',
    });
    const adminToken = companyAdminSecurityService.generateTokens({
      id: 'adm-p12-1',
      email: 'admin@buildora.in',
      name: 'Company Admin',
      role: 'COMPANY_OWNER',
      tenantId: 'tenant-blr-01',
    }).accessToken;

    const hA = { Authorization: `Bearer ${tokenA}` };
    const hB = { Authorization: `Bearer ${tokenB}` };
    const hAdm = { Authorization: `Bearer ${adminToken}` };

    // 1. Socket.IO + real-time notification dispatch + device token lifecycle
    const receivedSocketEvents: any[] = [];
    socketA = ioClient(`${origin}/realtime`, {
      transports: ['websocket'],
      auth: { token: tokenA, tenantId: 'tenant-blr-01' },
    });
    await new Promise<void>((resolve, reject) => {
      const t = setTimeout(() => reject(new Error('Socket timeout')), 5000);
      socketA!.on('connect', () => {
        clearTimeout(t);
        resolve();
      });
    });
    socketA.on('notification.created', (payload: any) => {
      receivedSocketEvents.push(payload);
    });

    const reg1 = await reqJson(
      baseUrl,
      'POST',
      '/notifications/device-token',
      { token: `fcm-token-partner-${suffix}-long`, platform: 'ANDROID', deviceId: 'dev-1' },
      hA
    );
    assert.equal(reg1.status, 201);
    assert.equal(reg1.data.data.registered, true);
    const reg2 = await reqJson(
      baseUrl,
      'POST',
      '/notifications/device-token',
      { token: `fcm-token-partner-${suffix}-long`, platform: 'ANDROID', deviceId: 'dev-1' },
      hA
    );
    assert.equal(reg2.data.data.id, reg1.data.data.id, 'Duplicate device tokens must upsert cleanly');

    const delTok = await reqJson(
      baseUrl,
      'DELETE',
      '/notifications/device-token',
      { token: `fcm-token-partner-${suffix}-long` },
      hA
    );
    assert.equal(delTok.status, 200);
    assert.equal(delTok.data.data.deactivatedCount, 1);

    // Dispatch notification directly to Partner A -> received over Socket.IO
    const dispatched = await platformNotificationService.dispatch({
      tenantId: 'tenant-blr-01',
      recipientRole: 'DELIVERY_PARTNER',
      recipientId: partnerAId,
      type: 'ORDER',
      title: `New Dispatch Assignment #ORD-${suffix}`,
      message: 'Ready for pickup at Peenya Hub.',
      actionUrl: '/delivery-requests',
      metadata: { orderNumber: `ORD-${suffix}` },
    });
    await new Promise((r) => setTimeout(r, 150));
    assert.ok(
      receivedSocketEvents.some((e) => e?.notification?.id === dispatched.id),
      'DELIVERY_PARTNER socket room must receive notification.created'
    );
    passed += 1;
    console.log('✓ 1. Device token deduplication/deregistration & DELIVERY_PARTNER Socket.IO notification dispatch verified');

    // 2. Notification Centre filters, read/unread isolation & mandatory preferences
    const listA = await reqJson(
      baseUrl,
      'GET',
      `/notifications?readStatus=UNREAD&type=ORDER&search=${suffix}`,
      undefined,
      hA
    );
    assert.equal(listA.status, 200);
    assert.equal(listA.data.data.items.length, 1);

    // Partner B cannot mark Partner A notification read
    assert.equal(
      (await reqJson(baseUrl, 'PATCH', `/notifications/${dispatched.id}/read`, {}, hB)).status,
      404
    );

    // Preferences keep mandatory inApp & orderUpdates enabled for partner
    const prefUpdate = await reqJson(
      baseUrl,
      'PUT',
      '/notifications/preferences',
      { inApp: false, orderUpdates: false, settlementUpdates: false, announcements: false },
      hA
    );
    assert.equal(prefUpdate.status, 200);
    assert.equal(prefUpdate.data.data.inApp, true);
    assert.equal(prefUpdate.data.data.orderUpdates, true);
    assert.equal(prefUpdate.data.data.settlementUpdates, false);
    assert.ok(prefUpdate.data.data.mandatoryFields.includes('orderUpdates'));

    assert.equal((await reqJson(baseUrl, 'POST', '/notifications/mark-all-read', {}, hA)).status, 201);
    const unreadAfter = await reqJson(baseUrl, 'GET', '/notifications/unread-count', undefined, hA);
    assert.equal(unreadAfter.data.data.unreadCount, 0);
    passed += 1;
    console.log('✓ 2. Notification filtering, search, read sync, cross-partner isolation & mandatory partner preferences verified');

    // 3. FAQs & Knowledge Hub + Customer isolation on Partner Support
    const faqRes = await reqJson(baseUrl, 'GET', '/faqs', undefined, hA);
    assert.equal(faqRes.status, 200);
    assert.ok(Array.isArray(faqRes.data.data));

    const khRes = await reqJson(baseUrl, 'GET', '/knowledge-hub', undefined, hA);
    assert.equal(khRes.status, 200);
    assert.ok(Array.isArray(khRes.data.data));

    const custOnPartnerSupport = await reqJson(
      baseUrl,
      'GET',
      '/delivery-partner/support/tickets',
      undefined,
      { Authorization: `Bearer ${custToken}` }
    );
    assert.equal(custOnPartnerSupport.status, 401);
    passed += 1;
    console.log('✓ 3. FAQ/Knowledge Hub endpoints & customer token isolation on partner support verified');

    // 4. Support attachment security + ticket creation idempotency + conversation replies
    const fakePng = Buffer.from('not-a-valid-png-file-header');
    const badForm = new FormData();
    badForm.append('file', new Blob([fakePng], { type: 'image/png' }), 'bad.png');
    const badUpload = await fetch(`${baseUrl}/delivery-partner/support/attachments`, {
      method: 'POST',
      headers: { ...hA, 'x-tenant-id': 'tenant-blr-01' },
      body: badForm,
    });
    assert.equal(badUpload.status, 400);

    const validPng = Buffer.from([
      0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
      0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
    ]);
    const okForm = new FormData();
    okForm.append('file', new Blob([validPng], { type: 'image/png' }), 'issue.png');
    const okUploadRes = await fetch(`${baseUrl}/delivery-partner/support/attachments`, {
      method: 'POST',
      headers: { ...hA, 'x-tenant-id': 'tenant-blr-01' },
      body: okForm,
    });
    assert.equal(okUploadRes.status, 201);
    const okUploadJson = (await okUploadRes.json()) as any;
    const attachmentObj = okUploadJson.data;
    uploadedFiles.push(attachmentObj.storageKey);

    // Cross-partner attachment download blocked
    const peerDownload = await fetch(
      `${baseUrl}/delivery-partner/support/attachments/${attachmentObj.storageKey}`,
      { headers: { ...hB, 'x-tenant-id': 'tenant-blr-01' } }
    );
    assert.equal(peerDownload.status, 403);

    const createPayload = {
      category: 'PICKUP',
      priority: 'HIGH',
      subject: `Warehouse Loading Issue ${suffix}`,
      description: 'Dock 2 crane unavailable for cement unloading.',
      attachments: [attachmentObj],
      idempotencyKey: `idem-p12-${suffix}`,
    };
    const t1 = await reqJson(baseUrl, 'POST', '/delivery-partner/support/tickets', createPayload, hA);
    assert.equal(t1.status, 201);
    const ticketId = t1.data.data.id;
    createdTicketIds.push(ticketId);
    assert.ok(String(t1.data.data.ticketNumber).startsWith('DPS-'));

    const tDup = await reqJson(baseUrl, 'POST', '/delivery-partner/support/tickets', createPayload, hA);
    assert.equal(tDup.status, 201);
    assert.equal(tDup.data.duplicatePrevented, true);
    assert.equal(tDup.data.data.id, ticketId);

    // Cross-partner ticket view blocked
    assert.equal((await reqJson(baseUrl, 'GET', `/delivery-partner/support/tickets/${ticketId}`, undefined, hB)).status, 403);

    // Reply works while OPEN
    const r1 = await reqJson(
      baseUrl,
      'POST',
      `/delivery-partner/support/tickets/${ticketId}/messages`,
      { message: 'Supervisor arrived now, still awaiting gate clearance.' },
      hA
    );
    assert.equal(r1.status, 201);
    assert.equal(r1.data.data.messages.length, 2);
    passed += 1;
    console.log('✓ 4. Support attachment magic-byte/403 check, ticket idempotency & conversation replies verified');

    // 5. Admin Support Portal sync + RESOLVED reply block
    const admFeed = await reqJson(baseUrl, 'GET', '/company-admin/support-notifications', undefined, hAdm);
    assert.equal(admFeed.status, 200);
    const syncedTicket = admFeed.data.data.tickets.find((t: any) => t.id === ticketId);
    assert.ok(syncedTicket, 'Partner ticket must appear in Admin Support Portal');
    assert.equal(syncedTicket.source, 'DELIVERY_PARTNER');

    const resolvedRes = await reqJson(
      baseUrl,
      'PATCH',
      `/company-admin/tickets/${ticketId}`,
      { status: 'RESOLVED', resolutionNote: 'Dispatched supervisor to clear dock 2.' },
      hAdm
    );
    assert.equal(resolvedRes.status, 200);
    assert.equal(resolvedRes.data.data.status, 'RESOLVED');

    // Partner sees Support notification & cannot reply after RESOLVED
    await new Promise((r) => setTimeout(r, 50));
    const supNotifs = await reqJson(baseUrl, 'GET', '/notifications?type=SUPPORT', undefined, hA);
    assert.ok(
      supNotifs.data.data.items.some((n: any) => n.metadata?.ticketId === ticketId),
      'Partner must receive SUPPORT notification when Admin resolves ticket'
    );

    const blockedReply = await reqJson(
      baseUrl,
      'POST',
      `/delivery-partner/support/tickets/${ticketId}/messages`,
      { message: 'Should fail on resolved ticket' },
      hA
    );
    assert.equal(blockedReply.status, 400);
    passed += 1;
    console.log('✓ 5. Admin Support Portal sync, resolution notification & RESOLVED reply lock verified');

    console.log(`\nALL PHASE 12 BACKEND NOTIFICATIONS & SUPPORT TESTS PASSED (${passed}/5)`);
  } finally {
    if (socketA) socketA.disconnect();
    for (const pid of [partnerAId, partnerBId]) {
      await deliveryPartnerPersistenceService.deleteByIdForTest(pid);
    }
    for (const tid of createdTicketIds) {
      const idx = dbStore.tickets.findIndex((t: any) => t.id === tid);
      if (idx >= 0) dbStore.tickets.splice(idx, 1);
    }
    const attachDir = path.resolve(process.cwd(), 'uploads', 'support-attachments');
    for (const k of uploadedFiles) {
      try {
        const p = path.join(attachDir, k);
        if (fs.existsSync(p)) fs.unlinkSync(p);
      } catch {}
    }
    await app.close();
  }
}

run().catch((err) => {
  console.error('Phase 12 backend verification failed:', err);
  process.exit(1);
});
