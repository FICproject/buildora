import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_exception.dart';
import '../../data/models/warehouse_models.dart';
import '../../domain/warehouse_validators.dart';
import 'warehouse_providers.dart';

class WarehouseFormData extends Equatable {
  const WarehouseFormData({
    this.name = '',
    this.locationType = WarehouseLocationType.dispatchWarehouse,
    this.useRegisteredBusinessAddress = false,
    this.address = '',
    this.addressLine2 = '',
    this.landmark = '',
    this.pincode = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.country = 'India',
    this.latitudeText = '',
    this.longitudeText = '',
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.description = '',
    this.operatingDays = const <String>[
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
    ],
    this.openingTime = '08:00',
    this.closingTime = '20:00',
    this.pickupAvailable = true,
    this.isActive = true,
    this.isPrimary = false,
    this.loadingInstructions = '',
  });

  final String name;
  final WarehouseLocationType locationType;
  final bool useRegisteredBusinessAddress;
  final String address;
  final String addressLine2;
  final String landmark;
  final String pincode;
  final String city;
  final String district;
  final String state;
  final String country;
  final String latitudeText;
  final String longitudeText;
  final String contactPerson;
  final String phone;
  final String email;
  final String description;
  final List<String> operatingDays;
  final String openingTime;
  final String closingTime;
  final bool pickupAvailable;
  final bool isActive;
  final bool isPrimary;
  final String loadingInstructions;

  WarehouseFormData copyWith({
    String? name,
    WarehouseLocationType? locationType,
    bool? useRegisteredBusinessAddress,
    String? address,
    String? addressLine2,
    String? landmark,
    String? pincode,
    String? city,
    String? district,
    String? state,
    String? country,
    String? latitudeText,
    String? longitudeText,
    String? contactPerson,
    String? phone,
    String? email,
    String? description,
    List<String>? operatingDays,
    String? openingTime,
    String? closingTime,
    bool? pickupAvailable,
    bool? isActive,
    bool? isPrimary,
    String? loadingInstructions,
  }) {
    return WarehouseFormData(
      name: name ?? this.name,
      locationType: locationType ?? this.locationType,
      useRegisteredBusinessAddress:
          useRegisteredBusinessAddress ?? this.useRegisteredBusinessAddress,
      address: address ?? this.address,
      addressLine2: addressLine2 ?? this.addressLine2,
      landmark: landmark ?? this.landmark,
      pincode: pincode ?? this.pincode,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      country: country ?? this.country,
      latitudeText: latitudeText ?? this.latitudeText,
      longitudeText: longitudeText ?? this.longitudeText,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      description: description ?? this.description,
      operatingDays: operatingDays ?? this.operatingDays,
      openingTime: openingTime ?? this.openingTime,
      closingTime: closingTime ?? this.closingTime,
      pickupAvailable: pickupAvailable ?? this.pickupAvailable,
      isActive: isActive ?? this.isActive,
      isPrimary: isPrimary ?? this.isPrimary,
      loadingInstructions: loadingInstructions ?? this.loadingInstructions,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        name,
        locationType,
        useRegisteredBusinessAddress,
        address,
        addressLine2,
        landmark,
        pincode,
        city,
        district,
        state,
        country,
        latitudeText,
        longitudeText,
        contactPerson,
        phone,
        email,
        description,
        operatingDays,
        openingTime,
        closingTime,
        pickupAvailable,
        isActive,
        isPrimary,
        loadingInstructions,
      ];
}

class WarehouseFormState extends Equatable {
  const WarehouseFormState({
    this.warehouseId,
    this.existingWarehouse,
    this.registeredAddress = const RegisteredBusinessAddress(),
    this.form = const WarehouseFormData(),
    this.isInitialized = false,
    this.isLoadingInit = false,
    this.isLookingUpPincode = false,
    this.isReviewStep = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.pincodeFeedback,
    this.submissionResult,
  });

  final String? warehouseId;
  final VendorWarehouseModel? existingWarehouse;
  final RegisteredBusinessAddress registeredAddress;
  final WarehouseFormData form;
  final bool isInitialized;
  final bool isLoadingInit;
  final bool isLookingUpPincode;
  final bool isReviewStep;
  final bool isSubmitting;
  final String? errorMessage;
  final String? pincodeFeedback;
  final WarehouseMutationResult? submissionResult;

  bool get isEditMode => warehouseId != null && warehouseId!.isNotEmpty;

  WarehouseFormState copyWith({
    VendorWarehouseModel? existingWarehouse,
    RegisteredBusinessAddress? registeredAddress,
    WarehouseFormData? form,
    bool? isInitialized,
    bool? isLoadingInit,
    bool? isLookingUpPincode,
    bool? isReviewStep,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? pincodeFeedback,
    bool clearPincodeFeedback = false,
    WarehouseMutationResult? submissionResult,
  }) {
    return WarehouseFormState(
      warehouseId: warehouseId,
      existingWarehouse: existingWarehouse ?? this.existingWarehouse,
      registeredAddress: registeredAddress ?? this.registeredAddress,
      form: form ?? this.form,
      isInitialized: isInitialized ?? this.isInitialized,
      isLoadingInit: isLoadingInit ?? this.isLoadingInit,
      isLookingUpPincode: isLookingUpPincode ?? this.isLookingUpPincode,
      isReviewStep: isReviewStep ?? this.isReviewStep,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pincodeFeedback: clearPincodeFeedback
          ? null
          : (pincodeFeedback ?? this.pincodeFeedback),
      submissionResult: submissionResult ?? this.submissionResult,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        warehouseId,
        existingWarehouse,
        registeredAddress,
        form,
        isInitialized,
        isLoadingInit,
        isLookingUpPincode,
        isReviewStep,
        isSubmitting,
        errorMessage,
        pincodeFeedback,
        submissionResult,
      ];
}

class WarehouseFormController extends Notifier<WarehouseFormState> {
  WarehouseFormController(this.warehouseId);

  final String? warehouseId;
  static const Uuid _uuid = Uuid();
  String? _idempotencyKey;

  @override
  WarehouseFormState build() => WarehouseFormState(warehouseId: warehouseId);

  Future<void> initialize() async {
    if (state.isInitialized || state.isLoadingInit) return;
    state = state.copyWith(isLoadingInit: true, clearError: true);
    try {
      final page = await ref
          .read(warehouseRepositoryProvider)
          .fetchWarehouses(limit: 100);

      VendorWarehouseModel? existing;
      if (warehouseId != null && warehouseId!.isNotEmpty) {
        for (final wh in page.items) {
          if (wh.id == warehouseId) {
            existing = wh;
            break;
          }
        }
        if (existing == null) {
          state = state.copyWith(
            isLoadingInit: false,
            errorMessage: 'Warehouse not found in your vendor account.',
          );
          return;
        }
      }

      final initialForm = existing != null
          ? WarehouseFormData(
              name: existing.name,
              locationType: existing.locationType,
              useRegisteredBusinessAddress:
                  existing.locationSource == 'registeredBusinessAddress',
              address: existing.address,
              addressLine2: existing.addressLine2,
              landmark: existing.landmark,
              pincode: existing.pincode,
              city: existing.city,
              district: existing.district,
              state: existing.state,
              country: existing.country,
              latitudeText: existing.latitude?.toString() ?? '',
              longitudeText: existing.longitude?.toString() ?? '',
              contactPerson: existing.contactPerson,
              phone: existing.phone,
              email: existing.email,
              description: existing.description,
              operatingDays: existing.operatingDays,
              openingTime: existing.openingTime,
              closingTime: existing.closingTime,
              pickupAvailable: existing.pickupAvailable,
              isActive: existing.isActive,
              isPrimary: existing.isPrimary,
              loadingInstructions: existing.loadingInstructions,
            )
          : WarehouseFormData(
              isPrimary: page.items.isEmpty,
            );

      state = state.copyWith(
        existingWarehouse: existing,
        registeredAddress: page.registeredBusinessAddress,
        form: initialForm,
        isInitialized: true,
        isLoadingInit: false,
        clearError: true,
      );
    } on AppException catch (e) {
      state = state.copyWith(isLoadingInit: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoadingInit: false,
        errorMessage: 'Unable to load warehouse form.',
      );
    }
  }

  void updateForm(
      WarehouseFormData Function(WarehouseFormData current) updater) {
    state = state.copyWith(form: updater(state.form), clearError: true);
  }

  void toggleUseRegisteredAddress(bool enabled) {
    final reg = state.registeredAddress;
    if (enabled && reg.isPopulated) {
      state = state.copyWith(
        form: state.form.copyWith(
          useRegisteredBusinessAddress: true,
          address: reg.addressLine,
          pincode: reg.pincode,
          city: reg.city,
          district: reg.district,
          state: reg.state,
          country: reg.country,
        ),
        clearError: true,
      );
    } else {
      updateForm((f) => f.copyWith(useRegisteredBusinessAddress: enabled));
    }
  }

  Future<void> lookupPincode(String rawPin) async {
    final pin = rawPin.trim();
    if (WarehouseValidators.validatePincode(pin) != null) return;
    state = state.copyWith(
      isLookingUpPincode: true,
      clearPincodeFeedback: true,
    );
    try {
      final result =
          await ref.read(warehouseRepositoryProvider).lookupPincode(pin);
      state = state.copyWith(
        isLookingUpPincode: false,
        form: state.form.copyWith(
          city: result.city.isNotEmpty ? result.city : state.form.city,
          district: result.district.isNotEmpty
              ? result.district
              : state.form.district,
          state: result.state.isNotEmpty ? result.state : state.form.state,
        ),
        pincodeFeedback: 'Resolved: ${result.city}, ${result.state} ($pin)',
      );
    } catch (_) {
      state = state.copyWith(
        isLookingUpPincode: false,
        pincodeFeedback:
            'PIN code lookup unavailable; enter city & state manually.',
      );
    }
  }

  String? validateForm() {
    final f = state.form;
    return WarehouseValidators.validateName(f.name) ??
        WarehouseValidators.validateContactPerson(f.contactPerson) ??
        WarehouseValidators.validatePhone(f.phone) ??
        WarehouseValidators.validateOptionalEmail(f.email) ??
        WarehouseValidators.validateAddressLine(f.address) ??
        WarehouseValidators.validatePincode(f.pincode) ??
        WarehouseValidators.validateCity(f.city) ??
        WarehouseValidators.validateState(f.state) ??
        WarehouseValidators.validateOptionalLatitude(f.latitudeText) ??
        WarehouseValidators.validateOptionalLongitude(f.longitudeText) ??
        WarehouseValidators.validateOperatingHours(
          f.openingTime,
          f.closingTime,
        );
  }

  void proceedToReview() {
    final err = validateForm();
    if (err != null) {
      state = state.copyWith(errorMessage: err);
      return;
    }
    state = state.copyWith(isReviewStep: true, clearError: true);
  }

  void backToEdit() {
    state = state.copyWith(isReviewStep: false, clearError: true);
  }

  Future<bool> submit() async {
    if (state.isSubmitting) return false;
    final err = validateForm();
    if (err != null) {
      state = state.copyWith(errorMessage: err, isReviewStep: false);
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    final f = state.form;
    final lat = double.tryParse(f.latitudeText.trim());
    final lng = double.tryParse(f.longitudeText.trim());

    final payload = <String, dynamic>{
      'name': f.name.trim(),
      'warehouseName': f.name.trim(),
      'locationType': f.locationType.apiValue,
      'locationSource': f.useRegisteredBusinessAddress
          ? 'registeredBusinessAddress'
          : 'vendorProvidedLocation',
      'address': f.address.trim(),
      if (f.addressLine2.trim().isNotEmpty)
        'addressLine2': f.addressLine2.trim(),
      if (f.landmark.trim().isNotEmpty) 'landmark': f.landmark.trim(),
      'city': f.city.trim(),
      if (f.district.trim().isNotEmpty) 'district': f.district.trim(),
      'state': f.state.trim(),
      'pincode': f.pincode.trim(),
      'country': f.country.trim().isEmpty ? 'India' : f.country.trim(),
      if (lat != null) 'latitude': lat,
      if (lng != null) 'longitude': lng,
      'contactPerson': f.contactPerson.trim(),
      'phone': f.phone.trim(),
      if (f.email.trim().isNotEmpty) 'email': f.email.trim(),
      if (f.description.trim().isNotEmpty) 'description': f.description.trim(),
      'operatingDays': f.operatingDays,
      'openingTime': f.openingTime.trim(),
      'closingTime': f.closingTime.trim(),
      'pickupAvailable': f.pickupAvailable,
      if (f.loadingInstructions.trim().isNotEmpty)
        'loadingInstructions': f.loadingInstructions.trim(),
      'isPrimary': f.isPrimary,
      if (state.isEditMode) 'isActive': f.isActive,
    };

    try {
      final repo = ref.read(warehouseRepositoryProvider);
      final WarehouseMutationResult result;
      if (state.isEditMode) {
        result = await repo.updateWarehouse(id: warehouseId!, payload: payload);
      } else {
        _idempotencyKey ??= 'mob-wh-${_uuid.v4()}';
        result = await repo.createWarehouse(
          payload: payload,
          idempotencyKey: _idempotencyKey!,
        );
        _idempotencyKey = null;
      }

      state = state.copyWith(isSubmitting: false, submissionResult: result);
      ref.read(warehouseListControllerProvider.notifier).refresh();
      return true;
    } on AppException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to save warehouse right now.',
      );
      return false;
    }
  }
}
