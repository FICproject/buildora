import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_constants.dart';

/// Non-sensitive local cache powered by [SharedPreferences].
class LocalCacheService {
  static const String _onboardingCompletedKey = 'buildora_onboarding_completed';
  static const String _pincodeKey = 'buildora_selected_pincode';
  static const String _cityKey = 'buildora_selected_city';
  static const String _selectedAddressIdKey = 'buildora_selected_address_id';
  static const String _etaMinutesKey = 'buildora_selected_eta_minutes';
  static const String _etaTextKey = 'buildora_selected_eta_text';
  static const String _isServiceableKey = 'buildora_selected_is_serviceable';
  static const String _localityKey = 'buildora_selected_locality';
  static const String _locationLabelKey = 'buildora_selected_location_label';
  static const String _freeDeliveryThresholdKey =
      'buildora_free_delivery_threshold';
  static const String _deliveryChargeKey = 'buildora_delivery_charge';
  static const String _assignedWarehouseKey = 'buildora_assigned_warehouse';
  static const String _searchHistoryKey = 'buildora_search_history';
  static const String _guestCartKey = 'buildora_guest_cart_json';
  static const String _themeModeKey = 'buildora_theme_mode';

  final SharedPreferences _prefs;

  LocalCacheService(this._prefs);

  ThemeMode getThemeMode() {
    switch (_prefs.getString(_themeModeKey)) {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.light;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) {
    final encoded = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    return _prefs.setString(_themeModeKey, encoded);
  }

  bool get hasCompletedOnboarding =>
      _prefs.getBool(_onboardingCompletedKey) ?? false;

  Future<void> setOnboardingCompleted(bool completed) =>
      _prefs.setBool(_onboardingCompletedKey, completed);

  bool get hasExplicitLocationSelection =>
      _prefs.containsKey(_pincodeKey) || _prefs.containsKey(_cityKey);

  String get selectedPincode =>
      _prefs.getString(_pincodeKey) ?? AppConstants.defaultPincode;

  String get selectedCity =>
      _prefs.getString(_cityKey) ?? AppConstants.defaultCity;

  String? get selectedAddressId => _prefs.getString(_selectedAddressIdKey);

  int get selectedEtaMinutes => _prefs.getInt(_etaMinutesKey) ?? 60;

  String get selectedEtaText =>
      _prefs.getString(_etaTextKey) ?? 'Delivery in 60 mins';

  bool get selectedIsServiceable => _prefs.getBool(_isServiceableKey) ?? true;

  String get selectedLocality => _prefs.getString(_localityKey) ?? '';

  String get selectedLocationLabel =>
      _prefs.getString(_locationLabelKey) ?? 'Delivery Site';

  double? get selectedFreeDeliveryThreshold =>
      _prefs.getDouble(_freeDeliveryThresholdKey);

  double? get selectedDeliveryCharge => _prefs.getDouble(_deliveryChargeKey);

  String? get selectedAssignedWarehouse =>
      _prefs.getString(_assignedWarehouseKey);

  Future<void> saveLocation({
    required String pincode,
    required String city,
    String? addressId,
    String? label,
    String? locality,
    int? etaMinutes,
    String? etaText,
    bool? isServiceable,
    double? freeDeliveryThreshold,
    double? deliveryCharge,
    String? assignedWarehouse,
  }) async {
    await _prefs.setString(_pincodeKey, pincode);
    await _prefs.setString(_cityKey, city);
    if (addressId != null && addressId.isNotEmpty) {
      await _prefs.setString(_selectedAddressIdKey, addressId);
    } else if (addressId != null && addressId.isEmpty) {
      await _prefs.remove(_selectedAddressIdKey);
    }
    if (label != null && label.trim().isNotEmpty) {
      await _prefs.setString(_locationLabelKey, label.trim());
    }
    if (locality != null) {
      await _prefs.setString(_localityKey, locality.trim());
    }
    if (etaMinutes != null && etaMinutes > 0) {
      await _prefs.setInt(_etaMinutesKey, etaMinutes);
    }
    if (etaText != null && etaText.trim().isNotEmpty) {
      await _prefs.setString(_etaTextKey, etaText.trim());
    }
    if (isServiceable != null) {
      await _prefs.setBool(_isServiceableKey, isServiceable);
    }
    if (freeDeliveryThreshold != null) {
      await _prefs.setDouble(
          _freeDeliveryThresholdKey, freeDeliveryThreshold);
    }
    if (deliveryCharge != null) {
      await _prefs.setDouble(_deliveryChargeKey, deliveryCharge);
    }
    if (assignedWarehouse != null) {
      if (assignedWarehouse.trim().isNotEmpty) {
        await _prefs.setString(
            _assignedWarehouseKey, assignedWarehouse.trim());
      } else {
        await _prefs.remove(_assignedWarehouseKey);
      }
    }
  }

  Future<void> clearSelectedAddressId() => _prefs.remove(_selectedAddressIdKey);

  List<String> getSearchHistory() =>
      _prefs.getStringList(_searchHistoryKey) ?? const [];

  Future<void> addSearchTerm(String term) async {
    final clean = term.trim();
    if (clean.isEmpty) return;
    final list = List<String>.from(getSearchHistory())
      ..removeWhere((item) => item.toLowerCase() == clean.toLowerCase())
      ..insert(0, clean);
    final trimmed = list.take(AppConstants.maxSearchHistoryItems).toList();
    await _prefs.setStringList(_searchHistoryKey, trimmed);
  }

  Future<void> removeSearchTerm(String term) async {
    final clean = term.trim().toLowerCase();
    if (clean.isEmpty) return;
    final list = List<String>.from(getSearchHistory())
      ..removeWhere((item) => item.trim().toLowerCase() == clean);
    if (list.isEmpty) {
      await _prefs.remove(_searchHistoryKey);
    } else {
      await _prefs.setStringList(_searchHistoryKey, list);
    }
  }

  Future<void> clearSearchHistory() => _prefs.remove(_searchHistoryKey);

  List<Map<String, dynamic>> getGuestCartItems() {
    final raw = _prefs.getString(_guestCartKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
      // Ignore corrupt cache payload
    }
    return const [];
  }

  Future<void> saveGuestCartItems(List<Map<String, dynamic>> items) =>
      _prefs.setString(_guestCartKey, jsonEncode(items));

  Future<void> clearGuestCart() => _prefs.remove(_guestCartKey);

  static const String _homeCachePrefix = 'buildora_home_cache_';
  static const String _homeCacheTimeSuffix = '_ts';

  /// Persists non-sensitive public storefront Home payloads for instant warm startup.
  Future<void> saveHomeSectionJson(String sectionKey, Object jsonValue) async {
    final fullKey = '$_homeCachePrefix$sectionKey';
    await Future.wait([
      _prefs.setString(fullKey, jsonEncode(jsonValue)),
      _prefs.setInt(
        '$fullKey$_homeCacheTimeSuffix',
        DateTime.now().millisecondsSinceEpoch,
      ),
    ]);
  }

  /// Reads cached public Home payload if younger than [maxAge]; returns null when expired or absent.
  dynamic getHomeSectionJson(
    String sectionKey, {
    Duration maxAge = const Duration(minutes: 30),
  }) {
    final fullKey = '$_homeCachePrefix$sectionKey';
    final raw = _prefs.getString(fullKey);
    if (raw == null || raw.isEmpty) return null;

    final savedAtMs = _prefs.getInt('$fullKey$_homeCacheTimeSuffix') ?? 0;
    final ageMs = DateTime.now().millisecondsSinceEpoch - savedAtMs;
    if (savedAtMs <= 0 || ageMs > maxAge.inMilliseconds) {
      return null;
    }
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearHomeSectionCache() async {
    final keys =
        _prefs.getKeys().where((k) => k.startsWith(_homeCachePrefix)).toList();
    for (final key in keys) {
      await _prefs.remove(key);
    }
  }

  String? getCustomString(String key) => _prefs.getString(key);

  Future<bool> saveCustomString(String key, String value) =>
      _prefs.setString(key, value);
}
