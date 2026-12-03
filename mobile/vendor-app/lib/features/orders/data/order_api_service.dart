import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/errors/error_mapper.dart';
import '../../../core/network/api_client.dart';
import 'models/order_models.dart';

/// Direct REST API transport for BUILDORA Vendor Orders & Accept/Reject actions.
class OrderApiService {
  OrderApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<OrderListPage> fetchOrders({
    OrderStatusBucket status = OrderStatusBucket.all,
    OrderPaymentStatus paymentStatus = OrderPaymentStatus.all,
    OrderSortOrder sort = OrderSortOrder.newest,
    String? search,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorOrders,
        queryParameters: <String, dynamic>{
          if (status != OrderStatusBucket.all) 'status': status.apiValue,
          if (paymentStatus != OrderPaymentStatus.all)
            'paymentStatus': paymentStatus.apiValue,
          if (sort != OrderSortOrder.newest) 'sort': sort.apiValue,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (dateFrom != null && dateFrom.trim().isNotEmpty)
            'dateFrom': dateFrom.trim(),
          if (dateTo != null && dateTo.trim().isNotEmpty)
            'dateTo': dateTo.trim(),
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
              (e) => VendorOrderModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
        final summary = raw['summaryCounts'] is Map
            ? OrderSummaryCounts.fromJson(
                Map<String, dynamic>.from(raw['summaryCounts'] as Map),
              )
            : OrderSummaryCounts(totalOrders: items.length);
        return OrderListPage(
          summaryCounts: summary,
          items: items,
          total: (raw['total'] as num?)?.toInt() ?? items.length,
          page: (raw['page'] as num?)?.toInt() ?? page,
          limit: (raw['limit'] as num?)?.toInt() ?? limit,
          totalPages: (raw['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return const OrderListPage(
        summaryCounts: OrderSummaryCounts(),
        items: <VendorOrderModel>[],
        total: 0,
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<VendorOrderModel> fetchOrderById(String id) async {
    return _apiClient.get<VendorOrderModel>(
      ApiEndpoints.vendorOrderDetail(id),
      parser: (data) => VendorOrderModel.fromJson(
        Map<String, dynamic>.from(data as Map),
      ),
    );
  }

  Future<OrderMutationResult> acceptOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderAccept(id),
        data: <String, dynamic>{
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Order accepted and stock confirmed.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderMutationResult> rejectOrder({
    required String id,
    required String reason,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderReject(id),
        data: <String, dynamic>{'reason': reason.trim()},
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Order rejected and stock released.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderMutationResult> startPreparingOrder({
    required String id,
    required String idempotencyKey,
    String? note,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderStartPreparing(id),
        data: <String, dynamic>{
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Order preparation started.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderMutationResult> confirmPicking({
    required String id,
    required String idempotencyKey,
    List<Map<String, dynamic>>? pickedItems,
    String? notes,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderPicking(id),
        data: <String, dynamic>{
          if (pickedItems != null) 'pickedItems': pickedItems,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Material picking verified and saved.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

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
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderPacking(id),
        data: <String, dynamic>{
          'totalWeightKg': totalWeightKg,
          'bagCount': bagCount,
          'boxCount': boxCount,
          'bundleCount': bundleCount,
          'pieceCount': pieceCount,
          'palletCount': palletCount,
          if (dimensions != null && dimensions.trim().isNotEmpty)
            'dimensions': dimensions.trim(),
          'fragileHandling': fragileHandling,
          if (loadingRequirements != null &&
              loadingRequirements.trim().isNotEmpty)
            'loadingRequirements': loadingRequirements.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (markPacked) 'markPacked': true,
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: markPacked
            ? 'Preparation completed and packed.'
            : 'Construction packing specifications recorded.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderMutationResult> markReadyForPickup({
    required String id,
    required String idempotencyKey,
    required bool confirmItemsPrepared,
    required bool confirmQuantitiesVerified,
    String? warehouseId,
    String? notes,
  }) async {
    try {
      final response = await _apiClient.rawDio.post<dynamic>(
        ApiEndpoints.vendorOrderReadyForPickup(id),
        data: <String, dynamic>{
          if (warehouseId != null && warehouseId.trim().isNotEmpty)
            'warehouseId': warehouseId.trim(),
          'confirmItemsPrepared': confirmItemsPrepared,
          'confirmQuantitiesVerified': confirmQuantitiesVerified,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
        options: Options(
          headers: <String, dynamic>{'Idempotency-Key': idempotencyKey},
        ),
      );
      return _parseMutation(
        response.data,
        fallbackMessage: 'Order marked Ready for Pickup.',
      );
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  Future<OrderPackingSlip> fetchPackingSlip(String id) async {
    try {
      final response = await _apiClient.rawDio.get<dynamic>(
        ApiEndpoints.vendorOrderPackingSlip(id),
      );
      final raw = response.data;
      if (raw is Map) {
        return OrderPackingSlip.fromJson(Map<String, dynamic>.from(raw));
      }
      throw const FormatException('Unexpected packing slip response.');
    } catch (error) {
      throw ErrorMapper.map(error);
    }
  }

  OrderMutationResult _parseMutation(
    dynamic rawBody, {
    required String fallbackMessage,
  }) {
    if (rawBody is Map) {
      final map = Map<String, dynamic>.from(rawBody);
      final dataMap = map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : map;
      final orderMap = dataMap['vendorOrder'] is Map
          ? Map<String, dynamic>.from(dataMap['vendorOrder'] as Map)
          : dataMap;
      final shipmentMap = dataMap['shipment'] is Map
          ? Map<String, dynamic>.from(dataMap['shipment'] as Map)
          : null;
      return OrderMutationResult(
        order: VendorOrderModel.fromJson(orderMap),
        message: map['message']?.toString() ?? fallbackMessage,
        idempotentReplay: map['idempotentReplay'] == true,
        eligiblePartnersCount:
            (dataMap['eligiblePartnersCount'] as num?)?.toInt(),
        shipmentId: shipmentMap?['id']?.toString(),
      );
    }
    throw const FormatException('Unexpected server response for order action.');
  }
}
