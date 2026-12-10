import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../providers/core_providers.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/models/auth_models.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/customer_user.dart';
import '../../domain/repositories/auth_repository.dart';

/// Granular authentication workflow phase matching Phase 3 state requirements.
enum AuthFlowPhase {
  initial,
  loading,
  unauthenticated,
  otpSent,
  verifyingOtp,
  authenticated,
  error,
}

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return AuthRemoteDataSource(
    apiClient: ref.watch(apiClientProvider),
    config: ref.watch(appConfigProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remote: ref.watch(authRemoteDataSourceProvider),
    authFoundation: ref.read(authFoundationProvider.notifier),
  );
});

/// Preserved authentication flow draft spanning Login, Registration, and OTP steps
/// so navigation between screens or Change Mobile Number retains entered form details.
class AuthDraftState {
  final bool isRegistrationFlow;
  final AuthCountry selectedCountry;
  final String phoneDigits;
  final String fullName;
  final String email;
  final String? redirectTo;
  final String? devOtp;
  final int cooldownSeconds;
  final int expiresInSeconds;

  const AuthDraftState({
    this.isRegistrationFlow = false,
    this.selectedCountry = AuthCountry.india,
    this.phoneDigits = '',
    this.fullName = '',
    this.email = '',
    this.redirectTo,
    this.devOtp,
    this.cooldownSeconds = 30,
    this.expiresInSeconds = 300,
  });

  String get maskedMobile => AuthCountry.maskMobile(
        dialCode: selectedCountry.dialCode,
        rawDigits: phoneDigits,
      );

  AuthDraftState copyWith({
    bool? isRegistrationFlow,
    AuthCountry? selectedCountry,
    String? phoneDigits,
    String? fullName,
    String? email,
    String? redirectTo,
    bool clearRedirect = false,
    String? devOtp,
    bool clearDevOtp = false,
    int? cooldownSeconds,
    int? expiresInSeconds,
  }) {
    return AuthDraftState(
      isRegistrationFlow: isRegistrationFlow ?? this.isRegistrationFlow,
      selectedCountry: selectedCountry ?? this.selectedCountry,
      phoneDigits: phoneDigits ?? this.phoneDigits,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      redirectTo: clearRedirect ? null : (redirectTo ?? this.redirectTo),
      devOtp: clearDevOtp ? null : (devOtp ?? this.devOtp),
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      expiresInSeconds: expiresInSeconds ?? this.expiresInSeconds,
    );
  }
}

class AuthDraftNotifier extends Notifier<AuthDraftState> {
  @override
  AuthDraftState build() => const AuthDraftState();

  void setRedirectTo(String? redirect) {
    if (redirect == null || redirect.isEmpty) return;
    if (state.redirectTo != redirect) {
      state = state.copyWith(redirectTo: redirect);
    }
  }

  void saveLoginDraft({
    required AuthCountry country,
    required String phoneDigits,
    String fullName = '',
    String? redirectTo,
    String? devOtp,
    int cooldownSeconds = 30,
    int expiresInSeconds = 300,
  }) {
    state = state.copyWith(
      isRegistrationFlow: false,
      selectedCountry: country,
      phoneDigits: phoneDigits,
      fullName: fullName,
      redirectTo: redirectTo ?? state.redirectTo,
      devOtp: devOtp,
      clearDevOtp: devOtp == null,
      cooldownSeconds: cooldownSeconds,
      expiresInSeconds: expiresInSeconds,
    );
  }

  void saveRegistrationDraft({
    required AuthCountry country,
    required String phoneDigits,
    required String fullName,
    required String email,
    String? redirectTo,
    String? devOtp,
    int cooldownSeconds = 30,
    int expiresInSeconds = 300,
  }) {
    state = state.copyWith(
      isRegistrationFlow: true,
      selectedCountry: country,
      phoneDigits: phoneDigits,
      fullName: fullName,
      email: email,
      redirectTo: redirectTo ?? state.redirectTo,
      devOtp: devOtp,
      clearDevOtp: devOtp == null,
      cooldownSeconds: cooldownSeconds,
      expiresInSeconds: expiresInSeconds,
    );
  }

  void updateRegistrationFields({
    AuthCountry? country,
    String? phoneDigits,
    String? fullName,
    String? email,
  }) {
    state = state.copyWith(
      selectedCountry: country,
      phoneDigits: phoneDigits,
      fullName: fullName,
      email: email,
    );
  }

  void updateDevOtp({
    String? devOtp,
    int? cooldownSeconds,
    int? expiresInSeconds,
  }) {
    state = state.copyWith(
      devOtp: devOtp,
      clearDevOtp: devOtp == null,
      cooldownSeconds: cooldownSeconds,
      expiresInSeconds: expiresInSeconds,
    );
  }

  void resetAll() {
    state = const AuthDraftState();
  }
}

final authDraftProvider =
    NotifierProvider<AuthDraftNotifier, AuthDraftState>(AuthDraftNotifier.new);

// ---------------------------------------------------------------------------
// Login Provider
// ---------------------------------------------------------------------------

class LoginState {
  final AuthFlowPhase phase;
  final AuthCountry country;
  final String fullNameInput;
  final String? fullNameError;
  final String phoneInput;
  final String? phoneError;
  final String? serverError;
  final int shakeKey;

  const LoginState({
    this.phase = AuthFlowPhase.unauthenticated,
    this.country = AuthCountry.india,
    this.fullNameInput = '',
    this.fullNameError,
    this.phoneInput = '',
    this.phoneError,
    this.serverError,
    this.shakeKey = 0,
  });

  bool get isLoading => phase == AuthFlowPhase.loading;

  bool get isFormValid =>
      LoginNotifier.validateFullName(fullNameInput) == null &&
      country.validateMobile(phoneInput) == null;

  LoginState copyWith({
    AuthFlowPhase? phase,
    AuthCountry? country,
    String? fullNameInput,
    String? fullNameError,
    bool clearFullNameError = false,
    String? phoneInput,
    String? phoneError,
    bool clearPhoneError = false,
    String? serverError,
    bool clearServerError = false,
    int? shakeKey,
  }) {
    return LoginState(
      phase: phase ?? this.phase,
      country: country ?? this.country,
      fullNameInput: fullNameInput ?? this.fullNameInput,
      fullNameError:
          clearFullNameError ? null : (fullNameError ?? this.fullNameError),
      phoneInput: phoneInput ?? this.phoneInput,
      phoneError: clearPhoneError ? null : (phoneError ?? this.phoneError),
      serverError: clearServerError ? null : (serverError ?? this.serverError),
      shakeKey: shakeKey ?? this.shakeKey,
    );
  }
}

class LoginNotifier extends Notifier<LoginState> {
  bool _requestInFlight = false;

  static String? validateFullName(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) {
      return 'Please enter your full name.';
    }
    if (trimmed.length < 2) {
      return 'Full name must be at least 2 characters.';
    }
    final lower = trimmed.toLowerCase();
    if (lower == 'buildora customer' || lower == 'arjun verma') {
      return 'Please enter your actual full name.';
    }
    final hasLetter = RegExp(r'[A-Za-z\u0900-\u0D7F]').hasMatch(trimmed);
    if (!hasLetter) {
      return 'Full name cannot contain only numbers or special characters.';
    }
    return null;
  }

  @override
  LoginState build() => const LoginState();

  void updateFullName(String value) {
    state = state.copyWith(
      fullNameInput: value,
      clearFullNameError: true,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
  }

  void selectCountry(AuthCountry country) {
    state = state.copyWith(
      country: country,
      clearPhoneError: true,
      clearServerError: true,
    );
  }

  void updatePhone(String value) {
    var digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    final clipped = digits.length > state.country.maxLength
        ? digits.substring(0, state.country.maxLength)
        : digits;
    state = state.copyWith(
      phoneInput: clipped,
      phoneError: clipped.isEmpty ? null : state.country.validateMobile(clipped),
      clearPhoneError: clipped.isEmpty || state.country.validateMobile(clipped) == null,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
  }

  Future<bool> submit({String? redirectTo}) async {
    if (_requestInFlight || state.isLoading) return false;

    final nameValidation = validateFullName(state.fullNameInput);
    final phoneValidation = state.country.validateMobile(state.phoneInput);
    if (nameValidation != null || phoneValidation != null) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        fullNameError: nameValidation,
        clearFullNameError: nameValidation == null,
        phoneError: phoneValidation,
        clearPhoneError: phoneValidation == null,
        clearServerError: true,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    }

    final cleanName = state.fullNameInput.trim().replaceAll(RegExp(r'\s+'), ' ');
    _requestInFlight = true;
    state = state.copyWith(
      phase: AuthFlowPhase.loading,
      clearFullNameError: true,
      clearPhoneError: true,
      clearServerError: true,
    );

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .requestOtp(phone: state.phoneInput);
      ref.read(authDraftProvider.notifier).saveLoginDraft(
            country: state.country,
            phoneDigits: state.phoneInput,
            fullName: cleanName,
            redirectTo: redirectTo,
            devOtp: result.devOtp,
            cooldownSeconds: result.cooldownSeconds,
            expiresInSeconds: result.expiresInSeconds,
          );
      ref.read(otpVerificationProvider.notifier).prepareForOtp(
            cooldownSeconds: result.cooldownSeconds,
            statusMessage: result.message,
          );
      state = state.copyWith(phase: AuthFlowPhase.otpSent);
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        serverError: failure.message,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    } finally {
      _requestInFlight = false;
    }
  }

  void resetError() {
    state = state.copyWith(
      clearPhoneError: true,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
  }
}

final loginProvider =
    NotifierProvider<LoginNotifier, LoginState>(LoginNotifier.new);

// ---------------------------------------------------------------------------
// Registration Provider
// ---------------------------------------------------------------------------

class RegistrationState {
  final AuthFlowPhase phase;
  final AuthCountry country;
  final String fullName;
  final String phoneInput;
  final String email;
  final String? fullNameError;
  final String? phoneError;
  final String? emailError;
  final String? serverError;
  final int shakeKey;

  const RegistrationState({
    this.phase = AuthFlowPhase.unauthenticated,
    this.country = AuthCountry.india,
    this.fullName = '',
    this.phoneInput = '',
    this.email = '',
    this.fullNameError,
    this.phoneError,
    this.emailError,
    this.serverError,
    this.shakeKey = 0,
  });

  bool get isLoading => phase == AuthFlowPhase.loading;

  RegistrationState copyWith({
    AuthFlowPhase? phase,
    AuthCountry? country,
    String? fullName,
    String? phoneInput,
    String? email,
    String? fullNameError,
    bool clearFullNameError = false,
    String? phoneError,
    bool clearPhoneError = false,
    String? emailError,
    bool clearEmailError = false,
    String? serverError,
    bool clearServerError = false,
    int? shakeKey,
  }) {
    return RegistrationState(
      phase: phase ?? this.phase,
      country: country ?? this.country,
      fullName: fullName ?? this.fullName,
      phoneInput: phoneInput ?? this.phoneInput,
      email: email ?? this.email,
      fullNameError:
          clearFullNameError ? null : (fullNameError ?? this.fullNameError),
      phoneError: clearPhoneError ? null : (phoneError ?? this.phoneError),
      emailError: clearEmailError ? null : (emailError ?? this.emailError),
      serverError: clearServerError ? null : (serverError ?? this.serverError),
      shakeKey: shakeKey ?? this.shakeKey,
    );
  }
}

class RegistrationNotifier extends Notifier<RegistrationState> {
  bool _requestInFlight = false;

  @override
  RegistrationState build() {
    final draft = ref.read(authDraftProvider);
    return RegistrationState(
      country: draft.selectedCountry,
      fullName: draft.fullName,
      phoneInput: draft.phoneDigits,
      email: draft.email,
    );
  }

  void selectCountry(AuthCountry country) {
    state = state.copyWith(
      country: country,
      clearPhoneError: true,
      clearServerError: true,
    );
    ref
        .read(authDraftProvider.notifier)
        .updateRegistrationFields(country: country);
  }

  void updateFullName(String value) {
    state = state.copyWith(
      fullName: value,
      clearFullNameError: true,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
    ref
        .read(authDraftProvider.notifier)
        .updateRegistrationFields(fullName: value);
  }

  void updatePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > state.country.maxLength
        ? digits.substring(0, state.country.maxLength)
        : digits;
    state = state.copyWith(
      phoneInput: clipped,
      phoneError: clipped.isEmpty ? null : state.country.validateMobile(clipped),
      clearPhoneError: clipped.isEmpty || state.country.validateMobile(clipped) == null,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
    ref
        .read(authDraftProvider.notifier)
        .updateRegistrationFields(phoneDigits: clipped);
  }

  void updateEmail(String value) {
    state = state.copyWith(
      email: value,
      clearEmailError: true,
      clearServerError: true,
      phase: AuthFlowPhase.unauthenticated,
    );
    ref.read(authDraftProvider.notifier).updateRegistrationFields(email: value);
  }

  Future<bool> submit({String? redirectTo}) async {
    if (_requestInFlight || state.isLoading) return false;

    final trimmedName = state.fullName.trim();
    String? nameErr;
    if (trimmedName.isEmpty) {
      nameErr = 'Please enter your full name.';
    } else if (trimmedName.length < 2) {
      nameErr = 'Full name must be at least 2 characters.';
    }

    final phoneErr = state.country.validateMobile(state.phoneInput);

    final trimmedEmail = state.email.trim();
    String? mailErr;
    if (trimmedEmail.isNotEmpty &&
        !AppConstants.emailRegex.hasMatch(trimmedEmail)) {
      mailErr = 'Please enter a valid email address.';
    }

    if (nameErr != null || phoneErr != null || mailErr != null) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        fullNameError: nameErr,
        clearFullNameError: nameErr == null,
        phoneError: phoneErr,
        clearPhoneError: phoneErr == null,
        emailError: mailErr,
        clearEmailError: mailErr == null,
        clearServerError: true,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    }

    _requestInFlight = true;
    state = state.copyWith(
      phase: AuthFlowPhase.loading,
      clearFullNameError: true,
      clearPhoneError: true,
      clearEmailError: true,
      clearServerError: true,
    );

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .requestOtp(phone: state.phoneInput);
      ref.read(authDraftProvider.notifier).saveRegistrationDraft(
            country: state.country,
            phoneDigits: state.phoneInput,
            fullName: trimmedName,
            email: trimmedEmail,
            redirectTo: redirectTo,
            devOtp: result.devOtp,
            cooldownSeconds: result.cooldownSeconds,
            expiresInSeconds: result.expiresInSeconds,
          );
      ref.read(otpVerificationProvider.notifier).prepareForOtp(
            cooldownSeconds: result.cooldownSeconds,
            statusMessage: result.message,
          );
      state = state.copyWith(phase: AuthFlowPhase.otpSent);
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        serverError: failure.message,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    } finally {
      _requestInFlight = false;
    }
  }
}

final registrationProvider =
    NotifierProvider<RegistrationNotifier, RegistrationState>(
  RegistrationNotifier.new,
);

// ---------------------------------------------------------------------------
// OTP Verification Provider
// ---------------------------------------------------------------------------

class OtpVerificationState {
  final AuthFlowPhase phase;
  final String otpCode;
  final int resendSecondsRemaining;
  final String? errorMessage;
  final String? successMessage;
  final bool isResending;
  final int shakeKey;
  final NameMismatchInfo? nameMismatch;

  const OtpVerificationState({
    this.phase = AuthFlowPhase.otpSent,
    this.otpCode = '',
    this.resendSecondsRemaining = 30,
    this.errorMessage,
    this.successMessage,
    this.isResending = false,
    this.shakeKey = 0,
    this.nameMismatch,
  });

  bool get isVerifying => phase == AuthFlowPhase.verifyingOtp;
  bool get isVerified => phase == AuthFlowPhase.authenticated;
  bool get canResend =>
      resendSecondsRemaining <= 0 && !isResending && !isVerifying;

  OtpVerificationState copyWith({
    AuthFlowPhase? phase,
    String? otpCode,
    int? resendSecondsRemaining,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
    bool? isResending,
    int? shakeKey,
    NameMismatchInfo? nameMismatch,
    bool clearNameMismatch = false,
  }) {
    return OtpVerificationState(
      phase: phase ?? this.phase,
      otpCode: otpCode ?? this.otpCode,
      resendSecondsRemaining:
          resendSecondsRemaining ?? this.resendSecondsRemaining,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
      isResending: isResending ?? this.isResending,
      shakeKey: shakeKey ?? this.shakeKey,
      nameMismatch:
          clearNameMismatch ? null : (nameMismatch ?? this.nameMismatch),
    );
  }
}

class OtpVerificationNotifier extends Notifier<OtpVerificationState> {
  Timer? _countdownTimer;
  bool _verifyingLock = false;
  bool _resendingLock = false;

  @override
  OtpVerificationState build() {
    ref.onDispose(() {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    });
    return const OtpVerificationState();
  }

  void prepareForOtp({
    int cooldownSeconds = 30,
    String? statusMessage,
  }) {
    _startCountdown(cooldownSeconds);
    state = OtpVerificationState(
      phase: AuthFlowPhase.otpSent,
      otpCode: '',
      resendSecondsRemaining: cooldownSeconds < 0 ? 0 : cooldownSeconds,
      successMessage: statusMessage,
      shakeKey: 0,
    );
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    final safeSeconds = seconds < 0 ? 0 : seconds;
    if (safeSeconds == 0) {
      return;
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = state.resendSecondsRemaining - 1;
      if (next <= 0) {
        timer.cancel();
        state = state.copyWith(resendSecondsRemaining: 0);
      } else {
        state = state.copyWith(resendSecondsRemaining: next);
      }
    });
  }

  void updateOtp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final clipped = digits.length > 4 ? digits.substring(0, 4) : digits;
    state = state.copyWith(
      otpCode: clipped,
      clearError: true,
      phase: AuthFlowPhase.otpSent,
    );
  }

  void clearForNumberChange() {
    _countdownTimer?.cancel();
    _verifyingLock = false;
    _resendingLock = false;
    state = const OtpVerificationState(
      phase: AuthFlowPhase.unauthenticated,
      otpCode: '',
      resendSecondsRemaining: 0,
    );
  }

  Future<bool> verifyOtp() async {
    if (_verifyingLock || state.isVerifying) return false;
    final cleanOtp = state.otpCode.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(cleanOtp)) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        errorMessage:
            'Please enter the 4-digit OTP sent to your mobile number.',
        shakeKey: state.shakeKey + 1,
      );
      return false;
    }

    final draft = ref.read(authDraftProvider);
    final phoneError = draft.selectedCountry.validateMobile(draft.phoneDigits);
    if (phoneError != null) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        errorMessage: phoneError,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    }

    _verifyingLock = true;
    state = state.copyWith(
      phase: AuthFlowPhase.verifyingOtp,
      clearError: true,
    );

    try {
      final session = await ref.read(authRepositoryProvider).verifyOtp(
            phone: draft.phoneDigits,
            otp: cleanOtp,
            name: draft.fullName.trim().isNotEmpty
                ? draft.fullName.trim()
                : null,
            email: draft.isRegistrationFlow && draft.email.trim().isNotEmpty
                ? draft.email.trim()
                : null,
          );
      _countdownTimer?.cancel();
      state = state.copyWith(
        phase: AuthFlowPhase.authenticated,
        successMessage: 'Mobile number verified! Signing you in...',
        nameMismatch: session.nameMismatch,
        clearNameMismatch: session.nameMismatch == null,
        clearError: true,
      );
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        errorMessage: failure.message,
        shakeKey: state.shakeKey + 1,
      );
      return false;
    } finally {
      _verifyingLock = false;
    }
  }

  Future<bool> resendOtp() async {
    if (_resendingLock || !state.canResend) return false;
    final draft = ref.read(authDraftProvider);
    final phoneError = draft.selectedCountry.validateMobile(draft.phoneDigits);
    if (phoneError != null) {
      state = state.copyWith(
        phase: AuthFlowPhase.error,
        errorMessage: phoneError,
      );
      return false;
    }

    _resendingLock = true;
    state = state.copyWith(
      isResending: true,
      clearError: true,
      clearSuccess: true,
    );

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .requestOtp(phone: draft.phoneDigits);
      ref.read(authDraftProvider.notifier).updateDevOtp(
            devOtp: result.devOtp,
            cooldownSeconds: result.cooldownSeconds,
            expiresInSeconds: result.expiresInSeconds,
          );
      // Reset timer ONLY after successful resend response per spec.
      _startCountdown(result.cooldownSeconds);
      state = state.copyWith(
        isResending: false,
        otpCode: '',
        resendSecondsRemaining: result.cooldownSeconds,
        successMessage: result.message,
        clearError: true,
      );
      return true;
    } on AuthFailure catch (failure) {
      if (failure.retryAfterSeconds != null && failure.retryAfterSeconds! > 0) {
        _startCountdown(failure.retryAfterSeconds!);
        state = state.copyWith(
          isResending: false,
          resendSecondsRemaining: failure.retryAfterSeconds!,
          errorMessage: failure.message,
        );
      } else {
        state = state.copyWith(
          isResending: false,
          errorMessage: failure.message,
        );
      }
      return false;
    } finally {
      _resendingLock = false;
    }
  }

  Future<void> confirmProfileNameUpdate(String newName) async {
    final trimmed = newName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) return;
    try {
      final updated = await ref
          .read(authRemoteDataSourceProvider)
          .updateProfile(<String, dynamic>{'name': trimmed});
      if (updated != null && updated.name.trim().isNotEmpty) {
        ref
            .read(authFoundationProvider.notifier)
            .updateDisplayName(updated.name);
      }
    } catch (_) {
      // Keep existing authenticated session if profile update fails
    } finally {
      state = state.copyWith(clearNameMismatch: true);
    }
  }
}

final otpVerificationProvider =
    NotifierProvider<OtpVerificationNotifier, OtpVerificationState>(
  OtpVerificationNotifier.new,
);
