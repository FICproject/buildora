import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../utils/logger.dart';

/// Encrypted key-value storage wrapper for tokens and session metadata ONLY.
///
/// Never stores passwords, authoritative balances, or non-sensitive UI preferences.
class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e, st) {
      AppLogger.error('SecureStorage', 'Failed reading key $key', e, st);
      throw const StorageException('Unable to read secure session data.');
    }
  }

  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (e, st) {
      AppLogger.error('SecureStorage', 'Failed writing key $key', e, st);
      throw const StorageException('Unable to save secure session data.');
    }
  }

  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (e, st) {
      AppLogger.error('SecureStorage', 'Failed deleting key $key', e, st);
      throw const StorageException('Unable to clear secure session data.');
    }
  }

  Future<void> clearAllSessionKeys() async {
    try {
      await Future.wait([
        _storage.delete(key: AppConstants.secureAccessTokenKey),
        _storage.delete(key: AppConstants.secureRefreshTokenKey),
        _storage.delete(key: AppConstants.secureSessionJsonKey),
      ]);
    } catch (e, st) {
      AppLogger.error('SecureStorage', 'Failed clearing session keys', e, st);
      throw const StorageException('Unable to clear device session safely.');
    }
  }
}
