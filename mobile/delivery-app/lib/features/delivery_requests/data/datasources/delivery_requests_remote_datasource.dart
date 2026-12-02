import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/delivery_request_entities.dart';
import '../models/delivery_request_models.dart';

class DeliveryRequestsRemoteDataSource {
  final ApiClient _apiClient;

  const DeliveryRequestsRemoteDataSource(this._apiClient);

  Future<DeliveryRequestsFeedSnapshot> fetchRequests() async {
    try {
      final res =
          await _apiClient.dio.get<dynamic>(ApiEndpoints.deliveryRequests);
      return DeliveryRequestPayloadParser.parseFeed(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> fetchRequestDetail(String id) async {
    try {
      final res = await _apiClient.dio
          .get<dynamic>(ApiEndpoints.deliveryRequestDetail(id));
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> acceptRequest({
    required String orderNumber,
    required String vendorOrderId,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.acceptAssignment(orderNumber),
        data: {'vendorOrderId': vendorOrderId},
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<DeliveryRequestEntity> rejectRequest({
    required String orderNumber,
    required String vendorOrderId,
    String? reason,
  }) async {
    try {
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.rejectAssignment(orderNumber),
        data: {
          'vendorOrderId': vendorOrderId,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
      return DeliveryRequestPayloadParser.parseSingle(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const InvalidResponseException();
  }
}
