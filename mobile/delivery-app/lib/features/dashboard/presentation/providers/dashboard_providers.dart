import 'dart:async';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/dashboard_remote_datasource.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import '../../data/services/device_readiness_service.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';

final deviceReadinessServiceProvider = Provider<DeviceReadinessService>((ref) {
  return DeviceReadinessService(ref.watch(networkInfoProvider));
});

final dashboardRemoteDataSourceProvider =
    Provider<DashboardRemoteDataSource>((ref) {
  return DashboardRemoteDataSource(ref.watch(apiClientProvider));
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepositoryImpl(ref.watch(dashboardRemoteDataSourceProvider));
});

/// Allows widget tests without a live Socket.IO server to disable auto-connect
/// or provide a mocked [SocketService].
final dashboardEnableSocketProvider = Provider<bool>((ref) => true);

class DashboardState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isTogglingAvailability;
  final PartnerDashboardSnapshot? snapshot;
  final DeviceReadinessSnapshot readiness;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? availabilityError;
  final String? availabilitySuccessMessage;

  const DashboardState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isTogglingAvailability = false,
    this.snapshot,
    this.readiness = const DeviceReadinessSnapshot(),
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.availabilityError,
    this.availabilitySuccessMessage,
  });

  DashboardState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isTogglingAvailability,
    PartnerDashboardSnapshot? snapshot,
    DeviceReadinessSnapshot? readiness,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? availabilityError,
    String? availabilitySuccessMessage,
    bool clearAvailabilityMessages = false,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isTogglingAvailability:
          isTogglingAvailability ?? this.isTogglingAvailability,
      snapshot: snapshot ?? this.snapshot,
      readiness: readiness ?? this.readiness,
      socketState: socketState ?? this.socketState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      availabilityError: clearAvailabilityMessages
          ? null
          : (availabilityError ?? this.availabilityError),
      availabilitySuccessMessage: clearAvailabilityMessages
          ? null
          : (availabilitySuccessMessage ?? this.availabilitySuccessMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isTogglingAvailability,
        snapshot,
        readiness,
        socketState,
        errorMessage,
        availabilityError,
        availabilitySuccessMessage,
      ];
}

class DashboardController extends Notifier<DashboardState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;

  @override
  DashboardState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        _detachSocketListeners();
        ref.read(socketServiceProvider).disconnect();
        state = const DashboardState();
      }
    });

    ref.listen<AsyncValue<bool>>(connectivityStreamProvider, (_, next) {
      next.whenData((connected) {
        state = state.copyWith(
          readiness: DeviceReadinessSnapshot(
            networkConnected: connected,
            locationServiceEnabled: state.readiness.locationServiceEnabled,
            locationPermissionGranted:
                state.readiness.locationPermissionGranted,
            locationPermissionPermanentlyDenied:
                state.readiness.locationPermissionPermanentlyDenied,
            notificationPermissionGranted:
                state.readiness.notificationPermissionGranted,
          ),
        );
      });
    });

    ref.onDispose(_detachSocketListeners);
    return const DashboardState();
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) {
      return;
    }

    state = state.copyWith(
      isLoading: state.snapshot == null,
      clearError: true,
      clearAvailabilityMessages: true,
    );

    await Future.wait([
      refreshReadiness(),
      _loadDashboardData(isInitial: true),
    ]);
    if (!ref.mounted) return;

    await _ensureSocketConnected();
  }

  Future<void> refreshDashboard({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isRefreshing) return;

    state = state.copyWith(
      isRefreshing: true,
      clearError: !silent,
    );

    await Future.wait([
      refreshReadiness(),
      _loadDashboardData(isInitial: false),
    ]);
    if (!ref.mounted) return;

    state = state.copyWith(isRefreshing: false);
  }

  Future<DeviceReadinessSnapshot> refreshReadiness() async {
    final next =
        await ref.read(deviceReadinessServiceProvider).checkReadiness();
    if (!ref.mounted) return next;
    state = state.copyWith(readiness: next);
    return next;
  }

  Future<DeviceReadinessSnapshot> requestLocationPermission() async {
    final next = await ref
        .read(deviceReadinessServiceProvider)
        .requestLocationPermission();
    if (!ref.mounted) return next;
    state = state.copyWith(
      readiness: next,
      clearAvailabilityMessages: true,
    );
    return next;
  }

  Future<bool> openLocationSettings() =>
      ref.read(deviceReadinessServiceProvider).openLocationSettings();

  Future<bool> openAppSettings() =>
      ref.read(deviceReadinessServiceProvider).openDeviceAppSettings();

  Future<void> _loadDashboardData({required bool isInitial}) async {
    try {
      final snap = await ref.read(dashboardRepositoryProvider).fetchDashboard();
      if (!ref.mounted) return;
      final auth = ref.read(authSessionProvider);

      // Ownership safety guard: never adopt a snapshot belonging to another partner.
      if (auth.partnerId != null &&
          snap.partner.id.isNotEmpty &&
          snap.partner.id != auth.partnerId) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Session mismatch detected. Please sign in again.',
        );
        return;
      }

      state = state.copyWith(
        isLoading: false,
        snapshot: snap,
        clearError: true,
      );
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
      await ref.read(authSessionProvider.notifier).restoreSession();
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<bool> toggleAvailability(bool wantOnline) async {
    if (state.isTogglingAvailability) return false;

    final auth = ref.read(authSessionProvider);
    final currentSnap = state.snapshot;
    if (!auth.isAuthenticated ||
        currentSnap == null ||
        !currentSnap.partner.isOperationalApproved) {
      state = state.copyWith(
        availabilityError:
            'Your account must be approved and active before changing availability.',
      );
      return false;
    }

    // Lock concurrent toggle attempts before async readiness/permission checks.
    state = state.copyWith(
      isTogglingAvailability: true,
      clearAvailabilityMessages: true,
    );

    bool failPrecondition(String message) {
      if (ref.mounted) {
        state = state.copyWith(
          isTogglingAvailability: false,
          availabilityError: message,
        );
      }
      return false;
    }

    if (wantOnline) {
      final readiness = await refreshReadiness();
      if (!ref.mounted) return false;
      if (!readiness.networkConnected) {
        return failPrecondition(
          'Internet connection is unavailable. Reconnect before going Online.',
        );
      }
      if (!readiness.locationPermissionGranted) {
        if (readiness.locationPermissionPermanentlyDenied) {
          return failPrecondition(
            'Location permission is permanently denied. Open app settings to allow location access.',
          );
        }
        final updatedReadiness = await requestLocationPermission();
        if (!ref.mounted) return false;
        if (!updatedReadiness.locationPermissionGranted) {
          return failPrecondition(
            updatedReadiness.locationPermissionPermanentlyDenied
                ? 'Location permission is permanently denied. Open app settings to allow location access.'
                : 'Location permission is required before going Online.',
          );
        }
      }
      if (!readiness.locationServiceEnabled) {
        return failPrecondition(
          'Device location services (GPS) are disabled. Enable GPS to go Online.',
        );
      }
    }

    try {
      final updated =
          await ref.read(dashboardRepositoryProvider).updateAvailability(
                online: wantOnline,
                locationReady: wantOnline,
              );
      if (!ref.mounted) return false;
      state = state.copyWith(
        isTogglingAvailability: false,
        snapshot: updated,
        availabilitySuccessMessage: wantOnline
            ? 'You are now Online and eligible for dispatch.'
            : 'You are now Offline.',
      );
      return true;
    } on ConflictException catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isTogglingAvailability: false,
        availabilityError: e.message,
      );
      await refreshDashboard(silent: true);
      return false;
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isTogglingAvailability: false,
        availabilityError: e.message,
      );
      await ref.read(authSessionProvider.notifier).restoreSession();
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isTogglingAvailability: false,
        availabilityError: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<Uint8List> loadProfilePhotoBytes(String photoPath) {
    return ref
        .read(dashboardRepositoryProvider)
        .fetchProfilePhotoBytes(photoPath);
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(dashboardEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocketListeners(socket);

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocketListeners(SocketService socket) {
    if (_socketHandlersAttached) return;
    _socketHandlersAttached = true;
    _attachedSocket = socket;

    _socketStateSub = socket.stateStream.listen((nextState) {
      if (!ref.mounted) return;
      final prevDisconnected = _wasDisconnected;
      _wasDisconnected = nextState == SocketConnectionState.disconnected ||
          nextState == SocketConnectionState.error ||
          nextState == SocketConnectionState.reconnecting;

      state = state.copyWith(socketState: nextState);
      if (prevDisconnected && nextState == SocketConnectionState.connected) {
        unawaited(refreshDashboard(silent: true));
      }
    });

    socket.on('delivery_partner.availability.updated', _onAvailabilityEvent);
    socket.on('delivery_partner.kyc.updated', _onKycEvent);
    socket.on('notification.created', _onNotificationEvent);
  }

  void _onAvailabilityEvent(dynamic data) {
    if (data is! Map) return;
    final map = Map<String, dynamic>.from(data);
    final auth = ref.read(authSessionProvider);
    final eventPartnerId = map['partnerId']?.toString();
    if (eventPartnerId != null &&
        auth.partnerId != null &&
        eventPartnerId != auth.partnerId) {
      return;
    }

    final current = state.snapshot;
    if (current == null) return;

    final status = PartnerAvailabilityStatus.fromWire(
        map['availabilityStatus']?.toString());
    final isOnline = map['isOnline'] == true;
    final activeCount = (map['activeCount'] as num?)?.toInt() ??
        current.deliverySummary.activeCount;
    final updatedAt =
        map['updatedAt']?.toString() ?? current.availability.updatedAt;

    state = state.copyWith(
      snapshot: current.copyWith(
        availability: current.availability.copyWith(
          status: status,
          isOnline: isOnline,
          canGoOffline: isOnline ? activeCount == 0 : false,
          updatedAt: updatedAt,
          clearBlockedReason: activeCount == 0,
        ),
      ),
    );
  }

  void _onKycEvent(dynamic data) {
    unawaited(ref.read(authSessionProvider.notifier).restoreSession());
  }

  void _onNotificationEvent(dynamic data) {
    unawaited(refreshDashboard(silent: true));
  }

  void _detachSocketListeners() {
    if (!_socketHandlersAttached) return;
    _socketHandlersAttached = false;
    unawaited(_socketStateSub?.cancel());
    _socketStateSub = null;
    final socket = _attachedSocket;
    _attachedSocket = null;
    if (socket == null) return;
    socket.off('delivery_partner.availability.updated', _onAvailabilityEvent);
    socket.off('delivery_partner.kyc.updated', _onKycEvent);
    socket.off('notification.created', _onNotificationEvent);
  }
}

final dashboardControllerProvider =
    NotifierProvider<DashboardController, DashboardState>(
  DashboardController.new,
);
