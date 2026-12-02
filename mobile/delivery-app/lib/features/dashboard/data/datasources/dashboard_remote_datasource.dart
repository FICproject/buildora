import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../models/dashboard_models.dart';

class DashboardRemoteDataSource {
  final ApiClient _apiClient;

  const DashboardRemoteDataSource(this._apiClient);

  Future<PartnerDashboardSnapshot> fetchDashboard() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(ApiEndpoints.dashboard);
      return DashboardPayloadParser.parseDashboard(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PartnerDashboardSnapshot> updateAvailability({
    required bool online,
    required bool locationReady,
  }) async {
    try {
      final res = await _apiClient.dio.patch<dynamic>(
        ApiEndpoints.availability,
        data: {
          'online': online,
          'locationReady': locationReady,
        },
      );
      final map = _asMap(res.data);
      final dashRaw = map['dashboard'];
      if (dashRaw is Map<String, dynamic>) {
        return DashboardPayloadParser.parseDashboard(dashRaw);
      }
      throw const UnknownAppException('Missing updated dashboard payload.');
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<Uint8List> fetchProfilePhotoBytes(String photoPath) async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        photoPath,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) {
        throw const UnknownAppException('Profile photo unavailable.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const UnknownAppException('Unexpected server response format.');
  }
}
