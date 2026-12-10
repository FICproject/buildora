import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../kyc/domain/entities/kyc_entities.dart';
import '../../../kyc/domain/repositories/kyc_repository.dart';
import '../../../kyc/presentation/providers/kyc_providers.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/delivery_partner_user.dart';
import '../../domain/repositories/auth_repository.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return AuthRemoteDataSource(ref.watch(apiClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remote: ref.watch(authRemoteDataSourceProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

/// Complete 4-step registration data carried through OTP verification and final submission.
class FullRegistrationBundle {
  final String fullName;
  final String phoneDigits;
  final String? email;
  final String dateOfBirth;
  final String gender;

  final String stateName;
  final String district;
  final String city;
  final String pincode;
  final String fullAddress;
  final String? landmark;
  final String? referralCode;

  final String vehicleType;
  final String vehicleRegistrationNumber;
  final String vehicleBrand;
  final String vehicleModel;
  final String? vehicleCapacityKg;
  final String drivingLicenceNumber;
  final String drivingLicenceCategory;
  final String drivingLicenceExpiry;

  final String aadhaarNumber;
  final String panNumber;

  final String bankAccountHolderName;
  final String bankAccountNumber;
  final String bankIfsc;
  final String bankName;

  final PickedDocumentFile? profilePhotoDoc;
  final PickedDocumentFile? aadhaarFrontDoc;
  final PickedDocumentFile? aadhaarBackDoc;
  final PickedDocumentFile? panCardDoc;
  final PickedDocumentFile? drivingLicenceDoc;
  final PickedDocumentFile? vehiclePhotoDoc;
  final PickedDocumentFile? rcDoc;
  final PickedDocumentFile? insuranceDoc;
  final PickedDocumentFile? fitnessPermitDoc;
  final PickedDocumentFile? bankProofDoc;

  const FullRegistrationBundle({
    required this.fullName,
    required this.phoneDigits,
    this.email,
    required this.dateOfBirth,
    required this.gender,
    required this.stateName,
    required this.district,
    required this.city,
    required this.pincode,
    required this.fullAddress,
    this.landmark,
    this.referralCode,
    required this.vehicleType,
    required this.vehicleRegistrationNumber,
    required this.vehicleBrand,
    required this.vehicleModel,
    this.vehicleCapacityKg,
    required this.drivingLicenceNumber,
    required this.drivingLicenceCategory,
    required this.drivingLicenceExpiry,
    required this.aadhaarNumber,
    required this.panNumber,
    required this.bankAccountHolderName,
    required this.bankAccountNumber,
    required this.bankIfsc,
    required this.bankName,
    this.profilePhotoDoc,
    this.aadhaarFrontDoc,
    this.aadhaarBackDoc,
    this.panCardDoc,
    this.drivingLicenceDoc,
    this.vehiclePhotoDoc,
    this.rcDoc,
    this.insuranceDoc,
    this.fitnessPermitDoc,
    this.bankProofDoc,
  });
}

/// Shared authentication draft carried between Login / Register / OTP Verification.
class AuthFlowDraft extends Equatable {
  final String phoneDigits;
  final String purpose; // 'LOGIN' | 'REGISTER'
  final String? challengeToken;
  final int resendSecondsRemaining;
  final String? devOtpHint;

  // Registration-only fields saved cleanly after OTP verification
  final String? fullName;
  final String? email;
  final String? city;
  final String? state;
  final String? pincode;
  final String? referralCode;
  final bool termsAccepted;
  final FullRegistrationBundle? registrationBundle;
  final DeliveryPartnerUser? createdPartner;

  const AuthFlowDraft({
    this.phoneDigits = '',
    this.purpose = 'LOGIN',
    this.challengeToken,
    this.resendSecondsRemaining = 0,
    this.devOtpHint,
    this.fullName,
    this.email,
    this.city,
    this.state,
    this.pincode,
    this.referralCode,
    this.termsAccepted = false,
    this.registrationBundle,
    this.createdPartner,
  });

  AuthFlowDraft copyWith({
    String? phoneDigits,
    String? purpose,
    String? challengeToken,
    bool clearChallengeToken = false,
    int? resendSecondsRemaining,
    String? devOtpHint,
    bool clearDevOtpHint = false,
    String? fullName,
    String? email,
    String? city,
    String? state,
    String? pincode,
    String? referralCode,
    bool? termsAccepted,
    FullRegistrationBundle? registrationBundle,
    DeliveryPartnerUser? createdPartner,
  }) {
    return AuthFlowDraft(
      phoneDigits: phoneDigits ?? this.phoneDigits,
      purpose: purpose ?? this.purpose,
      challengeToken:
          clearChallengeToken ? null : (challengeToken ?? this.challengeToken),
      resendSecondsRemaining:
          resendSecondsRemaining ?? this.resendSecondsRemaining,
      devOtpHint: clearDevOtpHint ? null : (devOtpHint ?? this.devOtpHint),
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      referralCode: referralCode ?? this.referralCode,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      registrationBundle: registrationBundle ?? this.registrationBundle,
      createdPartner: createdPartner ?? this.createdPartner,
    );
  }

  @override
  List<Object?> get props => [
        phoneDigits,
        purpose,
        challengeToken,
        resendSecondsRemaining,
        devOtpHint,
        fullName,
        email,
        city,
        state,
        pincode,
        referralCode,
        termsAccepted,
      ];
}

class AuthFlowDraftNotifier extends Notifier<AuthFlowDraft> {
  @override
  AuthFlowDraft build() => const AuthFlowDraft();

  void startLogin({
    required String phoneDigits,
    required String challengeToken,
    required int resendAfterSeconds,
    String? devOtpHint,
  }) {
    state = AuthFlowDraft(
      phoneDigits: phoneDigits,
      purpose: 'LOGIN',
      challengeToken: challengeToken,
      resendSecondsRemaining: resendAfterSeconds,
      devOtpHint: devOtpHint,
    );
  }

  void startRegistration({
    required String fullName,
    required String phoneDigits,
    String? email,
    required String city,
    required String stateName,
    required String pincode,
    String? referralCode,
    required bool termsAccepted,
    required String challengeToken,
    required int resendAfterSeconds,
    String? devOtpHint,
    FullRegistrationBundle? registrationBundle,
  }) {
    state = AuthFlowDraft(
      phoneDigits: phoneDigits,
      purpose: 'REGISTER',
      challengeToken: challengeToken,
      resendSecondsRemaining: resendAfterSeconds,
      devOtpHint: devOtpHint,
      fullName: fullName,
      email: email,
      city: city,
      state: stateName,
      pincode: pincode,
      referralCode: referralCode,
      termsAccepted: termsAccepted,
      registrationBundle: registrationBundle,
    );
  }

  void updateChallenge({
    required String challengeToken,
    required int resendAfterSeconds,
    String? devOtpHint,
  }) {
    state = state.copyWith(
      challengeToken: challengeToken,
      resendSecondsRemaining: resendAfterSeconds,
      devOtpHint: devOtpHint,
      clearDevOtpHint: devOtpHint == null,
    );
  }

  void markAccountCreated(DeliveryPartnerUser partner) {
    state = state.copyWith(createdPartner: partner);
  }

  void clear() {
    state = const AuthFlowDraft();
  }
}

final authFlowDraftProvider =
    NotifierProvider<AuthFlowDraftNotifier, AuthFlowDraft>(
  AuthFlowDraftNotifier.new,
);

// ---------------------------------------------------------------------------
// Login Form State & Controller
// ---------------------------------------------------------------------------

class LoginFormState extends Equatable {
  final String phoneInput;
  final bool isSubmitting;
  final String? errorMessage;

  const LoginFormState({
    this.phoneInput = '',
    this.isSubmitting = false,
    this.errorMessage,
  });

  LoginFormState copyWith({
    String? phoneInput,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LoginFormState(
      phoneInput: phoneInput ?? this.phoneInput,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [phoneInput, isSubmitting, errorMessage];
}

class LoginController extends Notifier<LoginFormState> {
  @override
  LoginFormState build() => const LoginFormState();

  void updatePhone(String value) {
    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');
    final clipped =
        digitsOnly.length > 10 ? digitsOnly.substring(0, 10) : digitsOnly;
    state = state.copyWith(phoneInput: clipped, clearError: true);
  }

  Future<bool> submit() async {
    final validationError = Validators.indianMobile(state.phoneInput);
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final result = await ref.read(authRepositoryProvider).requestOtp(
            phone: state.phoneInput,
            purpose: 'LOGIN',
          );
      ref.read(authFlowDraftProvider.notifier).startLogin(
            phoneDigits:
                result.phone.isNotEmpty ? result.phone : state.phoneInput,
            challengeToken: result.challengeToken,
            resendAfterSeconds: result.resendAfterSeconds,
            devOtpHint: result.devMode ? result.devOtp : null,
          );
      state = state.copyWith(isSubmitting: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }
}

final loginControllerProvider =
    NotifierProvider<LoginController, LoginFormState>(LoginController.new);

// ---------------------------------------------------------------------------
// Registration Form State & Controller
// ---------------------------------------------------------------------------

class RegistrationFormState extends Equatable {
  final bool termsAccepted;
  final bool isSubmitting;
  final String? errorMessage;
  final bool isMobileVerified;
  final String? verifiedPhone;
  final String? registrationToken;

  const RegistrationFormState({
    this.termsAccepted = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.isMobileVerified = false,
    this.verifiedPhone,
    this.registrationToken,
  });

  RegistrationFormState copyWith({
    bool? termsAccepted,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    bool? isMobileVerified,
    String? verifiedPhone,
    String? registrationToken,
    bool clearVerification = false,
  }) {
    return RegistrationFormState(
      termsAccepted: termsAccepted ?? this.termsAccepted,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isMobileVerified:
          clearVerification ? false : (isMobileVerified ?? this.isMobileVerified),
      verifiedPhone:
          clearVerification ? null : (verifiedPhone ?? this.verifiedPhone),
      registrationToken: clearVerification
          ? null
          : (registrationToken ?? this.registrationToken),
    );
  }

  @override
  List<Object?> get props => [
        termsAccepted,
        isSubmitting,
        errorMessage,
        isMobileVerified,
        verifiedPhone,
        registrationToken,
      ];
}

Future<DeliveryPartnerUser?> _completeRegistrationBundle({
  required Ref ref,
  required AuthRepository repo,
  required RegisterPartnerPayload registerPayload,
  FullRegistrationBundle? bundle,
  DeliveryPartnerUser? alreadyCreatedPartner,
  void Function(DeliveryPartnerUser partner)? onPartnerCreated,
}) async {
  var resolvedPartner = alreadyCreatedPartner;
  if (resolvedPartner == null) {
    final regRes = await repo.registerPartner(registerPayload);
    resolvedPartner = regRes.partner;
    if (resolvedPartner != null) {
      onPartnerCreated?.call(resolvedPartner);
    }
  }

  if (bundle != null && resolvedPartner != null) {
    final kycRepo = ref.read(kycRepositoryProvider);
    final uploads = <({
      String docType,
      PickedDocumentFile? file,
      String? docNumber,
    })>[
      (docType: 'PROFILE_PHOTO', file: bundle.profilePhotoDoc, docNumber: null),
      (
        docType: 'AADHAAR_FRONT',
        file: bundle.aadhaarFrontDoc,
        docNumber: bundle.aadhaarNumber,
      ),
      (docType: 'AADHAAR_BACK', file: bundle.aadhaarBackDoc, docNumber: null),
      (docType: 'PAN_CARD', file: bundle.panCardDoc, docNumber: bundle.panNumber),
      (
        docType: 'DRIVING_LICENCE_FRONT',
        file: bundle.drivingLicenceDoc,
        docNumber: bundle.drivingLicenceNumber,
      ),
      (
        docType: 'VEHICLE_RC',
        file: bundle.rcDoc,
        docNumber: bundle.vehicleRegistrationNumber,
      ),
      (docType: 'INSURANCE', file: bundle.insuranceDoc, docNumber: null),
      (
        docType: 'POLLUTION_CERTIFICATE',
        file: bundle.fitnessPermitDoc,
        docNumber: null,
      ),
      (docType: 'ADDITIONAL', file: bundle.vehiclePhotoDoc, docNumber: null),
      (docType: 'BANK_PROOF', file: bundle.bankProofDoc, docNumber: null),
    ];

    for (final item in uploads) {
      if (item.file != null) {
        await kycRepo.uploadDocument(
          docType: item.docType,
          file: item.file!,
          docNumber: item.docNumber,
        );
      }
    }

    final addressLine = bundle.landmark != null &&
            bundle.landmark!.trim().isNotEmpty
        ? '${bundle.fullAddress.trim()}, Landmark: ${bundle.landmark!.trim()}'
        : bundle.fullAddress.trim();

    await kycRepo.saveOrSubmitOnboarding(
      OnboardingUpsertPayload(
        mode: 'SUBMIT',
        personalInfo: PartnerPersonalInfo(
          fullName: bundle.fullName.trim(),
          dateOfBirth: bundle.dateOfBirth.trim(),
          gender: bundle.gender.trim().toUpperCase(),
          phone: bundle.phoneDigits,
          email: bundle.email?.trim() ?? '',
          residentialAddress: addressLine,
          state: bundle.stateName.trim(),
          district: bundle.district.trim(),
          city: bundle.city.trim(),
          pincode: bundle.pincode.trim(),
        ),
        aadhaarNumber: bundle.aadhaarNumber.trim(),
        panNumber: bundle.panNumber.trim().toUpperCase(),
        licenceNumber: bundle.drivingLicenceNumber.trim().toUpperCase(),
        licenceHolderName: bundle.fullName.trim(),
        licenceExpiryDate: bundle.drivingLicenceExpiry.trim(),
        licenceCategory: bundle.drivingLicenceCategory.trim(),
        vehicleType: bundle.vehicleType.trim(),
        vehicleRegistrationNumber:
            bundle.vehicleRegistrationNumber.trim().toUpperCase(),
        vehicleMakeModel:
            '${bundle.vehicleBrand.trim()} ${bundle.vehicleModel.trim()}'.trim(),
        bankAccountHolderName: bundle.bankAccountHolderName.trim(),
        bankName: bundle.bankName.trim(),
        bankAccountNumber: bundle.bankAccountNumber.trim(),
        bankIfsc: bundle.bankIfsc.trim().toUpperCase(),
        termsAccepted: true,
      ),
    );

    final refreshed = await repo.fetchSession();
    if (refreshed.authenticated && refreshed.partner != null) {
      resolvedPartner = refreshed.partner;
    }
  }

  return resolvedPartner;
}

class RegistrationController extends Notifier<RegistrationFormState> {
  @override
  RegistrationFormState build() => const RegistrationFormState();

  void setMobileVerified({
    required String phone,
    required String registrationToken,
  }) {
    state = state.copyWith(
      isMobileVerified: true,
      verifiedPhone: Validators.normalizeIndianMobile(phone),
      registrationToken: registrationToken,
      clearError: true,
    );
  }

  void resetMobileVerification() {
    if (state.isMobileVerified ||
        state.verifiedPhone != null ||
        state.registrationToken != null) {
      state = state.copyWith(clearVerification: true);
    }
  }

  void setTermsAccepted(bool accepted) {
    state = state.copyWith(termsAccepted: accepted, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<bool> submit({
    required String fullName,
    required String phone,
    String? email,
    required String city,
    required String stateName,
    required String pincode,
    String? referralCode,
  }) async {
    if (!state.termsAccepted) {
      state = state.copyWith(
        errorMessage:
            'Please accept the Terms & Conditions and Privacy Policy to continue.',
      );
      return false;
    }

    final cleanPhone = Validators.normalizeIndianMobile(phone);
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final otpResult = await ref.read(authRepositoryProvider).requestOtp(
            phone: cleanPhone,
            purpose: 'REGISTER',
          );

      ref.read(authFlowDraftProvider.notifier).startRegistration(
            fullName: fullName.trim(),
            phoneDigits:
                otpResult.phone.isNotEmpty ? otpResult.phone : cleanPhone,
            email: email?.trim(),
            city: city.trim(),
            stateName: stateName.trim(),
            pincode: pincode.trim(),
            referralCode: referralCode?.trim(),
            termsAccepted: true,
            challengeToken: otpResult.challengeToken,
            resendAfterSeconds: otpResult.resendAfterSeconds,
            devOtpHint: otpResult.devMode ? otpResult.devOtp : null,
          );

      state = state.copyWith(isSubmitting: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> submitFullRegistration(FullRegistrationBundle bundle) async {
    if (!state.termsAccepted) {
      state = state.copyWith(
        errorMessage:
            'Please accept the Terms & Conditions and Privacy Policy to continue.',
      );
      return false;
    }

    final cleanPhone = Validators.normalizeIndianMobile(bundle.phoneDigits);
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final otpResult = await ref.read(authRepositoryProvider).requestOtp(
            phone: cleanPhone,
            purpose: 'REGISTER',
          );

      ref.read(authFlowDraftProvider.notifier).startRegistration(
            fullName: bundle.fullName.trim(),
            phoneDigits:
                otpResult.phone.isNotEmpty ? otpResult.phone : cleanPhone,
            email: bundle.email?.trim(),
            city: bundle.city.trim(),
            stateName: bundle.stateName.trim(),
            pincode: bundle.pincode.trim(),
            referralCode: bundle.referralCode?.trim(),
            termsAccepted: true,
            challengeToken: otpResult.challengeToken,
            resendAfterSeconds: otpResult.resendAfterSeconds,
            devOtpHint: otpResult.devMode ? otpResult.devOtp : null,
            registrationBundle: bundle,
          );

      state = state.copyWith(isSubmitting: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> completeVerifiedRegistration({
    required FullRegistrationBundle bundle,
    required String registrationToken,
  }) async {
    if (!state.termsAccepted) {
      state = state.copyWith(
        errorMessage:
            'Please accept the Terms & Conditions and Privacy Policy to continue.',
      );
      return false;
    }

    final cleanPhone = Validators.normalizeIndianMobile(bundle.phoneDigits);
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final draft = ref.read(authFlowDraftProvider);
      final partner = await _completeRegistrationBundle(
        ref: ref,
        repo: repo,
        registerPayload: RegisterPartnerPayload(
          fullName: bundle.fullName.trim(),
          phone: cleanPhone,
          email: bundle.email?.trim(),
          city: bundle.city.trim(),
          state: bundle.stateName.trim(),
          pincode: bundle.pincode.trim(),
          referralCode: bundle.referralCode?.trim(),
          termsAccepted: true,
          registrationToken: registrationToken,
        ),
        bundle: bundle,
        alreadyCreatedPartner: draft.createdPartner,
        onPartnerCreated: (p) =>
            ref.read(authFlowDraftProvider.notifier).markAccountCreated(p),
      );

      if (partner == null || !partner.isDeliveryPartnerRole) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Access denied: invalid Delivery Partner account role.',
        );
        return false;
      }

      await ref.read(localStorageProvider).clearRegistrationDraft();
      ref.read(authSessionProvider.notifier).applyAuthenticatedPartner(partner);
      ref.read(authFlowDraftProvider.notifier).clear();
      state = state.copyWith(isSubmitting: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }
}

final registrationControllerProvider =
    NotifierProvider<RegistrationController, RegistrationFormState>(
  RegistrationController.new,
);

// ---------------------------------------------------------------------------
// OTP Verification State & Controller
// ---------------------------------------------------------------------------

class OtpVerificationState extends Equatable {
  final String otp;
  final int resendSecondsRemaining;
  final bool isVerifying;
  final bool isResending;
  final String? errorMessage;

  const OtpVerificationState({
    this.otp = '',
    this.resendSecondsRemaining = 30,
    this.isVerifying = false,
    this.isResending = false,
    this.errorMessage,
  });

  OtpVerificationState copyWith({
    String? otp,
    int? resendSecondsRemaining,
    bool? isVerifying,
    bool? isResending,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OtpVerificationState(
      otp: otp ?? this.otp,
      resendSecondsRemaining:
          resendSecondsRemaining ?? this.resendSecondsRemaining,
      isVerifying: isVerifying ?? this.isVerifying,
      isResending: isResending ?? this.isResending,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        otp,
        resendSecondsRemaining,
        isVerifying,
        isResending,
        errorMessage,
      ];
}

class OtpVerificationController extends Notifier<OtpVerificationState> {
  Timer? _countdownTimer;

  @override
  OtpVerificationState build() {
    ref.onDispose(() {
      _countdownTimer?.cancel();
    });
    final initialCooldown =
        ref.read(authFlowDraftProvider).resendSecondsRemaining;
    return OtpVerificationState(
      resendSecondsRemaining: initialCooldown > 0 ? initialCooldown : 30,
    );
  }

  void startCooldown(int seconds) {
    _countdownTimer?.cancel();
    final safeSeconds = seconds > 0 ? seconds : 30;
    state = state.copyWith(resendSecondsRemaining: safeSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.resendSecondsRemaining <= 1) {
        timer.cancel();
        state = state.copyWith(resendSecondsRemaining: 0);
      } else {
        state = state.copyWith(
          resendSecondsRemaining: state.resendSecondsRemaining - 1,
        );
      }
    });
  }

  void updateOtp(String code) {
    final cleaned = code.replaceAll(RegExp(r'\D'), '');
    final clipped = cleaned.length > 6 ? cleaned.substring(0, 6) : cleaned;
    state = state.copyWith(otp: clipped, clearError: true);
  }

  Future<bool> verifyAndSignIn() async {
    final draft = ref.read(authFlowDraftProvider);
    final codeError = Validators.otpCode(state.otp, length: 6);
    if (codeError != null) {
      state = state.copyWith(errorMessage: codeError);
      return false;
    }
    if (draft.phoneDigits.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Session details missing. Please start again.',
      );
      return false;
    }

    state = state.copyWith(isVerifying: true, clearError: true);
    try {
      final repo = ref.read(authRepositoryProvider);
      DeliveryPartnerUser? resolvedPartner = draft.createdPartner;

      if (draft.purpose == 'REGISTER') {
        if (resolvedPartner == null) {
          final verifyRes = await repo.verifyOtp(
            phone: draft.phoneDigits,
            otp: state.otp,
            purpose: draft.purpose,
            challengeToken: draft.challengeToken,
          );
          final regToken = verifyRes.registrationToken;
          if (regToken == null || regToken.isEmpty) {
            throw StateError('Missing registration verification token.');
          }
          final regRes = await repo.registerPartner(
            RegisterPartnerPayload(
              fullName: draft.fullName ?? '',
              phone: draft.phoneDigits,
              email: draft.email,
              city: draft.city ?? '',
              state: draft.state ?? '',
              pincode: draft.pincode ?? '',
              referralCode: draft.referralCode,
              termsAccepted: draft.termsAccepted,
              registrationToken: regToken,
            ),
          );
          resolvedPartner = regRes.partner;
          if (resolvedPartner != null) {
            ref
                .read(authFlowDraftProvider.notifier)
                .markAccountCreated(resolvedPartner);
          }
        }

        final bundle = draft.registrationBundle;
        if (bundle != null && resolvedPartner != null) {
          final kycRepo = ref.read(kycRepositoryProvider);
          final uploads = <({
            String docType,
            PickedDocumentFile? file,
            String? docNumber,
          })>[
            (
              docType: 'PROFILE_PHOTO',
              file: bundle.profilePhotoDoc,
              docNumber: null,
            ),
            (
              docType: 'AADHAAR_FRONT',
              file: bundle.aadhaarFrontDoc,
              docNumber: bundle.aadhaarNumber,
            ),
            (
              docType: 'AADHAAR_BACK',
              file: bundle.aadhaarBackDoc,
              docNumber: null,
            ),
            (
              docType: 'PAN_CARD',
              file: bundle.panCardDoc,
              docNumber: bundle.panNumber,
            ),
            (
              docType: 'DRIVING_LICENCE_FRONT',
              file: bundle.drivingLicenceDoc,
              docNumber: bundle.drivingLicenceNumber,
            ),
            (
              docType: 'VEHICLE_RC',
              file: bundle.rcDoc,
              docNumber: bundle.vehicleRegistrationNumber,
            ),
            (
              docType: 'INSURANCE',
              file: bundle.insuranceDoc,
              docNumber: null,
            ),
            (
              docType: 'POLLUTION_CERTIFICATE',
              file: bundle.fitnessPermitDoc,
              docNumber: null,
            ),
            (
              docType: 'ADDITIONAL',
              file: bundle.vehiclePhotoDoc,
              docNumber: null,
            ),
            (
              docType: 'BANK_PROOF',
              file: bundle.bankProofDoc,
              docNumber: null,
            ),
          ];

          for (final item in uploads) {
            if (item.file != null) {
              await kycRepo.uploadDocument(
                docType: item.docType,
                file: item.file!,
                docNumber: item.docNumber,
              );
            }
          }

          final addressLine = bundle.landmark != null &&
                  bundle.landmark!.trim().isNotEmpty
              ? '${bundle.fullAddress.trim()}, Landmark: ${bundle.landmark!.trim()}'
              : bundle.fullAddress.trim();

          await kycRepo.saveOrSubmitOnboarding(
            OnboardingUpsertPayload(
              mode: 'SUBMIT',
              personalInfo: PartnerPersonalInfo(
                fullName: bundle.fullName.trim(),
                dateOfBirth: bundle.dateOfBirth.trim(),
                gender: bundle.gender.trim().toUpperCase(),
                phone: bundle.phoneDigits,
                email: bundle.email?.trim() ?? '',
                residentialAddress: addressLine,
                state: bundle.stateName.trim(),
                district: bundle.district.trim(),
                city: bundle.city.trim(),
                pincode: bundle.pincode.trim(),
              ),
              aadhaarNumber: bundle.aadhaarNumber.trim(),
              panNumber: bundle.panNumber.trim().toUpperCase(),
              licenceNumber:
                  bundle.drivingLicenceNumber.trim().toUpperCase(),
              licenceHolderName: bundle.fullName.trim(),
              licenceExpiryDate: bundle.drivingLicenceExpiry.trim(),
              licenceCategory: bundle.drivingLicenceCategory.trim(),
              vehicleType: bundle.vehicleType.trim(),
              vehicleRegistrationNumber:
                  bundle.vehicleRegistrationNumber.trim().toUpperCase(),
              vehicleMakeModel:
                  '${bundle.vehicleBrand.trim()} ${bundle.vehicleModel.trim()}'
                      .trim(),
              bankAccountHolderName: bundle.bankAccountHolderName.trim(),
              bankName: bundle.bankName.trim(),
              bankAccountNumber: bundle.bankAccountNumber.trim(),
              bankIfsc: bundle.bankIfsc.trim().toUpperCase(),
              termsAccepted: true,
            ),
          );

          final refreshed = await repo.fetchSession();
          if (refreshed.authenticated && refreshed.partner != null) {
            resolvedPartner = refreshed.partner;
          }
        }
      } else {
        final verifyRes = await repo.verifyOtp(
          phone: draft.phoneDigits,
          otp: state.otp,
          purpose: draft.purpose,
          challengeToken: draft.challengeToken,
        );
        resolvedPartner = verifyRes.partner;
      }

      final partner = resolvedPartner;
      if (partner == null || !partner.isDeliveryPartnerRole) {
        state = state.copyWith(
          isVerifying: false,
          errorMessage: 'Access denied: invalid Delivery Partner account role.',
        );
        return false;
      }

      await ref.read(localStorageProvider).clearRegistrationDraft();
      ref.read(authSessionProvider.notifier).applyAuthenticatedPartner(partner);
      ref.read(authFlowDraftProvider.notifier).clear();
      _countdownTimer?.cancel();
      state = state.copyWith(isVerifying: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isVerifying: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> resendOtp() async {
    if (state.resendSecondsRemaining > 0 || state.isResending) {
      return false;
    }
    final draft = ref.read(authFlowDraftProvider);
    if (draft.phoneDigits.isEmpty) return false;

    state = state.copyWith(isResending: true, clearError: true);
    try {
      final result = await ref.read(authRepositoryProvider).requestOtp(
            phone: draft.phoneDigits,
            purpose: draft.purpose,
          );
      ref.read(authFlowDraftProvider.notifier).updateChallenge(
            challengeToken: result.challengeToken,
            resendAfterSeconds: result.resendAfterSeconds,
            devOtpHint: result.devMode ? result.devOtp : null,
          );
      startCooldown(result.resendAfterSeconds);
      state = state.copyWith(isResending: false, otp: '');
      return true;
    } catch (e) {
      state = state.copyWith(
        isResending: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }
}

final otpVerificationControllerProvider = NotifierProvider.autoDispose<
    OtpVerificationController, OtpVerificationState>(
  OtpVerificationController.new,
);
