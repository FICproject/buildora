import '../../../../core/api/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/deal_entities.dart';
import '../models/deal_models.dart';

class DealsRemoteDataSource {
  final BuildoraApiClient _apiClient;

  const DealsRemoteDataSource({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<DealsCatalogData> fetchDeals() async {
    final raw = await _apiClient.get<dynamic>(ApiEndpoints.deals);
    if (raw is Map) {
      return DealsCatalogDataModel.fromJson(Map<String, dynamic>.from(raw));
    }
    return const DealsCatalogData();
  }

  Future<DealOfferDetail> fetchOfferDetail(String idOrCode) async {
    final raw = await _apiClient.get<dynamic>(
      ApiEndpoints.dealOrOfferById(idOrCode),
    );
    if (raw is Map) {
      return DealOfferDetailModel.fromJson(Map<String, dynamic>.from(raw));
    }
    throw Exception('Offer details unavailable.');
  }

  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  }) async {
    final raw = await _apiClient.post<dynamic>(
      ApiEndpoints.validateOffer,
      data: <String, dynamic>{
        if (code != null && code.isNotEmpty) 'code': code,
        if (promotionId != null && promotionId.isNotEmpty)
          'promotionId': promotionId,
        'subtotal': subtotal,
      },
    );
    if (raw is Map) {
      return DealOfferValidationResultModel.fromJson(
          Map<String, dynamic>.from(raw));
    }
    throw Exception('Unable to validate offer.');
  }
}
