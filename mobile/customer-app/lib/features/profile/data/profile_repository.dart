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

    final id = (json['id'] ?? '').toString().trim();
    final phone = (json['phone'] ?? '').toString().trim();
    final digitsPhone = phone.replaceAll(RegExp(r'\D'), '');
    final clean10 = digitsPhone.length >= 10
        ? digitsPhone.substring(digitsPhone.length - 10)
        : digitsPhone;
    final isSeedDemo =
        id == 'cust-9876543210' || id == 'cust-demo-1' || clean10 == '9876543210';

    bool isSyntheticName(String candidate) {
      if (isSeedDemo) return false;
      final norm = candidate.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      return norm == 'buildora customer' || norm == 'arjun verma';
    }

    final rawFirst = (json['firstName'] ?? '').toString().trim();
    final rawLast = (json['lastName'] ?? '').toString().trim();
    final combined = [rawFirst, rawLast].where((e) => e.isNotEmpty).join(' ').trim();
    final rawName = (json['name'] ?? '').toString().trim();
    final resolvedName = combined.isNotEmpty && !isSyntheticName(combined)
        ? combined
        : (rawName.isNotEmpty && !isSyntheticName(rawName) ? rawName : '');

    final rawEmail = (json['email'] ?? '').toString().trim();
    final lowerEmail = rawEmail.toLowerCase();
    final isSyntheticEmail = !isSeedDemo &&
        (RegExp(r'^customer(?:\.\d+)?@buildora\.com$').hasMatch(lowerEmail) ||
            lowerEmail == 'arjun.verma@buildora.com');
    final email = isSyntheticEmail ? '' : rawEmail;

    final rawVerifiedContractor = json['isVerifiedContractor'] ??
        json['verifiedContractor'] ??
        json['contractorVerified'];

    return CustomerProfileEntity(
      id: id,
      name: resolvedName,
      phone: phone,
      email: email,
      avatarUrl: (json['avatarUrl'] ?? '').toString().trim(),
      isPhoneVerified: json['isPhoneVerified'] is bool
          ? json['isPhoneVerified'] as bool
          : false,
      isEmailVerified: json['isEmailVerified'] is bool
          ? json['isEmailVerified'] as bool
          : email.isNotEmpty,
      isVerifiedContractor:
          rawVerifiedContractor is bool ? rawVerifiedContractor : null,
      gstin: (json['gstin'] ?? '').toString().trim(),
      businessName: (json['businessName'] ?? '').toString().trim(),
      walletBalance: (json['walletBalance'] as num?)?.toDouble() ?? 0,
      rewardPoints: (json['rewardPoints'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'ACTIVE').toString().trim(),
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
