import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../addresses/data/models/address_models.dart';
import '../../domain/entities/checkout_entities.dart';
import '../../domain/repositories/checkout_repository.dart';
import '../models/checkout_models.dart';

class CheckoutRemoteDataSource {
  final BuildoraApiClient _apiClient;

  CheckoutRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  CheckoutFailure _mapError(Object err) {
    if (err is CheckoutFailure) return err;
    if (err is TimeoutException) {
      return CheckoutFailure(
        err.message,
        code: 'TIMEOUT',
        isTimeout: true,
      );
    }
    if (err is ApiException) {
      return CheckoutFailure(
        err.message,
        code: err.code ?? 'CHECKOUT_ERROR',
      );
    }
    return const CheckoutFailure(
      'Unable to complete checkout request right now. Please try again.',
    );
  }

  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  ) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.validateCheckout,
        unwrap: false,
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
          if (request.isBusinessOrder &&
              request.gstin != null &&
              request.gstin!.trim().isNotEmpty)
            'gstin': request.gstin!.trim().toUpperCase(),
          if (request.isBusinessOrder &&
              request.companyName != null &&
              request.companyName!.trim().isNotEmpty)
            'companyName': request.companyName!.trim(),
          'applyWallet': request.applyWallet,
        },
      );
      if (raw is Map<String, dynamic>) {
        return CheckoutModels.fromValidateEnvelope(raw, request.deliverySpeed);
      }
      throw const CheckoutFailure('Invalid checkout validation response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.validateCoupon,
        unwrap: false,
        data: <String, dynamic>{
          'code': code.trim().toUpperCase(),
          'cartSubtotal': cartSubtotal,
        },
      );
      if (raw is Map<String, dynamic>) {
        final ok = raw['success'] == true;
        final msg = (raw['message'] ?? '').toString().trim();
        final coupon = CheckoutModels.tryParseCoupon(raw['data']);
        return (
          success: ok && coupon != null,
          message: msg.isNotEmpty
              ? msg
              : (ok ? 'Coupon applied!' : 'Invalid coupon code.'),
          coupon: coupon,
        );
      }
      throw const CheckoutFailure('Invalid coupon validation response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.orders,
        unwrap: false,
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
          if (request.isBusinessOrder &&
              request.gstin != null &&
              request.gstin!.trim().isNotEmpty)
            'gstin': request.gstin!.trim().toUpperCase(),
          if (request.isBusinessOrder &&
              request.companyName != null &&
              request.companyName!.trim().isNotEmpty)
            'companyName': request.companyName!.trim(),
          'applyWallet': request.applyWallet,
          'walletBalanceToUse': validatedSnapshot.summary?.walletUsed ?? 0,
          'paymentMethod': (request.applyWallet &&
                  (validatedSnapshot.walletConfig?.fullWalletCovered ?? false))
              ? 'WALLET'
              : 'COD',
          'reserveOnly': false,
          'idempotencyKey': idempotencyKey,
        },
      );
      if (raw is Map<String, dynamic>) {
        final data = raw['data'] is Map<String, dynamic>
            ? raw['data'] as Map<String, dynamic>
            : raw;
        return CheckoutModels.parseOrder(
          data,
          duplicatePrevented: raw['duplicatePrevented'] == true,
        );
      }
      throw const CheckoutFailure('Invalid order creation response.');
    } catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders() async {
    try {
      final raw = await _apiClient.get<dynamic>(ApiEndpoints.orders);
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(CheckoutModels.parseOrder)
          .toList(growable: false);
    } catch (e) {
      throw _mapError(e);
    }
  }
}
