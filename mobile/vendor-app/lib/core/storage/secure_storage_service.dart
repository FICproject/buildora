import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/storage_keys.dart';

/// Encrypted token storage backed by Android Keystore / iOS Keychain.
///
/// Only authentication tokens and vendor session ID belong here.
/// Non-sensitive UI preferences must go to [PreferencesService].
class SecureStorageService {
  SecureStorageService(this._storage);

  final FlutterSecureStorage _storage;

  /// Creates the platform-hardened [FlutterSecureStorage] instance.
  factory SecureStorageService.createDefault() {
    return SecureStorageService(
      const FlutterSecureStorage(
        aOptions: AndroidOptions(),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock_this_device,
        ),
      ),
    );
  }

  Future<String?> readAccessToken() =>
      _storage.read(key: SecureStorageKeys.accessToken);

  Future<String?> readRefreshToken() =>
      _storage.read(key: SecureStorageKeys.refreshToken);

  Future<String?> readVendorId() =>
      _storage.read(key: SecureStorageKeys.vendorId);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    String? vendorId,
  }) async {
    await _storage.write(
      key: SecureStorageKeys.accessToken,
      value: accessToken,
    );
    await _storage.write(
      key: SecureStorageKeys.refreshToken,
      value: refreshToken,
    );
    if (vendorId != null && vendorId.isNotEmpty) {
      await _storage.write(key: SecureStorageKeys.vendorId, value: vendorId);
    }
  }

  Future<void> saveAccessToken(String accessToken) =>
      _storage.write(key: SecureStorageKeys.accessToken, value: accessToken);

  Future<void> clearSession() async {
    await Future.wait(<Future<void>>[
      _storage.delete(key: SecureStorageKeys.accessToken),
      _storage.delete(key: SecureStorageKeys.refreshToken),
      _storage.delete(key: SecureStorageKeys.vendorId),
    ]);
  }
}
