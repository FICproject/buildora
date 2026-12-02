import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';

/// Abstraction over [SecureStorageService] dedicated to auth tokens and partner session snapshot.
class TokenStorage {
  final SecureStorageService _secureStorage;

  const TokenStorage(this._secureStorage);

  Future<String?> getAccessToken() =>
      _secureStorage.read(AppConstants.secureAccessTokenKey);

  Future<void> saveAccessToken(String token) =>
      _secureStorage.write(AppConstants.secureAccessTokenKey, token);

  Future<String?> getRefreshToken() =>
      _secureStorage.read(AppConstants.secureRefreshTokenKey);

  Future<void> saveRefreshToken(String token) =>
      _secureStorage.write(AppConstants.secureRefreshTokenKey, token);

  Future<String?> getSessionProfileJson() =>
      _secureStorage.read(AppConstants.secureSessionJsonKey);

  Future<void> saveSession({
    required String accessToken,
    String? refreshToken,
    String? profileJson,
  }) async {
    await _secureStorage.write(AppConstants.secureAccessTokenKey, accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _secureStorage.write(
          AppConstants.secureRefreshTokenKey, refreshToken);
    }
    if (profileJson != null && profileJson.isNotEmpty) {
      await _secureStorage.write(
          AppConstants.secureSessionJsonKey, profileJson);
    }
  }

  Future<void> clearSession() => _secureStorage.clearAllSessionKeys();
}
