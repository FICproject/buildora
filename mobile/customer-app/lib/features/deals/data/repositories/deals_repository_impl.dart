import 'package:dio/dio.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../domain/entities/deal_entities.dart';
import '../../domain/repositories/deals_repository.dart';
import '../datasources/deals_remote_datasource.dart';

class DealsRepositoryImpl implements DealsRepository {
  final DealsRemoteDataSource _remoteDataSource;

  const DealsRepositoryImpl({required DealsRemoteDataSource remoteDataSource})
      : _remoteDataSource = remoteDataSource;

  @override
  Future<DealsCatalogData> fetchDeals() async {
    try {
      return await _remoteDataSource.fetchDeals();
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to load deals & offers.'));
    }
  }

  @override
  Future<DealOfferDetail> fetchOfferDetail(String idOrCode) async {
    try {
      return await _remoteDataSource.fetchOfferDetail(idOrCode);
    } catch (e) {
      throw Exception(_extractMsg(e, 'Offer not found or expired.'));
    }
  }

  @override
  Future<DealOfferValidationResult> validateOffer({
    String? code,
    String? promotionId,
    double subtotal = 0,
  }) async {
    try {
      return await _remoteDataSource.validateOffer(
        code: code,
        promotionId: promotionId,
        subtotal: subtotal,
      );
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to validate offer right now.'));
    }
  }

  String _extractMsg(Object e, String fallback) {
    if (e is DioException && e.error is ApiException) {
      final msg = (e.error as ApiException).message;
      if (msg.isNotEmpty) return msg;
    }
    return fallback;
  }
}
