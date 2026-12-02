import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../data/models/auth_models.dart';
import '../../domain/vendor_validators.dart';

/// Phase 3 covers Steps 1–3 (`step1` + Business Info + Address/Pincode draft),
/// intentionally deferring KYC document & bank collection to Phase 4.
class RegistrationFormState extends Equatable {
  const RegistrationFormState({
    this.currentStep = 1,
    this.vendorId,
    // Step 1
    this.ownerName = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.confirmPassword = '',
    this.isEmailOtpSent = false,
    this.isEmailVerified = false,
    this.emailCooldownSeconds = 0,
    this.emailDevOtpHint,
    this.isMobileOtpSent = false,
    this.isPhoneVerified = false,
    this.mobileCooldownSeconds = 0,
    this.mobileDevOtpHint,
    // Step 2
    this.legalBusinessName = '',
    this.storeName = '',
    this.businessType = '',
    this.businessRegistrationType = '',
    this.yearOfEstablishment = '',
    this.website = '',
    this.description = '',
    // Step 3
    this.pincode = '',
    this.stateName = '',
    this.district = '',
    this.city = '',
    this.area = '',
    this.availableLocalities = const <String>[],
    this.completeAddress = '',
    this.termsAccepted = false,
    this.privacyAccepted = false,
    this.isManualAddress = false,
    // Async flags
    this.isSendingEmailOtp = false,
    this.isVerifyingEmailOtp = false,
    this.isSendingMobileOtp = false,
    this.isVerifyingMobileOtp = false,
    this.isLookingUpPincode = false,
    this.isSubmitting = false,
    this.isDraftCompleted = false,
    this.errorMessage,
    this.noticeMessage,
    this.pincodeError,
    this.fieldErrors = const <String, String>{},
  });

  final int currentStep;
  final String? vendorId;

  // Step 1
  final String ownerName;
  final String email;
  final String phone;
  final String password;
  final String confirmPassword;
  final bool isEmailOtpSent;
  final bool isEmailVerified;
  final int emailCooldownSeconds;
  final String? emailDevOtpHint;
  final bool isMobileOtpSent;
  final bool isPhoneVerified;
  final int mobileCooldownSeconds;
  final String? mobileDevOtpHint;

  // Step 2
  final String legalBusinessName;
  final String storeName;
  final String businessType;
  final String businessRegistrationType;
  final String yearOfEstablishment;
  final String website;
  final String description;

  // Step 3
  final String pincode;
  final String stateName;
  final String district;
  final String city;
  final String area;
  final List<String> availableLocalities;
  final String completeAddress;
  final bool termsAccepted;
  final bool privacyAccepted;
  final bool isManualAddress;

  // Status & errors
  final bool isSendingEmailOtp;
  final bool isVerifyingEmailOtp;
  final bool isSendingMobileOtp;
  final bool isVerifyingMobileOtp;
  final bool isLookingUpPincode;
  final bool isSubmitting;
  final bool isDraftCompleted;
  final String? errorMessage;
  final String? noticeMessage;
  final String? pincodeError;
  final Map<String, String> fieldErrors;

  RegistrationFormState copyWith({
    int? currentStep,
    String? vendorId,
    String? ownerName,
    String? email,
    String? phone,
    String? password,
    String? confirmPassword,
    bool? isEmailOtpSent,
    bool? isEmailVerified,
    int? emailCooldownSeconds,
    String? emailDevOtpHint,
    bool? isMobileOtpSent,
    bool? isPhoneVerified,
    int? mobileCooldownSeconds,
    String? mobileDevOtpHint,
    String? legalBusinessName,
    String? storeName,
    String? businessType,
    String? businessRegistrationType,
    String? yearOfEstablishment,
    String? website,
    String? description,
    String? pincode,
    String? stateName,
    String? district,
    String? city,
    String? area,
    List<String>? availableLocalities,
    String? completeAddress,
    bool? termsAccepted,
    bool? privacyAccepted,
    bool? isManualAddress,
    bool? isSendingEmailOtp,
    bool? isVerifyingEmailOtp,
    bool? isSendingMobileOtp,
    bool? isVerifyingMobileOtp,
    bool? isLookingUpPincode,
    bool? isSubmitting,
    bool? isDraftCompleted,
    String? errorMessage,
    String? noticeMessage,
    String? pincodeError,
    Map<String, String>? fieldErrors,
    bool clearError = false,
    bool clearPincodeError = false,
    bool clearEmailHint = false,
    bool clearMobileHint = false,
  }) {
    return RegistrationFormState(
      currentStep: currentStep ?? this.currentStep,
      vendorId: vendorId ?? this.vendorId,
      ownerName: ownerName ?? this.ownerName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      isEmailOtpSent: isEmailOtpSent ?? this.isEmailOtpSent,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      emailCooldownSeconds: emailCooldownSeconds ?? this.emailCooldownSeconds,
      emailDevOtpHint:
          clearEmailHint ? null : (emailDevOtpHint ?? this.emailDevOtpHint),
      isMobileOtpSent: isMobileOtpSent ?? this.isMobileOtpSent,
      isPhoneVerified: isPhoneVerified ?? this.isPhoneVerified,
      mobileCooldownSeconds:
          mobileCooldownSeconds ?? this.mobileCooldownSeconds,
      mobileDevOtpHint:
          clearMobileHint ? null : (mobileDevOtpHint ?? this.mobileDevOtpHint),
      legalBusinessName: legalBusinessName ?? this.legalBusinessName,
      storeName: storeName ?? this.storeName,
      businessType: businessType ?? this.businessType,
      businessRegistrationType:
          businessRegistrationType ?? this.businessRegistrationType,
      yearOfEstablishment: yearOfEstablishment ?? this.yearOfEstablishment,
      website: website ?? this.website,
      description: description ?? this.description,
      pincode: pincode ?? this.pincode,
      stateName: stateName ?? this.stateName,
      district: district ?? this.district,
      city: city ?? this.city,
      area: area ?? this.area,
      availableLocalities: availableLocalities ?? this.availableLocalities,
      completeAddress: completeAddress ?? this.completeAddress,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      privacyAccepted: privacyAccepted ?? this.privacyAccepted,
      isManualAddress: isManualAddress ?? this.isManualAddress,
      isSendingEmailOtp: isSendingEmailOtp ?? this.isSendingEmailOtp,
      isVerifyingEmailOtp: isVerifyingEmailOtp ?? this.isVerifyingEmailOtp,
      isSendingMobileOtp: isSendingMobileOtp ?? this.isSendingMobileOtp,
      isVerifyingMobileOtp: isVerifyingMobileOtp ?? this.isVerifyingMobileOtp,
      isLookingUpPincode: isLookingUpPincode ?? this.isLookingUpPincode,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isDraftCompleted: isDraftCompleted ?? this.isDraftCompleted,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      noticeMessage: clearError ? null : (noticeMessage ?? this.noticeMessage),
      pincodeError:
          clearPincodeError ? null : (pincodeError ?? this.pincodeError),
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        currentStep,
        vendorId,
        ownerName,
        email,
        phone,
        password,
        confirmPassword,
        isEmailOtpSent,
        isEmailVerified,
        emailCooldownSeconds,
        emailDevOtpHint,
        isMobileOtpSent,
        isPhoneVerified,
        mobileCooldownSeconds,
        mobileDevOtpHint,
        legalBusinessName,
        storeName,
        businessType,
        businessRegistrationType,
        yearOfEstablishment,
        website,
        description,
        pincode,
        stateName,
        district,
        city,
        area,
        availableLocalities,
        completeAddress,
        termsAccepted,
        privacyAccepted,
        isManualAddress,
        isSendingEmailOtp,
        isVerifyingEmailOtp,
        isSendingMobileOtp,
        isVerifyingMobileOtp,
        isLookingUpPincode,
        isSubmitting,
        isDraftCompleted,
        errorMessage,
        noticeMessage,
        pincodeError,
        fieldErrors,
      ];
}

class RegistrationController extends Notifier<RegistrationFormState> {
  Timer? _emailTimer;
  Timer? _mobileTimer;
  String? _lastLookedUpPincode;

  @override
  RegistrationFormState build() {
    ref.onDispose(() {
      _emailTimer?.cancel();
      _mobileTimer?.cancel();
    });

    final activeVendor = ref.read(authSessionProvider).vendor;
    if (activeVendor != null &&
        (activeVendor.accountStatus.isDraft ||
            activeVendor.accountStatus == VendorAccountStatus.needsChanges)) {
      final d = activeVendor.registrationData ?? const <String, dynamic>{};
      final targetStep = (activeVendor.registrationStep).clamp(1, 3);
      return RegistrationFormState(
        currentStep: targetStep,
        vendorId: activeVendor.vendorId,
        ownerName: d['ownerName']?.toString() ?? activeVendor.ownerName ?? '',
        email: d['email']?.toString() ?? activeVendor.email ?? '',
        phone: d['phone']?.toString() ?? activeVendor.phone ?? '',
        isEmailVerified:
            d['isEmailVerified'] == true || activeVendor.isEmailVerified,
        isPhoneVerified:
            d['isPhoneVerified'] == true || activeVendor.isPhoneVerified,
        legalBusinessName: d['legalBusinessName']?.toString() ??
            activeVendor.businessName ??
            '',
        storeName: d['storeName']?.toString() ?? activeVendor.storeName ?? '',
        businessType: d['businessType']?.toString() ?? '',
        businessRegistrationType:
            d['businessRegistrationType']?.toString() ?? '',
        yearOfEstablishment: d['yearOfEstablishment']?.toString() ?? '',
        website: d['website']?.toString() ?? '',
        description: d['description']?.toString() ?? '',
        pincode: d['pincode']?.toString() ?? '',
        stateName: d['state']?.toString() ?? '',
        district: d['district']?.toString() ?? '',
        city: d['city']?.toString() ?? '',
        area: d['area']?.toString() ?? '',
        completeAddress: d['completeAddress']?.toString() ?? '',
        termsAccepted: d['termsAccepted'] == true,
        privacyAccepted: d['privacyAccepted'] == true,
      );
    }

    return const RegistrationFormState();
  }

  void setOwnerName(String val) => _updateField('ownerName', ownerName: val);

  void setEmail(String val) {
    final nextErrors = Map<String, String>.from(state.fieldErrors)
      ..remove('email');
    final changed =
        val.trim().toLowerCase() != state.email.trim().toLowerCase();
    state = state.copyWith(
      email: val,
      fieldErrors: nextErrors,
      clearError: true,
      isEmailVerified: changed ? false : state.isEmailVerified,
      isEmailOtpSent: changed ? false : state.isEmailOtpSent,
      clearEmailHint: changed,
    );
  }

  void setPhone(String val) {
    final nextErrors = Map<String, String>.from(state.fieldErrors)
      ..remove('phone');
    final changed = val.trim() != state.phone.trim();
    state = state.copyWith(
      phone: val,
      fieldErrors: nextErrors,
      clearError: true,
      isPhoneVerified: changed ? false : state.isPhoneVerified,
      isMobileOtpSent: changed ? false : state.isMobileOtpSent,
      clearMobileHint: changed,
    );
  }

  void setPassword(String val) => _updateField('password', password: val);
  void setConfirmPassword(String val) =>
      _updateField('confirmPassword', confirmPassword: val);
  void setLegalBusinessName(String val) =>
      _updateField('legalBusinessName', legalBusinessName: val);
  void setStoreName(String val) => _updateField('storeName', storeName: val);
  void setBusinessType(String val) =>
      _updateField('businessType', businessType: val);
  void setBusinessRegistrationType(String val) =>
      _updateField('businessRegistrationType', businessRegistrationType: val);
  void setYearOfEstablishment(String val) =>
      _updateField('yearOfEstablishment', yearOfEstablishment: val);
  void setWebsite(String val) => _updateField('website', website: val);
  void setDescription(String val) =>
      _updateField('description', description: val);

  void setPincode(String val) {
    final nextErrors = Map<String, String>.from(state.fieldErrors)
      ..remove('pincode');
    state = state.copyWith(
      pincode: val,
      fieldErrors: nextErrors,
      clearError: true,
      clearPincodeError: true,
    );
    if (VendorValidators.validatePincode(val).isValid &&
        val != _lastLookedUpPincode) {
      lookupPincode(val);
    }
  }

  void setStateName(String val) => _updateField('state', stateName: val);
  void setDistrict(String val) => _updateField('district', district: val);
  void setCity(String val) => _updateField('city', city: val);
  void setArea(String val) => _updateField('area', area: val);
  void setCompleteAddress(String val) =>
      _updateField('completeAddress', completeAddress: val);
  void setTermsAccepted(bool val) =>
      _updateField('termsAccepted', termsAccepted: val);
  void setPrivacyAccepted(bool val) =>
      _updateField('privacyAccepted', privacyAccepted: val);
  void toggleManualAddress(bool val) =>
      state = state.copyWith(isManualAddress: val);

  void goToStep(int step) {
    state = state.copyWith(currentStep: step.clamp(1, 3), clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> sendEmailOtp() async {
    final emailCheck = VendorValidators.validateEmail(state.email);
    if (!emailCheck.isValid) {
      _setSingleFieldError('email', emailCheck.error!);
      return;
    }
    final cleanEmail = emailCheck.normalized!;
    state = state.copyWith(
      email: cleanEmail,
      isSendingEmailOtp: true,
      clearError: true,
    );
    try {
      final response = await ref.read(authRepositoryProvider).sendOtp(
            identifier: cleanEmail,
            type: VendorOtpType.registrationEmail,
          );
      _startEmailCooldown(response.cooldownSeconds);
      state = state.copyWith(
        isSendingEmailOtp: false,
        isEmailOtpSent: true,
        emailDevOtpHint: response.devOtpHint,
        noticeMessage: response.devOtpHint != null
            ? 'Email verification code sent to ${VendorValidators.maskIdentifier(cleanEmail)} (Demo OTP: ${response.devOtpHint})'
            : 'Email verification code sent to ${VendorValidators.maskIdentifier(cleanEmail)}.',
      );
    } on AppException catch (error) {
      _setSingleFieldError('email', error.message);
      state = state.copyWith(
        isSendingEmailOtp: false,
        errorMessage: error.message,
      );
    } catch (error) {
      final mapped = ErrorMapper.map(error);
      _setSingleFieldError('email', mapped.message);
      state = state.copyWith(
        isSendingEmailOtp: false,
        errorMessage: mapped.message,
      );
    }
  }

  Future<bool> verifyEmailOtp(String otp) async {
    final otpCheck = VendorValidators.validateOtp(otp);
    if (!otpCheck.isValid) {
      state = state.copyWith(errorMessage: otpCheck.error);
      return false;
    }
    state = state.copyWith(isVerifyingEmailOtp: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).verifyOtp(
            identifier: state.email.trim().toLowerCase(),
            type: VendorOtpType.registrationEmail,
            otp: otpCheck.normalized!,
          );
      state = state.copyWith(
        isVerifyingEmailOtp: false,
        isEmailVerified: true,
        noticeMessage: 'Business email verified successfully!',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isVerifyingEmailOtp: false,
        errorMessage: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isVerifyingEmailOtp: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<void> sendMobileOtp() async {
    final phoneCheck = VendorValidators.validateIndianMobile(state.phone);
    if (!phoneCheck.isValid) {
      _setSingleFieldError('phone', phoneCheck.error!);
      return;
    }
    state = state.copyWith(isSendingMobileOtp: true, clearError: true);
    try {
      final response = await ref.read(authRepositoryProvider).sendOtp(
            identifier: phoneCheck.normalized!,
            type: VendorOtpType.registrationMobile,
          );
      _startMobileCooldown(response.cooldownSeconds);
      state = state.copyWith(
        isSendingMobileOtp: false,
        isMobileOtpSent: true,
        mobileDevOtpHint: response.devOtpHint,
        noticeMessage: response.devOtpHint != null
            ? 'Mobile OTP sent to ${VendorValidators.maskIdentifier(phoneCheck.normalized!)} (Demo OTP: ${response.devOtpHint})'
            : 'Mobile OTP sent to ${VendorValidators.maskIdentifier(phoneCheck.normalized!)}.',
      );
    } on AppException catch (error) {
      _setSingleFieldError('phone', error.message);
      state = state.copyWith(
        isSendingMobileOtp: false,
        errorMessage: error.message,
      );
    } catch (error) {
      final mapped = ErrorMapper.map(error);
      _setSingleFieldError('phone', mapped.message);
      state = state.copyWith(
        isSendingMobileOtp: false,
        errorMessage: mapped.message,
      );
    }
  }

  Future<bool> verifyMobileOtp(String otp) async {
    final otpCheck = VendorValidators.validateOtp(otp);
    if (!otpCheck.isValid) {
      state = state.copyWith(errorMessage: otpCheck.error);
      return false;
    }
    state = state.copyWith(isVerifyingMobileOtp: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).verifyOtp(
            identifier: state.phone.trim(),
            type: VendorOtpType.registrationMobile,
            otp: otpCheck.normalized!,
          );
      state = state.copyWith(
        isVerifyingMobileOtp: false,
        isPhoneVerified: true,
        noticeMessage: 'Mobile number verified successfully!',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isVerifyingMobileOtp: false,
        errorMessage: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isVerifyingMobileOtp: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<bool> submitStep1() async {
    if (state.vendorId != null &&
        state.vendorId!.isNotEmpty &&
        state.password.isEmpty &&
        state.confirmPassword.isEmpty &&
        state.isEmailVerified &&
        state.isPhoneVerified) {
      state = state.copyWith(
        currentStep: 2,
        clearError: true,
        noticeMessage:
            'Resumed existing draft. Continue your business details.',
      );
      return true;
    }

    final errors = <String, String>{};
    final nameCheck = VendorValidators.validateName(
      state.ownerName,
      fieldLabel: 'Owner / Authorized Person Full Name',
    );
    if (!nameCheck.isValid) errors['ownerName'] = nameCheck.error!;

    final emailCheck = VendorValidators.validateEmail(state.email);
    if (!emailCheck.isValid) {
      errors['email'] = emailCheck.error!;
    } else if (!state.isEmailVerified) {
      errors['email'] = 'Please verify your business email with the OTP code.';
    }

    final phoneCheck = VendorValidators.validateIndianMobile(state.phone);
    if (!phoneCheck.isValid) {
      errors['phone'] = phoneCheck.error!;
    } else if (!state.isPhoneVerified) {
      errors['phone'] = 'Please verify your mobile number with the SMS OTP.';
    }

    final passCheck = VendorValidators.validatePassword(state.password);
    if (!passCheck.isValid) errors['password'] = passCheck.error!;

    final confirmCheck = VendorValidators.validateConfirmPassword(
      state.password,
      state.confirmPassword,
    );
    if (!confirmCheck.isValid) errors['confirmPassword'] = confirmCheck.error!;

    if (errors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: errors,
        errorMessage:
            'Please correct the highlighted errors before continuing.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final result = await ref.read(authRepositoryProvider).registerStep1(
            RegistrationStep1Request(
              ownerName: nameCheck.normalized!,
              email: emailCheck.normalized!,
              phone: phoneCheck.normalized!,
              password: state.password,
              confirmPassword: state.confirmPassword,
            ),
          );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(result.vendor);
      state = state.copyWith(
        isSubmitting: false,
        vendorId: result.vendor.vendorId,
        ownerName: nameCheck.normalized!,
        email: emailCheck.normalized!,
        phone: phoneCheck.normalized!,
        currentStep: 2,
        noticeMessage:
            'Account credentials saved. Enter your business details.',
      );
      return true;
    } on AppException catch (error) {
      final serverFields = _extractServerFieldErrors(error);
      state = state.copyWith(
        isSubmitting: false,
        fieldErrors: serverFields,
        errorMessage: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<bool> submitStep2() async {
    final errors = <String, String>{};
    final legalCheck = VendorValidators.validateLegalBusinessName(
      state.legalBusinessName,
    );
    if (!legalCheck.isValid) errors['legalBusinessName'] = legalCheck.error!;

    final storeCheck = VendorValidators.validateStoreName(state.storeName);
    if (!storeCheck.isValid) errors['storeName'] = storeCheck.error!;

    if (state.businessType.isEmpty) {
      errors['businessType'] = 'Please select your Business Supplier Type.';
    }
    if (state.businessRegistrationType.isEmpty) {
      errors['businessRegistrationType'] =
          'Please select your Business Registration Constitution.';
    }

    final yearCheck = VendorValidators.validateYearOfEstablishment(
      state.yearOfEstablishment,
    );
    if (!yearCheck.isValid) errors['yearOfEstablishment'] = yearCheck.error!;

    final webCheck = VendorValidators.validateWebsite(state.website);
    if (!webCheck.isValid) errors['website'] = webCheck.error!;

    final descCheck = VendorValidators.validateBusinessDescription(
      state.description,
    );
    if (!descCheck.isValid) errors['description'] = descCheck.error!;

    if (errors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: errors,
        errorMessage: 'Please fix the highlighted business fields.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final updated =
          await ref.read(authRepositoryProvider).saveRegistrationDraft(
                _buildDraftPayload(step: 3),
                vendorId: state.vendorId,
              );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(updated);
      state = state.copyWith(
        isSubmitting: false,
        currentStep: 3,
        noticeMessage: 'Business information saved to your draft.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        fieldErrors: _extractServerFieldErrors(error),
        errorMessage: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<bool> lookupPincode(String code) async {
    final check = VendorValidators.validatePincode(code);
    if (!check.isValid) {
      state = state.copyWith(pincodeError: check.error);
      return false;
    }

    state = state.copyWith(isLookingUpPincode: true, clearPincodeError: true);
    try {
      final result = await ref.read(authRepositoryProvider).lookupPincode(code);
      _lastLookedUpPincode = code;
      final nextErrors = Map<String, String>.from(state.fieldErrors)
        ..remove('state')
        ..remove('city')
        ..remove('pincode');
      state = state.copyWith(
        isLookingUpPincode: false,
        stateName: result.state,
        city: result.city,
        district: result.district,
        availableLocalities: result.localities,
        area:
            result.localities.isNotEmpty ? result.localities.first : state.area,
        fieldErrors: nextErrors,
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isLookingUpPincode: false,
        isManualAddress: true,
        pincodeError: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isLookingUpPincode: false,
        isManualAddress: true,
        pincodeError: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<bool> submitStep3() async {
    final errors = <String, String>{};
    final pinCheck = VendorValidators.validatePincode(state.pincode);
    if (!pinCheck.isValid) errors['pincode'] = pinCheck.error!;

    final stateCheck = VendorValidators.validateCityOrState(
      state.stateName,
      fieldLabel: 'State',
    );
    if (!stateCheck.isValid) errors['state'] = stateCheck.error!;

    final cityCheck = VendorValidators.validateCityOrState(
      state.city,
      fieldLabel: 'City / Region',
    );
    if (!cityCheck.isValid) errors['city'] = cityCheck.error!;

    final addrCheck = VendorValidators.validateAddress(state.completeAddress);
    if (!addrCheck.isValid) errors['completeAddress'] = addrCheck.error!;

    if (!state.termsAccepted) {
      errors['termsAccepted'] = 'Please accept the Terms & Conditions.';
    }
    if (!state.privacyAccepted) {
      errors['privacyAccepted'] = 'Please accept the Privacy Policy.';
    }

    if (errors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: errors,
        errorMessage: 'Please complete all required business address fields.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final updated =
          await ref.read(authRepositoryProvider).saveRegistrationDraft(
                _buildDraftPayload(step: 4),
                vendorId: state.vendorId,
              );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(updated);
      state = state.copyWith(
        isSubmitting: false,
        isDraftCompleted: true,
        noticeMessage:
            'Registration profile saved! Continue in Phase 4 to complete KYC & Bank verification.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        fieldErrors: _extractServerFieldErrors(error),
        errorMessage: error.message,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  RegistrationDraftPayload _buildDraftPayload({required int step}) {
    return RegistrationDraftPayload(
      ownerName: state.ownerName.trim().replaceAll(RegExp(r'\s+'), ' '),
      email: state.email.trim().toLowerCase(),
      phone: state.phone.trim(),
      isEmailVerified: state.isEmailVerified,
      isPhoneVerified: state.isPhoneVerified,
      legalBusinessName:
          state.legalBusinessName.trim().replaceAll(RegExp(r'\s+'), ' '),
      storeName: state.storeName.trim().replaceAll(RegExp(r'\s+'), ' '),
      businessType: state.businessType,
      businessRegistrationType: state.businessRegistrationType,
      yearOfEstablishment: state.yearOfEstablishment.trim(),
      website: state.website.trim(),
      description: state.description.trim(),
      state: state.stateName.trim(),
      district: state.district.trim(),
      city: state.city.trim(),
      area: state.area.trim(),
      pincode: state.pincode.trim(),
      completeAddress: state.completeAddress.trim(),
      termsAccepted: state.termsAccepted,
      privacyAccepted: state.privacyAccepted,
      currentStep: step,
    );
  }

  void _updateField(
    String errorKey, {
    String? ownerName,
    String? password,
    String? confirmPassword,
    String? legalBusinessName,
    String? storeName,
    String? businessType,
    String? businessRegistrationType,
    String? yearOfEstablishment,
    String? website,
    String? description,
    String? stateName,
    String? district,
    String? city,
    String? area,
    String? completeAddress,
    bool? termsAccepted,
    bool? privacyAccepted,
  }) {
    final nextErrors = Map<String, String>.from(state.fieldErrors)
      ..remove(errorKey);
    state = state.copyWith(
      ownerName: ownerName,
      password: password,
      confirmPassword: confirmPassword,
      legalBusinessName: legalBusinessName,
      storeName: storeName,
      businessType: businessType,
      businessRegistrationType: businessRegistrationType,
      yearOfEstablishment: yearOfEstablishment,
      website: website,
      description: description,
      stateName: stateName,
      district: district,
      city: city,
      area: area,
      completeAddress: completeAddress,
      termsAccepted: termsAccepted,
      privacyAccepted: privacyAccepted,
      fieldErrors: nextErrors,
      clearError: true,
    );
  }

  void _setSingleFieldError(String key, String message) {
    final nextErrors = Map<String, String>.from(state.fieldErrors)
      ..[key] = message;
    state = state.copyWith(fieldErrors: nextErrors);
  }

  Map<String, String> _extractServerFieldErrors(AppException error) {
    final raw = error.details?['fieldErrors'];
    if (raw is! Map) return state.fieldErrors;
    final next = Map<String, String>.from(state.fieldErrors);
    for (final entry in raw.entries) {
      next[entry.key.toString()] = entry.value.toString();
    }
    return next;
  }

  void _startEmailCooldown(int seconds) {
    _emailTimer?.cancel();
    if (seconds <= 0) {
      state = state.copyWith(emailCooldownSeconds: 0);
      return;
    }
    state = state.copyWith(emailCooldownSeconds: seconds);
    _emailTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      final next = state.emailCooldownSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        state = state.copyWith(emailCooldownSeconds: 0);
      } else {
        state = state.copyWith(emailCooldownSeconds: next);
      }
    });
  }

  void _startMobileCooldown(int seconds) {
    _mobileTimer?.cancel();
    if (seconds <= 0) {
      state = state.copyWith(mobileCooldownSeconds: 0);
      return;
    }
    state = state.copyWith(mobileCooldownSeconds: seconds);
    _mobileTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      final next = state.mobileCooldownSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        state = state.copyWith(mobileCooldownSeconds: 0);
      } else {
        state = state.copyWith(mobileCooldownSeconds: next);
      }
    });
  }
}

final registrationControllerProvider =
    NotifierProvider.autoDispose<RegistrationController, RegistrationFormState>(
  RegistrationController.new,
);
