import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/membership_entities.dart';
import '../models/membership_models.dart';

class MembershipRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const MembershipRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<List<MembershipPlan>> fetchPlans() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.membershipPlans);
    final list = _extractList(raw, key: 'plans');
    return list
        .whereType<Map>()
        .map((e) => MembershipPlanModel.fromJson(Map<String, dynamic>.from(e)))
        .where((p) => p.isActive)
        .toList();
  }

  Future<List<MembershipBenefitItem>> fetchBenefits() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.membershipBenefits);
    final list = _extractList(raw, key: 'benefits');
    return list
        .whereType<Map>()
        .map((e) =>
            MembershipBenefitItemModel.fromJson(Map<String, dynamic>.from(e)))
        .where((b) => b.isActive)
        .toList();
  }

  Future<MembershipStatusSummary> fetchStatus() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.membershipStatus);
    if (raw is Map) {
      return MembershipStatusSummaryModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    return const MembershipStatusSummary();
  }

  Future<MembershipHistoryPage> fetchHistory({
    int page = 1,
    int limit = 20,
  }) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.membershipHistory,
      queryParameters: <String, dynamic>{'page': page, 'limit': limit},
      unwrap: false,
    );
    final map =
        raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{};
    final itemsRaw = map['data'] is List ? map['data'] as List : const [];
    final meta = map['meta'] is Map
        ? Map<String, dynamic>.from(map['meta'] as Map)
        : const <String, dynamic>{};

    final items = itemsRaw
        .whereType<Map>()
        .map((e) =>
            MembershipTransactionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return MembershipHistoryPage(
      items: items,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
      page: (meta['page'] as num?)?.toInt() ?? page,
      limit: (meta['limit'] as num?)?.toInt() ?? limit,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
      hasMore: meta['hasMore'] as bool? ?? false,
    );
  }

  Future<MembershipTransaction> fetchTransactionDetail(
      String transactionId) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.membershipTransactionById(transactionId),
    );
    if (raw is Map) {
      return MembershipTransactionModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw const MembershipFailure(
        'Membership transaction details unavailable.');
  }

  Future<MembershipPurchaseOrderSession> createPurchaseOrder({
    required String planCode,
    required String action,
    String? idempotencyKey,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.membershipCreateOrder,
      data: <String, dynamic>{
        'planCode': planCode,
        'action': action,
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'idempotencyKey': idempotencyKey,
      },
    );
    if (raw is Map) {
      return MembershipPurchaseOrderSessionModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw const MembershipFailure('Unable to create membership order.');
  }

  Future<MembershipVerificationOutcome> verifyPurchasePayment({
    required String transactionId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.membershipVerify,
      data: <String, dynamic>{
        'transactionId': transactionId,
        'razorpayOrderId': razorpayOrderId,
        'razorpayPaymentId': razorpayPaymentId,
        'razorpaySignature': razorpaySignature,
      },
    );
    if (raw is Map) {
      return MembershipVerificationOutcomeModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw const MembershipFailure('Unable to verify membership payment.');
  }

  Future<void> markPurchaseFailed({
    required String transactionId,
    required bool cancelled,
    String? reason,
    String? razorpayPaymentId,
  }) async {
    await _apiClient.post<dynamic>(
      ApiEndpoints.membershipFail,
      data: <String, dynamic>{
        'transactionId': transactionId,
        'cancelled': cancelled,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        if (razorpayPaymentId != null && razorpayPaymentId.isNotEmpty)
          'razorpayPaymentId': razorpayPaymentId,
      },
    );
  }

  Future<MembershipVerificationOutcome> reconcilePurchase(
      String transactionId) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.membershipReconcile(transactionId),
    );
    if (raw is Map) {
      return MembershipVerificationOutcomeModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw const MembershipFailure('Unable to reconcile membership payment.');
  }

  List<dynamic> _extractList(dynamic raw, {required String key}) {
    if (raw is List) return raw;
    if (raw is Map) {
      final inner = raw[key];
      if (inner is List) return inner;
    }
    return const [];
  }
}
