import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/address_remote_datasource.dart';
import '../../data/repositories/address_repository_impl.dart';
import '../../domain/entities/address_entities.dart';
import '../../domain/repositories/address_repository.dart';

final addressRemoteDataSourceProvider =
    Provider<AddressRemoteDataSource>((ref) {
  return AddressRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final addressRepositoryProvider = Provider<AddressRepository>((ref) {
  return AddressRepositoryImpl(
    remoteDataSource: ref.watch(addressRemoteDataSourceProvider),
  );
});

class AddressListState {
  final List<CustomerAddress> addresses;
  final bool isLoading;
  final bool isMutating;
  final String? mutatingAddressId;
  final String? errorMessage;
  final String? selectedAddressId;
  final PincodeServiceabilityInfo? selectedServiceability;
  final bool isCheckingServiceability;
  final bool hasInitialized;

  const AddressListState({
    this.addresses = const [],
    this.isLoading = false,
    this.isMutating = false,
    this.mutatingAddressId,
    this.errorMessage,
    this.selectedAddressId,
    this.selectedServiceability,
    this.isCheckingServiceability = false,
    this.hasInitialized = false,
  });

  CustomerAddress? get defaultAddress {
    for (final a in addresses) {
      if (a.isDefault) return a;
    }
    return addresses.isNotEmpty ? addresses.first : null;
  }

  CustomerAddress? get selectedAddress {
    if (selectedAddressId != null) {
      for (final a in addresses) {
        if (a.id == selectedAddressId) return a;
      }
    }
    return defaultAddress;
  }

  AddressListState copyWith({
    List<CustomerAddress>? addresses,
    bool? isLoading,
    bool? isMutating,
    String? mutatingAddressId,
    bool clearMutatingId = false,
    String? errorMessage,
    bool clearError = false,
    String? selectedAddressId,
    bool clearSelectedId = false,
    PincodeServiceabilityInfo? selectedServiceability,
    bool clearServiceability = false,
    bool? isCheckingServiceability,
    bool? hasInitialized,
  }) {
    return AddressListState(
      addresses: addresses ?? this.addresses,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      mutatingAddressId: clearMutatingId
          ? null
          : (mutatingAddressId ?? this.mutatingAddressId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      selectedAddressId: clearSelectedId
          ? null
          : (selectedAddressId ?? this.selectedAddressId),
      selectedServiceability: clearServiceability
          ? null
          : (selectedServiceability ?? this.selectedServiceability),
      isCheckingServiceability:
          isCheckingServiceability ?? this.isCheckingServiceability,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}

class AddressListNotifier extends Notifier<AddressListState> {
  bool _initialized = false;

  @override
  AddressListState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      unawaited(_handleAuthChange(prev, next));
    });

    final cachedSelectedId = ref.read(localCacheProvider).selectedAddressId;
    if (!_initialized) {
      _initialized = true;
      if (ref.read(authFoundationProvider).isAuthenticated) {
        Future.microtask(() => loadAddresses());
      }
    }
    return AddressListState(selectedAddressId: cachedSelectedId);
  }

  bool get _isAuthenticated => ref.read(authFoundationProvider).isAuthenticated;

  Future<void> _handleAuthChange(
    AuthFoundationState? prev,
    AuthFoundationState next,
  ) async {
    final wasAuth = prev?.isAuthenticated ?? false;
    final isAuth = next.isAuthenticated;

    if (!isAuth) {
      await ref.read(localCacheProvider).clearSelectedAddressId();
      state = const AddressListState(hasInitialized: true);
      return;
    }

    if (!wasAuth || prev?.customerId != next.customerId) {
      state = const AddressListState(isLoading: true);
      await loadAddresses(forceRefresh: true);
    }
  }

  Future<void> _syncShellLocation(
    CustomerAddress? address, {
    PincodeServiceabilityInfo? serviceability,
  }) async {
    if (address == null) return;
    await ref.read(localCacheProvider).saveLocation(
          pincode: address.pincode,
          city: address.city,
          addressId: address.id,
          label: address.typeDisplayLabel,
          locality: address.area,
          etaMinutes: serviceability?.etaMinutes,
          etaText: serviceability?.etaText,
          isServiceable: serviceability?.isServiceable,
        );
    await ref.read(appShellProvider.notifier).updateLocation(
          pincode: address.pincode,
          city: address.city,
          addressId: address.id,
          locality: address.area,
          locationLabel: address.typeDisplayLabel,
          isServiceable: serviceability?.isServiceable,
          etaMinutes: serviceability?.etaMinutes,
          etaText: serviceability?.etaText,
          deliveryMessage: serviceability?.message,
          freeDeliveryThreshold: serviceability?.freeDeliveryThreshold,
          deliveryCharge: serviceability?.deliveryCharge,
          assignedWarehouse: serviceability?.assignedWarehouse,
          codEnabled: serviceability?.codEnabled,
          codMaxOrderValue: serviceability?.codMaxOrderValue,
        );
  }

  Future<void> _checkSelectedServiceability(CustomerAddress? addr) async {
    if (addr == null || !AppConstants.isValidPincode(addr.pincode)) {
      state = state.copyWith(
          clearServiceability: true, isCheckingServiceability: false);
      return;
    }
    state = state.copyWith(isCheckingServiceability: true);
    try {
      final info = await ref
          .read(addressRepositoryProvider)
          .lookupAndCheckPincode(addr.pincode);
      state = state.copyWith(
        selectedServiceability: info,
        isCheckingServiceability: false,
      );
      await ref.read(appShellProvider.notifier).updateLocation(
            pincode: addr.pincode,
            city: addr.city.isNotEmpty ? addr.city : info.city,
            addressId: addr.id,
            locality: addr.area,
            locationLabel: addr.typeDisplayLabel,
            isServiceable: info.isServiceable,
            etaMinutes: info.etaMinutes,
            etaText: info.etaText,
            deliveryMessage: info.message,
            freeDeliveryThreshold: info.freeDeliveryThreshold,
            deliveryCharge: info.deliveryCharge,
            assignedWarehouse: info.assignedWarehouse,
            codEnabled: info.codEnabled,
            codMaxOrderValue: info.codMaxOrderValue,
          );
    } catch (_) {
      state = state.copyWith(
        clearServiceability: true,
        isCheckingServiceability: false,
      );
    }
  }

  Future<void> clearExplicitAddressSelection() async {
    await ref.read(localCacheProvider).clearSelectedAddressId();
    state = state.copyWith(clearSelectedId: true, clearServiceability: true);
  }

  Future<void> loadAddresses({bool forceRefresh = false}) async {
    if (!_isAuthenticated) {
      state = const AddressListState(hasInitialized: true);
      return;
    }

    if (!forceRefresh && state.hasInitialized && state.isLoading) return;
    state = state.copyWith(
      isLoading: state.addresses.isEmpty || forceRefresh,
      clearError: true,
    );

    try {
      final list = await ref.read(addressRepositoryProvider).fetchAddresses();
      final preferredId = state.selectedAddressId ??
          ref.read(localCacheProvider).selectedAddressId;
      CustomerAddress? resolvedSelected;
      if (preferredId != null) {
        for (final a in list) {
          if (a.id == preferredId) {
            resolvedSelected = a;
            break;
          }
        }
      }
      // Do not silently switch away from a persisted address if it still exists;
      // fall back to backend default only when none was selected yet.
      resolvedSelected ??= list.where((a) => a.isDefault).firstOrNull ??
          (list.isNotEmpty ? list.first : null);

      state = state.copyWith(
        addresses: list,
        selectedAddressId: resolvedSelected?.id,
        clearSelectedId: resolvedSelected == null,
        isLoading: false,
        hasInitialized: true,
        clearError: true,
      );

      if (resolvedSelected != null) {
        await _syncShellLocation(resolvedSelected);
        await _checkSelectedServiceability(resolvedSelected);
      } else {
        state = state.copyWith(clearServiceability: true);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage: e is AddressFailure
            ? e.message
            : 'Unable to load saved addresses right now.',
      );
    }
  }

  Future<void> selectDeliveryAddress(CustomerAddress address) async {
    state = state.copyWith(
      selectedAddressId: address.id,
      clearError: true,
    );
    await _syncShellLocation(address);
    await _checkSelectedServiceability(address);
  }

  Future<({bool success, String? message, CustomerAddress? address})>
      saveAddress({
    String? editingAddressId,
    required AddressInputPayload payload,
  }) async {
    if (!_isAuthenticated) {
      return (
        success: false,
        message: 'Please sign in to save delivery addresses.',
        address: null,
      );
    }
    if (state.isMutating) {
      return (
        success: false,
        message: 'Address save already in progress.',
        address: null,
      );
    }

    state = state.copyWith(
      isMutating: true,
      mutatingAddressId: editingAddressId,
      clearError: true,
    );

    try {
      final repo = ref.read(addressRepositoryProvider);
      final saved = editingAddressId != null && editingAddressId.isNotEmpty
          ? await repo.updateAddress(editingAddressId, payload)
          : await repo.createAddress(payload);

      final refreshed = await repo.fetchAddresses();
      final selected =
          refreshed.where((a) => a.id == saved.id).firstOrNull ?? saved;
      state = state.copyWith(
        addresses: refreshed,
        selectedAddressId: selected.isDefault ||
                state.selectedAddressId == null ||
                state.selectedAddressId == editingAddressId
            ? selected.id
            : state.selectedAddressId,
        isMutating: false,
        clearMutatingId: true,
        hasInitialized: true,
      );

      if (selected.isDefault || state.selectedAddressId == selected.id) {
        await _syncShellLocation(selected);
        await _checkSelectedServiceability(selected);
      }

      return (
        success: true,
        message: editingAddressId != null
            ? 'Address updated successfully.'
            : 'Address added successfully.',
        address: selected,
      );
    } catch (e) {
      final msg = e is AddressFailure
          ? e.message
          : 'Could not save address. Please check your entries and try again.';
      state = state.copyWith(
        isMutating: false,
        clearMutatingId: true,
        errorMessage: msg,
      );
      return (success: false, message: msg, address: null);
    }
  }

  Future<({bool success, String? message})> setDefaultAddress(
    String addressId,
  ) async {
    if (state.isMutating) {
      return (success: false, message: 'Update in progress.');
    }
    state = state.copyWith(
      isMutating: true,
      mutatingAddressId: addressId,
      clearError: true,
    );

    try {
      final updated = await ref
          .read(addressRepositoryProvider)
          .setDefaultAddress(addressId);
      final def = updated.where((a) => a.id == addressId).firstOrNull;
      state = state.copyWith(
        addresses: updated,
        selectedAddressId: def?.id ?? state.selectedAddressId,
        isMutating: false,
        clearMutatingId: true,
      );
      if (def != null) {
        await _syncShellLocation(def);
        await _checkSelectedServiceability(def);
      }
      return (success: true, message: 'Default delivery address updated.');
    } catch (e) {
      final msg =
          e is AddressFailure ? e.message : 'Unable to update default address.';
      state = state.copyWith(
        isMutating: false,
        clearMutatingId: true,
        errorMessage: msg,
      );
      return (success: false, message: msg);
    }
  }

  Future<({bool success, String? message})> deleteAddress(
      String addressId) async {
    if (state.isMutating) {
      return (success: false, message: 'Action in progress.');
    }
    state = state.copyWith(
      isMutating: true,
      mutatingAddressId: addressId,
      clearError: true,
    );

    try {
      final updated =
          await ref.read(addressRepositoryProvider).deleteAddress(addressId);
      final wasSelected = state.selectedAddressId == addressId;
      final nextSelected = wasSelected
          ? (updated.where((a) => a.isDefault).firstOrNull ??
              (updated.isNotEmpty ? updated.first : null))
          : state.selectedAddress;

      if (updated.isEmpty) {
        await ref.read(localCacheProvider).clearSelectedAddressId();
      }

      state = state.copyWith(
        addresses: updated,
        selectedAddressId: nextSelected?.id,
        clearSelectedId: nextSelected == null,
        clearServiceability: nextSelected == null,
        isMutating: false,
        clearMutatingId: true,
      );

      if (wasSelected && nextSelected != null) {
        await _syncShellLocation(nextSelected);
        await _checkSelectedServiceability(nextSelected);
      }
      return (success: true, message: 'Address removed.');
    } catch (e) {
      final msg = e is AddressFailure ? e.message : 'Failed to delete address.';
      state = state.copyWith(
        isMutating: false,
        clearMutatingId: true,
        errorMessage: msg,
      );
      return (success: false, message: msg);
    }
  }
}

final addressListProvider =
    NotifierProvider<AddressListNotifier, AddressListState>(
  AddressListNotifier.new,
);

final defaultAddressProvider = Provider<CustomerAddress?>((ref) {
  return ref.watch(addressListProvider.select((s) => s.defaultAddress));
});

final selectedAddressProvider = Provider<CustomerAddress?>((ref) {
  return ref.watch(addressListProvider.select((s) => s.selectedAddress));
});

final addressServiceabilityProvider =
    Provider<PincodeServiceabilityInfo?>((ref) {
  return ref.watch(addressListProvider.select((s) => s.selectedServiceability));
});

/// State & lookup coordinator for the Add / Edit Address screen preserving form inputs
/// across recoverable errors and validating pincodes via backend serviceability.
class AddressFormState {
  final bool isCheckingPincode;
  final PincodeServiceabilityInfo? pincodeLookup;
  final String? pincodeLookupError;
  final bool isSubmitting;
  final String? submitError;

  const AddressFormState({
    this.isCheckingPincode = false,
    this.pincodeLookup,
    this.pincodeLookupError,
    this.isSubmitting = false,
    this.submitError,
  });

  AddressFormState copyWith({
    bool? isCheckingPincode,
    PincodeServiceabilityInfo? pincodeLookup,
    bool clearLookup = false,
    String? pincodeLookupError,
    bool clearLookupError = false,
    bool? isSubmitting,
    String? submitError,
    bool clearSubmitError = false,
  }) {
    return AddressFormState(
      isCheckingPincode: isCheckingPincode ?? this.isCheckingPincode,
      pincodeLookup: clearLookup ? null : (pincodeLookup ?? this.pincodeLookup),
      pincodeLookupError: clearLookupError
          ? null
          : (pincodeLookupError ?? this.pincodeLookupError),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submitError: clearSubmitError ? null : (submitError ?? this.submitError),
    );
  }
}

class AddressFormNotifier extends Notifier<AddressFormState> {
  @override
  AddressFormState build() => const AddressFormState();

  void clearError() {
    state = state.copyWith(clearSubmitError: true);
  }

  Future<PincodeServiceabilityInfo?> checkPincode(String rawPincode) async {
    final clean = rawPincode.trim();
    if (!AppConstants.isValidPincode(clean)) {
      state = state.copyWith(
        isCheckingPincode: false,
        clearLookup: true,
        pincodeLookupError: 'Enter a valid 6-digit Indian PIN code.',
      );
      return null;
    }

    state = state.copyWith(
      isCheckingPincode: true,
      clearLookupError: true,
    );

    try {
      final info = await ref
          .read(addressRepositoryProvider)
          .lookupAndCheckPincode(clean);
      state = state.copyWith(
        isCheckingPincode: false,
        pincodeLookup: info,
        clearLookupError: true,
      );
      return info;
    } catch (e) {
      state = state.copyWith(
        isCheckingPincode: false,
        clearLookup: true,
        pincodeLookupError: e is AddressFailure
            ? e.message
            : 'Could not look up PIN code right now.',
      );
      return null;
    }
  }

  Future<({bool success, String? message, CustomerAddress? address})> submit({
    String? editingAddressId,
    required AddressInputPayload payload,
  }) async {
    if (state.isSubmitting) {
      return (
        success: false,
        message: 'Save already in progress.',
        address: null,
      );
    }

    state = state.copyWith(isSubmitting: true, clearSubmitError: true);
    final res = await ref.read(addressListProvider.notifier).saveAddress(
          editingAddressId: editingAddressId,
          payload: payload,
        );
    state = state.copyWith(
      isSubmitting: false,
      submitError: res.success ? null : res.message,
      clearSubmitError: res.success,
    );
    return res;
  }
}

final addressFormProvider =
    NotifierProvider.autoDispose<AddressFormNotifier, AddressFormState>(
  AddressFormNotifier.new,
);
