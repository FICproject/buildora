# VENDOR INVENTORY TEST PLAN — BUILDORA 60 MOBILE APP (PHASE 7)

## 1. Automated Unit, Repository, Security & Widget Test Coverage

1. **`test/features/inventory/inventory_validators_and_models_test.dart`**:
   - JSON parsing for `InventorySummary`, `VendorInventoryItem`, `WarehouseStockAllocation`, `StockMovementRecord`, and `StockHealthStatus` (`IN_STOCK`, `LOW_STOCK`, `OUT_OF_STOCK`).
   - Pure Dart validation rules in `InventoryValidators`: rejects negative quantities, `SUBTRACT > physicalQty`, `SUBTRACT` / `SET` dropping below `reservedQty`, missing/short adjustment reason, missing warehouse when vendor has warehouses, and integer validation for discrete construction units (`Bag`, `Piece`, `Box`, `Bundle`, `Coil`).
   - Ensures construction units & weight (`weightGrams`, `packSize`) render cleanly without implicit unit conversion.
2. **`test/features/inventory/inventory_repository_and_controllers_test.dart`**:
   - Verifies `RemoteInventoryRepository` forwards `Idempotency-Key` header on `POST /vendor/inventory/adjust` and parses backend `summary` KPIs, paginated `items`, and `movements`.
   - Verifies `InventoryController` KPI updates, filter switching (`ALL`, `IN_STOCK`, `LOW_STOCK`, `OUT_OF_STOCK`, `RESERVED`), warehouse filtering, search, pagination (`loadMore`), duplicate-submit guard on concurrent stock adjustments, and auto-refresh on Socket.IO `inventory.updated` / `order.created` / `order.status.updated`.
   - Verifies `InventoryDetailController` loads product stock detail, warehouse breakdown, and product-scoped immutable movement ledger.
   - Verifies `StockMovementController` filters by movement type, warehouse, and date range, plus pagination.
3. **`test/features/inventory/inventory_screens_widget_test.dart`**:
   - Widget tests covering:
     - `VendorInventoryScreen`: KPI cards navigation (`Low Stock`, `Out of Stock`, `Reserved`), search, status filter chips, product cards showing physical/reserved/available stock & dispatch location.
     - `VendorInventoryDetailScreen`: Warehouse-wise stock allocations, adjustment sheet (`ADD`/`SUBTRACT`/`SET`), confirmation step, negative/reserved floor inline rejection, and stock movement history list.
     - `VendorWarehouseStockScreen`: Read-only vendor dispatch locations with SKU counts, available units, and alert counts (verifies zero warehouse Create/Edit/Delete controls exist in Phase 7).
     - `VendorStockHistoryScreen`: Immutable chronological movement ledger with filter controls.
4. **Backend Unit Verification (`npx tsc --noEmit` + Node stock invariant assertions)**:
   - Verifies per-warehouse `adjustStock` ownership check (403 on another vendor's warehouse), multi-warehouse arithmetic preservation, negative & reserved-stock rejection, and `Idempotency-Key` replay safety.
5. **Phase 1–6 Regression**:
   - Full `dart format .`, `flutter analyze`, and `flutter test` across all tests (Phases 1–7).
