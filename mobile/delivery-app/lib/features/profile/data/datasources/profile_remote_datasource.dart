import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/profile_entities.dart';
import '../models/profile_models.dart';

class ProfileRemoteDataSource {
  final ApiClient _apiClient;

  const ProfileRemoteDataSource(this._apiClient);

  Future<PartnerProfileSnapshot> fetchProfile() async {
    try {
      final res = await _apiClient.dio.get<dynamic>(ApiEndpoints.profile);
      return ProfilePayloadParser.parseProfile(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PartnerProfileSnapshot> updatePersonalProfile({
    String? fullName,
    String? email,
    String? residentialAddress,
    String? district,
    String? city,
    String? state,
    String? pincode,
  }) async {
    try {
      final body = <String, dynamic>{
        if (fullName != null) 'fullName': fullName.trim(),
        if (email != null) 'email': email.trim(),
        if (residentialAddress != null)
          'residentialAddress': residentialAddress.trim(),
        if (district != null) 'district': district.trim(),
        if (city != null) 'city': city.trim(),
        if (state != null) 'state': state.trim(),
        if (pincode != null) 'pincode': pincode.trim(),
      };
      final res = await _apiClient.dio.patch<dynamic>(
        ApiEndpoints.profile,
        data: body,
      );
      return ProfilePayloadParser.parseProfile(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PartnerProfileSnapshot> uploadProfilePhoto({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    try {
      final form = FormData.fromMap(<String, dynamic>{
        'file': MultipartFile.fromBytes(
          bytes,
          filename: fileName,
          contentType: DioMediaType.parse(mimeType),
        ),
      });
      final res = await _apiClient.dio.post<dynamic>(
        ApiEndpoints.profilePhoto,
        data: form,
      );
      return ProfilePayloadParser.parseProfile(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<PartnerProfileSnapshot> removeProfilePhoto() async {
    try {
      final res =
          await _apiClient.dio.delete<dynamic>(ApiEndpoints.profilePhoto);
      return ProfilePayloadParser.parseProfile(_asMap(res.data));
    } on DioException catch (e) {
      throw ErrorMapper.fromDioException(e);
    }
  }

  Future<Uint8List?> fetchOwnProfilePhotoBytes() async {
    try {
      final res = await _apiClient.dio.get<List<int>>(
        ApiEndpoints.profilePhotoFile,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data == null || data.isEmpty) return null;
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      return null;
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const InvalidResponseException(
        'Unexpected profile API response shape.');
  }
}
