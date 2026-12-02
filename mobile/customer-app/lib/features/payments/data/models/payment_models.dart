import '../../domain/entities/payment_entities.dart';

double _toDouble(dynamic raw, {double fallback = 0}) {
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

int _toInt(dynamic raw, {int fallback = 0}) {
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

class PaymentModels {
  PaymentModels._();

  static RazorpayGatewayConfig parseGatewayConfig(Map<String, dynamic> json) {
    final methodsRaw = json['enabledMethods'] is Map<String, dynamic>
        ? json['enabledMethods'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return RazorpayGatewayConfig(
      configured: json['configured'] as bool? ?? false,
      mode: PaymentGatewayMode.fromBackend(json['mode']),
      keyId: json['keyId']?.toString().trim(),
      maskedKeyId: json['maskedKeyId']?.toString().trim(),
      enabledMethods: RazorpayEnabledMethods(
        upi: methodsRaw['upi'] as bool? ?? false,
        upiIntent: methodsRaw['upiIntent'] as bool? ?? false,
        card: methodsRaw['card'] as bool? ?? false,
        netbanking: methodsRaw['netbanking'] as bool? ?? false,
        wallet: methodsRaw['wallet'] as bool? ?? false,
        paylater: methodsRaw['paylater'] as bool? ?? false,
      ),
      upiUnavailableReason: json['upiUnavailableReason']?.toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
    );
  }

  static RazorpayCreatedOrderSession parseCreatedOrder(
    Map<String, dynamic> envelopeOrData,
  ) {
    final duplicatePrevented = envelopeOrData['duplicatePrevented'] == true;
    final data = envelopeOrData['data'] is Map<String, dynamic>
        ? envelopeOrData['data'] as Map<String, dynamic>
        : envelopeOrData;

    final orderMap = data['order'] is Map<String, dynamic>
        ? data['order'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return RazorpayCreatedOrderSession(
      razorpayOrderId:
          (data['id'] ?? data['razorpayOrderId'] ?? '').toString().trim(),
      amountInPaise: _toInt(data['amount']),
      currency: (data['currency'] ?? 'INR').toString().trim(),
      receipt: (data['receipt'] ?? '').toString().trim(),
      status: (data['status'] ?? 'created').toString().trim(),
      keyId: (data['keyId'] ?? '').toString().trim(),
      buildoraOrderId:
          (data['buildoraOrderId'] ?? orderMap['id'] ?? '').toString().trim(),
      orderNumber: (data['orderNumber'] ?? orderMap['orderNumber'] ?? '')
          .toString()
          .trim(),
      duplicatePrevented: duplicatePrevented,
    );
  }

  static PaymentVerificationOutcome parseVerificationOutcome(
    Map<String, dynamic> envelopeOrData,
  ) {
    final duplicatePrevented = envelopeOrData['duplicatePrevented'] == true;
    final data = envelopeOrData['data'] is Map<String, dynamic>
        ? envelopeOrData['data'] as Map<String, dynamic>
        : envelopeOrData;

    final orderMap = data['order'] is Map<String, dynamic>
        ? data['order'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final paymentMap = data['payment'] is Map<String, dynamic>
        ? data['payment'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final verified = data['verified'] == true || data['reconciled'] == true;
    final pendingVerification = data['pendingVerification'] == true ||
        (data['status']?.toString().toUpperCase() == 'PENDING_VERIFICATION');

    final paidRaw = orderMap['payableAmount'] ??
        orderMap['grandTotal'] ??
        paymentMap['amount'];

    return PaymentVerificationOutcome(
      verified: verified,
      pendingVerification: pendingVerification,
      alreadyPaid:
          orderMap['paymentStatus']?.toString().toUpperCase() == 'PAID' &&
              verified,
      duplicatePrevented: duplicatePrevented,
      paymentId: (data['paymentId'] ??
              paymentMap['razorpayPaymentId'] ??
              orderMap['razorpayPaymentId'])
          ?.toString()
          .trim(),
      razorpayOrderId: (data['orderId'] ??
              paymentMap['razorpayOrderId'] ??
              orderMap['razorpayOrderId'])
          ?.toString()
          .trim(),
      buildoraOrderId:
          (data['buildoraOrderId'] ?? orderMap['id'])?.toString().trim(),
      orderNumber:
          (data['orderNumber'] ?? orderMap['orderNumber'])?.toString().trim(),
      paymentMethod: (data['paymentMethod'] ??
              orderMap['paymentMethod'] ??
              paymentMap['paymentMethod'] ??
              'RAZORPAY')
          .toString()
          .trim(),
      paymentChannelDetails: (data['paymentChannelDetails'] ??
              orderMap['paymentChannelDetails'] ??
              paymentMap['paymentChannelDetails'])
          ?.toString()
          .trim(),
      amountPaid: paidRaw != null ? _toDouble(paidRaw) : null,
      timestamp: (data['timestamp'] ??
              paymentMap['paidAt'] ??
              paymentMap['verifiedAt'])
          ?.toString()
          .trim(),
      message: (data['message'] ??
              envelopeOrData['message'] ??
              (verified
                  ? 'Payment verified successfully!'
                  : pendingVerification
                      ? 'Payment confirmation is pending verification.'
                      : 'Payment could not be verified yet.'))
          .toString()
          .trim(),
    );
  }

  static PaymentAttemptEntity parseAttempt(Map<String, dynamic> json) {
    return PaymentAttemptEntity(
      id: (json['id'] ?? '').toString().trim(),
      orderId: (json['orderId'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      attemptNumber: _toInt(json['attemptNumber'], fallback: 1),
      paymentMethod: (json['paymentMethod'] ?? 'RAZORPAY').toString().trim(),
      verifiedGatewayMethod: json['verifiedGatewayMethod']?.toString().trim(),
      paymentChannelDetails: json['paymentChannelDetails']?.toString().trim(),
      status: PaymentLifecycleStatus.fromBackend(json['status']),
      amount: _toDouble(json['amount']),
      amountInPaise: _toInt(json['amountInPaise']),
      currency: (json['currency'] ?? 'INR').toString().trim(),
      receipt: json['receipt']?.toString().trim(),
      razorpayOrderId: json['razorpayOrderId']?.toString().trim(),
      razorpayPaymentId: json['razorpayPaymentId']?.toString().trim(),
      razorpayRefundId: json['razorpayRefundId']?.toString().trim(),
      refundAmount:
          json['refundAmount'] != null ? _toDouble(json['refundAmount']) : null,
      razorpaySignatureVerified:
          json['razorpaySignatureVerified'] as bool? ?? false,
      failureReason: json['failureReason']?.toString().trim(),
      createdAt: (json['createdAt'] ?? '').toString().trim(),
      authorizedAt: json['authorizedAt']?.toString().trim(),
      paidAt: json['paidAt']?.toString().trim(),
      verifiedAt: json['verifiedAt']?.toString().trim(),
    );
  }

  static OrderPaymentHistorySnapshot parseOrderHistory(
    Map<String, dynamic> json,
  ) {
    final attemptsRaw = json['attempts'];
    final attempts = <PaymentAttemptEntity>[];
    if (attemptsRaw is List) {
      for (final raw in attemptsRaw) {
        if (raw is Map<String, dynamic>) {
          attempts.add(parseAttempt(raw));
        }
      }
    }

    return OrderPaymentHistorySnapshot(
      orderId: (json['orderId'] ?? '').toString().trim(),
      orderNumber: (json['orderNumber'] ?? '').toString().trim(),
      orderStatus: (json['orderStatus'] ?? '').toString().trim(),
      paymentMethod: (json['paymentMethod'] ?? 'RAZORPAY').toString().trim(),
      paymentStatus: PaymentLifecycleStatus.fromBackend(json['paymentStatus']),
      refundStatus: json['refundStatus']?.toString().trim(),
      payableAmount: _toDouble(json['payableAmount']),
      currency: (json['currency'] ?? 'INR').toString().trim(),
      canRetryPayment: json['canRetryPayment'] as bool? ?? false,
      attempts: attempts,
    );
  }
}
