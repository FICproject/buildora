# BUILDORA 60 – Vehicle Capacity Configuration

## Overview
Vehicle capacity and load limits are centrally managed in `services/backend/api/src/modules/delivery/services/vehicle-eligibility.service.ts` (`VehicleEligibilityService`, MongoDB collection `vehicle_capacity_configs`).

## Supported Vehicle Types (6)

| Code | Display Label | Default Max Weight (kg) | Legal Max Ceiling (kg) | Max Cargo Dimensions (L×W×H cm) | Default Max Packages |
|---|---|---:|---:|---|---:|
| `TWO_WHEELER` | Two Wheeler | 25 | 25 | 45 × 35 × 35 | 4 |
| `MINI_TRUCK` | Three Wheeler / Cargo Auto | 450 | 500 | 150 × 120 × 110 | 20 |
| `TATA_ACE` | Tata Ace / Mini Truck | 750 | 1,000 | 210 × 140 × 130 | 40 |
| `PICKUP_VEHICLE` | Pickup Truck | 1,250 | 1,500 | 250 × 160 × 140 | 60 |
| `LIGHT_COMMERCIAL_VEHICLE` | Light Commercial Vehicle | 3,500 | 4,000 | 420 × 190 × 180 | 120 |
| `HEAVY_GOODS_VEHICLE` | Heavy Commercial Vehicle | 10,000 | 16,000 | 650 × 230 × 220 | 400 |

## Lower-Of Safety Rule
For every delivery partner, effective capacity is strictly:
`effectiveMaxWeightKg = Math.min(config.legalMaxWeightKg, config.maxWeightKg, partner.vehicleDetails.maxWeightKg || config.maxWeightKg)`

## Admin Configuration & Audit History
- Admin can view and edit all 6 vehicle configurations in **Company Admin Portal → Delivery & Dispatch → Vehicle & Assignment Configuration** (`GET /api/v1/company-admin/delivery/vehicle-configs`, `PATCH /api/v1/company-admin/delivery/vehicle-configs/:code`).
- Any update where `maxWeightKg > legalMaxWeightKg` is rejected with `400 Bad Request`.
- Every update appends a timestamped `history` entry (`updatedAt`, `updatedBy`, `summary`) and emits an Admin audit log (`VEHICLE_CAPACITY_CONFIG_UPDATED`).
