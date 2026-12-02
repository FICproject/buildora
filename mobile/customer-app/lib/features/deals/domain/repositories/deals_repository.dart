import '../entities/deal_entities.dart';

abstract class DealsRepository {
  Future<DealsCatalogData> fetchDeals();

  Future<DealOfferDetail> fetchOfferDetail(String idOrCode);

  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  });
}
