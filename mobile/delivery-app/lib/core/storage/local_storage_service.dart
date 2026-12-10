import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../errors/app_exception.dart';
import '../utils/logger.dart';

/// Non-sensitive preferences storage backed by [SharedPreferences].
///
/// Strictly restricted to onboarding flag, theme preference, locale code, and UI settings.
/// Never stores tokens, KYC docs, or authoritative delivery/earnings state.
class LocalStorageService {
  final SharedPreferences _prefs;

  const LocalStorageService(this._prefs);

  bool get hasCompletedOnboarding =>
      _prefs.getBool(AppConstants.prefOnboardingCompletedKey) ?? false;

  Future<void> setOnboardingCompleted(bool value) async {
    try {
      await _prefs.setBool(AppConstants.prefOnboardingCompletedKey, value);
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Failed saving onboarding status', e, st);
      throw const StorageException('Unable to persist onboarding preference.');
    }
  }

  String get themeModePreference =>
      _prefs.getString(AppConstants.prefThemeModeKey) ?? 'system';

  String? get explicitThemeModePreference =>
      _prefs.getString(AppConstants.prefThemeModeKey);

  Future<void> setThemeModePreference(String mode) async {
    try {
      await _prefs.setString(AppConstants.prefThemeModeKey, mode);
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Failed saving theme mode', e, st);
      throw const StorageException('Unable to persist theme preference.');
    }
  }

  String get localeCode =>
      _prefs.getString(AppConstants.prefLocaleCodeKey) ?? 'en';

  Future<void> setLocaleCode(String code) async {
    try {
      await _prefs.setString(AppConstants.prefLocaleCodeKey, code);
    } catch (e, st) {
      AppLogger.error('LocalStorage', 'Failed saving locale', e, st);
      throw const StorageException('Unable to persist language preference.');
    }
  }

  bool get notificationsOptIn =>
      _prefs.getBool(AppConstants.prefNotificationsOptInKey) ?? true;

  Future<void> setNotificationsOptIn(bool value) async {
    try {
      await _prefs.setBool(AppConstants.prefNotificationsOptInKey, value);
    } catch (e, st) {
      AppLogger.error(
          'LocalStorage', 'Failed saving notifications pref', e, st);
      throw const StorageException('Unable to persist notification setting.');
    }
  }

  static const String _regDraftKey = 'dp_registration_draft_v1';

  String? get registrationDraftJson => _prefs.getString(_regDraftKey);

  Future<void> saveRegistrationDraftJson(String json) async {
    try {
      await _prefs.setString(_regDraftKey, json);
    } catch (_) {
      // Non-fatal draft cache failure
    }
  }

  Future<void> clearRegistrationDraft() async {
    try {
      await _prefs.remove(_regDraftKey);
    } catch (_) {
      // Non-fatal
    }
  }
}
