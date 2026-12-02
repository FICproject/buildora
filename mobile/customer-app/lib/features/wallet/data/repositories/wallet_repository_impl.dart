import 'package:dio/dio.dart';
import '../../../checkout/domain/repositories/checkout_repository.dart';
import '../../domain/entities/wallet_entities.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../datasources/wallet_remote_datasource.dart';

class WalletRepositoryImpl implements WalletRepository {
  final WalletRemoteDataSource _remoteDataSource;

  WalletRepositoryImpl({required WalletRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<WalletSummaryEntity> fetchWalletSummary({CancelToken? cancelToken}) {
    return _remoteDataSource.fetchWalletSummary(cancelToken: cancelToken);
  }

  @override
  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchTransactions(query, cancelToken: cancelToken);
  }

  @override
  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchTransactionById(
      transactionId,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  }) {
    return _remoteDataSource.createTopupOrder(
      amount: amount,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) {
    return _remoteDataSource.verifyTopupPayment(
      transactionId: transactionId,
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      razorpaySignature: razorpaySignature,
    );
  }

  @override
  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  }) {
    return _remoteDataSource.failOrCancelTopup(
      transactionId: transactionId,
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      cancelled: cancelled,
      reason: reason,
    );
  }

  @override
  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId) {
    return _remoteDataSource.reconcileTopup(transactionId);
  }

  @override
  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  ) {
    return _remoteDataSource.checkCheckoutEligibility(request);
  }
}
