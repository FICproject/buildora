import 'package:dio/dio.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../domain/entities/membership_entities.dart';
import '../../domain/repositories/membership_repository.dart';
import '../datasources/membership_remote_datasource.dart';

class MembershipRepositoryImpl implements MembershipRepository {
  final MembershipRemoteDataSource _remoteDataSource;

  const MembershipRepositoryImpl({
    required MembershipRemoteDataSource remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  @override
  Future<List<MembershipPlan>> fetchPlans() async {
    try {
      return await _remoteDataSource.fetchPlans();
    } catch (e) {
      throw _mapError(e, 'Unable to load membership plans.');
    }
  }

  @override
  Future<List<MembershipBenefitItem>> fetchBenefits() async {
    try {
      return await _remoteDataSource.fetchBenefits();
    } catch (e) {
      throw _mapError(e, 'Unable to load membership benefits.');
    }
  }

  @override
  Future<MembershipStatusSummary> fetchStatus() async {
    try {
      return await _remoteDataSource.fetchStatus();
    } catch (e) {
      throw _mapError(e, 'Unable to load membership status.');
    }
  }

  @override
  Future<MembershipHistoryPage> fetchHistory({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      return await _remoteDataSource.fetchHistory(page: page, limit: limit);
    } catch (e) {
      throw _mapError(e, 'Unable to load membership history.');
    }
  }

  @override
  Future<MembershipTransaction> fetchTransactionDetail(
      String transactionId) async {
    try {
      return await _remoteDataSource.fetchTransactionDetail(transactionId);
    } catch (e) {
      throw _mapError(e, 'Unable to load membership transaction details.');
    }
  }

  @override
  Future<MembershipPurchaseOrderSession> createPurchaseOrder({
    required String planCode,
    required String action,
    String? idempotencyKey,
  }) async {
    try {
      return await _remoteDataSource.createPurchaseOrder(
        planCode: planCode,
        action: action,
        idempotencyKey: idempotencyKey,
      );
    } catch (e) {
      throw _mapError(e, 'Unable to start membership payment.');
    }
  }

  @override
  Future<MembershipVerificationOutcome> verifyPurchasePayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    try {
      return await _remoteDataSource.verifyPurchasePayment(
        transactionId: transactionId,
        razorpayOrderId: razorpayOrderId,
        razorpayPaymentId: razorpayPaymentId,
        razorpaySignature: razorpaySignature,
      );
    } catch (e) {
      throw _mapError(e, 'Unable to verify membership payment.');
    }
  }

  @override
  Future<void> markPurchaseFailed({
    required String transactionId,
    required bool cancelled,
    String? reason,
    String? razorpayPaymentId,
  }) async {
    try {
      await _remoteDataSource.markPurchaseFailed(
        transactionId: transactionId,
        cancelled: cancelled,
        reason: reason,
        razorpayPaymentId: razorpayPaymentId,
      );
    } catch (e) {
      throw _mapError(e, 'Unable to record payment cancellation.');
    }
  }

  @override
  Future<MembershipVerificationOutcome> reconcilePurchase(
      String transactionId) async {
    try {
      return await _remoteDataSource.reconcilePurchase(transactionId);
    } catch (e) {
      throw _mapError(e, 'Unable to refresh payment status.');
    }
  }

  MembershipFailure _mapError(Object error, String fallback) {
    if (error is MembershipFailure) return error;
    if (error is DioException) {
      final apiErr = error.error;
      if (apiErr is ApiException) {
        final code = apiErr.code?.toUpperCase() ?? '';
        final msgLower = apiErr.message.toLowerCase();
        final isConfig = code.contains('NOT_CONFIGURED') ||
            code.contains('AUTH_FAILED') ||
            msgLower.contains('not configured');
        final isPending =
            code.contains('PENDING') || msgLower.contains('awaiting capture');
        final isTimeout = error.type == DioExceptionType.receiveTimeout ||
            error.type == DioExceptionType.connectionTimeout;
        return MembershipFailure(
          apiErr.message.isNotEmpty ? apiErr.message : fallback,
          statusCode: apiErr.statusCode,
          code: apiErr.code,
          isConfigError: isConfig,
          isPending: isPending,
          isTimeout: isTimeout,
        );
      }
      final isTimeout = error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionTimeout;
      return MembershipFailure(
        isTimeout
            ? 'Network timed out. Use Refresh Status to verify payment.'
            : fallback,
        isTimeout: isTimeout,
      );
    }
    return MembershipFailure(fallback);
  }
}
