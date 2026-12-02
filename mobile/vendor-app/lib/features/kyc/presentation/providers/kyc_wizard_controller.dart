import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../auth/data/models/auth_models.dart';
import '../../../auth/domain/vendor_validators.dart';
import '../../data/kyc_file_picker.dart';
import '../../data/models/kyc_models.dart';
import '../../domain/kyc_validators.dart';

const String kycLogoUploadSlotKey = 'LOGO';

class KycSlotUploadState extends Equatable {
  const KycSlotUploadState({
    this.progress = 0,
    this.isUploading = false,
    this.errorMessage,
    this.pendingRetryFile,
  });

  final double progress;
  final bool isUploading;
  final String? errorMessage;
  final PickedUploadFile? pendingRetryFile;

  KycSlotUploadState copyWith({
    double? progress,
    bool? isUploading,
    String? errorMessage,
    bool clearError = false,
    PickedUploadFile? pendingRetryFile,
    bool clearPendingRetry = false,
  }) {
    return KycSlotUploadState(
      progress: progress ?? this.progress,
      isUploading: isUploading ?? this.isUploading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingRetryFile: clearPendingRetry
          ? null
          : (pendingRetryFile ?? this.pendingRetryFile),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        progress,
        isUploading,
        errorMessage,
        pendingRetryFile,
      ];
}

class KycWizardState extends Equatable {
  const KycWizardState({
    this.initializedVendorId,
    this.currentStep = 1,
    this.ownerName = '',
    this.email = '',
    this.phone = '',
    this.isEmailVerified = false,
    this.isPhoneVerified = false,
    this.legalBusinessName = '',
    this.storeName = '',
    this.businessType = 'RETAILER',
    this.businessRegistrationType = 'PROPRIETORSHIP',
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    this.logoUrl = '',
    this.logoMetadata,
    this.country = 'India',
    this.state = '',
    this.district = '',
    this.city = '',
    this.area = '',
    this.pincode = '',
    this.completeAddress = '',
    this.localities = const <String>[],
    this.isLookingUpPincode = false,
    this.pincodeLookupError,
    this.warehouses = const <VendorWarehouseDraft>[],
    this.aadhaarNumber = '',
    this.gstStatus = VendorGstStatus.registered,
    this.gstin = '',
    this.gstApplicationNumber = '',
    this.pan = '',
    this.msmeStatus = VendorMsmeStatus.notRegistered,
    this.udyamNumber = '',
    this.msmeApplicationNumber = '',
    this.documents = const <KycDocumentRecord>[],
    this.accountHolderName = '',
    this.bankName = '',
    this.accountNumber = '',
    this.confirmAccountNumber = '',
    this.ifsc = '',
    this.accountType = VendorBankAccountType.current,
    this.termsAccepted = false,
    this.privacyAccepted = false,
    this.reviewConfirmed = false,
    this.uploads = const <String, KycSlotUploadState>{},
    this.fieldErrors = const <String, String>{},
    this.isSyncingRemote = false,
    this.isSavingDraft = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.successMessage,
  });

  final String? initializedVendorId;
  final int currentStep;

  // Step 1
  final String ownerName;
  final String email;
  final String phone;
  final bool isEmailVerified;
  final bool isPhoneVerified;

  // Step 2
  final String legalBusinessName;
  final String storeName;
  final String businessType;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;
  final String logoUrl;
  final Map<String, dynamic>? logoMetadata;

  // Step 3
  final String country;
  final String state;
  final String district;
  final String city;
  final String area;
  final String pincode;
  final String completeAddress;
  final List<String> localities;
  final bool isLookingUpPincode;
  final String? pincodeLookupError;
  final List<VendorWarehouseDraft> warehouses;

  // Step 4
  final String aadhaarNumber;
  final VendorGstStatus gstStatus;
  final String gstin;
  final String gstApplicationNumber;
  final String pan;
  final VendorMsmeStatus msmeStatus;
  final String udyamNumber;
  final String msmeApplicationNumber;
  final List<KycDocumentRecord> documents;

  // Step 5
  final String accountHolderName;
  final String bankName;
  final String accountNumber;
  final String confirmAccountNumber;
  final String ifsc;
  final VendorBankAccountType accountType;
  final bool termsAccepted;
  final bool privacyAccepted;
  final bool reviewConfirmed;

  // UI/Async Status
  final Map<String, KycSlotUploadState> uploads;
  final Map<String, String> fieldErrors;
  final bool isSyncingRemote;
  final bool isSavingDraft;
  final bool isSubmitting;
  final String? errorMessage;
  final String? successMessage;

  bool get isBusy => isSavingDraft || isSubmitting;

  KycDocumentRecord? documentForType(KycDocumentType type) {
    for (final doc in documents) {
      if (doc.type == type) return doc;
    }
    return null;
  }

  KycSlotUploadState uploadStateForKey(String key) {
    return uploads[key] ?? const KycSlotUploadState();
  }

  FullRegistrationSubmitPayload toPayload({int? stepOverride}) {
    return FullRegistrationSubmitPayload(
      ownerName: ownerName,
      email: email,
      phone: phone,
      isEmailVerified: isEmailVerified,
      isPhoneVerified: isPhoneVerified,
      legalBusinessName: legalBusinessName,
      storeName: storeName,
      businessType: businessType,
      businessRegistrationType: businessRegistrationType,
      yearOfEstablishment: yearOfEstablishment,
      website: website,
      description: description,
      logoUrl: logoUrl,
      logoMetadata: logoMetadata,
      country: country,
      state: state,
      district: district,
      city: city,
      area: area,
      pincode: pincode,
      completeAddress: completeAddress,
      warehouses: warehouses
          .where((w) => w.warehouseName.trim().isNotEmpty)
          .map(
            (w) => VendorWarehouseDraft(
              id: w.id,
              warehouseName: w.warehouseName.trim(),
              locationSource: w.locationSource,
              address: w.address.isNotEmpty ? w.address : completeAddress,
              city: w.city.isNotEmpty ? w.city : city,
              district: w.district.isNotEmpty ? w.district : district,
              state: w.state.isNotEmpty ? w.state : state,
              pincode: w.pincode.isNotEmpty ? w.pincode : pincode,
              country: country,
              isPrimary: w.isPrimary,
              isActive: w.isActive,
              status: w.status,
            ),
          )
          .toList(growable: false),
      aadhaarNumber: aadhaarNumber,
      gstStatus: gstStatus,
      gstin: gstin,
      gstApplicationNumber: gstApplicationNumber,
      pan: pan,
      msmeStatus: msmeStatus,
      udyamNumber: udyamNumber,
      msmeApplicationNumber: msmeApplicationNumber,
      documents: documents,
      accountHolderName: accountHolderName,
      bankName: bankName,
      accountNumber: accountNumber,
      confirmAccountNumber: confirmAccountNumber,
      ifsc: ifsc,
      accountType: accountType,
      termsAccepted: termsAccepted,
      privacyAccepted: privacyAccepted,
      currentStep: stepOverride ?? currentStep,
    );
  }

  KycWizardState copyWith({
    String? initializedVendorId,
    int? currentStep,
    String? ownerName,
    String? email,
    String? phone,
    bool? isEmailVerified,
    bool? isPhoneVerified,
    String? legalBusinessName,
    String? storeName,
    String? businessType,
    String? businessRegistrationType,
    String? yearOfEstablishment,
    String? website,
    String? description,
    String? logoUrl,
    Map<String, dynamic>? logoMetadata,
    bool clearLogoMetadata = false,
    String? country,
    String? state,
    String? district,
    String? city,
    String? area,
    String? pincode,
    String? completeAddress,
    List<String>? localities,
    bool? isLookingUpPincode,
    String? pincodeLookupError,
    bool clearPincodeError = false,
    List<VendorWarehouseDraft>? warehouses,
    String? aadhaarNumber,
    VendorGstStatus? gstStatus,
    String? gstin,
    String? gstApplicationNumber,
    String? pan,
    VendorMsmeStatus? msmeStatus,
    String? udyamNumber,
    String? msmeApplicationNumber,
    List<KycDocumentRecord>? documents,
    String? accountHolderName,
    String? bankName,
    String? accountNumber,
    String? confirmAccountNumber,
    String? ifsc,
    VendorBankAccountType? accountType,
    bool? termsAccepted,
    bool? privacyAccepted,
    bool? reviewConfirmed,
    Map<String, KycSlotUploadState>? uploads,
    Map<String, String>? fieldErrors,
    bool? isSyncingRemote,
    bool? isSavingDraft,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
  }) {
    return KycWizardState(
      initializedVendorId: initializedVendorId ?? this.initializedVendorId,
      currentStep: currentStep ?? this.currentStep,
      ownerName: ownerName ?? this.ownerName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isPhoneVerified: isPhoneVerified ?? this.isPhoneVerified,
      legalBusinessName: legalBusinessName ?? this.legalBusinessName,
      storeName: storeName ?? this.storeName,
      businessType: businessType ?? this.businessType,
      businessRegistrationType:
          businessRegistrationType ?? this.businessRegistrationType,
      yearOfEstablishment: yearOfEstablishment ?? this.yearOfEstablishment,
      website: website ?? this.website,
      description: description ?? this.description,
      logoUrl: logoUrl ?? this.logoUrl,
      logoMetadata:
          clearLogoMetadata ? null : (logoMetadata ?? this.logoMetadata),
      country: country ?? this.country,
      state: state ?? this.state,
      district: district ?? this.district,
      city: city ?? this.city,
      area: area ?? this.area,
      pincode: pincode ?? this.pincode,
      completeAddress: completeAddress ?? this.completeAddress,
      localities: localities ?? this.localities,
      isLookingUpPincode: isLookingUpPincode ?? this.isLookingUpPincode,
      pincodeLookupError: clearPincodeError
          ? null
          : (pincodeLookupError ?? this.pincodeLookupError),
      warehouses: warehouses ?? this.warehouses,
      aadhaarNumber: aadhaarNumber ?? this.aadhaarNumber,
      gstStatus: gstStatus ?? this.gstStatus,
      gstin: gstin ?? this.gstin,
      gstApplicationNumber: gstApplicationNumber ?? this.gstApplicationNumber,
      pan: pan ?? this.pan,
      msmeStatus: msmeStatus ?? this.msmeStatus,
      udyamNumber: udyamNumber ?? this.udyamNumber,
      msmeApplicationNumber:
          msmeApplicationNumber ?? this.msmeApplicationNumber,
      documents: documents ?? this.documents,
      accountHolderName: accountHolderName ?? this.accountHolderName,
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      confirmAccountNumber: confirmAccountNumber ?? this.confirmAccountNumber,
      ifsc: ifsc ?? this.ifsc,
      accountType: accountType ?? this.accountType,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      privacyAccepted: privacyAccepted ?? this.privacyAccepted,
      reviewConfirmed: reviewConfirmed ?? this.reviewConfirmed,
      uploads: uploads ?? this.uploads,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      isSyncingRemote: isSyncingRemote ?? this.isSyncingRemote,
      isSavingDraft: isSavingDraft ?? this.isSavingDraft,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        initializedVendorId,
        currentStep,
        ownerName,
        email,
        phone,
        isEmailVerified,
        isPhoneVerified,
        legalBusinessName,
        storeName,
        businessType,
        businessRegistrationType,
        yearOfEstablishment,
        website,
        description,
        logoUrl,
        country,
        state,
        district,
        city,
        area,
        pincode,
        completeAddress,
        localities,
        isLookingUpPincode,
        pincodeLookupError,
        warehouses,
        aadhaarNumber,
        gstStatus,
        gstin,
        gstApplicationNumber,
        pan,
        msmeStatus,
        udyamNumber,
        msmeApplicationNumber,
        documents,
        accountHolderName,
        bankName,
        accountNumber,
        confirmAccountNumber,
        ifsc,
        accountType,
        termsAccepted,
        privacyAccepted,
        reviewConfirmed,
        uploads,
        fieldErrors,
        isSyncingRemote,
        isSavingDraft,
        isSubmitting,
        errorMessage,
        successMessage,
      ];
}

class KycWizardController extends Notifier<KycWizardState> {
  AppLogger get _logger => ref.read(appLoggerProvider);

  @override
  KycWizardState build() {
    final vendor = ref.read(authSessionProvider).vendor;
    if (vendor != null) {
      return _stateFromVendor(vendor);
    }
    return KycWizardState(
      warehouses: <VendorWarehouseDraft>[_defaultWarehouse()],
    );
  }

  static VendorWarehouseDraft _defaultWarehouse({
    String name = 'Main Dispatch Hub',
  }) {
    return VendorWarehouseDraft(
      id: 'wh-${DateTime.now().microsecondsSinceEpoch}',
      warehouseName: name,
      isPrimary: true,
    );
  }

  /// Re-hydrates from current authenticated vendor session and optionally jumps to [initialStep].
  Future<void> initialize({
    int? initialStep,
    bool syncRemote = true,
  }) async {
    final vendor = ref.read(authSessionProvider).vendor;
    if (vendor != null &&
        (state.initializedVendorId != vendor.vendorId || initialStep != null)) {
      final hydrated = _stateFromVendor(
        vendor,
        preserveDirtyFields: state.initializedVendorId == vendor.vendorId,
      );
      state = hydrated.copyWith(
        currentStep: initialStep?.clamp(1, 5) ?? hydrated.currentStep,
        clearError: true,
        clearSuccess: true,
      );
    } else if (initialStep != null) {
      state = state.copyWith(
        currentStep: initialStep.clamp(1, 5),
        clearError: true,
        clearSuccess: true,
      );
    }

    if (!syncRemote || vendor == null) return;

    state = state.copyWith(isSyncingRemote: true);
    try {
      final kycRepo = ref.read(kycRepositoryProvider);
      final results = await Future.wait<Object>(<Future<Object>>[
        kycRepo.fetchRegistrationStatus(),
        kycRepo.fetchOwnKycDocuments(),
      ]);
      final snapshot = results[0] as KycRegistrationStatusSnapshot;
      final remoteDocs = results[1] as List<KycDocumentRecord>;

      final mergedDocs = _mergeDocuments(
        remoteDocs.isNotEmpty ? remoteDocs : snapshot.kycDocuments,
        state.documents,
      );

      state = state.copyWith(
        isSyncingRemote: false,
        documents: mergedDocs,
        logoUrl:
            state.logoUrl.isNotEmpty ? state.logoUrl : (snapshot.logoUrl ?? ''),
        gstStatus: snapshot.gstStatus ?? state.gstStatus,
        gstin: state.gstin.isNotEmpty ? state.gstin : (snapshot.gstin ?? ''),
        gstApplicationNumber: state.gstApplicationNumber.isNotEmpty
            ? state.gstApplicationNumber
            : (snapshot.gstApplicationNumber ?? ''),
        msmeStatus: snapshot.msmeStatus ?? state.msmeStatus,
        udyamNumber: state.udyamNumber.isNotEmpty
            ? state.udyamNumber
            : (snapshot.udyamNumber ?? ''),
        msmeApplicationNumber: state.msmeApplicationNumber.isNotEmpty
            ? state.msmeApplicationNumber
            : (snapshot.msmeApplicationNumber ?? ''),
      );
    } catch (error) {
      _logger.warn('KycWizard', 'Remote KYC sync failed cleanly: $error');
      state = state.copyWith(isSyncingRemote: false);
    }
  }

  KycWizardState _stateFromVendor(
    VendorSessionSummary vendor, {
    bool preserveDirtyFields = false,
  }) {
    if (preserveDirtyFields) {
      return state.copyWith(initializedVendorId: vendor.vendorId);
    }

    final reg = vendor.registrationData ?? const <String, dynamic>{};
    final biz = vendor.businessInfo ?? const <String, dynamic>{};
    final addr = reg['address'] is Map
        ? Map<String, dynamic>.from(reg['address'] as Map)
        : (biz['address'] is Map
            ? Map<String, dynamic>.from(biz['address'] as Map)
            : const <String, dynamic>{});
    final bank = reg['bankDetails'] is Map
        ? Map<String, dynamic>.from(reg['bankDetails'] as Map)
        : const <String, dynamic>{};
    final kycMap = reg['kyc'] is Map
        ? Map<String, dynamic>.from(reg['kyc'] as Map)
        : const <String, dynamic>{};

    final rawWarehouses = reg['warehouses'] is List
        ? (reg['warehouses'] as List)
        : vendor.warehouses;
    final parsedWarehouses = rawWarehouses
        .whereType<Map>()
        .map((m) => VendorWarehouseDraft.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final regDocs = reg['documents'] is List
        ? (reg['documents'] as List)
            .whereType<Map>()
            .map(
                (m) => KycDocumentRecord.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : const <KycDocumentRecord>[];
    final sessionDocs =
        vendor.kycDocuments.map(KycDocumentRecord.fromJson).toList();

    String pickStr(List<dynamic> candidates, {String fallback = ''}) {
      for (final c in candidates) {
        final s = c?.toString().trim() ?? '';
        if (s.isNotEmpty) return s;
      }
      return fallback;
    }

    final rawBusinessType = pickStr(<dynamic>[
      reg['businessType'],
      biz['businessType'],
    ], fallback: 'RETAILER')
        .toUpperCase();
    final validBusinessType = VendorBusinessType.values.any(
      (e) => e.apiValue == rawBusinessType,
    )
        ? rawBusinessType
        : 'RETAILER';

    final rawRegType = pickStr(<dynamic>[
      reg['businessRegistrationType'],
      biz['registrationType'],
      reg['constitutionType'],
    ], fallback: 'PROPRIETORSHIP')
        .toUpperCase();
    final validRegType = VendorBusinessRegistrationType.values.any(
      (e) => e.apiValue == rawRegType,
    )
        ? rawRegType
        : 'PROPRIETORSHIP';

    final accountNo = pickStr(<dynamic>[
      reg['accountNumber'],
      bank['accountNumber'],
    ]);

    final defaultStep =
        vendor.registrationStep >= 4 ? vendor.registrationStep.clamp(1, 5) : 4;

    return KycWizardState(
      initializedVendorId: vendor.vendorId,
      currentStep: defaultStep,
      ownerName: pickStr(<dynamic>[
        reg['ownerName'],
        biz['contactPerson'],
        vendor.ownerName,
      ]),
      email: pickStr(<dynamic>[reg['email'], biz['email'], vendor.email]),
      phone: pickStr(<dynamic>[reg['phone'], biz['phone'], vendor.phone]),
      isEmailVerified: reg['isEmailVerified'] == true || vendor.isEmailVerified,
      isPhoneVerified: reg['isPhoneVerified'] == true || vendor.isPhoneVerified,
      legalBusinessName: pickStr(<dynamic>[
        reg['legalBusinessName'],
        biz['businessName'],
        vendor.businessName,
      ]),
      storeName: pickStr(<dynamic>[
        reg['storeName'],
        biz['storeName'],
        vendor.storeName,
      ]),
      businessType: validBusinessType,
      businessRegistrationType: validRegType,
      yearOfEstablishment: pickStr(<dynamic>[
        reg['yearOfEstablishment'],
        biz['yearOfEstablishment'],
      ]),
      website: pickStr(<dynamic>[reg['website'], biz['website']]),
      description: pickStr(<dynamic>[reg['description'], biz['description']]),
      logoUrl: pickStr(<dynamic>[
        reg['logoUrl'],
        biz['logoUrl'],
        vendor.logoUrl,
      ]),
      logoMetadata: reg['logoMetadata'] is Map
          ? Map<String, dynamic>.from(reg['logoMetadata'] as Map)
          : null,
      country: pickStr(<dynamic>[
        reg['country'],
        addr['country'],
      ], fallback: 'India'),
      state: pickStr(<dynamic>[reg['state'], addr['state']]),
      district: pickStr(<dynamic>[reg['district'], addr['district']]),
      city: pickStr(<dynamic>[reg['city'], addr['city']]),
      area: pickStr(<dynamic>[reg['area'], addr['area']]),
      pincode: pickStr(<dynamic>[
        reg['pincode'],
        addr['pincode'],
        addr['zipCode'],
      ]),
      completeAddress: pickStr(<dynamic>[
        reg['completeAddress'],
        addr['street'],
        addr['completeAddress'],
      ]),
      warehouses: parsedWarehouses.isNotEmpty
          ? parsedWarehouses
          : <VendorWarehouseDraft>[_defaultWarehouse()],
      aadhaarNumber: pickStr(<dynamic>[
        reg['aadhaarNumber'],
        kycMap['aadhaarNumber'],
      ]),
      gstStatus: VendorGstStatus.fromBackend(
        pickStr(<dynamic>[reg['gstStatus'], kycMap['gstStatus']]),
      ),
      gstin: pickStr(<dynamic>[reg['gstin'], biz['gstin'], kycMap['gstin']]),
      gstApplicationNumber: pickStr(<dynamic>[
        reg['gstApplicationNumber'],
        kycMap['gstApplicationNumber'],
      ]),
      pan: pickStr(<dynamic>[reg['pan'], biz['pan'], kycMap['pan']]),
      msmeStatus: VendorMsmeStatus.fromBackend(
        pickStr(<dynamic>[reg['msmeStatus'], kycMap['msmeStatus']]),
      ),
      udyamNumber: pickStr(<dynamic>[
        reg['udyamNumber'],
        kycMap['udyamNumber'],
      ]),
      msmeApplicationNumber: pickStr(<dynamic>[
        reg['msmeApplicationNumber'],
        kycMap['msmeApplicationNumber'],
      ]),
      documents: _mergeDocuments(sessionDocs, regDocs),
      accountHolderName: pickStr(<dynamic>[
        reg['accountHolderName'],
        bank['accountHolderName'],
        reg['ownerName'],
        vendor.ownerName,
      ]),
      bankName: pickStr(<dynamic>[reg['bankName'], bank['bankName']]),
      accountNumber: accountNo,
      confirmAccountNumber: pickStr(<dynamic>[
        reg['confirmAccountNumber'],
        bank['confirmAccountNumber'],
      ], fallback: accountNo),
      ifsc: pickStr(<dynamic>[reg['ifsc'], bank['ifsc'], bank['ifscCode']]),
      accountType: VendorBankAccountType.fromBackend(
        pickStr(<dynamic>[reg['accountType'], bank['accountType']]),
      ),
      termsAccepted: reg['termsAccepted'] == true,
      privacyAccepted: reg['privacyAccepted'] == true,
      reviewConfirmed: false,
    );
  }

  List<KycDocumentRecord> _mergeDocuments(
    List<KycDocumentRecord> primary,
    List<KycDocumentRecord> fallback,
  ) {
    final map = <KycDocumentType, KycDocumentRecord>{};
    for (final doc in fallback) {
      map[doc.type] = doc;
    }
    for (final doc in primary) {
      map[doc.type] = doc;
    }
    return map.values.toList(growable: false);
  }

  void setStep(int step) {
    state = state.copyWith(
      currentStep: step.clamp(1, 5),
      clearError: true,
      clearSuccess: true,
    );
  }

  void _clearFieldError(String key) {
    if (!state.fieldErrors.containsKey(key)) return;
    final next = Map<String, String>.from(state.fieldErrors)..remove(key);
    state = state.copyWith(fieldErrors: next);
  }

  // Step 1 setters
  void updateOwnerName(String value) {
    _clearFieldError('ownerName');
    state = state.copyWith(ownerName: value, clearError: true);
  }

  void updateEmail(String value) {
    _clearFieldError('email');
    state = state.copyWith(email: value.trim(), clearError: true);
  }

  void updatePhone(String value) {
    _clearFieldError('phone');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(
      phone:
          digits.length <= 10 ? digits : digits.substring(digits.length - 10),
      clearError: true,
    );
  }

  // Step 2 setters
  void updateLegalBusinessName(String value) {
    _clearFieldError('legalBusinessName');
    state = state.copyWith(legalBusinessName: value, clearError: true);
  }

  void updateStoreName(String value) {
    _clearFieldError('storeName');
    state = state.copyWith(storeName: value, clearError: true);
  }

  void updateBusinessType(String value) {
    _clearFieldError('businessType');
    state = state.copyWith(businessType: value, clearError: true);
  }

  void updateBusinessRegistrationType(String value) {
    _clearFieldError('businessRegistrationType');
    state = state.copyWith(businessRegistrationType: value, clearError: true);
  }

  void updateYearOfEstablishment(String value) {
    _clearFieldError('yearOfEstablishment');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(
      yearOfEstablishment: digits.length <= 4 ? digits : digits.substring(0, 4),
      clearError: true,
    );
  }

  void updateWebsite(String value) {
    _clearFieldError('website');
    state = state.copyWith(website: value.trim(), clearError: true);
  }

  void updateDescription(String value) {
    _clearFieldError('description');
    state = state.copyWith(description: value, clearError: true);
  }

  // Step 3 setters
  void updateStateName(String value) {
    _clearFieldError('state');
    state = state.copyWith(state: value, clearError: true);
  }

  void updateDistrict(String value) {
    _clearFieldError('district');
    state = state.copyWith(district: value, clearError: true);
  }

  void updateCity(String value) {
    _clearFieldError('city');
    state = state.copyWith(city: value, clearError: true);
  }

  void updateArea(String value) {
    _clearFieldError('area');
    state = state.copyWith(area: value, clearError: true);
  }

  void updatePincode(String value) {
    _clearFieldError('pincode');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length <= 6 ? digits : digits.substring(0, 6);
    state = state.copyWith(
      pincode: clipped,
      clearPincodeError: true,
      clearError: true,
    );
    if (clipped.length == 6 &&
        VendorValidators.validatePincode(clipped).isValid) {
      lookupPincode(clipped);
    }
  }

  void updateCompleteAddress(String value) {
    _clearFieldError('completeAddress');
    state = state.copyWith(completeAddress: value, clearError: true);
  }

  Future<void> lookupPincode(String pincode) async {
    state = state.copyWith(
      isLookingUpPincode: true,
      clearPincodeError: true,
    );
    try {
      final result =
          await ref.read(authRepositoryProvider).lookupPincode(pincode);
      state = state.copyWith(
        isLookingUpPincode: false,
        country: result.country.isNotEmpty ? result.country : state.country,
        state: result.state.isNotEmpty ? result.state : state.state,
        district: result.district.isNotEmpty ? result.district : state.district,
        city: result.city.isNotEmpty ? result.city : state.city,
        localities: result.localities,
        area: (state.area.isEmpty && result.localities.isNotEmpty)
            ? result.localities.first
            : state.area,
        clearPincodeError: true,
      );
    } on AppException catch (error) {
      state = state.copyWith(
        isLookingUpPincode: false,
        pincodeLookupError: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLookingUpPincode: false,
        pincodeLookupError: 'Unable to verify pincode automatically.',
      );
    }
  }

  void addWarehouse() {
    _clearFieldError('warehouses');
    final nextIndex = state.warehouses.length + 1;
    final nextList = <VendorWarehouseDraft>[
      ...state.warehouses,
      VendorWarehouseDraft(
        id: 'wh-${DateTime.now().microsecondsSinceEpoch}',
        warehouseName: 'Dispatch Hub $nextIndex',
        isPrimary: state.warehouses.isEmpty,
      ),
    ];
    state = state.copyWith(warehouses: nextList);
  }

  void updateWarehouseName(String id, String name) {
    _clearFieldError('warehouses');
    final nextList = state.warehouses
        .map(
          (w) => w.id == id ? w.copyWith(warehouseName: name) : w,
        )
        .toList(growable: false);
    state = state.copyWith(warehouses: nextList);
  }

  void removeWarehouse(String id) {
    _clearFieldError('warehouses');
    final filtered = state.warehouses.where((w) => w.id != id).toList();
    if (filtered.isNotEmpty && !filtered.any((w) => w.isPrimary)) {
      filtered[0] = filtered[0].copyWith(isPrimary: true);
    }
    state = state.copyWith(warehouses: filtered);
  }

  // Step 4 setters
  void updateAadhaarNumber(String value) {
    _clearFieldError('aadhaarNumber');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(
      aadhaarNumber: digits.length <= 12 ? digits : digits.substring(0, 12),
      clearError: true,
    );
  }

  void updatePan(String value) {
    _clearFieldError('pan');
    final clean = value.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    state = state.copyWith(
      pan: clean.length <= 10 ? clean : clean.substring(0, 10),
      clearError: true,
    );
  }

  void updateGstStatus(VendorGstStatus status) {
    _clearFieldError('gstin');
    _clearFieldError('gstApplicationNumber');
    _clearFieldError(KycDocumentType.gstCertificate.apiValue);
    state = state.copyWith(gstStatus: status, clearError: true);
  }

  void updateGstin(String value) {
    _clearFieldError('gstin');
    final clean = value.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    state = state.copyWith(
      gstin: clean.length <= 15 ? clean : clean.substring(0, 15),
      clearError: true,
    );
  }

  void updateGstApplicationNumber(String value) {
    _clearFieldError('gstApplicationNumber');
    state = state.copyWith(
      gstApplicationNumber: value.trim().toUpperCase(),
      clearError: true,
    );
  }

  void updateMsmeStatus(VendorMsmeStatus status) {
    _clearFieldError('udyamNumber');
    _clearFieldError('msmeApplicationNumber');
    _clearFieldError(KycDocumentType.udyamCertificate.apiValue);
    state = state.copyWith(msmeStatus: status, clearError: true);
  }

  void updateUdyamNumber(String value) {
    _clearFieldError('udyamNumber');
    state = state.copyWith(
      udyamNumber: value.trim().toUpperCase(),
      clearError: true,
    );
  }

  void updateMsmeApplicationNumber(String value) {
    _clearFieldError('msmeApplicationNumber');
    state = state.copyWith(
      msmeApplicationNumber: value.trim().toUpperCase(),
      clearError: true,
    );
  }

  // Step 5 setters
  void updateAccountHolderName(String value) {
    _clearFieldError('accountHolderName');
    state = state.copyWith(accountHolderName: value, clearError: true);
  }

  void updateBankName(String value) {
    _clearFieldError('bankName');
    state = state.copyWith(bankName: value, clearError: true);
  }

  void updateAccountNumber(String value) {
    _clearFieldError('accountNumber');
    _clearFieldError('confirmAccountNumber');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(
      accountNumber: digits.length <= 18 ? digits : digits.substring(0, 18),
      clearError: true,
    );
  }

  void updateConfirmAccountNumber(String value) {
    _clearFieldError('confirmAccountNumber');
    final digits = value.replaceAll(RegExp(r'\D'), '');
    state = state.copyWith(
      confirmAccountNumber:
          digits.length <= 18 ? digits : digits.substring(0, 18),
      clearError: true,
    );
  }

  void updateIfsc(String value) {
    _clearFieldError('ifsc');
    final clean = value.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    state = state.copyWith(
      ifsc: clean.length <= 11 ? clean : clean.substring(0, 11),
      clearError: true,
    );
  }

  void updateAccountType(VendorBankAccountType type) {
    _clearFieldError('accountType');
    state = state.copyWith(accountType: type, clearError: true);
  }

  void setTermsAccepted(bool accepted) {
    _clearFieldError('termsAccepted');
    state = state.copyWith(termsAccepted: accepted, clearError: true);
  }

  void setPrivacyAccepted(bool accepted) {
    _clearFieldError('privacyAccepted');
    state = state.copyWith(privacyAccepted: accepted, clearError: true);
  }

  void setReviewConfirmed(bool confirmed) {
    _clearFieldError('reviewConfirmed');
    state = state.copyWith(reviewConfirmed: confirmed, clearError: true);
  }

  // Uploads (Logo & KYC Documents)
  Future<void> pickAndUploadLogo() async {
    try {
      final picked = await ref.read(kycFilePickerProvider).pickLogoImage();
      if (picked == null) return;
      await uploadLogoFile(picked);
    } catch (error) {
      state = state.copyWith(
        errorMessage: 'Unable to open photo picker. Please check permissions.',
      );
      _logger.warn('KycWizard', 'Logo picker failed: $error');
    }
  }

  Future<void> retryLogoUpload() async {
    final retryFile =
        state.uploadStateForKey(kycLogoUploadSlotKey).pendingRetryFile;
    if (retryFile == null) {
      await pickAndUploadLogo();
      return;
    }
    await uploadLogoFile(retryFile);
  }

  Future<void> uploadLogoFile(PickedUploadFile file) async {
    _setUploadState(
      kycLogoUploadSlotKey,
      KycSlotUploadState(
        progress: 0.05,
        isUploading: true,
        pendingRetryFile: file,
      ),
    );
    try {
      final result = await ref.read(kycRepositoryProvider).uploadLogo(
            bytes: file.bytes,
            fileName: file.fileName,
            onProgress: (sent, total) {
              if (total > 0) {
                _setUploadState(
                  kycLogoUploadSlotKey,
                  state
                      .uploadStateForKey(kycLogoUploadSlotKey)
                      .copyWith(progress: (sent / total).clamp(0.05, 0.99)),
                );
              }
            },
          );
      _setUploadState(
        kycLogoUploadSlotKey,
        const KycSlotUploadState(progress: 1.0, isUploading: false),
      );
      state = state.copyWith(
        logoUrl: result.logoUrl,
        logoMetadata: result.logoMetadata,
        successMessage: 'Business logo uploaded securely.',
        clearError: true,
      );
    } on AppException catch (error) {
      _setUploadState(
        kycLogoUploadSlotKey,
        KycSlotUploadState(
          progress: 0,
          isUploading: false,
          errorMessage: error.message,
          pendingRetryFile: file,
        ),
      );
    } catch (_) {
      _setUploadState(
        kycLogoUploadSlotKey,
        KycSlotUploadState(
          progress: 0,
          isUploading: false,
          errorMessage: 'Logo upload failed. Tap Retry.',
          pendingRetryFile: file,
        ),
      );
    }
  }

  void removeLogo() {
    final nextUploads = Map<String, KycSlotUploadState>.from(state.uploads)
      ..remove(kycLogoUploadSlotKey);
    state = state.copyWith(
      logoUrl: '',
      clearLogoMetadata: true,
      uploads: nextUploads,
    );
  }

  Future<void> pickAndUploadDocument(
    KycDocumentType type, {
    String? customTitle,
    String? identificationNumber,
  }) async {
    try {
      final picked = await ref.read(kycFilePickerProvider).pickKycDocument();
      if (picked == null) return;
      await uploadDocumentFile(
        file: picked,
        type: type,
        customTitle: customTitle,
        identificationNumber: identificationNumber,
      );
    } catch (error) {
      _setUploadState(
        type.apiValue,
        const KycSlotUploadState(
          errorMessage:
              'Unable to open document picker. Check storage permissions.',
        ),
      );
      _logger.warn('KycWizard', 'Document picker failed: $error');
    }
  }

  Future<void> retryDocumentUpload(
    KycDocumentType type, {
    String? customTitle,
    String? identificationNumber,
  }) async {
    final pending = state.uploadStateForKey(type.apiValue).pendingRetryFile;
    if (pending == null) {
      await pickAndUploadDocument(
        type,
        customTitle: customTitle,
        identificationNumber: identificationNumber,
      );
      return;
    }
    await uploadDocumentFile(
      file: pending,
      type: type,
      customTitle: customTitle,
      identificationNumber: identificationNumber,
    );
  }

  Future<void> uploadDocumentFile({
    required PickedUploadFile file,
    required KycDocumentType type,
    String? customTitle,
    String? identificationNumber,
  }) async {
    final slotKey = type.apiValue;
    _clearFieldError(slotKey);
    _setUploadState(
      slotKey,
      KycSlotUploadState(
        progress: 0.05,
        isUploading: true,
        pendingRetryFile: file,
      ),
    );

    final title = (customTitle?.trim().isNotEmpty ?? false)
        ? customTitle!.trim()
        : type.defaultTitle;
    final idNum = identificationNumber ?? _defaultIdNumberForDocType(type);
    final existing = state.documentForType(type);
    final vendor = ref.read(authSessionProvider).vendor;
    final useReplaceEndpoint = existing != null &&
        existing.id.isNotEmpty &&
        vendor != null &&
        !vendor.accountStatus.isDraft;

    try {
      final kycRepo = ref.read(kycRepositoryProvider);
      final KycDocumentRecord uploaded;
      void onProgress(int sent, int total) {
        if (total > 0) {
          _setUploadState(
            slotKey,
            state.uploadStateForKey(slotKey).copyWith(
                  progress: (sent / total).clamp(0.05, 0.99),
                ),
          );
        }
      }

      if (useReplaceEndpoint) {
        uploaded = await kycRepo.replaceOrFulfilDocument(
          bytes: file.bytes,
          fileName: file.fileName,
          type: type,
          title: title,
          docId: existing.id,
          identificationNumber: idNum,
          onProgress: onProgress,
        );
      } else {
        uploaded = await kycRepo.uploadKycDocument(
          bytes: file.bytes,
          fileName: file.fileName,
          type: type,
          title: title,
          identificationNumber: idNum,
          onProgress: onProgress,
        );
      }

      final nextDocs = <KycDocumentRecord>[
        ...state.documents.where((d) => d.type != type),
        uploaded,
      ];

      _setUploadState(
        slotKey,
        const KycSlotUploadState(progress: 1.0, isUploading: false),
      );
      state = state.copyWith(
        documents: nextDocs,
        successMessage: '$title uploaded successfully.',
        clearError: true,
      );
    } on AppException catch (error) {
      _setUploadState(
        slotKey,
        KycSlotUploadState(
          progress: 0,
          isUploading: false,
          errorMessage: error.message,
          pendingRetryFile: file,
        ),
      );
    } catch (_) {
      _setUploadState(
        slotKey,
        KycSlotUploadState(
          progress: 0,
          isUploading: false,
          errorMessage: 'Upload failed. Check your connection and tap Retry.',
          pendingRetryFile: file,
        ),
      );
    }
  }

  void removeDocument(KycDocumentType type) {
    final existing = state.documentForType(type);
    if (existing != null && existing.verificationStatus.isVerified) {
      state = state.copyWith(
        errorMessage: 'Admin-verified documents cannot be removed directly.',
      );
      return;
    }
    final nextDocs = state.documents.where((d) => d.type != type).toList();
    final nextUploads = Map<String, KycSlotUploadState>.from(state.uploads)
      ..remove(type.apiValue);
    state = state.copyWith(
      documents: nextDocs,
      uploads: nextUploads,
      clearError: true,
    );
  }

  void _setUploadState(String slotKey, KycSlotUploadState value) {
    final next = Map<String, KycSlotUploadState>.from(state.uploads);
    next[slotKey] = value;
    state = state.copyWith(uploads: next);
  }

  String? _defaultIdNumberForDocType(KycDocumentType type) {
    return switch (type) {
      KycDocumentType.aadhaarCard => state.aadhaarNumber.trim(),
      KycDocumentType.panCard => state.pan.trim().toUpperCase(),
      KycDocumentType.gstCertificate => state.gstin.trim().toUpperCase(),
      KycDocumentType.gstAcknowledgement =>
        state.gstApplicationNumber.trim().toUpperCase(),
      KycDocumentType.udyamCertificate ||
      KycDocumentType.msmeCertificate =>
        state.udyamNumber.trim().toUpperCase(),
      KycDocumentType.msmeAcknowledgement =>
        state.msmeApplicationNumber.trim().toUpperCase(),
      KycDocumentType.cancelledCheque => state.accountNumber.trim(),
      _ => null,
    };
  }

  /// Validates the fields of [step] using the shared @buildora/validation rules.
  Map<String, String> validateStep(int step) {
    final errors = <String, String>{};

    if (step == 1) {
      final nameRes = VendorValidators.validateName(
        state.ownerName,
        fieldLabel: 'Owner / Authorized Contact Name',
      );
      if (!nameRes.isValid) errors['ownerName'] = nameRes.error!;

      final emailRes = VendorValidators.validateEmail(state.email);
      if (!emailRes.isValid) errors['email'] = emailRes.error!;

      final phoneRes = VendorValidators.validateIndianMobile(state.phone);
      if (!phoneRes.isValid) errors['phone'] = phoneRes.error!;
    }

    if (step == 2) {
      final legalRes = VendorValidators.validateLegalBusinessName(
        state.legalBusinessName,
      );
      if (!legalRes.isValid) errors['legalBusinessName'] = legalRes.error!;

      final storeRes = VendorValidators.validateStoreName(state.storeName);
      if (!storeRes.isValid) errors['storeName'] = storeRes.error!;

      final yoeRes = VendorValidators.validateYearOfEstablishment(
        state.yearOfEstablishment,
      );
      if (!yoeRes.isValid) errors['yearOfEstablishment'] = yoeRes.error!;

      final webRes = VendorValidators.validateWebsite(state.website);
      if (!webRes.isValid) errors['website'] = webRes.error!;

      final descRes = VendorValidators.validateBusinessDescription(
        state.description,
      );
      if (!descRes.isValid) errors['description'] = descRes.error!;
    }

    if (step == 3) {
      final stateRes = VendorValidators.validateCityOrState(
        state.state,
        fieldLabel: 'State',
      );
      if (!stateRes.isValid) errors['state'] = stateRes.error!;

      final distRes = VendorValidators.validateCityOrState(
        state.district,
        fieldLabel: 'District',
      );
      if (!distRes.isValid) errors['district'] = distRes.error!;

      final cityRes = VendorValidators.validateCityOrState(
        state.city,
        fieldLabel: 'City',
      );
      if (!cityRes.isValid) errors['city'] = cityRes.error!;

      final pinRes = VendorValidators.validatePincode(state.pincode);
      if (!pinRes.isValid) errors['pincode'] = pinRes.error!;

      final addrRes = VendorValidators.validateAddress(state.completeAddress);
      if (!addrRes.isValid) errors['completeAddress'] = addrRes.error!;

      final nonEmptyWarehouses = state.warehouses
          .map((w) => w.warehouseName.trim())
          .where((name) => name.isNotEmpty)
          .toList(growable: false);
      if (nonEmptyWarehouses.isNotEmpty) {
        final whRes = KycValidators.validateWarehouseNames(nonEmptyWarehouses);
        if (!whRes.isValid) errors['warehouses'] = whRes.error!;
      }
    }

    if (step == 4) {
      final aadhaarRes = KycValidators.validateAadhaar(state.aadhaarNumber);
      if (!aadhaarRes.isValid) errors['aadhaarNumber'] = aadhaarRes.error!;

      final panRes = KycValidators.validatePan(state.pan);
      if (!panRes.isValid) errors['pan'] = panRes.error!;

      if (state.gstStatus == VendorGstStatus.registered) {
        final gstRes = KycValidators.validateGstin(
          state.gstin,
          expectedPan: panRes.isValid ? panRes.normalized : null,
        );
        if (!gstRes.isValid) {
          errors['gstin'] = gstRes.error!;
        }
        if (state.documentForType(KycDocumentType.gstCertificate) == null) {
          errors[KycDocumentType.gstCertificate.apiValue] =
              'Upload your GST Registration Certificate (Form REG-06).';
        }
      } else if (state.gstStatus == VendorGstStatus.applied &&
          state.gstApplicationNumber.trim().isNotEmpty) {
        final refRes = KycValidators.validateApplicationReference(
          state.gstApplicationNumber,
          fieldLabel: 'GST Application Number',
        );
        if (!refRes.isValid) errors['gstApplicationNumber'] = refRes.error!;
      }

      if (state.msmeStatus == VendorMsmeStatus.registered) {
        final udyamRes = KycValidators.validateUdyamNumber(state.udyamNumber);
        if (!udyamRes.isValid) errors['udyamNumber'] = udyamRes.error!;
        final hasUdyamDoc =
            state.documentForType(KycDocumentType.udyamCertificate) != null ||
                state.documentForType(KycDocumentType.msmeCertificate) != null;
        if (!hasUdyamDoc) {
          errors[KycDocumentType.udyamCertificate.apiValue] =
              'Upload your MSME / Udyam Registration Certificate.';
        }
      } else if (state.msmeStatus == VendorMsmeStatus.applied &&
          state.msmeApplicationNumber.trim().isNotEmpty) {
        final refRes = KycValidators.validateApplicationReference(
          state.msmeApplicationNumber,
          fieldLabel: 'MSME Application Reference Number',
        );
        if (!refRes.isValid) errors['msmeApplicationNumber'] = refRes.error!;
      }

      if (state.documentForType(KycDocumentType.aadhaarCard) == null) {
        errors[KycDocumentType.aadhaarCard.apiValue] =
            'Upload Aadhaar Card identity proof.';
      }
      if (state.documentForType(KycDocumentType.panCard) == null) {
        errors[KycDocumentType.panCard.apiValue] = 'Upload PAN Card document.';
      }
      if (KycValidators.isTradeLicenseRequired(
              state.businessRegistrationType) &&
          state.documentForType(KycDocumentType.businessRegistration) == null) {
        errors[KycDocumentType.businessRegistration.apiValue] =
            'Upload Business Registration Proof / Trade License.';
      }
    }

    if (step == 5) {
      final holderRes = VendorValidators.validateName(
        state.accountHolderName,
        fieldLabel: 'Bank Account Holder Name',
      );
      if (!holderRes.isValid) errors['accountHolderName'] = holderRes.error!;

      final bankRes = KycValidators.validateBankName(state.bankName);
      if (!bankRes.isValid) errors['bankName'] = bankRes.error!;

      final accRes = KycValidators.validateBankAccount(state.accountNumber);
      if (!accRes.isValid) errors['accountNumber'] = accRes.error!;

      final confirmRes = KycValidators.validateConfirmBankAccount(
        state.accountNumber,
        state.confirmAccountNumber,
      );
      if (!confirmRes.isValid) {
        errors['confirmAccountNumber'] = confirmRes.error!;
      }

      final ifscRes = KycValidators.validateIfsc(state.ifsc);
      if (!ifscRes.isValid) errors['ifsc'] = ifscRes.error!;

      if (state.documentForType(KycDocumentType.cancelledCheque) == null) {
        errors[KycDocumentType.cancelledCheque.apiValue] =
            'Upload Cancelled Cheque or Bank Statement.';
      }
      if (!state.termsAccepted) {
        errors['termsAccepted'] =
            'Please accept BUILDORA 60 Terms & Conditions.';
      }
      if (!state.privacyAccepted) {
        errors['privacyAccepted'] =
            'Please accept the BUILDORA 60 Privacy Policy.';
      }
    }

    return errors;
  }

  /// Validates the current step, persists draft to backend, and returns whether validation passed.
  Future<bool> validateAndSaveStep({
    required int step,
    int? nextStep,
  }) async {
    final errors = validateStep(step);
    if (errors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: errors,
        errorMessage: errors.values.first,
      );
      return false;
    }

    state = state.copyWith(
      fieldErrors: const <String, String>{},
      isSavingDraft: true,
      clearError: true,
      clearSuccess: true,
    );

    try {
      final targetStep = nextStep ?? step;
      final vendorId = ref.read(authSessionProvider).vendor?.vendorId;
      final updatedVendor = await ref.read(kycRepositoryProvider).saveFullDraft(
            state.toPayload(stepOverride: targetStep),
            currentStep: targetStep,
            vendorId: vendorId,
          );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(updatedVendor);
      state = state.copyWith(
        currentStep: targetStep.clamp(1, 5),
        isSavingDraft: false,
        successMessage: 'Progress saved.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isSavingDraft: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSavingDraft: false,
        errorMessage: 'Unable to save registration progress. Please retry.',
      );
      return false;
    }
  }

  /// Validates all 5 steps and submits the full vendor application to `/vendor/registration/submit`.
  Future<KycSubmitResponse?> submitApplication() async {
    for (var step = 1; step <= 5; step++) {
      final errors = validateStep(step);
      if (errors.isNotEmpty) {
        state = state.copyWith(
          currentStep: step,
          fieldErrors: errors,
          errorMessage: 'Step $step requires attention: ${errors.values.first}',
        );
        return null;
      }
    }

    if (!state.reviewConfirmed) {
      state = state.copyWith(
        fieldErrors: const <String, String>{
          'reviewConfirmed':
              'Please confirm that all submitted business and KYC information is accurate.',
        },
        errorMessage:
            'Please confirm the declaration checkbox before submitting your application.',
      );
      return null;
    }

    state = state.copyWith(
      isSubmitting: true,
      fieldErrors: const <String, String>{},
      clearError: true,
      clearSuccess: true,
    );

    try {
      final vendorId = ref.read(authSessionProvider).vendor?.vendorId;
      final response = await ref.read(kycRepositoryProvider).submitApplication(
            state.toPayload(stepOverride: 5),
            vendorId: vendorId,
          );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(response.vendor);
      await ref.read(authSessionProvider.notifier).refreshVendorProfile();

      // Clear plaintext sensitive numbers in memory once transmitted safely.
      state = state.copyWith(
        isSubmitting: false,
        reviewConfirmed: false,
        successMessage: response.message,
      );
      return response;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage:
            'Submission failed. Please verify your details and retry.',
      );
      return null;
    }
  }
}

final kycWizardControllerProvider =
    NotifierProvider<KycWizardController, KycWizardState>(
  KycWizardController.new,
);
