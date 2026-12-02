import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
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

  const RegistrationFormState({
    this.termsAccepted = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  RegistrationFormState copyWith({
    bool? termsAccepted,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RegistrationFormState(
      termsAccepted: termsAccepted ?? this.termsAccepted,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [termsAccepted, isSubmitting, errorMessage];
}

class RegistrationController extends Notifier<RegistrationFormState> {
  @override
  RegistrationFormState build() => const RegistrationFormState();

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
    final clipped = cleaned.length > 4 ? cleaned.substring(0, 4) : cleaned;
    state = state.copyWith(otp: clipped, clearError: true);
  }

  Future<bool> verifyAndSignIn() async {
    final draft = ref.read(authFlowDraftProvider);
    final codeError = Validators.otpCode(state.otp, length: 4);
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
      final verifyRes = await repo.verifyOtp(
        phone: draft.phoneDigits,
        otp: state.otp,
        purpose: draft.purpose,
        challengeToken: draft.challengeToken,
      );

      late final OtpVerifyResult sessionResult;
      if (draft.purpose == 'REGISTER') {
        final regToken = verifyRes.registrationToken;
        if (regToken == null || regToken.isEmpty) {
          throw StateError('Missing registration verification token.');
        }
        sessionResult = await repo.registerPartner(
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
      } else {
        sessionResult = verifyRes;
      }

      final partner = sessionResult.partner;
      if (partner == null || !partner.isDeliveryPartnerRole) {
        state = state.copyWith(
          isVerifying: false,
          errorMessage: 'Access denied: invalid Delivery Partner account role.',
        );
        return false;
      }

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
