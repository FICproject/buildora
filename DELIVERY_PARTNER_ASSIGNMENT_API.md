# BUILDORA 60 – Delivery Partner Assignment API

## Company Admin Endpoints (`company-admin.controller.ts`)
- `GET /api/v1/company-admin/delivery/vehicle-configs`
  Returns all 6 vehicle configurations (`vehicle_capacity_configs`) plus live partner fleet counts (`total`, `approved`, `online`) per vehicle code.
- `PATCH /api/v1/company-admin/delivery/vehicle-configs/:code`
  Updates `maxWeightKg` (validated `<= legalMaxWeightKg`), `maxLengthCm`, `maxWidthCm`, `maxHeightCm`, `maxPackageCount`, `supportedCategories`, and `isActive`. Logs an audit entry and emits `vehicle_config.updated`.
- `GET /api/v1/company-admin/delivery/assignments-overview`
  Returns enriched `dispatch_offers` (with `assignmentState`, `loadSummary`, `attemptCount`, `rejectedBy`, `assignmentHistory`, `requiresManualReview`), registered partner compliance summaries (`kycStatus`, `drivingLicenceExpired`, `rcApproved`, `insuranceApproved`, `availabilityStatus`), and vehicle configs.
- `POST /api/v1/company-admin/delivery/assign`
  Supports both registered `DeliveryPartnerProfileRecord` riders and fleet partners. Runs `vehicleEligibilityService.evaluatePartnerEligibility()` and `deliveryDispatchOfferService.withClaimLock()` before assigning.

## Delivery Partner Endpoints (`delivery.controller.ts`)
- `GET /api/v1/delivery/requests`
  Returns pending requests targeted to the partner (`currentTargetPartnerId` / `REQUEST_SENT`) that pass `evaluatePartnerEligibility()`, plus accepted, rejected, expired, and cancelled lists.
- `POST /api/v1/delivery/assignments/:orderId/accept`
  Atomically locks via `withClaimLock(vendorOrderId)`, re-validates `evaluatePartnerEligibility()`, verifies sequential target ownership, assigns shipment, marks partner `BUSY`, and updates `lastAssignedAt`.
- `POST /api/v1/delivery/assignments/:orderId/reject`
  Records rejection reason and triggers `advanceToNextEligiblePartner()` to dispatch to the next ranked candidate (or escalate to `NO_PARTNER_AVAILABLE`).
