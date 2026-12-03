# BUILDORA 60 – Delivery Partner Phase 8: Customer Delivery API Mapping

Base Path: `/api/v1/delivery`

## 1. Active Assignment Read Endpoints
- `GET /api/v1/delivery/assignments/active` -> returns partner's currently active assignments including sanitized `delivery`, `deliveryVerification`, `podCapabilities`, and `deliveryIssues`.
- `GET /api/v1/delivery/requests/:id` -> returns full detail for a specific `vendorOrderId` or `orderNumber`.

## 2. Out for Delivery Transition
- `POST /api/v1/delivery/assignments/:orderId/out-for-delivery`
  - Body: `{ vendorOrderId?: string, location?: string, note?: string }`
  - Guards: owner check (`403`), non-cancelled (`409`), pickup must be completed (`PICKED_UP`/`IN_TRANSIT`/`OUT_FOR_DELIVERY`, else `400`), blocks if already `DELIVERED`/`FAILED_DELIVERY` (`409`).
  - Response: `{ success: true, data, request }`

## 3. Customer Delivery OTP Verification
- `POST /api/v1/delivery/assignments/:orderId/verify-delivery-otp`
  - Body: `{ vendorOrderId?: string, otp: string }`
  - Guards: owner check (`403`), non-cancelled (`409`), pickup completed (`400`), retry limit max 5 attempts (`429`), never returns or logs actual `deliveryOtp`.
  - Response: `{ success: true, verified: true, verifiedAt, request }`

## 4. Private Proof of Delivery (POD) Evidence Upload & Retrieval
- `POST /api/v1/delivery/assignments/:orderId/pod-evidence`
  - Multipart field: `file`, optional body field `vendorOrderId`
  - Validation: JPG/JPEG/PNG/WEBP/PDF <= 5 MB with magic-byte verification via `StorageService.uploadPartnerKycDocument`.
  - Response: `{ success: true, data: { id, fileName, mimeType, fileSize, uploadedAt, evidenceUrl } }`
- `GET /api/v1/delivery/assignments/:orderId/pod-evidence/:evidenceId`
  - Auth: Owning `DELIVERY_PARTNER` or authorized `ADMIN` only (`Cache-Control: private, no-store`).

## 5. Complete Site Delivery & POD
- `POST /api/v1/delivery/assignments/:orderId/deliver`
  - Body: `{ vendorOrderId?: string, otp?: string, recipientName: string, proofOfDeliveryUrl?: string, evidenceId?: string, signatureDataUrl?: string, notes?: string, idempotencyKey?: string }`
  - Guards: owner check (`403`), non-cancelled (`409`), pickup completed (`400`), duplicate completion guard (`409` unless exact idempotent retry key matches), mandatory `recipientName` (`400`), OTP verification + retry cap.
  - Response: `{ success: true, data: { orderNumber, invoices }, request }`

## 6. Report Failed Delivery Attempt
- `POST /api/v1/delivery/assignments/:orderId/failed-delivery`
  - Body: `{ vendorOrderId?: string, category: FailedDeliveryCategory, description: string, evidenceIds?: string[], location?: string, idempotencyKey?: string }`
  - Guards: owner check (`403`), non-cancelled (`409`), pickup completed (`400`), not delivered (`409`), duplicate guard (`409`).
  - Response: `{ success: true, issue, data, request }`
