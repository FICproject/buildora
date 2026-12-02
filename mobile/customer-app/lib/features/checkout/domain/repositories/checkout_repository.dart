import '../../../addresses/domain/entities/address_entities.dart';
import '../../../cart/domain/entities/cart_entities.dart';
import '../entities/checkout_entities.dart';

class CheckoutFailure implements Exception {
  final String message;
  final String code;
  final bool isTimeout;

  const CheckoutFailure(
    this.message, {
    this.code = 'CHECKOUT_ERROR',
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

class CheckoutValidateRequest {
  final List<CartItemEntity> items;
  final CustomerAddress deliveryAddress;
  final String? couponCode;
  final CheckoutDeliverySpeed deliverySpeed;
  final bool unloadingRequired;
  final bool isBusinessOrder;
  final String? gstin;
  final String? companyName;
  final bool applyWallet;

  const CheckoutValidateRequest({
    required this.items,
    required this.deliveryAddress,
    this.couponCode,
    this.deliverySpeed = CheckoutDeliverySpeed.asap60,
    this.unloadingRequired = false,
    this.isBusinessOrder = false,
    this.gstin,
    this.companyName,
    this.applyWallet = false,
  });
}

abstract class CheckoutRepository {
  Future<CheckoutValidationSnapshot> validateCheckout(
    CheckoutValidateRequest request,
  );

  Future<({bool success, String message, CheckoutCoupon? coupon})>
      validateCoupon({
    required String code,
    required double cartSubtotal,
  });

  Future<CheckoutSubmittedOrder> placeCodOrder({
    required CheckoutValidateRequest request,
    required CheckoutValidationSnapshot validatedSnapshot,
    required String idempotencyKey,
  });

  Future<List<CheckoutSubmittedOrder>> fetchRecentOrders();
}
