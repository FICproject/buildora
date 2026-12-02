import '../entities/membership_entities.dart';

/// Contract for BUILDORA 60 Membership & Subscription API operations.
abstract class MembershipRepository {
  Future<List<MembershipPlan>> fetchPlans();

  Future<List<MembershipBenefitItem>> fetchBenefits();

  Future<MembershipStatusSummary> fetchStatus();

  Future<MembershipHistoryPage> fetchHistory({int page = 1, int limit = 20});

  Future<MembershipTransaction> fetchTransactionDetail(String transactionId);

  Future<MembershipPurchaseOrderSession> createPurchaseOrder({
    required String planCode,
    required String action,
    String? idempotencyKey,
  });

  Future<MembershipVerificationOutcome> verifyPurchasePayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  });

  Future<void> markPurchaseFailed({
    required String transactionId,
    required bool cancelled,
    String? reason,
    String? razorpayPaymentId,
  });

  Future<MembershipVerificationOutcome> reconcilePurchase(String transactionId);
}
