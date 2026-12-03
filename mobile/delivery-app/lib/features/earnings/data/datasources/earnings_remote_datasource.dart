import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/earnings_entities.dart';
import '../models/earnings_models.dart';

class EarningsRemoteDataSource {
  final ApiClient _apiClient;

  const EarningsRemoteDataSource(this._apiClient);

  Future<EarningsSummarySnapshot> fetchSummary({
    required EarningsPeriodFilter period,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    try {
      final params = <String, dynamic>{'period': period.apiValue};
      if (fromDate != null) params['from'] = _ymd(fromDate);
      if (toDate != null) params['to'] = _ymd(toDate);
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsSummary,
        queryParameters: params,
      );
      return EarningsPayloadParser.parseSummary(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryEarningsFeedSnapshot> fetchDeliveryEarnings({
    String status = 'COMPLETED',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) async {
    try {
      final params = <String, dynamic>{
        'status': status,
        'page': page,
        'limit': limit,
      };
      if (fromDate != null) params['from'] = _ymd(fromDate);
      if (toDate != null) params['to'] = _ymd(toDate);
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsDeliveries,
        queryParameters: params,
      );
      return EarningsPayloadParser.parseDeliveryEarnings(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryEarningRecord> fetchDeliveryEarningDetail(String id) async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsDeliveryDetail(id),
      );
      final raw = _asMap(res.data);
      final data = raw['data'];
      if (data is Map) {
        return EarningsPayloadParser.parseDeliveryEarningItem(
          Map<String, dynamic>.from(data),
        );
      }
      throw const InvalidResponseException(
        'Malformed delivery earning detail response.',
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PartnerWalletSnapshot> fetchWallet({
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) async {
    try {
      final params = <String, dynamic>{'page': page, 'limit': limit};
      if (fromDate != null) params['from'] = _ymd(fromDate);
      if (toDate != null) params['to'] = _ymd(toDate);
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsWallet,
        queryParameters: params,
      );
      return EarningsPayloadParser.parseWallet(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SettlementsFeedSnapshot> fetchSettlements({
    String status = 'ALL',
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) async {
    try {
      final params = <String, dynamic>{
        'status': status,
        'page': page,
        'limit': limit,
      };
      if (search.trim().isNotEmpty) params['search'] = search.trim();
      if (fromDate != null) params['from'] = _ymd(fromDate);
      if (toDate != null) params['to'] = _ymd(toDate);
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsSettlements,
        queryParameters: params,
      );
      return EarningsPayloadParser.parseSettlements(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<SettlementRecordEntity> fetchSettlementDetail(
    String settlementId,
  ) async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsSettlementDetail(settlementId),
      );
      return EarningsPayloadParser.parseSettlementDetailResponse(
        _asMap(res.data),
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<FinancialTransactionsSnapshot> fetchTransactions({
    String type = 'ALL',
    DateTime? fromDate,
    DateTime? toDate,
    int page = 1,
    int limit = 15,
  }) async {
    try {
      final params = <String, dynamic>{
        'type': type,
        'page': page,
        'limit': limit,
      };
      if (fromDate != null) params['from'] = _ymd(fromDate);
      if (toDate != null) params['to'] = _ymd(toDate);
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.earningsTransactions,
        queryParameters: params,
      );
      return EarningsPayloadParser.parseTransactions(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<IncentivesSnapshot> fetchIncentives() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.earningsIncentives);
      return EarningsPayloadParser.parseIncentives(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  static String _ymd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const InvalidResponseException(
      'Malformed financial payload received from backend.',
    );
  }
}
