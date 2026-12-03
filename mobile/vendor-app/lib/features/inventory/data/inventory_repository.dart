import 'inventory_api_service.dart';
import 'models/inventory_models.dart';

/// Repository contract abstracting vendor inventory KPIs, dispatch-location stock,
/// atomic adjustments, and immutable movement ledger.
abstract class InventoryRepository {
  Future<InventoryListPage> fetchInventory({
    StockHealthStatus status = StockHealthStatus.all,
    String? category,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 25,
  });

  Future<List<VendorWarehouseSummary>> fetchWarehouses();

  Future<StockAdjustmentResult> adjustStock({
    required String productId,
    required StockAdjustmentType adjustmentType,
    required int quantity,
    required String reason,
    required String idempotencyKey,
    String? warehouseId,
    StockMovementType? movementType,
    String? referenceNumber,
  });

  Future<StockMovementListPage> fetchMovements({
    String? productId,
    String? warehouseId,
    StockMovementType type = StockMovementType.all,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 25,
  });
}

class RemoteInventoryRepository implements InventoryRepository {
  RemoteInventoryRepository(this._apiService);

  final InventoryApiService _apiService;

  @override
  Future<InventoryListPage> fetchInventory({
    StockHealthStatus status = StockHealthStatus.all,
    String? category,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 25,
  }) {
    return _apiService.fetchInventory(
      status: status,
      category: category,
      warehouseId: warehouseId,
      search: search,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<List<VendorWarehouseSummary>> fetchWarehouses() =>
      _apiService.fetchWarehouses();

  @override
  Future<StockAdjustmentResult> adjustStock({
    required String productId,
    required StockAdjustmentType adjustmentType,
    required int quantity,
    required String reason,
    required String idempotencyKey,
    String? warehouseId,
    StockMovementType? movementType,
    String? referenceNumber,
  }) {
    return _apiService.adjustStock(
      productId: productId,
      adjustmentType: adjustmentType,
      quantity: quantity,
      reason: reason,
      idempotencyKey: idempotencyKey,
      warehouseId: warehouseId,
      movementType: movementType,
      referenceNumber: referenceNumber,
    );
  }

  @override
  Future<StockMovementListPage> fetchMovements({
    String? productId,
    String? warehouseId,
    StockMovementType type = StockMovementType.all,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 25,
  }) {
    return _apiService.fetchMovements(
      productId: productId,
      warehouseId: warehouseId,
      type: type,
      fromDateIso: fromDateIso,
      toDateIso: toDateIso,
      page: page,
      limit: limit,
    );
  }
}
