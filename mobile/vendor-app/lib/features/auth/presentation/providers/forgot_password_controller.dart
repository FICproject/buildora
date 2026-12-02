import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../domain/vendor_validators.dart';

enum ForgotPasswordStep {
  requestOtp,
  verifyAndReset,
  success,
}

class ForgotPasswordState extends Equatable {
  const ForgotPasswordState({
    this.step = ForgotPasswordStep.requestOtp,
    this.identifier = '',
    this.maskedRecipient = '',
    this.cooldownSeconds = 0,
    this.isLoading = false,
    this.devOtpHint,
    this.errorMessage,
    this.successMessage,
  });

  final ForgotPasswordStep step;
  final String identifier;
  final String maskedRecipient;
  final int cooldownSeconds;
  final bool isLoading;
  final String? devOtpHint;
  final String? errorMessage;
  final String? successMessage;

  ForgotPasswordState copyWith({
    ForgotPasswordStep? step,
    String? identifier,
    String? maskedRecipient,
    int? cooldownSeconds,
    bool? isLoading,
    String? devOtpHint,
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
  }) {
    return ForgotPasswordState(
      step: step ?? this.step,
      identifier: identifier ?? this.identifier,
      maskedRecipient: maskedRecipient ?? this.maskedRecipient,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      isLoading: isLoading ?? this.isLoading,
      devOtpHint: devOtpHint ?? this.devOtpHint,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage: successMessage ?? this.successMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        step,
        identifier,
        maskedRecipient,
        cooldownSeconds,
        isLoading,
        devOtpHint,
        errorMessage,
        successMessage,
      ];
}

class ForgotPasswordController extends Notifier<ForgotPasswordState> {
  Timer? _cooldownTimer;

  @override
  ForgotPasswordState build() {
    ref.onDispose(() => _cooldownTimer?.cancel());
    return const ForgotPasswordState();
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void goBackToRequestOtp() {
    state = state.copyWith(
      step: ForgotPasswordStep.requestOtp,
      clearError: true,
    );
  }

  Future<bool> sendRecoveryOtp(String rawIdentifier) async {
    final identCheck = VendorValidators.validateIdentifier(rawIdentifier);
    if (!identCheck.isValid) {
      state = state.copyWith(errorMessage: identCheck.error);
      return false;
    }

    final clean = identCheck.normalized ?? rawIdentifier.trim();
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ref
          .read(authRepositoryProvider)
          .forgotPasswordSendOtp(identifier: clean);
      _startCooldown(response.cooldownSeconds);
      state = state.copyWith(
        step: ForgotPasswordStep.verifyAndReset,
        identifier: clean,
        maskedRecipient: VendorValidators.maskIdentifier(clean),
        devOtpHint: response.devOtpHint,
        isLoading: false,
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
    }
  }

  Future<bool> resetPassword({
    required String otp,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final otpCheck = VendorValidators.validateOtp(otp);
    if (!otpCheck.isValid) {
      state = state.copyWith(errorMessage: otpCheck.error);
      return false;
    }
    final passCheck = VendorValidators.validatePassword(newPassword);
    if (!passCheck.isValid) {
      state = state.copyWith(errorMessage: passCheck.error);
      return false;
    }
    final confirmCheck = VendorValidators.validateConfirmPassword(
      newPassword,
      confirmPassword,
    );
    if (!confirmCheck.isValid) {
      state = state.copyWith(errorMessage: confirmCheck.error);
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message =
          await ref.read(authRepositoryProvider).forgotPasswordReset(
                identifier: state.identifier,
                otp: otpCheck.normalized ?? otp.trim(),
                newPassword: newPassword,
                confirmPassword: confirmPassword,
              );
      state = state.copyWith(
        step: ForgotPasswordStep.success,
        isLoading: false,
        successMessage: message,
      );
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.map(error).message,
      );
      return false;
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

final forgotPasswordControllerProvider =
    NotifierProvider.autoDispose<ForgotPasswordController, ForgotPasswordState>(
        ForgotPasswordController.new);
