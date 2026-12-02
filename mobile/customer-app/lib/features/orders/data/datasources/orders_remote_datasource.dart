import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/repositories/orders_repository.dart';
import '../models/order_models.dart';

class OrdersRemoteDataSource {
  final BuildoraApiClient _apiClient;

  OrdersRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  OrdersFailure _mapError(Object err) {
    if (err is OrdersFailure) return err;
    if (err is ApiException) {
      return OrdersFailure(
        err.message,
        code: err.code ?? 'ORDERS_ERROR',
        isUnauthorized: err.statusCode == 401 || err.statusCode == 403,
        isNotFound: err.statusCode == 404,
      );
    }
    return OrdersFailure(err.toString());
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    throw const OrdersFailure('Unexpected response shape from orders API.');
  }

  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  }) async {
    try {
      final qp = <String, dynamic>{
        'page': query.page,
        'limit': query.limit,
      };
      if (query.tab.backendTabQuery != null) {
        qp['tab'] = query.tab.backendTabQuery;
      }
      if (query.status != null && query.status!.isNotEmpty) {
        qp['status'] = query.status;
      }
      if (query.paymentStatus != null && query.paymentStatus!.isNotEmpty) {
        qp['paymentStatus'] = query.paymentStatus;
      }
      if (query.search != null && query.search!.trim().isNotEmpty) {
        qp['search'] = query.search!.trim();
      }
      if (query.fromDateIso != null && query.fromDateIso!.isNotEmpty) {
        qp['fromDate'] = query.fromDateIso;
      }
      if (query.toDateIso != null && query.toDateIso!.isNotEmpty) {
        qp['toDate'] = query.toDateIso;
      }

      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orders,
        unwrap: false,
        queryParameters: qp,
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return OrderModels.parseOrdersPage(raw);
      }
      if (raw is List) {
        return OrderModels.parseOrdersPage({'data': raw});
      }
      return const CustomerOrdersPage(
        items: [],
        total: 0,
        page: 1,
        limit: 20,
        totalPages: 1,
        hasMore: false,
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orderDetails(idOrNumber),
        cancelToken: cancelToken,
      );
      return OrderModels.parseOrder(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<OrderTrackingSnapshot> fetchOrderTracking(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orderTrack(idOrNumber),
        cancelToken: cancelToken,
      );
      return OrderModels.parseTrackingSnapshot(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CancelEligibilitySnapshot> checkCancelEligibility(
    String idOrNumber,
  ) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orderCancelEligibility(idOrNumber),
      );
      return OrderModels.parseCancelEligibility(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CustomerOrderEntity> cancelOrder({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.orderCancel(idOrNumber),
        unwrap: false,
        data: <String, dynamic>{
          'reasonCode': reasonCode,
          'reason': reasonLabel,
          if (comments != null && comments.trim().isNotEmpty)
            'comments': comments.trim(),
        },
      );
      final map = _asMap(raw);
      if (map['success'] == false) {
        throw OrdersFailure(
          (map['message'] ?? 'Cancellation could not be processed.').toString(),
        );
      }
      final payload = map.containsKey('data') ? _asMap(map['data']) : map;
      return OrderModels.parseOrder(payload);
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orderRefunds(idOrNumber),
      );
      return OrderModels.parseRefundSummary(_asMap(raw));
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> requestReturn({
    required String idOrNumber,
    required String reason,
    List<String>? itemIds,
    String? comments,
  }) async {
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.orderReturn(idOrNumber),
        data: <String, dynamic>{
          'reason': reason.trim(),
          if (itemIds != null && itemIds.isNotEmpty) 'items': itemIds,
          if (comments != null && comments.trim().isNotEmpty)
            'comments': comments.trim(),
        },
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> reportIssue({
    required String idOrNumber,
    required String type,
    required String description,
    String? affectedSku,
  }) async {
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.orderReportIssue(idOrNumber),
        data: <String, dynamic>{
          'type': type,
          'description': description.trim(),
          if (affectedSku != null && affectedSku.trim().isNotEmpty)
            'affectedSku': affectedSku.trim(),
        },
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<int>> downloadInvoicePdfBytes({
    required String idOrNumber,
    required String invoiceId,
  }) async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        ApiEndpoints.orderInvoicePdf(idOrNumber, invoiceId),
        options: Options(responseType: ResponseType.bytes),
      );
      return res.data ?? const [];
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<int>> downloadOrderSummaryPdfBytes(String idOrNumber) async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        ApiEndpoints.orderSummaryPdf(idOrNumber),
        options: Options(responseType: ResponseType.bytes),
      );
      return res.data ?? const [];
    } catch (e) {
      throw _mapError(e);
    }
  }
}
