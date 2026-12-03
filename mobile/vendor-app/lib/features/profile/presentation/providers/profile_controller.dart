import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../data/models/vendor_profile_models.dart';
import 'profile_providers.dart';

class ProfileState extends Equatable {
  const ProfileState({
    this.profile,
    this.settings,
    this.deliverySettings,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isSavingProfile = false,
    this.isUploadingLogo = false,
    this.logoUploadProgress = 0,
    this.isSavingSecurity = false,
    this.isSavingDelivery = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final VendorProfileDetails? profile;
  final VendorSettingsSnapshot? settings;
  final VendorDeliverySettings? deliverySettings;
  final bool isLoading;
  final bool isRefreshing;
  final bool isSavingProfile;
  final bool isUploadingLogo;
  final double logoUploadProgress;
  final bool isSavingSecurity;
  final bool isSavingDelivery;
  final String? errorMessage;
  final String? feedbackMessage;

  ProfileState copyWith({
    VendorProfileDetails? profile,
    VendorSettingsSnapshot? settings,
    VendorDeliverySettings? deliverySettings,
    bool? isLoading,
    bool? isRefreshing,
    bool? isSavingProfile,
    bool? isUploadingLogo,
    double? logoUploadProgress,
    bool? isSavingSecurity,
    bool? isSavingDelivery,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return ProfileState(
      profile: profile ?? this.profile,
      settings: settings ?? this.settings,
      deliverySettings: deliverySettings ?? this.deliverySettings,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isSavingProfile: isSavingProfile ?? this.isSavingProfile,
      isUploadingLogo: isUploadingLogo ?? this.isUploadingLogo,
      logoUploadProgress: logoUploadProgress ?? this.logoUploadProgress,
      isSavingSecurity: isSavingSecurity ?? this.isSavingSecurity,
      isSavingDelivery: isSavingDelivery ?? this.isSavingDelivery,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        profile,
        settings,
        deliverySettings,
        isLoading,
        isRefreshing,
        isSavingProfile,
        isUploadingLogo,
        logoUploadProgress,
        isSavingSecurity,
        isSavingDelivery,
        errorMessage,
        feedbackMessage,
      ];
}

class ProfileController extends Notifier<ProfileState> {
  @override
  ProfileState build() => const ProfileState();

  Future<void> loadAll({bool isRefresh = false}) async {
    state = state.copyWith(
      isLoading: !isRefresh && state.profile == null,
      isRefreshing: isRefresh || state.profile != null,
      clearError: true,
    );

    final repo = ref.read(profileRepositoryProvider);
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchProfile(),
        repo.fetchSettings().catchError((_) => const VendorSettingsSnapshot()),
        repo
            .fetchDeliverySettings()
            .catchError((_) => const VendorDeliverySettings()),
      ]);
      final profile = results[0] as VendorProfileDetails;
      final settings = results[1] as VendorSettingsSnapshot;
      final delivery = results[2] as VendorDeliverySettings;
      state = state.copyWith(
        profile: profile,
        settings: settings,
        deliverySettings: delivery,
        isLoading: false,
        isRefreshing: false,
      );
    } on AppException catch (err) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: err.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: 'Unable to load your business profile.',
      );
    }
  }

  Future<bool> saveProfile(VendorProfileUpdatePayload payload) async {
    if (state.isSavingProfile) return false;
    state = state.copyWith(
      isSavingProfile: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final updated =
          await ref.read(profileRepositoryProvider).updateProfile(payload);
      state = state.copyWith(
        profile: updated,
        isSavingProfile: false,
        feedbackMessage: 'Business profile saved and synced.',
      );
      await _syncAuthSessionSafely();
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isSavingProfile: false,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSavingProfile: false,
        errorMessage: 'Failed to update business profile.',
      );
      return false;
    }
  }

  Future<bool> pickAndUploadLogo() async {
    final picked = await ref.read(kycFilePickerProvider).pickLogoImage();
    if (picked == null) return false;
    return uploadLogoBytes(bytes: picked.bytes, fileName: picked.fileName);
  }

  Future<bool> uploadLogoBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    state = state.copyWith(
      isUploadingLogo: true,
      logoUploadProgress: 0.08,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final updated = await ref.read(profileRepositoryProvider).uploadLogo(
            bytes: bytes,
            fileName: fileName,
            onSendProgress: (sent, total) {
              if (total > 0) {
                state = state.copyWith(
                  logoUploadProgress: (sent / total).clamp(0.08, 0.99),
                );
              }
            },
          );
      state = state.copyWith(
        profile: updated,
        isUploadingLogo: false,
        logoUploadProgress: 1.0,
        feedbackMessage: 'Business logo updated.',
      );
      await _syncAuthSessionSafely();
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isUploadingLogo: false,
        logoUploadProgress: 0,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isUploadingLogo: false,
        logoUploadProgress: 0,
        errorMessage: 'Failed to upload business logo.',
      );
      return false;
    }
  }

  Future<bool> removeLogo() async {
    state = state.copyWith(
      isUploadingLogo: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final updated = await ref.read(profileRepositoryProvider).removeLogo();
      state = state.copyWith(
        profile: updated,
        isUploadingLogo: false,
        logoUploadProgress: 0,
        feedbackMessage: 'Business logo removed.',
      );
      await _syncAuthSessionSafely();
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isUploadingLogo: false,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isUploadingLogo: false,
        errorMessage: 'Failed to remove business logo.',
      );
      return false;
    }
  }

  Future<bool> updateSecuritySettings(
    VendorSecurityUpdatePayload payload,
  ) async {
    if (state.isSavingSecurity) return false;
    state = state.copyWith(
      isSavingSecurity: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final result = await ref
          .read(profileRepositoryProvider)
          .updateSecuritySettings(payload);
      final currentSettings = state.settings ?? const VendorSettingsSnapshot();
      state = state.copyWith(
        settings: VendorSettingsSnapshot(
          twoFactorEnabled: result.twoFactorEnabled,
          deliverySettings: currentSettings.deliverySettings,
        ),
        isSavingSecurity: false,
        feedbackMessage: result.message,
      );
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isSavingSecurity: false,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSavingSecurity: false,
        errorMessage: 'Failed to update security settings.',
      );
      return false;
    }
  }

  Future<bool> updateDeliverySettings({
    String? dispatchCutoff,
    int? preparationTimeMins,
  }) async {
    if (state.isSavingDelivery) return false;
    state = state.copyWith(
      isSavingDelivery: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final updated =
          await ref.read(profileRepositoryProvider).updateDeliverySettings(
                dispatchCutoff: dispatchCutoff,
                preparationTimeMins: preparationTimeMins,
              );
      final currentSettings = state.settings ?? const VendorSettingsSnapshot();
      state = state.copyWith(
        deliverySettings: updated,
        settings: VendorSettingsSnapshot(
          twoFactorEnabled: currentSettings.twoFactorEnabled,
          deliverySettings: updated,
        ),
        isSavingDelivery: false,
        feedbackMessage: 'Dispatch SLA settings saved.',
      );
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isSavingDelivery: false,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSavingDelivery: false,
        errorMessage: 'Failed to update dispatch settings.',
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearFeedback: true);
  }

  Future<void> _syncAuthSessionSafely() async {
    try {
      await ref.read(authSessionProvider.notifier).refreshVendorProfile();
    } catch (_) {
      // Non-blocking sync for tests or transient network hiccups.
    }
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(
  ProfileController.new,
);
