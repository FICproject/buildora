import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../../pickup/presentation/providers/pickup_providers.dart';
import '../../data/datasources/live_tracking_remote_datasource.dart';
import '../../data/repositories/live_tracking_repository_impl.dart';
import '../../data/services/gps_stream_service.dart';
import '../../domain/entities/live_tracking_entities.dart';
import '../../domain/repositories/live_tracking_repository.dart';

final gpsStreamServiceProvider = Provider<GpsStreamService>((ref) {
  return const GpsStreamService();
});

final liveTrackingRemoteDataSourceProvider =
    Provider<LiveTrackingRemoteDataSource>((ref) {
  return LiveTrackingRemoteDataSource(ref.watch(apiClientProvider));
});

final liveTrackingRepositoryProvider = Provider<LiveTrackingRepository>((ref) {
  return LiveTrackingRepositoryImpl(
    ref.watch(liveTrackingRemoteDataSourceProvider),
  );
});

final liveTrackingEnableSocketProvider = Provider<bool>((ref) => true);

class LiveTrackingState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool trackingAuthorized;
  final bool isTrackingActive;
  final bool isPausedByPartner;
  final DeliveryRequestEntity? assignment;
  final ActiveTrackingStage stage;
  final GpsPermissionStatus permissionStatus;
  final LiveLocationFix? currentFix;
  final DateTime? lastTransmittedAt;
  final SocketConnectionState socketState;
  final String? trackingNotice;
  final String? errorMessage;
  final String? actionErrorMessage;

  const LiveTrackingState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.trackingAuthorized = false,
    this.isTrackingActive = false,
    this.isPausedByPartner = false,
    this.assignment,
    this.stage = ActiveTrackingStage.none,
    this.permissionStatus = GpsPermissionStatus.unknown,
    this.currentFix,
    this.lastTransmittedAt,
    this.socketState = SocketConnectionState.disconnected,
    this.trackingNotice,
    this.errorMessage,
    this.actionErrorMessage,
  });

  bool get isDestinationCustomer => stage == ActiveTrackingStage.toCustomer;

  bool get isCurrentDestinationCoordsValid {
    final a = assignment;
    if (a == null) return false;
    return isDestinationCustomer
        ? a.delivery.hasValidCoordinates
        : a.pickup.hasValidCoordinates;
  }

  LiveTrackingState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? trackingAuthorized,
    bool? isTrackingActive,
    bool? isPausedByPartner,
    DeliveryRequestEntity? assignment,
    bool clearAssignment = false,
    ActiveTrackingStage? stage,
    GpsPermissionStatus? permissionStatus,
    LiveLocationFix? currentFix,
    bool clearCurrentFix = false,
    DateTime? lastTransmittedAt,
    bool clearLastTransmittedAt = false,
    SocketConnectionState? socketState,
    String? trackingNotice,
    bool clearTrackingNotice = false,
    String? errorMessage,
    bool clearError = false,
    String? actionErrorMessage,
    bool clearActionError = false,
  }) {
    return LiveTrackingState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      trackingAuthorized: trackingAuthorized ?? this.trackingAuthorized,
      isTrackingActive: isTrackingActive ?? this.isTrackingActive,
      isPausedByPartner: isPausedByPartner ?? this.isPausedByPartner,
      assignment: clearAssignment ? null : (assignment ?? this.assignment),
      stage: stage ?? this.stage,
      permissionStatus: permissionStatus ?? this.permissionStatus,
      currentFix: clearCurrentFix ? null : (currentFix ?? this.currentFix),
      lastTransmittedAt: clearLastTransmittedAt
          ? null
          : (lastTransmittedAt ?? this.lastTransmittedAt),
      socketState: socketState ?? this.socketState,
      trackingNotice:
          clearTrackingNotice ? null : (trackingNotice ?? this.trackingNotice),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionErrorMessage: clearActionError
          ? null
          : (actionErrorMessage ?? this.actionErrorMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        trackingAuthorized,
        isTrackingActive,
        isPausedByPartner,
        assignment,
        stage,
        permissionStatus,
        currentFix,
        lastTransmittedAt,
        socketState,
        trackingNotice,
        errorMessage,
        actionErrorMessage,
      ];
}

class LiveTrackingController extends Notifier<LiveTrackingState> {
  static const double minSignificantMoveMeters = 15.0;
  static const Duration pickupInterval = Duration(seconds: 12);
  static const Duration customerInterval = Duration(seconds: 5);

  StreamSubscription<LiveLocationFix>? _gpsSub;
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;
  String? _targetId;
  bool _isTransmitting = false;
  LiveLocationFix? _queuedFix;
  LiveLocationFix? _lastTransmittedFix;
  ActiveTrackingStage? _streamStage;

  static const _subscribedEvents = <String>[
    SocketConfig.eventDeliveryAssignmentUpdated,
    SocketConfig.eventDeliveryRequestCancelled,
    SocketConfig.eventDeliveryPartnerAssigned,
    SocketConfig.eventDeliveryLocationUpdated,
    SocketConfig.eventDeliveryTrackingStopped,
    SocketConfig.eventOrderStatusUpdated,
  ];

  @override
  LiveTrackingState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        unawaited(_stopGpsStream(notifyBackend: false));
        _detachSocketListeners();
        ref.read(socketServiceProvider).disconnect();
        _targetId = null;
        _lastTransmittedFix = null;
        _queuedFix = null;
        state = const LiveTrackingState();
      }
    });

    ref.onDispose(() {
      unawaited(_stopGpsStream(notifyBackend: false));
      _detachSocketListeners();
    });
    return const LiveTrackingState();
  }

  Future<void> initialize({String? vendorOrderId}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    final cleanId = vendorOrderId?.trim();
    final isNewTarget = cleanId != null &&
        cleanId.isNotEmpty &&
        cleanId != state.assignment?.vendorOrderId;
    _targetId = (cleanId != null && cleanId.isNotEmpty) ? cleanId : _targetId;

    state = state.copyWith(
      isLoading: state.assignment == null || isNewTarget,
      clearError: true,
      clearActionError: true,
      clearTrackingNotice: true,
    );

    await _syncTrackingContext();
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refreshTracking({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, clearError: !silent);
    await _syncTrackingContext();
    if (!ref.mounted) return;
    state = state.copyWith(isRefreshing: false);
  }

  Future<void> _syncTrackingContext() async {
    try {
      final repo = ref.read(liveTrackingRepositoryProvider);
      final gps = ref.read(gpsStreamServiceProvider);

      final permFuture = gps.checkPermissionStatus();
      final sessionFuture = repo.fetchActiveTrackingSession();

      DeliveryRequestEntity? nextAssignment;
      if (_targetId != null && _targetId!.isNotEmpty) {
        nextAssignment = await repo.fetchAssignmentDetail(_targetId!);
      } else {
        final active = await repo.fetchActiveAssignments();
        if (active.isNotEmpty) {
          nextAssignment = active.first;
          _targetId = nextAssignment.vendorOrderId;
        }
      }

      final session = await sessionFuture;
      final perm = await permFuture;
      if (!ref.mounted) return;

      final stage = ActiveTrackingStage.fromAssignment(nextAssignment);
      final backendLive = nextAssignment?.liveLocation ?? session.liveLocation;
      LiveLocationFix? seededFix = state.currentFix;
      if (seededFix == null && backendLive != null) {
        seededFix = LiveLocationFix(
          latitude: backendLive.latitude,
          longitude: backendLive.longitude,
          accuracyMeters: backendLive.accuracyMeters,
          heading: backendLive.heading,
          speedMps: backendLive.speedMps,
          recordedAt:
              DateTime.tryParse(backendLive.recordedAt ?? '')?.toUtc() ??
                  DateTime.now().toUtc(),
        );
      }

      final authorized = stage.isTrackingEligible && session.trackingAuthorized;

      state = state.copyWith(
        isLoading: false,
        assignment: nextAssignment,
        clearAssignment: nextAssignment == null,
        stage: stage,
        trackingAuthorized: authorized,
        permissionStatus: perm,
        currentFix: seededFix,
        clearCurrentFix: !stage.isTrackingEligible,
        trackingNotice: !authorized
            ? (session.reason ?? _terminalNoticeForStage(stage))
            : null,
        clearTrackingNotice: authorized,
        clearError: true,
      );

      if (authorized && perm.isGranted && !state.isPausedByPartner) {
        await _startOrUpdateGpsStream(stage: stage, perm: perm);
      } else {
        await _stopGpsStream(notifyBackend: false);
      }
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return;
      await _stopGpsStream(notifyBackend: false);
      state = state.copyWith(
        isLoading: false,
        trackingAuthorized: false,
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

  String _terminalNoticeForStage(ActiveTrackingStage stage) {
    switch (stage) {
      case ActiveTrackingStage.completed:
        return 'Delivery completed. Live GPS sharing has automatically stopped.';
      case ActiveTrackingStage.cancelled:
        return 'Assignment was cancelled. Live GPS sharing is stopped.';
      case ActiveTrackingStage.failed:
        return 'Delivery attempt ended. Live GPS sharing is stopped.';
      case ActiveTrackingStage.none:
        return 'Live GPS sharing activates automatically only during an accepted delivery.';
      case ActiveTrackingStage.toPickup:
      case ActiveTrackingStage.toCustomer:
        return 'Switch Online with an active assignment to share live GPS.';
    }
  }

  Future<void> requestLocationPermission({bool background = false}) async {
    final gps = ref.read(gpsStreamServiceProvider);
    final status = (background && state.trackingAuthorized)
        ? await gps.requestBackgroundPermissionIfEligible()
        : await gps.requestForegroundPermission();
    if (!ref.mounted) return;

    state = state.copyWith(
      permissionStatus: status,
      clearActionError: true,
    );

    if (status.isGranted &&
        state.trackingAuthorized &&
        !state.isPausedByPartner) {
      await _startOrUpdateGpsStream(stage: state.stage, perm: status);
    } else if (!status.isGranted) {
      await _stopGpsStream(notifyBackend: false);
    }
  }

  Future<void> openLocationSettings() =>
      ref.read(gpsStreamServiceProvider).openLocationSettings();

  Future<void> openDeviceAppSettings() =>
      ref.read(gpsStreamServiceProvider).openDeviceAppSettings();

  Future<void> togglePauseTracking() async {
    final nextPaused = !state.isPausedByPartner;
    state = state.copyWith(
      isPausedByPartner: nextPaused,
      clearActionError: true,
    );
    if (nextPaused) {
      await _stopGpsStream(
        notifyBackend: true,
        reason: 'PARTNER_PAUSED_TRACKING',
      );
    } else if (state.trackingAuthorized && state.permissionStatus.isGranted) {
      await _startOrUpdateGpsStream(
        stage: state.stage,
        perm: state.permissionStatus,
      );
    }
  }

  Future<void> _startOrUpdateGpsStream({
    required ActiveTrackingStage stage,
    required GpsPermissionStatus perm,
  }) async {
    if (!stage.isTrackingEligible || !perm.isGranted) {
      await _stopGpsStream(notifyBackend: false);
      return;
    }

    if (_gpsSub != null && _streamStage == stage) {
      return;
    }

    await _gpsSub?.cancel();
    _gpsSub = null;
    _streamStage = stage;

    final gps = ref.read(gpsStreamServiceProvider);
    final accuracy = stage == ActiveTrackingStage.toCustomer
        ? LocationAccuracy.high
        : LocationAccuracy.medium;
    final distanceFilter = stage == ActiveTrackingStage.toCustomer ? 25 : 50;

    final initialFix = await gps.getCurrentFix(accuracy: accuracy);
    if (!ref.mounted) return;
    if (initialFix != null) {
      await processIncomingFix(initialFix);
      if (!ref.mounted) return;
    }

    _gpsSub = gps
        .watchPositionStream(
      accuracy: accuracy,
      distanceFilterMeters: distanceFilter,
      allowBackgroundForegroundService:
          perm == GpsPermissionStatus.grantedBackground,
    )
        .listen(
      (fix) {
        unawaited(processIncomingFix(fix));
      },
      onError: (_) async {
        if (!ref.mounted) return;
        final currentPerm = await gps.checkPermissionStatus();
        if (!ref.mounted) return;
        state = state.copyWith(
          permissionStatus: currentPerm,
          isTrackingActive: currentPerm.isGranted && _gpsSub != null,
          actionErrorMessage: !currentPerm.isGranted
              ? 'Location access was disabled or revoked during delivery.'
              : null,
        );
        if (!currentPerm.isGranted) {
          await _stopGpsStream(notifyBackend: false);
        }
      },
    );

    state = state.copyWith(isTrackingActive: true);
  }

  Future<void> _stopGpsStream({
    bool notifyBackend = false,
    String? reason,
  }) async {
    final sub = _gpsSub;
    _gpsSub = null;
    _streamStage = null;
    _queuedFix = null;

    if (ref.mounted) {
      state = state.copyWith(isTrackingActive: false);
    }

    await sub?.cancel();

    if (notifyBackend && state.assignment != null) {
      try {
        await ref.read(liveTrackingRepositoryProvider).stopTracking(
              vendorOrderId: state.assignment?.vendorOrderId,
              orderNumber: state.assignment?.orderNumber,
              reason: reason,
            );
      } catch (_) {}
    }
  }

  /// Processes a new GPS fix with monotonic timestamp, adaptive frequency,
  /// duplicate suppression, and backend authoritative synchronization.
  Future<bool> processIncomingFix(LiveLocationFix fix) async {
    if (!ref.mounted || !fix.isValid) return false;
    if (!state.trackingAuthorized ||
        !state.stage.isTrackingEligible ||
        state.isPausedByPartner) {
      return false;
    }

    if (_lastTransmittedFix != null &&
        fix.recordedAt.isBefore(_lastTransmittedFix!.recordedAt)) {
      return false;
    }

    state = state.copyWith(currentFix: fix, clearActionError: true);

    if (!_shouldTransmitFix(fix)) {
      return false;
    }

    if (_isTransmitting) {
      _queuedFix = fix;
      return false;
    }

    return _transmitFix(fix);
  }

  bool _shouldTransmitFix(LiveLocationFix fix) {
    final prev = _lastTransmittedFix;
    final lastSent = state.lastTransmittedAt;
    if (prev == null || lastSent == null) return true;

    final minInterval = state.stage == ActiveTrackingStage.toCustomer
        ? customerInterval
        : pickupInterval;
    final elapsed = fix.recordedAt.difference(lastSent);
    if (elapsed < minInterval) {
      return false;
    }

    final movedMeters =
        ref.read(gpsStreamServiceProvider).distanceBetweenMeters(
              prev.latitude,
              prev.longitude,
              fix.latitude,
              fix.longitude,
            );
    if (movedMeters < minSignificantMoveMeters &&
        elapsed < const Duration(seconds: 20)) {
      return false;
    }
    return true;
  }

  Future<bool> _transmitFix(LiveLocationFix fix) async {
    _isTransmitting = true;
    try {
      final repo = ref.read(liveTrackingRepositoryProvider);
      final ack = await repo.pushLocationUpdate(
        fix: fix,
        vendorOrderId: state.assignment?.vendorOrderId,
        orderNumber: state.assignment?.orderNumber,
      );
      if (!ref.mounted) return false;
      if (ack.accepted) {
        _lastTransmittedFix = fix;
        state = state.copyWith(
          lastTransmittedAt: fix.recordedAt,
          clearActionError: true,
        );
      }
      return ack.accepted;
    } on ConflictException catch (e) {
      if (!ref.mounted) return false;
      await _stopGpsStream(notifyBackend: false);
      state = state.copyWith(
        trackingAuthorized: false,
        trackingNotice: e.message,
      );
      return false;
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return false;
      await _stopGpsStream(notifyBackend: false);
      state = state.copyWith(
        trackingAuthorized: false,
        actionErrorMessage: e.message,
      );
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    } finally {
      _isTransmitting = false;
      final pending = _queuedFix;
      _queuedFix = null;
      if (pending != null &&
          ref.mounted &&
          state.trackingAuthorized &&
          !state.isPausedByPartner &&
          _shouldTransmitFix(pending)) {
        unawaited(_transmitFix(pending));
      }
    }
  }

  Future<void> launchExternalNavigation() async {
    final a = state.assignment;
    if (a == null) return;
    final nav = ref.read(pickupNavigationServiceProvider);
    final ok = state.isDestinationCustomer
        ? await nav.launchDestinationNavigation(a.delivery)
        : await nav.launchPickupNavigation(a.pickup);
    if (!ref.mounted) return;
    if (!ok) {
      state = state.copyWith(
        actionErrorMessage:
            'Could not open an external maps application. Use the displayed address below.',
      );
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.read(liveTrackingEnableSocketProvider)) return;
    final token = await ref.read(tokenStorageProvider).getAccessToken();
    if (!ref.mounted || token == null || token.trim().isEmpty) return;

    final socket = ref.read(socketServiceProvider);
    _attachedSocket ??= socket;
    _socketStateSub ??= socket.stateStream.listen((connState) {
      if (!ref.mounted) return;
      state = state.copyWith(socketState: connState);
      if (connState == SocketConnectionState.disconnected ||
          connState == SocketConnectionState.reconnecting) {
        _wasDisconnected = true;
      } else if (connState == SocketConnectionState.connected &&
          _wasDisconnected) {
        _wasDisconnected = false;
        refreshTracking(silent: true);
      }
    });

    if (!_socketHandlersAttached) {
      _socketHandlersAttached = true;
      for (final ev in _subscribedEvents) {
        socket.on(ev, _handleRealtimeEvent);
      }
    }

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      socket.connect(authToken: token);
    } else {
      state = state.copyWith(socketState: socket.currentState);
    }
  }

  void _handleRealtimeEvent(dynamic payload) {
    if (!ref.mounted) return;
    if (payload is Map) {
      final eventName = payload['event']?.toString();
      final voId = payload['vendorOrderId']?.toString();
      if (voId != null && _targetId != null && voId != _targetId) {
        return;
      }
      if (eventName == SocketConfig.eventDeliveryTrackingStopped) {
        unawaited(_stopGpsStream(notifyBackend: false));
        state = state.copyWith(
          trackingAuthorized: false,
          trackingNotice: 'Live location tracking stopped for this delivery.',
        );
      }
    }
    refreshTracking(silent: true);
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_socketHandlersAttached && _attachedSocket != null) {
      for (final ev in _subscribedEvents) {
        _attachedSocket!.off(ev, _handleRealtimeEvent);
      }
    }
    _socketHandlersAttached = false;
    _attachedSocket = null;
    _wasDisconnected = false;
  }
}

final liveTrackingControllerProvider =
    NotifierProvider<LiveTrackingController, LiveTrackingState>(
  LiveTrackingController.new,
);
