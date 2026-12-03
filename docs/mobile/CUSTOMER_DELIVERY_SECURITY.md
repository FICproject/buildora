# BUILDORA 60 – Delivery Partner Phase 8: Customer Delivery Security Specification

1. **JWT Identity & Strict Ownership:** `DeliveryController` derives actor identity solely from verified Delivery Partner / Admin JWT tokens (`resolveAuthorizedDeliveryActor`) and verifies `shipment.partnerId === actor.id` on `/out-for-delivery`, `/verify-delivery-otp`, `/pod-evidence`, `/deliver`, and `/failed-delivery`. Partner A receives `403 Forbidden` when acting on Partner B's assignment or any unassigned order.
2. **Precondition & Lifecycle Guards:**
   - Pre-pickup assignments (`ASSIGNED`, `READY_FOR_PICKUP`) are rejected (`400 BadRequest`) on delivery transitions.
   - Cancelled/rejected orders reject all Phase 8 mutations (`409 Conflict`).
   - Duplicate non-idempotent `/deliver` calls on already `DELIVERED` / `COMPLETED` orders fail with `409 Conflict`.
3. **OTP Confidentiality & Anti-Brute-Force:**
   - 4-digit `deliveryOtp` is never generated client-side, never returned in any `/delivery/*` API response, and never written to debug logs.
   - `/verify-delivery-otp` and `/deliver` enforce server-side `MAX_OTP_ATTEMPTS = 5`, returning `429 Too Many Requests` when exceeded and flagging Admin intervention.
4. **Private POD Storage & Upload Hardening:**
   - POD evidence uploads validate MIME type, magic bytes, and 5 MB max file size via `StorageService.uploadPartnerKycDocument`.
   - Signature base64 PNG payloads are verified for valid PNG prefix and capped at 512 KB.
   - POD files are served only through authenticated `GET /assignments/:orderId/pod-evidence/:evidenceId` with `Cache-Control: private, no-store`.
5. **Customer Privacy:** Customer contact phone & exact street address are exposed only after assignment ownership is confirmed (`isAssignedToPartner`) and are never persisted in insecure plaintext SharedPreferences or public storage.
