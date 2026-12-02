import 'package:dio/dio.dart';
import '../entities/order_entities.dart';

class OrdersFailure implements Exception {
  final String message;
  final String code;
  final bool isUnauthorized;
  final bool isNotFound;

  const OrdersFailure(
    this.message, {
    this.code = 'ORDERS_ERROR',
    this.isUnauthorized = false,
    this.isNotFound = false,
  });

  @override
  String toString() => message;
}

class CustomerOrdersQuery {
  final OrdersListTab tab;
  final String? status;
  final String? paymentStatus;
  final String? search;
  final String? fromDateIso;
  final String? toDateIso;
  final int page;
  final int limit;

  const CustomerOrdersQuery({
    this.tab = OrdersListTab.all,
    this.status,
    this.paymentStatus,
    this.search,
    this.fromDateIso,
    this.toDateIso,
    this.page = 1,
    this.limit = 20,
  });
}

abstract class OrdersRepository {
  Future<CustomerOrdersPage> fetchOrders(
    CustomerOrdersQuery query, {
    CancelToken? cancelToken,
  });

  Future<CustomerOrderEntity> fetchOrderDetails(
    String idOrNumber, {
    CancelToken? cancelToken,
  });

  Future<OrderTrackingSnapshot> fetchOrderTracking(
    String idOrNumber, {
    CancelToken? cancelToken,
  });

  Future<CancelEligibilitySnapshot> checkCancelEligibility(String idOrNumber);

  Future<CustomerOrderEntity> cancelOrder({
    required String idOrNumber,
    required String reasonCode,
    required String reasonLabel,
    String? comments,
  });

  Future<OrderRefundSummary> fetchOrderRefunds(String idOrNumber);

  Future<void> requestReturn({
    required String idOrNumber,
    required String reason,
    List<String>? itemIds,
    String? comments,
  });

  Future<void> reportIssue({
    required String idOrNumber,
    required String type,
    required String description,
    String? affectedSku,
  });

  Future<List<int>> downloadInvoicePdfBytes({
    required String idOrNumber,
    required String invoiceId,
  });

  Future<List<int>> downloadOrderSummaryPdfBytes(String idOrNumber);
}
