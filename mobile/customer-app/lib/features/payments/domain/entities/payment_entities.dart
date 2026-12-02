enum PaymentGatewayMode {
  test,
  live,
  unconfigured;

  static PaymentGatewayMode fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    if (upper == 'LIVE') return PaymentGatewayMode.live;
    if (upper == 'TEST') return PaymentGatewayMode.test;
    return PaymentGatewayMode.unconfigured;
  }
}

enum PaymentUiPhase {
  loadingConfig,
  ready,
  creatingOrder,
  gatewayOpen,
  verifying,
  pendingVerification,
  success,
  failed,
  cancelled,
  configError,
}

enum PaymentLifecycleStatus {
  initiated,
  created,
  pending,
  authorized,
  captured,
  success,
  failed,
  cancelled,
  refundPending,
  refunded,
  partiallyRefunded;

  static PaymentLifecycleStatus fromBackend(dynamic raw) {
    final upper = (raw ?? '').toString().trim().toUpperCase();
    return switch (upper) {
      'INITIATED' => PaymentLifecycleStatus.initiated,
      'CREATED' => PaymentLifecycleStatus.created,
      'PENDING' => PaymentLifecycleStatus.pending,
      'AUTHORIZED' => PaymentLifecycleStatus.authorized,
      'CAPTURED' => PaymentLifecycleStatus.captured,
      'SUCCESS' || 'PAID' => PaymentLifecycleStatus.success,
      'FAILED' => PaymentLifecycleStatus.failed,
      'CANCELLED' => PaymentLifecycleStatus.cancelled,
      'REFUND_PENDING' ||
      'REFUND_INITIATED' =>
        PaymentLifecycleStatus.refundPending,
      'REFUNDED' => PaymentLifecycleStatus.refunded,
      'PARTIALLY_REFUNDED' => PaymentLifecycleStatus.partiallyRefunded,
      _ => PaymentLifecycleStatus.pending,
    };
  }

  String get displayLabel => switch (this) {
        PaymentLifecycleStatus.initiated => 'Initiated',
        PaymentLifecycleStatus.created => 'Order Created',
        PaymentLifecycleStatus.pending => 'Pending Verification',
        PaymentLifecycleStatus.authorized => 'Authorized (Awaiting Capture)',
        PaymentLifecycleStatus.captured => 'Captured',
        PaymentLifecycleStatus.success => 'Verified & Paid',
        PaymentLifecycleStatus.failed => 'Failed',
        PaymentLifecycleStatus.cancelled => 'Cancelled',
        PaymentLifecycleStatus.refundPending => 'Refund Pending',
        PaymentLifecycleStatus.refunded => 'Refunded',
        PaymentLifecycleStatus.partiallyRefunded => 'Partially Refunded',
      };
}

class RazorpayEnabledMethods {
  final bool upi;
  final bool upiIntent;
  final bool card;
  final bool netbanking;
  final bool wallet;
  final bool paylater;

  const RazorpayEnabledMethods({
    this.upi = false,
    this.upiIntent = false,
    this.card = false,
    this.netbanking = false,
    this.wallet = false,
    this.paylater = false,
  });

  bool get hasAnyMethod =>
      upi || upiIntent || card || netbanking || wallet || paylater;
}

class RazorpayGatewayConfig {
  final bool configured;
  final PaymentGatewayMode mode;
  final String? keyId;
  final String? maskedKeyId;
  final RazorpayEnabledMethods enabledMethods;
  final String? upiUnavailableReason;
  final String message;

  const RazorpayGatewayConfig({
    required this.configured,
    required this.mode,
    this.keyId,
    this.maskedKeyId,
    this.enabledMethods = const RazorpayEnabledMethods(),
    this.upiUnavailableReason,
    this.message = '',
  });
}

class RazorpayCreatedOrderSession {
  final String razorpayOrderId;
  final int amountInPaise;
  final String currency;
  final String receipt;
  final String status;
  final String keyId;
  final String buildoraOrderId;
  final String orderNumber;
  final bool duplicatePrevented;

  const RazorpayCreatedOrderSession({
    required this.razorpayOrderId,
    required this.amountInPaise,
    this.currency = 'INR',
    this.receipt = '',
    this.status = 'created',
    required this.keyId,
    required this.buildoraOrderId,
    required this.orderNumber,
    this.duplicatePrevented = false,
  });

  double get amountInRupees => amountInPaise / 100.0;
}

class PaymentVerificationOutcome {
  final bool verified;
  final bool pendingVerification;
  final bool alreadyPaid;
  final bool duplicatePrevented;
  final String? paymentId;
  final String? razorpayOrderId;
  final String? buildoraOrderId;
  final String? orderNumber;
  final String paymentMethod;
  final String? paymentChannelDetails;
  final double? amountPaid;
  final String? timestamp;
  final String message;

  const PaymentVerificationOutcome({
    required this.verified,
    this.pendingVerification = false,
    this.alreadyPaid = false,
    this.duplicatePrevented = false,
    this.paymentId,
    this.razorpayOrderId,
    this.buildoraOrderId,
    this.orderNumber,
    this.paymentMethod = 'RAZORPAY',
    this.paymentChannelDetails,
    this.amountPaid,
    this.timestamp,
    this.message = '',
  });
}

class PaymentAttemptEntity {
  final String id;
  final String orderId;
  final String orderNumber;
  final int attemptNumber;
  final String paymentMethod;
  final String? verifiedGatewayMethod;
  final String? paymentChannelDetails;
  final PaymentLifecycleStatus status;
  final double amount;
  final int amountInPaise;
  final String currency;
  final String? receipt;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? razorpayRefundId;
  final double? refundAmount;
  final bool razorpaySignatureVerified;
  final String? failureReason;
  final String createdAt;
  final String? authorizedAt;
  final String? paidAt;
  final String? verifiedAt;

  const PaymentAttemptEntity({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    this.attemptNumber = 1,
    this.paymentMethod = 'RAZORPAY',
    this.verifiedGatewayMethod,
    this.paymentChannelDetails,
    required this.status,
    required this.amount,
    required this.amountInPaise,
    this.currency = 'INR',
    this.receipt,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.razorpayRefundId,
    this.refundAmount,
    this.razorpaySignatureVerified = false,
    this.failureReason,
    this.createdAt = '',
    this.authorizedAt,
    this.paidAt,
    this.verifiedAt,
  });
}

class OrderPaymentHistorySnapshot {
  final String orderId;
  final String orderNumber;
  final String orderStatus;
  final String paymentMethod;
  final PaymentLifecycleStatus paymentStatus;
  final String? refundStatus;
  final double payableAmount;
  final String currency;
  final bool canRetryPayment;
  final List<PaymentAttemptEntity> attempts;

  const OrderPaymentHistorySnapshot({
    required this.orderId,
    required this.orderNumber,
    required this.orderStatus,
    this.paymentMethod = 'RAZORPAY',
    required this.paymentStatus,
    this.refundStatus,
    required this.payableAmount,
    this.currency = 'INR',
    this.canRetryPayment = false,
    this.attempts = const [],
  });
}
