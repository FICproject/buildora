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

  Future<void> saveLocation({
    required String pincode,
    required String city,
    String? addressId,
  }) async {
    await _prefs.setString(_pincodeKey, pincode);
    await _prefs.setString(_cityKey, city);
    if (addressId != null && addressId.isNotEmpty) {
      await _prefs.setString(_selectedAddressIdKey, addressId);
    } else if (addressId != null && addressId.isEmpty) {
      await _prefs.remove(_selectedAddressIdKey);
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
}
