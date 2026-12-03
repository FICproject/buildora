# VENDOR WAREHOUSE TEST PLAN — BUILDORA 60 MOBILE APP (PHASE 8)

## 1. Automated Test Suites

1. **`test/features/warehouses/warehouse_validators_and_models_test.dart`**:
   - JSON parsing for `VendorWarehouseModel`, `WarehouseSummary`, `RegisteredBusinessAddress`, `LocationVerificationStatus`, `WarehouseOperationalStatus`, `WarehouseLocationType`.
   - Validation rules in `WarehouseValidators`: warehouse name (`>= 2` chars), address line (`>= 5` chars), 6-digit Indian PIN code (`^[1-9][0-9]{5}$`), city/state required, 10-digit Indian phone number, optional email, latitude/longitude bounds (`-90..90`, `-180..180`), and 24h `HH:mm` operating hours (`openingTime < closingTime`).
2. **`test/features/warehouses/warehouse_repository_and_controllers_test.dart`**:
   - Security: `RemoteWarehouseRepository` strips system-managed verification keys (`verificationStatus`, `verifiedBy`, `verifiedAt`, `rejectionReason`, `needsManualReview`) and `vendorId` before create/update calls.
   - Duplicate check & PIN code auto-fill integration.
   - Lifecycle: Create -> Set Primary -> Toggle Active -> Update Address -> Delete (including `deactivatedInstead` handling).
   - Duplicate-submit lock on `WarehouseFormController` + `Idempotency-Key` header verification.
   - Socket.IO `warehouse.updated` / `inventory.updated` live refresh on `WarehouseListController` & `WarehouseDetailController`.
3. **`test/features/warehouses/warehouse_screens_widget_test.dart`**:
   - `VendorWarehousesScreen`: Dashboard KPI summary cards, filter chips (`ALL`, `ACTIVE`, `INACTIVE`, `APPROVED`), search, registered business address display, and navigation.
   - `VendorWarehouseDetailScreen`: Displays complete address, PIN, pickup hours, verification badge, default location action, activate/deactivate safety check, and linked Phase 7 warehouse-scoped product inventory (`skuCount`, `totalUnits`, `availableQty`).
   - `VendorWarehouseFormScreen`: Multi-section form with "Use Registered Business Address" pre-fill, PIN lookup auto-fill, coordinate validation, and review confirmation step.
4. **Regression**: Full `dart format .`, `flutter analyze`, and `flutter test` across Phases 1–8 + `npx tsc --noEmit` on `services/backend/api`.
