import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import 'models/inventory_models.dart';

/// Direct REST API transport for BUILDORA Vendor Inventory & Dispatch Stock.
class InventoryApiService {
  InventoryApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<InventoryListPage> fetchInventory({
    StockHealthStatus status = StockHealthStatus.all,
    String? category,
    String? warehouseId,
    String? search,
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorInventory,
        queryParameters: <String, dynamic>{
          if (status != StockHealthStatus.all) 'status': status.apiValue,
          if (category != null && category.trim().isNotEmpty)
            'category': category.trim(),
          if (warehouseId != null && warehouseId.trim().isNotEmpty)
            'warehouseId': warehouseId.trim(),
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final rawList = raw['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map(
              (e) => VendorInventoryItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        final summary = raw['summary'] is Map
            ? InventorySummary.fromJson(
                Map<String, dynamic>.from(raw['summary'] as Map),
              )
            : InventorySummary.fromItems(items);
        return InventoryListPage(
          summary: summary,
          items: items,
          total: (raw['total'] as num?)?.toInt() ?? items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      if (raw is List) {
        final items = raw
            .whereType<Map>()
            .map(
              (e) => VendorInventoryItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return InventoryListPage(
          summary: InventorySummary.fromItems(items),
          items: items,
          total: items.length,
        );
      }
      return const InventoryListPage(
        summary: InventorySummary(),
        items: <VendorInventoryItem>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<List<VendorWarehouseSummary>> fetchWarehouses() async {
    return _apiClient.get<List<VendorWarehouseSummary>>(
      ApiEndpoints.vendorWarehouses,
      parser: (data) {
        final rawList = data is List
            ? data
            : (data is Map && data['data'] is List
                ? data['data'] as List
                : const <dynamic>[]);
        return rawList
            .whereType<Map>()
            .map(
              (e) =>
                  VendorWarehouseSummary.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      },
    );
  }

  Future<StockAdjustmentResult> adjustStock({
    required String productId,
    required StockAdjustmentType adjustmentType,
    required int quantity,
    required String reason,
    required String idempotencyKey,
    String? warehouseId,
    StockMovementType? movementType,
    String? referenceNumber,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorInventoryAdjust,
        data: <String, dynamic>{
          'productId': productId,
          'adjustmentType': adjustmentType.apiValue,
          'quantity': quantity,
          'reason': reason.trim(),
          if (warehouseId != null && warehouseId.trim().isNotEmpty)
            'warehouseId': warehouseId.trim(),
          if (movementType != null && movementType != StockMovementType.all)
            'movementType': movementType.apiValue,
          if (referenceNumber != null && referenceNumber.trim().isNotEmpty)
            'referenceNumber': referenceNumber.trim(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      final raw = response.data;
      if (raw is! Map) {
        throw const FormatException('Unexpected stock adjustment response.');
      }
      final map = Map<String, dynamic>.from(raw);
      final payload = map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : map;
      final newStock = (payload['newStock'] as num?)?.toInt() ??
          (payload['stock'] as num?)?.toInt() ??
          0;
      final reserved = (payload['reservedStock'] as num?)?.toInt() ?? 0;
      final available = (payload['availableStock'] as num?)?.toInt() ??
          (newStock - reserved).clamp(0, newStock);
      final rawAllocs = payload['warehouseAllocations'] as List<dynamic>? ??
          const <dynamic>[];
      return StockAdjustmentResult(
        productId: payload['productId']?.toString() ?? productId,
        newStock: newStock,
        reservedStock: reserved,
        availableStock: available,
        inStock: payload['inStock'] != false && available > 0,
        warehouseId: payload['warehouseId']?.toString() ?? (warehouseId ?? ''),
        warehouseAllocations: rawAllocs
            .whereType<Map>()
            .map(
              (e) => WarehouseStockAllocation.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList(),
        movement: payload['movement'] is Map
            ? StockMovementRecord.fromJson(
                Map<String, dynamic>.from(payload['movement'] as Map),
              )
            : null,
        message: map['message']?.toString() ?? 'Stock updated successfully.',
        idempotentReplay: map['idempotentReplay'] == true,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<StockMovementListPage> fetchMovements({
    String? productId,
    String? warehouseId,
    StockMovementType type = StockMovementType.all,
    String? fromDateIso,
    String? toDateIso,
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorInventoryMovements,
        queryParameters: <String, dynamic>{
          if (productId != null && productId.trim().isNotEmpty)
            'productId': productId.trim(),
          if (warehouseId != null && warehouseId.trim().isNotEmpty)
            'warehouseId': warehouseId.trim(),
          if (type != StockMovementType.all) 'type': type.apiValue,
          if (fromDateIso != null && fromDateIso.trim().isNotEmpty)
            'from': fromDateIso.trim(),
          if (toDateIso != null && toDateIso.trim().isNotEmpty)
            'to': toDateIso.trim(),
          'page': page,
          'limit': limit,
        },
      );
      final raw = response.data;
      if (raw is Map) {
        final rawList = raw['data'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawList
            .whereType<Map>()
            .map(
              (e) => StockMovementRecord.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return StockMovementListPage(
          items: items,
          total: (raw['total'] as num?)?.toInt() ??
              (raw['count'] as num?)?.toInt() ??
              items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      if (raw is List) {
        final items = raw
            .whereType<Map>()
            .map(
              (e) => StockMovementRecord.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        return StockMovementListPage(items: items, total: items.length);
      }
      return const StockMovementListPage(
        items: <StockMovementRecord>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }
}
