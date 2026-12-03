import 'dart:typed_data';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import 'models/commerce_models.dart';

class CommerceApiService {
  const CommerceApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<VendorInvoiceModel>> fetchInvoices() {
    return _apiClient.get<List<VendorInvoiceModel>>(
      ApiEndpoints.vendorInvoices,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map((e) =>
                VendorInvoiceModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      },
    );
  }

  Future<Uint8List> downloadInvoicePdf(String invoiceId) {
    return _apiClient.downloadBytes(ApiEndpoints.vendorInvoicePdf(invoiceId));
  }

  Future<List<VendorReturnModel>> fetchReturns({String? status}) {
    return _apiClient.get<List<VendorReturnModel>>(
      ApiEndpoints.vendorReturns,
      queryParameters: <String, dynamic>{
        if (status != null && status.isNotEmpty && status != 'ALL')
          'status': status,
      },
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
                (e) => VendorReturnModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      },
    );
  }

  Future<VendorReturnModel> updateReturnStatus({
    required String returnId,
    required String status,
    bool restockDecision = false,
    String? rejectionReason,
  }) {
    return _apiClient.put<VendorReturnModel>(
      ApiEndpoints.vendorReturnStatus(returnId),
      data: <String, dynamic>{
        'status': status,
        'restockDecision': restockDecision,
        if (rejectionReason != null && rejectionReason.trim().isNotEmpty)
          'rejectionReason': rejectionReason.trim(),
      },
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorReturnModel.fromJson(map);
      },
    );
  }

  Future<List<CommerceProductSummary>> fetchProducts() {
    return _apiClient.get<List<CommerceProductSummary>>(
      ApiEndpoints.vendorProducts,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  CommerceProductSummary.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false);
      },
    );
  }

  Future<List<BulkTierDraft>> updateBulkPricing({
    required String productId,
    required List<BulkTierDraft> tiers,
    bool isBulkEligible = true,
  }) {
    return _apiClient.put<List<BulkTierDraft>>(
      ApiEndpoints.vendorProductBulkPricing(productId),
      data: <String, dynamic>{
        'bulkPricing': tiers.map((t) => t.toJson()).toList(),
        'isBulkEligible': isBulkEligible,
      },
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : const <dynamic>[];
        return raw
            .whereType<Map>()
            .map((e) => BulkTierDraft.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      },
    );
  }

  Future<List<VendorPromotionModel>> fetchPromotions() {
    return _apiClient.get<List<VendorPromotionModel>>(
      ApiEndpoints.vendorPromotions,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  VendorPromotionModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false);
      },
    );
  }

  Future<VendorPromotionModel> createPromotion({
    required String title,
    String description = '',
    required String discountType,
    required double discountValue,
    required String startDate,
    required String endDate,
    String bannerText = '',
  }) {
    return _apiClient.post<VendorPromotionModel>(
      ApiEndpoints.vendorPromotions,
      data: <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
        'discountType': discountType,
        'discountValue': discountValue,
        'startDate': startDate,
        'endDate': endDate,
        if (bannerText.trim().isNotEmpty) 'bannerText': bannerText.trim(),
      },
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorPromotionModel.fromJson(map);
      },
    );
  }

  Future<VendorPromotionModel> updatePromotionStatus({
    required String promoId,
    required String status,
  }) {
    return _apiClient.put<VendorPromotionModel>(
      ApiEndpoints.vendorPromotionStatus(promoId),
      data: <String, dynamic>{'status': status},
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorPromotionModel.fromJson(map);
      },
    );
  }

  Future<List<CommerceProductSummary>> fetchNewLaunches() {
    return _apiClient.get<List<CommerceProductSummary>>(
      ApiEndpoints.vendorNewLaunches,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  CommerceProductSummary.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false);
      },
    );
  }

  Future<CommerceProductSummary> addNewLaunch(String productId) {
    return _apiClient.post<CommerceProductSummary>(
      ApiEndpoints.vendorNewLaunchItem(productId),
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return CommerceProductSummary.fromJson(map);
      },
    );
  }

  Future<void> removeNewLaunch(String productId) {
    return _apiClient.delete<void>(
      ApiEndpoints.vendorNewLaunchItem(productId),
      parser: (_) {},
    );
  }

  Future<List<VendorCustomerSummary>> fetchCustomers() {
    return _apiClient.get<List<VendorCustomerSummary>>(
      ApiEndpoints.vendorCustomers,
      parser: (dynamic data) {
        final raw = data is Map && data['data'] is List
            ? data['data'] as List<dynamic>
            : (data is List ? data : const <dynamic>[]);
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  VendorCustomerSummary.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(growable: false);
      },
    );
  }

  Future<({double averageRating, List<VendorProductReviewModel> reviews})>
      fetchReviews() {
    return _apiClient
        .get<({double averageRating, List<VendorProductReviewModel> reviews})>(
      ApiEndpoints.vendorReviews,
      parser: (dynamic data) {
        final map = data is Map
            ? Map<String, dynamic>.from(data)
            : const <String, dynamic>{};
        final avg = (map['averageRating'] as num?)?.toDouble() ?? 5.0;
        final raw = map['data'] is List
            ? map['data'] as List<dynamic>
            : const <dynamic>[];
        return (
          averageRating: avg,
          reviews: raw
              .whereType<Map>()
              .map(
                (e) => VendorProductReviewModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }

  Future<VendorProductReviewModel> replyToReview({
    required String reviewId,
    required String message,
  }) {
    return _apiClient.post<VendorProductReviewModel>(
      ApiEndpoints.vendorReviewReply(reviewId),
      data: <String, dynamic>{'message': message.trim()},
      parser: (dynamic data) {
        final map = data is Map && data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : Map<String, dynamic>.from(data as Map);
        return VendorProductReviewModel.fromJson(map);
      },
    );
  }
}
