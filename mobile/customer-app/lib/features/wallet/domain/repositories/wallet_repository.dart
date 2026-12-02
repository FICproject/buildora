import 'package:dio/dio.dart';
import '../../../checkout/domain/repositories/checkout_repository.dart';
import '../entities/wallet_entities.dart';

class WalletFailure implements Exception {
  final String message;
  final String code;
  final bool isConfigError;
  final bool isPending;
  final bool isTimeout;

  const WalletFailure(
    this.message, {
    this.code = 'WALLET_ERROR',
    this.isConfigError = false,
    this.isPending = false,
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

class WalletTransactionsQuery {
  final String? type; // CREDIT | DEBIT
  final String? category; // ALL | TOPUP | CHECKOUT | REFUND | ...
  final String? status; // ALL | COMPLETED | PENDING | FAILED
  final String? fromDate;
  final String? toDate;
  final int page;
  final int limit;

  const WalletTransactionsQuery({
    this.type,
    this.category,
    this.status,
    this.fromDate,
    this.toDate,
    this.page = 1,
    this.limit = 20,
  });
}

abstract class WalletRepository {
  Future<WalletSummaryEntity> fetchWalletSummary({CancelToken? cancelToken});

  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  });

  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  });

  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  });

  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  });

  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  });

  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId);

  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  );
}
