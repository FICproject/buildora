# BUILDORA 60 – Delivery Partner Phase 8: Proof of Delivery (POD) Specification

## 1. Audited POD Capabilities in BUILDORA 60
- `ShipmentRecord` (`packages/types/src/index.ts`) natively defines:
  - `deliveryOtp?: string` (4-digit OTP generated server-side during `ensureShipmentForVendorOrder`)
  - `recipientName?: string` (mandatory at handover in `confirmSiteDelivery`)
  - `proofOfDeliveryUrl?: string` (displayed in Customer App, Customer Web, and Admin Portal)
  - `recipientSignature?: string` (supported on `ShipmentRecord`)
  - `deliveryRemarks?: string`
  - `deliveredAt?: string`
- QR delivery verification is **NOT** implemented on backend (`qrSupported: false`).

## 2. POD Capture & Policy Rules
1. **Delivery OTP Verification:** Mandatory whenever `shipment.deliveryOtp` exists (`otpRequired: true`). Verified on backend (`/verify-delivery-otp` and re-validated in `/deliver`) with max `5` attempts.
2. **Recipient / Site Engineer Name:** Mandatory on delivery confirmation (`recipientNameRequired: true`).
3. **Delivery Photo Evidence:** Optional capture via Camera or Gallery (`image_picker`), preview & retake supported in Flutter prior to upload, validated on client and backend (JPG/JPEG/PNG/WEBP/PDF <= 5 MB with magic-byte inspection via `StorageService`). Stored privately under `/api/v1/delivery/assignments/:orderId/pod-evidence/:evidenceId`.
4. **Customer Signature:** Optional drawn signature pad inside Flutter (`CustomPaint` stroke capture -> PNG bytes encoded as `data:image/png;base64,...`), validated <= 512 KB on backend, clear & preview supported.
5. **No Fake Policy Expansion:** Non-mandatory methods (photo/signature) remain optional unless backend configuration specifies otherwise.
