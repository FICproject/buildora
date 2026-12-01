import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { PlatformNotificationModel } from '../../services/backend/api/src/database/platform-persistence.service';
import { VendorMongoModel } from '../../services/backend/api/src/modules/vendors/services/vendor-persistence.service';
import { vendorRecords } from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { platformNotificationService } from '../../services/backend/api/src/modules/notifications/platform-notification.service';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Vendor Notification E2E Assertion failed: ${msg}`);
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

async function main() {
  const createdVendorIds: string[] = [];
  const createdNotificationIds: string[] = [];
  const app = await NestFactory.create(AppModule, { logger: false });
  const port = 3099;
  await app.listen(port);
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  try {
    const ts = Date.now();
    // 1. Create Vendor A & Vendor B via registration step1
    const v1Step1 = await apiJson(baseUrl, '/vendor/registration/step1', {
      method: 'POST',
      body: {
        ownerName: 'Notif Test Vendor A',
        email: `notif-vendor-a-${ts}@buildora-test.in`,
        phone: '9876501111',
        password: 'Password@2026',
        confirmPassword: 'Password@2026',
      },
    });
    assert(v1Step1.ok && v1Step1.data?.vendorId && v1Step1.data?.token, 'Vendor A created');
    const v1Id: string = v1Step1.data.vendorId;
    const v1Token: string = v1Step1.data.token;
    createdVendorIds.push(v1Id);

    const v2Step1 = await apiJson(baseUrl, '/vendor/registration/step1', {
      method: 'POST',
      body: {
        ownerName: 'Notif Test Vendor B',
        email: `notif-vendor-b-${ts}@buildora-test.in`,
        phone: '9876502222',
        password: 'Password@2026',
        confirmPassword: 'Password@2026',
      },
    });
    assert(v2Step1.ok && v2Step1.data?.vendorId && v2Step1.data?.token, 'Vendor B created');
    const v2Id: string = v2Step1.data.vendorId;
    const v2Token: string = v2Step1.data.token;
    createdVendorIds.push(v2Id);

    // 2. Dispatch ORDER, STOCK, SETTLEMENT notifications for Vendor A and 1 ORDER notification for Vendor B
    const nOrder = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: v1Id,
      type: 'ORDER',
      title: 'New Order Assigned',
      message: 'Order #ORD-TEST-001 placed for Cement.',
    });
    createdNotificationIds.push(nOrder.id);

    const nStock = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: v1Id,
      type: 'STOCK',
      title: 'Low Stock Alert',
      message: 'UltraTech 50kg below threshold.',
    });
    createdNotificationIds.push(nStock.id);

    const nSettlement = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: v1Id,
      type: 'SETTLEMENT',
      title: 'Settlement Processed',
      message: 'Payout of Rs 45,000 settled.',
    });
    createdNotificationIds.push(nSettlement.id);

    const nVendorB = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: v2Id,
      type: 'ORDER',
      title: 'Vendor B Order',
      message: 'Order #ORD-B-001 placed.',
    });
    createdNotificationIds.push(nVendorB.id);

    // 3. Initial list & filters (category + readStatus + combined)
    const initialFeed = await apiJson(baseUrl, '/vendor/notifications', { token: v1Token });
    assert(initialFeed.ok, 'Initial feed fetch succeeded');
    assert(initialFeed.data.totalCount === 3, `Expected 3 total, got ${initialFeed.data.totalCount}`);
    assert(initialFeed.data.unreadCount === 3, `Expected 3 unread, got ${initialFeed.data.unreadCount}`);
    assert(initialFeed.data.readCount === 0, `Expected 0 read, got ${initialFeed.data.readCount}`);

    const orderOnly = await apiJson(baseUrl, '/vendor/notifications?type=ORDER&readStatus=UNREAD', {
      token: v1Token,
    });
    assert(orderOnly.ok && orderOnly.data.data.length === 1, 'Combined type=ORDER&readStatus=UNREAD filter works');
    assert(orderOnly.data.unreadCount === 3, 'Filtered query still returns total active unreadCount');

    const stockOnly = await apiJson(baseUrl, '/vendor/notifications?type=STOCK', { token: v1Token });
    assert(stockOnly.ok && stockOnly.data.data.length === 1, 'type=STOCK filter works');

    // 4. Cross-vendor authorization guard (Vendor B cannot read/clear Vendor A notifications)
    const crossRead = await apiJson(baseUrl, `/vendor/notifications/${nOrder.id}/read`, {
      method: 'PATCH',
      token: v2Token,
    });
    assert(crossRead.status === 403, `Expected 403 on cross-vendor mark-read, got ${crossRead.status}`);

    const crossDelete = await apiJson(baseUrl, `/vendor/notifications/${nOrder.id}`, {
      method: 'DELETE',
      token: v2Token,
    });
    assert(crossDelete.status === 403, `Expected 403 on cross-vendor clear, got ${crossDelete.status}`);

    // 5. Mark single notification as read (ORDER)
    const markOneRes = await apiJson(baseUrl, `/vendor/notifications/${nOrder.id}/read`, {
      method: 'PATCH',
      token: v1Token,
    });
    assert(markOneRes.ok, 'Single mark-read succeeded');
    assert(markOneRes.data.unreadCount === 2, `Expected unreadCount=2 after 1 mark-read, got ${markOneRes.data.unreadCount}`);
    assert(markOneRes.data.readCount === 1, `Expected readCount=1 after 1 mark-read, got ${markOneRes.data.readCount}`);
    assert(markOneRes.data.notification?.read === true && markOneRes.data.notification?.isRead === true, 'Notification marked read=true & isRead=true');
    assert(Boolean(markOneRes.data.notification?.readAt), 'readAt timestamp recorded');

    const readFilter = await apiJson(baseUrl, '/vendor/notifications?readStatus=READ', { token: v1Token });
    assert(readFilter.ok && readFilter.data.data.length === 1 && readFilter.data.data[0].id === nOrder.id, 'readStatus=READ filter returns only read notification');

    // 6. Clear Read Notifications (must ONLY clear nOrder, leaving nStock & nSettlement intact + unread)
    const clearReadRes = await apiJson(baseUrl, '/vendor/notifications/clear-read', {
      method: 'DELETE',
      token: v1Token,
    });
    assert(clearReadRes.ok, 'clear-read succeeded');
    assert(clearReadRes.data.clearedCount === 1, `Expected clearedCount=1, got ${clearReadRes.data.clearedCount}`);
    assert(clearReadRes.data.unreadCount === 2, `Expected unreadCount=2 preserved after clear-read, got ${clearReadRes.data.unreadCount}`);
    assert(clearReadRes.data.totalCount === 2, `Expected totalCount=2 preserved after clear-read, got ${clearReadRes.data.totalCount}`);

    // Verify soft-archival in MongoDB (record NOT deleted from DB)
    const archivedDoc: any = await PlatformNotificationModel.findOne({ id: nOrder.id }).lean();
    assert(Boolean(archivedDoc), 'Cleared notification still exists in MongoDB');
    assert(archivedDoc.isCleared === true && Boolean(archivedDoc.archivedAt), 'Cleared notification marked isCleared=true with archivedAt in MongoDB');

    // 7. Mark All as Read -> sets unreadCount=0 for Vendor A only
    const markAllRes = await apiJson(baseUrl, '/vendor/notifications/read-all', {
      method: 'PATCH',
      token: v1Token,
    });
    assert(markAllRes.ok, 'read-all succeeded');
    assert(markAllRes.data.unreadCount === 0, `Expected unreadCount=0 after read-all, got ${markAllRes.data.unreadCount}`);
    assert(markAllRes.data.readCount === 2, `Expected readCount=2 after read-all, got ${markAllRes.data.readCount}`);

    // Confirm Vendor B still has 1 unread notification untouched
    const v2FeedAfterMarkAll = await apiJson(baseUrl, '/vendor/notifications', { token: v2Token });
    assert(v2FeedAfterMarkAll.ok && v2FeedAfterMarkAll.data.unreadCount === 1, 'Vendor B unreadCount unaffected by Vendor A mark-all-read');

    // 8. Incoming new notification after read-all must start unread and increment count
    const nIncoming = await platformNotificationService.dispatch({
      recipientRole: 'VENDOR',
      recipientId: v1Id,
      type: 'ORDER',
      title: 'Incoming Urgent Order',
      message: 'New dispatch arrived after read-all.',
    });
    createdNotificationIds.push(nIncoming.id);

    const feedWithIncoming = await apiJson(baseUrl, '/vendor/notifications', { token: v1Token });
    assert(feedWithIncoming.ok && feedWithIncoming.data.unreadCount === 1, 'New incoming notification arrives unread (unreadCount=1)');
    assert(feedWithIncoming.data.totalCount === 3, 'totalCount reflects 2 read + 1 new unread');

    // 9. Clear individual notification (nIncoming)
    const clearOneRes = await apiJson(baseUrl, `/vendor/notifications/${nIncoming.id}`, {
      method: 'DELETE',
      token: v1Token,
    });
    assert(clearOneRes.ok && clearOneRes.data.success === true && clearOneRes.data.id === nIncoming.id, 'Individual clear notification succeeded');
    assert(clearOneRes.data.unreadCount === 0 && clearOneRes.data.totalCount === 2, 'Individual clear updated counts accurately');

    const incomingDbDoc: any = await PlatformNotificationModel.findOne({ id: nIncoming.id }).lean();
    assert(Boolean(incomingDbDoc) && incomingDbDoc.isCleared === true, 'Individually cleared notification soft-archived in MongoDB');

    // 10. Clear All Notifications -> removes remaining 2 active notifications for Vendor A while keeping DB records & Vendor B intact
    const clearAllRes = await apiJson(baseUrl, '/vendor/notifications/clear-all', {
      method: 'DELETE',
      token: v1Token,
    });
    assert(clearAllRes.ok && clearAllRes.data.clearedCount === 2, `Expected clear-all clearedCount=2, got ${clearAllRes.data.clearedCount}`);
    assert(clearAllRes.data.totalCount === 0 && clearAllRes.data.unreadCount === 0, 'After clear-all, Vendor A active feed is empty');

    // Re-fetch with a fresh session-like GET request to confirm persistence
    const afterRefetch = await apiJson(baseUrl, '/vendor/notifications', { token: v1Token });
    assert(afterRefetch.ok && afterRefetch.data.data.length === 0 && afterRefetch.data.unreadCount === 0, 'Cleared state persists on fresh fetch');

    // Vendor B feed still has 1 notification
    const v2FeedFinal = await apiJson(baseUrl, '/vendor/notifications', { token: v2Token });
    assert(v2FeedFinal.ok && v2FeedFinal.data.totalCount === 1 && v2FeedFinal.data.unreadCount === 1, 'Vendor B notifications completely isolated and intact');

    console.log('✅ All Vendor Notification Read & Clear E2E checks passed!');
  } finally {
    // Clean up ONLY synthetic test fixtures created by this test script
    for (const id of createdNotificationIds) {
      await PlatformNotificationModel.deleteOne({ id }).catch(() => {});
    }
    for (const vid of createdVendorIds) {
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
