import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Wrapper around [FlutterSecureStorage] for sensitive authentication credentials
/// with an in-memory cache to avoid serialized Keystore reads per concurrent HTTP call.
class SecureStorageService {
  static const String _accessTokenKey = 'buildora_customer_access_token';
  static const String _refreshTokenKey = 'buildora_customer_refresh_token';
  static const String _userJsonKey = 'buildora_customer_user_json';

  final FlutterSecureStorage _storage;
  String? _cachedAccessToken;
  String? _cachedRefreshToken;
  String? _cachedUserJson;
  bool _accessLoaded = false;
  bool _refreshLoaded = false;
  bool _userLoaded = false;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  Future<String?> getAccessToken() async {
    if (_accessLoaded) return _cachedAccessToken;
    _cachedAccessToken = await _storage.read(key: _accessTokenKey);
    _accessLoaded = true;
    return _cachedAccessToken;
  }

  Future<String?> getRefreshToken() async {
    if (_refreshLoaded) return _cachedRefreshToken;
    _cachedRefreshToken = await _storage.read(key: _refreshTokenKey);
    _refreshLoaded = true;
    return _cachedRefreshToken;
  }

  Future<String?> getUserJson() async {
    if (_userLoaded) return _cachedUserJson;
    _cachedUserJson = await _storage.read(key: _userJsonKey);
    _userLoaded = true;
    return _cachedUserJson;
  }

  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    _cachedAccessToken = accessToken;
    _accessLoaded = true;
    await _storage.write(key: _accessTokenKey, value: accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _cachedRefreshToken = refreshToken;
      _refreshLoaded = true;
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
    if (userJson != null) {
      _cachedUserJson = userJson;
      _userLoaded = true;
      await _storage.write(key: _userJsonKey, value: userJson);
    }
  }

  Future<void> saveAccessToken(String token) {
    _cachedAccessToken = token;
    _accessLoaded = true;
    return _storage.write(key: _accessTokenKey, value: token);
  }

  Future<void> clearSession() async {
    _cachedAccessToken = null;
    _cachedRefreshToken = null;
    _cachedUserJson = null;
    _accessLoaded = true;
    _refreshLoaded = true;
    _userLoaded = true;
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _userJsonKey),
    ]);
  }
}
