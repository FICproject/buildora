import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';

/// Non-sensitive application preferences backed by `SharedPreferences`.
///
/// Never store JWTs, refresh tokens, passwords, OTPs, Aadhaar, PAN,
/// or bank account data here.
class PreferencesService {
  PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  /// Returns `true` when the vendor has already completed or skipped first-time onboarding.
  bool getOnboardingCompleted() =>
      _prefs.getBool(PreferenceKeys.onboardingCompleted) ?? false;

  Future<bool> setOnboardingCompleted(bool completed) =>
      _prefs.setBool(PreferenceKeys.onboardingCompleted, completed);

  Future<bool> resetOnboarding() =>
      _prefs.remove(PreferenceKeys.onboardingCompleted);

  String? getTenantId() => _prefs.getString(PreferenceKeys.tenantId);

  Future<bool> setTenantId(String tenantId) =>
      _prefs.setString(PreferenceKeys.tenantId, tenantId);

  bool getCompactView() => _prefs.getBool(PreferenceKeys.compactView) ?? false;

  Future<bool> setCompactView(bool enabled) =>
      _prefs.setBool(PreferenceKeys.compactView, enabled);

  String? getThemeModeName() => _prefs.getString(PreferenceKeys.themeMode);

  Future<bool> setThemeModeName(String modeName) =>
      _prefs.setString(PreferenceKeys.themeMode, modeName);

  int? getLastRealtimeSyncEpochMs() =>
      _prefs.getInt(PreferenceKeys.lastRealtimeSyncEpochMs);

  Future<bool> setLastRealtimeSyncEpochMs(int epochMs) =>
      _prefs.setInt(PreferenceKeys.lastRealtimeSyncEpochMs, epochMs);

  bool getPushOptInRequested() =>
      _prefs.getBool(PreferenceKeys.pushOptInRequested) ?? false;

  Future<bool> setPushOptInRequested(bool value) =>
      _prefs.setBool(PreferenceKeys.pushOptInRequested, value);

  Future<bool> clearAllNonSensitive() => _prefs.clear();
}
