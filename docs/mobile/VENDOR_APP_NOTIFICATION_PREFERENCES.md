# BUILDORA 60 Vendor Mobile App — Notification Preferences Specification (Phase 13)

## 1. Backend Preference Schema (`NotificationPreferenceRecord`)
Persisted per `(tenantId, role: 'VENDOR', userId: vendor.id)` in `PlatformNotificationPrefModel`:

| Field | Scope | Mutable by Vendor | Description |
| :--- | :--- | :--- | :--- |
| `inApp` | Channel | **Mandatory (`true`)** for Vendor | Core in-app inbox delivery; locked by `mandatoryFields` so critical business & compliance notifications cannot be suppressed |
| `push` | Channel | Mutable | Push notification dispatch opt-in (effective once Firebase/FCM credentials are configured) |
| `email` | Channel | Mutable | Email notifications via configured SendGrid / Resend SMTP providers |
| `sms` | Channel | Mutable | SMS alerts via configured Twilio / MSG91 providers |
| `orderUpdates` | Category | Mutable (mandatory critical security alerts preserved) | New customer orders, cancellations, fulfilment status updates |
| `productUpdates` | Category | Mutable | Product submission, Admin approval, rejection, and suspension alerts |
| `stockAlerts` | Category | Mutable | Low-stock and out-of-stock warehouse inventory warnings |
| `warehouseUpdates` | Category | Mutable | Warehouse verification, dispatch hub activation/deactivation |
| `settlementUpdates` / `paymentUpdates` | Category | Mutable | Payout initiated, processed, completed, failed, and payment updates |
| `supportUpdates` | Category | Mutable | Support ticket creation and Admin/Support responses |
| `announcements` | Category | Mutable | Platform announcements and system maintenance notices |
| `promotions` | Category | Mutable | Optional promotional/campaign updates (defaults `false`) |

## 2. Operating System Permission & FCM Readiness
- On Android 13+ (API 33+), `AndroidManifest.xml` declares `android.permission.POST_NOTIFICATIONS`.
- `VendorNotificationPreferencesScreen` surfaces `PushServiceStatus` (`unconfigured` / `permissionDenied` / `ready`) honestly without displaying simulated push tokens.
