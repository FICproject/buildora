import 'package:dio/dio.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../addresses/data/models/address_models.dart';
import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_repository.dart';
import '../models/payment_models.dart';

class PaymentRemoteDataSource {
  final BuildoraApiClient _apiClient;

  PaymentRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  PaymentFailure _mapError(Object err) {
    if (err is PaymentFailure) return err;
    if (err is TimeoutException) {
      return PaymentFailure(
        err.message,
        code: 'TIMEOUT',
        isNetworkTimeout: true,
      );
    }
    if (err is ApiException) {
      final code = (err.code ?? '').toUpperCase();
      final isConfig = code == 'RAZORPAY_CONFIG_INVALID' ||
          code == 'RAZORPAY_AUTH_FAILED' ||
          err.message.toLowerCase().contains('razorpay_key_id');
      return PaymentFailure(
        err.message,
        code: code.isNotEmpty ? code : 'PAYMENT_ERROR',
        isConfigError: isConfig,
      );
    }
    return const PaymentFailure(
      'Unable to process payment request right now. Please check your connection and try again.',
    );
  }

  Future<RazorpayGatewayConfig> fetchRazorpayConfig({
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.razorpayConfig,
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return PaymentModels.parseGatewayConfig(raw);
      }
      throw const PaymentFailure('Invalid Razorpay config response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<RazorpayCreatedOrderSession> createRazorpayOrder(
    CreateRazorpayOrderInput input,
  ) async {
    try {
      final body = input.buildoraOrderId != null &&
              input.buildoraOrderId!.trim().isNotEmpty
          ? <String, dynamic>{
              'buildoraOrderId': input.buildoraOrderId!.trim(),
              if (input.preferredMethod != null)
                'paymentMethod': input.preferredMethod,
              'idempotencyKey': input.idempotencyKey,
            }
          : <String, dynamic>{
              'items': (input.items ?? const [])
                  .map(
                    (i) => <String, dynamic>{
                      'productId': i.productId,
                      if (i.variantId != null) 'variantId': i.variantId,
                      'quantity': i.quantity,
                    },
                  )
                  .toList(growable: false),
              if (input.deliveryAddress != null)
                'deliveryAddress': CustomerAddressModel.toCheckoutAddressJson(
                  input.deliveryAddress!,
                ),
              if (input.couponCode != null &&
                  input.couponCode!.trim().isNotEmpty)
                'couponCode': input.couponCode!.trim().toUpperCase(),
              'deliverySpeed': input.deliverySpeed.backendValue,
              'unloadingOptions': <String, dynamic>{
                'required': input.unloadingRequired,
                'floor': 0,
              },
              'isBusinessOrder': input.isBusinessOrder,
              if (input.isBusinessOrder &&
                  input.gstin != null &&
                  input.gstin!.trim().isNotEmpty)
                'gstin': input.gstin!.trim().toUpperCase(),
              if (input.isBusinessOrder &&
                  input.companyName != null &&
                  input.companyName!.trim().isNotEmpty)
                'companyName': input.companyName!.trim(),
              if (input.customerEmail != null &&
                  input.customerEmail!.trim().isNotEmpty)
                'customerEmail': input.customerEmail!.trim(),
              if (input.applyWallet) 'applyWallet': true,
              if (input.applyWallet && input.walletBalanceToUse > 0)
                'walletBalanceToUse': input.walletBalanceToUse,
              'paymentMethod': input.preferredMethod ?? 'RAZORPAY',
              'idempotencyKey': input.idempotencyKey,
            };

      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.razorpayOrder,
        unwrap: false,
        data: body,
      );
      if (raw is Map<String, dynamic>) {
        final session = PaymentModels.parseCreatedOrder(raw);
        if (session.razorpayOrderId.isEmpty ||
            session.keyId.isEmpty ||
            session.amountInPaise <= 0) {
          throw const PaymentFailure(
            'Backend returned incomplete Razorpay order session.',
            code: 'INVALID_SESSION',
          );
        }
        return session;
      }
      throw const PaymentFailure('Failed to initiate Razorpay payment order.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<PaymentVerificationOutcome> verifyPayment(
    VerifyRazorpayPaymentInput input,
  ) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.razorpayVerify,
        unwrap: false,
        data: <String, dynamic>{
          'razorpayOrderId': input.razorpayOrderId,
          'razorpayPaymentId': input.razorpayPaymentId,
          'razorpaySignature': input.razorpaySignature,
          if (input.buildoraOrderId != null &&
              input.buildoraOrderId!.trim().isNotEmpty)
            'buildoraOrderId': input.buildoraOrderId!.trim(),
        },
      );
      if (raw is Map<String, dynamic>) {
        return PaymentModels.parseVerificationOutcome(raw);
      }
      throw const PaymentFailure('Invalid payment verification response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> recordPaymentFailure(FailRazorpayPaymentInput input) async {
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.razorpayFail,
        unwrap: false,
        data: <String, dynamic>{
          if (input.razorpayOrderId != null &&
              input.razorpayOrderId!.isNotEmpty)
            'razorpayOrderId': input.razorpayOrderId,
          if (input.buildoraOrderId != null &&
              input.buildoraOrderId!.isNotEmpty)
            'buildoraOrderId': input.buildoraOrderId,
          'cancelled': input.cancelled,
          if (input.reason != null && input.reason!.trim().isNotEmpty)
            'reason': input.reason!.trim(),
        },
      );
    } catch (_) {
      // Never block UI recovery if fail notification hits transient offline condition.
    }
  }

  Future<PaymentVerificationOutcome> reconcileOrderPayment(
    String orderIdOrNumber,
  ) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.razorpayReconcile(orderIdOrNumber),
        unwrap: false,
      );
      if (raw is Map<String, dynamic>) {
        return PaymentModels.parseVerificationOutcome(raw);
      }
      throw const PaymentFailure('Unable to reconcile payment status.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<OrderPaymentHistorySnapshot> fetchOrderPaymentHistory(
    String orderIdOrNumber, {
    CancelToken? cancelToken,
  }) async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.orderPaymentHistory(orderIdOrNumber),
        cancelToken: cancelToken,
      );
      if (raw is Map<String, dynamic>) {
        return PaymentModels.parseOrderHistory(raw);
      }
      throw const PaymentFailure('Unable to fetch order payment history.');
    } catch (e) {
      throw _mapError(e);
    }
  }
}
