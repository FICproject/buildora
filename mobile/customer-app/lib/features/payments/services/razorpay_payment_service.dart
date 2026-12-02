import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorpaySdkSuccess {
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const RazorpaySdkSuccess({
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.razorpaySignature,
  });
}

class RazorpaySdkFailure {
  final int code;
  final String message;
  final bool isCancelled;

  const RazorpaySdkFailure({
    required this.code,
    required this.message,
    this.isCancelled = false,
  });
}

/// Clean abstraction over `razorpay_flutter` ^1.4.7 so production builds invoke
/// the real native SDK while widget/unit tests can inject deterministic callbacks.
abstract class RazorpayPaymentService {
  void attachListeners({
    required void Function(RazorpaySdkSuccess response) onSuccess,
    required void Function(RazorpaySdkFailure failure) onError,
    required void Function(String walletName) onExternalWallet,
  });

  void openCheckout(Map<String, dynamic> options);

  void clearListeners();
}

class NativeRazorpayPaymentService implements RazorpayPaymentService {
  Razorpay? _instance;

  Razorpay _ensureInstance() => _instance ??= Razorpay();

  @override
  void attachListeners({
    required void Function(RazorpaySdkSuccess response) onSuccess,
    required void Function(RazorpaySdkFailure failure) onError,
    required void Function(String walletName) onExternalWallet,
  }) {
    final sdk = _ensureInstance();
    sdk.clear();

    sdk.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse resp) {
      onSuccess(
        RazorpaySdkSuccess(
          razorpayOrderId: (resp.orderId ?? '').trim(),
          razorpayPaymentId: (resp.paymentId ?? '').trim(),
          razorpaySignature: (resp.signature ?? '').trim(),
        ),
      );
    });

    sdk.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse resp) {
      final code = resp.code ?? Razorpay.UNKNOWN_ERROR;
      final msg = (resp.message ?? '').trim();
      final cancelled = code == Razorpay.PAYMENT_CANCELLED ||
          msg.toLowerCase().contains('cancel');
      onError(
        RazorpaySdkFailure(
          code: code,
          message: msg.isNotEmpty
              ? msg
              : (cancelled
                  ? 'Payment cancelled by customer.'
                  : 'Payment could not be completed.'),
          isCancelled: cancelled,
        ),
      );
    });

    sdk.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse resp) {
      onExternalWallet((resp.walletName ?? 'External Wallet').trim());
    });
  }

  @override
  void openCheckout(Map<String, dynamic> options) {
    try {
      _ensureInstance().open(options);
    } catch (e) {
      debugPrint('[RazorpayPaymentService] Failed opening Razorpay SDK: $e');
      rethrow;
    }
  }

  @override
  void clearListeners() {
    _instance?.clear();
  }
}
