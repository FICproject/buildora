# BUILDORA 60 – Delivery Partner Phase 9: GPS & Background Tracking Specification

## 1. Permission & Lifecycle Policy
- **When Permission Is Requested:** Only when inspecting readiness to go Online (Phase 5) or starting Live Map / active delivery tracking (Phase 9) with clear rationale banners before requesting OS permissions.
- **Android Manifest Permissions (`android/app/src/main/AndroidManifest.xml`):**
  - `ACCESS_COARSE_LOCATION` & `ACCESS_FINE_LOCATION`
  - `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION` (invoked only during active delivery assignments when authorized by the partner).
- **iOS `Info.plist` Usage Descriptions (`ios/Runner/Info.plist`):**
  - `NSLocationWhenInUseUsageDescription`
  - `NSLocationAlwaysAndWhenInUseUsageDescription`

## 2. Adaptive Update Frequency & Battery Optimization
- **Stationary / Low Battery / Distance Filter:** Uses `Geolocator` `distanceFilter: 25` meters and balanced `LocationAccuracy.high` while `PICKED_UP`/`OUT_FOR_DELIVERY` (or `LocationAccuracy.medium` with `distanceFilter: 50` meters when `ASSIGNED`).
- **Network Debouncing & Monotonic Ordering:**
  - Minimum upload interval enforced client-side (`>= 5s` unless significant displacement) and rate-limited server-side (`>= 2s`, returning `429` or throttle status on rapid spam).
  - Duplicate coordinate uploads (`< 15m` change within interval and unchanged status) are skipped client-side.
  - Every coordinate payload carries client UTC `recordedAt` ISO timestamp; backend rejects out-of-order timestamps older than `shipment.lastLocationUpdatedAt`.
- **Automatic Termination:** Streams, timers, and background location subscriptions stop immediately upon `DELIVERED`, `FAILED_DELIVERY`, `CANCELLED`, partner going `OFFLINE`, permission revocation, or logout.
