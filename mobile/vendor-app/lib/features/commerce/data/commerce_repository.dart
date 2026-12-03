import 'dart:typed_data';

import 'commerce_api_service.dart';
import 'models/commerce_models.dart';

abstract class CommerceRepository {
  Future<List<VendorInvoiceModel>> fetchInvoices();
  Future<Uint8List> downloadInvoicePdf(String invoiceId);
  Future<List<VendorReturnModel>> fetchReturns({String? status});
  Future<VendorReturnModel> updateReturnStatus({
    required String returnId,
    required String status,
    bool restockDecision = false,
    String? rejectionReason,
  });
  Future<List<CommerceProductSummary>> fetchProducts();
  Future<List<BulkTierDraft>> updateBulkPricing({
    required String productId,
    required List<BulkTierDraft> tiers,
    bool isBulkEligible = true,
  });
  Future<List<VendorPromotionModel>> fetchPromotions();
  Future<VendorPromotionModel> createPromotion({
    required String title,
    String description = '',
    required String discountType,
    required double discountValue,
    required String startDate,
    required String endDate,
    String bannerText = '',
  });
  Future<VendorPromotionModel> updatePromotionStatus({
    required String promoId,
    required String status,
  });
  Future<List<CommerceProductSummary>> fetchNewLaunches();
  Future<CommerceProductSummary> addNewLaunch(String productId);
  Future<void> removeNewLaunch(String productId);
  Future<List<VendorCustomerSummary>> fetchCustomers();
  Future<({double averageRating, List<VendorProductReviewModel> reviews})>
      fetchReviews();
  Future<VendorProductReviewModel> replyToReview({
    required String reviewId,
    required String message,
  });
}

class RemoteCommerceRepository implements CommerceRepository {
  const RemoteCommerceRepository(this._api);

  final CommerceApiService _api;

  @override
  Future<List<VendorInvoiceModel>> fetchInvoices() => _api.fetchInvoices();

  @override
  Future<Uint8List> downloadInvoicePdf(String invoiceId) =>
      _api.downloadInvoicePdf(invoiceId);

  @override
  Future<List<VendorReturnModel>> fetchReturns({String? status}) =>
      _api.fetchReturns(status: status);

  @override
  Future<VendorReturnModel> updateReturnStatus({
    required String returnId,
    required String status,
    bool restockDecision = false,
    String? rejectionReason,
  }) =>
      _api.updateReturnStatus(
        returnId: returnId,
        status: status,
        restockDecision: restockDecision,
        rejectionReason: rejectionReason,
      );

  @override
  Future<List<CommerceProductSummary>> fetchProducts() => _api.fetchProducts();

  @override
  Future<List<BulkTierDraft>> updateBulkPricing({
    required String productId,
    required List<BulkTierDraft> tiers,
    bool isBulkEligible = true,
  }) =>
      _api.updateBulkPricing(
        productId: productId,
        tiers: tiers,
        isBulkEligible: isBulkEligible,
      );

  @override
  Future<List<VendorPromotionModel>> fetchPromotions() =>
      _api.fetchPromotions();

  @override
  Future<VendorPromotionModel> createPromotion({
    required String title,
    String description = '',
    required String discountType,
    required double discountValue,
    required String startDate,
    required String endDate,
    String bannerText = '',
  }) =>
      _api.createPromotion(
        title: title,
        description: description,
        discountType: discountType,
        discountValue: discountValue,
        startDate: startDate,
        endDate: endDate,
        bannerText: bannerText,
      );

  @override
  Future<VendorPromotionModel> updatePromotionStatus({
    required String promoId,
    required String status,
  }) =>
      _api.updatePromotionStatus(promoId: promoId, status: status);

  @override
  Future<List<CommerceProductSummary>> fetchNewLaunches() =>
      _api.fetchNewLaunches();

  @override
  Future<CommerceProductSummary> addNewLaunch(String productId) =>
      _api.addNewLaunch(productId);

  @override
  Future<void> removeNewLaunch(String productId) =>
      _api.removeNewLaunch(productId);

  @override
  Future<List<VendorCustomerSummary>> fetchCustomers() => _api.fetchCustomers();

  @override
  Future<({double averageRating, List<VendorProductReviewModel> reviews})>
      fetchReviews() => _api.fetchReviews();

  @override
  Future<VendorProductReviewModel> replyToReview({
    required String reviewId,
    required String message,
  }) =>
      _api.replyToReview(reviewId: reviewId, message: message);
}
