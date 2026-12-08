import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../config/environment.dart';
import '../constants/app_constants.dart';
import '../core/auth/auth_foundation_notifier.dart';
import '../core/network/dio_client.dart';
import '../core/storage/local_cache_service.dart';
import '../core/storage/secure_storage_service.dart';

/// App configuration provider (overridable in tests or build flavors).
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final environmentProvider = Provider<AppEnvironment>((ref) {
  return ref.watch(appConfigProvider).env;
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    try {
      return ref.watch(localCacheProvider).getThemeMode();
    } catch (_) {
      return ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      await ref.read(localCacheProvider).saveThemeMode(mode);
    } catch (_) {
      // Safe fallback when prefs is mocked without setter persistence
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Must be overridden inside `ProviderScope` at startup after awaiting `SharedPreferences.getInstance()`.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider must be overridden in main()');
});

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final localCacheProvider = Provider<LocalCacheService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LocalCacheService(prefs);
});

/// High-level shell session metadata used by navigation badges and route headers.
class AppShellState {
  final bool initialized;
  final bool onboardingCompleted;
  final bool isAuthenticated;
  final String pincode;
  final String city;
  final String? selectedAddressId;
  final String locality;
  final String locationLabel;
  final bool isServiceable;
  final int etaMinutes;
  final String etaText;
  final String deliveryMessage;
  final double? freeDeliveryThreshold;
  final double? deliveryCharge;
  final String? assignedWarehouse;
  final bool codEnabled;
  final double codMaxOrderValue;
  final int cartCount;
  final int unreadNotifications;

  const AppShellState({
    this.initialized = false,
    this.onboardingCompleted = false,
    this.isAuthenticated = false,
    this.pincode = AppConstants.defaultPincode,
    this.city = AppConstants.defaultCity,
    this.selectedAddressId,
    this.locality = '',
    this.locationLabel = 'Delivery Site',
    this.isServiceable = true,
    this.etaMinutes = 60,
    this.etaText = 'Delivery in 60 mins',
    this.deliveryMessage = '',
    this.freeDeliveryThreshold,
    this.deliveryCharge,
    this.assignedWarehouse,
    this.codEnabled = true,
    this.codMaxOrderValue = 50000,
    this.cartCount = 0,
    this.unreadNotifications = 0,
  });

  AppShellState copyWith({
    bool? initialized,
    bool? onboardingCompleted,
    bool? isAuthenticated,
    String? pincode,
    String? city,
    String? selectedAddressId,
    bool clearSelectedAddressId = false,
    String? locality,
    String? locationLabel,
    bool? isServiceable,
    int? etaMinutes,
    String? etaText,
    String? deliveryMessage,
    double? freeDeliveryThreshold,
    bool clearFreeDeliveryThreshold = false,
    double? deliveryCharge,
    bool clearDeliveryCharge = false,
    String? assignedWarehouse,
    bool clearAssignedWarehouse = false,
    bool? codEnabled,
    double? codMaxOrderValue,
    int? cartCount,
    int? unreadNotifications,
  }) {
    return AppShellState(
      initialized: initialized ?? this.initialized,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      pincode: pincode ?? this.pincode,
      city: city ?? this.city,
      selectedAddressId: clearSelectedAddressId
          ? null
          : (selectedAddressId ?? this.selectedAddressId),
      locality: locality ?? this.locality,
      locationLabel: locationLabel ?? this.locationLabel,
      isServiceable: isServiceable ?? this.isServiceable,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      etaText: etaText ?? this.etaText,
      deliveryMessage: deliveryMessage ?? this.deliveryMessage,
      freeDeliveryThreshold: clearFreeDeliveryThreshold
          ? null
          : (freeDeliveryThreshold ?? this.freeDeliveryThreshold),
      deliveryCharge: clearDeliveryCharge
          ? null
          : (deliveryCharge ?? this.deliveryCharge),
      assignedWarehouse: clearAssignedWarehouse
          ? null
          : (assignedWarehouse ?? this.assignedWarehouse),
      codEnabled: codEnabled ?? this.codEnabled,
      codMaxOrderValue: codMaxOrderValue ?? this.codMaxOrderValue,
      cartCount: cartCount ?? this.cartCount,
      unreadNotifications: unreadNotifications ?? this.unreadNotifications,
    );
  }
}

class AppShellNotifier extends Notifier<AppShellState> {
  @override
  AppShellState build() {
    final cache = ref.watch(localCacheProvider);
    return AppShellState(
      initialized: true,
      onboardingCompleted: cache.hasCompletedOnboarding,
      pincode: cache.selectedPincode,
      city: cache.selectedCity,
      selectedAddressId: cache.selectedAddressId,
      locality: cache.selectedLocality,
      locationLabel: cache.selectedLocationLabel,
      isServiceable: cache.selectedIsServiceable,
      etaMinutes: cache.selectedEtaMinutes,
      etaText: cache.selectedEtaText,
      freeDeliveryThreshold: cache.selectedFreeDeliveryThreshold,
      deliveryCharge: cache.selectedDeliveryCharge,
      assignedWarehouse: cache.selectedAssignedWarehouse,
    );
  }

  void setAuthenticated(bool value) {
    state = state.copyWith(isAuthenticated: value);
  }

  Future<void> completeOnboarding() async {
    await ref.read(localCacheProvider).setOnboardingCompleted(true);
    state = state.copyWith(onboardingCompleted: true);
  }

  Future<void> updateLocation({
    required String pincode,
    required String city,
    String? addressId,
    String? locality,
    String? locationLabel,
    bool? isServiceable,
    int? etaMinutes,
    String? etaText,
    String? deliveryMessage,
    double? freeDeliveryThreshold,
    bool clearFreeDeliveryThreshold = false,
    double? deliveryCharge,
    String? assignedWarehouse,
    bool? codEnabled,
    double? codMaxOrderValue,
  }) async {
    await ref.read(localCacheProvider).saveLocation(
          pincode: pincode,
          city: city,
          addressId: addressId,
          label: locationLabel,
          locality: locality,
          etaMinutes: etaMinutes,
          etaText: etaText,
          isServiceable: isServiceable,
          freeDeliveryThreshold: freeDeliveryThreshold,
          deliveryCharge: deliveryCharge,
          assignedWarehouse: assignedWarehouse,
        );
    final clearAddr = addressId != null && addressId.isEmpty;
    state = state.copyWith(
      pincode: pincode,
      city: city,
      selectedAddressId: clearAddr ? null : addressId,
      clearSelectedAddressId: clearAddr,
      locality: locality ?? state.locality,
      locationLabel: locationLabel ?? state.locationLabel,
      isServiceable: isServiceable ?? state.isServiceable,
      etaMinutes: etaMinutes ?? state.etaMinutes,
      etaText: etaText ?? state.etaText,
      deliveryMessage: deliveryMessage ?? state.deliveryMessage,
      freeDeliveryThreshold: freeDeliveryThreshold,
      clearFreeDeliveryThreshold: clearFreeDeliveryThreshold,
      deliveryCharge: deliveryCharge,
      assignedWarehouse: assignedWarehouse,
      codEnabled: codEnabled,
      codMaxOrderValue: codMaxOrderValue,
    );
  }

  void setCartCount(int count) {
    state = state.copyWith(cartCount: count < 0 ? 0 : count);
  }

  void setUnreadNotifications(int count) {
    state = state.copyWith(unreadNotifications: count < 0 ? 0 : count);
  }

  void updateStoreThresholds({
    double? freeDeliveryThreshold,
    bool clearFreeDeliveryThreshold = false,
    double? deliveryCharge,
    bool? codEnabled,
    double? codMaxOrderValue,
  }) {
    state = state.copyWith(
      freeDeliveryThreshold: freeDeliveryThreshold,
      clearFreeDeliveryThreshold: clearFreeDeliveryThreshold,
      deliveryCharge: deliveryCharge,
      codEnabled: codEnabled,
      codMaxOrderValue: codMaxOrderValue,
    );
  }
}

final appShellProvider =
    NotifierProvider<AppShellNotifier, AppShellState>(AppShellNotifier.new);

final apiClientProvider = Provider<BuildoraApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final storage = ref.watch(secureStorageProvider);
  return BuildoraApiClient(
    config: config,
    secureStorage: storage,
    onSessionExpired: () async {
      ref.read(authFoundationProvider.notifier).markSessionExpired();
    },
  );
});
