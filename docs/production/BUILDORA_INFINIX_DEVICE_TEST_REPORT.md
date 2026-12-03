# BUILDORA 60 — Infinix X670 Real-Device Test Report

> **Date:** 2026-12-03  
> **Device:** `Infinix X670` (`Infinix-X670`, `X670-GL`, `android-arm64`, Android 13 / API 33)  
> **ADB Wireless Target:** `192.168.0.156:44121`  
> **Status:** **COMPLETED AND VERIFIED** (Startup, Staging Live API Home Rendering, CMS Announcement & Hero Banner, Warm Resume & Visual Capture)

---

## 1. Live Device Execution Summary

- **APK Installed:** `mobile/customer-app/build/app/outputs/flutter-apk/app-debug.apk` (`Performing Streamed Install -> Success`)
- **Bootstrap Config Observed in Logcat:**
  `[B60][Bootstrap] Starting BUILDORA 60 in Staging (https://buildora-vl8k.onrender.com/api/v1)`
  *(Confirms physical device no longer defaults to unreachable `10.0.2.2:3000` when `--dart-define` is omitted.)*
- **Cold Launch Time (`am start -W`, Debug APK):** `8,459 ms` (Activity displayed/fully drawn including debug engine init)
- **Warm/Hot Resume Time (`am start -W` after Home key):** `79 ms` (`WaitTime: 83 ms`, `LaunchState: HOT`)

---

## 2. Live Render Backend API Timings Observed on Infinix Phone

All concurrent Home requests succeeded (`HTTP 200`) with **zero timeouts**:

| Endpoint | Request Timestamp | Response Timestamp | Observed Device Roundtrip |
|---|---|---|---|
| `GET /auth/session` | `17:48:50.190` | `17:48:50.631` (`200`) | **`441 ms`** |
| `GET /config/store` | `17:48:52.615` | `17:48:52.963` (`200`) | **`348 ms`** |
| `GET /cart` | `17:48:52.620` | `17:48:53.343` (`200`) | **`723 ms`** |
| `GET /deals` | `17:48:52.616` | `17:48:53.357` (`200`) | **`741 ms`** |
| `GET /new-launches` | `17:48:52.616` | `17:48:53.567` (`200`) | **`951 ms`** |
| `GET /taxonomy` | `17:48:52.615` | `17:48:53.754` (`200`) | **`1,139 ms`** *(pre-deploy Render full JSON)* |
| `GET /products?page=1&limit=24` | `17:48:52.620` | `17:48:53.970` (`200`) | **`1,350 ms`** |

---

## 3. UI & Bug Observations from Physical Device Testing

1. **Confirmed Visual Rendering on Infinix X670 (`screencap` verified):**
   - Location pill: `Bengaluru • 560072`
   - Live Admin `Top Announcement Bar` (`NEW` badge + `"new latest things are upcoming"` + CTA `"Browse Deals ->"` + Dismiss `X`)
   - Live Admin `Homepage Hero Banner` (`EXPRESS 60-MIN` — `"60-Minute Site Delivery Across Bengaluru"`)
   - Quick Categories strip, Explore Categories 2-column grid with counts & images, and `New Launches` section
   - Bottom 5-tab bar (`Home`, `Categories`, `Wishlist`, `Orders`, `Account`)
2. **Real Live Render Finding (`HTTP 500` on `/notifications/unread-count`):**
   - Observed at `17:48:53.561`: `[B60][WARN][HTTP ERR] 500 /notifications/unread-count`. Home Screen stayed unblocked (non-blocking fallback kept count at `0`). Root cause traced to live Render running an older commit before current notification unread-count updates — deploying updated backend should resolve this; re-verify once deployed.
3. **Interactive Flows Not Manually Tapped Over ADB:** Live interactive Razorpay payment sheet checkout and offline/airplane-mode toggle walkthroughs on the device screen remain for manual QA sign-off alongside deployed backend `dealsContent` / `mobile-home` verification.
