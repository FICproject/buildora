import 'dart:async';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/profile_remote_datasource.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/entities/profile_entities.dart';
import '../../domain/repositories/profile_repository.dart';

final profileRemoteDataSourceProvider =
    Provider<ProfileRemoteDataSource>((ref) {
  return ProfileRemoteDataSource(ref.watch(apiClientProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(profileRemoteDataSourceProvider));
});

final profileEnableSocketProvider = Provider<bool>((ref) => true);

class ProfileState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isSavingProfile;
  final bool isUploadingPhoto;
  final PartnerProfileSnapshot? snapshot;
  final Uint8List? photoBytes;
  final String? errorMessage;
  final String? actionErrorMessage;
  final String? actionSuccessMessage;
  final SocketConnectionState socketState;

  const ProfileState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isSavingProfile = false,
    this.isUploadingPhoto = false,
    this.snapshot,
    this.photoBytes,
    this.errorMessage,
    this.actionErrorMessage,
    this.actionSuccessMessage,
    this.socketState = SocketConnectionState.disconnected,
  });

  ProfileState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isSavingProfile,
    bool? isUploadingPhoto,
    PartnerProfileSnapshot? snapshot,
    Uint8List? photoBytes,
    bool clearPhotoBytes = false,
    String? errorMessage,
    bool clearError = false,
    String? actionErrorMessage,
    bool clearActionError = false,
    String? actionSuccessMessage,
    bool clearActionSuccess = false,
    SocketConnectionState? socketState,
  }) {
    return ProfileState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isSavingProfile: isSavingProfile ?? this.isSavingProfile,
      isUploadingPhoto: isUploadingPhoto ?? this.isUploadingPhoto,
      snapshot: snapshot ?? this.snapshot,
      photoBytes: clearPhotoBytes ? null : (photoBytes ?? this.photoBytes),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionErrorMessage: clearActionError
          ? null
          : (actionErrorMessage ?? this.actionErrorMessage),
      actionSuccessMessage: clearActionSuccess
          ? null
          : (actionSuccessMessage ?? this.actionSuccessMessage),
      socketState: socketState ?? this.socketState,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isSavingProfile,
        isUploadingPhoto,
        snapshot,
        photoBytes,
        errorMessage,
        actionErrorMessage,
        actionSuccessMessage,
        socketState,
      ];
}

class ProfileController extends Notifier<ProfileState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketAttached = false;
  int _generation = 0;

  static const _events = <String>[
    SocketConfig.eventDeliveryPartnerKycUpdated,
    SocketConfig.eventDeliveryPartnerAvailabilityUpdated,
  ];

  @override
  ProfileState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated && next.partnerId == null;
      final switched = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switched) {
        _generation += 1;
        _detachSocket();
        state = const ProfileState();
      }
    });

    ref.onDispose(_detachSocket);
    return const ProfileState();
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if ((auth.partnerId ?? '').isEmpty) return;
    await _fetch(showSpinner: state.snapshot == null);
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refresh({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if ((auth.partnerId ?? '').isEmpty) return;
    await _fetch(showSpinner: false, markRefreshing: !silent);
  }

  Future<bool> updatePersonalProfile({
    String? fullName,
    String? email,
    String? residentialAddress,
    String? district,
    String? city,
    String? stateName,
    String? pincode,
  }) async {
    if (state.isSavingProfile) return false;
    state = state.copyWith(
      isSavingProfile: true,
      clearActionError: true,
      clearActionSuccess: true,
    );
    try {
      final updated =
          await ref.read(profileRepositoryProvider).updatePersonalProfile(
                fullName: fullName,
                email: email,
                residentialAddress: residentialAddress,
                district: district,
                city: city,
                state: stateName,
                pincode: pincode,
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isSavingProfile: false,
        snapshot: updated,
        actionSuccessMessage: 'Personal profile details saved successfully.',
      );
      _syncAuthOutcome(updated);
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSavingProfile: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> uploadProfilePhoto({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (state.isUploadingPhoto) return false;
    if (bytes.isEmpty) {
      state = state.copyWith(
        actionErrorMessage: 'Selected photo file is empty.',
      );
      return false;
    }
    if (bytes.length > 5 * 1024 * 1024) {
      state = state.copyWith(
        actionErrorMessage: 'Profile photo must not exceed 5 MB.',
      );
      return false;
    }

    state = state.copyWith(
      isUploadingPhoto: true,
      clearActionError: true,
      clearActionSuccess: true,
    );
    try {
      final updated =
          await ref.read(profileRepositoryProvider).uploadProfilePhoto(
                fileName: fileName,
                bytes: bytes,
                mimeType: mimeType,
              );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isUploadingPhoto: false,
        snapshot: updated,
        photoBytes: bytes,
        actionSuccessMessage: 'Profile photo updated securely.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingPhoto: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<bool> removeProfilePhoto() async {
    if (state.isUploadingPhoto) return false;
    state = state.copyWith(
      isUploadingPhoto: true,
      clearActionError: true,
      clearActionSuccess: true,
    );
    try {
      final updated =
          await ref.read(profileRepositoryProvider).removeProfilePhoto();
      if (!ref.mounted) return true;
      state = state.copyWith(
        isUploadingPhoto: false,
        snapshot: updated,
        clearPhotoBytes: true,
        actionSuccessMessage: 'Profile photo removed from draft.',
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUploadingPhoto: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  void clearActionFeedback() {
    state = state.copyWith(
      clearActionError: true,
      clearActionSuccess: true,
    );
  }

  Future<void> _fetch({
    required bool showSpinner,
    bool markRefreshing = false,
  }) async {
    final gen = ++_generation;
    state = state.copyWith(
      isLoading: showSpinner,
      isRefreshing: markRefreshing,
      clearError: true,
    );
    try {
      final snap = await ref.read(profileRepositoryProvider).fetchProfile();
      if (!ref.mounted || gen != _generation) return;

      Uint8List? bytes = state.photoBytes;
      if (snap.partner.profilePhotoPath == null) {
        bytes = null;
      } else if (bytes == null) {
        bytes = await ref
            .read(profileRepositoryProvider)
            .fetchOwnProfilePhotoBytes();
        if (!ref.mounted || gen != _generation) return;
      }

      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        snapshot: snap,
        photoBytes: bytes,
        clearPhotoBytes: bytes == null,
        clearError: true,
      );
      _syncAuthOutcome(snap);
    } catch (e) {
      if (!ref.mounted || gen != _generation) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  void _syncAuthOutcome(PartnerProfileSnapshot snap) {
    final currentAuth = ref.read(authSessionProvider);
    if (currentAuth.accountStatus != snap.partner.status ||
        currentAuth.kycStatus != snap.partner.kycStatus) {
      ref.read(authSessionProvider.notifier).syncKycOutcome(
            accountStatus: snap.partner.status,
            kycStatus: snap.partner.kycStatus,
            statusReason: snap.partner.status == 'SUSPENDED'
                ? snap.partner.suspensionReason
                : snap.partner.rejectionReason,
          );
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(profileEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocket(socket);
    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocket(SocketService socket) {
    if (_socketAttached) return;
    _socketAttached = true;
    _attachedSocket = socket;

    _socketStateSub = socket.stateStream.listen((nextState) {
      if (!ref.mounted) return;
      state = state.copyWith(socketState: nextState);
    });

    for (final evt in _events) {
      socket.on(evt, _onRealtimeEvent);
    }
  }

  void _onRealtimeEvent(dynamic _) {
    if (!ref.mounted) return;
    unawaited(refresh(silent: true));
  }

  void _detachSocket() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketAttached && _attachedSocket != null) {
      for (final evt in _events) {
        _attachedSocket!.off(evt, _onRealtimeEvent);
      }
    }
    _attachedSocket = null;
    _socketAttached = false;
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(
  ProfileController.new,
);
