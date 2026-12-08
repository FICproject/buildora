import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Wrapper around [FlutterSecureStorage] for sensitive authentication credentials
/// with an in-memory cache to avoid serialized Keystore reads per concurrent HTTP call.
class SecureStorageService {
  static const String _accessTokenKey = 'buildora_customer_access_token';
  static const String _refreshTokenKey = 'buildora_customer_refresh_token';
  static const String _userJsonKey = 'buildora_customer_user_json';
  static const String _expiresAtMsKey = 'buildora_customer_expires_at_ms';
  static const String _guestModeKey = 'buildora_customer_guest_mode';

  final FlutterSecureStorage _storage;
  String? _cachedAccessToken;
  String? _cachedRefreshToken;
  String? _cachedUserJson;
  int? _cachedExpiresAtMs;
  bool? _cachedGuestMode;
  bool _accessLoaded = false;
  bool _refreshLoaded = false;
  bool _userLoaded = false;
  bool _expiresLoaded = false;
  bool _guestLoaded = false;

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

  Future<int?> getSessionExpiresAtMs() async {
    if (_expiresLoaded) return _cachedExpiresAtMs;
    try {
      final raw = await _storage
          .read(key: _expiresAtMsKey)
          .timeout(const Duration(milliseconds: 250));
      _cachedExpiresAtMs = raw != null ? int.tryParse(raw) : null;
    } catch (_) {
      _cachedExpiresAtMs = null;
    }
    _expiresLoaded = true;
    return _cachedExpiresAtMs;
  }

  Future<bool> isGuestMode() async {
    if (_guestLoaded) return _cachedGuestMode ?? false;
    try {
      final raw = await _storage
          .read(key: _guestModeKey)
          .timeout(const Duration(milliseconds: 250));
      _cachedGuestMode = raw == 'true';
    } catch (_) {
      _cachedGuestMode = false;
    }
    _guestLoaded = true;
    return _cachedGuestMode!;
  }

  Future<void> setGuestMode(bool enabled) async {
    _cachedGuestMode = enabled;
    _guestLoaded = true;
    try {
      if (enabled) {
        await _storage
            .write(key: _guestModeKey, value: 'true')
            .timeout(const Duration(milliseconds: 250));
      } else {
        await _storage
            .delete(key: _guestModeKey)
            .timeout(const Duration(milliseconds: 250));
      }
    } catch (_) {
      // Safe no-op when FlutterSecureStorage channel is unavailable in tests.
    }
  }

  Future<void> saveSessionExpirySeconds(int? expiresInSeconds) async {
    if (expiresInSeconds != null && expiresInSeconds > 0) {
      final expMs =
          DateTime.now().millisecondsSinceEpoch + (expiresInSeconds * 1000);
      _cachedExpiresAtMs = expMs;
      _expiresLoaded = true;
      try {
        await _storage
            .write(key: _expiresAtMsKey, value: expMs.toString())
            .timeout(const Duration(milliseconds: 250));
      } catch (_) {}
    }
  }

  Future<void> saveSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userJson,
  }) async {
    _cachedAccessToken = accessToken;
    _accessLoaded = true;
    _cachedGuestMode = false;
    _guestLoaded = true;

    final futures = <Future<void>>[
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.delete(key: _guestModeKey),
    ];

    if (refreshToken != null && refreshToken.isNotEmpty) {
      _cachedRefreshToken = refreshToken;
      _refreshLoaded = true;
      futures.add(_storage.write(key: _refreshTokenKey, value: refreshToken));
    }
    if (userJson != null) {
      _cachedUserJson = userJson;
      _userLoaded = true;
      futures.add(_storage.write(key: _userJsonKey, value: userJson));
    }
    await Future.wait(futures);
  }

  Future<void> saveAccessToken(String token) async {
    _cachedAccessToken = token;
    _accessLoaded = true;
    await _storage.write(key: _accessTokenKey, value: token);
  }

  Future<void> clearSession() async {
    _cachedAccessToken = null;
    _cachedRefreshToken = null;
    _cachedUserJson = null;
    _cachedExpiresAtMs = null;
    _cachedGuestMode = false;
    _accessLoaded = true;
    _refreshLoaded = true;
    _userLoaded = true;
    _expiresLoaded = true;
    _guestLoaded = true;
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _userJsonKey),
      _storage.delete(key: _expiresAtMsKey),
      _storage.delete(key: _guestModeKey),
    ]);
  }
}
