# BUILDORA 60 – Delivery Partner Phase 8: Customer Delivery Feature Mapping

Grounded in audit of `services/backend/api`, `apps/customer-web`, `mobile/customer-app`, `apps/company-admin-web`, and `mobile/delivery-app`.

## 1. Feature Mapping Matrix

| Requirement | Backend Source of Truth | Flutter Delivery App (`mobile/delivery-app`) |
| --- | --- | --- |
| Active Delivery Screen | `GET /api/v1/delivery/assignments/active` & `GET /api/v1/delivery/requests/:id` | `DeliveryCompletionScreen` (`RoutePaths.deliveryCompletion`) & `DeliveryRequestDetailScreen` |
| Assigned Multi-Vendor Fulfilment Isolation | One `VendorOrder` + `ShipmentRecord` per `vendorOrderId`; unrelated splits hidden from assignment payload | Scopes UI strictly to `vendorOrderId` and `shipmentId` |
| Out for Delivery Transition | `POST /api/v1/delivery/assignments/:orderId/out-for-delivery` -> `fulfilmentLifecycleService.updateShipmentTransitStatus` | Action button on `DeliveryCompletionScreen` when picked up |
| Customer Destination Navigation | `order.deliveryAddress` / `vo.deliveryAddress` (`address`, `area`, `city`, `pincode`, optional `latitude`/`longitude`) | `PickupNavigationService.buildNavigationUri` + `url_launcher` external maps (fallback to formatted address if coords missing; zero continuous GPS) |
| Customer Authorized Contact | Exposed only to owning `partnerId` (`delivery.contactName`, `delivery.maskedPhone`, `delivery.contactPhone`, `delivery.instructions`) | `tel:` launch via `url_launcher` only when assigned owner has verified number; never cached in local storage |
| Customer Delivery Verification (OTP) | Existing 4-digit `shipment.deliveryOtp` checked server-side in `confirmSiteDelivery` + hardened pre-verify endpoint `POST /verify-delivery-otp` | OTP entry card with 4-digit validation via backend only; zero client-side OTP generation or local validation |
| Customer QR Verification | **Not configured** in Customer App/Web or Backend (`qrSupported: false`) | UI discloses QR verification is unsupported; never simulates QR validation |
| Proof of Delivery (POD) | `ShipmentRecord.recipientName` (mandatory), `proofOfDeliveryUrl` (private evidence API), `recipientSignature` (optional drawn PNG signature), `deliveryRemarks` | Recipient Name field + optional Camera/Gallery photo (`ImagePicker` + 5 MB / JPG/PNG/WEBP validation) + interactive signature pad with clear/preview |
| Failed Delivery & Exception Reporting | `ShipmentStatus = 'FAILED_DELIVERY'`, `VendorOrderStatus = 'FAILED_ATTEMPT'`, Admin exception `DELIVERY_FAILED` + `PlatformSupportTicketModel` | `FailedDeliverySheet` (`CUSTOMER_UNAVAILABLE`, `CUSTOMER_NOT_REACHABLE`, `INCORRECT_ADDRESS`, `CUSTOMER_REFUSED`, `LOCATION_INACCESSIBLE`, `VERIFICATION_FAILED`, `PACKAGE_DAMAGED`, `OTHER_ISSUE`) + optional evidence |
| Real-Time & Notification Sync | `realtimeBus` (`order.status.updated`, `delivery.assignment.updated`) + `platformNotificationService` | Authenticated `/realtime` Socket.IO listener + reconnect full refresh |
