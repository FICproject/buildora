import 'package:dio/dio.dart';
import '../../../addresses/domain/entities/address_entities.dart';
import '../../../cart/domain/entities/cart_entities.dart';
import '../../../checkout/domain/entities/checkout_entities.dart';
import '../entities/payment_entities.dart';

class PaymentFailure implements Exception {
  final String message;
  final String code;
  final bool isConfigError;
  final bool isNetworkTimeout;

  const PaymentFailure(
    this.message, {
    this.code = 'PAYMENT_ERROR',
    this.isConfigError = false,
    this.isNetworkTimeout = false,
  });

  @override
  String toString() => message;
}

class CreateRazorpayOrderInput {
  final String? buildoraOrderId;
  final List<CartItemEntity>? items;
  final CustomerAddress? deliveryAddress;
  final String? couponCode;
  final CheckoutDeliverySpeed deliverySpeed;
  final bool unloadingRequired;
  final bool isBusinessOrder;
  final String? gstin;
  final String? companyName;
  final String? customerEmail;
  final String? preferredMethod;
  final bool applyWallet;
  final double walletBalanceToUse;
  final String idempotencyKey;

  const CreateRazorpayOrderInput({
    this.buildoraOrderId,
    this.items,
    this.deliveryAddress,
    this.couponCode,
    this.deliverySpeed = CheckoutDeliverySpeed.asap60,
    this.unloadingRequired = false,
    this.isBusinessOrder = false,
    this.gstin,
    this.companyName,
    this.customerEmail,
    this.preferredMethod,
    this.applyWallet = false,
    this.walletBalanceToUse = 0,
    required this.idempotencyKey,
  });
}

class VerifyRazorpayPaymentInput {
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;
  final String? buildoraOrderId;

  const VerifyRazorpayPaymentInput({
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.razorpaySignature,
    this.buildoraOrderId,
  });
}

class FailRazorpayPaymentInput {
  final String? razorpayOrderId;
  final String? buildoraOrderId;
  final bool cancelled;
  final String? reason;

  const FailRazorpayPaymentInput({
    this.razorpayOrderId,
    this.buildoraOrderId,
    this.cancelled = false,
    this.reason,
  });
}

abstract class PaymentRepository {
  Future<RazorpayGatewayConfig> fetchRazorpayConfig({CancelToken? cancelToken});

  Future<RazorpayCreatedOrderSession> createRazorpayOrder(
    CreateRazorpayOrderInput input,
  );

  Future<PaymentVerificationOutcome> verifyPayment(
    VerifyRazorpayPaymentInput input,
  );

  Future<void> recordPaymentFailure(FailRazorpayPaymentInput input);

  Future<PaymentVerificationOutcome> reconcileOrderPayment(
    String orderIdOrNumber,
  );

  Future<OrderPaymentHistorySnapshot> fetchOrderPaymentHistory(
    String orderIdOrNumber, {
    CancelToken? cancelToken,
  });
}
