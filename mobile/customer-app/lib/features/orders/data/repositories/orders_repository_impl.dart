import 'package:dio/dio.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/repositories/orders_repository.dart';
import '../datasources/orders_remote_datasource.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  final OrdersRemoteDataSource _remoteDataSource;

  OrdersRepositoryImpl({required OrdersRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  }) =>
      _remoteDataSource.fetchOrders(query, cancelToken: cancelToken);

  @override
  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) =>
      _remoteDataSource.fetchOrderDetails(idOrNumber, cancelToken: cancelToken);

  @override
  Future<OrderTrackingSnapshot> fetchOrderTracking(
    String idOrNumber, {
    CancelToken? cancelToken,
  }) =>
      _remoteDataSource.fetchOrderTracking(
        idOrNumber,
        cancelToken: cancelToken,
      );

  @override
  Future<CancelEligibilitySnapshot> checkCancelEligibility(String idOrNumber) =>
      _remoteDataSource.checkCancelEligibility(idOrNumber);

  @override
  Future<CustomerOrderEntity> cancelOrder({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  }) =>
      _remoteDataSource.cancelOrder(
        idOrNumber: idOrNumber,
        reasonCode: reasonCode,
        reasonLabel: reasonLabel,
        comments: comments,
      );

  @override
  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber) =>
      _remoteDataSource.fetchOrderRefunds(idOrNumber);

  @override
  Future<void> requestReturn({
    required String idOrNumber,
    required String reason,
    List<String>? itemIds,
    String? comments,
  }) =>
      _remoteDataSource.requestReturn(
        idOrNumber: idOrNumber,
        reason: reason,
        itemIds: itemIds,
        comments: comments,
      );

  @override
  Future<void> reportIssue({
    required String idOrNumber,
    required String type,
    required String description,
    String? affectedSku,
  }) =>
      _remoteDataSource.reportIssue(
        idOrNumber: idOrNumber,
        type: type,
        description: description,
        affectedSku: affectedSku,
      );

  @override
  Future<List<int>> downloadInvoicePdfBytes({
    required String idOrNumber,
    required String invoiceId,
  }) =>
      _remoteDataSource.downloadInvoicePdfBytes(
        idOrNumber: idOrNumber,
        invoiceId: invoiceId,
      );

  @override
  Future<List<int>> downloadOrderSummaryPdfBytes(String idOrNumber) =>
      _remoteDataSource.downloadOrderSummaryPdfBytes(idOrNumber);
}
