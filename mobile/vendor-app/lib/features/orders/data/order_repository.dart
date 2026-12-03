import 'models/order_models.dart';
import 'order_api_service.dart';

/// Repository contract abstracting vendor-scoped fulfilments, KPI counts,
/// and authenticated accept/reject operations.
abstract class OrderRepository {
  Future<OrderListPage> fetchOrders({
    OrderStatusBucket status = OrderStatusBucket.all,
    OrderPaymentStatus paymentStatus = OrderPaymentStatus.all,
    OrderSortOrder sort = OrderSortOrder.newest,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  });

  Future<VendorOrderModel> fetchOrderById(String id);

  Future<OrderMutationResult> acceptOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  });

  Future<OrderMutationResult> rejectOrder({
    required String id,
    required String reason,
    required String idempotencyKey,
  });

  Future<OrderMutationResult> startPreparingOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  });

  Future<OrderMutationResult> confirmPicking({
    required String id,
    required String idempotencyKey,
    List<Map<String, dynamic>>? pickedItems,
    String? notes,
  });

  Future<OrderMutationResult> confirmPacking({
    required String id,
    required String idempotencyKey,
    required double totalWeightKg,
    int bagCount = 0,
    int boxCount = 0,
    int bundleCount = 0,
    int pieceCount = 0,
    int palletCount = 0,
    String? dimensions,
    bool fragileHandling = false,
    String? loadingRequirements,
    String? notes,
    bool markPacked = false,
  });

  Future<OrderMutationResult> markReadyForPickup({
    required String id,
    required String idempotencyKey,
    required bool confirmItemsPrepared,
    required bool confirmQuantitiesVerified,
    String? warehouseId,
    String? notes,
  });

  Future<OrderPackingSlip> fetchPackingSlip(String id);
}

class RemoteOrderRepository implements OrderRepository {
  RemoteOrderRepository(this._apiService);

  final OrderApiService _apiService;

  @override
  Future<OrderListPage> fetchOrders({
    OrderStatusBucket status = OrderStatusBucket.all,
    OrderPaymentStatus paymentStatus = OrderPaymentStatus.all,
    OrderSortOrder sort = OrderSortOrder.newest,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  }) {
    return _apiService.fetchOrders(
      status: status,
      paymentStatus: paymentStatus,
      sort: sort,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<VendorOrderModel> fetchOrderById(String id) =>
      _apiService.fetchOrderById(id);

  @override
  Future<OrderMutationResult> acceptOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  }) {
    return _apiService.acceptOrder(
      id: id,
      idempotencyKey: idempotencyKey,
      note: note,
    );
  }

  @override
  Future<OrderMutationResult> rejectOrder({
    required String id,
    required String reason,
    required String idempotencyKey,
  }) {
    return _apiService.rejectOrder(
      id: id,
      reason: reason,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<OrderMutationResult> startPreparingOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  }) {
    return _apiService.startPreparingOrder(
      id: id,
      idempotencyKey: idempotencyKey,
      note: note,
    );
  }

  @override
  Future<OrderMutationResult> confirmPicking({
    required String id,
    required String idempotencyKey,
    List<Map<String, dynamic>>? pickedItems,
    String? notes,
  }) {
    return _apiService.confirmPicking(
      id: id,
      idempotencyKey: idempotencyKey,
      pickedItems: pickedItems,
      notes: notes,
    );
  }

  @override
  Future<OrderMutationResult> confirmPacking({
    required String id,
    required String idempotencyKey,
    required double totalWeightKg,
    int bagCount = 0,
    int boxCount = 0,
    int bundleCount = 0,
    int pieceCount = 0,
    int palletCount = 0,
    String? dimensions,
    bool fragileHandling = false,
    String? loadingRequirements,
    String? notes,
    bool markPacked = false,
  }) {
    return _apiService.confirmPacking(
      id: id,
      idempotencyKey: idempotencyKey,
      totalWeightKg: totalWeightKg,
      bagCount: bagCount,
      boxCount: boxCount,
      bundleCount: bundleCount,
      pieceCount: pieceCount,
      palletCount: palletCount,
      dimensions: dimensions,
      fragileHandling: fragileHandling,
      loadingRequirements: loadingRequirements,
      notes: notes,
      markPacked: markPacked,
    );
  }

  @override
  Future<OrderMutationResult> markReadyForPickup({
    required String id,
    required String idempotencyKey,
    required bool confirmItemsPrepared,
    required bool confirmQuantitiesVerified,
    String? warehouseId,
    String? notes,
  }) {
    return _apiService.markReadyForPickup(
      id: id,
      idempotencyKey: idempotencyKey,
      confirmItemsPrepared: confirmItemsPrepared,
      confirmQuantitiesVerified: confirmQuantitiesVerified,
      warehouseId: warehouseId,
      notes: notes,
    );
  }

  @override
  Future<OrderPackingSlip> fetchPackingSlip(String id) =>
      _apiService.fetchPackingSlip(id);
}
