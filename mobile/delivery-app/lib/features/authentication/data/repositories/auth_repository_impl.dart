import 'dart:convert';
import '../../../../core/auth/token_storage.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_models.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final TokenStorage _tokenStorage;

  const AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required TokenStorage tokenStorage,
  })  : _remote = remote,
        _tokenStorage = tokenStorage;

  @override
  Future<OtpRequestResult> requestOtp({
    required String phone,
    required String purpose,
  }) {
    return _remote.requestOtp(phone: phone, purpose: purpose);
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required String phone,
    required String otp,
    required String purpose,
    String? challengeToken,
  }) async {
    final result = await _remote.verifyOtp(
      phone: phone,
      otp: otp,
      purpose: purpose,
      challengeToken: challengeToken,
    );

    if (purpose == 'LOGIN') {
      await _persistVerifiedSession(result);
    }
    return result;
  }

  @override
  Future<OtpVerifyResult> registerPartner(
    RegisterPartnerPayload payload,
  ) async {
    final result = await _remote.registerPartner(payload);
    await _persistVerifiedSession(result);
    return result;
  }

  @override
  Future<String?> refreshAccessToken(String refreshToken) async {
    final freshToken = await _remote.refreshAccessToken(refreshToken);
    if (freshToken != null && freshToken.isNotEmpty) {
      await _tokenStorage.saveAccessToken(freshToken);
    }
    return freshToken;
  }

  @override
  Future<AuthSessionResult> fetchSession() async {
    final result = await _remote.fetchSession();
    if (result.authenticated && result.partner != null) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final model = DeliveryPartnerUserModel(
          id: result.partner!.id,
          tenantId: result.partner!.tenantId,
          fullName: result.partner!.fullName,
          phone: result.partner!.phone,
          email: result.partner!.email,
          city: result.partner!.city,
          state: result.partner!.state,
          pincode: result.partner!.pincode,
          referralCode: result.partner!.referralCode,
          role: result.partner!.role,
          status: result.partner!.status,
          kycStatus: result.partner!.kycStatus,
          rejectionReason: result.partner!.rejectionReason,
          suspensionReason: result.partner!.suspensionReason,
          isPhoneVerified: result.partner!.isPhoneVerified,
          termsAccepted: result.partner!.termsAccepted,
          lastLoginAt: result.partner!.lastLoginAt,
          createdAt: result.partner!.createdAt,
        );
        await _tokenStorage.saveSession(
          accessToken: token,
          profileJson: jsonEncode(model.toJson()),
        );
      }
    }
    return result;
  }

  @override
  Future<void> logout({String? refreshToken}) async {
    try {
      final storedRefresh =
          refreshToken ?? await _tokenStorage.getRefreshToken();
      await _remote.logout(refreshToken: storedRefresh);
    } finally {
      await _tokenStorage.clearSession();
    }
  }

  Future<void> _persistVerifiedSession(OtpVerifyResult result) async {
    final partner = result.partner;
    final token = result.accessToken;
    if (partner == null || token == null || token.isEmpty) {
      throw const UnknownAppException('Authentication session missing.');
    }
    if (!partner.isDeliveryPartnerRole) {
      await _tokenStorage.clearSession();
      throw const ForbiddenException(
        'Access denied: only Delivery Partner accounts can sign in to this app.',
      );
    }
    final model = DeliveryPartnerUserModel(
      id: partner.id,
      tenantId: partner.tenantId,
      fullName: partner.fullName,
      phone: partner.phone,
      email: partner.email,
      city: partner.city,
      state: partner.state,
      pincode: partner.pincode,
      referralCode: partner.referralCode,
      role: partner.role,
      status: partner.status,
      kycStatus: partner.kycStatus,
      rejectionReason: partner.rejectionReason,
      suspensionReason: partner.suspensionReason,
      isPhoneVerified: partner.isPhoneVerified,
      termsAccepted: partner.termsAccepted,
      lastLoginAt: partner.lastLoginAt,
      createdAt: partner.createdAt,
    );
    await _tokenStorage.saveSession(
      accessToken: token,
      refreshToken: result.refreshToken,
      profileJson: jsonEncode(model.toJson()),
    );
  }
}
