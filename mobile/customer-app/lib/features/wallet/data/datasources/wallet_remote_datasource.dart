import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../addresses/data/models/address_models.dart';
import '../../../checkout/domain/repositories/checkout_repository.dart';
import '../../domain/entities/wallet_entities.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../models/wallet_models.dart';

class WalletRemoteDataSource {
  final BuildoraApiClient _apiClient;

  WalletRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  WalletFailure _mapError(Object err) {
    if (err is WalletFailure) return err;
    if (err is TimeoutException) {
      return WalletFailure(
        err.message,
        code: 'TIMEOUT',
        isTimeout: true,
      );
    }
    if (err is ApiException) {
      final code = (err.code ?? '').toUpperCase();
      return WalletFailure(
        err.message,
        code: code.isNotEmpty ? code : 'WALLET_ERROR',
        isConfigError:
            code == 'RAZORPAY_CONFIG_INVALID' || code == 'RAZORPAY_AUTH_FAILED',
        isPending:
            code == 'PAYMENT_PENDING' || code == 'RAZORPAY_PAYMENT_UNVERIFIED',
      );
    }
    return const WalletFailure(
      'Unable to complete wallet request right now. Please try again.',
    );
  }

  Future<WalletSummaryEntity> fetchWalletSummary({
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.wallet,
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseSummary(raw);
      }
      throw const WalletFailure('Invalid wallet balance response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WalletTransactionsPage> fetchTransactions(
    WalletTransactionsQuery query, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.walletTransactions,
        unwrap: false,
        cancelToken: cancelToken,
        queryParameters: <String, dynamic>{
          if (query.type != null && query.type!.isNotEmpty) 'type': query.type,
          if (query.category != null && query.category!.isNotEmpty)
            'category': query.category,
          if (query.status != null && query.status!.isNotEmpty)
            'status': query.status,
          if (query.fromDate != null && query.fromDate!.isNotEmpty)
            'fromDate': query.fromDate,
          if (query.toDate != null && query.toDate!.isNotEmpty)
            'toDate': query.toDate,
          'page': query.page,
          'limit': query.limit,
        },
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseTransactionsPage(raw);
      }
      throw const WalletFailure('Invalid wallet transactions response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WalletTransactionEntity> fetchTransactionById(
    String transactionId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.walletTransactionById(transactionId),
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseTransaction(raw);
      }
      throw const WalletFailure('Wallet transaction details unavailable.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WalletTopupSessionEntity> createTopupOrder({
    required double amount,
    required String idempotencyKey,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.walletTopupCreateOrder,
        unwrap: false,
        data: <String, dynamic>{
          'amount': amount,
          'currency': 'INR',
          'idempotencyKey': idempotencyKey,
        },
      );
      if (raw is Map<String, dynamic>) {
        final session = WalletModels.parseTopupOrder(raw);
        if (session.razorpayOrderId.isEmpty ||
            session.keyId.isEmpty ||
            session.amountInPaise <= 0) {
          throw const WalletFailure(
            'Incomplete Razorpay top-up session returned by backend.',
          );
        }
        return session;
      }
      throw const WalletFailure('Could not initialize wallet top-up order.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WalletTopupVerifyOutcome> verifyTopupPayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.walletTopupVerify,
        unwrap: false,
        data: <String, dynamic>{
          'transactionId': transactionId,
          'razorpayOrderId': razorpayOrderId,
          'razorpayPaymentId': razorpayPaymentId,
          'razorpaySignature': razorpaySignature,
        },
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseVerifyOrReconcile(raw);
      }
      throw const WalletFailure('Invalid top-up verification response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> failOrCancelTopup({
    String? transactionId,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    required bool cancelled,
    String? reason,
  }) async {
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.walletTopupFail,
        unwrap: false,
        data: <String, dynamic>{
          if (transactionId != null && transactionId.isNotEmpty)
            'transactionId': transactionId,
          if (razorpayOrderId != null && razorpayOrderId.isNotEmpty)
            'razorpayOrderId': razorpayOrderId,
          if (razorpayPaymentId != null && razorpayPaymentId.isNotEmpty)
            'razorpayPaymentId': razorpayPaymentId,
          'cancelled': cancelled,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } catch (_) {
      // Allow UI recovery cleanly if offline
    }
  }

  Future<WalletTopupVerifyOutcome> reconcileTopup(String transactionId) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.walletTopupReconcile(transactionId),
        unwrap: false,
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseVerifyOrReconcile(raw);
      }
      throw const WalletFailure('Unable to reconcile wallet top-up status.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<WalletEligibilityEntity> checkCheckoutEligibility(
    CheckoutValidateRequest request,
  ) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.walletEligibility,
        data: <String, dynamic>{
          'items': request.items
              .map(
                (i) => <String, dynamic>{
                  'productId': i.productId,
                  if (i.variantId != null) 'variantId': i.variantId,
                  'quantity': i.quantity,
                },
              )
              .toList(growable: false),
          'deliveryAddress': CustomerAddressModel.toCheckoutAddressJson(
              request.deliveryAddress),
          if (request.couponCode != null &&
              request.couponCode!.trim().isNotEmpty)
            'couponCode': request.couponCode!.trim().toUpperCase(),
          'deliverySpeed': request.deliverySpeed.backendValue,
          'unloadingOptions': <String, dynamic>{
            'required': request.unloadingRequired,
            'floor': 0,
            'hasLift': true,
          },
          'isBusinessOrder': request.isBusinessOrder,
          if (request.gstin != null && request.gstin!.trim().isNotEmpty)
            'gstin': request.gstin!.trim().toUpperCase(),
          if (request.companyName != null &&
              request.companyName!.trim().isNotEmpty)
            'companyName': request.companyName!.trim(),
        },
      );
      if (raw is Map<String, dynamic>) {
        return WalletModels.parseEligibility(raw);
      }
      throw const WalletFailure('Unable to verify wallet eligibility.');
    } catch (e) {
      throw _mapError(e);
    }
  }
}
