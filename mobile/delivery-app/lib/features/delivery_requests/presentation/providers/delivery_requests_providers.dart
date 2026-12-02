import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../data/datasources/delivery_requests_remote_datasource.dart';
import '../../data/repositories/delivery_requests_repository_impl.dart';
import '../../domain/entities/delivery_request_entities.dart';
import '../../domain/repositories/delivery_requests_repository.dart';

final deliveryRequestsRemoteDataSourceProvider =
    Provider<DeliveryRequestsRemoteDataSource>((ref) {
  return DeliveryRequestsRemoteDataSource(ref.watch(apiClientProvider));
});

final deliveryRequestsRepositoryProvider =
    Provider<DeliveryRequestsRepository>((ref) {
  return DeliveryRequestsRepositoryImpl(
    ref.watch(deliveryRequestsRemoteDataSourceProvider),
  );
});

final deliveryRequestsEnableSocketProvider = Provider<bool>((ref) => true);

class DeliveryRequestsState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingDetail;
  final Set<String> inFlightVendorOrderIds;
  final DeliveryRequestsFeedSnapshot? feed;
  final DeliveryRequestEntity? selectedDetail;
  final SocketConnectionState socketState;
  final String? errorMessage;
  final String? detailErrorMessage;
  final String? actionErrorMessage;
  final String? actionSuccessMessage;
  final int selectedSectionIndex;

  const DeliveryRequestsState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingDetail = false,
    this.inFlightVendorOrderIds = const <String>{},
    this.feed,
    this.selectedDetail,
    this.socketState = SocketConnectionState.disconnected,
    this.errorMessage,
    this.detailErrorMessage,
    this.actionErrorMessage,
    this.actionSuccessMessage,
    this.selectedSectionIndex = 0,
  });

  bool isSubmitting(String vendorOrderId) =>
      inFlightVendorOrderIds.contains(vendorOrderId);

  DeliveryRequestsState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingDetail,
    Set<String>? inFlightVendorOrderIds,
    DeliveryRequestsFeedSnapshot? feed,
    DeliveryRequestEntity? selectedDetail,
    bool clearSelectedDetail = false,
    SocketConnectionState? socketState,
    String? errorMessage,
    bool clearError = false,
    String? detailErrorMessage,
    bool clearDetailError = false,
    String? actionErrorMessage,
    String? actionSuccessMessage,
    bool clearActionMessages = false,
    int? selectedSectionIndex,
  }) {
    return DeliveryRequestsState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      inFlightVendorOrderIds:
          inFlightVendorOrderIds ?? this.inFlightVendorOrderIds,
      feed: feed ?? this.feed,
      selectedDetail:
          clearSelectedDetail ? null : (selectedDetail ?? this.selectedDetail),
      socketState: socketState ?? this.socketState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      detailErrorMessage: clearDetailError
          ? null
          : (detailErrorMessage ?? this.detailErrorMessage),
      actionErrorMessage: clearActionMessages
          ? null
          : (actionErrorMessage ?? this.actionErrorMessage),
      actionSuccessMessage: clearActionMessages
          ? null
          : (actionSuccessMessage ?? this.actionSuccessMessage),
      selectedSectionIndex: selectedSectionIndex ?? this.selectedSectionIndex,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isLoadingDetail,
        inFlightVendorOrderIds,
        feed,
        selectedDetail,
        socketState,
        errorMessage,
        detailErrorMessage,
        actionErrorMessage,
        actionSuccessMessage,
        selectedSectionIndex,
      ];
}

class DeliveryRequestsController extends Notifier<DeliveryRequestsState> {
  StreamSubscription<SocketConnectionState>? _socketStateSub;
  SocketService? _attachedSocket;
  bool _socketHandlersAttached = false;
  bool _wasDisconnected = false;

  static const _subscribedEvents = <String>[
    'delivery.request.created',
    'delivery.request.claimed',
    'delivery.request.rejected',
    'delivery.request.expired',
    'delivery.request.cancelled',
    'delivery.partner.assigned',
    'delivery_partner.availability.updated',
    'order.status.updated',
  ];

  @override
  DeliveryRequestsState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switchedPartner = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switchedPartner) {
        _detachSocketListeners();
        ref.read(socketServiceProvider).disconnect();
        state = const DeliveryRequestsState();
      }
    });

    ref.onDispose(_detachSocketListeners);
    return const DeliveryRequestsState();
  }

  void setSectionIndex(int index) {
    state = state.copyWith(selectedSectionIndex: index);
  }

  void clearActionMessages() {
    state = state.copyWith(clearActionMessages: true);
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || (auth.partnerId ?? '').isEmpty) return;

    state = state.copyWith(
      isLoading: state.feed == null,
      clearError: true,
      clearActionMessages: true,
    );

    await _loadFeed();
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refreshRequests({bool silent = false}) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isRefreshing) return;

    state = state.copyWith(
      isRefreshing: true,
      clearError: !silent,
    );

    await _loadFeed();
    if (!ref.mounted) return;
    state = state.copyWith(isRefreshing: false);
  }

  Future<void> _loadFeed() async {
    try {
      final snap =
          await ref.read(deliveryRequestsRepositoryProvider).fetchRequests();
      if (!ref.mounted) return;
      final selectedId = state.selectedDetail?.vendorOrderId;
      final syncedDetail =
          selectedId != null ? snap.findById(selectedId) : null;
      state = state.copyWith(
        isLoading: false,
        feed: snap,
        selectedDetail: syncedDetail,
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

  Future<void> loadRequestDetail(String id) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || id.trim().isEmpty) return;

    final cached = state.feed?.findById(id);
    state = state.copyWith(
      isLoadingDetail: true,
      selectedDetail: cached,
      clearDetailError: true,
      clearActionMessages: true,
    );

    try {
      final detail = await ref
          .read(deliveryRequestsRepositoryProvider)
          .fetchRequestDetail(id);
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        selectedDetail: detail,
        clearDetailError: true,
      );
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        detailErrorMessage: e.message,
      );
      await refreshRequests(silent: true);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        detailErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<bool> acceptRequest(DeliveryRequestEntity item) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isSubmitting(item.vendorOrderId)) {
      return false;
    }

    if (item.isEffectivelyExpired(DateTime.now())) {
      state = state.copyWith(
        actionErrorMessage: 'This delivery request has expired.',
      );
      await refreshRequests(silent: true);
      return false;
    }

    if (!item.canAccept) {
      state = state.copyWith(
        actionErrorMessage: !item.vehicle.isCompatible
            ? 'Load weight exceeds your registered vehicle capacity (${item.vehicle.partnerVehicleMaxWeightKg ?? 0} kg).'
            : 'This request cannot be accepted in its current state.',
      );
      return false;
    }

    state = state.copyWith(
      inFlightVendorOrderIds: {
        ...state.inFlightVendorOrderIds,
        item.vendorOrderId,
      },
      clearActionMessages: true,
    );

    try {
      final updated =
          await ref.read(deliveryRequestsRepositoryProvider).acceptRequest(
                orderNumber: item.orderNumber,
                vendorOrderId: item.vendorOrderId,
              );
      if (!ref.mounted) return true;

      _releaseInFlight(item.vendorOrderId);
      state = state.copyWith(
        selectedDetail: updated,
        actionSuccessMessage:
            'Assignment #${updated.orderNumber} confirmed. Pickup ready at ${updated.pickup.warehouseName}.',
        selectedSectionIndex: 1, // Move focus cleanly to Accepted Assignments
      );
      await Future.wait([
        refreshRequests(silent: true),
        ref
            .read(dashboardControllerProvider.notifier)
            .refreshDashboard(silent: true),
      ]);
      return true;
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, e.message);
      await Future.wait([
        refreshRequests(silent: true),
        ref.read(authSessionProvider.notifier).restoreSession(),
      ]);
      return false;
    } on ConflictException catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, e.message);
      await refreshRequests(silent: true);
      return false;
    } on GoneException catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, e.message);
      await refreshRequests(silent: true);
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, ErrorMapper.toSafeUserMessage(e));
      return false;
    }
  }

  Future<bool> rejectRequest(
    DeliveryRequestEntity item, {
    String? reason,
  }) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated || state.isSubmitting(item.vendorOrderId)) {
      return false;
    }

    state = state.copyWith(
      inFlightVendorOrderIds: {
        ...state.inFlightVendorOrderIds,
        item.vendorOrderId,
      },
      clearActionMessages: true,
    );

    try {
      final updated =
          await ref.read(deliveryRequestsRepositoryProvider).rejectRequest(
                orderNumber: item.orderNumber,
                vendorOrderId: item.vendorOrderId,
                reason: reason,
              );
      if (!ref.mounted) return true;

      _releaseInFlight(item.vendorOrderId);
      state = state.copyWith(
        selectedDetail: updated,
        actionSuccessMessage:
            'Delivery request #${updated.orderNumber} declined.',
      );
      await Future.wait([
        refreshRequests(silent: true),
        ref
            .read(dashboardControllerProvider.notifier)
            .refreshDashboard(silent: true),
      ]);
      return true;
    } on ConflictException catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, e.message);
      await refreshRequests(silent: true);
      return false;
    } on ForbiddenException catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, e.message);
      await ref.read(authSessionProvider.notifier).restoreSession();
      return false;
    } catch (e) {
      if (!ref.mounted) return false;
      _failAction(item.vendorOrderId, ErrorMapper.toSafeUserMessage(e));
      return false;
    }
  }

  Future<void> handleCountdownExpired(String vendorOrderId) async {
    if (!ref.mounted) return;
    await refreshRequests(silent: true);
  }

  void _releaseInFlight(String vendorOrderId) {
    final next = Set<String>.from(state.inFlightVendorOrderIds)
      ..remove(vendorOrderId);
    state = state.copyWith(inFlightVendorOrderIds: next);
  }

  void _failAction(String vendorOrderId, String message) {
    final next = Set<String>.from(state.inFlightVendorOrderIds)
      ..remove(vendorOrderId);
    state = state.copyWith(
      inFlightVendorOrderIds: next,
      actionErrorMessage: message,
    );
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(deliveryRequestsEnableSocketProvider)) return;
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
        unawaited(refreshRequests(silent: true));
      }
    });

    for (final evt in _subscribedEvents) {
      socket.on(evt, _onRealtimeEvent);
    }
  }

  void _onRealtimeEvent(dynamic data) {
    if (!ref.mounted || data is! Map) return;
    final map = Map<String, dynamic>.from(data);
    final auth = ref.read(authSessionProvider);
    final eventPartnerId = map['partnerId']?.toString();
    if (eventPartnerId != null &&
        eventPartnerId.isNotEmpty &&
        auth.partnerId != null &&
        eventPartnerId != auth.partnerId) {
      return;
    }

    unawaited(refreshRequests(silent: true));
    unawaited(
      ref
          .read(dashboardControllerProvider.notifier)
          .refreshDashboard(silent: true),
    );
  }

  void _detachSocketListeners() {
    _socketStateSub?.cancel();
    _socketStateSub = null;
    if (_attachedSocket != null) {
      for (final evt in _subscribedEvents) {
        _attachedSocket!.off(evt, _onRealtimeEvent);
      }
    }
    _attachedSocket = null;
    _socketHandlersAttached = false;
    _wasDisconnected = false;
  }
}

final deliveryRequestsControllerProvider =
    NotifierProvider<DeliveryRequestsController, DeliveryRequestsState>(
  DeliveryRequestsController.new,
);
