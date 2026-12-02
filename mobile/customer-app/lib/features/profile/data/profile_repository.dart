import 'package:dio/dio.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/dio_client.dart';
import '../../membership/data/models/membership_models.dart';
import '../../membership/domain/entities/membership_entities.dart';
import '../domain/entities/customer_profile.dart';

class ProfileRepository {
  final BuildoraApiClient _apiClient;

  const ProfileRepository({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  Future<CustomerProfileEntity> fetchProfile() async {
    try {
      final raw = await _apiClient.get<dynamic>(ApiEndpoints.customerProfile);
      if (raw is Map) {
        return fromJson(Map<String, dynamic>.from(raw));
      }
      throw Exception('Unable to parse customer profile.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to load customer profile.'));
    }
  }

  Future<CustomerProfileEntity> updateProfile({
    required String name,
    required String email,
    required String gstin,
    required String businessName,
  }) async {
    try {
      final raw = await _apiClient.put<dynamic>(
        ApiEndpoints.customerProfile,
        data: <String, dynamic>{
          'name': name.trim(),
          'email': email.trim(),
          'gstin': gstin.trim().toUpperCase(),
          'businessName': businessName.trim(),
        },
      );
      if (raw is Map) {
        return fromJson(Map<String, dynamic>.from(raw));
      }
      return await fetchProfile();
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to update profile.'));
    }
  }

  static CustomerProfileEntity fromJson(Map<String, dynamic> json) {
    final memRaw = json['membership'];
    final mem = memRaw is Map
        ? MembershipStatusSummaryModel.fromJson(
            Map<String, dynamic>.from(memRaw))
        : const MembershipStatusSummary();

    final email = (json['email'] ?? '').toString().trim();

    return CustomerProfileEntity(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Buildora Customer').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: email,
      avatarUrl: (json['avatarUrl'] ?? '').toString().trim(),
      isPhoneVerified: json['isPhoneVerified'] is bool
          ? json['isPhoneVerified'] as bool
          : true,
      isEmailVerified: json['isEmailVerified'] is bool
          ? json['isEmailVerified'] as bool
          : email.isNotEmpty,
      gstin: (json['gstin'] ?? '').toString(),
      businessName: (json['businessName'] ?? '').toString(),
      walletBalance: (json['walletBalance'] as num?)?.toDouble() ?? 0,
      rewardPoints: (json['rewardPoints'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'ACTIVE').toString(),
      createdAt: json['createdAt']?.toString(),
      membership: mem,
    );
  }

  String _extractMsg(Object e, String fallback) {
    if (e is DioException && e.error is ApiException) {
      final msg = (e.error as ApiException).message;
      if (msg.isNotEmpty) return msg;
    } else if (e is ApiException && e.message.isNotEmpty) {
      return e.message;
    }
    return fallback;
  }
}
