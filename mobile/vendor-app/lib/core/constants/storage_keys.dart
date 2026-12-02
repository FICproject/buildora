/// Keys used for secure and non-sensitive local storage.
///
/// Security boundary:
/// - [SecureStorageKeys] holds ONLY credentials/tokens in `FlutterSecureStorage`.
/// - [PreferenceKeys] holds ONLY non-sensitive UI/device preferences in `SharedPreferences`.
abstract final class SecureStorageKeys {
  static const String accessToken = 'buildora_vendor_access_token';
  static const String refreshToken = 'buildora_vendor_refresh_token';
  static const String vendorId = 'buildora_vendor_id';
}

abstract final class PreferenceKeys {
  static const String onboardingCompleted =
      'buildora_vendor_onboarding_completed';
  static const String tenantId = 'buildora_vendor_tenant_id';
  static const String themeMode = 'buildora_vendor_theme_mode';
  static const String compactView = 'buildora_vendor_compact_view';
  static const String lastRealtimeSyncEpochMs = 'buildora_vendor_last_sync_ms';
  static const String pushOptInRequested =
      'buildora_vendor_push_opt_in_requested';
}
