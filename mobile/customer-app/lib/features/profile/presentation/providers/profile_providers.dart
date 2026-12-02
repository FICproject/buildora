import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/auth/auth_state.dart';
import '../../../../providers/core_providers.dart';
import '../../data/profile_repository.dart';
import '../../data/profile_security_repository.dart';
import '../../domain/entities/customer_profile.dart';
import '../../domain/entities/profile_security_entities.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(apiClient: ref.watch(apiClientProvider));
});

final profileSecurityRepositoryProvider =
    Provider<ProfileSecurityRepository>((ref) {
  return ProfileSecurityRepository(apiClient: ref.watch(apiClientProvider));
});

class ProfileInputValidator {
  ProfileInputValidator._();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _gstinRegex =
      RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
  static final RegExp _indianPhoneRegex = RegExp(r'^[6-9]\d{9}$');

  static String? validateProfile({
    required String fullName,
    required String email,
    required String gstin,
    required String businessName,
  }) {
    final cleanName = fullName.trim();
    if (cleanName.length < 2) {
      return 'Full name is required (minimum 2 characters).';
    }
    if (cleanName.length > 80) {
      return 'Full name must not exceed 80 characters.';
    }
    final cleanEmail = email.trim();
    if (cleanEmail.isNotEmpty && !_emailRegex.hasMatch(cleanEmail)) {
      return 'Please enter a valid email address.';
    }
    final cleanGstin = gstin.trim().toUpperCase();
    if (cleanGstin.isNotEmpty) {
      if (!_gstinRegex.hasMatch(cleanGstin)) {
        return 'GSTIN must be a valid 15-character format (e.g. 29AABCB1234F1Z8).';
      }
      if (businessName.trim().length < 2) {
        return 'Business / Contractor Name is required when providing a GSTIN.';
      }
    }
    return null;
  }

  static String? validateIndianPhone(String phone, {String? currentPhone}) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    if (!_indianPhoneRegex.hasMatch(clean)) {
      return 'Please enter a valid 10-digit Indian mobile number starting with 6-9.';
    }
    if (currentPhone != null && clean == currentPhone.trim()) {
      return 'New mobile number must be different from your current number.';
    }
    return null;
  }
}

class CustomerProfileState {
  final bool isLoading;
  final bool isSaving;
  final bool isUploadingAvatar;
  final double avatarUploadProgress;
  final String? errorMessage;
  final CustomerProfileEntity? profile;

  const CustomerProfileState({
    this.isLoading = false,
    this.isSaving = false,
    this.isUploadingAvatar = false,
    this.avatarUploadProgress = 0,
    this.errorMessage,
    this.profile,
  });

  CustomerProfileState copyWith({
    bool? isLoading,
    bool? isSaving,
    bool? isUploadingAvatar,
    double? avatarUploadProgress,
    String? errorMessage,
    bool clearError = false,
    CustomerProfileEntity? profile,
  }) {
    return CustomerProfileState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isUploadingAvatar: isUploadingAvatar ?? this.isUploadingAvatar,
      avatarUploadProgress: avatarUploadProgress ?? this.avatarUploadProgress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      profile: profile ?? this.profile,
    );
  }
}

class CustomerProfileNotifier extends Notifier<CustomerProfileState> {
  bool _hasLoadedOnce = false;

  @override
  CustomerProfileState build() {
    ref.listen<AuthFoundationState>(authFoundationProvider, (prev, next) {
      if (!next.isAuthenticated) {
        state = const CustomerProfileState();
      } else if ((prev?.customerId != next.customerId ||
              prev?.isAuthenticated != next.isAuthenticated) &&
          _hasLoadedOnce) {
        Future.microtask(() => loadProfile(forceRefresh: true));
      }
    });
    return const CustomerProfileState();
  }

  Future<void> loadProfile({bool forceRefresh = false}) async {
    if (!ref.read(authFoundationProvider).isAuthenticated) return;
    if (state.isLoading && !forceRefresh) return;
    _hasLoadedOnce = true;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prof = await ref.read(profileRepositoryProvider).fetchProfile();
      state = state.copyWith(isLoading: false, profile: prof, clearError: true);
      ref.read(authFoundationProvider.notifier).updateDisplayName(prof.name);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<bool> saveProfile({
    required String name,
    required String email,
    required String gstin,
    required String businessName,
  }) async {
    if (state.isSaving) return false;
    final validationError = ProfileInputValidator.validateProfile(
      fullName: name,
      email: email,
      gstin: gstin,
      businessName: businessName,
    );
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final updated = await ref.read(profileRepositoryProvider).updateProfile(
            name: name.trim(),
            email: email.trim(),
            gstin: gstin.trim().toUpperCase(),
            businessName: businessName.trim(),
          );
      state =
          state.copyWith(isSaving: false, profile: updated, clearError: true);
      ref.read(authFoundationProvider.notifier).updateDisplayName(updated.name);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> uploadProfilePhoto({
    required String fileName,
    required int fileSizeBytes,
    Uint8List? bytes,
    String? filePath,
  }) async {
    if (state.isUploadingAvatar) return false;
    final validationErr = ProfileSecurityRepository.validateAvatarFile(
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
    );
    if (validationErr != null) {
      state = state.copyWith(errorMessage: validationErr);
      return false;
    }

    state = state.copyWith(
      isUploadingAvatar: true,
      avatarUploadProgress: 0,
      clearError: true,
    );
    try {
      final updated =
          await ref.read(profileSecurityRepositoryProvider).uploadAvatar(
                fileName: fileName,
                bytes: bytes,
                filePath: filePath,
                onProgress: (p) {
                  state = state.copyWith(avatarUploadProgress: p);
                },
              );
      state = state.copyWith(
        isUploadingAvatar: false,
        avatarUploadProgress: 1,
        profile: updated,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isUploadingAvatar: false,
        avatarUploadProgress: 0,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> removeProfilePhoto() async {
    if (state.isUploadingAvatar) return false;
    state = state.copyWith(isUploadingAvatar: true, clearError: true);
    try {
      final updated =
          await ref.read(profileSecurityRepositoryProvider).removeAvatar();
      state = state.copyWith(
        isUploadingAvatar: false,
        profile: updated,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isUploadingAvatar: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  void applyUpdatedPhone(String newPhone) {
    final current = state.profile;
    if (current != null) {
      state = state.copyWith(
        profile: current.copyWith(phone: newPhone, isPhoneVerified: true),
      );
    }
  }
}

final customerProfileProvider =
    NotifierProvider<CustomerProfileNotifier, CustomerProfileState>(
  CustomerProfileNotifier.new,
);

// ---------------------------------------------------------------------------
// Verified Dual-OTP Phone Change Notifier & Audit History
// ---------------------------------------------------------------------------

class PhoneChangeState {
  final PhoneChangeStep step;
  final String? sessionId;
  final String maskedOldPhone;
  final String maskedNewPhone;
  final String newPhone;
  final int cooldownSeconds;
  final String? devOtpHint;
  final bool isBusy;
  final String? errorMessage;
  final List<PhoneChangeAuditEntry> auditLogs;
  final bool isLoadingLogs;

  const PhoneChangeState({
    this.step = PhoneChangeStep.enterNew,
    this.sessionId,
    this.maskedOldPhone = '',
    this.maskedNewPhone = '',
    this.newPhone = '',
    this.cooldownSeconds = 0,
    this.devOtpHint,
    this.isBusy = false,
    this.errorMessage,
    this.auditLogs = const [],
    this.isLoadingLogs = false,
  });

  PhoneChangeState copyWith({
    PhoneChangeStep? step,
    String? sessionId,
    bool clearSessionId = false,
    String? maskedOldPhone,
    String? maskedNewPhone,
    String? newPhone,
    int? cooldownSeconds,
    String? devOtpHint,
    bool clearDevHint = false,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    List<PhoneChangeAuditEntry>? auditLogs,
    bool? isLoadingLogs,
  }) {
    return PhoneChangeState(
      step: step ?? this.step,
      sessionId: clearSessionId ? null : (sessionId ?? this.sessionId),
      maskedOldPhone: maskedOldPhone ?? this.maskedOldPhone,
      maskedNewPhone: maskedNewPhone ?? this.maskedNewPhone,
      newPhone: newPhone ?? this.newPhone,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      devOtpHint: clearDevHint ? null : (devOtpHint ?? this.devOtpHint),
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      auditLogs: auditLogs ?? this.auditLogs,
      isLoadingLogs: isLoadingLogs ?? this.isLoadingLogs,
    );
  }
}

class PhoneChangeNotifier extends Notifier<PhoneChangeState> {
  Timer? _cooldownTimer;

  @override
  PhoneChangeState build() {
    ref.onDispose(() {
      _cooldownTimer?.cancel();
    });
    ref.listen<AuthFoundationState>(authFoundationProvider, (_, next) {
      if (!next.isAuthenticated) {
        _cooldownTimer?.cancel();
        state = const PhoneChangeState();
      }
    });
    return const PhoneChangeState();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    state = state.copyWith(cooldownSeconds: seconds);
    if (seconds <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.cooldownSeconds <= 1) {
        timer.cancel();
        state = state.copyWith(cooldownSeconds: 0);
      } else {
        state = state.copyWith(cooldownSeconds: state.cooldownSeconds - 1);
      }
    });
  }

  Future<void> resetSession() async {
    final activeId = state.sessionId;
    _cooldownTimer?.cancel();
    if (activeId != null && state.step != PhoneChangeStep.completed) {
      unawaited(
        ref.read(profileSecurityRepositoryProvider).cancelPhoneChange(activeId),
      );
    }
    state = PhoneChangeState(auditLogs: state.auditLogs);
  }

  Future<void> loadAuditLogs() async {
    if (!ref.read(authFoundationProvider).isAuthenticated) return;
    state = state.copyWith(isLoadingLogs: true);
    final logs =
        await ref.read(profileSecurityRepositoryProvider).fetchAuditLogs();
    state = state.copyWith(auditLogs: logs, isLoadingLogs: false);
  }

  Future<bool> initiate({
    required String newPhone,
    String? currentPhone,
  }) async {
    if (state.isBusy) return false;
    final cleanNew = newPhone.replaceAll(RegExp(r'\D'), '');
    final err = ProfileInputValidator.validateIndianPhone(
      cleanNew,
      currentPhone: currentPhone,
    );
    if (err != null) {
      state = state.copyWith(errorMessage: err);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final res =
          await ref.read(profileSecurityRepositoryProvider).initiatePhoneChange(
                newPhone: cleanNew,
                currentPhone: currentPhone,
              );
      if (res.success && res.sessionId != null) {
        state = state.copyWith(
          isBusy: false,
          step: PhoneChangeStep.verifyOld,
          sessionId: res.sessionId,
          maskedOldPhone: res.maskedOldPhone ?? '',
          maskedNewPhone: res.maskedNewPhone ?? '',
          newPhone: cleanNew,
          devOtpHint: res.devOtpHint,
          clearError: true,
        );
        _startCooldown(res.cooldownSeconds);
        return true;
      }
      state = state.copyWith(isBusy: false, errorMessage: res.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> verifyOldOtp(String otp) async {
    final sid = state.sessionId;
    if (sid == null || state.isBusy) return false;
    final cleanOtp = otp.trim();
    if (cleanOtp.length < 4) {
      state = state.copyWith(
        errorMessage: 'Please enter the OTP sent to your registered number.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final res =
          await ref.read(profileSecurityRepositoryProvider).verifyOldPhone(
                sessionId: sid,
                otp: cleanOtp,
              );
      if (res.success) {
        state = state.copyWith(
          isBusy: false,
          step: PhoneChangeStep.verifyNew,
          devOtpHint: res.devOtpHint,
          clearError: true,
        );
        _startCooldown(res.cooldownSeconds);
        return true;
      }
      state = state.copyWith(isBusy: false, errorMessage: res.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> verifyNewOtp(String otp) async {
    final sid = state.sessionId;
    if (sid == null || state.isBusy) return false;
    final cleanOtp = otp.trim();
    if (cleanOtp.length < 4) {
      state = state.copyWith(
        errorMessage: 'Please enter the OTP sent to your new mobile number.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final res =
          await ref.read(profileSecurityRepositoryProvider).verifyNewPhone(
                sessionId: sid,
                otp: cleanOtp,
              );
      if (res.success && res.readyForConfirmation) {
        _cooldownTimer?.cancel();
        state = state.copyWith(
          isBusy: false,
          step: PhoneChangeStep.confirm,
          cooldownSeconds: 0,
          clearError: true,
        );
        return true;
      }
      state = state.copyWith(isBusy: false, errorMessage: res.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> resendOtp(String target) async {
    final sid = state.sessionId;
    if (sid == null || state.cooldownSeconds > 0 || state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final res = await ref.read(profileSecurityRepositoryProvider).resendOtp(
            sessionId: sid,
            target: target,
          );
      if (res.success) {
        state = state.copyWith(
          isBusy: false,
          devOtpHint: res.devOtpHint ?? state.devOtpHint,
          clearError: true,
        );
        _startCooldown(res.cooldownSeconds);
        return true;
      }
      state = state.copyWith(isBusy: false, errorMessage: res.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> confirmChange() async {
    final sid = state.sessionId;
    if (sid == null || state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final res = await ref
          .read(profileSecurityRepositoryProvider)
          .confirmPhoneChange(sid);
      if (res.success && res.newPhone != null) {
        ref
            .read(customerProfileProvider.notifier)
            .applyUpdatedPhone(res.newPhone!);
        unawaited(
          ref
              .read(customerProfileProvider.notifier)
              .loadProfile(forceRefresh: true),
        );
        unawaited(loadAuditLogs());
        state = state.copyWith(
          isBusy: false,
          step: PhoneChangeStep.completed,
          newPhone: res.newPhone,
          clearError: true,
        );
        return true;
      }
      state = state.copyWith(isBusy: false, errorMessage: res.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }
}

final phoneChangeProvider =
    NotifierProvider<PhoneChangeNotifier, PhoneChangeState>(
  PhoneChangeNotifier.new,
);
