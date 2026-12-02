import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../data/models/auth_models.dart';
import '../../domain/vendor_validators.dart';

enum LoginMethod { password, otp }

class LoginFormState extends Equatable {
  const LoginFormState({
    this.method = LoginMethod.password,
    this.rememberMe = true,
    this.isSubmitting = false,
    this.isSendingOtp = false,
    this.otpSent = false,
    this.cooldownSeconds = 0,
    this.maskedRecipient,
    this.devOtpHint,
    this.errorMessage,
    this.errorCode,
    this.noticeMessage,
    this.identifierError,
    this.passwordError,
    this.otpError,
  });

  final LoginMethod method;
  final bool rememberMe;
  final bool isSubmitting;
  final bool isSendingOtp;
  final bool otpSent;
  final int cooldownSeconds;
  final String? maskedRecipient;
  final String? devOtpHint;
  final String? errorMessage;
  final String? errorCode;
  final String? noticeMessage;
  final String? identifierError;
  final String? passwordError;
  final String? otpError;

  bool get isAccountLocked => errorCode == 'ACCOUNT_LOCKED';

  LoginFormState copyWith({
    LoginMethod? method,
    bool? rememberMe,
    bool? isSubmitting,
    bool? isSendingOtp,
    bool? otpSent,
    int? cooldownSeconds,
    String? maskedRecipient,
    String? devOtpHint,
    String? errorMessage,
    String? errorCode,
    String? noticeMessage,
    String? identifierError,
    String? passwordError,
    String? otpError,
    bool clearErrors = false,
    bool clearOtpSession = false,
  }) {
    return LoginFormState(
      method: method ?? this.method,
      rememberMe: rememberMe ?? this.rememberMe,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isSendingOtp: isSendingOtp ?? this.isSendingOtp,
      otpSent: clearOtpSession ? false : (otpSent ?? this.otpSent),
      cooldownSeconds:
          clearOtpSession ? 0 : (cooldownSeconds ?? this.cooldownSeconds),
      maskedRecipient:
          clearOtpSession ? null : (maskedRecipient ?? this.maskedRecipient),
      devOtpHint: clearOtpSession ? null : (devOtpHint ?? this.devOtpHint),
      errorMessage: errorMessage ?? (clearErrors ? null : this.errorMessage),
      errorCode: errorCode ?? (clearErrors ? null : this.errorCode),
      noticeMessage: noticeMessage ?? (clearErrors ? null : this.noticeMessage),
      identifierError:
          identifierError ?? (clearErrors ? null : this.identifierError),
      passwordError: passwordError ?? (clearErrors ? null : this.passwordError),
      otpError: otpError ?? (clearErrors ? null : this.otpError),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        method,
        rememberMe,
        isSubmitting,
        isSendingOtp,
        otpSent,
        cooldownSeconds,
        maskedRecipient,
        devOtpHint,
        errorMessage,
        errorCode,
        noticeMessage,
        identifierError,
        passwordError,
        otpError,
      ];
}

class LoginController extends Notifier<LoginFormState> {
  Timer? _cooldownTimer;

  @override
  LoginFormState build() {
    ref.onDispose(() => _cooldownTimer?.cancel());
    return const LoginFormState();
  }

  void setMethod(LoginMethod method) {
    state = state.copyWith(method: method, clearErrors: true);
  }

  void setRememberMe(bool value) {
    state = state.copyWith(rememberMe: value);
  }

  void clearErrorBanner() {
    state = state.copyWith(clearErrors: true);
  }

  void onIdentifierChanged() {
    if (state.identifierError != null ||
        state.errorMessage != null ||
        state.otpSent) {
      state = state.copyWith(
        clearErrors: true,
        clearOtpSession: state.otpSent,
      );
    }
  }

  void onPasswordChanged() {
    if (state.passwordError != null || state.errorMessage != null) {
      state = state.copyWith(
        clearErrors: true,
        identifierError: state.identifierError,
      );
    }
  }

  void onOtpChanged() {
    if (state.otpError != null || state.errorMessage != null) {
      state = state.copyWith(
        clearErrors: true,
        identifierError: state.identifierError,
      );
    }
  }

  Future<VendorSessionSummary?> submitPasswordLogin({
    required String identifier,
    required String password,
  }) async {
    final identCheck = VendorValidators.validateIdentifier(identifier);
    final passwordMissing =
        password.isEmpty ? 'Please enter your account password.' : null;

    if (!identCheck.isValid || passwordMissing != null) {
      state = state.copyWith(
        clearErrors: true,
        identifierError: identCheck.error,
        passwordError: passwordMissing,
      );
      return null;
    }

    state = state.copyWith(isSubmitting: true, clearErrors: true);
    try {
      final result = await ref.read(authRepositoryProvider).loginWithPassword(
            identifier: identCheck.normalized ?? identifier.trim(),
            password: password,
            rememberMe: state.rememberMe,
          );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(result.vendor);
      state = state.copyWith(isSubmitting: false);
      return result.vendor;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
        errorCode: error.errorCode,
      );
      return null;
    } catch (error) {
      final mapped = ErrorMapper.map(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: mapped.message,
        errorCode: mapped.errorCode,
      );
      return null;
    }
  }

  Future<bool> sendLoginOtp(String identifier) async {
    final identCheck = VendorValidators.validateIdentifier(identifier);
    if (!identCheck.isValid) {
      state = state.copyWith(
        clearErrors: true,
        identifierError: identCheck.error,
      );
      return false;
    }

    final cleanIdentifier = identCheck.normalized ?? identifier.trim();
    state = state.copyWith(isSendingOtp: true, clearErrors: true);
    try {
      final response = await ref.read(authRepositoryProvider).sendOtp(
            identifier: cleanIdentifier,
            type: VendorOtpType.login,
          );
      _startCooldown(response.cooldownSeconds);
      final masked = VendorValidators.maskIdentifier(cleanIdentifier);
      state = state.copyWith(
        isSendingOtp: false,
        otpSent: true,
        maskedRecipient: masked,
        devOtpHint: response.devOtpHint,
        noticeMessage: response.devOtpHint != null
            ? 'Verification code sent to $masked (Demo OTP: ${response.devOtpHint})'
            : 'Verification code sent to $masked.',
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(
        isSendingOtp: false,
        errorMessage: error.message,
        errorCode: error.errorCode,
      );
      return false;
    } catch (error) {
      final mapped = ErrorMapper.map(error);
      state = state.copyWith(
        isSendingOtp: false,
        errorMessage: mapped.message,
        errorCode: mapped.errorCode,
      );
      return false;
    }
  }

  Future<VendorSessionSummary?> submitOtpLogin({
    required String identifier,
    required String otp,
  }) async {
    final identCheck = VendorValidators.validateIdentifier(identifier);
    final otpCheck = VendorValidators.validateOtp(otp);
    if (!identCheck.isValid || !otpCheck.isValid) {
      state = state.copyWith(
        clearErrors: true,
        identifierError: identCheck.error,
        otpError: otpCheck.error,
      );
      return null;
    }

    state = state.copyWith(isSubmitting: true, clearErrors: true);
    try {
      final result = await ref.read(authRepositoryProvider).loginWithOtp(
            identifier: identCheck.normalized ?? identifier.trim(),
            otp: otpCheck.normalized ?? otp.trim(),
          );
      await ref
          .read(authSessionProvider.notifier)
          .setAuthenticatedVendor(result.vendor);
      state = state.copyWith(isSubmitting: false);
      return result.vendor;
    } on AppException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
        errorCode: error.errorCode,
      );
      return null;
    } catch (error) {
      final mapped = ErrorMapper.map(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: mapped.message,
        errorCode: mapped.errorCode,
      );
      return null;
    }
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    if (seconds <= 0) {
      state = state.copyWith(cooldownSeconds: 0);
      return;
    }
    state = state.copyWith(cooldownSeconds: seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      final next = state.cooldownSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        state = state.copyWith(cooldownSeconds: 0);
      } else {
        state = state.copyWith(cooldownSeconds: next);
      }
    });
  }
}

final loginControllerProvider =
    NotifierProvider.autoDispose<LoginController, LoginFormState>(
  LoginController.new,
);
