import 'package:equatable/equatable.dart';
import 'customer_profile.dart';

/// Step of the verified Dual-OTP registered mobile number change workflow.
enum PhoneChangeStep {
  enterNew,
  verifyOld,
  verifyNew,
  confirm,
  completed,
}

class PhoneChangeInitiateResult extends Equatable {
  final bool success;
  final String message;
  final String? sessionId;
  final String? maskedOldPhone;
  final String? maskedNewPhone;
  final int cooldownSeconds;
  final String? devOtpHint;

  const PhoneChangeInitiateResult({
    required this.success,
    required this.message,
    this.sessionId,
    this.maskedOldPhone,
    this.maskedNewPhone,
    this.cooldownSeconds = 30,
    this.devOtpHint,
  });

  @override
  List<Object?> get props => [
        success,
        message,
        sessionId,
        maskedOldPhone,
        maskedNewPhone,
        cooldownSeconds,
        devOtpHint,
      ];
}

class PhoneChangeStepResult extends Equatable {
  final bool success;
  final String message;
  final int cooldownSeconds;
  final bool readyForConfirmation;
  final String? devOtpHint;
  final String? newPhone;
  final CustomerProfileEntity? updatedProfile;

  const PhoneChangeStepResult({
    required this.success,
    required this.message,
    this.cooldownSeconds = 30,
    this.readyForConfirmation = false,
    this.devOtpHint,
    this.newPhone,
    this.updatedProfile,
  });

  @override
  List<Object?> get props => [
        success,
        message,
        cooldownSeconds,
        readyForConfirmation,
        devOtpHint,
        newPhone,
        updatedProfile,
      ];
}

class PhoneChangeAuditEntry extends Equatable {
  final String id;
  final String action;
  final String oldPhoneMasked;
  final String newPhoneMasked;
  final String timestamp;
  final String status;

  const PhoneChangeAuditEntry({
    required this.id,
    required this.action,
    required this.oldPhoneMasked,
    required this.newPhoneMasked,
    required this.timestamp,
    required this.status,
  });

  @override
  List<Object?> get props => [
        id,
        action,
        oldPhoneMasked,
        newPhoneMasked,
        timestamp,
        status,
      ];
}
