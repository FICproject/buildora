# BUILDORA 60 – Vehicle Eligibility Rules

Implemented in `VehicleEligibilityService.evaluatePartnerEligibility()` (`services/backend/api/src/modules/delivery/services/vehicle-eligibility.service.ts`) and enforced on:
- Automatic ranked candidate selection (`rankEligiblePartners`)
- Partner request feed filtering (`GET /api/v1/delivery/requests`)
- Partner request acceptance (`POST /api/v1/delivery/assignments/:orderId/accept`)
- Admin manual assignment (`POST /api/v1/company-admin/delivery/assign`)

## Mandatory Eligibility Checks
1. **Partner Account & KYC Status**: `partner.status` must be `APPROVED` or `ACTIVE`, and `partner.kycStatus` must be `APPROVED` or `VERIFIED`.
2. **Driving Licence Validity**: `partner.drivingLicence.expiryDate` must be present and strictly in the future (`> today UTC`).
3. **Vehicle Documents**: When KYC documents are present, `VEHICLE_RC` and `INSURANCE` must have `verificationStatus === 'APPROVED'`.
4. **Active Vehicle Type**: Vehicle code must normalize to one of the 6 supported types, have a `registrationNumber`, and have `config.isActive === true`.
5. **Load Weight & Manual Review**:
   - If `load.requiresManualReview` is true (missing product weight), automatic dispatch pauses at `PENDING_ASSIGNMENT`.
   - `load.totalWeightKg` must not exceed `effectiveMaxWeightKg` (lower of `legalMaxWeightKg`, Admin `maxWeightKg`, and vehicle RC `maxWeightKg`).
6. **Cargo Dimensions & Package Count**:
   - `maxItemLengthCm`, `maxItemWidthCm`, `maxItemHeightCm` must fit within `config.maxLengthCm × maxWidthCm × maxHeightCm`.
   - `load.packageCount` must not exceed `config.maxPackageCount` (when configured).
7. **Category Compatibility**: When `config.supportedCategories` is non-empty, all order categories must be supported.
8. **Active Workload & Ranking**: Partners with active deliveries are excluded from new offers; eligible partners are ranked by `suitabilityScore` (capacity fit), Haversine distance to pickup warehouse, active workload, and fair rotation (`lastAssignedAt`).
