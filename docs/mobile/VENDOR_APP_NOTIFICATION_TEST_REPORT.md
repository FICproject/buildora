# BUILDORA 60 Vendor Mobile App — Notifications & Realtime Test Report (Phase 13)

## 1. Mandatory 22-Scenario Verification Matrix

1. `PushNotificationService` initializes safely when native Firebase config files are absent (`PushServiceStatus.unconfigured`) without crashing startup.
2. Device token registration calls `POST /api/v1/notifications/device-token` with `platform` & `token` and prevents duplicate token entries per `(tenantId, role, recipientId, tokenHash)`.
3. Device token refresh updates backend registration when active push token changes.
4. Foreground notification messages surface cleanly via `PushNotificationService.onForegroundMessage`.
5. Background notification tap messages route cleanly through `PushNotificationService.onMessageOpenedApp`.
6. Terminated app launch notification payload resolves initial deep link safely after session verification.
7. Notification feed loads from `GET /api/v1/notifications` with search, category filter, read filter (`ALL`/`UNREAD`/`READ`), and pagination (`meta.hasMore`).
8. Read/unread status and unread count badges sync on single mark-read and mark-all-read actions.
9. Notification preferences (`GET`/`PUT /api/v1/notifications/preferences`) reflect backend-confirmed toggles and lock `mandatoryFields` (`inApp`, critical business/security alerts).
10. New customer orders dispatch `ORDER` notifications strictly to the target vendor split (`vendorId`).
11. Product approval, rejection, and suspension dispatch `PRODUCT` notifications with reason metadata.
12. Inventory adjustments dispatch `STOCK` low-stock and out-of-stock notifications using configured backend `lowStockThreshold` and `dedupKey`.
13. Warehouse creation/status/verification dispatches `WAREHOUSE` notifications strictly to the owning vendor.
14. Settlement/payment events dispatch `SETTLEMENT` / `PAYMENT` notifications without bank account numbers or fabricated amounts.
15. Multi-vendor order notifications remain isolated per suborder `vendorId`.
16. Cross-vendor & unauthorized access blocked (`403` / `404` on `GET /api/v1/notifications/:id`, `PATCH /:id/read`, `DELETE /:id`).
17. Socket.IO reconnects deduplicate domain & `notification.created` events cleanly without duplicate inbox alerts.
18. Mark-read / clear actions remain synchronized between Vendor Website and Vendor Mobile App via shared `PlatformNotificationService`.
19. Admin Portal approvals, rejections, returns, and support ticket replies reach the target Vendor.
20. Sanitization strips raw bank account numbers, tokens, OTPs, and full customer phone numbers from notification metadata.
21. Expired or unavailable referenced resources during tap deep-linking are handled gracefully without navigating to broken screens.
22. Missing optional notification fields (null `actionUrl`, missing `metadata`, empty message) never crash models or widgets.

## 2. Execution Results

### Backend Verification (`services/backend/api`)

1. **Phase 11 & 12 Backend Regression Verification**:
   - `verify_phase11_backend.ts` -> `PHASE11_BACKEND_VERIFICATION_PASSED` (exit code `0`)
   - `verify_phase12_backend.ts` -> `PHASE12_BACKEND_VERIFICATION_PASSED` (exit code `0`)

2. **Phase 13 Notifications & Push Verification (`verify_phase13_backend.ts`)**:
   - Command: `npx tsx "C:/Users/moort/.gemini/antigravity/brain/1899cd6b-1c1c-48e6-b66a-ba68278b5c69/scratch/verify_phase13_backend.ts"`
   - Result: `PHASE13_BACKEND_VERIFICATION_PASSED` (exit code `0`)
   - Verified behaviors:
     - `POST /api/v1/notifications/device-token` deduplication (`reg1.data.id === reg2.data.id`) and `fcmServerConfigured` reporting.
     - `PlatformNotificationService.dispatch` PII & secret stripping (`accountNumber` & `otp` removed, `customerPhone` masked `•••• 3210`) + `dedupKey` deduplication.
     - Category dispatching & filtering (`ORDER`, `PRODUCT`, `SETTLEMENT`, and `WAREHOUSE` generated on `VendorController.createWarehouse`).
     - Cross-vendor isolation (`ForbiddenException` on `getById`, `NotFoundException` on `markRead`).
     - Mark-read, unread-count sync, and soft-clear read (`clearRead`).
     - Preferences persistence (`stockAlerts`, `warehouseUpdates`, `promotions`) preserving `mandatoryFields: ['inApp']` (`inApp: true`).
     - `DELETE /api/v1/notifications/device-token` logout cleanup (`deactivatedCount: 1`).
   - Scope note: Executed programmatically against in-memory persistence (`DatabaseService` warning printed because live MongoDB URI is unset in harness).

3. **TypeScript Compiler Check**:
   - Command: `npx tsc --noEmit`
   - Result: `TSC_EXIT=0` (exit code `0`, zero errors).

### Flutter Mobile App Verification (`mobile/vendor-app`)

1. **Formatting Check**:
   - Command: `dart format .`
   - Result: `Formatted 199 files (9 changed) in 0.83 seconds.` (exit code `0`)

2. **Static Analysis**:
   - Command: `flutter analyze`
   - Result: `No issues found! (ran in 21.5s)` (exit code `0`)

3. **Targeted Phase 13 Test Suite (`test/features/notifications/notifications_realtime_workflow_test.dart`)**:
   - Command: `flutter test test/features/notifications --reporter expanded`
   - Result: `6` / `6` passed (`All tests passed!`, exit code `0`):
     - `Phase 13 Models, Safe Parsing & Socket Dedup handles missing fields safely and infers WAREHOUSE/FINANCE categories`
     - `Phase 13 Models, Safe Parsing & Socket Dedup SocketService deduplicates nested notification.created payloads cleanly`
     - `Phase 13 API Service, Ownership Deep-Link Guard & Push Token Sync sends X-Portal VENDOR header, registers/deregisters FCM token, and blocks expired deep links`
     - `Phase 13 API Service, Ownership Deep-Link Guard & Push Token Sync controller reacts to Socket.IO & Push token refresh streams cleanly`
     - `Phase 13 Widget & Navigation Tests Notification Centre groups by Today/Earlier, supports Details & Preferences navigation`
     - `Phase 13 Widget & Navigation Tests AuthSessionNotifier registers push token on login and deregisters on signOut`
   - Scope note: Uses mocked `NotificationsRepository`, `AuthRepository`, `PushNotificationService`, and `Dio` test doubles rather than a live Firebase project.

4. **Full Flutter Regression Suite (Phases 1–13)**:
   - Command: `flutter test`
   - Result: `149` / `149` passed (`All tests passed!`, exit code `0`, zero failures/skips).
