import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/delivery_history_entities.dart';
import '../models/delivery_history_models.dart';

class DeliveryHistoryRemoteDataSource {
  final ApiClient _apiClient;

  const DeliveryHistoryRemoteDataSource(this._apiClient);

  Future<DeliveryHistoryFeedSnapshot> fetchHistory(
    DeliveryHistoryQueryParams query,
  ) async {
    try {
      final params = <String, dynamic>{
        'status': query.status.apiValue,
        'sort': query.sort.apiValue,
        'page': query.page,
        'limit': query.limit,
      };
      if (query.search.trim().isNotEmpty) {
        params['search'] = query.search.trim();
      }
      if (query.fromDate != null) {
        params['from'] = _formatYmd(query.fromDate!);
      }
      if (query.toDate != null) {
        params['to'] = _formatYmd(query.toDate!);
      }

      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.deliveryHistory,
        queryParameters: params,
      );
      return DeliveryHistoryPayloadParser.parseFeed(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryHistoryItem> fetchHistoryDetail(String historyId) async {
    try {
      final res = await _apiClient.dio.get<dynamic>(
        ApiEndpoints.deliveryHistoryDetail(historyId),
      );
      return DeliveryHistoryPayloadParser.parseDetailResponse(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  static String _formatYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const InvalidResponseException(
      'Malformed delivery history payload received from backend.',
    );
  }
}
