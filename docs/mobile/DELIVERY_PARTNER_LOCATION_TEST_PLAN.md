# BUILDORA 60 – Delivery Partner Phase 9: Location & Map Test Plan

## 1. Backend Verification (`tools/scripts/test-delivery-partner-location.ts`)
1. Unapproved / offline / idle partner without active assignment blocked from `POST /delivery-partner/location` (`403`/`409`).
2. Partner A blocked (`403`) from sending coordinates for Partner B's `vendorOrderId`.
3. Invalid coordinates (`lat: 200`, `(0,0)`) rejected (`400`); monotonic timestamp rejects stale out-of-order `recordedAt` without overwriting newer GPS point; burst rate-limit returns `429`.
4. Valid Partner A GPS update before pickup & during `OUT_FOR_DELIVERY` updates `ShipmentRecord.lastKnownCoordinates` -> authorized Customer `GET /orders/:num/track` sees `liveCoordinates` & `isLiveLocationStale: false`, while unrelated Customer B receives `403`.
5. Admin `GET /company-admin/delivery/live-tracking` returns authorized tenant live deliveries and rejects non-admin Customer/Partner tokens (`403`).
6. Terminal `DELIVERED` / `CANCELLED` stops tracking: `GET /delivery-partner/location/active` returns `trackingAuthorized: false`, further location updates return `409`, and Customer `/track` hides `liveCoordinates`.
7. Multi-vendor splits isolate Partner A coordinates strictly to Split A without affecting Split B.

## 2. Flutter Verification (`mobile/delivery-app/test/features/phase9_live_tracking_test.dart`)
1. Stage-aware destination switching (Warehouse pickup pre-pickup -> Customer destination post-pickup) & missing/invalid coordinate handling without fabricated routes/ETAs.
2. Adaptive throttling & duplicate coordinate suppression (<15m or <min interval skipped cleanly).
3. Permission & GPS failure matrix (granted, denied, forever denied, GPS disabled, background permission denied, permission revoked mid-shift).
4. E2E UI flow: Dashboard -> Live Map card / Detail -> Live Map Screen (`RoutePaths.activeDelivery`), current + pickup + destination markers, GPS accuracy/timestamp panel, external nav button, offline/error fallback, terminal tracking stop, compact `320x568` zero-overflow check, and unauthenticated route guard.
5. Full Phase 1–8 regression (`dart format .`, `flutter analyze`, `flutter test`).
