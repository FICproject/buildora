import 'package:dio/dio.dart';
import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_repository.dart';
import '../datasources/payment_remote_datasource.dart';

class PaymentRepositoryImpl implements PaymentRepository {
  final PaymentRemoteDataSource _remoteDataSource;

  PaymentRepositoryImpl({required PaymentRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<RazorpayGatewayConfig> fetchRazorpayConfig({
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchRazorpayConfig(cancelToken: cancelToken);
  }

  @override
  Future<RazorpayCreatedOrderSession> createRazorpayOrder(
    CreateRazorpayOrderInput input,
  ) {
    return _remoteDataSource.createRazorpayOrder(input);
  }

  @override
  Future<PaymentVerificationOutcome> verifyPayment(
    VerifyRazorpayPaymentInput input,
  ) {
    return _remoteDataSource.verifyPayment(input);
  }

  @override
  Future<void> recordPaymentFailure(FailRazorpayPaymentInput input) {
    return _remoteDataSource.recordPaymentFailure(input);
  }

  @override
  Future<PaymentVerificationOutcome> reconcileOrderPayment(
    String orderIdOrNumber,
  ) {
    return _remoteDataSource.reconcileOrderPayment(orderIdOrNumber);
  }

  @override
  Future<OrderPaymentHistorySnapshot> fetchOrderPaymentHistory(
    String orderIdOrNumber, {
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchOrderPaymentHistory(
      orderIdOrNumber,
      cancelToken: cancelToken,
    );
  }
}
