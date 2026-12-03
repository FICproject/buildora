# BUILDORA 60 – Delivery Partner Phase 8: Customer Delivery Workflow

1. **Prerequisite Check (`PICKED_UP`):** Partner can open Customer Delivery (`RoutePaths.deliveryCompletion`) only for an accepted assignment owned by the authenticated partner where Vendor Pickup is already completed (`PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`, or already terminal `DELIVERED` / `FAILED_DELIVERY`).
2. **Start Customer Transit (`OUT_FOR_DELIVERY`):**
   - Partner taps **Start Delivery / Out for Delivery** -> `POST /api/v1/delivery/assignments/:orderId/out-for-delivery`.
   - Backend sets `shipment.status = 'OUT_FOR_DELIVERY'`, `vo.status = 'OUT_FOR_DELIVERY'`, notifies customer (`platformNotificationService.dispatch`) so the 4-digit Site Handover OTP becomes visible in Customer App / Customer Web Order Tracking (`orders.controller.ts` stage gate), and broadcasts real-time updates.
3. **Navigate & Arrive at Customer Site:**
   - Partner launches external Maps via `url_launcher` with verified backend `delivery.latitude`/`longitude`, or formatted customer delivery address when coordinates are absent.
   - No continuous background GPS tracking is activated in Phase 8.
4. **Authorized Customer Contact:**
   - Partner views authorized delivery instructions, recipient name, masked phone, and `Call Customer` (`tel:` launcher) only while assigned.
5. **Customer Delivery Verification (OTP):**
   - Customer shares their 4-digit Site Handover OTP shown in Customer App / Customer Web.
   - Partner submits the OTP to `POST /api/v1/delivery/assignments/:orderId/verify-delivery-otp`.
   - Backend enforces assignment ownership, active non-cancelled state, pickup completion, and max 5 retry attempts (`deliveryOtpAttempts`) without exposing the raw OTP in responses or logs.
6. **Proof of Delivery (POD) & Handover:**
   - Partner enters mandatory **Recipient / Site Engineer Name**.
   - Partner may capture/preview/retake a **Delivery Photo** (validated client & server side: JPG/JPEG/PNG/WEBP/PDF <= 5 MB via `StorageService`) and/or capture a **Customer Signature** (clearable canvas encoded cleanly as PNG data URL).
7. **Confirm Delivery:**
   - Partner reviews handover summary and confirms -> `POST /api/v1/delivery/assignments/:orderId/deliver` with `idempotencyKey`.
   - Backend executes `fulfilmentLifecycleService.confirmSiteDelivery`, marks shipment & split `DELIVERED`, closes COD payment if applicable, generates GST Tax Invoice, accrues vendor settlement, updates master order (`DELIVERED` or `PARTIALLY_DELIVERED`), and broadcasts Socket.IO + notifications to Customer, Vendor, Admin, and Delivery Partner.
8. **Failed Delivery Path:**
   - If handover cannot complete, partner submits `POST /api/v1/delivery/assignments/:orderId/failed-delivery` with category, details, and optional photo evidence.
   - Backend logs ticket + marks shipment `FAILED_DELIVERY` & split `FAILED_ATTEMPT` for Admin exception handling (`detectOrderExceptions`) without auto-cancelling or auto-rescheduling the order.
