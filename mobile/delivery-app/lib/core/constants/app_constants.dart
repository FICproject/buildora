/// Domain & storage constants aligned with BUILDORA 60 ecosystem conventions.
class AppConstants {
  AppConstants._();

  static const String brandTitle = 'BUILDORA 60';
  static const String partnerSubtitle = 'Delivery Partner';
  static const String appDisplayName = 'BUILDORA 60 Delivery Partner';
  static const String brandTagline = '60-Minute Construction Logistics';
  static const String defaultTenantId = 'tenant-buildora-blr';
  static const String supportPhone = '18006028453';

  // Secure storage keys (strictly isolated from `mobile/customer-app` keys).
  static const String secureAccessTokenKey = 'buildora_dp_access_token';
  static const String secureRefreshTokenKey = 'buildora_dp_refresh_token';
  static const String secureSessionJsonKey = 'buildora_dp_session_json';

  // SharedPreferences keys (non-sensitive preferences only).
  static const String prefOnboardingCompletedKey =
      'buildora_dp_onboarding_done';
  static const String prefThemeModeKey = 'buildora_dp_theme_mode';
  static const String prefLocaleCodeKey = 'buildora_dp_locale_code';
  static const String prefNotificationsOptInKey =
      'buildora_dp_notifications_opt_in';

  // Backend vehicle type keys aligned with `VEHICLE_CAPACITY_SPECS` in NestJS.
  static const List<String> backendVehicleTypes = <String>[
    'TWO_WHEELER',
    'MINI_TRUCK',
    'TATA_ACE',
    'PICKUP_VEHICLE',
    'LIGHT_COMMERCIAL_VEHICLE',
    'HEAVY_GOODS_VEHICLE',
  ];
}
