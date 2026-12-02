import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/dio_client.dart';
import '../domain/entities/customer_profile.dart';
import '../domain/entities/profile_security_entities.dart';
import 'profile_repository.dart';

/// Repository handling profile image storage operations, verified Dual-OTP
/// phone number updates, and masked security audit logs.
class ProfileSecurityRepository {
  static const int maxAvatarBytes = 5 * 1024 * 1024;
  static const Set<String> allowedAvatarExts = {'jpg', 'jpeg', 'png', 'webp'};

  final BuildoraApiClient _apiClient;

  const ProfileSecurityRepository({required BuildoraApiClient apiClient})
      : _apiClient = apiClient;

  static String? validateAvatarFile({
    required String fileName,
    required int fileSizeBytes,
  }) {
    final clean = fileName.trim();
    final dot = clean.lastIndexOf('.');
    final ext = dot >= 0 ? clean.substring(dot + 1).toLowerCase() : '';
    if (!allowedAvatarExts.contains(ext)) {
      return 'Only JPG, PNG, or WEBP profile images are supported.';
    }
    if (fileSizeBytes <= 0) {
      return 'Selected image file is empty.';
    }
    if (fileSizeBytes > maxAvatarBytes) {
      return 'Profile image size must not exceed 5 MB.';
    }
    return null;
  }

  Future<CustomerProfileEntity> uploadAvatar({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final multipart = bytes != null
          ? MultipartFile.fromBytes(bytes, filename: fileName)
          : await MultipartFile.fromFile(filePath!, filename: fileName);

      final formData = FormData.fromMap({'file': multipart});
      final raw = await _apiClient.postMultipart<dynamic>(
        ApiEndpoints.customerProfileAvatar,
        formData: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call((sent / total).clamp(0.0, 1.0));
          }
        },
      );

      if (raw is Map) {
        return ProfileRepository.fromJson(Map<String, dynamic>.from(raw));
      }
      throw Exception('Unable to parse updated profile photo response.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to upload profile photo.'));
    }
  }

  Future<CustomerProfileEntity> removeAvatar() async {
    try {
      final raw = await _apiClient.delete<dynamic>(
        ApiEndpoints.customerProfileAvatar,
      );
      if (raw is Map) {
        return ProfileRepository.fromJson(Map<String, dynamic>.from(raw));
      }
      throw Exception('Unable to parse remove photo response.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to remove profile photo.'));
    }
  }

  Future<PhoneChangeInitiateResult> initiatePhoneChange({
    required String newPhone,
    String? currentPhone,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeInitiate,
        data: <String, dynamic>{
          'newPhone': newPhone.trim(),
          if (currentPhone != null && currentPhone.trim().isNotEmpty)
            'currentPhone': currentPhone.trim(),
        },
        unwrap: false,
      );
      final map = raw is Map<String, dynamic>
          ? raw
          : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});
      return PhoneChangeInitiateResult(
        success: map['success'] == true,
        message:
            (map['message'] ?? 'Unable to initiate phone change.').toString(),
        sessionId: map['sessionId']?.toString(),
        maskedOldPhone: map['maskedOldPhone']?.toString(),
        maskedNewPhone: map['maskedNewPhone']?.toString(),
        cooldownSeconds: (map['cooldownSeconds'] as num?)?.toInt() ?? 30,
        devOtpHint: map['devOtpHint']?.toString(),
      );
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to initiate phone change.'));
    }
  }

  Future<PhoneChangeStepResult> verifyOldPhone({
    required String sessionId,
    required String otp,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeVerifyOld,
        data: <String, dynamic>{
          'sessionId': sessionId,
          'otp': otp.trim(),
        },
        unwrap: false,
      );
      return _parseStepResult(raw, 'Unable to verify current mobile OTP.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to verify current mobile OTP.'));
    }
  }

  Future<PhoneChangeStepResult> verifyNewPhone({
    required String sessionId,
    required String otp,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeVerifyNew,
        data: <String, dynamic>{
          'sessionId': sessionId,
          'otp': otp.trim(),
        },
        unwrap: false,
      );
      return _parseStepResult(raw, 'Unable to verify new mobile OTP.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to verify new mobile OTP.'));
    }
  }

  Future<PhoneChangeStepResult> resendOtp({
    required String sessionId,
    required String target,
  }) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeResend,
        data: <String, dynamic>{
          'sessionId': sessionId,
          'target': target,
        },
        unwrap: false,
      );
      return _parseStepResult(raw, 'Unable to resend OTP.');
    } catch (e) {
      throw Exception(_extractMsg(e, 'Unable to resend OTP.'));
    }
  }

  Future<PhoneChangeStepResult> confirmPhoneChange(String sessionId) async {
    try {
      final raw = await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeConfirm,
        data: <String, dynamic>{'sessionId': sessionId},
        unwrap: false,
      );
      final map = raw is Map<String, dynamic>
          ? raw
          : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});
      final userRaw = map['user'];
      CustomerProfileEntity? parsedProfile;
      if (userRaw is Map) {
        parsedProfile =
            ProfileRepository.fromJson(Map<String, dynamic>.from(userRaw));
      }
      return PhoneChangeStepResult(
        success: map['success'] == true,
        message: (map['message'] ?? 'Phone number confirmation completed.')
            .toString(),
        newPhone: map['newPhone']?.toString(),
        updatedProfile: parsedProfile,
      );
    } catch (e) {
      throw Exception(
          _extractMsg(e, 'Unable to confirm mobile number change.'));
    }
  }

  Future<void> cancelPhoneChange(String sessionId) async {
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.phoneChangeCancel,
        data: <String, dynamic>{'sessionId': sessionId},
        unwrap: false,
      );
    } catch (_) {
      // Best-effort cancel
    }
  }

  Future<List<PhoneChangeAuditEntry>> fetchAuditLogs() async {
    try {
      final raw = await _apiClient.get<dynamic>(
        ApiEndpoints.phoneChangeAuditLogs,
      );
      if (raw is List) {
        return raw.whereType<Map>().map((e) {
          final m = Map<String, dynamic>.from(e);
          return PhoneChangeAuditEntry(
            id: (m['id'] ?? '').toString(),
            action: (m['action'] ?? 'PHONE_NUMBER_CHANGED').toString(),
            oldPhoneMasked: (m['oldPhoneMasked'] ?? '').toString(),
            newPhoneMasked: (m['newPhoneMasked'] ?? '').toString(),
            timestamp: (m['timestamp'] ?? '').toString(),
            status: (m['status'] ?? 'SUCCESS').toString(),
          );
        }).toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  PhoneChangeStepResult _parseStepResult(dynamic raw, String fallbackMsg) {
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});
    return PhoneChangeStepResult(
      success: map['success'] == true,
      message: (map['message'] ?? fallbackMsg).toString(),
      cooldownSeconds: (map['cooldownSeconds'] as num?)?.toInt() ?? 30,
      readyForConfirmation: map['readyForConfirmation'] == true,
      devOtpHint: map['devOtpHint']?.toString(),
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
