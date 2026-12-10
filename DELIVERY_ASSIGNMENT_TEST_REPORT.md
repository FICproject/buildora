# BUILDORA 60 – Delivery Assignment Test Report

## Automated Test Suite
- **Script**: `services/backend/api/scripts/test-smart-delivery-assignment.ts`
- **Command**: `npx tsx scripts/test-smart-delivery-assignment.ts`
- **Result**: **15 / 15 PASSED**

| # | Scenario | Result |
|---|---|---|
| 1 | Small order (10 kg) selects Two Wheeler | PASS |
| 2 | Medium order (350 kg) excludes Two Wheeler and selects Cargo Auto | PASS |
| 3 | Heavy order (900 kg) excludes 2W/3W and selects Tata Ace / Pickup | PASS |
| 4 | Very heavy order (4,000 kg) selects HCV and excludes lighter vehicles | PASS |
| 5 | Unapproved partner excluded from dispatch | PASS |
| 6 | Expired Driving Licence excludes partner | PASS |
| 7 | Unapproved Insurance or RC excludes partner | PASS |
| 8 | Lower-of RC capacity limit enforced over category ceiling | PASS |
| 9 | Partner rejection auto-advances to next ranked partner | PASS |
| 10 | Request expiry auto-advances to next ranked partner | PASS |
| 11 | Atomic claim lock prevents simultaneous double-acceptance | PASS |
| 12 | No eligible partner escalates to NO_PARTNER_AVAILABLE | PASS |
| 13 | Missing product weight flags PENDING_ASSIGNMENT manual review | PASS |
| 14 | Admin vehicle capacity update enforces legalMaxWeightKg ceiling | PASS |
| 15 | Multi-vendor order isolates dispatch offers per vendorOrderId | PASS |

## Build Verification
- `services/backend/api`: `npm run build` (`tsc && node scripts/write-prod-entry.mjs`) — **PASSED** (0 errors).
- `apps/company-admin-web`: `npm run build` (`tsc && vite build`) — **PASSED** (0 errors).
